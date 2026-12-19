

use strict vars;
use v_gen;
use flops;
use global_settings;
use chip_top_config;
use ppu_top_settings;
use chip_config;
use ppu_mma_ctrl_settings;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_depchk";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
  one_wg_all_instr_PC_plus_one,
  ppu_mma2cbctrl_tembar_req_PC_plus_one,
  ppu_id,
  two_wg_all_instr_local_bwg_id,
  one_wg_all_instr_local_bwg_id,  
`endif
/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"
`include \"chip_credit_num.svh\"
//`include \"gc_includes.vh\"
//`ifdef ASSERT_ON
//`include \"std_ovl_defines.h\"
//`endif
//`include \"AQShader.vh\"
//`include \"gc_sh_parameters.vh\"
//`include \"gc_sh_superscalar_parameters.vh\"
";

my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print"
input                               clk;
input                               reset_;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_UMMA_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBCTRL");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBCTRL_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "DPPUMMA_DONE");

print "
input                               dppu_mma2ppu_mma_tcmbar_arv_valid;
input dppu_mma2ppu_mma_tcmbar_info_t dppu_mma2ppu_mma_tcmbar_arv_info;

output                              tembar_arbiter_valid;
output [$bwg_id_bit_width-1:0]                              tembar_arbiter_local_bwg_id;
input                               tembar_ls_vbase_valid;
input [$ls_vbase_bit_width-1:0]                               tembar_ls_vbase;

input                               one_wg_all_fifo_empty;
input                               one_wg_all_instr_pop;
input [",$opcode_bit_width-1,":0]                         one_wg_all_instr_opcode;
input [",$group_number_bit_width-1,":0]                         one_wg_all_instr_group_number;
input [",$qppu_id_bit_width-1,":0]                         one_wg_all_instr_qppu_id;

`ifdef VIVANTE_DV_DEBUG
input [",$pc_width-1,":0]                         one_wg_all_instr_PC_plus_one;
input                               ppu_id;
input [$bwg_id_bit_width-1:0]                     two_wg_all_instr_local_bwg_id;
input [$bwg_id_bit_width-1:0]                     one_wg_all_instr_local_bwg_id;
`endif

input                               two_wg_all_fifo_empty;
input [",$opcode_bit_width-1,":0]                         two_wg_all_instr_opcode;

input [2:0]                         one_wg_umma_matrix_a_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    one_wg_umma_matrix_a_rd_vector;
input [2:0]                         one_wg_umma_matrix_meta_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    one_wg_umma_matrix_meta_rd_vector;
input [2:0]                         one_wg_umma_matrix_sfa_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    one_wg_umma_matrix_sfa_rd_vector;
input [2:0]                         one_wg_umma_matrix_sfb_rd_valid_vector;
input [3*",${mb_column_id_bit_width}+3,"-1:0]                    one_wg_umma_matrix_sfb_rd_vector;
input [2:0]                         one_wg_umma_matrix_d_wr_valid_vector;
input [3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:0]                    one_wg_umma_matrix_d_wr_vector;

input [2:0]                         two_wg_umma_matrix_a_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    two_wg_umma_matrix_a_rd_vector;
input [2:0]                         two_wg_umma_matrix_meta_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    two_wg_umma_matrix_meta_rd_vector;
input [2:0]                         two_wg_umma_matrix_sfa_rd_valid_vector;
input [3*${mb_column_id_bit_width}-1:0]                    two_wg_umma_matrix_sfa_rd_vector;
input [2:0]                         two_wg_umma_matrix_sfb_rd_valid_vector;
input [3*",${mb_column_id_bit_width}+3,"-1:0]                    two_wg_umma_matrix_sfb_rd_vector;
input [2:0]                         two_wg_umma_matrix_d_wr_valid_vector;
input [3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:0]                    two_wg_umma_matrix_d_wr_vector;

output                              one_wg_mbshift_war_chk_pass;
output                              two_wg_mbshift_war_chk_pass;
output                              one_wg_mbshift_raw_chk_pass;
output                              two_wg_mbshift_raw_chk_pass;

input [",$mb_addr_bit_width-1,":0]                        one_wg_all_instr_mbshift_mb_addr;
input [",$mb_addr_bit_width-1,":0]                        two_wg_all_instr_mbshift_mb_addr;

input [",$tcmbar_wg_mask_bit_width-1,":0]                        one_wg_all_instr_tcmbar_wg_mask;
input [",$wg_rank_width-1,":0]                        one_wg_all_instr_tcmbar_wg_rank;
input [",$tcmbar_addr_bit_width-1,":0]                        one_wg_all_instr_tcmbar_mbar_addr;
input                               one_wg_all_instr_tcmbar_multicast;
input [",$bwg_id_bit_width-1,":0]                         one_wg_all_instr_tcmbar_local_bwg_id;
input [",$qppu_id_bit_width-1,":0]                         one_wg_all_instr_tcmbar_qppu_id;
input [",$group_number_bit_width-1,":0]                         one_wg_all_instr_tcmbar_group_number;

output [",$twf_class_number_m1,":0]                         one_wg_tcmbar_waiting_fifo_full;
output                              dppu_mma2ppu_mma_tembar_arv_credit_local_ready;
output                              one_wg_umma_inst_info_fifo_ready;

output                              depchk_idle;

output                              one_wg_mbshift_qppu0_done_cnt_is_zero;
output                              one_wg_mbshift_qppu1_done_cnt_is_zero;
output                              one_wg_mbshift_qppu2_done_cnt_is_zero;
output                              one_wg_mbshift_qppu3_done_cnt_is_zero;
output                              two_wg_mbshift_qppu0_done_cnt_is_zero;
output                              two_wg_mbshift_qppu1_done_cnt_is_zero;
output                              two_wg_mbshift_qppu2_done_cnt_is_zero;
output                              two_wg_mbshift_qppu3_done_cnt_is_zero;

output                              one_wg_ldlstmb_qppu0_done_cnt_is_zero;
output                              one_wg_ldlstmb_qppu1_done_cnt_is_zero;
output                              one_wg_ldlstmb_qppu2_done_cnt_is_zero;
output                              one_wg_ldlstmb_qppu3_done_cnt_is_zero;
output                              two_wg_ldlstmb_qppu0_done_cnt_is_zero;
output                              two_wg_ldlstmb_qppu1_done_cnt_is_zero;
output                              two_wg_ldlstmb_qppu2_done_cnt_is_zero;
output                              two_wg_ldlstmb_qppu3_done_cnt_is_zero;
";

print "
localparam  MBSHIFT = ${opcode_bit_width}'d145;
localparam  UMMA    = ${opcode_bit_width}'d144;
localparam  LDLSTMB = ${opcode_bit_width}'d141;
localparam  TCMBAR  = ${opcode_bit_width}'d146;
";

print "
//UMMA->MBSHIFT
wire one_wg_fifo_top_is_mbshift = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == MBSHIFT);
wire two_wg_fifo_top_is_mbshift = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == MBSHIFT);
";

foreach my $wg (qw(one two)){
print "
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_mbshift_high_column = ${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] + ${mb_column_id_bit_width}'d7;

//matrixA read vector: MB addr
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_0_a_high_column = ${wg}_wg_umma_matrix_a_rd_vector[$mb_column_id_bit_width-1:0] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_1_a_high_column = ${wg}_wg_umma_matrix_a_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_2_a_high_column = ${wg}_wg_umma_matrix_a_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d7;

wire ${wg}_wg_mbshift_war_a_chk_pass_0 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_a_rd_vector[$mb_column_id_bit_width-1:0]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_0_a_high_column);
wire ${wg}_wg_mbshift_war_a_chk_pass_1 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_a_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_1_a_high_column);
wire ${wg}_wg_mbshift_war_a_chk_pass_2 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_a_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_2_a_high_column);

