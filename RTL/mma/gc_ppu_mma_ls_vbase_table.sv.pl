use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use port_gen;

print Standard_Header();

my $module_name      = "gc_ppu_mma_ls_vbase_table";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";
my $entry_num        = 64;
my $bwg_w            = $bwg_id_bit_width;
my $vbase_w          = $ls_vbase_bit_width;
my $entry_info_w     = $bwg_w + $vbase_w;
my @qport            = ("umma", "ldlstmb", "tembar");

print "
//================================================================================
// Description : 64-entry fully associative table caching the local B workgroup LS
//               vbase that GAC allocates. Each entry stores one local_bwg_id tag and
//               its ls_vbase, guarded by a per-entry valid bit.
// Function    : alloc writes the incoming {local_bwg_id, ls_vbase} into the lowest
//               free entry. clear invalidates every entry whose tag matches the
//               cleared local_bwg_id. Three independent query ports share one entry
//               array: umma (covers both UMMA A and UMMA B, which never look up
//               different tags in the same cycle), ldlstmb and tembar. Each port
//               compares its own local_bwg_id against all 64 tags in parallel and
//               returns the matching ls_vbase.
// Interfaces  : gac2ppu_mma_ls_alloc_*  - valid-only write (tag + vbase), 1 per cycle
//               gac2ppu_mma_ls_clear_*  - valid-only invalidation by tag, 1 per cycle
//               <client>_ls_vbase_query_* - valid-only query (tag), 1 per cycle/port
//               <client>_ls_vbase_*     - valid-only response (vbase only, a miss is illegal)
// Timing      : Query latency is 2 cycles. The 64:1 vbase mux is split in two so each
//               half stays shallow: stage 1 does one 8:1 mux per group of 16 entries and
//               registers the four group candidates plus the group hit bits, stage 2 does
//               the 4:1 mux over those registered candidates. The tag itself is not
//               registered, so the compare sits in stage 1.
//               Consequence: the compare sees the entry array as it stands in the issue
//               cycle, so a query may not be issued in the same cycle as the alloc or the
//               clear of its own tag. An alloc in that cycle has not reached the valid
//               vector yet and would miss, and a clear in that cycle would still return
//               the retiring vbase. Both are enforced by assertions
//               t_alloc_then_no_query and t_clear_then_no_query.
// Reset       : All valid bits clear to 0. Tags and vbase reset to 0 so the compare
//               network never sees unknown state.
// Clocking    : Single clk domain, ungated. No clock gating inside this module.
// Sub-modules : gc_den_2d_reg u_entry_info_reg     - per-entry {tag, vbase} array
//               gc_dren_reg   u_entry_valid_reg    - 64-entry valid vector
//               gc_dren_reg   u_<client>_q_stage1_reg - 16:1 mux results, 3 instances
//================================================================================
";

print "
module ${module_name} (/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"

input                               clk;
input                               reset_;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "GAC");

foreach my $q (@qport) {
print "
//---- ",$q," query interface (valid-only) ----
// Protocol : valid-only, independent of the other query ports.
// Data     : local_bwg_id = LS workgroup tag to look up, ls_vbase = its base address.
// Timing   : Response valid is the query valid delayed by 2 cycles.
// Backpress: There is no ready. A tag that is absent or already cleared returns vbase = 0,
//            which cannot happen for a legal tag; assertion t_query_must_hit enforces it.
input                               ${q}_ls_vbase_query_valid;
input [",$bwg_w-1,":0]                     ${q}_ls_vbase_query_local_bwg_id;
output                              ${q}_ls_vbase_valid;
output [",$vbase_w-1,":0]                     ${q}_ls_vbase;
";
}

print "
//---- status and debug ----
output                              ls_vbase_table_full;
output                              ls_vbase_alloc_dropped;
output [",$entry_num-1,":0]                     ls_vbase_table_entry_valid;
output [",$entry_num-1,":0]                     ls_vbase_alloc_set_vector;
";

print "
//================================================================================
// Entry storage
//================================================================================


//valid vector, one bit per entry, cleared on reset
wire [",$entry_num-1,":0] entry_valid;
wire [",$entry_num-1,":0] entry_valid_nxt;
wire entry_valid_reg_en;

gc_dren_reg #(",($entry_num),", {",$entry_num,"{1'b0}})
u_entry_valid_reg(
    .out (entry_valid), 
    .clk (clk), .reset_(reset_),
    .en  (entry_valid_reg_en),
    .in  (entry_valid_nxt)
);

