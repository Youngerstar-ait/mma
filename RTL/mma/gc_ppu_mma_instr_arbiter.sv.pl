use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;

print Standard_Header();

my $module_name="gc_ppu_mma_instr_arbiter";

print "
module ${module_name} (/*AUTOARG*/);

input                               clk;
input                               reset_;
input                               one_wg_instr_valid;
input [",$opcode_bit_width-1,":0]                         one_wg_instr_opcode;
input [",$instr_age_bit_width-1,":0]                        one_wg_instr_age;
input                               two_wg_instr_valid;
input [",$opcode_bit_width-1,":0]                         two_wg_instr_opcode;
input [",$instr_age_bit_width-1,":0]                        two_wg_instr_age;

output                              one_wg_instr_pop;
output                              two_wg_instr_pop;
";


print "
wire one_wg_win_conner = (one_wg_instr_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b11) & (two_wg_instr_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b00);
wire two_wg_win_conner = (two_wg_instr_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b11) & (one_wg_instr_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b00);
wire one_wg_win = one_wg_instr_age < two_wg_instr_age;
wire normal_win_wg_cnt = two_wg_win_conner ? 1'b1 : (one_wg_win_conner | one_wg_win) ? 1'b0 : 1'b1;
wire two_fifo_is_same_inst = (one_wg_instr_opcode == two_wg_instr_opcode) & one_wg_instr_valid & two_wg_instr_valid;
//two inst age are same, round-robin
wire two_fifo_is_same_age = (one_wg_instr_age == two_wg_instr_age) & one_wg_instr_valid & two_wg_instr_valid;
wire [1:0] round_robin_request = {two_wg_instr_valid,one_wg_instr_valid};
wire [1:0] round_robin_grant;
AQ_arbiter #(2) round_robin_arbiter (
                 .grant   (round_robin_grant  ) ,
                 .clk     (clk                ) ,
                 .reset_  (reset_             ) ,
                 .request (round_robin_request)
);

wire round_win_wg_cnt = round_robin_grant[1];
wire win_wg_cnt = two_fifo_is_same_age ? round_win_wg_cnt : normal_win_wg_cnt;

wire one_wg_instr_pop = (two_fifo_is_same_inst ? (win_wg_cnt == 1'b0) : 1'b1) & one_wg_instr_valid;
wire two_wg_instr_pop = (two_fifo_is_same_inst ? (win_wg_cnt == 1'b1) : 1'b1) & two_wg_instr_valid;
";

print "
`ifdef ASSERT_ON
arb_no_instr_valid_grant: assert property (@(posedge clk) (~one_wg_instr_valid & ~two_wg_instr_valid) |-> (~one_wg_instr_pop & ~two_wg_instr_pop));
arb_only_one_wg_instr_valid_grant: assert property (@(posedge clk) (one_wg_instr_valid & ~two_wg_instr_valid) |-> (one_wg_instr_pop & ~two_wg_instr_pop));
arb_only_two_wg_instr_valid_grant: assert property (@(posedge clk) (~one_wg_instr_valid & two_wg_instr_valid) |-> (~one_wg_instr_pop & two_wg_instr_pop));

arb_one_wg_small_age_grant: assert property (@(posedge clk) (two_fifo_is_same_inst & (one_wg_instr_age < two_wg_instr_age) & (~one_wg_win_conner) & (~two_wg_win_conner)) 
                                                             |-> (one_wg_instr_pop & ~two_wg_instr_pop));
arb_one_wg_corner_grant: assert property (@(posedge clk) (two_fifo_is_same_inst & one_wg_win_conner) |-> (one_wg_instr_pop & ~two_wg_instr_pop));
arb_two_wg_small_age_grant: assert property (@(posedge clk) (two_fifo_is_same_inst & (one_wg_instr_age > two_wg_instr_age) & (~two_wg_win_conner) & (~one_wg_win_conner)) 
                                                             |-> (~one_wg_instr_pop & two_wg_instr_pop));
arb_two_wg_corner_grant: assert property (@(posedge clk) (two_fifo_is_same_inst & two_wg_win_conner) |-> (~one_wg_instr_pop & two_wg_instr_pop));
//arb_not_same_inst: assert property (@(posedge clk) (one_wg_instr_valid & two_wg_instr_valid & (~two_fifo_is_same_inst)) |-> (one_wg_instr_pop & two_wg_instr_pop));

arb_one_wg_instr_same_age_grant: cover property (@(posedge clk) (two_fifo_is_same_age & two_fifo_is_same_inst & one_wg_instr_pop));
arb_two_wg_instr_same_age_grant: cover property (@(posedge clk) (two_fifo_is_same_age & two_fifo_is_same_inst & two_wg_instr_pop));
//arb_same_age_rr_grant: cover property (@(posedge clk) (two_fifo_is_same_age & two_fifo_is_same_inst) ##1 
//                                                      (two_fifo_is_same_age & two_fifo_is_same_inst & (round_win_wg_cnt == ~\$past(round_win_wg_cnt))) ##1
//                                                      (two_fifo_is_same_age & two_fifo_is_same_inst & (round_win_wg_cnt == ~\$past(round_win_wg_cnt))) ##1
//                                                      (two_fifo_is_same_age & two_fifo_is_same_inst & (round_win_wg_cnt == ~\$past(round_win_wg_cnt))) ##1
//                                                      (two_fifo_is_same_age & two_fifo_is_same_inst & (round_win_wg_cnt == ~\$past(round_win_wg_cnt))) 
//                                                      );
`endif
";

print "
endmodule
";

print Standard_Footer();