wire ${wg}_wg_mbshift_war_a_chk_pass = ${wg}_wg_fifo_top_is_mbshift & 
                                     (${wg}_wg_umma_matrix_a_rd_valid_vector[0] ? ${wg}_wg_mbshift_war_a_chk_pass_0 : 1'b1) &
                                     (${wg}_wg_umma_matrix_a_rd_valid_vector[1] ? ${wg}_wg_mbshift_war_a_chk_pass_1 : 1'b1) &
                                     (${wg}_wg_umma_matrix_a_rd_valid_vector[2] ? ${wg}_wg_mbshift_war_a_chk_pass_2 : 1'b1) ;

//matrixMeta read vector: MB addr
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_0_meta_high_column = ${wg}_wg_umma_matrix_meta_rd_vector[$mb_column_id_bit_width-1:0] + ${mb_column_id_bit_width}'d1;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_1_meta_high_column = ${wg}_wg_umma_matrix_meta_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d1;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_2_meta_high_column = ${wg}_wg_umma_matrix_meta_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d1;

wire ${wg}_wg_mbshift_war_meta_chk_pass_0 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_meta_rd_vector[$mb_column_id_bit_width-1:0]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_0_meta_high_column);
wire ${wg}_wg_mbshift_war_meta_chk_pass_1 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_meta_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_1_meta_high_column);
wire ${wg}_wg_mbshift_war_meta_chk_pass_2 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_meta_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_2_meta_high_column);

wire ${wg}_wg_mbshift_war_meta_chk_pass = ${wg}_wg_fifo_top_is_mbshift & 
                                     (${wg}_wg_umma_matrix_meta_rd_valid_vector[0] ? ${wg}_wg_mbshift_war_meta_chk_pass_0 : 1'b1) &
                                     (${wg}_wg_umma_matrix_meta_rd_valid_vector[1] ? ${wg}_wg_mbshift_war_meta_chk_pass_1 : 1'b1) &
                                     (${wg}_wg_umma_matrix_meta_rd_valid_vector[2] ? ${wg}_wg_mbshift_war_meta_chk_pass_2 : 1'b1) ;

//matrixSFA read vector: MB addr
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_0_sfa_high_column = ${wg}_wg_umma_matrix_sfa_rd_vector[$mb_column_id_bit_width-1:0] + ${mb_column_id_bit_width}'d3;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_1_sfa_high_column = ${wg}_wg_umma_matrix_sfa_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d3;
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_2_sfa_high_column = ${wg}_wg_umma_matrix_sfa_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width] + ${mb_column_id_bit_width}'d3;

wire ${wg}_wg_mbshift_war_sfa_chk_pass_0 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfa_rd_vector[$mb_column_id_bit_width-1:0]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_0_sfa_high_column);
wire ${wg}_wg_mbshift_war_sfa_chk_pass_1 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfa_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_1_sfa_high_column);
wire ${wg}_wg_mbshift_war_sfa_chk_pass_2 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfa_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_2_sfa_high_column);