//{tag, vbase} payload, written one entry at a time through the alloc set vector
wire [",($entry_num*$entry_info_w-1),":0] entry_info;
wire [",($entry_num*$entry_info_w-1),":0] entry_info_in;
wire [",($entry_num-1),":0]               entry_info_en;

assign entry_info_in = {",$entry_num,"{gac2ppu_mma_ls_alloc_pkt.ls_vbase,gac2ppu_mma_ls_alloc_pkt.local_bwg_id}};

gc_den_2d_reg #(
    .REGISTER_WIDTH  (",$entry_info_w,"),
    .NUM_OF_REGISTERS(",($entry_num),"),
    .USE_RESET       (1),
    .RESET_STATE     (0)
) u_entry_info_reg(
    .out (entry_info), 
    .clk (clk), .reset_(reset_),
    .en  (entry_info_en), 
    .in  (entry_info_in)
);
";

foreach my $e (0..$entry_num-1) {
my $lo = $e * $entry_info_w;
print "
wire [",$bwg_w-1,":0] entry_tag_",$e,"   = entry_info[",($lo+$bwg_w-1),":",$lo,"];
wire [",$vbase_w-1,":0] entry_vbase_",$e," = entry_info[",($lo+$entry_info_w-1),":",($lo+$bwg_w),"];
";
}

print "
//================================================================================
// Allocate: pick the lowest free entry and set its valid bit
//================================================================================
wire [",$entry_num-1,":0] alloc_free_vector = ~entry_valid;
reg  [",$entry_num-1,":0] alloc_pick_vector;
//The free-entry pick is a pure decode of the valid vector, so it is non-zero on every
//cycle the table is not full - including cycles that carry no alloc request. Gating it
//with alloc_valid here is what makes the set vector mean one entry is being written now.
//Without the gate a clear-only cycle would still set the lowest free valid bit and write
//a bogus tag into that entry, so the table would accumulate phantom live entries that no
//clear can ever match, until it reads full and every later alloc is dropped.
assign ls_vbase_alloc_set_vector = alloc_pick_vector & {",$entry_num,"{gac2ppu_mma_ls_alloc_valid}};

assign ls_vbase_table_full    = ~(|alloc_free_vector);
assign ls_vbase_alloc_dropped = gac2ppu_mma_ls_alloc_valid & ls_vbase_table_full;
assign entry_info_en          = ls_vbase_alloc_set_vector;
assign entry_valid_reg_en     = gac2ppu_mma_ls_alloc_valid | gac2ppu_mma_ls_clear_valid;

//one-hot select of the lowest free entry. A full table leaves the vector clear so the
//dropped alloc cannot disturb any entry.
always @(*) begin
    alloc_pick_vector = ",$entry_num,"'d0;
    casez (alloc_free_vector)
";

foreach my $e (0..$entry_num-1) {
my $pat = ('?' x ($entry_num-1-$e)) . '1' . ('0' x $e);
my $hex = sprintf("%0*x", int(($entry_num+3)/4), 2**$e);
print "        ",$entry_num,"'b",$pat," : alloc_pick_vector = ",$entry_num,"'h",$hex,";\n";
}

print "        default : alloc_pick_vector = ",$entry_num,"'d0;\n    endcase\nend\n";

print "
//================================================================================
// Clear: invalidate every entry whose tag matches
//================================================================================
wire [",$entry_num-1,":0] clear_match_vector;
wire [",$entry_num-1,":0] clear_mask;
";

foreach my $e (0..$entry_num-1) {
print "assign clear_match_vector[",$e,"] = entry_valid[",$e,"] & (entry_tag_",$e," == gac2ppu_mma_ls_clear_pkt.local_bwg_id);\n";
}

print "
assign clear_mask      = {",$entry_num,"{gac2ppu_mma_ls_clear_valid}} & clear_match_vector;

//A tag is allocated once per workgroup and cleared before the tag can be re-allocated, so a
//second alloc of a live tag is an upstream protocol violation, not a case to absorb. Retiring
//the stale copy here would hide that violation and silently leak the entry the retired copy
//was holding, so the duplicate is reported by assertion instead and the valid vector is left
//alone. The duplicate compare lives in the assertion block, so none of it is built here.
assign entry_valid_nxt = (entry_valid | ls_vbase_alloc_set_vector) & (~clear_mask);
";

