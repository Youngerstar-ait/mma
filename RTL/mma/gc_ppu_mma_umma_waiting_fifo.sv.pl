use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use port_gen;
use ppu_mma_ctrl_settings;
use ppu_top_settings;

print Standard_Header();

my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

my $module_name="gc_ppu_mma_umma_waiting_fifo";

print "
module ${module_name} (/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_INST_DONE");

print"
input                               clk;
input                               reset_;

input                               umma_instr_valid;
input                               umma_instr_wg_cnt;
input [",$opcode_bit_width-1,":0]                         umma_instr_opcode;
input [",$group_id_bit_width-1,":0]                         umma_instr_group_id;
input [",$entry_id_bit_width-1,":0]                         umma_instr_entry_id;

input                               mbshift_instr_valid;
input                               mbshift_instr_wg_cnt;
input [",$opcode_bit_width-1,":0]                         mbshift_instr_opcode;
input [",$group_id_bit_width-1,":0]                         mbshift_instr_group_id;

input                               ldlstmb_instr_valid;
input                               ldlstmb_instr_wg_cnt;
input [",$opcode_bit_width-1,":0]                         ldlstmb_instr_opcode;
input [",$group_id_bit_width-1,":0]                         ldlstmb_instr_group_id;

input                               umma_instr_uop_valid;
input                               umma_instr_uop_wg_cnt;
input [",$entry_id_bit_width-1,":0]                         umma_instr_uop_entry_id;

input                               umma_a_read_src_done;
input [",$entry_id_bit_width-1,":0]                         umma_a_entry_id;
input                               umma_meta_read_src_done;
input [",$entry_id_bit_width-1,":0]                         umma_meta_entry_id;
input                               umma_sfa_read_src_done;
input [",$entry_id_bit_width-1,":0]                         umma_sfa_entry_id;
input                               umma_sfb_selected_valid;
input [",$entry_id_bit_width-1,":0]                         umma_sfb_set_entry_id;

input                               umma_instr_0_wg_cnt;
input                               umma_instr_1_wg_cnt;
input                               umma_instr_2_wg_cnt;
input [",$group_id_bit_width-1,":0]                         umma_instr_0_group_id;
input [",$group_id_bit_width-1,":0]                         umma_instr_1_group_id;
input [",$group_id_bit_width-1,":0]                         umma_instr_2_group_id;
input                               umma_instr_0_aloc;
input                               umma_instr_1_aloc;
input                               umma_instr_2_aloc;
input                               umma_instr_0_sp;
input                               umma_instr_1_sp;
input                               umma_instr_2_sp;
input [",$bs_bit_width-1,":0]                         umma_instr_0_bs;
input [",$bs_bit_width-1,":0]                         umma_instr_1_bs;
input [",$bs_bit_width-1,":0]                         umma_instr_2_bs;

output                              umma_instr_0_mb_read_en;
output                              umma_instr_1_mb_read_en;
output                              umma_instr_2_mb_read_en;

output [",$uwf_class_number_m1,":0]                one_wg_waiting_fifo_mbshift_pop;
output [",$uwf_class_number_m1,":0]                two_wg_waiting_fifo_mbshift_pop;
output [",$uwf_class_number_m1,":0]                one_wg_waiting_fifo_ldlstmb_pop;
output [",$uwf_class_number_m1,":0]                two_wg_waiting_fifo_ldlstmb_pop;

// Per class full flag. The issue ctrl selects the bit of the instruction at the top of
// its instruction FIFO, because the ready handshake is evaluated one cycle before this
// module sees the instruction, i.e. before the group id on these ports is valid.
output [",$uwf_class_number_m1,":0]                one_wg_umma_waiting_fifo_full;
output [",$uwf_class_number_m1,":0]                two_wg_umma_waiting_fifo_full;

output                              umma_instr_0_dep_check_pass;
output                              umma_instr_1_dep_check_pass;
output                              umma_instr_2_dep_check_pass;

output                              waiting_fifo_idle;

//debug register
output [",$uwf_class_number_m1,":0]                one_wg_umma_waiting_fifo_empty;
output [",$uwf_class_number_m1,":0]                two_wg_umma_waiting_fifo_empty;
";

print "
localparam  MBSHIFT = ${opcode_bit_width}'d145;
localparam  UMMA    = ${opcode_bit_width}'d144;
localparam  LDLSTMB = ${opcode_bit_width}'d141;
localparam  TCMBAR  = ${opcode_bit_width}'d146;
";

print "
//class_id = {qppu_id,group_number[0]}. The odd and even shader groups of one QPPU
//share one waiting FIFO so they keep their issue order; the two parities are independent.
";
foreach my $entry (0..$entry_number_m1) {
print "
wire [",$uwf_class_id_bit_width-1,":0] umma_instr_${entry}_class_id = {umma_instr_${entry}_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"],umma_instr_${entry}_group_id[0]};
";
}

print "
wire [",$uwf_class_number_m1,":0] one_wg_waiting_fifo_mbshift_can_pop;
wire [",$uwf_class_number_m1,":0] two_wg_waiting_fifo_mbshift_can_pop;
wire [",$uwf_class_number_m1,":0] one_wg_waiting_fifo_ldlstmb_can_pop;
wire [",$uwf_class_number_m1,":0] two_wg_waiting_fifo_ldlstmb_can_pop;
";

print "
//UMMA issue to uop can be popped from waiting fifo
wire [",$uwf_class_number_m1,":0] one_wg_waiting_fifo_umma_can_pop;
wire [",$uwf_class_number_m1,":0] two_wg_waiting_fifo_umma_can_pop;
";

foreach my $wg (qw(one two)) {
foreach my $entry (0..$entry_number_m1) {
print "
wire [",$uwf_class_number_m1,":0] ${wg}_wg_umma_instr_${entry}_can_pop;
wire [",$uwf_class_number_m1,":0] ${wg}_wg_umma_instr_${entry}_mb_read_en_vector;
";
}
}

foreach my $wg (qw(one two)) {
foreach my $entry (0..$entry_number_m1) {
print "
wire ${wg}_wg_waiting_fifo_umma_instr_${entry}_can_pop = 1'b0";
foreach my $class (0..$uwf_class_number_m1) {
print "
                                       | ((umma_instr_${entry}_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"] == ",$qppu_id_bit_width,"'d",int($class / 2),") &
                                           (umma_instr_${entry}_group_id[0] == 1'd",$class % 2,") &
                                           ${wg}_wg_waiting_fifo_umma_can_pop[",$class,"])";
}
print ";
";
}
}

foreach my $wg (qw(one two)) {
foreach my $entry (0..2) {
print "
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag;";
if ($wg eq "one") {
   print "
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_set = (!umma_instr_${entry}_wg_cnt) & umma_a_read_src_done & (umma_a_entry_id == ${entry_id_bit_width}'d${entry});";
}else{
   print "
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_set = umma_instr_${entry}_wg_cnt & umma_a_read_src_done & (umma_a_entry_id == ${entry_id_bit_width}'d${entry});";
}
print "
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_clr = ${wg}_wg_waiting_fifo_umma_instr_${entry}_can_pop;
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_nxt = ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_set ? 1'b1 : ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_clr ? 1'b0 : ${wg}_wg_instr_${entry}_a_rd_mb_done_flag;
wire ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_reg_en = ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_set | ${wg}_wg_instr_${entry}_a_rd_mb_done_flag_clr;
gc_dren_reg #(1, {1'b0})
${wg}_wg_instr_${entry}_a_rd_mb_done_flag_reg(
    .out (${wg}_wg_instr_${entry}_a_rd_mb_done_flag), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_instr_${entry}_a_rd_mb_done_flag_reg_en),
    .in  (${wg}_wg_instr_${entry}_a_rd_mb_done_flag_nxt)
);

wire ${wg}_wg_instr_${entry}_a_rd_mb_done = umma_instr_${entry}_aloc ? ${wg}_wg_instr_${entry}_a_rd_mb_done_flag : 1'b1;

wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag;";
if ($wg eq "one") {
   print "
wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_set = (!umma_instr_${entry}_wg_cnt) & umma_meta_read_src_done & (umma_meta_entry_id == ${entry_id_bit_width}'d${entry});";
}else{
   print "
wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_set = umma_instr_${entry}_wg_cnt & umma_meta_read_src_done & (umma_meta_entry_id == ${entry_id_bit_width}'d${entry});";
}
print "
wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_clr = ${wg}_wg_waiting_fifo_umma_instr_${entry}_can_pop;
wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_nxt = ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_set ? 1'b1 : ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_clr ? 1'b0 : ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag;
wire ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_reg_en = ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_set | ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_clr;
gc_dren_reg #(1, {1'b0})
${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_reg(
    .out (${wg}_wg_instr_${entry}_meta_rd_mb_done_flag), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_reg_en),
    .in  (${wg}_wg_instr_${entry}_meta_rd_mb_done_flag_nxt)
);

wire ${wg}_wg_instr_${entry}_meta_rd_mb_done = umma_instr_${entry}_sp ? ${wg}_wg_instr_${entry}_meta_rd_mb_done_flag : 1'b1;

wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag;";
if ($wg eq "one") {
   print "
wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_set = (!umma_instr_${entry}_wg_cnt) & umma_sfa_read_src_done & (umma_sfa_entry_id == ${entry_id_bit_width}'d${entry});";
}else{
   print "
wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_set = umma_instr_${entry}_wg_cnt & umma_sfa_read_src_done & (umma_sfa_entry_id == ${entry_id_bit_width}'d${entry});";
}
print "
wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_clr = ${wg}_wg_waiting_fifo_umma_instr_${entry}_can_pop;
wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_nxt = ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_set ? 1'b1 : ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_clr ? 1'b0 : ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag;
wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_reg_en = ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_set | ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_clr;
gc_dren_reg #(1, {1'b0})
${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_reg(
    .out (${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_reg_en),
    .in  (${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag_nxt)
);

wire ${wg}_wg_instr_${entry}_sfa_rd_mb_done = (|umma_instr_${entry}_bs) ? ${wg}_wg_instr_${entry}_sfa_rd_mb_done_flag : 1'b1;

wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag;";
if ($wg eq "one") {
   print "
wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_set = (!umma_instr_${entry}_wg_cnt) & umma_sfb_selected_valid & (umma_sfb_set_entry_id == ${entry_id_bit_width}'d${entry});";
}else{
   print "
wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_set = umma_instr_${entry}_wg_cnt & umma_sfb_selected_valid & (umma_sfb_set_entry_id == ${entry_id_bit_width}'d${entry});";
}
print "
wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_clr = ${wg}_wg_waiting_fifo_umma_instr_${entry}_can_pop;
wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_nxt = ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_set ? 1'b1 : ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_clr ? 1'b0 : ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag;
wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_reg_en = ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_set | ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_clr;
gc_dren_reg #(1, {1'b0})
${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_reg(
    .out (${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_reg_en),
    .in  (${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag_nxt)
);

wire ${wg}_wg_instr_${entry}_sfb_rd_mb_done = (|umma_instr_${entry}_bs) ? ${wg}_wg_instr_${entry}_sfb_rd_mb_done_flag : 1'b1;
";
}
}


foreach my $wg (qw(one two)){
foreach my $class (0..$uwf_class_number_m1){
print "
wire ${wg}_wg_class_${class}_umma_waiting_fifo_empty;
wire ${wg}_wg_class_${class}_umma_waiting_fifo_valid = ~${wg}_wg_class_${class}_umma_waiting_fifo_empty;
wire [",$opcode_bit_width+$entry_id_bit_width-1,":0] ${wg}_wg_class_${class}_umma_waiting_fifo_output_info;
assign ${wg}_wg_waiting_fifo_umma_can_pop[",$class,"] =";
foreach my $entry (0..$entry_number_m1) {
print "
                                               ${wg}_wg_umma_instr_",$entry,"_can_pop[",$class,"] |";
}
print " 1'b0;
";
}
}

foreach my $wg (qw(one two)){
foreach my $class (0..$uwf_class_number_m1){
foreach my $entry (0..$entry_number_m1) {
print "
assign ${wg}_wg_umma_instr_",$entry,"_can_pop[",$class,"] = ${wg}_wg_class_",$class,"_umma_waiting_fifo_valid &
                                               (",${wg},"_wg_instr_",$entry,"_a_rd_mb_done & ",${wg},"_wg_instr_",$entry,"_meta_rd_mb_done &
                                                ",${wg},"_wg_instr_",$entry,"_sfa_rd_mb_done & ",${wg},"_wg_instr_",$entry,"_sfb_rd_mb_done) &
                                               (umma_instr_",$entry,"_class_id == ",$uwf_class_id_bit_width,"'d",$class,") &
                                               (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_output_info == {",$entry_id_bit_width,"'d",$entry,",UMMA});";
}
}
}

foreach my $entry (0..$entry_number_m1) {
print "
wire umma_instr_${entry}_dep_check_pass_set = umma_instr_${entry}_wg_cnt ? (|two_wg_umma_instr_${entry}_can_pop) : (|one_wg_umma_instr_${entry}_can_pop);
wire umma_instr_${entry}_dep_check_pass_clr = umma_instr_uop_valid & (umma_instr_uop_entry_id == ${entry_id_bit_width}'d${entry});
wire umma_instr_${entry}_dep_check_pass_nxt = umma_instr_${entry}_dep_check_pass_set ? 1'b1 : umma_instr_${entry}_dep_check_pass_clr ? 1'b0 : umma_instr_${entry}_dep_check_pass;

wire umma_instr_${entry}_dep_check_pass_reg_en = umma_instr_${entry}_dep_check_pass_set | umma_instr_${entry}_dep_check_pass_clr;
gc_dren_reg #(1, {1'b0})
umma_instr_${entry}_dep_check_pass_reg(
    .out (umma_instr_${entry}_dep_check_pass), 
    .clk (clk), .reset_(reset_),
    .en  (umma_instr_${entry}_dep_check_pass_reg_en),
    .in  (umma_instr_${entry}_dep_check_pass_nxt)
);
";
}

print "

//umma
wire one_wg_umma_instr_valid = umma_instr_valid & (!umma_instr_wg_cnt);
wire two_wg_umma_instr_valid = umma_instr_valid & umma_instr_wg_cnt;

//mbshift
wire one_wg_mbshift_instr_valid = mbshift_instr_valid & (!mbshift_instr_wg_cnt);
wire two_wg_mbshift_instr_valid = mbshift_instr_valid & mbshift_instr_wg_cnt;

//ldlstmb
wire one_wg_ldlstmb_instr_valid = ldlstmb_instr_valid & (!ldlstmb_instr_wg_cnt);
wire two_wg_ldlstmb_instr_valid = ldlstmb_instr_valid & ldlstmb_instr_wg_cnt;
";

print "
//class_id = {qppu_id,group_number[0]}, taken straight from the incoming instruction.
//It selects which waiting FIFO the instruction is pushed into and which FIFO full flag
//throttles the handshake back to the issue ctrl.
";

foreach my $wg (qw(one two)) {
foreach my $instr (qw(umma mbshift ldlstmb)) {
print "
wire [",$uwf_class_id_bit_width-1,":0] ${wg}_wg_${instr}_instr_class_id = {${instr}_instr_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"],${instr}_instr_group_id[0]};
";
}
}

print "
//MBSHIFT->UMMA chkdep check";
foreach my $wg (qw(one two)) {
foreach my $class (0..$uwf_class_number_m1) {
foreach my $qppu (0..3) {
   my $wg_sel = ($wg eq "one") ? "(!qppu2ppu_${qppu}_mbshift_wg_cnt)" : "(qppu2ppu_${qppu}_mbshift_wg_cnt)";
   print "
wire ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_dec = ${wg}_wg_waiting_fifo_mbshift_pop[${class}];
wire ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_inc = (qppu2ppu_${qppu}_mbshift_done & ${wg_sel} & 
                                                        (qppu2ppu_${qppu}_mbshift_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"] == ",$qppu_id_bit_width,"'d",int($class / 2),") &
                                                        (qppu2ppu_${qppu}_mbshift_group_id[0] == 1'd",$class % 2,"));
wire [$done_cnt_bit_width-1:0] ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_nxt = ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu} + ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_inc - ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_dec;
wire ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_reg_en = ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_inc | ${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_dec;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_reg(
    .out (${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_class_${class}_mbshift_done_cnt_${qppu}_nxt)
);
";
}
}
}

foreach my $wg (qw(one two)) {
foreach my $class (0..$uwf_class_number_m1) {
print "
assign ${wg}_wg_waiting_fifo_mbshift_can_pop[${class}] = (|${wg}_wg_class_${class}_mbshift_done_cnt_0) & 
                                         (|${wg}_wg_class_${class}_mbshift_done_cnt_1) & 
                                         (|${wg}_wg_class_${class}_mbshift_done_cnt_2) & 
                                         (|${wg}_wg_class_${class}_mbshift_done_cnt_3) ;
";
}
}

print "
//LDLSTMB->UMMA chkdep check";
foreach my $wg (qw(one two)) {
foreach my $class (0..$uwf_class_number_m1) {
foreach my $qppu (0..3) {
   my $wg_sel = ($wg eq "one") ? "(!qppu2ppu_${qppu}_ldlstmb_wg_cnt)" : "(qppu2ppu_${qppu}_ldlstmb_wg_cnt)";
   print "
wire ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_dec = ${wg}_wg_waiting_fifo_ldlstmb_pop[${class}];
wire ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc = (qppu2ppu_${qppu}_ldlstmb_done & ${wg_sel} & 
                                                        (qppu2ppu_${qppu}_ldlstmb_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"] == ",$qppu_id_bit_width,"'d",int($class / 2),") &
                                                        (qppu2ppu_${qppu}_ldlstmb_group_id[0] == 1'd",$class % 2,"));
wire [$done_cnt_bit_width-1:0] ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_nxt = ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu} + ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc - ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_dec;
wire ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg_en = ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc | ${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_dec;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg(
    .out (${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_class_${class}_ldlstmb_done_cnt_${qppu}_nxt)
);
";
}
}
}

foreach my $wg (qw(one two)) {
foreach my $class (0..$uwf_class_number_m1) {
print "
assign ${wg}_wg_waiting_fifo_ldlstmb_can_pop[${class}] = (|${wg}_wg_class_${class}_ldlstmb_done_cnt_0) & 
                                         (|${wg}_wg_class_${class}_ldlstmb_done_cnt_1) & 
                                         (|${wg}_wg_class_${class}_ldlstmb_done_cnt_2) & 
                                         (|${wg}_wg_class_${class}_ldlstmb_done_cnt_3) ;
";
}
}

print "
//1WG/2WG UMMA waiting FIFO push data. Only one of the three streams is valid per
//cycle because the issue ctrl arbiters allow at most one pop every two cycles.
wire [",$opcode_bit_width+$entry_id_bit_width-1,":0] one_wg_umma_waiting_fifo_info = one_wg_umma_instr_valid ? {umma_instr_entry_id,umma_instr_opcode} : 
                                                       one_wg_mbshift_instr_valid ? {",$entry_id_bit_width,"'d0,mbshift_instr_opcode} : 
                                                       one_wg_ldlstmb_instr_valid ? {",$entry_id_bit_width,"'d0,ldlstmb_instr_opcode} : ",$opcode_bit_width+$entry_id_bit_width,"'d0;

wire [",$opcode_bit_width+$entry_id_bit_width-1,":0] two_wg_umma_waiting_fifo_info = two_wg_umma_instr_valid ? {umma_instr_entry_id,umma_instr_opcode} : 
                                                       two_wg_mbshift_instr_valid ? {",$entry_id_bit_width,"'d0,mbshift_instr_opcode} : 
                                                       two_wg_ldlstmb_instr_valid ? {",$entry_id_bit_width,"'d0,ldlstmb_instr_opcode} : ",$opcode_bit_width+$entry_id_bit_width,"'d0;

wire [",$uwf_class_number_m1,":0] one_wg_umma_waiting_fifo_empty;
wire [",$uwf_class_number_m1,":0] two_wg_umma_waiting_fifo_empty;
";
foreach my $wg (qw(one two)) {
foreach my $class (0..$uwf_class_number_m1) {
print "
wire ${wg}_wg_class_${class}_umma_waiting_fifo_pop;
wire ${wg}_wg_class_${class}_umma_waiting_fifo_full;
assign ${wg}_wg_umma_waiting_fifo_full[",$class,"] = ${wg}_wg_class_${class}_umma_waiting_fifo_full;
assign ${wg}_wg_umma_waiting_fifo_empty[",$class,"] = ${wg}_wg_class_${class}_umma_waiting_fifo_empty;
wire ${wg}_wg_class_${class}_umma_waiting_fifo_push = ((",${wg},"_wg_umma_instr_valid & (",${wg},"_wg_umma_instr_class_id == ",$uwf_class_id_bit_width,"'d",$class,"))|
                                                     (",${wg},"_wg_mbshift_instr_valid & (",${wg},"_wg_mbshift_instr_class_id == ",$uwf_class_id_bit_width,"'d",$class,"))|
                                                     (",${wg},"_wg_ldlstmb_instr_valid & (",${wg},"_wg_ldlstmb_instr_class_id == ",$uwf_class_id_bit_width,"'d",$class,"))) & (!",${wg},"_wg_class_",$class,"_umma_waiting_fifo_full);

AQ_fifo_flopped #(
    .DWIDTH      (",$opcode_bit_width+$entry_id_bit_width,"),
    .DEPTH    (16)) //shared by the 8 shader groups of one class
${wg}_wg_class_${class}_umma_waiting_fifo(
   .clk       (clk), 
   .reset_    (reset_),
   // Outputs
   .outData   (${wg}_wg_class_${class}_umma_waiting_fifo_output_info),
   .full      (${wg}_wg_class_${class}_umma_waiting_fifo_full),
   .empty     (${wg}_wg_class_${class}_umma_waiting_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    (",${wg},"_wg_umma_waiting_fifo_info),
   .push      (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_push),
   .pop       (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_pop)
);

wire ${wg}_wg_class_${class}_umma_waiting_fifo_ldlstmb_pop = ${wg}_wg_waiting_fifo_ldlstmb_can_pop[",$class,"] & (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_output_info == {",$entry_id_bit_width,"'d0,LDLSTMB});
wire ${wg}_wg_class_${class}_umma_waiting_fifo_mbshift_pop = ${wg}_wg_waiting_fifo_mbshift_can_pop[",$class,"] & (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_output_info == {",$entry_id_bit_width,"'d0,MBSHIFT});
wire ${wg}_wg_class_${class}_umma_waiting_fifo_umma_pop = ${wg}_wg_waiting_fifo_umma_can_pop[",$class,"]; //mb data read done, then pop umma waiting fifo

assign ${wg}_wg_class_${class}_umma_waiting_fifo_pop = ${wg}_wg_class_${class}_umma_waiting_fifo_valid & 
                                      (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_mbshift_pop|",${wg},"_wg_class_",$class,"_umma_waiting_fifo_umma_pop|",${wg},"_wg_class_",$class,"_umma_waiting_fifo_ldlstmb_pop);
";
foreach my $entry (0..$entry_number_m1) {
print "
assign ${wg}_wg_umma_instr_",$entry,"_mb_read_en_vector[",$class,"] = ${wg}_wg_class_",$class,"_umma_waiting_fifo_valid & (",${wg},"_wg_class_",$class,"_umma_waiting_fifo_output_info == {",$entry_id_bit_width,"'d",$entry,",UMMA});";
}
print "
assign ${wg}_wg_waiting_fifo_ldlstmb_pop[",$class,"] = ${wg}_wg_class_",$class,"_umma_waiting_fifo_valid & ${wg}_wg_class_",$class,"_umma_waiting_fifo_ldlstmb_pop;
assign ${wg}_wg_waiting_fifo_mbshift_pop[",$class,"] = ${wg}_wg_class_",$class,"_umma_waiting_fifo_valid & ${wg}_wg_class_",$class,"_umma_waiting_fifo_mbshift_pop;
";
}
}

print "
";

foreach my $entry (0..$entry_number_m1) {
foreach my $wg (qw(one two)) {
print "
wire ${wg}_wg_umma_instr_${entry}_mb_read_en = 1'b0";
foreach my $class (0..$uwf_class_number_m1) {
print "
                                       | ((umma_instr_${entry}_group_id[",$uwf_class_msb,":",$uwf_class_lsb,"] == ",$qppu_id_bit_width,"'d",int($class / 2),") &
                                           (umma_instr_${entry}_group_id[0] == 1'd",$class % 2,") &
                                           ${wg}_wg_umma_instr_${entry}_mb_read_en_vector[",$class,"])";
}
print ";
";
}
print "
assign umma_instr_${entry}_mb_read_en = umma_instr_${entry}_wg_cnt ? two_wg_umma_instr_${entry}_mb_read_en : one_wg_umma_instr_${entry}_mb_read_en;
";
}

print "
";


print "
assign waiting_fifo_idle = (&one_wg_umma_waiting_fifo_empty) & (&two_wg_umma_waiting_fifo_empty);
";



print "
endmodule
";

print Standard_Footer();