wire ${wg}_wg_mbshift_war_sfa_chk_pass = ${wg}_wg_fifo_top_is_mbshift & 
                                     (${wg}_wg_umma_matrix_sfa_rd_valid_vector[0] ? ${wg}_wg_mbshift_war_sfa_chk_pass_0 : 1'b1) & 
                                     (${wg}_wg_umma_matrix_sfa_rd_valid_vector[1] ? ${wg}_wg_mbshift_war_sfa_chk_pass_1 : 1'b1) &
                                     (${wg}_wg_umma_matrix_sfa_rd_valid_vector[2] ? ${wg}_wg_mbshift_war_sfa_chk_pass_2 : 1'b1) ;

//matrixSFB read vector: MB addr
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_0_sfb_high_column = ${wg}_wg_umma_matrix_sfb_rd_vector[$mb_column_id_bit_width-1:0] + ${wg}_wg_umma_matrix_sfb_rd_vector[",${mb_column_id_bit_width}+3,"-1:$mb_column_id_bit_width];
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_1_sfb_high_column = ${wg}_wg_umma_matrix_sfb_rd_vector[",2*${mb_column_id_bit_width}+3,"-1:",${mb_column_id_bit_width}+3,"] + ${wg}_wg_umma_matrix_sfb_rd_vector[2*",${mb_column_id_bit_width}+3,"-1:",2*${mb_column_id_bit_width}+3,"];
wire [$mb_column_id_bit_width-1:0] ${wg}_wg_umma_matrix_2_sfb_high_column = ${wg}_wg_umma_matrix_sfb_rd_vector[",3*${mb_column_id_bit_width}+2*3,"-1:2*",${mb_column_id_bit_width}+3,"] + ${wg}_wg_umma_matrix_sfb_rd_vector[3*",${mb_column_id_bit_width}+3,"-1:",3*${mb_column_id_bit_width}+2*3,"];

wire ${wg}_wg_mbshift_war_sfb_chk_pass_0 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfb_rd_vector[$mb_column_id_bit_width-1:0]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_0_sfb_high_column);
wire ${wg}_wg_mbshift_war_sfb_chk_pass_1 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfb_rd_vector[2*$mb_column_id_bit_width-1:$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_1_sfb_high_column);
wire ${wg}_wg_mbshift_war_sfb_chk_pass_2 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_sfb_rd_vector[3*$mb_column_id_bit_width-1:2*$mb_column_id_bit_width]) | 
                                     (${wg}_wg_all_instr_mbshift_mb_addr[",$mb_column_id_bit_width-1,":0] > ${wg}_wg_umma_matrix_2_sfb_high_column);

wire ${wg}_wg_mbshift_war_sfb_chk_pass = ${wg}_wg_fifo_top_is_mbshift & 
                                     (${wg}_wg_umma_matrix_sfb_rd_valid_vector[0] ? ${wg}_wg_mbshift_war_sfb_chk_pass_0 : 1'b1) & 
                                     (${wg}_wg_umma_matrix_sfb_rd_valid_vector[1] ? ${wg}_wg_mbshift_war_sfb_chk_pass_1 : 1'b1) &
                                     (${wg}_wg_umma_matrix_sfb_rd_valid_vector[2] ? ${wg}_wg_mbshift_war_sfb_chk_pass_2 : 1'b1) ;

assign ${wg}_wg_mbshift_war_chk_pass = ${wg}_wg_mbshift_war_a_chk_pass & ${wg}_wg_mbshift_war_meta_chk_pass & ${wg}_wg_mbshift_war_sfa_chk_pass & ${wg}_wg_mbshift_war_sfb_chk_pass;

//matrixD write vector: N size,MB addr, use umma inst cnt to limit mbshift issue
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_0_d_high_column = ${wg}_wg_umma_matrix_d_wr_vector[$mb_column_id_bit_width-1:0] + (${wg}_wg_umma_matrix_d_wr_vector[",${mb_column_id_bit_width}+${n_size_bit_width},"-1:$mb_column_id_bit_width]<<3) - ${mb_column_id_bit_width}'b1;
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_1_d_high_column = ${wg}_wg_umma_matrix_d_wr_vector[",2*${mb_column_id_bit_width}+${n_size_bit_width},"-1:",${mb_column_id_bit_width}+${n_size_bit_width},"] + (${wg}_wg_umma_matrix_d_wr_vector[2*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:",2*${mb_column_id_bit_width}+${n_size_bit_width},"]<<3) - ${mb_column_id_bit_width}'b1;
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_2_d_high_column = ${wg}_wg_umma_matrix_d_wr_vector[",3*${mb_column_id_bit_width}+2*${n_size_bit_width},"-1:2*",${mb_column_id_bit_width}+${n_size_bit_width},"] + (${wg}_wg_umma_matrix_d_wr_vector[3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:",3*${mb_column_id_bit_width}+2*${n_size_bit_width},"]<<3) - ${mb_column_id_bit_width}'b1;

wire ${wg}_wg_mbshift_raw_chk_pass_0 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_d_wr_vector[${mb_column_id_bit_width}-1:0]) | 
                                   (${wg}_wg_all_instr_mbshift_mb_addr[${mb_column_id_bit_width}-1:0] > ${wg}_wg_umma_matrix_0_d_high_column);
wire ${wg}_wg_mbshift_raw_chk_pass_1 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_d_wr_vector[",2*${mb_column_id_bit_width}+${n_size_bit_width},"-1:",${mb_column_id_bit_width}+${n_size_bit_width},"]) | 
                                   (${wg}_wg_all_instr_mbshift_mb_addr[${mb_column_id_bit_width}-1:0] > ${wg}_wg_umma_matrix_1_d_high_column);
wire ${wg}_wg_mbshift_raw_chk_pass_2 = (${wg}_wg_mbshift_high_column < ${wg}_wg_umma_matrix_d_wr_vector[",3*${mb_column_id_bit_width}+2*${n_size_bit_width},"-1:2*",${mb_column_id_bit_width}+${n_size_bit_width},"]) | 
                                   (${wg}_wg_all_instr_mbshift_mb_addr[${mb_column_id_bit_width}-1:0] > ${wg}_wg_umma_matrix_2_d_high_column);

assign ${wg}_wg_mbshift_raw_chk_pass = ${wg}_wg_fifo_top_is_mbshift & 
                                     (${wg}_wg_umma_matrix_d_wr_valid_vector[0] ? ${wg}_wg_mbshift_raw_chk_pass_0 : 1'b1) & //matrix_d_rd_valid indicate whether umma is valid
                                     (${wg}_wg_umma_matrix_d_wr_valid_vector[1] ? ${wg}_wg_mbshift_raw_chk_pass_1 : 1'b1) &
                                     (${wg}_wg_umma_matrix_d_wr_valid_vector[2] ? ${wg}_wg_mbshift_raw_chk_pass_2 : 1'b1);
";
}


print "
//TCMBAR chkdep check
//The 1WG waiting FIFO is split per class, so the done counters are split per
//class too: an instruction may only be released by completions that belong to
//its own class, otherwise one class would consume another class's credits.
";

print "
wire two_wg_umma_inst_done;
wire two_wg_ldlstmb_inst_done;
wire two_wg_mbshift_inst_done;
wire one_wg_tcmbar_waiting_fifo_tcmbar_pop;
wire two_wg_tcmbar_waiting_fifo_tcmbar_pop;
";

#forward declarations: the per-class done counters decrement on the per-class
#pop, and the pops themselves need the done counters, so declare the pop nets
#before the counters are generated.
foreach my $class (0..$twf_class_number_m1) {
print "
wire one_wg_class_${class}_umma_pop;
wire one_wg_class_${class}_mbshift_pop;
wire one_wg_class_${class}_ldlstmb_pop;
wire one_wg_class_${class}_tcmbar_pop;
";
}

print "
wire one_wg_umma_done_cnt_dec = one_wg_class_0_umma_pop | one_wg_class_1_umma_pop | one_wg_class_2_umma_pop | one_wg_class_3_umma_pop |
                                one_wg_class_4_umma_pop | one_wg_class_5_umma_pop | one_wg_class_6_umma_pop | one_wg_class_7_umma_pop ;
";

foreach my $qppu (qw(0 1 2 3)) {
   print "
wire one_wg_umma_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_umma_uop_done & (!qppu2ppu_${qppu}_umma_wg_cnt) & qppu2ppu_${qppu}_umma_uop_is_last;
wire [$done_cnt_bit_width-1:0] one_wg_umma_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] one_wg_umma_done_cnt_${qppu}_nxt = one_wg_umma_done_cnt_${qppu} + one_wg_umma_done_cnt_${qppu}_inc - one_wg_umma_done_cnt_dec;
wire one_wg_umma_done_cnt_${qppu}_reg_en = one_wg_umma_done_cnt_${qppu}_inc | one_wg_umma_done_cnt_dec;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
one_wg_umma_done_cnt_${qppu}_reg(
    .out (one_wg_umma_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (one_wg_umma_done_cnt_${qppu}_reg_en),
    .in  (one_wg_umma_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
one_wg_umma_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&one_wg_umma_done_cnt_${qppu}) |-> (!one_wg_umma_done_cnt_${qppu}_inc)));
one_wg_umma_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|one_wg_umma_done_cnt_${qppu})) |-> (!one_wg_umma_done_cnt_dec)));
`endif
";
}

print "
wire one_wg_umma_inst_done = (|one_wg_umma_done_cnt_0) & 
                             (|one_wg_umma_done_cnt_1) & 
                             (|one_wg_umma_done_cnt_2) & 
                             (|one_wg_umma_done_cnt_3) ;

wire [2:0] one_wg_umma_inst_in_class_id = {one_wg_all_instr_qppu_id,one_wg_all_instr_group_number[0]};//class id
wire [2:0] one_wg_umma_inst_out_class_id;
wire one_wg_umma_inst_info_fifo_full;
wire one_wg_umma_inst_info_fifo_empty;
wire one_wg_umma_inst_info_fifo_push = one_wg_all_instr_pop & (one_wg_all_instr_opcode == UMMA) & (!one_wg_umma_inst_info_fifo_full);
wire one_wg_umma_inst_info_fifo_pop = one_wg_umma_inst_done & (!one_wg_umma_inst_info_fifo_empty);
assign one_wg_umma_inst_info_fifo_ready = ~one_wg_umma_inst_info_fifo_full;

AQ_fifo_flopped #(
    .DWIDTH   (3),
    .DEPTH    (5))
one_wg_umma_inst_info_fifo(
   .clk       (clk), 
   .reset_    (reset_),
   // Outputs
   .outData   (one_wg_umma_inst_out_class_id),
   .full      (one_wg_umma_inst_info_fifo_full),
   .empty     (one_wg_umma_inst_info_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    (one_wg_umma_inst_in_class_id),
   .push      (one_wg_umma_inst_info_fifo_push),
   .pop       (one_wg_umma_inst_info_fifo_pop)
);
";

foreach my $class (0..$twf_class_number_m1) {
foreach my $qppu (qw(0 1 2 3)) {
   my $inc_mbshift = "(qppu2ppu_${qppu}_mbshift_done & (!qppu2ppu_${qppu}_mbshift_wg_cnt) & ({qppu2ppu_${qppu}_mbshift_group_id[5:4],qppu2ppu_${qppu}_mbshift_group_id[0]} == 3'd${class}))";
   my $inc_ldlstmb = "(qppu2ppu_${qppu}_ldlstmb_done & (!qppu2ppu_${qppu}_ldlstmb_wg_cnt) & ({qppu2ppu_${qppu}_ldlstmb_group_id[5:4],qppu2ppu_${qppu}_ldlstmb_group_id[0]} == 3'd${class}))";
   print "
wire one_wg_class_${class}_mbshift_done_cnt_${qppu}_inc = ${inc_mbshift};
wire [$done_cnt_bit_width-1:0] one_wg_class_${class}_mbshift_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] one_wg_class_${class}_mbshift_done_cnt_${qppu}_nxt = one_wg_class_${class}_mbshift_done_cnt_${qppu} + one_wg_class_${class}_mbshift_done_cnt_${qppu}_inc - one_wg_class_${class}_mbshift_pop;
wire one_wg_class_${class}_mbshift_done_cnt_${qppu}_reg_en = ${inc_mbshift} | one_wg_class_${class}_mbshift_pop;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
one_wg_class_${class}_mbshift_done_cnt_${qppu}_reg(
    .out (one_wg_class_${class}_mbshift_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (one_wg_class_${class}_mbshift_done_cnt_${qppu}_reg_en),
    .in  (one_wg_class_${class}_mbshift_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
one_wg_class_${class}_mbshift_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&one_wg_class_${class}_mbshift_done_cnt_${qppu}) |-> (!one_wg_class_${class}_mbshift_done_cnt_${qppu}_inc)));
one_wg_class_${class}_mbshift_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|one_wg_class_${class}_mbshift_done_cnt_${qppu})) |-> (!one_wg_class_${class}_mbshift_pop)));
`endif