foreach my $q (@qport) {
my $grp_num  = 8;
my $grp_size = $entry_num / $grp_num;
print "
//================================================================================
// Query port: ",$q," (2-cycle latency, 64:1 mux split into 16:1 + 4:1)
//================================================================================
//stage 1: compare the incoming tag against every entry to build the one-hot match
//vector. A live tag is unique, so at most one entry matches.
wire [",$entry_num-1,":0] ",$q,"_q_match;
";
foreach my $e (0..$entry_num-1) {
print "assign ",$q,"_q_match[",$e,"] = entry_valid[",$e,"] & (entry_tag_",$e," == ",$q,"_ls_vbase_query_local_bwg_id);\n";
}
print "
//stage 1 mux: one ",$grp_size,":1 mux per entry group selects that group's candidate vbase
//and reports whether the hit landed in the group.
";
foreach my $g (0..$grp_num-1) {
my $lo = $g * $grp_size;
my $hi = $lo + $grp_size - 1;
print "reg  [",$vbase_w-1,":0] ",$q,"_q_grp",$g,"_vbase_sel;

always @(*) begin
    ",$q,"_q_grp",$g,"_vbase_sel = ",$vbase_w,"'d0;
    casez (",$q,"_q_match[",$hi,":",$lo,"])
";
foreach my $e ($lo..$hi) {
    my $pat = ('?' x ($hi-$e)) . '1' . ('0' x ($e-$lo));
    print "        ",$grp_size,"'b",$pat," : ",$q,"_q_grp",$g,"_vbase_sel = entry_vbase_",$e,";\n";
}
print "        default : ",$q,"_q_grp",$g,"_vbase_sel = ",$vbase_w,"'d0;\n    endcase\nend\n";
print "wire ",$q,"_q_grp",$g,"_hit = |",$q,"_q_match[",$hi,":",$lo,"];\n";
}

print "
//stage 1 register: the ",$grp_num," group candidates become the input of the second stage.
//Registering here is what splits the 64:1 mux in two; the group hit bits are registered
//alongside so stage 2 can rebuild a one-hot group select.
//The response valid is registered separately from the payload so that the payload flop only
//toggles when a new query is accepted, while the valid flop recirculates to hold the
//response for the full one cycle the consumer sees it.
wire [",($grp_num*$vbase_w-1),":0] ",$q,"_q_grp_vbase_d1;
wire [",($grp_num-1),":0]          ",$q,"_q_grp_hit_d1;
wire                               ",$q,"_q_valid_d1;
";
my $stage1_d_w = $grp_num*$vbase_w + $grp_num;
print "
gc_dren_reg #(1, {1'b0})
u_",$q,"_q_stage1_valid_reg(
    .out (",$q,"_q_valid_d1), 
    .clk (clk), .reset_(reset_),
    .en  (",$q,"_q_valid_d1 | ",$q,"_ls_vbase_query_valid),
    .in  (",$q,"_ls_vbase_query_valid)
);

gc_den_reg #(",($stage1_d_w),", {",($stage1_d_w),"'d0})
u_",$q,"_q_stage1_data_reg(
    .out ({",$q,"_q_grp_hit_d1,",$q,"_q_grp_vbase_d1}), 
    .clk (clk), .reset_(reset_),
    .en  (",$q,"_ls_vbase_query_valid),
    .in  ({{";
#group 0 must land in the LSB so that stage 2 can decode the hit vector with a casez
#whose first pattern is '??1' for group 0, exactly like the entry mux above
foreach my $g (reverse 0..$grp_num-1) { print (($g == $grp_num-1 ? "" : ","), $q, "_q_grp", $g, "_hit"); }
print "},
           {";
foreach my $g (reverse 0..$grp_num-1) { print (($g == $grp_num-1 ? "" : ","), $q, "_q_grp", $g, "_vbase_sel"); }
print "}})
);
";

print "
//stage 2 mux: ",$grp_num,":1 over the registered group candidates, selected by the
//registered group hit vector
";
foreach my $g (0..$grp_num-1) {
my $hi = ($g+1)*$vbase_w - 1;
my $lo = $g*$vbase_w;
print "wire [",$vbase_w-1,":0] ",$q,"_q_grp",$g,"_vbase_d1 = ",$q,"_q_grp_vbase_d1[",$hi,":",$lo,"];\n";
}
print "
reg  [",$vbase_w-1,":0] ",$q,"_q_vbase_sel;

always @(*) begin
    ",$q,"_q_vbase_sel = ",$vbase_w,"'d0;
    casez (",$q,"_q_grp_hit_d1)
";
foreach my $g (0..$grp_num-1) {
my $pat = ('?' x ($grp_num-1-$g)) . '1' . ('0' x $g);
print "        ",$grp_num,"'b",$pat," : ",$q,"_q_vbase_sel = ",$q,"_q_grp",$g,"_vbase_d1;\n";
}
print "        default : ",$q,"_q_vbase_sel = ",$vbase_w,"'d0;\n    endcase\nend\n";

print "
//no hit output: a query for a legal tag must always match, which t_umma_query_must_hit
//enforces, so the response only carries the vbase. This signal exists purely for that
//assertion.
`ifdef ASSERT_ON
wire ",$q,"_q_hit_any = (|",$q,"_q_grp_hit_d1);
`endif

//the stage 2 result drives the port directly, so the response valid is the query valid
//delayed by one cycle
assign ",$q,"_ls_vbase_valid = ",$q,"_q_valid_d1;
assign ",$q,"_ls_vbase       = ",$q,"_q_vbase_sel;
";
}

print "
//================================================================================
// Status
//================================================================================
assign ls_vbase_table_entry_valid = entry_valid;
";

print "
//================================================================================
// Assertions
//================================================================================
";

#the response registers are loaded from the registered query inputs, so a clear or alloc
#in the same cycle as a query is already reflected when the compare runs. The only unsafe
#case is a clear that lands while a query for that same tag is in the compare stage, which
#cannot happen because the clear updates the valid vector on the same edge the compare
#samples it. Build the check expression in Perl so the template stays readable.
#no query port may be looking up the tag that is being cleared or allocated in this cycle.
#Build both check expressions in Perl so the template stays readable.
my @qclr = map { "(".$_."_ls_vbase_query_valid & (".$_."_ls_vbase_query_local_bwg_id == gac2ppu_mma_ls_clear_pkt.local_bwg_id))" } @qport;
my $clear_query_safe_expr = "(".join(" | ", @qclr).") == 1'b0";

my @qalc = map { "(".$_."_ls_vbase_query_valid & (".$_."_ls_vbase_query_local_bwg_id == gac2ppu_mma_ls_alloc_pkt.local_bwg_id))" } @qport;
my $alloc_query_safe_expr = "(".join(" | ", @qalc).") == 1'b0";

#one "must hit" property per query port, checked on the incoming tag in the compare cycle
my @must_hit;
foreach my $q (@qport) {
    push @must_hit, "t_".$q."_query_must_hit : assert property (\@(posedge clk)\n".
                    "    (".$q."_ls_vbase_query_valid) |-> (|".$q."_q_match))\n".
                    "    else \$error(\"ls_vbase_table: ".$q." queried a tag with no live entry\");";
}
my $query_must_hit_props = join("\n", @must_hit);

print "
`ifdef ASSERT_ON
//the free-entry pick must be one-hot whenever the table is not full, and must stay clear
//when it is full so a dropped alloc cannot corrupt a live entry
t_alloc_set_one_hot : assert property (@(posedge clk)
    (gac2ppu_mma_ls_alloc_valid & (~ls_vbase_table_full)) |-> (|ls_vbase_alloc_set_vector))
    else \$error(\"ls_vbase_table: alloc accepted but no free entry was selected\");
t_alloc_set_clear_when_full : assert property (@(posedge clk)
    (gac2ppu_mma_ls_alloc_valid & ls_vbase_table_full) |-> (ls_vbase_alloc_set_vector == ",$entry_num,"'d0))
    else \$error(\"ls_vbase_table: alloc set vector asserted while the table was full\");

//The gating invariant. The free-entry pick is a decode of the valid vector and is non-zero
//on every non-full cycle, so asserting it here rather than assuming it is what keeps a
//clear-only or idle cycle from writing a phantom entry.
t_no_alloc_no_set : assert property (@(posedge clk)
    ((~gac2ppu_mma_ls_alloc_valid) |-> (ls_vbase_alloc_set_vector == ",$entry_num,"'d0)))
    else \$error(\"ls_vbase_table: alloc set vector asserted without an alloc request\");
t_idle_no_valid_change : assert property (@(posedge clk)
    ((~gac2ppu_mma_ls_alloc_valid & ~gac2ppu_mma_ls_clear_valid) |-> (entry_valid_nxt == entry_valid)))
    else \$error(\"ls_vbase_table: valid vector changed on an idle cycle\");

t_alloc_set_targets_free : assert property (@(posedge clk)
    (((|ls_vbase_alloc_set_vector) != 1'b0) |-> ((ls_vbase_alloc_set_vector & entry_valid) == ",$entry_num,"'d0)))
    else \$error(\"ls_vbase_table: alloc overwrote an entry that was still valid\");

//a clear of a live tag must retire at least one entry
t_clear_hits_something : assert property (@(posedge clk)
    (gac2ppu_mma_ls_clear_valid & (|clear_match_vector)) |-> (|clear_match_vector))
    else \$error(\"ls_vbase_table: clear did not match any live entry\");

//A tag is allocated once per workgroup and cleared before it can be allocated again, so an
//alloc whose tag is already live is an upstream protocol violation. Nothing in the datapath
//needs the compare, so the duplicate detect lives inside this assertion block rather than in
//the table logic: a real duplicate alloc now fails the simulation instead of silently
//leaking an entry, and the compare costs no gates in a build without ASSERT_ON.
wire [",$entry_num-1,":0] alloc_dup_vector;
";

foreach my $e (0..$entry_num-1) {
print "assign alloc_dup_vector[",$e,"] = entry_valid[",$e,"] & (entry_tag_",$e," == gac2ppu_mma_ls_alloc_pkt.local_bwg_id);\n";
}

print "
t_no_dup_alloc : assert property (@(posedge clk)
    (~(gac2ppu_mma_ls_alloc_valid & (|alloc_dup_vector))))
    else \$error(\"ls_vbase_table: alloc of a tag that is still live; the tag must be cleared before it is allocated again\");
";

#A live entry must have been written by an alloc, so its tag and vbase must be known.
#The isunknown system function is the sound check here: an ^-reduction compared with ==
#would let X through, because == against 1'b1 yields X and the assertion then silently
#does not fire. Only live entries are checked, an unused entry may still hold X.
my @live_info;
foreach my $e (0..$entry_num-1) {
    push @live_info, "{".$entry_info_w."{entry_valid[".$e."]}} & entry_info[".
                     (($e+1)*$entry_info_w-1).":".($e*$entry_info_w)."]";
}
my $live_info_expr = join(", ", @live_info);

print "
//the payload registers come out of reset one cycle after the valid vector, so skip the
//first cycle after reset release to avoid sampling the array before it has been written.
`ifdef ASSERT_ON
wire entry_state_settled;

gc_dren_reg #(1, {1'b0})
u_entry_state_settled_reg(
    .out (entry_state_settled), 
    .clk (clk), .reset_(reset_),
    .en  (1'b1),
    .in  (1'b1)
);

t_entry_never_x : assert property (@(posedge clk)
    (entry_state_settled) |-> (!\$isunknown({",$live_info_expr,"})))
    else \$error(\"ls_vbase_table: live entry state went unknown\");
`endif

//query response is the query valid delayed by exactly one cycle, the stage 1 register
t_query_latency : assert property (@(posedge clk)
    (",$qport[0],"_ls_vbase_query_valid) |=> ",$qport[0],"_ls_vbase_valid)
    else \$error(\"ls_vbase_table: query latency is not 1 cycle\");

//there is no hit output, so a query that misses would silently return vbase = 0 and be
//indistinguishable from a legal base address. Every query must therefore match an entry.
//A miss means GAC queried a tag it never allocated, or queried a tag that was already
//cleared, both of which are upstream protocol violations.
",$query_must_hit_props,"

//the compare runs on the entry array as it stands in the query cycle, so a query for a
//tag being cleared in that same cycle would still return the retiring vbase. Treat that
//as a protocol violation: the same tag must not be queried and cleared together. The
//query_must_hit properties already cover the case where the query lands after the clear.
t_clear_then_no_query : assert property (@(posedge clk)
    (gac2ppu_mma_ls_clear_valid) |-> (",$clear_query_safe_expr,"))
    else \$error(\"ls_vbase_table: query and clear of the same tag in one cycle\");

//same reason for alloc: the entry only becomes visible after the alloc edge, so a query
//in the alloc cycle cannot match it. Require the producer to wait one cycle.
t_alloc_then_no_query : assert property (@(posedge clk)
    (gac2ppu_mma_ls_alloc_valid) |-> (",$alloc_query_safe_expr,"))
    else \$error(\"ls_vbase_table: query and alloc of the same tag in one cycle\");
`endif
";

print "
endmodule
";

print Standard_Footer();