wire one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc = ${inc_ldlstmb};
wire [$done_cnt_bit_width-1:0] one_wg_class_${class}_ldlstmb_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_nxt = one_wg_class_${class}_ldlstmb_done_cnt_${qppu} + one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc - one_wg_class_${class}_ldlstmb_pop;
wire one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg_en = ${inc_ldlstmb} | one_wg_class_${class}_ldlstmb_pop;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg(
    .out (one_wg_class_${class}_ldlstmb_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_reg_en),
    .in  (one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&one_wg_class_${class}_ldlstmb_done_cnt_${qppu}) |-> (!one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_inc)));
one_wg_class_${class}_ldlstmb_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|one_wg_class_${class}_ldlstmb_done_cnt_${qppu})) |-> (!one_wg_class_${class}_ldlstmb_pop)));
`endif
";
}
}


foreach my $qppu (qw(0 1 2 3)) {
   print "
wire two_wg_umma_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_umma_uop_done & (qppu2ppu_${qppu}_umma_wg_cnt) & qppu2ppu_${qppu}_umma_uop_is_last;
wire [$done_cnt_bit_width-1:0] two_wg_umma_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] two_wg_umma_done_cnt_${qppu}_nxt = two_wg_umma_done_cnt_${qppu} + two_wg_umma_done_cnt_${qppu}_inc - ppu_mma2dppu_mma_umma_done;
wire two_wg_umma_done_cnt_${qppu}_reg_en = two_wg_umma_done_cnt_${qppu}_inc | ppu_mma2dppu_mma_umma_done;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
two_wg_umma_done_cnt_${qppu}_reg(
    .out (two_wg_umma_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (two_wg_umma_done_cnt_${qppu}_reg_en),
    .in  (two_wg_umma_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
two_wg_umma_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&two_wg_umma_done_cnt_${qppu}) |-> (!two_wg_umma_done_cnt_${qppu}_inc)));
two_wg_umma_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|two_wg_umma_done_cnt_${qppu})) |-> (!ppu_mma2dppu_mma_umma_done)));
`endif
";
}

foreach my $qppu (qw(0 1 2 3)) {
   print "
wire two_wg_mbshift_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_mbshift_done & qppu2ppu_${qppu}_mbshift_wg_cnt;
wire [$done_cnt_bit_width-1:0] two_wg_mbshift_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] two_wg_mbshift_done_cnt_${qppu}_nxt = two_wg_mbshift_done_cnt_${qppu} + two_wg_mbshift_done_cnt_${qppu}_inc - ppu_mma2dppu_mma_mbshift_done;
wire two_wg_mbshift_done_cnt_${qppu}_reg_en = two_wg_mbshift_done_cnt_${qppu}_inc | ppu_mma2dppu_mma_mbshift_done;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
two_wg_mbshift_done_cnt_${qppu}_reg(
    .out (two_wg_mbshift_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (two_wg_mbshift_done_cnt_${qppu}_reg_en),
    .in  (two_wg_mbshift_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
two_wg_mbshift_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&two_wg_mbshift_done_cnt_${qppu}) |-> (!two_wg_mbshift_done_cnt_${qppu}_inc)));
two_wg_mbshift_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|two_wg_mbshift_done_cnt_${qppu})) |-> (!ppu_mma2dppu_mma_mbshift_done)));
`endif
";
}

foreach my $qppu (qw(0 1 2 3)) {
   print "
wire two_wg_ldlstmb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_ldlstmb_done & qppu2ppu_${qppu}_ldlstmb_wg_cnt;
wire [$done_cnt_bit_width-1:0] two_wg_ldlstmb_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] two_wg_ldlstmb_done_cnt_${qppu}_nxt = two_wg_ldlstmb_done_cnt_${qppu} + two_wg_ldlstmb_done_cnt_${qppu}_inc - ppu_mma2dppu_mma_ldlstmb_done;
wire two_wg_ldlstmb_done_cnt_${qppu}_reg_en = two_wg_ldlstmb_done_cnt_${qppu}_inc | ppu_mma2dppu_mma_ldlstmb_done;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
two_wg_ldlstmb_done_cnt_${qppu}_reg(
    .out (two_wg_ldlstmb_done_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (two_wg_ldlstmb_done_cnt_${qppu}_reg_en),
    .in  (two_wg_ldlstmb_done_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
two_wg_ldlstmb_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&two_wg_ldlstmb_done_cnt_${qppu}) |-> (!two_wg_ldlstmb_done_cnt_${qppu}_inc)));
two_wg_ldlstmb_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|two_wg_ldlstmb_done_cnt_${qppu})) |-> (!ppu_mma2dppu_mma_ldlstmb_done)));
`endif
";
}

print "
assign two_wg_umma_inst_done = (|two_wg_umma_done_cnt_0) & 
                               (|two_wg_umma_done_cnt_1) & 
                               (|two_wg_umma_done_cnt_2) & 
                               (|two_wg_umma_done_cnt_3) ;

assign two_wg_ldlstmb_inst_done = (|two_wg_ldlstmb_done_cnt_0) & 
                                  (|two_wg_ldlstmb_done_cnt_1) & 
                                  (|two_wg_ldlstmb_done_cnt_2) & 
                                  (|two_wg_ldlstmb_done_cnt_3) ;

assign two_wg_mbshift_inst_done = (|two_wg_mbshift_done_cnt_0) & 
                                  (|two_wg_mbshift_done_cnt_1) & 
                                  (|two_wg_mbshift_done_cnt_2) & 
                                  (|two_wg_mbshift_done_cnt_3) ;

//umma
assign ppu_mma2dppu_mma_umma_done = two_wg_umma_inst_done;
//mbshift
assign ppu_mma2dppu_mma_mbshift_done = two_wg_mbshift_inst_done;
//ldlstmb
assign ppu_mma2dppu_mma_ldlstmb_done = two_wg_ldlstmb_inst_done;
";

# Per-class 1WG state. Each class FIFO owns its own done counters, its own
# completion-pop and its own TCMBAR payload FIFO, so no class can consume
# credits or payload that belong to another class.
foreach my $class (0..$twf_class_number_m1) {
print "
wire one_wg_class_${class}_umma_inst_done    = one_wg_umma_inst_info_fifo_pop & (one_wg_umma_inst_out_class_id == 3'd${class});
wire one_wg_class_${class}_mbshift_inst_done = (|one_wg_class_${class}_mbshift_done_cnt_0) & (|one_wg_class_${class}_mbshift_done_cnt_1) &
                                               (|one_wg_class_${class}_mbshift_done_cnt_2) & (|one_wg_class_${class}_mbshift_done_cnt_3);
wire one_wg_class_${class}_ldlstmb_inst_done = (|one_wg_class_${class}_ldlstmb_done_cnt_0) & (|one_wg_class_${class}_ldlstmb_done_cnt_1) &
                                               (|one_wg_class_${class}_ldlstmb_done_cnt_2) & (|one_wg_class_${class}_ldlstmb_done_cnt_3);

wire one_wg_class_${class}_tcmbar_waiting_fifo_empty;
wire one_wg_class_${class}_tcmbar_waiting_fifo_valid = ~one_wg_class_${class}_tcmbar_waiting_fifo_empty;
wire [$opcode_bit_width-1:0] one_wg_class_${class}_waiting_fifo_instr_opcode;

assign one_wg_class_${class}_umma_pop    = one_wg_class_${class}_tcmbar_waiting_fifo_valid & (one_wg_class_${class}_waiting_fifo_instr_opcode == UMMA)    & one_wg_class_${class}_umma_inst_done;
assign one_wg_class_${class}_mbshift_pop = one_wg_class_${class}_tcmbar_waiting_fifo_valid & (one_wg_class_${class}_waiting_fifo_instr_opcode == MBSHIFT) & one_wg_class_${class}_mbshift_inst_done;
assign one_wg_class_${class}_ldlstmb_pop = one_wg_class_${class}_tcmbar_waiting_fifo_valid & (one_wg_class_${class}_waiting_fifo_instr_opcode == LDLSTMB) & one_wg_class_${class}_ldlstmb_inst_done;
";
}

foreach my $qppu (qw(0 1 2 3)) {
   my $even = $qppu * 2;
   my $odd  = $qppu * 2 + 1;
   print "
wire one_wg_umma_qppu${qppu}_done_cnt_is_zero;
wire one_wg_mbshift_qppu${qppu}_done_cnt_is_zero;
wire one_wg_ldlstmb_qppu${qppu}_done_cnt_is_zero;
wire two_wg_umma_qppu${qppu}_done_cnt_is_zero;
wire two_wg_mbshift_qppu${qppu}_done_cnt_is_zero;
wire two_wg_ldlstmb_qppu${qppu}_done_cnt_is_zero;

assign one_wg_umma_qppu${qppu}_done_cnt_is_zero = one_wg_umma_done_cnt_${qppu} == ${done_cnt_bit_width}'d0;
assign one_wg_mbshift_qppu${qppu}_done_cnt_is_zero = (one_wg_class_${even}_mbshift_done_cnt_${qppu} == ${done_cnt_bit_width}'d0) &
                                                   (one_wg_class_${odd}_mbshift_done_cnt_${qppu}  == ${done_cnt_bit_width}'d0);
assign one_wg_ldlstmb_qppu${qppu}_done_cnt_is_zero = (one_wg_class_${even}_ldlstmb_done_cnt_${qppu} == ${done_cnt_bit_width}'d0) &
                                                   (one_wg_class_${odd}_ldlstmb_done_cnt_${qppu}  == ${done_cnt_bit_width}'d0);
assign two_wg_umma_qppu${qppu}_done_cnt_is_zero = two_wg_umma_done_cnt_${qppu} == ${done_cnt_bit_width}'d0;
assign two_wg_mbshift_qppu${qppu}_done_cnt_is_zero = two_wg_mbshift_done_cnt_${qppu} == ${done_cnt_bit_width}'d0;
assign two_wg_ldlstmb_qppu${qppu}_done_cnt_is_zero = two_wg_ldlstmb_done_cnt_${qppu} == ${done_cnt_bit_width}'d0;
";
}


print "
//1WG TCMBAR waiting FIFO, one per class
//class_id = {qppu_id, group_number[0]} selects the FIFO an instruction is pushed
//into. Same-class instructions keep their issue order; different classes are
//independent queues that are merged later by the round robin arbiters.
wire [",$twf_class_id_bit_width-1,":0] one_wg_tcmbar_instr_class_id = {one_wg_all_instr_qppu_id,one_wg_all_instr_group_number[0]};
";

#declare the per-class payload wires up front: the class FIFOs below drive them,
#but the arbitration logic that consumes them is generated first.
print "
wire [",$twf_class_number_m1,":0] one_wg_tcmbar_waiting_fifo_full_vec;
assign one_wg_tcmbar_waiting_fifo_full = one_wg_tcmbar_waiting_fifo_full_vec;

//The single 1WG waiting FIFO was split into one FIFO per class, so the aggregated
//empty/full view is the AND of the per-class empties. depchk_idle only needs to know
//that no class still holds a pending instruction or a pending tcmbar payload.
wire [",$twf_class_number_m1,":0] one_wg_tcmbar_waiting_fifo_empty_vec;
wire one_wg_tcmbar_waiting_fifo_empty = (&one_wg_tcmbar_waiting_fifo_empty_vec);

//TCMBAR payload is replicated per class so that a payload is always consumed by
//the class that owns the corresponding waiting FIFO entry.
dppu_mma2ppu_mma_tcmbar_info_t one_wg_tcmbar_instr_in_info;
assign one_wg_tcmbar_instr_in_info.wg_mask      = one_wg_all_instr_tcmbar_wg_mask;
assign one_wg_tcmbar_instr_in_info.wg_rank      = one_wg_all_instr_tcmbar_wg_rank;
assign one_wg_tcmbar_instr_in_info.mbar_addr    = one_wg_all_instr_tcmbar_mbar_addr;
assign one_wg_tcmbar_instr_in_info.multicast    = one_wg_all_instr_tcmbar_multicast;
assign one_wg_tcmbar_instr_in_info.group_number = one_wg_all_instr_tcmbar_group_number;
assign one_wg_tcmbar_instr_in_info.qppu_id      = one_wg_all_instr_tcmbar_qppu_id;
assign one_wg_tcmbar_instr_in_info.local_bwg_id = one_wg_all_instr_tcmbar_local_bwg_id;
`ifdef VIVANTE_DV_DEBUG
assign one_wg_tcmbar_instr_in_info.PC_plus_one  = one_wg_all_instr_PC_plus_one;
`endif

dppu_mma2ppu_mma_tcmbar_info_t one_wg_tcmbar_waiting_fifo_in_info;
assign one_wg_tcmbar_waiting_fifo_in_info = (one_wg_all_instr_pop & (one_wg_all_instr_opcode == TCMBAR)) ? one_wg_tcmbar_instr_in_info : 'd0;
";

foreach my $class (0..$twf_class_number_m1) {
print "
wire one_wg_class_${class}_tcmbar_waiting_fifo_full;
wire one_wg_class_${class}_tcmbar_waiting_fifo_pop = one_wg_class_${class}_umma_pop | one_wg_class_${class}_mbshift_pop | one_wg_class_${class}_ldlstmb_pop | one_wg_class_${class}_tcmbar_pop;
wire one_wg_class_${class}_tcmbar_waiting_fifo_push = one_wg_all_instr_pop & (one_wg_tcmbar_instr_class_id == ${twf_class_id_bit_width}'d${class});

dppu_mma2ppu_mma_tcmbar_info_t one_wg_class_${class}_tcmbar_instr_out_info;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] one_wg_class_${class}_tcmbar_instr_out_PC_plus_one;
wire [$bwg_id_bit_width-1:0] one_wg_class_${class}_all_instr_local_bwg_id;
`endif

AQ_fifo_flopped #(
`ifdef VIVANTE_DV_DEBUG
    .DWIDTH   (",$bwg_id_bit_width+$pc_width+$opcode_bit_width,"+\$bits\(dppu_mma2ppu_mma_tcmbar_info_t)),
`else
    .DWIDTH   (",$opcode_bit_width,"+\$bits\(dppu_mma2ppu_mma_tcmbar_info_t)),
`endif
    .DEPTH    (16))
one_wg_class_${class}_tcmbar_waiting_fifo(
   .clk       (clk), 
   .reset_    (reset_),
   // Outputs
`ifdef VIVANTE_DV_DEBUG
   .outData   ({one_wg_class_${class}_all_instr_local_bwg_id,one_wg_class_${class}_tcmbar_instr_out_PC_plus_one,one_wg_class_${class}_tcmbar_instr_out_info,one_wg_class_${class}_waiting_fifo_instr_opcode}),
`else
   .outData   ({one_wg_class_${class}_tcmbar_instr_out_info,one_wg_class_${class}_waiting_fifo_instr_opcode}),
`endif
   .full      (one_wg_class_${class}_tcmbar_waiting_fifo_full),
   .empty     (one_wg_class_${class}_tcmbar_waiting_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
`ifdef VIVANTE_DV_DEBUG
   .inData    ({one_wg_all_instr_local_bwg_id,one_wg_all_instr_PC_plus_one,one_wg_tcmbar_waiting_fifo_in_info,one_wg_all_instr_opcode}),
`else
   .inData    ({one_wg_tcmbar_waiting_fifo_in_info,one_wg_all_instr_opcode}),
`endif   
   .push      (one_wg_class_${class}_tcmbar_waiting_fifo_push),
   .pop       (one_wg_class_${class}_tcmbar_waiting_fifo_pop)
);

assign one_wg_tcmbar_waiting_fifo_full_vec[${class}] = one_wg_class_${class}_tcmbar_waiting_fifo_full;
assign one_wg_tcmbar_waiting_fifo_empty_vec[${class}] = one_wg_class_${class}_tcmbar_waiting_fifo_empty;
";
}

print "
//two-level TCMBAR arbitration
//level 1: pick one 1WG class (round robin among the 8 class FIFOs)
//level 2: round robin between that 1WG winner and the 2WG request
wire one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp;
wire two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp;

wire tembar_arbiter_issue_cnt;//2 cycle issue one tembar inst
wire tembar_arbiter_issue_cnt_nxt = tembar_arbiter_issue_cnt + 1'b1;
wire tembar_arbiter_issue_cnt_reg_en = one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp | one_wg_tcmbar_waiting_fifo_tcmbar_pop | two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp | two_wg_tcmbar_waiting_fifo_tcmbar_pop;

gc_dren_reg #(1, {1'b0})
tembar_arbiter_issue_cnt_reg(
    .out (tembar_arbiter_issue_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (tembar_arbiter_issue_cnt_reg_en),
    .in  (tembar_arbiter_issue_cnt_nxt)
);

wire ppu2cbctrl_tcmbar_req_ready;
wire two_wg_tcmbar_instr_can_issue = dppu_mma2ppu_mma_tcmbar_arv_valid & (tembar_arbiter_issue_cnt == 2'd0);
wire two_wg_tcmbar_arv_valid = two_wg_tcmbar_instr_can_issue & ppu2cbctrl_tcmbar_req_ready;
";
foreach my $class (0..$twf_class_number_m1) {
print "
wire one_wg_class_${class}_tcmbar_pop_rdy = one_wg_class_${class}_tcmbar_waiting_fifo_valid & (one_wg_class_${class}_waiting_fifo_instr_opcode == TCMBAR);
wire one_wg_class_${class}_tcmbar_arv_req = one_wg_class_${class}_tcmbar_pop_rdy & ppu2cbctrl_tcmbar_req_ready & (tembar_arbiter_issue_cnt == 2'd0);";
}

print "

wire [",$twf_class_number_m1,":0] one_wg_tcmbar_class_request = {";
foreach my $class (reverse 0..$twf_class_number_m1) {
   print "one_wg_class_${class}_tcmbar_arv_req";
   print (($class == 0) ? "" : ",");
}
print "};
wire [",$twf_class_number_m1,":0] one_wg_tcmbar_class_grant;
AQ_arbiter #($twf_class_number) u_tcmbar_1wg_class_arbiter (
                 .grant   (one_wg_tcmbar_class_grant) ,
                 .clk     (clk)                      ,
                 .reset_  (reset_                    ) ,
                 .request (one_wg_tcmbar_class_request)
);

wire one_wg_tcmbar_arv_valid = (|one_wg_tcmbar_class_grant);
wire [1:0] round_robin_request = {two_wg_tcmbar_arv_valid,one_wg_tcmbar_arv_valid};
wire [1:0] round_robin_grant;
AQ_arbiter #(2) tcmbar_round_robin_arbiter (
                 .grant   (round_robin_grant  ) ,
                 .clk     (clk                ) ,
                 .reset_  (reset_             ) ,
                 .request (round_robin_request)
);

//the winning class is the granted one; the sg_id and TCMBAR payload must be taken
//from that class, not from a fixed position in a single shared FIFO.
wire [",$twf_class_id_bit_width-1,":0] one_wg_tcmbar_win_class_id_temp;
assign one_wg_tcmbar_win_class_id_temp = one_wg_tcmbar_class_grant[0] ? ${twf_class_id_bit_width}'d0  :
                                         one_wg_tcmbar_class_grant[1] ? ${twf_class_id_bit_width}'d1  :
                                         one_wg_tcmbar_class_grant[2] ? ${twf_class_id_bit_width}'d2  :
                                         one_wg_tcmbar_class_grant[3] ? ${twf_class_id_bit_width}'d3  :
                                         one_wg_tcmbar_class_grant[4] ? ${twf_class_id_bit_width}'d4  :
                                         one_wg_tcmbar_class_grant[5] ? ${twf_class_id_bit_width}'d5  :
                                         one_wg_tcmbar_class_grant[6] ? ${twf_class_id_bit_width}'d6  : ${twf_class_id_bit_width}'d7;
";

foreach my $class (0..$twf_class_number_m1) {
print "
wire one_wg_class_${class}_tcmbar_pop_temp = round_robin_grant[0] & one_wg_tcmbar_class_grant[${class}];

gc_dren_reg #(1, {1'b0})
one_wg_class_${class}_tcmbar_pop_reg(
    .out (one_wg_class_${class}_tcmbar_pop), 
    .clk (clk), .reset_(reset_),
    .en  (|{one_wg_class_${class}_tcmbar_pop_temp,one_wg_class_${class}_tcmbar_pop}),
    .in  (one_wg_class_${class}_tcmbar_pop_temp)
);
";
}
print "
assign one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp = |{";
foreach my $class (reverse 0..$twf_class_number_m1) {
   print "one_wg_class_${class}_tcmbar_pop_temp";
   print (($class == 0) ? "" : ",");
}
print "};

assign two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp = (round_robin_grant[1]) & two_wg_tcmbar_arv_valid;

gc_dren_reg #(1, {1'b0})
one_wg_tcmbar_waiting_fifo_tcmbar_pop_reg(
    .out (one_wg_tcmbar_waiting_fifo_tcmbar_pop), 
    .clk (clk), .reset_(reset_),
    .en  (|{one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp,one_wg_tcmbar_waiting_fifo_tcmbar_pop}),
    .in  (one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp)
);

wire [",$twf_class_id_bit_width-1,":0] one_wg_tcmbar_win_class_id;
gc_dren_reg #($twf_class_id_bit_width)
one_wg_tcmbar_win_class_id_reg(
    .out (one_wg_tcmbar_win_class_id), 
    .clk (clk), .reset_(reset_),
    .en  (one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp),
    .in  (one_wg_tcmbar_win_class_id_temp)
);

gc_dren_reg #(1, {1'b0})
two_wg_tcmbar_waiting_fifo_tcmbar_pop_reg(
    .out (two_wg_tcmbar_waiting_fifo_tcmbar_pop), 
    .clk (clk), .reset_(reset_),
    .en  (|{two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp,two_wg_tcmbar_waiting_fifo_tcmbar_pop}),
    .in  (two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp)
);

assign dppu_mma2ppu_mma_tembar_arv_credit_local_ready = two_wg_tcmbar_waiting_fifo_tcmbar_pop;

wire one_wg_tcmbar_instr_arv_valid = one_wg_tcmbar_waiting_fifo_tcmbar_pop;
wire two_wg_tcmbar_instr_arv_valid = two_wg_tcmbar_waiting_fifo_tcmbar_pop;

//output interface to CBCTRL
//The 1WG payload comes from the class that won the arbitration, the 2WG payload comes straight from the DPPU side.
wire ppu2cbtrl_tcmbar_req_valid = (one_wg_tcmbar_instr_arv_valid | two_wg_tcmbar_instr_arv_valid) & tembar_ls_vbase_valid;
dppu_mma2ppu_mma_tcmbar_info_t one_wg_tcmbar_instr_out_info;
assign one_wg_tcmbar_instr_out_info = ";
foreach my $class (0..$twf_class_number_m1) {
   print "(one_wg_tcmbar_win_class_id == ${twf_class_id_bit_width}'d${class}) ? one_wg_class_${class}_tcmbar_instr_out_info : 
   ";
}
print "'b0;";

print "
dppu_mma2ppu_mma_tcmbar_info_t one_wg_tcmbar_instr_out_info_temp;
assign one_wg_tcmbar_instr_out_info_temp = ";
foreach my $class (0..$twf_class_number_m1) {
   print "(one_wg_tcmbar_win_class_id_temp == ${twf_class_id_bit_width}'d${class}) ? one_wg_class_${class}_tcmbar_instr_out_info : 
   ";
}
print "'b0;";

print "
//two wg tcmbar inst info
dppu_mma2ppu_mma_tcmbar_info_t two_wg_tcmbar_instr_out_info;
assign two_wg_tcmbar_instr_out_info.wg_mask = dppu_mma2ppu_mma_tcmbar_arv_info.wg_mask;
assign two_wg_tcmbar_instr_out_info.wg_rank = dppu_mma2ppu_mma_tcmbar_arv_info.wg_rank;
assign two_wg_tcmbar_instr_out_info.mbar_addr = dppu_mma2ppu_mma_tcmbar_arv_info.mbar_addr;
assign two_wg_tcmbar_instr_out_info.multicast = dppu_mma2ppu_mma_tcmbar_arv_info.multicast;
assign two_wg_tcmbar_instr_out_info.group_number = dppu_mma2ppu_mma_tcmbar_arv_info.group_number;
assign two_wg_tcmbar_instr_out_info.qppu_id = dppu_mma2ppu_mma_tcmbar_arv_info.qppu_id;
assign two_wg_tcmbar_instr_out_info.local_bwg_id = dppu_mma2ppu_mma_tcmbar_arv_info.local_bwg_id;
`ifdef VIVANTE_DV_DEBUG
assign two_wg_tcmbar_instr_out_info.PC_plus_one = dppu_mma2ppu_mma_tcmbar_arv_info.PC_plus_one;
wire [$pc_width-1:0] two_wg_tcmbar_instr_out_PC_plus_one = dppu_mma2ppu_mma_tcmbar_arv_info.PC_plus_one;
`endif

assign tembar_arbiter_valid = one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp | two_wg_tcmbar_waiting_fifo_tcmbar_pop_temp;
assign tembar_arbiter_local_bwg_id = one_wg_tcmbar_waiting_fifo_tcmbar_pop_temp ? one_wg_tcmbar_instr_out_info_temp.local_bwg_id : two_wg_tcmbar_instr_out_info.local_bwg_id;

ppu2cbctrl_tembar_req_t one_wg_tcmbar_instr_out_info_adj;
assign one_wg_tcmbar_instr_out_info_adj.wg_mask = one_wg_tcmbar_instr_out_info.wg_mask;
assign one_wg_tcmbar_instr_out_info_adj.wg_rank = one_wg_tcmbar_instr_out_info.wg_rank;
assign one_wg_tcmbar_instr_out_info_adj.address = one_wg_tcmbar_instr_out_info.mbar_addr;
assign one_wg_tcmbar_instr_out_info_adj.ls_vbase = tembar_ls_vbase;
assign one_wg_tcmbar_instr_out_info_adj.multicast = one_wg_tcmbar_instr_out_info.multicast;
assign one_wg_tcmbar_instr_out_info_adj.group_number = one_wg_tcmbar_instr_out_info.group_number;
assign one_wg_tcmbar_instr_out_info_adj.qppu_id = one_wg_tcmbar_instr_out_info.qppu_id;
assign one_wg_tcmbar_instr_out_info_adj.local_bwg_id = one_wg_tcmbar_instr_out_info.local_bwg_id;

ppu2cbctrl_tembar_req_t two_wg_tcmbar_instr_out_info_adj;
assign two_wg_tcmbar_instr_out_info_adj.wg_mask = two_wg_tcmbar_instr_out_info.wg_mask;
assign two_wg_tcmbar_instr_out_info_adj.wg_rank = two_wg_tcmbar_instr_out_info.wg_rank;
assign two_wg_tcmbar_instr_out_info_adj.address = two_wg_tcmbar_instr_out_info.mbar_addr;
assign two_wg_tcmbar_instr_out_info_adj.ls_vbase = tembar_ls_vbase;
assign two_wg_tcmbar_instr_out_info_adj.multicast = two_wg_tcmbar_instr_out_info.multicast;
assign two_wg_tcmbar_instr_out_info_adj.group_number = two_wg_tcmbar_instr_out_info.group_number;
assign two_wg_tcmbar_instr_out_info_adj.qppu_id = two_wg_tcmbar_instr_out_info.qppu_id;
assign two_wg_tcmbar_instr_out_info_adj.local_bwg_id = two_wg_tcmbar_instr_out_info.local_bwg_id;

ppu2cbctrl_tembar_req_t ppu2cbctrl_tcmbar_req_in_info;
assign ppu2cbctrl_tcmbar_req_in_info = one_wg_tcmbar_instr_arv_valid ? one_wg_tcmbar_instr_out_info_adj : two_wg_tcmbar_instr_out_info_adj;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2cbctrl_tcmbar_req_in_PC_plus_one = one_wg_tcmbar_waiting_fifo_tcmbar_pop ? one_wg_tcmbar_instr_out_info.PC_plus_one : two_wg_tcmbar_instr_out_info.PC_plus_one;
wire ppu_mma2cbctrl_tembar_req_one_wg;
`endif

wire ppu2cb_tcmbar_credit_fifo_idle;

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2cb_tcmbar_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu_mma2cbctrl_tembar_req_valid),
    .ready_local          (ppu2cbctrl_tcmbar_req_ready),
    //input
    .remote_taken         (ppu_mma2cbctrl_tembar_req_taken),
    .local_valid          (ppu2cbtrl_tcmbar_req_valid), 
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH      (1+$pc_width+\$bits(ppu2cbctrl_tembar_req_t)\),
    `else
    .DATAWIDTH      (\$bits(ppu2cbctrl_tembar_req_t)\),
    `endif
    .NUM_CREDITS  (PPU2CBCTRL_MMA_REQ_CREDIT_NUM))
ppu2cbctrl_tcmbar_credit_fifo (
    `ifdef VIVANTE_DV_DEBUG
    .local_data           ({one_wg_tcmbar_instr_arv_valid,ppu2cbctrl_tcmbar_req_in_PC_plus_one,ppu2cbctrl_tcmbar_req_in_info}),
    .remote_data          ({ppu_mma2cbctrl_tembar_req_one_wg,ppu_mma2cbctrl_tembar_req_PC_plus_one,ppu_mma2cbctrl_tembar_req_pkt}),
    `else
    .local_data           (ppu2cbctrl_tcmbar_req_in_info),
    .remote_data          (ppu_mma2cbctrl_tembar_req_pkt),
    `endif
  /*AUTOINST*/);

";

print "
assign depchk_idle = ppu2cb_tcmbar_credit_fifo_idle & 
                     one_wg_tcmbar_waiting_fifo_empty & 
                     one_wg_umma_qppu0_done_cnt_is_zero &
                     one_wg_umma_qppu1_done_cnt_is_zero &
                     one_wg_umma_qppu2_done_cnt_is_zero &
                     one_wg_umma_qppu3_done_cnt_is_zero &
                     two_wg_umma_qppu0_done_cnt_is_zero &
                     two_wg_umma_qppu1_done_cnt_is_zero &
                     two_wg_umma_qppu2_done_cnt_is_zero &
                     two_wg_umma_qppu3_done_cnt_is_zero &
                     one_wg_mbshift_qppu0_done_cnt_is_zero &
                     one_wg_mbshift_qppu1_done_cnt_is_zero &
                     one_wg_mbshift_qppu2_done_cnt_is_zero &
                     one_wg_mbshift_qppu3_done_cnt_is_zero &
                     two_wg_mbshift_qppu0_done_cnt_is_zero &
                     two_wg_mbshift_qppu1_done_cnt_is_zero &
                     two_wg_mbshift_qppu2_done_cnt_is_zero &
                     two_wg_mbshift_qppu3_done_cnt_is_zero &
                     one_wg_ldlstmb_qppu0_done_cnt_is_zero &
                     one_wg_ldlstmb_qppu1_done_cnt_is_zero &
                     one_wg_ldlstmb_qppu2_done_cnt_is_zero &
                     one_wg_ldlstmb_qppu3_done_cnt_is_zero &
                     two_wg_ldlstmb_qppu0_done_cnt_is_zero &
                     two_wg_ldlstmb_qppu1_done_cnt_is_zero &
                     two_wg_ldlstmb_qppu2_done_cnt_is_zero &
                     two_wg_ldlstmb_qppu3_done_cnt_is_zero ;
";

print"
`ifdef VIVANTE_DV_DEBUG
//one wg umma/mbshift/ldlstmb/tembar done and info
wire one_wg_done_valid = one_wg_class_0_tcmbar_waiting_fifo_pop | one_wg_class_1_tcmbar_waiting_fifo_pop | one_wg_class_2_tcmbar_waiting_fifo_pop | one_wg_class_3_tcmbar_waiting_fifo_pop | 
                         one_wg_class_4_tcmbar_waiting_fifo_pop | one_wg_class_5_tcmbar_waiting_fifo_pop | one_wg_class_6_tcmbar_waiting_fifo_pop | one_wg_class_7_tcmbar_waiting_fifo_pop;
wire one_wg_done_ppu_id = ppu_id;
wire one_wg_done_wg_cnt = 1'd0;
wire [$pc_width-1:0] one_wg_done_PC_plus_one = one_wg_class_0_tcmbar_waiting_fifo_pop ? one_wg_class_0_tcmbar_instr_out_PC_plus_one : 
                                               one_wg_class_1_tcmbar_waiting_fifo_pop ? one_wg_class_1_tcmbar_instr_out_PC_plus_one :
                                               one_wg_class_2_tcmbar_waiting_fifo_pop ? one_wg_class_2_tcmbar_instr_out_PC_plus_one : 
                                               one_wg_class_3_tcmbar_waiting_fifo_pop ? one_wg_class_3_tcmbar_instr_out_PC_plus_one :
                                               one_wg_class_4_tcmbar_waiting_fifo_pop ? one_wg_class_4_tcmbar_instr_out_PC_plus_one : 
                                               one_wg_class_5_tcmbar_waiting_fifo_pop ? one_wg_class_5_tcmbar_instr_out_PC_plus_one :
                                               one_wg_class_6_tcmbar_waiting_fifo_pop ? one_wg_class_6_tcmbar_instr_out_PC_plus_one : 
                                               one_wg_class_7_tcmbar_waiting_fifo_pop ? one_wg_class_7_tcmbar_instr_out_PC_plus_one :
                                               ${pc_width}'d0;

wire [$opcode_bit_width-1:0] one_wg_done_instr_opcode = one_wg_class_0_tcmbar_waiting_fifo_pop ? one_wg_class_0_waiting_fifo_instr_opcode :
                                                        one_wg_class_1_tcmbar_waiting_fifo_pop ? one_wg_class_1_waiting_fifo_instr_opcode :
                                                        one_wg_class_2_tcmbar_waiting_fifo_pop ? one_wg_class_2_waiting_fifo_instr_opcode :
                                                        one_wg_class_3_tcmbar_waiting_fifo_pop ? one_wg_class_3_waiting_fifo_instr_opcode :
                                                        one_wg_class_4_tcmbar_waiting_fifo_pop ? one_wg_class_4_waiting_fifo_instr_opcode :
                                                        one_wg_class_5_tcmbar_waiting_fifo_pop ? one_wg_class_5_waiting_fifo_instr_opcode :
                                                        one_wg_class_6_tcmbar_waiting_fifo_pop ? one_wg_class_6_waiting_fifo_instr_opcode :
                                                        one_wg_class_7_tcmbar_waiting_fifo_pop ? one_wg_class_7_waiting_fifo_instr_opcode :
                                                        ${opcode_bit_width}'d0;

wire [$bwg_id_bit_width-1:0] one_wg_done_local_bwg_id = one_wg_class_0_tcmbar_waiting_fifo_pop ? one_wg_class_0_all_instr_local_bwg_id :
                                                        one_wg_class_1_tcmbar_waiting_fifo_pop ? one_wg_class_1_all_instr_local_bwg_id :
                                                        one_wg_class_2_tcmbar_waiting_fifo_pop ? one_wg_class_2_all_instr_local_bwg_id :
                                                        one_wg_class_3_tcmbar_waiting_fifo_pop ? one_wg_class_3_all_instr_local_bwg_id :
                                                        one_wg_class_4_tcmbar_waiting_fifo_pop ? one_wg_class_4_all_instr_local_bwg_id :
                                                        one_wg_class_5_tcmbar_waiting_fifo_pop ? one_wg_class_5_all_instr_local_bwg_id :
                                                        one_wg_class_6_tcmbar_waiting_fifo_pop ? one_wg_class_6_all_instr_local_bwg_id :
                                                        one_wg_class_7_tcmbar_waiting_fifo_pop ? one_wg_class_7_all_instr_local_bwg_id :
                                                        ${bwg_id_bit_width}'d0;

//two wg tembar done and info
wire two_wg_ppu_mma2cbctrl_tembar_req_valid = ~ppu_mma2cbctrl_tembar_req_one_wg & ppu_mma2cbctrl_tembar_req_valid;
wire two_wg_ppu_mma2cbctrl_tembar_ppu_id = ppu_id;
wire two_wg_ppu_mma2cbctrl_tembar_wg_cnt = 1'd1;
wire [$pc_width-1:0] two_wg_ppu_mma2cbctrl_tembar_PC_plus_one = ppu_mma2cbctrl_tembar_req_PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_ppu_mma2cbctrl_tembar_PC_instr_opcode = TCMBAR;
wire [$bwg_id_bit_width-1:0] two_wg_ppu_mma2cbctrl_tembar_local_bwg_id = ppu_mma2cbctrl_tembar_req_pkt.local_bwg_id;
`endif
";

print "
endmodule
";

print Standard_Footer();
