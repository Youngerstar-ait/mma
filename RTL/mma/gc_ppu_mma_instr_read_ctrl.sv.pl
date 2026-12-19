

use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use ppu_top_settings;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_instr_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
ppu2l1lstx_rd_b_req_PC_plus_one,
ppu2l1lstx_rd_b_req_wr_valid,
ppu2l1lstx_rd_b_req_normal_wr_addr,
ppu2l1lstx_rd_b_req_shift_wr_addr,
ppu2l1lstx_rd_b_req_normal_wr_quadrant_id,
ppu2l1lstx_rd_b_req_shift_wr_quadrant_id,
ppu2l1lstx_rd_b_req_is_normal_flag,
ppu2l1lstx_rd_b_req_is_shift_flag,
ppu2l1lstx_rd_a_ldlstmb_req_PC_plus_one,
ppu2qppu_0_req_umma_a_PC_plus_one,
ppu2qppu_1_req_umma_a_PC_plus_one,
ppu2qppu_2_req_umma_a_PC_plus_one,
ppu2qppu_3_req_umma_a_PC_plus_one,
ppu2qppu_0_req_umma_meta_PC_plus_one,
ppu2qppu_1_req_umma_meta_PC_plus_one,
ppu2qppu_2_req_umma_meta_PC_plus_one,
ppu2qppu_3_req_umma_meta_PC_plus_one,
ppu2qppu_0_req_umma_sfa_PC_plus_one,
ppu2qppu_1_req_umma_sfa_PC_plus_one,
ppu2qppu_2_req_umma_sfa_PC_plus_one,
ppu2qppu_3_req_umma_sfa_PC_plus_one,
ppu2qppu_0_req_umma_sfb_PC_plus_one,
ppu2qppu_1_req_umma_sfb_PC_plus_one,
ppu2qppu_2_req_umma_sfb_PC_plus_one,
ppu2qppu_3_req_umma_sfb_PC_plus_one,
ppu2qppu_0_req_umma_mbshift_PC_plus_one,
ppu2qppu_1_req_umma_mbshift_PC_plus_one,
ppu2qppu_2_req_umma_mbshift_PC_plus_one,
ppu2qppu_3_req_umma_mbshift_PC_plus_one,
umma_instr_uop_a_reuse_hit,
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

print "
localparam S_1X4_F = 3'h0;
localparam S_2X2_F = 3'h1;
localparam S_4X1_H = 3'h2;
localparam S_4X1_F = 3'h3;
localparam D_2X2_F = 3'h4;
localparam D_4X1_H = 3'h5;
localparam D_4X1_F = 3'h6;
";

print "
input                               clk;
input                               reset_;
input                               testMode;
input                               pmReg_DisableModuleClockGating_instr_read;
input                               ppu_id;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_READ");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_READ_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SRC_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFB_SRC_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_B");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_B_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_A_LDLSTMB");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_A_LDLSTMB_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_A_SET");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_A_CNT_DEC");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_LDLSTMB_CNT_DEC");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "GAC");

print "
//instruction arbiter output
input logic                                umma_instr_valid;
input dppu_mma2ppu_mma_instr_info_t        umma_instr_bundle;
input dppu_mma2ppu_mma_instr_common_info_t umma_instr_common_info;
input logic                                mbshift_instr_valid;
input dppu_mma2ppu_mma_instr_info_t        mbshift_instr_bundle;
input dppu_mma2ppu_mma_instr_common_info_t mbshift_instr_common_info;
input logic                                ldlstmb_instr_valid;
input dppu_mma2ppu_mma_instr_info_t        ldlstmb_instr_bundle;
input dppu_mma2ppu_mma_instr_common_info_t ldlstmb_instr_common_info;

input                               ldlstmb_instr_depchk_valid;
input [$opcode_bit_width-1:0]                         ldlstmb_instr_depchk_opcode;
input                               ldlstmb_instr_depchk_wg_cnt;
input [$group_id_bit_width-1:0]                         ldlstmb_instr_depchk_group_id;

//from uop issue ctrl
input                               umma_instr_entry_0_clear;
input                               umma_instr_entry_1_clear;
input                               umma_instr_entry_2_clear;

input                               umma_instr_uop_entry_ready;

input                               umma_uop_sfb_clear_valid;
input [",4*$sfb_set_number-1,":0]                        umma_uop_sfb_clear_mask;
";

foreach my $qppu (0..3){
print "
input                               umma_qppu_${qppu}_uop_done;
input                               umma_qppu_${qppu}_uop_is_last;
input                               umma_qppu_${qppu}_uop_wg_cnt;
";
}

foreach my $quadrant (0..3){
print "
input                               ref_cnt_q${quadrant}_dec_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         ref_cnt_q${quadrant}_dec_addr;";
}

foreach my $quadrant (0..3){
print "
input                               ref_cnt_q${quadrant}_clear_valid;";
}

foreach my $addr (0..7){
foreach my $quadrant (0..3){
print "
input [",$local_b_buffer_addr_bit_width-1,":0]                         ref_cnt_q${quadrant}_clear_addr_shift_${addr};";
}
}

print "
input [7:0]                         ref_cnt_clear_lane_mask;

//from l1lstx
input                               l1lstx_data_valid;
input                               umma_normal_wr_addr_fifo_full;
input                               umma_shift_wr_addr_fifo_full;

//to center b buffer
output                              umma_b_buffer_wr_addr_fifo_push;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_normal_wr_addr;
output [1:0]                        umma_b_buffer_normal_wr_quadrant_id;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_shift_wr_addr;
output [1:0]                        umma_b_buffer_shift_wr_quadrant_id;
output                              umma_b_buffer_is_shift;
output                              umma_b_buffer_is_normal;

output                              ppu2qppu_req_umma_mbshift_ready;//to inst issue ctrl

//to inst issue ctrl
output                              one_wg_umma_inst_a_rd_mb_done;
output                              two_wg_umma_inst_a_rd_mb_done;
output                              one_wg_umma_inst_meta_rd_mb_done;
output                              two_wg_umma_inst_meta_rd_mb_done;
output                              one_wg_umma_inst_sfa_rd_mb_done;
output                              two_wg_umma_inst_sfa_rd_mb_done;
output                              one_wg_umma_inst_sfb_rd_mb_done;
output                              two_wg_umma_inst_sfb_rd_mb_done;
output                              umma_instr_a_reuse_hit;
output                              umma_instr_entry_full;
output                              umma_instr_set_ctrl_fifo_ready;
output                              one_wg_umma_uop_issue_info_fifo_full;
output                              two_wg_umma_uop_issue_info_fifo_full;
output [7:0]                        one_wg_umma_waiting_fifo_full;
output [7:0]                        two_wg_umma_waiting_fifo_full;
output                              ldlstmb_read_ctrl_done;

input                              tembar_arbiter_valid;
input [$bwg_id_bit_width-1:0]                              tembar_arbiter_local_bwg_id;
output                              tembar_ls_vbase_valid;
output [$ls_vbase_bit_width-1:0]                              tembar_ls_vbase;

//to uop issue ctrl
//issue to uop info
output                              umma_instr_uop_valid;
output [",$entry_id_bit_width-1,":0]                        umma_instr_uop_entry_id;
output [",$entry_id_bit_width-1,":0]                        umma_instr_uop_simple_age;
`ifdef VIVANTE_DV_DEBUG
output [",$umma_instr_info_bit_width+$pc_width+1-1,":0]                      umma_instr_uop_info;
output                              umma_instr_uop_a_reuse_hit;
`else
output [",$umma_instr_info_bit_width-1,":0]                      umma_instr_uop_info;
`endif
output                              umma_instr_uop_a_set_id;
output                              umma_instr_uop_meta_set_id;
output                              umma_instr_uop_sfa_set_id;
output                              umma_instr_uop_sfb_local_start_column_id;
output                              umma_instr_uop_sfb_remote_start_column_id;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_instr_uop_b_buffer_base_addr;
output                              umma_instr_uop_b_reuse_hit;
output [",$local_b_buffer_depth-1,":0]                        umma_instr_uop_b_ack_cnt_inc_mask;

output                              umma_instr_cmask_valid;
output [",$cmask_data_bit_width-1,":0]                      umma_instr_cmask;
input                               umma_instr_uop_cmask_entry_ready;

output                              umma_read_entry_empty;//inst read three entry all empty
output                              instr_read_ctrl_idle;

//debug register
output                              one_wg_umma_qppu0_done_cnt_is_zero;
output                              one_wg_umma_qppu1_done_cnt_is_zero;
output                              one_wg_umma_qppu2_done_cnt_is_zero;
output                              one_wg_umma_qppu3_done_cnt_is_zero;
output                              two_wg_umma_qppu0_done_cnt_is_zero;
output                              two_wg_umma_qppu1_done_cnt_is_zero;
output                              two_wg_umma_qppu2_done_cnt_is_zero;
output                              two_wg_umma_qppu3_done_cnt_is_zero;

output                              ppu2qppu_0_req_umma_mbshift_ready;
output                              ppu2qppu_1_req_umma_mbshift_ready;
output                              ppu2qppu_2_req_umma_mbshift_ready;
output                              ppu2qppu_3_req_umma_mbshift_ready;
output                              ppu2l1lstx_rd_a_ldlstmb_req_local_ready;

output                              a_ls_req_queue_ready;
output                              a_mb_req_queue_ready;
output [1:0]                        a_ls_state;
output [1:0]                        a_mb_state;
output                              a_ls_read_credit_cnt_is_zero;
output                              a_ls_reuse_hit;
output                              a_mb_reuse_hit;

output                              b_req_queue_ready;
output                              b_rd_req_fifo_empty;
output [2:0]                        b_stm_state;
output                              b_reuse_hit;

output                              meta_req_queue_ready;
output [1:0]                        meta_state;
output                              meta_set_cnt_is_zero;
output                              meta_reuse_hit;

output                              sfa_req_queue_ready;
output [1:0]                        sfa_state;
output                              sfa_set_cnt_is_zero;
output                              sfa_reuse_hit;

output                              sfb_req_queue_ready;
output [1:0]                        sfb_state;
output                              sfb_set_cnt_is_zero;
output                              sfb_req_fifo_empty;
output                              sfb_credit_fifo_local_ready;
output [",$sfb_set_number-1,":0]                        sfb_can_sel_set_vector;

output                              b_read_ctrl_idle;
output                              a_read_ctrl_idle;
output                              meta_read_ctrl_idle;
output                              sfa_read_ctrl_idle;
output                              sfb_read_ctrl_idle;
output                              ldlstmb_read_ctrl_idle;

output [7:0]                        one_wg_umma_waiting_fifo_empty;
output [7:0]                        two_wg_umma_waiting_fifo_empty;

output                              umma_a_entry_0_rd_ready;
output                              umma_a_entry_1_rd_ready;
output                              umma_a_entry_2_rd_ready;
output                              umma_meta_entry_0_rd_ready;
output                              umma_meta_entry_1_rd_ready;
output                              umma_meta_entry_2_rd_ready;
output                              umma_sfa_entry_0_rd_ready;
output                              umma_sfa_entry_1_rd_ready;
output                              umma_sfa_entry_2_rd_ready;

output                              umma_b_remain_req_cnt_is_zero;
output                              total_read_credit_cnt_is_zero;

output [$entry_number-1:0]                      umma_instr_b_ready_vector;
output [$entry_number-1:0]                      umma_instr_a_mb_ready_vector;
output [$entry_number-1:0]                      umma_instr_a_ls_ready_vector;
output [$entry_number-1:0]                      umma_instr_meta_ready_vector;
output [$entry_number-1:0]                      umma_instr_sfa_ready_vector;
output [$entry_number-1:0]                      umma_instr_sfb_ready_vector;
output [$entry_number-1:0]                      umma_instr_uop_vector;

output                              umma_instr_0_wg_cnt;
output [$d_mode_bit_width-1:0]                      umma_instr_0_d_mode;
output [$b_buf_sel_bit_width-1:0]                      umma_instr_0_v_buf_sel;
output [$n_size_bit_width-1:0]                      umma_instr_0_n_size;
output [$max_shift_bit_width-1:0]                      umma_instr_0_max_shift;
output [$b_sub_buf_num_bit_width-1:0]                      umma_instr_0_b_sub_buf_num;
output                              umma_instr_0_aloc;
output [$bs_bit_width-1:0]                      umma_instr_0_bs;
output                              umma_instr_1_wg_cnt;
output [$d_mode_bit_width-1:0]                      umma_instr_1_d_mode;
output [$b_buf_sel_bit_width-1:0]                      umma_instr_1_v_buf_sel;
output [$n_size_bit_width-1:0]                      umma_instr_1_n_size;
output [$max_shift_bit_width-1:0]                      umma_instr_1_max_shift;
output [$b_sub_buf_num_bit_width-1:0]                      umma_instr_1_b_sub_buf_num;
output                              umma_instr_1_aloc;
output [$bs_bit_width-1:0]                      umma_instr_1_bs;
output                              umma_instr_2_wg_cnt;
output [$d_mode_bit_width-1:0]                      umma_instr_2_d_mode;
output [$b_buf_sel_bit_width-1:0]                      umma_instr_2_v_buf_sel;
output [$n_size_bit_width-1:0]                      umma_instr_2_n_size;
output [$max_shift_bit_width-1:0]                      umma_instr_2_max_shift;
output [$b_sub_buf_num_bit_width-1:0]                      umma_instr_2_b_sub_buf_num;
output                              umma_instr_2_aloc;
output [$bs_bit_width-1:0]                      umma_instr_2_bs;

output [$entry_number-1:0]                      umma_instr_entry_valid_vector;
output [",$entry_number*$entry_id_bit_width-1,":0]                      umma_instr_entry_id_vector;

//probe count
//uop issue info fifo occupancy and A set ownership, exported for the debug register view
output                              one_wg_umma_uop_info_live;
output                              two_wg_umma_uop_info_live;
output                              umma_a_read_ctrl_set_0_fifo_live;
output                              umma_a_read_ctrl_set_1_fifo_live;

output                              ppu_pipe_tensor_cycles_active_inc_temp;
output                              ppu_pipe_tensor_subpipe_hmma_cycles_active_inc_temp;
output                              ppu_pipe_tensor_subpipe_imma_cycles_active_inc_temp;
";

print "
wire clk_gated;
wire wakeup = umma_instr_valid | mbshift_instr_valid | ldlstmb_instr_valid | ldlstmb_instr_depchk_valid | cbdata2ppu_mma_a_rd_done | 
              (|cbdata2ppu_a_data_buffer_credit_dec) | cbdata2ppu_ldlstmb_data_buffer_credit_dec | 
              umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear | umma_uop_sfb_clear_valid | l1lstx_data_valid |
              ref_cnt_q0_dec_valid | ref_cnt_q1_dec_valid | ref_cnt_q2_dec_valid | ref_cnt_q3_dec_valid | 
              umma_qppu_0_uop_done | umma_qppu_1_uop_done | umma_qppu_2_uop_done | umma_qppu_3_uop_done |
              qppu2ppu_0_mbshift_done | qppu2ppu_1_mbshift_done | qppu2ppu_2_mbshift_done | qppu2ppu_3_mbshift_done |
              qppu2ppu_0_ldlstmb_done | qppu2ppu_1_ldlstmb_done | qppu2ppu_2_ldlstmb_done | qppu2ppu_3_ldlstmb_done |
              qppu2ppu_0_req_umma_sfa_rd_done | qppu2ppu_1_req_umma_sfa_rd_done | qppu2ppu_2_req_umma_sfa_rd_done | qppu2ppu_3_req_umma_sfa_rd_done |
              qppu2ppu_0_req_umma_sfb_rd_done | qppu2ppu_1_req_umma_sfb_rd_done | qppu2ppu_2_req_umma_sfb_rd_done | qppu2ppu_3_req_umma_sfb_rd_done |
              qppu2ppu_0_req_umma_meta_rd_done | qppu2ppu_1_req_umma_meta_rd_done | qppu2ppu_2_req_umma_meta_rd_done | qppu2ppu_3_req_umma_meta_rd_done |
              qppu2ppu_0_req_umma_a_rd_done | qppu2ppu_1_req_umma_a_rd_done | qppu2ppu_2_req_umma_a_rd_done | qppu2ppu_3_req_umma_a_rd_done;
wire submodule_active_n = (!instr_read_ctrl_idle);
gc_clock_gating_fastwakeup u_instr_read_ctrl_clk_gating(
   // Outputs
   .clk_gated (clk_gated),
   // Inputs
   .clk (clk), 
   .reset_ (reset_), 
   .testMode (testMode), 
   .wakeup (wakeup), 
   .submodule_active_n (submodule_active_n),
   .pmReg_DisableModuleClockGatingThisModule (pmReg_DisableModuleClockGating_instr_read)
   );
";

print "
/*AUTOWIRE*/
wire [",$entry_number*$entry_id_bit_width-1,":0]      umma_instr_entry_id_vector;
wire [",$entry_number*$entry_id_bit_width-1,":0]      umma_instr_entry_id_vector_nxt;
wire [5:0]      total_read_credit_cnt;

wire            umma_instr_a_set_id_0;
wire            umma_instr_a_set_id_1;
wire            umma_instr_a_set_id_2;

wire            umma_a_rd_req_fifo_pop;
wire            ldlstmb_rd_req_fifo_pop;
wire            umma_rd_ls_a_req_valid;
wire            ldlstmb_rd_ls_req_valid;

wire            umma_a_entry_0_rd_ready;
wire            umma_a_entry_1_rd_ready;
wire            umma_a_entry_2_rd_ready;

wire            umma_a_rd_mb_entry_0_ready;
wire            umma_a_rd_mb_entry_1_ready;
wire            umma_a_rd_mb_entry_2_ready;

wire            umma_meta_entry_0_rd_ready;
wire            umma_meta_entry_1_rd_ready;
wire            umma_meta_entry_2_rd_ready;

wire            umma_sfa_entry_0_rd_ready;
wire            umma_sfa_entry_1_rd_ready;
wire            umma_sfa_entry_2_rd_ready;

wire			umma_a_ls_info_update_valid;
wire			umma_a_ls_set_id;	
wire [",$entry_id_bit_width-1,":0]		umma_a_ls_update_entry_id;
wire			umma_a_ls_reuse_hit;	
wire			umma_a_mb_info_update_valid;
wire			umma_a_mb_set_id;	
wire [",$entry_id_bit_width-1,":0]		umma_a_mb_update_entry_id;
wire			umma_a_mb_reuse_hit;
wire			umma_a_read_ls_src_done;
wire			umma_a_read_ls_stm_idle;
wire			umma_a_read_mb_src_done;
wire			umma_a_read_mb_stm_idle;

wire			umma_a_entry_0_mb_set_id;
wire			umma_a_entry_1_mb_set_id;
wire			umma_a_entry_2_mb_set_id;
wire			umma_a_entry_0_ls_set_id;
wire			umma_a_entry_1_ls_set_id;
wire			umma_a_entry_2_ls_set_id;

wire [",$local_b_buffer_addr_bit_width-1,":0]		umma_b_buffer_base_addr;
wire [",$entry_id_bit_width-1,":0]		umma_b_info_update_entry_id;
wire			umma_b_info_update_valid;
wire			umma_b_read_src_done;	
wire			umma_b_read_stm_idle;	
wire			umma_meta_info_update_valid;
wire			umma_meta_set_id;	
wire [",$entry_id_bit_width-1,":0]		umma_meta_update_entry_id;
wire			umma_meta_read_src_done;
wire			umma_meta_read_stm_idle;
wire			umma_sfa_info_update_valid;
wire			umma_sfa_set_id;	
wire [",$entry_id_bit_width-1,":0]		umma_sfa_update_entry_id;
wire			umma_sfa_read_src_done;
wire			umma_sfa_read_stm_idle;
wire			umma_sfb_read_src_done;	
wire			umma_sfb_read_stm_idle;	
wire			umma_sfb_info_set_valid;
wire [",$entry_id_bit_width-1,":0]		umma_sfb_set_entry_id;	
wire 	     	umma_sfb_local_start_column_id;
wire 		    umma_sfb_remote_start_column_id;

wire            umma_sfb_per_set_valid; 
wire [",$entry_id_bit_width-1,":0]	    umma_sfb_per_set_entry_id;
wire [",4*$sfb_set_number-1,":0]     umma_sfb_per_set_buffer_vector;

`ifdef VIVANTE_DV_DEBUG
wire [$umma_instr_info_bit_width+$pc_width+1-1:0] umma_instr_info_0;
wire [$umma_instr_info_bit_width+$pc_width+1-1:0] umma_instr_info_1;
wire [$umma_instr_info_bit_width+$pc_width+1-1:0] umma_instr_info_2;
`else
wire [$umma_instr_info_bit_width-1:0] umma_instr_info_0;
wire [$umma_instr_info_bit_width-1:0] umma_instr_info_1;
wire [$umma_instr_info_bit_width-1:0] umma_instr_info_2;
`endif
";

print "
wire umma_instr_fifo_entry_0_clear = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_entry_0_clear : 
                                     (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_entry_1_clear : 
                                     (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_entry_2_clear : 1'b0;
wire umma_instr_fifo_entry_1_clear = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_entry_0_clear : 
                                     (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_entry_1_clear :
                                     (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_entry_2_clear : 1'b0;
wire umma_instr_fifo_entry_2_clear = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_entry_0_clear : 
                                     (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_entry_1_clear :
                                     (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_entry_2_clear : 1'b0;

reg umma_instr_entry_0_valid_nxt;
reg umma_instr_entry_1_valid_nxt;
reg umma_instr_entry_2_valid_nxt;

wire [$entry_number-1:0] umma_instr_entry_valid_vector;//[0]:entry0 [1]:entry1 [2]:entry2
wire [$entry_number-1:0] umma_instr_entry_valid_vector_nxt = {umma_instr_entry_2_valid_nxt,umma_instr_entry_1_valid_nxt,umma_instr_entry_0_valid_nxt};
assign umma_instr_entry_full = umma_instr_entry_valid_vector_nxt == 3'b111;

wire umma_instr_entry_0_valid = umma_instr_entry_valid_vector[0];
wire umma_instr_entry_1_valid = umma_instr_entry_valid_vector[1];
wire umma_instr_entry_2_valid = umma_instr_entry_valid_vector[2];

gc_dr_reg #($entry_number, {${entry_number}'b0})
umma_inst_entry_valid_reg(
    .out (umma_instr_entry_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .in  (umma_instr_entry_valid_vector_nxt)
);

assign ppu_pipe_tensor_cycles_active_inc_temp = (umma_instr_entry_valid_vector != 3'b0);

reg [${entry_id_bit_width}-1:0] umma_instr_entry_id_nxt;
wire [${entry_id_bit_width}-1:0] umma_instr_entry_id;

gc_dren_reg #(${entry_id_bit_width}, {${entry_id_bit_width}'b0})
umma_inst_entry_id_reg(
    .out (umma_instr_entry_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_valid),
    .in  (umma_instr_entry_id_nxt)
);

assign umma_read_entry_empty = ~(|umma_instr_entry_valid_vector);

wire umma_instr_fifo_clear_01 = umma_instr_fifo_entry_0_clear & umma_instr_fifo_entry_1_clear;
wire umma_instr_fifo_clear_02 = umma_instr_fifo_entry_0_clear & umma_instr_fifo_entry_2_clear;
wire umma_instr_fifo_clear_12 = umma_instr_fifo_entry_1_clear & umma_instr_fifo_entry_2_clear;

assign umma_instr_entry_id_vector_nxt = umma_instr_valid ? umma_instr_fifo_clear_01 ? {umma_instr_entry_id_nxt,umma_instr_entry_id_vector[5:4],2'b11} :
                                                           umma_instr_fifo_clear_02 ? {umma_instr_entry_id_nxt,2'b11,umma_instr_entry_id_vector[3:2]} :
                                                           umma_instr_fifo_clear_12 ? {umma_instr_entry_id_nxt,2'b11,umma_instr_entry_id_vector[1:0]} :
                                                           umma_instr_fifo_entry_1_clear ? {umma_instr_entry_id_nxt,umma_instr_entry_id_vector[5:4],umma_instr_entry_id_vector[1:0]} :
                                                           umma_instr_fifo_entry_2_clear ? {umma_instr_entry_id_nxt,umma_instr_entry_id_vector[3:0]} : 
                                                                                           {umma_instr_entry_id_nxt,umma_instr_entry_id_vector[5:2]}
                                                         : {(umma_instr_fifo_entry_2_clear ? 2'b11 : umma_instr_entry_id_vector[5:4]),
                                                            (umma_instr_fifo_entry_1_clear ? 2'b11 : umma_instr_entry_id_vector[3:2]),
                                                            (umma_instr_fifo_entry_0_clear ? 2'b11 : umma_instr_entry_id_vector[1:0])};

gc_dr_reg #(",${entry_number}*${entry_id_bit_width},", {",${entry_number}*${entry_id_bit_width},"'b111111})
umma_inst_entry_id_vector_reg(
    .out (umma_instr_entry_id_vector), 
    .clk (clk_gated), .reset_(reset_),
    .in  (umma_instr_entry_id_vector_nxt)
);

wire [$entry_number-1:0] umma_instr_fifo_entry_valid_vector;
wire [$entry_number-1:0] umma_instr_fifo_entry_valid_vector_nxt;

assign umma_instr_fifo_entry_valid_vector_nxt[0] = (umma_instr_entry_id_vector_nxt[1:0] == 2'd0) ? umma_instr_entry_0_valid_nxt : 
                                                   (umma_instr_entry_id_vector_nxt[1:0] == 2'd1) ? umma_instr_entry_1_valid_nxt : 
                                                   (umma_instr_entry_id_vector_nxt[1:0] == 2'd2) ? umma_instr_entry_2_valid_nxt : 1'b0;
assign umma_instr_fifo_entry_valid_vector_nxt[1] = (umma_instr_entry_id_vector_nxt[3:2] == 2'd0) ? umma_instr_entry_0_valid_nxt : 
                                                   (umma_instr_entry_id_vector_nxt[3:2] == 2'd1) ? umma_instr_entry_1_valid_nxt :
                                                   (umma_instr_entry_id_vector_nxt[3:2] == 2'd2) ? umma_instr_entry_2_valid_nxt : 1'b0;
assign umma_instr_fifo_entry_valid_vector_nxt[2] = (umma_instr_entry_id_vector_nxt[5:4] == 2'd0) ? umma_instr_entry_0_valid_nxt : 
                                                   (umma_instr_entry_id_vector_nxt[5:4] == 2'd1) ? umma_instr_entry_1_valid_nxt :
                                                   (umma_instr_entry_id_vector_nxt[5:4] == 2'd2) ? umma_instr_entry_2_valid_nxt : 1'b0;

gc_dr_reg #(${entry_number}, {${entry_number}'b0})
umma_inst_fifo_entry_valid_vector_reg(
    .out (umma_instr_fifo_entry_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .in  (umma_instr_fifo_entry_valid_vector_nxt)
);

always @* begin
    case(umma_instr_entry_valid_vector)
        3'b000 : begin
            umma_instr_entry_0_valid_nxt = umma_instr_valid;
            umma_instr_entry_1_valid_nxt = umma_instr_entry_1_valid;
            umma_instr_entry_2_valid_nxt = umma_instr_entry_2_valid;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b00 : umma_instr_entry_id;
        end
        3'b001 : begin
            umma_instr_entry_0_valid_nxt = !umma_instr_entry_0_clear;
            umma_instr_entry_1_valid_nxt = umma_instr_valid;
            umma_instr_entry_2_valid_nxt = umma_instr_entry_2_valid;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b01 : umma_instr_entry_id;
        end
        3'b010 : begin
            umma_instr_entry_0_valid_nxt = umma_instr_valid;
            umma_instr_entry_1_valid_nxt = !umma_instr_entry_1_clear;
            umma_instr_entry_2_valid_nxt = umma_instr_entry_2_valid;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b00 : umma_instr_entry_id;
        end
        3'b011 : begin
            umma_instr_entry_0_valid_nxt = !umma_instr_entry_0_clear;
            umma_instr_entry_1_valid_nxt = !umma_instr_entry_1_clear;
            umma_instr_entry_2_valid_nxt = umma_instr_valid;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b10 : umma_instr_entry_id;
        end
        3'b100 : begin
            umma_instr_entry_0_valid_nxt = umma_instr_valid;
            umma_instr_entry_1_valid_nxt = umma_instr_entry_1_valid;
            umma_instr_entry_2_valid_nxt = !umma_instr_entry_2_clear;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b00 : umma_instr_entry_id;
        end
        3'b101 : begin
            umma_instr_entry_0_valid_nxt = !umma_instr_entry_0_clear;
            umma_instr_entry_1_valid_nxt = umma_instr_valid;
            umma_instr_entry_2_valid_nxt = !umma_instr_entry_2_clear;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b01 : umma_instr_entry_id;
        end
        3'b110 : begin
            umma_instr_entry_0_valid_nxt = umma_instr_valid;
            umma_instr_entry_1_valid_nxt = !umma_instr_entry_1_clear;
            umma_instr_entry_2_valid_nxt = !umma_instr_entry_2_clear;
            umma_instr_entry_id_nxt      = umma_instr_valid ? 2'b00 : umma_instr_entry_id;
        end
        3'b111 : begin
            umma_instr_entry_0_valid_nxt = umma_instr_entry_0_clear ? umma_instr_valid : umma_instr_entry_0_valid;
            umma_instr_entry_1_valid_nxt = umma_instr_entry_1_clear ? umma_instr_valid : umma_instr_entry_1_valid;
            umma_instr_entry_2_valid_nxt = umma_instr_entry_2_clear ? umma_instr_valid : umma_instr_entry_2_valid;
            umma_instr_entry_id_nxt      = umma_instr_valid ? (umma_instr_entry_0_clear ? 2'b00 : (umma_instr_entry_1_clear ? 2'b01 : 2'b10)) : umma_instr_entry_id;
        end
        default : begin
            umma_instr_entry_0_valid_nxt = 1'b0;
            umma_instr_entry_1_valid_nxt = 1'b0;
            umma_instr_entry_2_valid_nxt = 1'b0;
            umma_instr_entry_id_nxt      = 2'b00;
        end
    endcase
end


wire umma_inst_entry_0_reg_en = umma_instr_entry_0_valid_nxt & (!umma_instr_entry_0_valid);
wire umma_inst_entry_1_reg_en = umma_instr_entry_1_valid_nxt & (!umma_instr_entry_1_valid);
wire umma_inst_entry_2_reg_en = umma_instr_entry_2_valid_nxt & (!umma_instr_entry_2_valid);
";

print "
//query lsvbase
wire umma_ls_vbase_query_valid = umma_instr_valid;
wire [$bwg_id_bit_width-1:0] umma_ls_vbase_query_local_bwg_id = umma_instr_common_info.local_bwg_id;
wire [$entry_id_bit_width-1:0] umma_ls_vbase_query_entry_id = umma_instr_entry_id_nxt;
wire ldlstmb_ls_vbase_query_valid = ldlstmb_instr_valid;
wire [$bwg_id_bit_width-1:0] ldlstmb_ls_vbase_query_local_bwg_id = ldlstmb_instr_common_info.local_bwg_id;
wire tembar_ls_vbase_query_valid = tembar_arbiter_valid;
wire [$bwg_id_bit_width-1:0] tembar_ls_vbase_query_local_bwg_id = tembar_arbiter_local_bwg_id;

wire umma_ls_vbase_valid;
wire [$ls_vbase_bit_width-1:0] umma_ls_vbase;
wire [$entry_id_bit_width-1:0] umma_ls_vbase_entry_id;
wire ldlstmb_ls_vbase_valid;
wire [$ls_vbase_bit_width-1:0] ldlstmb_ls_vbase;

/*gc_ppu_mma_ls_vbase_table AUTO_TEMPLATE(
);*/
gc_ppu_mma_ls_vbase_table u_ls_vbase_table(
/*AUTOINST*/
   );
";

foreach my $entry (0..$entry_number_m1){
print "
wire [$ls_vbase_bit_width-1:0] umma_entry_${entry}_ls_vbase;
wire umma_entry_${entry}_ls_vbase_reg_en = umma_ls_vbase_valid & (umma_instr_entry_id == ${entry_id_bit_width}'d${entry});
gc_den_reg #($ls_vbase_bit_width)
umma_entry_${entry}_ls_vbase_reg(
    .out (umma_entry_${entry}_ls_vbase), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_entry_${entry}_ls_vbase_reg_en),
    .in  (umma_ls_vbase)
);
";
}

foreach my $qppu (qw(0 1 2 3)) {
print "
wire qppu2ppu_${qppu}_req_umma_a_rd_wg_cnt = (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id == ${entry_id_bit_width}'d0) ? umma_instr_info_0[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id == ${entry_id_bit_width}'d1) ? umma_instr_info_1[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id == ${entry_id_bit_width}'d2) ? umma_instr_info_2[$wg_cnt_msb:$wg_cnt_lsb] : 1'b0;
";
}


foreach my $wg (qw(one two)) {
foreach my $qppu (qw(0 1 2 3)) {
if (${wg} eq 'one') {
print "
wire ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_a_rd_done & (!qppu2ppu_${qppu}_req_umma_a_rd_wg_cnt);";
}else {
print "
wire ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_a_rd_done & qppu2ppu_${qppu}_req_umma_a_rd_wg_cnt;";
}
print "
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu};
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_nxt = ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu} + ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_inc - ${wg}_wg_umma_inst_a_rd_mb_done;
wire ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_reg_en = ${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_inc | ${wg}_wg_umma_inst_a_rd_mb_done;
gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_reg(
    .out (${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_nxt)
);
`ifdef ASSERT_ON
${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}) |-> (!${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_inc)));
${wg}_wg_inst_a_rd_mb_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|${wg}_wg_inst_a_rd_mb_done_cnt_${qppu})) |-> (!${wg}_wg_umma_inst_a_rd_mb_done)));
`endif
";
}
print "
assign ${wg}_wg_umma_inst_a_rd_mb_done = (|${wg}_wg_inst_a_rd_mb_done_cnt_0) & 
                                       (|${wg}_wg_inst_a_rd_mb_done_cnt_1) & 
                                       (|${wg}_wg_inst_a_rd_mb_done_cnt_2) & 
                                       (|${wg}_wg_inst_a_rd_mb_done_cnt_3) ;
";
}

foreach my $qppu (qw(0 1 2 3)) {
print "
wire qppu2ppu_${qppu}_req_umma_meta_rd_wg_cnt = (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id == ${entry_id_bit_width}'d0) ? umma_instr_info_0[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id == ${entry_id_bit_width}'d1) ? umma_instr_info_1[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id == ${entry_id_bit_width}'d2) ? umma_instr_info_2[$wg_cnt_msb:$wg_cnt_lsb] : 1'b0;
";
}


foreach my $wg (qw(one two)) {
foreach my $qppu (qw(0 1 2 3)) {
if (${wg} eq 'one') {
print "
wire ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_meta_rd_done & (!qppu2ppu_${qppu}_req_umma_meta_rd_wg_cnt);";
}else {
print "
wire ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_meta_rd_done & qppu2ppu_${qppu}_req_umma_meta_rd_wg_cnt;";
}
print "
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu};
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_nxt = ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu} + ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_inc - ${wg}_wg_umma_inst_meta_rd_mb_done;
wire ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_reg_en = ${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_inc | ${wg}_wg_umma_inst_meta_rd_mb_done;
gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_reg(
    .out (${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_nxt)
);
`ifdef ASSERT_ON
${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}) |-> (!${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_inc)));
${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|${wg}_wg_inst_meta_rd_mb_done_cnt_${qppu})) |-> (!${wg}_wg_umma_inst_meta_rd_mb_done)));
`endif
";
}
print "
assign ${wg}_wg_umma_inst_meta_rd_mb_done = (|${wg}_wg_inst_meta_rd_mb_done_cnt_0) & 
                                       (|${wg}_wg_inst_meta_rd_mb_done_cnt_1) & 
                                       (|${wg}_wg_inst_meta_rd_mb_done_cnt_2) & 
                                       (|${wg}_wg_inst_meta_rd_mb_done_cnt_3) ;
";
}

foreach my $qppu (qw(0 1 2 3)) {
print "
wire qppu2ppu_${qppu}_req_umma_sfa_rd_wg_cnt = (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id == ${entry_id_bit_width}'d0) ? umma_instr_info_0[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id == ${entry_id_bit_width}'d1) ? umma_instr_info_1[$wg_cnt_msb:$wg_cnt_lsb] :
                                         (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id == ${entry_id_bit_width}'d2) ? umma_instr_info_2[$wg_cnt_msb:$wg_cnt_lsb] : 1'b0;
";
}


foreach my $wg (qw(one two)) {
foreach my $qppu (qw(0 1 2 3)) {
if (${wg} eq 'one') {
print "
wire ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_sfa_rd_done & (!qppu2ppu_${qppu}_req_umma_sfa_rd_wg_cnt);";
}else {
print "
wire ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_inc = qppu2ppu_${qppu}_req_umma_sfa_rd_done & qppu2ppu_${qppu}_req_umma_sfa_rd_wg_cnt;";
}
print "
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu};
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_nxt = ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu} + ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_inc - ${wg}_wg_umma_inst_sfa_rd_mb_done;
wire ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_reg_en = ${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_inc | ${wg}_wg_umma_inst_sfa_rd_mb_done;
gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_reg(
    .out (${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_nxt)
);
`ifdef ASSERT_ON
${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}) |-> (!${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_inc)));
${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|${wg}_wg_inst_sfa_rd_mb_done_cnt_${qppu})) |-> (!${wg}_wg_umma_inst_sfa_rd_mb_done)));
`endif
";
}
print "
assign ${wg}_wg_umma_inst_sfa_rd_mb_done = (|${wg}_wg_inst_sfa_rd_mb_done_cnt_0) & 
                                       (|${wg}_wg_inst_sfa_rd_mb_done_cnt_1) & 
                                       (|${wg}_wg_inst_sfa_rd_mb_done_cnt_2) & 
                                       (|${wg}_wg_inst_sfa_rd_mb_done_cnt_3) ;
";
}

print "
wire one_wg_umma_inst_rd_done;
wire two_wg_umma_inst_rd_done;
";

foreach my $qppu (qw(0 1 2 3)) {
   print "
wire one_wg_umma_rd_done_cnt_${qppu}_inc = (umma_qppu_${qppu}_uop_done & (!umma_qppu_${qppu}_uop_wg_cnt) & umma_qppu_${qppu}_uop_is_last);
wire [$done_cnt_bit_width-1:0] one_wg_umma_rd_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] one_wg_umma_rd_done_cnt_${qppu}_nxt = one_wg_umma_rd_done_cnt_${qppu} + one_wg_umma_rd_done_cnt_${qppu}_inc - one_wg_umma_inst_rd_done;
wire one_wg_umma_rd_done_cnt_${qppu}_reg_en = one_wg_umma_rd_done_cnt_${qppu}_inc | one_wg_umma_inst_rd_done;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
one_wg_umma_rd_done_cnt_${qppu}_reg(
    .out (one_wg_umma_rd_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (one_wg_umma_rd_done_cnt_${qppu}_reg_en),
    .in  (one_wg_umma_rd_done_cnt_${qppu}_nxt)
);
";
}

foreach my $qppu (qw(0 1 2 3)) {
   print "
wire two_wg_umma_rd_done_cnt_${qppu}_inc = (umma_qppu_${qppu}_uop_done & (umma_qppu_${qppu}_uop_wg_cnt) & umma_qppu_${qppu}_uop_is_last);
wire [$done_cnt_bit_width-1:0] two_wg_umma_rd_done_cnt_${qppu};
wire [$done_cnt_bit_width-1:0] two_wg_umma_rd_done_cnt_${qppu}_nxt = two_wg_umma_rd_done_cnt_${qppu} + two_wg_umma_rd_done_cnt_${qppu}_inc - two_wg_umma_inst_rd_done;
wire two_wg_umma_rd_done_cnt_${qppu}_reg_en = two_wg_umma_rd_done_cnt_${qppu}_inc | two_wg_umma_inst_rd_done;
gc_dren_reg #($done_cnt_bit_width, {${done_cnt_bit_width}'b0})
two_wg_umma_rd_done_cnt_${qppu}_reg(
    .out (two_wg_umma_rd_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (two_wg_umma_rd_done_cnt_${qppu}_reg_en),
    .in  (two_wg_umma_rd_done_cnt_${qppu}_nxt)
);
";
}

print "
assign one_wg_umma_inst_rd_done = (|one_wg_umma_rd_done_cnt_0) & 
                                  (|one_wg_umma_rd_done_cnt_1) & 
                                  (|one_wg_umma_rd_done_cnt_2) & 
                                  (|one_wg_umma_rd_done_cnt_3) ;

assign two_wg_umma_inst_rd_done = (|two_wg_umma_rd_done_cnt_0) & 
                                  (|two_wg_umma_rd_done_cnt_1) & 
                                  (|two_wg_umma_rd_done_cnt_2) & 
                                  (|two_wg_umma_rd_done_cnt_3) ;

assign one_wg_umma_qppu0_done_cnt_is_zero = one_wg_umma_rd_done_cnt_0 == ${done_cnt_bit_width}'d0;
assign one_wg_umma_qppu1_done_cnt_is_zero = one_wg_umma_rd_done_cnt_1 == ${done_cnt_bit_width}'d0;
assign one_wg_umma_qppu2_done_cnt_is_zero = one_wg_umma_rd_done_cnt_2 == ${done_cnt_bit_width}'d0;
assign one_wg_umma_qppu3_done_cnt_is_zero = one_wg_umma_rd_done_cnt_3 == ${done_cnt_bit_width}'d0;
assign two_wg_umma_qppu0_done_cnt_is_zero = two_wg_umma_rd_done_cnt_0 == ${done_cnt_bit_width}'d0;
assign two_wg_umma_qppu1_done_cnt_is_zero = two_wg_umma_rd_done_cnt_1 == ${done_cnt_bit_width}'d0;
assign two_wg_umma_qppu2_done_cnt_is_zero = two_wg_umma_rd_done_cnt_2 == ${done_cnt_bit_width}'d0;
assign two_wg_umma_qppu3_done_cnt_is_zero = two_wg_umma_rd_done_cnt_3 == ${done_cnt_bit_width}'d0;

wire umma_inst_done = one_wg_umma_inst_rd_done | two_wg_umma_inst_rd_done;
";

print "
wire umma_instr_uop_use_meta = (umma_instr_uop_info[$sp_msb:$sp_lsb]);
wire umma_instr_uop_use_sfa = (|umma_instr_uop_info[$bs_msb:$bs_lsb]);
wire one_wg_umma_uop_issue_info_fifo_push = umma_instr_uop_valid & (~umma_instr_uop_info[$wg_cnt_msb:$wg_cnt_lsb]);
wire two_wg_umma_uop_issue_info_fifo_push = umma_instr_uop_valid & (umma_instr_uop_info[$wg_cnt_msb:$wg_cnt_lsb]);
";

foreach my $wg (qw(one two)) {
print "
wire ${wg}_wg_umma_uop_issue_info_fifo_pop = ${wg}_wg_umma_inst_rd_done;
wire [",1+1+1+1+1-1,":0] ${wg}_wg_umma_uop_issue_info_in = {umma_instr_uop_a_set_id,
                                        umma_instr_uop_meta_set_id,
                                        umma_instr_uop_use_meta,
                                        umma_instr_uop_sfa_set_id,
                                        umma_instr_uop_use_sfa};
wire [",1+1+1+1+1-1,":0] ${wg}_wg_umma_uop_issue_info_out;
wire ${wg}_wg_umma_uop_fifo_top_a_set_id;
wire ${wg}_wg_umma_uop_fifo_top_meta_set_id;
wire ${wg}_wg_umma_uop_fifo_top_use_meta;
wire ${wg}_wg_umma_uop_fifo_top_sfa_set_id;
wire ${wg}_wg_umma_uop_fifo_top_use_sfa;
assign {${wg}_wg_umma_uop_fifo_top_a_set_id,
        ${wg}_wg_umma_uop_fifo_top_meta_set_id,
        ${wg}_wg_umma_uop_fifo_top_use_meta,
        ${wg}_wg_umma_uop_fifo_top_sfa_set_id,
        ${wg}_wg_umma_uop_fifo_top_use_sfa} = ${wg}_wg_umma_uop_issue_info_out;

wire ${wg}_wg_umma_uop_issue_info_fifo_empty;
wire ${wg}_wg_umma_uop_issue_info_fifo_full;

AQ_fifo_flopped #(.DWIDTH(1+1+1+1+1),.DEPTH($uop_issue_info_fifo_depth))
${wg}_wg_umma_uop_issue_info_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (${wg}_wg_umma_uop_issue_info_fifo_push),
            .inData  (${wg}_wg_umma_uop_issue_info_in),
            .pop     (${wg}_wg_umma_uop_issue_info_fifo_pop),
            .outData (${wg}_wg_umma_uop_issue_info_out),
            .full    (${wg}_wg_umma_uop_issue_info_fifo_full),
            .empty   (${wg}_wg_umma_uop_issue_info_fifo_empty),
            .halfFull(),
            .idle    ());
";
}

print "
//instruction desc decoder
wire [$sp_sel_bit_width-1:0] umma_instr_sp_sel = umma_instr_bundle.g_umma.sp_sel;
wire [$sfb_id_bit_width-1:0] umma_instr_sfb_id = umma_instr_bundle.g_umma.sfb_id;
wire [$a_type_bit_width-1:0] umma_instr_a_type = umma_instr_bundle.g_umma.a_type;
wire [$b_type_bit_width-1:0] umma_instr_b_type = umma_instr_bundle.g_umma.b_type;
wire umma_instr_a_neg = umma_instr_bundle.g_umma.a_neg;
wire umma_instr_b_neg = umma_instr_bundle.g_umma.b_neg;
wire umma_instr_a_trans_en = umma_instr_bundle.g_umma.a_trans;
wire umma_instr_b_trans_en = umma_instr_bundle.g_umma.b_trans;
wire [$n_size_bit_width-1:0] umma_instr_n_size = umma_instr_bundle.g_umma.n_size;//N>>3
wire umma_instr_bs_type = umma_instr_bundle.g_umma.bs_type;//UE8M0:1, UE4M3:0
wire [$m_size_bit_width-1:0] umma_instr_m_size_temp = umma_instr_bundle.g_umma.m_size;
wire [$kind_bit_width-1:0] umma_instr_kind = umma_instr_bundle.g_umma.kind;
wire [$d_type_bit_width-1:0] umma_instr_d_type = ((umma_instr_kind == 3'h4)|(umma_instr_kind == 3'h5)) ? ${d_type_bit_width}'d1 : umma_instr_bundle.g_umma.d_type;//mx kind d_type = fp32
wire umma_instr_int_clamp = ((umma_instr_kind == 3'h4)|(umma_instr_kind == 3'h5)) ? 1'd0 : umma_instr_bundle.g_umma.int_clamp;
wire [$m_size_bit_width-1:0] umma_instr_m_size = ((umma_instr_kind == 3'h0)|(umma_instr_kind == 3'h1)|(umma_instr_kind == 3'h2)|(umma_instr_kind == 3'h3)) ? umma_instr_m_size_temp:
                               ((umma_instr_kind == 3'h4)|(umma_instr_kind == 3'h5)) ? {umma_instr_m_size_temp[1:0],2'b0} : 4'h0;//M>>5

wire [$sfa_id_bit_width-1:0] umma_instr_sfa_id = umma_instr_bundle.g_umma.sfa_id;
wire umma_instr_ws = umma_instr_bundle.g_umma.ws;
wire [$max_shift_bit_width-1:0] umma_instr_max_shift = ((!umma_instr_ws)|(umma_instr_kind == 3'h4)|(umma_instr_kind == 3'h5)) ? ${max_shift_bit_width}'d0 : umma_instr_bundle.g_umma.max_shift;
wire umma_instr_wg_cnt = umma_instr_common_info.wg_cnt;
wire umma_instr_sparse = umma_instr_bundle.g_umma.sp;
wire umma_instr_ppu_id = umma_instr_common_info.ppu_id;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] umma_instr_PC_plus_one = umma_instr_common_info.PC_plus_one;
`endif

wire [",$d_mode_bit_width-1,":0] umma_instr_d_mode = ((!umma_instr_wg_cnt) & (umma_instr_m_size == ${m_size_bit_width}'h1) & umma_instr_ws) ? S_1X4_F ://S-1x4-F
                               ((!umma_instr_wg_cnt) & (umma_instr_m_size == ${m_size_bit_width}'h2) & umma_instr_ws) ? S_2X2_F ://S-2x2-F
                               ((!umma_instr_wg_cnt) & (umma_instr_m_size == ${m_size_bit_width}'h2) & (!umma_instr_ws)) ? S_4X1_H ://S-4x1-H
                               ((!umma_instr_wg_cnt) & (umma_instr_m_size == ${m_size_bit_width}'h4)) ? S_4X1_F ://S-4x1-F
                               (umma_instr_wg_cnt & (!umma_instr_sparse) & (umma_instr_m_size == ${m_size_bit_width}'h4) & (!umma_instr_ws)) ? D_2X2_F ://D-2x2-F
                               (umma_instr_wg_cnt & umma_instr_sparse & (umma_instr_m_size == ${m_size_bit_width}'h4) & (!umma_instr_ws)) ? D_4X1_H ://D-4x1-H
                               (umma_instr_wg_cnt & (umma_instr_m_size == ${m_size_bit_width}'h8) & (!umma_instr_ws)) ? D_4X1_F : 3'd7;//D-4x1-F

wire [",$b_sub_buf_num_bit_width-1,":0] umma_b_sub_buf_num = (umma_instr_ws & (!umma_instr_wg_cnt) & (!umma_instr_sparse) & (umma_instr_n_size == ${n_size_bit_width}'d8)) ? ${b_sub_buf_num_bit_width}'d4 :
                                   (umma_instr_ws & (!umma_instr_wg_cnt) & (!umma_instr_sparse) & (umma_instr_n_size == ${n_size_bit_width}'d16)) ? ${b_sub_buf_num_bit_width}'d2 :
                                   (umma_instr_ws & (!umma_instr_wg_cnt) & umma_instr_sparse & (umma_instr_n_size == ${n_size_bit_width}'d8)) ? ${b_sub_buf_num_bit_width}'d2 : ${b_sub_buf_num_bit_width}'d1;

wire [$umma_instr_idesc_bit_width-1:0] umma_instr_idesc_bundle = {umma_instr_max_shift,umma_instr_sfa_id,umma_instr_m_size,umma_instr_bs_type,umma_instr_n_size,
                                                             umma_instr_b_trans_en,umma_instr_a_trans_en,umma_instr_b_neg,umma_instr_a_neg,umma_instr_b_type,
                                                             umma_instr_a_type,umma_instr_sfb_id,umma_instr_d_type,umma_instr_int_clamp,umma_instr_sp_sel};


//local storage desc decoder
wire [$ls_desc_bit_width-1:0] umma_instr_a_local_desc = umma_instr_bundle.g_umma.a_ls_desc;
wire [$matrix_start_addr_bit_width-1:0] umma_instr_a_ls_addr = umma_instr_a_local_desc[13:0];
wire [$lbo_bit_width-1:0] umma_instr_a_ls_lbo = umma_instr_a_local_desc[29:16];
wire [$sbo_bit_width-1:0] umma_instr_a_ls_sbo = umma_instr_a_local_desc[45:32];
wire [$swizzle_mode_bit_width-1:0]  umma_instr_a_ls_sw_mode = umma_instr_a_local_desc[63:61];
wire [$umma_instr_ls_desc_bit_width-1:0] umma_instr_a_ls_desc_bundle = {umma_instr_a_ls_sw_mode,umma_instr_a_ls_sbo,umma_instr_a_ls_lbo,umma_instr_a_ls_addr};

wire [$ls_desc_bit_width-1:0] umma_instr_b_local_desc = umma_instr_bundle.g_umma.b_ls_desc;
wire [$matrix_start_addr_bit_width-1:0] umma_instr_b_ls_addr = umma_instr_b_local_desc[13:0];
wire [$lbo_bit_width-1:0] umma_instr_b_ls_lbo = umma_instr_b_local_desc[29:16];
wire [$sbo_bit_width-1:0] umma_instr_b_ls_sbo = umma_instr_b_local_desc[45:32];
wire [$swizzle_mode_bit_width-1:0]  umma_instr_b_ls_sw_mode = umma_instr_b_local_desc[63:61];
wire [$umma_instr_ls_desc_bit_width-1:0] umma_instr_b_ls_desc_bundle = {umma_instr_b_ls_sw_mode,umma_instr_b_ls_sbo,umma_instr_b_ls_lbo,umma_instr_b_ls_addr};

wire [$instr_age_bit_width-1:0] umma_instr_age = umma_instr_common_info.instr_age;
wire [$b_buf_sel_bit_width-1:0] umma_instr_v_buf_sel = umma_instr_bundle.g_umma.b_buf_sel;
wire [$b_buf_sel_bit_width-1:0] umma_instr_p_buf_sel = (!umma_instr_ws) ? ${b_buf_sel_bit_width}'d0 :
                                     ((!umma_instr_wg_cnt) & (!umma_instr_sparse) & (umma_instr_n_size == ${n_size_bit_width}'d8)) ? umma_instr_v_buf_sel :
                                     ((!umma_instr_wg_cnt) & (!umma_instr_sparse) & (umma_instr_n_size == ${n_size_bit_width}'d16)) ? {1'b0,umma_instr_v_buf_sel[0]} :
                                     ((!umma_instr_wg_cnt) & umma_instr_sparse & (umma_instr_n_size == ${n_size_bit_width}'d8)) ? {1'b0,umma_instr_v_buf_sel[0]} : ${b_buf_sel_bit_width}'d0;//ws = 0 or (ws = 1, 1wg, sp=0, n=256) or (ws = 1, 1wg, sp=1, n=128)
wire [$dscale_bit_width-1:0] umma_instr_dscale = umma_instr_bundle.g_umma.dscale;
wire umma_instr_acc = umma_instr_bundle.g_umma.acc;
wire umma_instr_aloc = umma_instr_bundle.g_umma.aloc;
wire [$bs_bit_width-1:0] umma_instr_bs = umma_instr_bundle.g_umma.bs;
wire umma_instr_a_keep = umma_instr_bundle.g_umma.a_keep;
wire umma_instr_a_reuse = umma_instr_bundle.g_umma.a_reuse;
wire umma_instr_b_keep = umma_instr_bundle.g_umma.b_keep;
wire umma_instr_b_reuse = umma_instr_bundle.g_umma.b_reuse;
wire [$mb_addr_bit_width-1:0] umma_instr_meta_mb_addr = umma_instr_bundle.g_umma.meta_mb_addr;
wire [$mb_addr_bit_width-1:0] umma_instr_sfa_mb_addr = umma_instr_bundle.g_umma.sfa_mb_addr;
wire [$mb_addr_bit_width-1:0] umma_instr_sfb_mb_addr = umma_instr_bundle.g_umma.sfb_mb_addr;
wire [$mb_addr_bit_width-1:0] umma_instr_d_mb_addr = umma_instr_bundle.g_umma.d_mb_addr;
wire [$mb_addr_bit_width-1:0] umma_instr_a_mb_addr = umma_instr_a_local_desc[$mb_addr_bit_width-1:0];
wire umma_instr_mask_en = umma_instr_bundle.g_umma.mask_en;
wire [$mask_data_bit_width-1:0] umma_instr_mask_data = umma_instr_bundle.g_umma.mask_data;
wire [$group_number_bit_width-1:0] umma_instr_group_number = umma_instr_common_info.group_number;
wire [$qppu_id_bit_width-1:0] umma_instr_qppu_id = umma_instr_common_info.qppu_id;
wire [$group_id_bit_width-1:0] umma_instr_group_id = {umma_instr_qppu_id,umma_instr_group_number};

wire [$umma_instr_data_bit_width-1:0] umma_instr_data = {umma_instr_d_mb_addr,
                                  umma_instr_sfb_mb_addr,
                                  umma_instr_sfa_mb_addr,
                                  umma_instr_meta_mb_addr,
                                  umma_instr_a_mb_addr,//[199:40]
                                  umma_instr_b_reuse,
                                  umma_instr_b_keep,
                                  umma_instr_a_reuse,
                                  umma_instr_a_keep,
                                  umma_instr_sparse,
                                  umma_instr_bs,
                                  umma_instr_ws,
                                  umma_instr_aloc,
                                  umma_instr_acc,//[39:30]
                                  umma_instr_dscale,
                                  umma_instr_v_buf_sel,
                                  umma_instr_p_buf_sel,
                                  umma_instr_kind,
                                  umma_b_sub_buf_num,
                                  umma_instr_d_mode,
                                  umma_instr_wg_cnt,
                                  umma_instr_age};//[29:0]

`ifdef VIVANTE_DV_DEBUG
wire [$umma_instr_info_bit_width+$pc_width-1:0] umma_instr_info_nxt = {umma_instr_PC_plus_one,
                                                        umma_instr_ppu_id,umma_instr_group_number,umma_instr_qppu_id,//[457:451]
`else
wire [$umma_instr_info_bit_width-1:0] umma_instr_info_nxt = {umma_instr_ppu_id,umma_instr_group_number,umma_instr_qppu_id,//[457:451]
`endif
                                                        umma_instr_mask_en,umma_instr_mask_data,//[450:322]
                                                        umma_instr_b_ls_desc_bundle,umma_instr_a_ls_desc_bundle,//[321:232]
                                                        umma_instr_idesc_bundle,//[231:200]
                                                        umma_instr_data};//[199:0]

";


print "
//A buffer set id 
wire umma_instr_is_half = (umma_instr_d_mode == S_4X1_H) | (umma_instr_d_mode == D_4X1_H);
wire umma_instr_lane_id_is_16 = umma_instr_d_mb_addr[20:16] == 5'd16;
wire umma_instr_a_keep_flop;
wire [$a_keep_info_bit_width-1:0] umma_instr_a_reuse_index_flop;
wire [$a_keep_info_bit_width-1:0] umma_instr_a_reuse_index = {umma_instr_wg_cnt,umma_instr_ppu_id,umma_instr_qppu_id,umma_instr_group_number,umma_instr_aloc,umma_instr_is_half,umma_instr_lane_id_is_16};

gc_dren_reg #(1+$a_keep_info_bit_width, {1'b0,${a_keep_info_bit_width}'b0})
umma_inst_reuse_reg(
    .out ({umma_instr_a_keep_flop,umma_instr_a_reuse_index_flop}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_valid), 
    .in  ({umma_instr_a_keep,umma_instr_a_reuse_index})
);

wire umma_instr_a_reuse_hit = umma_instr_valid & umma_instr_a_reuse & umma_instr_a_keep_flop & (umma_instr_a_reuse_index == umma_instr_a_reuse_index_flop);

wire umma_instr_a_set_id;
wire umma_instr_a_set_id_nxt = umma_instr_a_reuse_hit ? umma_instr_a_set_id : (!umma_instr_a_set_id);

gc_dren_reg #(1, {1'b1}) 
umma_instr_a_set_id_reg(.clk(clk_gated), .reset_(reset_),
  .en (umma_instr_valid),
  .in (umma_instr_a_set_id_nxt),
  .out(umma_instr_a_set_id)
);

//umma inst age, 2bit
wire [1:0] umma_instr_simple_age;
wire [1:0] umma_instr_simple_age_nxt = umma_instr_simple_age + 2'b1;

gc_dren_reg #(2, {2'd0})
umma_instr_simple_age_reg(
    .out (umma_instr_simple_age), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_valid), 
    .in  (umma_instr_simple_age_nxt)
);
";

print "
//a set distribution
//umma issue read waiting fifo
//pop and then next inst can read
wire umma_instr_set_0_fifo_top_type;
wire umma_instr_set_0_fifo_top_reuse_hit;
wire [$entry_id_bit_width-1:0] umma_instr_set_0_fifo_top_entry_id;

wire umma_a_read_ctrl_set_0_fifo_empty;
wire umma_a_read_ctrl_set_0_fifo_full;

wire umma_a_read_ctrl_set_0_fifo_push = umma_instr_valid & (!umma_instr_a_set_id_nxt) & (!umma_a_read_ctrl_set_0_fifo_full);
wire umma_a_read_ctrl_set_0_fifo_pop = ((one_wg_umma_inst_rd_done & (!one_wg_umma_uop_fifo_top_a_set_id)) | 
                                        (two_wg_umma_inst_rd_done & (!two_wg_umma_uop_fifo_top_a_set_id)));

AQ_fifo_flopped #(.DWIDTH(1+1+$entry_id_bit_width),.DEPTH($a_set_read_ctrl_fifo_depth))
umma_a_read_ctrl_set_0_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_a_read_ctrl_set_0_fifo_push),
            .inData  ({umma_instr_a_reuse_hit,umma_instr_aloc,umma_instr_entry_id_nxt}),
            .pop     (umma_a_read_ctrl_set_0_fifo_pop),
            .outData ({umma_instr_set_0_fifo_top_reuse_hit,umma_instr_set_0_fifo_top_type,umma_instr_set_0_fifo_top_entry_id}),
            .full    (umma_a_read_ctrl_set_0_fifo_full),
            .empty   (umma_a_read_ctrl_set_0_fifo_empty),
            .halfFull(),
            .idle    ());

wire umma_instr_set_1_fifo_top_type;
wire umma_instr_set_1_fifo_top_reuse_hit;
wire [$entry_id_bit_width-1:0] umma_instr_set_1_fifo_top_entry_id;

wire umma_a_read_ctrl_set_1_fifo_empty;
wire umma_a_read_ctrl_set_1_fifo_full;

wire umma_a_read_ctrl_set_1_fifo_push = umma_instr_valid & umma_instr_a_set_id_nxt & (!umma_a_read_ctrl_set_1_fifo_full);
wire umma_a_read_ctrl_set_1_fifo_pop = ((one_wg_umma_inst_rd_done & one_wg_umma_uop_fifo_top_a_set_id) | 
                                        (two_wg_umma_inst_rd_done & two_wg_umma_uop_fifo_top_a_set_id));

AQ_fifo_flopped #(.DWIDTH(1+1+$entry_id_bit_width),.DEPTH($a_set_read_ctrl_fifo_depth))
umma_a_read_ctrl_set_1_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_a_read_ctrl_set_1_fifo_push),
            .inData  ({umma_instr_a_reuse_hit,umma_instr_aloc,umma_instr_entry_id_nxt}),
            .pop     (umma_a_read_ctrl_set_1_fifo_pop),
            .outData ({umma_instr_set_1_fifo_top_reuse_hit,umma_instr_set_1_fifo_top_type,umma_instr_set_1_fifo_top_entry_id}),
            .full    (umma_a_read_ctrl_set_1_fifo_full),
            .empty   (umma_a_read_ctrl_set_1_fifo_empty),
            .halfFull(),
            .idle    ());

assign umma_a_read_ctrl_set_0_fifo_live = (!umma_a_read_ctrl_set_0_fifo_empty);
assign umma_a_read_ctrl_set_1_fifo_live = (!umma_a_read_ctrl_set_1_fifo_empty);

wire umma_a_read_ctrl_set_0_fifo_pop_flop;
gc_dren_reg #(1, 1'd0)
umma_a_read_ctrl_set_0_fifo_pop_flop_reg(
    .out (umma_a_read_ctrl_set_0_fifo_pop_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{umma_a_read_ctrl_set_0_fifo_pop,umma_a_read_ctrl_set_0_fifo_pop_flop}), 
    .in  (umma_a_read_ctrl_set_0_fifo_pop)
);

wire cbdata2ppu_mma_a_rd_done_set_id = (cbdata2ppu_mma_a_rd_pkt.entry_id == 2'd0) ? umma_instr_a_set_id_0 :
                                       (cbdata2ppu_mma_a_rd_pkt.entry_id == 2'd1) ? umma_instr_a_set_id_1 :
                                       (cbdata2ppu_mma_a_rd_pkt.entry_id == 2'd2) ? umma_instr_a_set_id_2 : 1'b0;

wire ppu2cbdata_mma_a_set_0_available;
wire ppu2cbdata_mma_a_set_0_available_clr = cbdata2ppu_mma_a_rd_done & (cbdata2ppu_mma_a_rd_pkt.entry_id == umma_instr_set_0_fifo_top_entry_id) & (!umma_a_read_ctrl_set_0_fifo_empty) & (!cbdata2ppu_mma_a_rd_done_set_id);
wire ppu2cbdata_mma_a_set_0_available_push_set = (umma_a_read_ctrl_set_0_fifo_push & umma_a_read_ctrl_set_0_fifo_empty);
wire ppu2cbdata_mma_a_set_0_available_pop_set = (umma_a_read_ctrl_set_0_fifo_pop_flop & (!umma_a_read_ctrl_set_0_fifo_empty));
wire ppu2cbdata_mma_a_set_0_available_nxt = ppu2cbdata_mma_a_set_0_available_clr ? 1'b0 : 
                                            ppu2cbdata_mma_a_set_0_available_push_set ? ((!umma_instr_aloc) & (!umma_instr_a_reuse_hit)) :
                                            ppu2cbdata_mma_a_set_0_available_pop_set ? ((!umma_instr_set_0_fifo_top_type) & (!umma_instr_set_0_fifo_top_reuse_hit) & (!umma_a_read_ctrl_set_0_fifo_empty)) : ppu2cbdata_mma_a_set_0_available;
wire ppu2cbdata_mma_a_set_0_available_reg_en = ppu2cbdata_mma_a_set_0_available_clr | ppu2cbdata_mma_a_set_0_available_pop_set | ppu2cbdata_mma_a_set_0_available_push_set;
gc_dren_reg #(1, 1'd0)
ppu2cbdata_mma_a_set_0_available_reg(
    .out (ppu2cbdata_mma_a_set_0_available), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2cbdata_mma_a_set_0_available_reg_en), 
    .in  (ppu2cbdata_mma_a_set_0_available_nxt)
);

wire ppu2cbdata_mma_a_set_0_available_flop;
gc_dren_reg #(1, 1'd0)
ppu2cbdata_mma_a_set_0_available_flop_reg(
    .out (ppu2cbdata_mma_a_set_0_available_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{ppu2cbdata_mma_a_set_0_available,ppu2cbdata_mma_a_set_0_available_flop}), 
    .in  (ppu2cbdata_mma_a_set_0_available)
);

assign ppu_mma2cbdata_a_set_available_set_pkt.set_0 = ppu2cbdata_mma_a_set_0_available & (!ppu2cbdata_mma_a_set_0_available_flop);

wire umma_a_read_ctrl_set_1_fifo_pop_flop;
gc_dren_reg #(1, 1'd0)
umma_a_read_ctrl_set_1_fifo_pop_flop_reg(
    .out (umma_a_read_ctrl_set_1_fifo_pop_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{umma_a_read_ctrl_set_1_fifo_pop,umma_a_read_ctrl_set_1_fifo_pop_flop}), 
    .in  (umma_a_read_ctrl_set_1_fifo_pop)
);

wire ppu2cbdata_mma_a_set_1_available;
wire ppu2cbdata_mma_a_set_1_available_clr = cbdata2ppu_mma_a_rd_done & (cbdata2ppu_mma_a_rd_pkt.entry_id == umma_instr_set_1_fifo_top_entry_id) & (!umma_a_read_ctrl_set_1_fifo_empty) & (cbdata2ppu_mma_a_rd_done_set_id);
wire ppu2cbdata_mma_a_set_1_available_push_set = (umma_a_read_ctrl_set_1_fifo_push & umma_a_read_ctrl_set_1_fifo_empty);
wire ppu2cbdata_mma_a_set_1_available_pop_set = (umma_a_read_ctrl_set_1_fifo_pop_flop & (!umma_a_read_ctrl_set_1_fifo_empty));
wire ppu2cbdata_mma_a_set_1_available_nxt = ppu2cbdata_mma_a_set_1_available_clr ? 1'b0 : 
                                            ppu2cbdata_mma_a_set_1_available_push_set ? ((!umma_instr_aloc) & (!umma_instr_a_reuse_hit)) :
                                            ppu2cbdata_mma_a_set_1_available_pop_set ? ((!umma_instr_set_1_fifo_top_type) & (!umma_instr_set_1_fifo_top_reuse_hit) & (!umma_a_read_ctrl_set_1_fifo_empty)) : ppu2cbdata_mma_a_set_1_available;
wire ppu2cbdata_mma_a_set_1_available_reg_en = ppu2cbdata_mma_a_set_1_available_clr | ppu2cbdata_mma_a_set_1_available_pop_set | ppu2cbdata_mma_a_set_1_available_push_set;
gc_dren_reg #(1, 1'd0)
ppu2cbdata_mma_a_set_1_available_reg(
    .out (ppu2cbdata_mma_a_set_1_available), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2cbdata_mma_a_set_1_available_reg_en), 
    .in  (ppu2cbdata_mma_a_set_1_available_nxt)
);

wire ppu2cbdata_mma_a_set_1_available_flop;
gc_dren_reg #(1, 1'd0)
ppu2cbdata_mma_a_set_1_available_flop_reg(
    .out (ppu2cbdata_mma_a_set_1_available_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{ppu2cbdata_mma_a_set_1_available,ppu2cbdata_mma_a_set_1_available_flop}), 
    .in  (ppu2cbdata_mma_a_set_1_available)
);

assign ppu_mma2cbdata_a_set_available_set_pkt.set_1 = ppu2cbdata_mma_a_set_1_available & (!ppu2cbdata_mma_a_set_1_available_flop);

wire [$entry_id_bit_width-1:0] umma_instr_mb_a_set_0_entry_id = umma_instr_set_0_fifo_top_entry_id;
wire [$entry_id_bit_width-1:0] umma_instr_mb_a_set_1_entry_id = umma_instr_set_1_fifo_top_entry_id;

wire umma_instr_mb_a_set_0_available;
wire umma_instr_mb_a_set_0_available_clr = umma_a_mb_info_update_valid & (!umma_a_mb_set_id) & (!umma_a_mb_reuse_hit) & (!umma_a_read_ctrl_set_0_fifo_empty) & (umma_a_mb_update_entry_id == umma_instr_mb_a_set_0_entry_id);
wire umma_instr_mb_a_set_0_available_push_set = (umma_a_read_ctrl_set_0_fifo_push & umma_a_read_ctrl_set_0_fifo_empty);
wire umma_instr_mb_a_set_0_available_pop_set = (umma_a_read_ctrl_set_0_fifo_pop_flop & (!umma_a_read_ctrl_set_0_fifo_empty));
wire umma_instr_mb_a_set_0_available_nxt = umma_instr_mb_a_set_0_available_clr ? 1'b0 : 
                                           umma_instr_mb_a_set_0_available_push_set ? (umma_instr_aloc & (!umma_instr_a_reuse_hit)) :
                                           umma_instr_mb_a_set_0_available_pop_set ? (umma_instr_set_0_fifo_top_type & (!umma_instr_set_0_fifo_top_reuse_hit) & (!umma_a_read_ctrl_set_0_fifo_empty)) : umma_instr_mb_a_set_0_available;
wire umma_instr_mb_a_set_0_available_reg_en = umma_instr_mb_a_set_0_available_clr | umma_instr_mb_a_set_0_available_pop_set | umma_instr_mb_a_set_0_available_push_set;
gc_dren_reg #(1, 1'd0)
umma_instr_mb_a_set_0_available_reg(
    .out (umma_instr_mb_a_set_0_available), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_mb_a_set_0_available_reg_en), 
    .in  (umma_instr_mb_a_set_0_available_nxt)
);

wire umma_instr_mb_a_set_1_available;
wire umma_instr_mb_a_set_1_available_clr = umma_a_mb_info_update_valid & umma_a_mb_set_id & (!umma_a_mb_reuse_hit) & (!umma_a_read_ctrl_set_1_fifo_empty) & (umma_a_mb_update_entry_id == umma_instr_mb_a_set_1_entry_id);
wire umma_instr_mb_a_set_1_available_push_set = (umma_a_read_ctrl_set_1_fifo_push & umma_a_read_ctrl_set_1_fifo_empty);
wire umma_instr_mb_a_set_1_available_pop_set = (umma_a_read_ctrl_set_1_fifo_pop_flop & (!umma_a_read_ctrl_set_1_fifo_empty));
wire umma_instr_mb_a_set_1_available_nxt = umma_instr_mb_a_set_1_available_clr ? 1'b0 : 
                                           umma_instr_mb_a_set_1_available_push_set ? (umma_instr_aloc & (!umma_instr_a_reuse_hit)) :
                                           umma_instr_mb_a_set_1_available_pop_set ? (umma_instr_set_1_fifo_top_type & (!umma_instr_set_1_fifo_top_reuse_hit) & (!umma_a_read_ctrl_set_1_fifo_empty)) : umma_instr_mb_a_set_1_available;
wire umma_instr_mb_a_set_1_available_reg_en = umma_instr_mb_a_set_1_available_clr | umma_instr_mb_a_set_1_available_pop_set | umma_instr_mb_a_set_1_available_push_set;
gc_dren_reg #(1, 1'd0)
umma_instr_mb_a_set_1_available_reg(
    .out (umma_instr_mb_a_set_1_available), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_mb_a_set_1_available_reg_en), 
    .in  (umma_instr_mb_a_set_1_available_nxt)
);

wire umma_instr_reuse_fifo_top_type;
wire umma_instr_reuse_fifo_top_reuse_hit;
wire [$entry_id_bit_width-1:0] umma_instr_reuse_fifo_top_entry_id;
wire umma_a_read_ctrl_reuse_fifo_empty;
wire umma_a_read_ctrl_reuse_fifo_full;

wire umma_a_read_ctrl_reuse_fifo_push = umma_instr_valid & (!umma_a_read_ctrl_reuse_fifo_full);
wire umma_a_read_ctrl_reuse_fifo_pop = (!umma_a_read_ctrl_reuse_fifo_empty) & 
                                       ((umma_instr_reuse_fifo_top_entry_id == ${entry_id_bit_width}'d0) ? umma_a_entry_0_rd_ready :
                                        (umma_instr_reuse_fifo_top_entry_id == ${entry_id_bit_width}'d1) ? umma_a_entry_1_rd_ready :
                                        (umma_instr_reuse_fifo_top_entry_id == ${entry_id_bit_width}'d2) ? umma_a_entry_2_rd_ready : 1'b0);

AQ_fifo_flopped #(.DWIDTH(1+1+$entry_id_bit_width),.DEPTH(5))
umma_a_read_ctrl_reuse_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_a_read_ctrl_reuse_fifo_push),
            .inData  ({umma_instr_a_reuse_hit,umma_instr_aloc,umma_instr_entry_id_nxt}),
            .pop     (umma_a_read_ctrl_reuse_fifo_pop),
            .outData ({umma_instr_reuse_fifo_top_reuse_hit,umma_instr_reuse_fifo_top_type,umma_instr_reuse_fifo_top_entry_id}),
            .full    (umma_a_read_ctrl_reuse_fifo_full),
            .empty   (umma_a_read_ctrl_reuse_fifo_empty),
            .halfFull(),
            .idle    ());
";

print "
assign umma_instr_set_ctrl_fifo_ready = (!umma_a_read_ctrl_set_0_fifo_full) & (!umma_a_read_ctrl_set_1_fifo_full) & (!umma_a_read_ctrl_reuse_fifo_full);
";

print "
//meta set distribution
wire [2:0] umma_meta_set_0_use_cnt;
wire umma_meta_set_0_use_cnt_mb_inc = (umma_meta_read_src_done & (!umma_meta_set_id));
wire umma_meta_set_0_use_cnt_dec = ((one_wg_umma_inst_rd_done & (!one_wg_umma_uop_fifo_top_meta_set_id) & one_wg_umma_uop_fifo_top_use_meta) | 
                                    (two_wg_umma_inst_rd_done & (!two_wg_umma_uop_fifo_top_meta_set_id) & two_wg_umma_uop_fifo_top_use_meta));

wire [2:0] umma_meta_set_0_use_cnt_nxt = umma_meta_set_0_use_cnt + umma_meta_set_0_use_cnt_mb_inc - umma_meta_set_0_use_cnt_dec;
wire umma_meta_set_0_cnt_reg_en =  umma_meta_set_0_use_cnt_mb_inc | umma_meta_set_0_use_cnt_dec;

gc_dren_reg #(3, {3'd0})
umma_meta_set_0_cnt_reg(
    .out (umma_meta_set_0_use_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_meta_set_0_cnt_reg_en), 
    .in  (umma_meta_set_0_use_cnt_nxt)
);

wire [2:0] umma_meta_set_1_use_cnt;
wire umma_meta_set_1_use_cnt_mb_inc = (umma_meta_read_src_done & umma_meta_set_id);
wire umma_meta_set_1_use_cnt_dec = ((one_wg_umma_inst_rd_done & one_wg_umma_uop_fifo_top_meta_set_id & one_wg_umma_uop_fifo_top_use_meta) | 
                                    (two_wg_umma_inst_rd_done & two_wg_umma_uop_fifo_top_meta_set_id & two_wg_umma_uop_fifo_top_use_meta));

wire [2:0] umma_meta_set_1_use_cnt_nxt = umma_meta_set_1_use_cnt + umma_meta_set_1_use_cnt_mb_inc - umma_meta_set_1_use_cnt_dec;
wire umma_meta_set_1_cnt_reg_en =  umma_meta_set_1_use_cnt_mb_inc | umma_meta_set_1_use_cnt_dec;

gc_dren_reg #(3, {3'd0})
umma_meta_set_1_cnt_reg(
    .out (umma_meta_set_1_use_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_meta_set_1_cnt_reg_en), 
    .in  (umma_meta_set_1_use_cnt_nxt)
);

wire umma_instr_meta_set_0_available = umma_meta_set_0_use_cnt == 3'd0;
wire umma_instr_meta_set_1_available = umma_meta_set_1_use_cnt == 3'd0;

assign one_wg_umma_uop_info_live = (!one_wg_umma_uop_issue_info_fifo_empty);
assign two_wg_umma_uop_info_live = (!two_wg_umma_uop_issue_info_fifo_empty);

wire umma_instr_meta_done =
    (one_wg_umma_inst_rd_done & one_wg_umma_uop_info_live & one_wg_umma_uop_fifo_top_use_meta) |
    (two_wg_umma_inst_rd_done & two_wg_umma_uop_info_live & two_wg_umma_uop_fifo_top_use_meta);

//sfa set distribution
wire [2:0] umma_sfa_set_0_use_cnt;
wire umma_sfa_set_0_use_cnt_mb_inc = (umma_sfa_read_src_done & (!umma_sfa_set_id));
wire umma_sfa_set_0_use_cnt_dec = ((one_wg_umma_inst_rd_done & (!one_wg_umma_uop_fifo_top_sfa_set_id) & one_wg_umma_uop_fifo_top_use_sfa) | 
                                   (two_wg_umma_inst_rd_done & (!two_wg_umma_uop_fifo_top_sfa_set_id) & two_wg_umma_uop_fifo_top_use_sfa));

wire [2:0] umma_sfa_set_0_use_cnt_nxt = umma_sfa_set_0_use_cnt + umma_sfa_set_0_use_cnt_mb_inc - umma_sfa_set_0_use_cnt_dec;
wire umma_sfa_set_0_cnt_reg_en =  umma_sfa_set_0_use_cnt_mb_inc | umma_sfa_set_0_use_cnt_dec;

gc_dren_reg #(3, {3'd0})
umma_sfa_set_0_cnt_reg(
    .out (umma_sfa_set_0_use_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_sfa_set_0_cnt_reg_en), 
    .in  (umma_sfa_set_0_use_cnt_nxt)
);

wire [2:0] umma_sfa_set_1_use_cnt;
wire umma_sfa_set_1_use_cnt_mb_inc = (umma_sfa_read_src_done & umma_sfa_set_id);
wire umma_sfa_set_1_use_cnt_dec = ((one_wg_umma_inst_rd_done & one_wg_umma_uop_fifo_top_sfa_set_id & one_wg_umma_uop_fifo_top_use_sfa) | 
                                   (two_wg_umma_inst_rd_done & two_wg_umma_uop_fifo_top_sfa_set_id & two_wg_umma_uop_fifo_top_use_sfa));

wire [2:0] umma_sfa_set_1_use_cnt_nxt = umma_sfa_set_1_use_cnt + umma_sfa_set_1_use_cnt_mb_inc - umma_sfa_set_1_use_cnt_dec;
wire umma_sfa_set_1_cnt_reg_en =  umma_sfa_set_1_use_cnt_mb_inc | umma_sfa_set_1_use_cnt_dec;

gc_dren_reg #(3, {3'd0})
umma_sfa_set_1_cnt_reg(
    .out (umma_sfa_set_1_use_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_sfa_set_1_cnt_reg_en), 
    .in  (umma_sfa_set_1_use_cnt_nxt)
);

wire umma_instr_sfa_set_0_available = umma_sfa_set_0_use_cnt == 3'd0;
wire umma_instr_sfa_set_1_available = umma_sfa_set_1_use_cnt == 3'd0;

wire umma_instr_sfa_done =
    (one_wg_umma_inst_rd_done & one_wg_umma_uop_info_live & one_wg_umma_uop_fifo_top_use_sfa) |
    (two_wg_umma_inst_rd_done & two_wg_umma_uop_info_live & two_wg_umma_uop_fifo_top_use_sfa);

`ifdef ASSERT_ON
//inst_rd_done is the pop of the uop issue info fifo, so the top payload it samples is valid on
//the same cycle. If a done ever arrived while that fifo was empty the payload would be stale and
//the meta/sfa use counts would retire the wrong set. The empty guard added to the done equations
//makes that harmless, and this assertion keeps the underlying invariant from silently breaking.
uop_info_live_on_done_check : assert property (@(posedge clk) disable iff (!reset_)
    (umma_inst_done) |-> (one_wg_umma_uop_info_live | two_wg_umma_uop_info_live))
    else \$error(\"gc_ppu_mma_instr_read_ctrl: uop info fifo empty on done, top payload is stale\");
`endif
";


foreach my $entry (0..$entry_number_m1){
print "
`ifdef VIVANTE_DV_DEBUG
gc_den_reg #($umma_instr_info_bit_width+$pc_width)
`else
gc_den_reg #($umma_instr_info_bit_width)
`endif
umma_instr_info_entry_${entry}_reg(
    .out (umma_instr_info_${entry}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inst_entry_${entry}_reg_en),
    .in  (umma_instr_info_nxt)
);

wire umma_instr_a_reuse_hit_${entry};

gc_dren_reg #(1+1, {1+1{1'b0}})
umma_instr_a_set_info_entry_${entry}_reg(
    .out ({umma_instr_a_reuse_hit_${entry},umma_instr_a_set_id_${entry}}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inst_entry_${entry}_reg_en),
    .in  ({umma_instr_a_reuse_hit,umma_instr_a_set_id_nxt})
);

wire [1:0] umma_instr_simple_age_${entry};
gc_dren_reg #(2, {2'b0})
umma_instr_simple_age_entry_${entry}_reg(
    .out (umma_instr_simple_age_${entry}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inst_entry_${entry}_reg_en),
    .in  (umma_instr_simple_age)
);

wire [$entry_id_bit_width-1:0] umma_instr_be_reuse_entry_id_${entry};
gc_dren_reg #($entry_id_bit_width, {${entry_id_bit_width}'b1})
umma_instr_be_reuse_entry_id_${entry}_reg(
    .out (umma_instr_be_reuse_entry_id_${entry}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inst_entry_${entry}_reg_en),
    .in  (umma_instr_entry_id)
);
";
}

foreach my $instr (0...2) {
print "
wire [$instr_age_bit_width-1:0] umma_instr_${instr}_instr_age = umma_instr_info_${instr}[$instr_age_msb:$instr_age_lsb];
wire umma_instr_${instr}_wg_cnt = umma_instr_info_${instr}[$wg_cnt_msb:$wg_cnt_lsb];
wire [$d_mode_bit_width-1:0] umma_instr_${instr}_d_mode = umma_instr_info_${instr}[$d_mode_msb:$d_mode_lsb];
wire [$b_sub_buf_num_bit_width-1:0] umma_instr_${instr}_b_sub_buf_num = umma_instr_info_${instr}[$b_sub_buf_num_msb:$b_sub_buf_num_lsb];
wire [$kind_bit_width-1:0] umma_instr_${instr}_kind = umma_instr_info_${instr}[$kind_msb:$kind_lsb];
wire [$b_buf_sel_bit_width-1:0] umma_instr_${instr}_p_buf_sel = umma_instr_info_${instr}[$p_buf_sel_msb:$p_buf_sel_lsb];
wire [$b_buf_sel_bit_width-1:0] umma_instr_${instr}_v_buf_sel = umma_instr_info_${instr}[$v_buf_sel_msb:$v_buf_sel_lsb];
wire [$dscale_bit_width-1:0] umma_instr_${instr}_dscale = umma_instr_info_${instr}[$dscale_msb:$dscale_lsb];
wire umma_instr_${instr}_acc = umma_instr_info_${instr}[$acc_msb:$acc_lsb];
wire umma_instr_${instr}_aloc = umma_instr_info_${instr}[$aloc_msb:$aloc_lsb];
wire umma_instr_${instr}_ws = umma_instr_info_${instr}[$ws_msb:$ws_lsb];
wire [$bs_bit_width-1:0] umma_instr_${instr}_bs = umma_instr_info_${instr}[$bs_msb:$bs_lsb];
wire umma_instr_${instr}_sp = umma_instr_info_${instr}[$sp_msb:$sp_lsb];
wire umma_instr_${instr}_a_keep = umma_instr_info_${instr}[$a_keep_msb:$a_keep_lsb];
wire umma_instr_${instr}_a_reuse = umma_instr_info_${instr}[$a_reuse_msb:$a_reuse_lsb];
wire umma_instr_${instr}_b_keep = umma_instr_info_${instr}[$b_keep_msb:$b_keep_lsb];
wire umma_instr_${instr}_b_reuse = umma_instr_info_${instr}[$b_reuse_msb:$b_reuse_lsb];
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_a_mb_addr = umma_instr_info_${instr}[$a_mb_addr_msb:$a_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_meta_mb_addr = umma_instr_info_${instr}[$meta_mb_addr_msb:$meta_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_sfa_mb_addr = umma_instr_info_${instr}[$sfa_mb_addr_msb:$sfa_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_sfb_mb_addr = umma_instr_info_${instr}[$sfb_mb_addr_msb:$sfb_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_d_mb_addr = umma_instr_info_${instr}[$d_mb_addr_msb:$d_mb_addr_lsb];
wire [$sp_sel_bit_width-1:0] umma_instr_${instr}_sp_sel = umma_instr_info_${instr}[$sp_sel_msb:$sp_sel_lsb];
wire umma_instr_${instr}_int_clamp = umma_instr_info_${instr}[$int_clamp_msb:$int_clamp_lsb];
wire [$d_type_bit_width-1:0] umma_instr_${instr}_d_type = umma_instr_info_${instr}[$d_type_msb:$d_type_lsb];
wire [$sfb_id_bit_width-1:0] umma_instr_${instr}_sfb_id = umma_instr_info_${instr}[$sfb_id_msb:$sfb_id_lsb];
wire [$a_type_bit_width-1:0] umma_instr_${instr}_a_type = umma_instr_info_${instr}[$a_type_msb:$a_type_lsb];
wire [$b_type_bit_width-1:0] umma_instr_${instr}_b_type = umma_instr_info_${instr}[$b_type_msb:$b_type_lsb];
wire umma_instr_${instr}_a_neg = umma_instr_info_${instr}[$a_neg_msb:$a_neg_lsb];
wire umma_instr_${instr}_b_neg = umma_instr_info_${instr}[$b_neg_msb:$b_neg_lsb];
wire umma_instr_${instr}_a_trans = umma_instr_info_${instr}[$a_trans_msb:$a_trans_lsb];
wire umma_instr_${instr}_b_trans = umma_instr_info_${instr}[$b_trans_msb:$b_trans_lsb];
wire [$n_size_bit_width-1:0] umma_instr_${instr}_n_size = umma_instr_info_${instr}[$n_size_msb:$n_size_lsb];
wire umma_instr_${instr}_bs_type = umma_instr_info_${instr}[$bs_type_msb:$bs_type_lsb];
wire [$m_size_bit_width-1:0] umma_instr_${instr}_m_size = umma_instr_info_${instr}[$m_size_msb:$m_size_lsb];
wire [$sfa_id_bit_width-1:0] umma_instr_${instr}_sfa_id = umma_instr_info_${instr}[$sfa_id_msb:$sfa_id_lsb];
wire [$max_shift_bit_width-1:0] umma_instr_${instr}_max_shift = umma_instr_info_${instr}[$max_shift_msb:$max_shift_lsb];
wire [$mask_data_bit_width-1:0] umma_instr_${instr}_rmask = umma_instr_info_${instr}[$rmask_msb:$rmask_lsb];
wire [$cmask_desc_bit_width-1:0] umma_instr_${instr}_cmask_desc = umma_instr_info_${instr}[$cmask_desc_msb:$cmask_desc_lsb];
wire umma_instr_${instr}_mask_en = umma_instr_info_${instr}[$mask_en_msb:$mask_en_lsb];
wire [$qppu_id_bit_width-1:0] umma_instr_${instr}_qppu_id = umma_instr_info_${instr}[$qppu_id_msb:$qppu_id_lsb];
wire [$group_number_bit_width-1:0] umma_instr_${instr}_group_number = umma_instr_info_${instr}[$group_number_msb:$group_number_lsb];
wire [$group_id_bit_width-1:0] umma_instr_${instr}_group_id = {umma_instr_${instr}_qppu_id,umma_instr_${instr}_group_number};
wire umma_instr_${instr}_ppu_id = umma_instr_info_${instr}[$ppu_id_msb:$ppu_id_lsb];
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] umma_instr_${instr}_PC_plus_one = umma_instr_info_${instr}[$umma_instr_info_bit_width+$pc_width-1:$umma_instr_info_bit_width];
`endif
";
}

print "
wire [$opcode_bit_width-1:0] umma_instr_opcode = umma_instr_common_info.opcode;
wire [$opcode_bit_width-1:0] mbshift_instr_opcode = mbshift_instr_common_info.opcode;
wire mbshift_instr_wg_cnt = mbshift_instr_common_info.wg_cnt;
wire [$group_id_bit_width-1:0] mbshift_instr_group_id = {mbshift_instr_common_info.qppu_id,mbshift_instr_common_info.group_number};

wire umma_instr_uop_wg_cnt = umma_instr_uop_info[$wg_cnt_msb:$wg_cnt_lsb];

wire waiting_fifo_idle;
/*gc_ppu_mma_umma_waiting_fifo AUTO_TEMPLATE(
   .clk (clk_gated),
   .umma_instr_entry_id (umma_instr_entry_id_nxt),
   .ldlstmb_instr_\\(.*\\) (ldlstmb_instr_depchk_\\1),//instr ldlstmb from all instr fifo will to check dependency with umma
   .umma_a_read_src_done (umma_a_read_mb_src_done),
   .umma_a_entry_id (umma_a_mb_update_entry_id),
   .umma_sfa_read_src_done (umma_sfa_read_src_done),
   .umma_sfa_entry_id (umma_sfa_update_entry_id),
   .umma_meta_read_src_done (umma_meta_read_src_done),
   .umma_meta_entry_id (umma_meta_update_entry_id),
   
);*/
gc_ppu_mma_umma_waiting_fifo u_umma_waiting_fifo(/*AUTOINST*/   );

";

print "
assign ppu_pipe_tensor_subpipe_hmma_cycles_active_inc_temp= (umma_instr_entry_valid_vector[0] & (umma_instr_0_kind != ${kind_bit_width}'d2)) |
                                                            (umma_instr_entry_valid_vector[1] & (umma_instr_1_kind != ${kind_bit_width}'d2)) |
                                                            (umma_instr_entry_valid_vector[2] & (umma_instr_2_kind != ${kind_bit_width}'d2)) ;

assign ppu_pipe_tensor_subpipe_imma_cycles_active_inc_temp = (umma_instr_entry_valid_vector[0] & (umma_instr_0_kind == ${kind_bit_width}'d2)) |
                                                             (umma_instr_entry_valid_vector[1] & (umma_instr_1_kind == ${kind_bit_width}'d2)) |
                                                             (umma_instr_entry_valid_vector[2] & (umma_instr_2_kind == ${kind_bit_width}'d2)) ;
";

print "
wire [2:0] umma_matrix_a_from_ls_valid_vector;
assign umma_matrix_a_from_ls_valid_vector[0] = umma_instr_entry_valid_vector[0] & (!umma_instr_0_aloc); 
assign umma_matrix_a_from_ls_valid_vector[1] = umma_instr_entry_valid_vector[1] & (!umma_instr_1_aloc); 
assign umma_matrix_a_from_ls_valid_vector[2] = umma_instr_entry_valid_vector[2] & (!umma_instr_2_aloc);

wire [2:0] umma_matrix_a_from_mb_valid_vector;//umma_instr_info_0[49], aloc=1
assign umma_matrix_a_from_mb_valid_vector[0] = (umma_instr_entry_valid_vector[0] & umma_instr_0_aloc) ;
assign umma_matrix_a_from_mb_valid_vector[1] = (umma_instr_entry_valid_vector[1] & umma_instr_1_aloc) ;
assign umma_matrix_a_from_mb_valid_vector[2] = (umma_instr_entry_valid_vector[2] & umma_instr_2_aloc) ;

wire [2:0] umma_matrix_bs_valid_vector;//(|umma_instr_info_0[52:51]), bs!=0
assign umma_matrix_bs_valid_vector[0] = (umma_instr_entry_valid_vector[0] & (|umma_instr_0_bs)) ;
assign umma_matrix_bs_valid_vector[1] = (umma_instr_entry_valid_vector[1] & (|umma_instr_1_bs)) ;
assign umma_matrix_bs_valid_vector[2] = (umma_instr_entry_valid_vector[2] & (|umma_instr_2_bs)) ;

wire [2:0] umma_matrix_meta_valid_vector;//umma_instr_info_0[53], sparse=1
assign umma_matrix_meta_valid_vector[0] = (umma_instr_entry_valid_vector[0] & umma_instr_0_sp) ;
assign umma_matrix_meta_valid_vector[1] = (umma_instr_entry_valid_vector[1] & umma_instr_1_sp) ;
assign umma_matrix_meta_valid_vector[2] = (umma_instr_entry_valid_vector[2] & umma_instr_2_sp) ;

//only ws=1 and mask_en=1, cmask enable
//when ws=1, M=128 always S-4x1, M=64 always S-2x2, M=32 always S-1x4
wire umma_instr_0_cmask_enable = umma_instr_0_mask_en & umma_instr_0_ws;
wire umma_instr_1_cmask_enable = umma_instr_1_mask_en & umma_instr_1_ws;
wire umma_instr_2_cmask_enable = umma_instr_2_mask_en & umma_instr_2_ws;
";


print "
//select the oldest instruction to read LS
//matrixB read LS";

foreach my $entry (0..2) {
   print "
wire [$local_b_buffer_addr_bit_width-1:0] umma_b_entry_${entry}_buffer_base_addr;
wire umma_b_entry_${entry}_reuse_hit;
wire [",$local_b_buffer_depth-1,":0] ack_cnt_entry_${entry}_inc_mask;
";
}

print "
wire oldest_instr_b_valid;
wire [1:0] oldest_instr_b_entry_id;
wire [2:0] read_b_valid_vector;
wire [2:0] read_b_valid_vector_nxt;
wire read_b_valid_vector_reg_en = umma_b_info_update_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_b_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_b_info_update_valid & (umma_b_info_update_entry_id == 2'b0)) ? 1'b1 : read_b_valid_vector[0];
assign read_b_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_b_info_update_valid & (umma_b_info_update_entry_id == 2'b1)) ? 1'b1 : read_b_valid_vector[1];
assign read_b_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_b_info_update_valid & (umma_b_info_update_entry_id == 2'd2)) ? 1'b1 : read_b_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_b_valid_vector_reg(
    .out (read_b_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_b_valid_vector_reg_en),
    .in  (read_b_valid_vector_nxt)
);


wire [2:0] umma_instr_b_can_sel = umma_instr_entry_valid_vector & (~read_b_valid_vector);//read_b_valid_vector mask entries that already be selected
wire [2:0] umma_instr_b_ready_vector;//change to fifo order
assign umma_instr_b_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'b0) ? umma_instr_b_can_sel[0] : 
                                      (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_b_can_sel[1] : 
                                      (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_b_can_sel[2] : 1'b0;
assign umma_instr_b_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'b0) ? umma_instr_b_can_sel[0] : 
                                      (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_b_can_sel[1] : 
                                      (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_b_can_sel[2] : 1'b0;
assign umma_instr_b_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'b0) ? umma_instr_b_can_sel[0] : 
                                      (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_b_can_sel[1] : 
                                      (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_b_can_sel[2] : 1'b0;

wire [1:0] umma_oldest_instr_b_sel;
wire umma_instr_b_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_b_find_oldest(
    .in(umma_instr_b_ready_vector),
    .out(umma_oldest_instr_b_sel),
    .allzero(umma_instr_b_ready_vector_all_zero)
);

assign oldest_instr_b_entry_id = (umma_oldest_instr_b_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                 (umma_oldest_instr_b_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                 (umma_oldest_instr_b_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

assign oldest_instr_b_valid = (~umma_instr_b_ready_vector_all_zero) & umma_b_read_stm_idle;

wire oldest_instr_b_ppu_id = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;

wire oldest_instr_b_wg_cnt = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire oldest_instr_b_ws = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_ws : 
                         (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_ws : umma_instr_2_ws;
wire [$d_mode_bit_width-1:0] oldest_instr_b_d_mode = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;
wire [$b_sub_buf_num_bit_width-1:0] oldest_instr_b_sub_buf_num = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_b_sub_buf_num : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_b_sub_buf_num : umma_instr_2_b_sub_buf_num;
wire [$kind_bit_width-1:0] oldest_instr_kind = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_kind : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_kind : umma_instr_2_kind;
wire [$b_buf_sel_bit_width-1:0] oldest_instr_v_buf_sel = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_v_buf_sel : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_v_buf_sel : umma_instr_2_v_buf_sel;
wire [$b_buf_sel_bit_width-1:0] oldest_instr_p_buf_sel = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_p_buf_sel : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_p_buf_sel : umma_instr_2_p_buf_sel;
wire oldest_instr_sparse = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_sp : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_sp : umma_instr_2_sp;
wire oldest_instr_b_keep = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_b_keep : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_b_keep : umma_instr_2_b_keep;
wire oldest_instr_b_reuse = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_b_reuse : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_b_reuse : umma_instr_2_b_reuse;

wire [$b_type_bit_width-1:0] oldest_instr_b_type = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_b_type : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_b_type : umma_instr_2_b_type;
wire oldest_instr_b_trans_en = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_b_trans : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_b_trans : umma_instr_2_b_trans;
wire [$max_shift_bit_width-1:0] oldest_instr_max_shift = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_max_shift : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_max_shift : umma_instr_2_max_shift;

wire [$n_size_bit_width-1:0] oldest_instr_b_n_size = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_n_size : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_n_size : umma_instr_2_n_size;

wire [$m_size_bit_width-1:0] oldest_instr_b_m_size = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_m_size : 
                             (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_m_size : umma_instr_2_m_size;

wire [$umma_instr_ls_desc_bit_width-1:0] oldest_instr_b_ls_desc_bundle = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_info_0[",2*$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width-1,":",$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"] : 
                                                       (oldest_instr_b_entry_id == 2'b1) ? umma_instr_info_1[",2*$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width-1,":",$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"] : umma_instr_info_2[",2*$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width-1,":",$umma_instr_ls_desc_bit_width+$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"];

wire [$group_id_bit_width-1:0] oldest_instr_b_group_id = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                       (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_b_PC_plus_one = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                         (oldest_instr_b_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire [1:0] oldest_instr_b_simple_age = (oldest_instr_b_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                       (oldest_instr_b_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

wire umma_dbg_b_instr_valid;
wire umma_dbg_b_reuse_hit_valid;
wire [$pc_width-1:0] umma_dbg_b_reuse_hit_PC_plus_one;
wire [",$b_buf_sel_bit_width-1,":0] umma_b_buffer_p_buf_sel;
`endif

/*gc_ppu_mma_b_read_ctrl AUTO_TEMPLATE(
   // Outputs
   .umma_b_buffer_wr_addr (umma_b_buffer_wr_addr),
   .umma_b_info_valid (umma_b_info_update_valid),
   .umma_b_entry_id (umma_b_info_update_entry_id),
   // Inputs
   .clk (clk_gated),
   .umma_instr_valid (oldest_instr_b_valid), 
   .umma_instr_entry_id (oldest_instr_b_entry_id),
   .umma_instr_ppu_id (oldest_instr_b_ppu_id),
   .umma_instr_wg_cnt (oldest_instr_b_wg_cnt),
   .umma_instr_ws (oldest_instr_b_ws),
   .umma_instr_b_sub_buffer_num (oldest_instr_b_sub_buf_num),
   .umma_instr_sparse (oldest_instr_sparse), 
   .umma_instr_kind (oldest_instr_kind), 
   .umma_instr_m_size (oldest_instr_b_m_size),
   .umma_instr_n_size (oldest_instr_b_n_size),
   .umma_instr_d_mode (oldest_instr_b_d_mode), 
   .umma_instr_b_type (oldest_instr_b_type), 
   .umma_instr_b_trans_en (oldest_instr_b_trans_en),
   .umma_instr_v_buf_sel (oldest_instr_v_buf_sel), 
   .umma_instr_p_buf_sel (oldest_instr_p_buf_sel), 
   .umma_instr_max_shift (oldest_instr_max_shift), 
   .umma_instr_b_keep (oldest_instr_b_keep),
   .umma_instr_b_reuse (oldest_instr_b_reuse), 
   .umma_instr_b_ls_desc_bundle (oldest_instr_b_ls_desc_bundle),
   .umma_instr_group_id (oldest_instr_b_group_id),
);*/
gc_ppu_mma_b_read_ctrl u_b_read_ctrl(
   `ifdef VIVANTE_DV_DEBUG
   .umma_instr_PC_plus_one (oldest_instr_b_PC_plus_one),
   .umma_instr_simple_age (oldest_instr_b_simple_age),
   .umma_dbg_b_instr_valid (umma_dbg_b_instr_valid),
   .umma_dbg_b_reuse_hit_valid (umma_dbg_b_reuse_hit_valid),
   .umma_dbg_b_reuse_hit_PC_plus_one (umma_dbg_b_reuse_hit_PC_plus_one),
   .ppu2l1lstx_rd_b_req_PC_plus_one (ppu2l1lstx_rd_b_req_PC_plus_one),
   .ppu2l1lstx_rd_b_req_wr_valid (ppu2l1lstx_rd_b_req_wr_valid),
   .ppu2l1lstx_rd_b_req_normal_wr_addr (ppu2l1lstx_rd_b_req_normal_wr_addr),
   .ppu2l1lstx_rd_b_req_shift_wr_addr (ppu2l1lstx_rd_b_req_shift_wr_addr),
   .ppu2l1lstx_rd_b_req_normal_wr_quadrant_id (ppu2l1lstx_rd_b_req_normal_wr_quadrant_id),
   .ppu2l1lstx_rd_b_req_shift_wr_quadrant_id (ppu2l1lstx_rd_b_req_shift_wr_quadrant_id),
   .ppu2l1lstx_rd_b_req_is_normal_flag (ppu2l1lstx_rd_b_req_is_normal_flag),
   .ppu2l1lstx_rd_b_req_is_shift_flag (ppu2l1lstx_rd_b_req_is_shift_flag),
   .umma_b_buffer_p_buf_sel (umma_b_buffer_p_buf_sel),
   `endif

/*AUTOINST*/
   
   );
";

print "
wire umma_b_req_cnt_inc = ppu2l1lstx_rd_b_req_valid;
wire umma_b_req_cnt_dec = l1lstx_data_valid;
wire [5:0] umma_b_remain_req_cnt;
wire [5:0] umma_b_remain_req_cnt_nxt = umma_b_remain_req_cnt + umma_b_req_cnt_inc - umma_b_req_cnt_dec;
wire umma_b_remain_req_cnt_reg_en = umma_b_req_cnt_inc | umma_b_req_cnt_dec;

gc_dren_reg #(6, {6'b0})
umma_b_remain_req_cnt_reg(
    .out (umma_b_remain_req_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_b_remain_req_cnt_reg_en),
    .in  (umma_b_remain_req_cnt_nxt)
);

assign umma_b_remain_req_cnt_is_zero = umma_b_remain_req_cnt==6'd0;
";

print "
//base address update";
foreach my $entry (0..$entry_number_m1) {
print "
wire umma_b_info_entry_${entry}_reg_en = umma_b_info_update_valid & (umma_b_info_update_entry_id == 2'd${entry});

gc_den_reg #($local_b_buffer_addr_bit_width+1)
umma_b_base_addr_entry_${entry}_reg(
    .out ({umma_b_entry_${entry}_buffer_base_addr,umma_b_entry_${entry}_reuse_hit}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_b_info_entry_${entry}_reg_en),
    .in  ({umma_b_buffer_base_addr,umma_b_reuse_hit})
);

wire umma_b_entry_${entry}_done = umma_b_done_flag & (umma_b_done_entry_id == 2'd${entry});
wire umma_b_entry_${entry}_done_flag;
wire umma_b_entry_${entry}_done_flag_nxt = (!umma_instr_entry_${entry}_clear) & umma_b_entry_${entry}_done;
wire umma_b_entry_${entry}_done_flag_reg_en = umma_instr_entry_${entry}_clear | umma_b_entry_${entry}_done;

gc_dren_reg #(1,1'b0)
umma_b_entry_${entry}_done_flag_reg(
    .out (umma_b_entry_${entry}_done_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_b_entry_${entry}_done_flag_reg_en),
    .in  (umma_b_entry_${entry}_done_flag_nxt)
);

wire [",$b_buf_sel_bit_width-1,":0] umma_b_entry_${entry}_p_buf_sel;
gc_den_reg #($b_buf_sel_bit_width)
umma_b_entry_${entry}_done_p_buf_sel_reg(
    .out (umma_b_entry_${entry}_p_buf_sel), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_b_entry_${entry}_done),
    .in  (umma_b_p_buf_sel)
);


wire ack_cnt_inc_${entry}_mask_update_valid = ack_cnt_inc_mask_update_valid & (ack_cnt_inc_entry_id == ${entry_id_bit_width}'d${entry});
gc_den_reg #($local_b_buffer_depth)
ack_cnt_entry_${entry}_inc_mask_reg(
    .out (ack_cnt_entry_${entry}_inc_mask), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ack_cnt_inc_${entry}_mask_update_valid),
    .in  (ack_cnt_inc_mask)
);

wire umma_b_entry_${entry}_can_send = (umma_instr_entry_valid_vector[${entry}] & umma_b_entry_${entry}_reuse_hit) ? umma_b_entry_${entry}_done_flag : read_b_valid_vector[${entry}]; 
";
}

print "
//matrixA read LS
wire oldest_instr_a_ls_valid;
wire [1:0] oldest_instr_a_ls_entry_id;
wire [2:0] read_a_ls_valid_vector;
wire [2:0] read_a_ls_valid_vector_nxt;
wire read_a_ls_valid_vector_reg_en = umma_a_ls_info_update_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_a_ls_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_a_ls_info_update_valid & (umma_a_ls_update_entry_id == 2'b0)) ? 1'b1 : read_a_ls_valid_vector[0];
assign read_a_ls_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_a_ls_info_update_valid & (umma_a_ls_update_entry_id == 2'b1)) ? 1'b1 : read_a_ls_valid_vector[1];
assign read_a_ls_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_a_ls_info_update_valid & (umma_a_ls_update_entry_id == 2'd2)) ? 1'b1 : read_a_ls_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_a_ls_valid_vector_reg(
    .out (read_a_ls_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_a_ls_valid_vector_reg_en),
    .in  (read_a_ls_valid_vector_nxt)
);

wire [2:0] umma_instr_a_ls_can_sel = umma_instr_entry_valid_vector & (~read_a_ls_valid_vector) & umma_matrix_a_from_ls_valid_vector;//read_a_ls_valid_vector mask entries that already be selected
wire [2:0] umma_instr_a_ls_ready_vector;//change to fifo order
assign umma_instr_a_ls_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_a_ls_can_sel[0] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_a_ls_can_sel[1] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_a_ls_can_sel[2] : 1'b0;
assign umma_instr_a_ls_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_a_ls_can_sel[0] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_a_ls_can_sel[1] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_a_ls_can_sel[2] : 1'b0;
assign umma_instr_a_ls_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_a_ls_can_sel[0] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_a_ls_can_sel[1] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_a_ls_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_a_ls_sel;
wire umma_instr_a_ls_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_a_ls_find_oldest(
    .in(umma_instr_a_ls_ready_vector),
    .out(oldest_instr_a_ls_sel),
    .allzero(umma_instr_a_ls_ready_vector_all_zero)
);

assign oldest_instr_a_ls_entry_id = (oldest_instr_a_ls_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                    (oldest_instr_a_ls_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                    (oldest_instr_a_ls_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

assign oldest_instr_a_ls_valid = (~umma_instr_a_ls_ready_vector_all_zero) & umma_a_read_ls_stm_idle;
wire [$instr_age_bit_width-1:0] oldest_instr_ls_age = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_instr_age : 
                                    (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_instr_age : umma_instr_2_instr_age;
wire oldest_instr_ls_wg_cnt = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                              (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire [$kind_bit_width-1:0] oldest_instr_ls_kind = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_kind : 
                                    (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_kind : umma_instr_2_kind;
wire [$m_size_bit_width-1:0] oldest_instr_ls_m_size = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_m_size : 
                                      (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_m_size : umma_instr_2_m_size; //M>>5
wire [$d_mode_bit_width-1:0] oldest_instr_ls_d_mode = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                                      (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;
wire [$a_type_bit_width-1:0] oldest_instr_ls_a_type = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_a_type : 
                                      (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_a_type : umma_instr_2_a_type; //16bit, 8bit, 32bit
wire oldest_instr_ls_a_trans_en = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_a_trans : 
                                  (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_a_trans : umma_instr_2_a_trans;
wire [$mb_addr_bit_width-1:0] oldest_instr_ls_d_mb_addr = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_d_mb_addr : 
                                          (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_d_mb_addr : umma_instr_2_d_mb_addr;//use lane id to indicate which 16 lane will be use

wire [$umma_instr_ls_desc_bit_width-1:0]                       oldest_instr_a_ls_desc_bundle = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_info_0[",$umma_instr_ls_desc_bit_width + $umma_instr_idesc_bit_width + $umma_instr_data_bit_width-1,":",$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"] : 
                                                           (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_info_1[",$umma_instr_ls_desc_bit_width + $umma_instr_idesc_bit_width + $umma_instr_data_bit_width-1,":",$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"] : umma_instr_info_2[",$umma_instr_ls_desc_bit_width + $umma_instr_idesc_bit_width + $umma_instr_data_bit_width-1,":",$umma_instr_idesc_bit_width+$umma_instr_data_bit_width,"];

wire oldest_instr_a_ls_set_id = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_a_set_id_0 : 
                                (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_a_set_id_1 : umma_instr_a_set_id_2;
wire oldest_instr_a_ls_reuse_hit = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_a_reuse_hit_0 : 
                                   (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_a_reuse_hit_1 : umma_instr_a_reuse_hit_2;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_a_ls_PC_plus_one = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                         (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire oldest_instr_a_ls_ppu_id = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                                (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;
wire [$group_id_bit_width-1:0] oldest_instr_a_ls_group_id = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                           (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;
wire [1:0] oldest_instr_a_ls_simple_age = (oldest_instr_a_ls_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                          (oldest_instr_a_ls_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;
`endif

//matrixA read MB
wire oldest_instr_a_mb_valid;
wire [1:0] oldest_instr_a_mb_entry_id;
wire [2:0] read_a_mb_valid_vector;
wire [2:0] read_a_mb_valid_vector_nxt;
wire read_a_mb_valid_vector_reg_en = umma_a_mb_info_update_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_a_mb_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_a_mb_info_update_valid & (umma_a_mb_update_entry_id == 2'b0)) ? 1'b1 : read_a_mb_valid_vector[0];
assign read_a_mb_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_a_mb_info_update_valid & (umma_a_mb_update_entry_id == 2'b1)) ? 1'b1 : read_a_mb_valid_vector[1];
assign read_a_mb_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_a_mb_info_update_valid & (umma_a_mb_update_entry_id == 2'd2)) ? 1'b1 : read_a_mb_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_a_mb_valid_vector_reg(
    .out (read_a_mb_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_a_mb_valid_vector_reg_en),
    .in  (read_a_mb_valid_vector_nxt)
);

wire [2:0] umma_instr_a_mb_can_sel = umma_instr_entry_valid_vector & (~read_a_mb_valid_vector) & umma_matrix_a_from_mb_valid_vector;//read_a_mb_valid_vector mask entries that already be selected
wire [2:0] umma_instr_a_mb_ready_vector;
assign umma_instr_a_mb_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_a_mb_can_sel[0] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_a_mb_can_sel[1] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_a_mb_can_sel[2] : 1'b0;
assign umma_instr_a_mb_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_a_mb_can_sel[0] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_a_mb_can_sel[1] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_a_mb_can_sel[2] : 1'b0;
assign umma_instr_a_mb_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_a_mb_can_sel[0] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_a_mb_can_sel[1] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_a_mb_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_a_mb_sel;
wire umma_instr_a_mb_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_a_mb_find_oldest(
    .in(umma_instr_a_mb_ready_vector),
    .out(oldest_instr_a_mb_sel),
    .allzero(umma_instr_a_mb_ready_vector_all_zero)
);

assign oldest_instr_a_mb_entry_id = (oldest_instr_a_mb_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                    (oldest_instr_a_mb_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                    (oldest_instr_a_mb_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire oldest_instr_a_can_read_mb = (oldest_instr_a_mb_entry_id == 2'h0) ? umma_instr_0_mb_read_en :
                                  (oldest_instr_a_mb_entry_id == 2'h1) ? umma_instr_1_mb_read_en :
                                  (oldest_instr_a_mb_entry_id == 2'h2) ? umma_instr_2_mb_read_en : 1'b0;

assign oldest_instr_a_mb_valid = (~umma_instr_a_mb_ready_vector_all_zero) & oldest_instr_a_can_read_mb & umma_a_read_mb_stm_idle;

wire [$group_id_bit_width-1:0]  oldest_instr_a_mb_group_id = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                       (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;
wire [$d_mode_bit_width-1:0]  oldest_instr_a_mb_d_mode = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                                       (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;
wire [$m_size_bit_width-1:0]  oldest_instr_a_mb_m_size = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_m_size : 
                                       (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_m_size : umma_instr_2_m_size; //M>>5
wire        oldest_instr_a_mb_a_keep = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_a_keep : 
                                       (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_a_keep : umma_instr_2_a_keep;
wire        oldest_instr_a_mb_a_reuse = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_a_reuse : 
                                        (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_a_reuse : umma_instr_2_a_reuse;
wire [$mb_addr_bit_width-1:0] oldest_instr_a_mb_addr = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_a_mb_addr : 
                                     (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_a_mb_addr : umma_instr_2_a_mb_addr;

wire oldest_instr_a_mb_set_id = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_a_set_id_0 : 
                                (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_a_set_id_1 : umma_instr_a_set_id_2;
wire oldest_instr_a_mb_reuse_hit = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_a_reuse_hit_0 : 
                                   (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_a_reuse_hit_1 : umma_instr_a_reuse_hit_2;
wire [1:0] oldest_instr_a_mb_age = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                   (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_a_mb_PC_plus_one = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                         (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire oldest_instr_a_mb_ppu_id = (oldest_instr_a_mb_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                                (oldest_instr_a_mb_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;
`endif

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$group_id_bit_width+2+$src_a_ls_req_bundle_bit_width,"-1:0] umma_rd_ls_a_req_bundle;
wire [$pc_width-1:0] umma_rd_ls_a_req_PC_plus_one;
wire umma_rd_ls_a_req_ppu_id;
wire [",$group_id_bit_width-1,":0] umma_rd_ls_a_req_group_id;
wire [1:0] umma_rd_ls_a_req_simple_age;
`else
wire [$src_a_ls_req_bundle_bit_width-1:0] umma_rd_ls_a_req_bundle;
`endif
wire [",$ls_vbase_bit_width-1,":0] umma_rd_ls_a_req_ls_vbase;
wire umma_rd_ls_a_req_wg_cnt;
wire umma_rd_ls_a_req_a_set_id;
wire [$instr_age_bit_width-1:0] umma_rd_ls_a_req_age;
wire umma_rd_ls_a_req_is_half;
wire [3:0] umma_rd_ls_a_req_qppu_mask;
wire umma_rd_ls_a_req_wr_col_id;
wire [1:0] umma_rd_ls_a_req_wr_row_id;
wire [$entry_id_bit_width-1:0] umma_rd_ls_a_req_entry_id;
wire umma_rd_ls_a_req_last;
wire [",$ls_vaddr_bit_width-1,":0] umma_rd_ls_a_req_addr;
wire [1:0] umma_rd_ls_a_req_data_type;
wire umma_rd_ls_a_req_trans_en;
wire umma_rd_ls_a_req_trans_index;//transpose index, only 8 bit trans will need 2 req back to back issue
wire [",$swizzle_mode_bit_width-1,":0] umma_rd_ls_a_req_swizzle_mode;
wire [1:0] umma_rd_ls_a_req_decompress;

/*gc_ppu_mma_a_read_ctrl AUTO_TEMPLATE(
   // Outputs
   .umma_a_ls_info_valid (umma_a_ls_info_update_valid), 
   .umma_a_ls_set_id (umma_a_ls_set_id),
   .umma_a_ls_entry_id (umma_a_ls_update_entry_id), 
   .umma_a_mb_info_valid (umma_a_mb_info_update_valid), 
   .umma_a_mb_set_id (umma_a_mb_set_id),
   .umma_a_mb_entry_id (umma_a_mb_update_entry_id),
   // Inputs
   .clk (clk_gated),
   .umma_instr_ls_valid (oldest_instr_a_ls_valid), 
   .umma_instr_ls_entry_sel (oldest_instr_a_ls_sel),
   .umma_instr_ls_entry_id (oldest_instr_a_ls_entry_id), 
   .umma_instr_ls_age (oldest_instr_ls_age), 
   .umma_instr_ls_wg_cnt (oldest_instr_ls_wg_cnt),
   .umma_instr_ls_kind (oldest_instr_ls_kind), 
   .umma_instr_ls_m_size (oldest_instr_ls_m_size), 
   .umma_instr_ls_d_mode (oldest_instr_ls_d_mode),
   .umma_instr_ls_a_type (oldest_instr_ls_a_type), 
   .umma_instr_ls_a_trans_en (oldest_instr_ls_a_trans_en),
   .umma_instr_ls_a_set_id (oldest_instr_a_ls_set_id), 
   .umma_instr_ls_a_reuse_hit (oldest_instr_a_ls_reuse_hit),
   .umma_instr_ls_d_mb_addr (oldest_instr_ls_d_mb_addr), 
   .umma_instr_a_ls_desc_bundle (oldest_instr_a_ls_desc_bundle),
   .umma_instr_mb_valid (oldest_instr_a_mb_valid), 
   .umma_instr_mb_entry_sel (oldest_instr_a_mb_sel),
   .umma_instr_mb_entry_id (oldest_instr_a_mb_entry_id), 
   .umma_instr_mb_age (oldest_instr_a_mb_age), 
   .umma_instr_mb_group_id (oldest_instr_a_mb_group_id),
   .umma_instr_mb_d_mode (oldest_instr_a_mb_d_mode), 
   .umma_instr_mb_m_size (oldest_instr_a_mb_m_size),
   .umma_instr_mb_a_set_id (oldest_instr_a_mb_set_id),
   .umma_instr_mb_a_reuse_hit (oldest_instr_a_mb_reuse_hit), 
   .umma_instr_a_mb_addr (oldest_instr_a_mb_addr),
   .umma_a_rd_req_trans_en (umma_rd_ls_a_req_trans_en),
   .umma_a_rd_req_trans_index (umma_rd_ls_a_req_trans_index),
 
);*/
gc_ppu_mma_a_read_ctrl u_a_read_ctrl(
   `ifdef VIVANTE_DV_DEBUG
   .umma_instr_a_ls_PC_plus_one (oldest_instr_a_ls_PC_plus_one),
   .umma_instr_a_ls_ppu_id (oldest_instr_a_ls_ppu_id),
   .umma_instr_a_ls_group_id (oldest_instr_a_ls_group_id),
   .umma_instr_a_ls_simple_age (oldest_instr_a_ls_simple_age),
   .umma_instr_a_mb_PC_plus_one (oldest_instr_a_mb_PC_plus_one),
   .umma_instr_a_mb_group_id (oldest_instr_a_mb_group_id),
   .umma_instr_a_mb_ppu_id (oldest_instr_a_mb_ppu_id),
   .ppu2qppu_0_req_umma_a_PC_plus_one (ppu2qppu_0_req_umma_a_PC_plus_one),
   .ppu2qppu_1_req_umma_a_PC_plus_one (ppu2qppu_1_req_umma_a_PC_plus_one),
   .ppu2qppu_2_req_umma_a_PC_plus_one (ppu2qppu_2_req_umma_a_PC_plus_one),
   .ppu2qppu_3_req_umma_a_PC_plus_one (ppu2qppu_3_req_umma_a_PC_plus_one),
   `endif
/*AUTOINST*/

   );


`ifdef VIVANTE_DV_DEBUG
assign {umma_rd_ls_a_req_PC_plus_one,
        umma_rd_ls_a_req_group_id,
        umma_rd_ls_a_req_ppu_id,
        umma_rd_ls_a_req_simple_age,
        umma_rd_ls_a_req_ls_vbase,
`else
assign {umma_rd_ls_a_req_ls_vbase,
`endif
        umma_rd_ls_a_req_wg_cnt,
        umma_rd_ls_a_req_a_set_id,
        umma_rd_ls_a_req_age,
        umma_rd_ls_a_req_is_half,
        umma_rd_ls_a_req_qppu_mask,
        umma_rd_ls_a_req_wr_col_id,
        umma_rd_ls_a_req_wr_row_id,
        umma_rd_ls_a_req_entry_id,
        umma_rd_ls_a_req_last,
        umma_rd_ls_a_req_addr,
        umma_rd_ls_a_req_data_type,
        umma_rd_ls_a_req_trans_en,
        umma_rd_ls_a_req_trans_index,
        umma_rd_ls_a_req_swizzle_mode,
        umma_rd_ls_a_req_decompress} = umma_rd_ls_a_req_bundle;

";

foreach my $entry (qw(0 1 2)) {
print "
wire umma_a_entry_${entry}_ls_reg_en = umma_a_ls_info_update_valid & (umma_a_ls_update_entry_id == 2'd${entry});

gc_dren_reg #(1, {1'b0})
umma_a_entry_${entry}_ls_reg(
    .out (umma_a_entry_${entry}_ls_set_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_a_entry_${entry}_ls_reg_en),
    .in  (umma_a_ls_set_id)
);

wire umma_a_entry_${entry}_mb_reg_en = umma_a_mb_info_update_valid & (umma_a_mb_update_entry_id == 2'd${entry});

gc_dren_reg #(1, {1'b0})
umma_a_entry_${entry}_mb_reg(
    .out (umma_a_entry_${entry}_mb_set_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_a_entry_${entry}_mb_reg_en),
    .in  (umma_a_mb_set_id)
);

wire umma_a_entry_${entry}_set_id_client_sel = umma_instr_${entry}_dep_check_pass & umma_instr_entry_valid_vector[${entry}] & umma_instr_${entry}_aloc;
wire umma_a_entry_${entry}_set_id = umma_a_entry_${entry}_set_id_client_sel ? umma_a_entry_${entry}_mb_set_id : umma_a_entry_${entry}_ls_set_id;
";
}

print "
//A read ready flag";
foreach my $entry (qw(0 1 2)) {
print "
wire umma_a_rd_mb_reuse_entry_${entry}_ready_set = umma_instr_reuse_fifo_top_reuse_hit & umma_instr_reuse_fifo_top_type & (umma_instr_reuse_fifo_top_entry_id == 2'd${entry}) & (!umma_a_read_ctrl_reuse_fifo_empty);
wire umma_a_rd_ls_reuse_entry_${entry}_ready_set = umma_instr_reuse_fifo_top_reuse_hit & (!umma_instr_reuse_fifo_top_type) & (umma_instr_reuse_fifo_top_entry_id == 2'd${entry}) & (!umma_a_read_ctrl_reuse_fifo_empty);

wire umma_a_rd_mb_entry_${entry}_ready_clear = umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'd${entry}) & (umma_instr_uop_info[$aloc_msb:$aloc_lsb]);
wire umma_a_rd_ls_entry_${entry}_ready_clear = umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'd${entry}) & (!umma_instr_uop_info[$aloc_msb:$aloc_lsb]);

wire umma_a_rd_ls_entry_${entry}_ready_set = cbdata2ppu_mma_a_rd_done & (cbdata2ppu_mma_a_rd_pkt.entry_id == 2'd${entry});
wire umma_a_rd_ls_entry_${entry}_ready;
wire umma_a_rd_ls_entry_${entry}_ready_nxt = (!umma_a_rd_ls_entry_${entry}_ready_clear) & (umma_a_rd_ls_entry_${entry}_ready_set | umma_a_rd_ls_reuse_entry_${entry}_ready_set);
wire umma_a_rd_ls_entry_${entry}_ready_reg_en = umma_a_rd_ls_entry_${entry}_ready_clear | umma_a_rd_ls_entry_${entry}_ready_set | umma_a_rd_ls_reuse_entry_${entry}_ready_set;

gc_dren_reg #(1, {1'b0})
umma_a_rd_ls_entry_${entry}_ready_reg(
    .out (umma_a_rd_ls_entry_${entry}_ready), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_a_rd_ls_entry_${entry}_ready_reg_en),
    .in  (umma_a_rd_ls_entry_${entry}_ready_nxt)
);";
foreach my $qppu (qw(0 1 2 3)) {
   print "
wire qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_set = (qppu2ppu_${qppu}_req_umma_a_rd_done & (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id == 2'd${entry}));
wire qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready;
wire qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_nxt = (!umma_a_rd_mb_entry_${entry}_ready_clear) & (qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_set | umma_a_rd_mb_reuse_entry_${entry}_ready_set);
wire qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_reg_en = umma_a_rd_mb_entry_${entry}_ready_clear | qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_set | umma_a_rd_mb_reuse_entry_${entry}_ready_set;

gc_dren_reg #(1, {1'b0})
qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_reg(
    .out (qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready), 
    .clk (clk_gated), .reset_(reset_),
    .en  (qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_reg_en),
    .in  (qppu2ppu_${qppu}_entry_${entry}_umma_a_rd_mb_ready_nxt)
);
";
}
print "
assign umma_a_rd_mb_entry_${entry}_ready = (qppu2ppu_0_entry_${entry}_umma_a_rd_mb_ready) &
                                    (qppu2ppu_1_entry_${entry}_umma_a_rd_mb_ready) &
                                    (qppu2ppu_2_entry_${entry}_umma_a_rd_mb_ready) &
                                    (qppu2ppu_3_entry_${entry}_umma_a_rd_mb_ready);

assign umma_a_entry_${entry}_rd_ready = umma_instr_${entry}_aloc ? umma_a_rd_mb_entry_${entry}_ready : umma_a_rd_ls_entry_${entry}_ready;
";
}


print "
//matrixMETA read ctrl
wire oldest_instr_meta_valid;
wire [1:0] oldest_instr_meta_entry_id;
wire [2:0] read_meta_valid_vector;
wire [2:0] read_meta_valid_vector_nxt;
wire read_meta_valid_vector_reg_en = umma_meta_info_update_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_meta_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_meta_info_update_valid & (umma_meta_update_entry_id == 2'b0)) ? 1'b1 : read_meta_valid_vector[0];
assign read_meta_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_meta_info_update_valid & (umma_meta_update_entry_id == 2'b1)) ? 1'b1 : read_meta_valid_vector[1];
assign read_meta_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_meta_info_update_valid & (umma_meta_update_entry_id == 2'd2)) ? 1'b1 : read_meta_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_meta_valid_vector_reg(
    .out (read_meta_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_meta_valid_vector_reg_en),
    .in  (read_meta_valid_vector_nxt)
);

wire [2:0] umma_instr_meta_can_sel = umma_instr_entry_valid_vector & (~read_meta_valid_vector) & umma_matrix_meta_valid_vector;//read_meta_valid_vector mask entries that already be selected
wire [2:0] umma_instr_meta_ready_vector;
assign umma_instr_meta_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_meta_can_sel[0] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_meta_can_sel[1] : 
                                         (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_meta_can_sel[2] : 1'b0;
assign umma_instr_meta_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_meta_can_sel[0] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_meta_can_sel[1] : 
                                         (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_meta_can_sel[2] : 1'b0;
assign umma_instr_meta_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_meta_can_sel[0] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_meta_can_sel[1] : 
                                         (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_meta_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_meta_sel;
wire umma_instr_meta_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_meta_find_oldest(
    .in(umma_instr_meta_ready_vector),
    .out(oldest_instr_meta_sel),
    .allzero(umma_instr_meta_ready_vector_all_zero)
);

assign oldest_instr_meta_entry_id = (oldest_instr_meta_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                    (oldest_instr_meta_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                    (oldest_instr_meta_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire oldest_instr_meta_can_read_mb = (oldest_instr_meta_entry_id == 2'h0) ? umma_instr_0_mb_read_en :
                                     (oldest_instr_meta_entry_id == 2'h1) ? umma_instr_1_mb_read_en :
                                     (oldest_instr_meta_entry_id == 2'h2) ? umma_instr_2_mb_read_en : 1'b0;

assign oldest_instr_meta_valid = (~umma_instr_meta_ready_vector_all_zero) & oldest_instr_meta_can_read_mb & umma_meta_read_stm_idle;

wire [$sp_sel_bit_width-1:0] oldest_instr_meta_sp_sel = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_sp_sel[0] : 
                                (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_sp_sel[0] : umma_instr_2_sp_sel[0];//different from ISA
wire oldest_instr_meta_wg_cnt = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                       (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire [$group_id_bit_width-1:0]  oldest_instr_meta_group_id = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                       (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;
wire [$d_mode_bit_width-1:0]  oldest_instr_meta_d_mode = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                                        (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;
wire oldest_instr_meta_reuse_hit = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_a_reuse_hit_0 : 
                                   (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_a_reuse_hit_1 : umma_instr_a_reuse_hit_2;//meta use a reuse
wire [$mb_addr_bit_width-1:0] oldest_instr_meta_mb_addr = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_meta_mb_addr : 
                                        (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_meta_mb_addr : umma_instr_2_meta_mb_addr;
wire [$kind_bit_width-1:0]  oldest_instr_meta_kind = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_kind : 
                                     (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_kind : umma_instr_2_kind;
wire [$b_type_bit_width-1:0]  oldest_instr_meta_b_type = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_b_type : 
                                       (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_b_type : umma_instr_2_b_type;

wire [1:0] oldest_instr_meta_age = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                   (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_meta_PC_plus_one = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                         (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire oldest_instr_meta_ppu_id = (oldest_instr_meta_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                                         (oldest_instr_meta_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;
`endif

/*gc_ppu_mma_meta_read_ctrl AUTO_TEMPLATE(
   // Outputs
   .umma_meta_info_valid (umma_meta_info_update_valid), 
   .umma_meta_set_id (umma_meta_set_id),
   .umma_meta_entry_id (umma_meta_update_entry_id),
   // Inputs
   .clk (clk_gated),
   .umma_instr_valid (oldest_instr_meta_valid), 
   .umma_instr_kind (oldest_instr_meta_kind),
   .umma_instr_b_type (oldest_instr_meta_b_type),
   .umma_instr_entry_id (oldest_instr_meta_entry_id), 
   .umma_instr_sp_sel (oldest_instr_meta_sp_sel),
   .umma_instr_age (oldest_instr_meta_age),
   .umma_instr_wg_cnt (oldest_instr_meta_wg_cnt),
   .umma_instr_group_id (oldest_instr_meta_group_id),
   .umma_instr_d_mode (oldest_instr_meta_d_mode), 
   .umma_instr_meta_reuse_hit (oldest_instr_meta_reuse_hit),
   .umma_instr_meta_mb_addr (oldest_instr_meta_mb_addr),
   .umma_inst_done (umma_instr_meta_done),
);*/
gc_ppu_mma_meta_read_ctrl u_meta_read_ctrl(
   `ifdef VIVANTE_DV_DEBUG
   .umma_instr_PC_plus_one (oldest_instr_meta_PC_plus_one),
   .umma_instr_ppu_id (oldest_instr_meta_ppu_id),
   .ppu2qppu_0_req_umma_meta_PC_plus_one (ppu2qppu_0_req_umma_meta_PC_plus_one),
   .ppu2qppu_1_req_umma_meta_PC_plus_one (ppu2qppu_1_req_umma_meta_PC_plus_one),
   .ppu2qppu_2_req_umma_meta_PC_plus_one (ppu2qppu_2_req_umma_meta_PC_plus_one),
   .ppu2qppu_3_req_umma_meta_PC_plus_one (ppu2qppu_3_req_umma_meta_PC_plus_one),
   `endif
/*AUTOINST*/
   );
";

foreach my $entry (qw(0 1 2)) {
print "
wire umma_meta_entry_${entry}_set_id;
wire umma_meta_entry_${entry}_reg_en = umma_meta_info_update_valid & (umma_meta_update_entry_id == 2'd${entry});

gc_dren_reg #(1, {1'b0})
umma_meta_entry_${entry}_reg(
    .out (umma_meta_entry_${entry}_set_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_meta_entry_${entry}_reg_en),
    .in  (umma_meta_set_id)
);
";
}

print "
//META read ready flag";
foreach my $entry (qw(0 1 2)) {
print "
wire umma_meta_rd_mb_reuse_entry_${entry}_ready_set = umma_meta_reuse_ready & (umma_meta_reuse_ready_entry_id == 2'd${entry});
wire umma_meta_rd_mb_entry_${entry}_ready_clear = umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'd${entry}) & (umma_instr_uop_info[$sp_msb:$sp_lsb]);";
foreach my $qppu (qw(0 1 2 3)) {
   print "
wire qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_set = (qppu2ppu_${qppu}_req_umma_meta_rd_done & (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id == 2'd${entry}));
wire qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready;
wire qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_nxt = (!umma_meta_rd_mb_entry_${entry}_ready_clear) & (qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_set | umma_meta_rd_mb_reuse_entry_${entry}_ready_set);
wire qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_reg_en = umma_meta_rd_mb_entry_${entry}_ready_clear | 
                                                         qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_set | 
                                                         umma_meta_rd_mb_reuse_entry_${entry}_ready_set;

gc_dren_reg #(1, {1'b0})
qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_reg(
    .out (qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready), 
    .clk (clk_gated), .reset_(reset_),
    .en  (qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_reg_en),
    .in  (qppu2ppu_${qppu}_entry_${entry}_umma_meta_rd_mb_ready_nxt)
);
";
}
print "
assign umma_meta_entry_${entry}_rd_ready = (!umma_instr_${entry}_sp) ? 1'b1 :
                                     ((qppu2ppu_0_entry_${entry}_umma_meta_rd_mb_ready) &
                                      (qppu2ppu_1_entry_${entry}_umma_meta_rd_mb_ready) &
                                      (qppu2ppu_2_entry_${entry}_umma_meta_rd_mb_ready) &
                                      (qppu2ppu_3_entry_${entry}_umma_meta_rd_mb_ready));
";
}

print "
//matrixSFA read ctrl
wire oldest_instr_sfa_valid;
wire [1:0] oldest_instr_sfa_entry_id;
wire [2:0] read_sfa_valid_vector;
wire [2:0] read_sfa_valid_vector_nxt;
wire read_sfa_valid_vector_reg_en = umma_sfa_info_update_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_sfa_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_sfa_info_update_valid & (umma_sfa_update_entry_id == 2'b0)) ? 1'b1 : read_sfa_valid_vector[0];
assign read_sfa_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_sfa_info_update_valid & (umma_sfa_update_entry_id == 2'b1)) ? 1'b1 : read_sfa_valid_vector[1];
assign read_sfa_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_sfa_info_update_valid & (umma_sfa_update_entry_id == 2'd2)) ? 1'b1 : read_sfa_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_sfa_valid_vector_reg(
    .out (read_sfa_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_sfa_valid_vector_reg_en),
    .in  (read_sfa_valid_vector_nxt)
);

wire [2:0] umma_instr_sfa_can_sel = umma_instr_entry_valid_vector & (~read_sfa_valid_vector) & umma_matrix_bs_valid_vector;//read_sfa_valid_vector mask entries that already be selected
wire [2:0] umma_instr_sfa_ready_vector;
assign umma_instr_sfa_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_sfa_can_sel[0] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_sfa_can_sel[1] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_sfa_can_sel[2] : 1'b0;
assign umma_instr_sfa_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_sfa_can_sel[0] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_sfa_can_sel[1] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_sfa_can_sel[2] : 1'b0;
assign umma_instr_sfa_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_sfa_can_sel[0] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_sfa_can_sel[1] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_sfa_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_sfa_sel;
wire umma_instr_sfa_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_sfa_find_oldest(
    .in(umma_instr_sfa_ready_vector),
    .out(oldest_instr_sfa_sel),
    .allzero(umma_instr_sfa_ready_vector_all_zero)
);

assign oldest_instr_sfa_entry_id = (oldest_instr_sfa_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                   (oldest_instr_sfa_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                   (oldest_instr_sfa_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire oldest_instr_sfa_can_read_mb = (oldest_instr_sfa_entry_id == 2'h0) ? umma_instr_0_mb_read_en :
                                    (oldest_instr_sfa_entry_id == 2'h1) ? umma_instr_1_mb_read_en :
                                    (oldest_instr_sfa_entry_id == 2'h2) ? umma_instr_2_mb_read_en : 1'b0;

assign oldest_instr_sfa_valid = (~umma_instr_sfa_ready_vector_all_zero) & oldest_instr_sfa_can_read_mb & umma_sfa_read_stm_idle;

wire        oldest_instr_sfa_wg_cnt = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                      (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire [$group_id_bit_width-1:0]  oldest_instr_sfa_group_id = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                       (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;
wire [$d_mode_bit_width-1:0]  oldest_instr_sfa_d_mode = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                                      (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;
wire oldest_instr_sfa_reuse_hit = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_a_reuse_hit_0 : 
                                  (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_a_reuse_hit_1 : umma_instr_a_reuse_hit_2;//sfa use a reuse
wire [$mb_addr_bit_width-1:0] oldest_instr_sfa_mb_addr = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_sfa_mb_addr : 
                                       (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_sfa_mb_addr : umma_instr_2_sfa_mb_addr;
                                       
wire [1:0] oldest_instr_sfa_age = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                  (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_sfa_PC_plus_one = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                         (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire oldest_instr_sfa_ppu_id = (oldest_instr_sfa_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                                         (oldest_instr_sfa_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;
`endif

/*gc_ppu_mma_sfa_read_ctrl AUTO_TEMPLATE(
   // Outputs
   .umma_sfa_info_valid (umma_sfa_info_update_valid), 
   .umma_sfa_set_id (umma_sfa_set_id),
   .umma_sfa_entry_id (umma_sfa_update_entry_id),
   // Inputs
   .clk (clk_gated),
   .umma_instr_valid (oldest_instr_sfa_valid), 
   .umma_instr_entry_id (oldest_instr_sfa_entry_id), 
   .umma_instr_age (oldest_instr_sfa_age),
   .umma_instr_wg_cnt (oldest_instr_sfa_wg_cnt),
   .umma_instr_group_id (oldest_instr_sfa_group_id),
   .umma_instr_d_mode (oldest_instr_sfa_d_mode), 
   .umma_instr_sfa_reuse_hit (oldest_instr_sfa_reuse_hit),
   .umma_instr_sfa_mb_addr (oldest_instr_sfa_mb_addr),
   .umma_instr_sfa_be_reuse_entry_id (oldest_instr_sfa_be_reuse_entry_id),
   .umma_inst_done (umma_instr_sfa_done),
);*/
gc_ppu_mma_sfa_read_ctrl u_sfa_read_ctrl(
   `ifdef VIVANTE_DV_DEBUG
   .umma_instr_PC_plus_one (oldest_instr_sfa_PC_plus_one),
   .umma_instr_ppu_id (oldest_instr_sfa_ppu_id),   
   .ppu2qppu_0_req_umma_sfa_PC_plus_one (ppu2qppu_0_req_umma_sfa_PC_plus_one),
   .ppu2qppu_1_req_umma_sfa_PC_plus_one (ppu2qppu_1_req_umma_sfa_PC_plus_one),
   .ppu2qppu_2_req_umma_sfa_PC_plus_one (ppu2qppu_2_req_umma_sfa_PC_plus_one),
   .ppu2qppu_3_req_umma_sfa_PC_plus_one (ppu2qppu_3_req_umma_sfa_PC_plus_one),
   `endif
/*AUTOINST*/
   );
";


foreach my $entry (qw(0 1 2)) {
print "
wire umma_sfa_entry_${entry}_set_id;
wire umma_sfa_entry_${entry}_reg_en = umma_sfa_info_update_valid & (umma_sfa_update_entry_id == 2'd${entry});

gc_dren_reg #(1, {1'b0})
umma_sfa_entry_${entry}_reg(
    .out (umma_sfa_entry_${entry}_set_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_sfa_entry_${entry}_reg_en),
    .in  (umma_sfa_set_id)
);
";
}

print "
//SFA read ready flag";
foreach my $entry (qw(0 1 2)) {
print "
wire umma_sfa_rd_mb_reuse_entry_${entry}_ready_set = umma_sfa_reuse_ready & (umma_sfa_reuse_ready_entry_id == 2'd${entry});
wire umma_sfa_rd_mb_entry_${entry}_ready_clear = umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'd${entry}) & (|umma_instr_uop_info[$bs_msb:$bs_lsb]);";
foreach my $qppu (qw(0 1 2 3)) {
   print "
wire qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_set = (qppu2ppu_${qppu}_req_umma_sfa_rd_done & (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id == 2'd${entry}));
wire qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready;
wire qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_nxt = (!umma_sfa_rd_mb_entry_${entry}_ready_clear) & (qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_set | umma_sfa_rd_mb_reuse_entry_${entry}_ready_set);
wire qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_reg_en = umma_sfa_rd_mb_entry_${entry}_ready_clear | 
                                                         qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_set | 
                                                         umma_sfa_rd_mb_reuse_entry_${entry}_ready_set;

gc_dren_reg #(1, {1'b0})
qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_reg(
    .out (qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready), 
    .clk (clk_gated), .reset_(reset_),
    .en  (qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_reg_en),
    .in  (qppu2ppu_${qppu}_entry_${entry}_umma_sfa_rd_mb_ready_nxt)
);
";
}
print "
assign umma_sfa_entry_${entry}_rd_ready = (~(|umma_instr_${entry}_bs)) ? 1'b1 :
                                     ((qppu2ppu_0_entry_${entry}_umma_sfa_rd_mb_ready) &
                                      (qppu2ppu_1_entry_${entry}_umma_sfa_rd_mb_ready) &
                                      (qppu2ppu_2_entry_${entry}_umma_sfa_rd_mb_ready) &
                                      (qppu2ppu_3_entry_${entry}_umma_sfa_rd_mb_ready));
";
}

print "
//matrixSFB read ctrl
wire oldest_instr_sfb_valid;
wire [1:0] oldest_instr_sfb_entry_id;
wire [2:0] read_sfb_valid_vector;
wire [2:0] read_sfb_valid_vector_nxt;
wire read_sfb_valid_vector_reg_en = umma_sfb_selected_valid | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign read_sfb_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_sfb_selected_valid & (umma_sfb_set_entry_id == 2'b0)) ? 1'b1 : read_sfb_valid_vector[0];
assign read_sfb_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_sfb_selected_valid & (umma_sfb_set_entry_id == 2'b1)) ? 1'b1 : read_sfb_valid_vector[1];
assign read_sfb_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_sfb_selected_valid & (umma_sfb_set_entry_id == 2'd2)) ? 1'b1 : read_sfb_valid_vector[2];

gc_dren_reg #(3,{3'b0})
read_sfb_valid_vector_reg(
    .out (read_sfb_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (read_sfb_valid_vector_reg_en),
    .in  (read_sfb_valid_vector_nxt)
);

wire [2:0] umma_instr_sfb_can_sel = umma_instr_entry_valid_vector & (~read_sfb_valid_vector) & umma_matrix_bs_valid_vector;//read_sfb_valid_vector mask entries that already be selected
wire [2:0] umma_instr_sfb_ready_vector;
assign umma_instr_sfb_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_sfb_can_sel[0] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_sfb_can_sel[1] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_sfb_can_sel[2] : 1'b0;
assign umma_instr_sfb_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_sfb_can_sel[0] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_sfb_can_sel[1] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_sfb_can_sel[2] : 1'b0;
assign umma_instr_sfb_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_sfb_can_sel[0] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_sfb_can_sel[1] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_sfb_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_sfb_sel;
wire umma_instr_sfb_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_sfb_find_oldest(
    .in(umma_instr_sfb_ready_vector),
    .out(oldest_instr_sfb_sel),
    .allzero(umma_instr_sfb_ready_vector_all_zero)
);

assign oldest_instr_sfb_entry_id = (oldest_instr_sfb_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                   (oldest_instr_sfb_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                   (oldest_instr_sfb_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire oldest_instr_sfb_can_read_mb = (oldest_instr_sfb_entry_id == 2'h0) ? umma_instr_0_mb_read_en :
                                    (oldest_instr_sfb_entry_id == 2'h1) ? umma_instr_1_mb_read_en :
                                    (oldest_instr_sfb_entry_id == 2'h2) ? umma_instr_2_mb_read_en : 1'b0;

assign oldest_instr_sfb_valid = (~umma_instr_sfb_ready_vector_all_zero) & oldest_instr_sfb_can_read_mb & umma_sfb_read_stm_idle;

wire [$wg_cnt_bit_width-1:0] oldest_instr_sfb_wg_cnt = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                       (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire [$mb_addr_bit_width-1:0] oldest_instr_sfb_mb_addr = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_sfb_mb_addr : 
                                       (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_sfb_mb_addr : umma_instr_2_sfb_mb_addr;
wire [$n_size_bit_width-1:0] oldest_instr_sfb_n_size = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_n_size : 
                                       (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_n_size : umma_instr_2_n_size;
wire [$d_mode_bit_width-1:0] oldest_instr_sfb_d_mode = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_d_mode : 
                                       (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_d_mode : umma_instr_2_d_mode;

wire [1:0] oldest_instr_sfb_age = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                  (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

wire qppu2ppu_0_req_umma_sfb_rd_done_wg_cnt = (qppu2ppu_0_req_umma_sfb_rd_done_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                              (qppu2ppu_0_req_umma_sfb_rd_done_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire qppu2ppu_1_req_umma_sfb_rd_done_wg_cnt = (qppu2ppu_1_req_umma_sfb_rd_done_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                              (qppu2ppu_1_req_umma_sfb_rd_done_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire qppu2ppu_2_req_umma_sfb_rd_done_wg_cnt = (qppu2ppu_2_req_umma_sfb_rd_done_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                              (qppu2ppu_2_req_umma_sfb_rd_done_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
wire qppu2ppu_3_req_umma_sfb_rd_done_wg_cnt = (qppu2ppu_3_req_umma_sfb_rd_done_entry_id == 2'b0) ? umma_instr_0_wg_cnt : 
                                              (qppu2ppu_3_req_umma_sfb_rd_done_entry_id == 2'b1) ? umma_instr_1_wg_cnt : umma_instr_2_wg_cnt;
";

print "
//sfb vector generate
wire [4*$sfb_set_number-1:0] umma_sfb_buffer_vector;
wire [4*$sfb_set_number-1:0] umma_sfb_buffer_vector_nxt = (umma_sfb_per_set_valid & umma_uop_sfb_clear_valid) ? ((umma_sfb_per_set_buffer_vector | umma_sfb_buffer_vector) & (~umma_uop_sfb_clear_mask)) : 
                                                           umma_sfb_per_set_valid ? (umma_sfb_per_set_buffer_vector | umma_sfb_buffer_vector) :
                                                           umma_uop_sfb_clear_valid ? (umma_sfb_buffer_vector & (~umma_uop_sfb_clear_mask)) : umma_sfb_buffer_vector;
wire umma_sfb_buffer_vector_reg_en = umma_sfb_per_set_valid | umma_uop_sfb_clear_valid;

gc_dren_reg #(4*$sfb_set_number, {4*${sfb_set_number}{1'b0}})
umma_sfb_buffer_vector_reg(
    .out (umma_sfb_buffer_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_sfb_buffer_vector_reg_en),
    .in  (umma_sfb_buffer_vector_nxt)
);
";

print "
wire [$sfb_set_number-1:0] oldest_instr_sfb_buffer_vector = {(|umma_sfb_buffer_vector[15:12]),(|umma_sfb_buffer_vector[11:8]),(|umma_sfb_buffer_vector[7:4]),(|umma_sfb_buffer_vector[3:0])};

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] oldest_instr_sfb_PC_plus_one = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_PC_plus_one : 
                                             (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_PC_plus_one : umma_instr_2_PC_plus_one;
wire oldest_instr_sfb_ppu_id = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_ppu_id : 
                                         (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_ppu_id : umma_instr_2_ppu_id;                                             
wire [$group_id_bit_width-1:0]  oldest_instr_sfb_group_id = (oldest_instr_sfb_entry_id == 2'b0) ? umma_instr_0_group_id : 
                                       (oldest_instr_sfb_entry_id == 2'b1) ? umma_instr_1_group_id : umma_instr_2_group_id;
`endif

/*gc_ppu_mma_sfb_read_ctrl AUTO_TEMPLATE(
   // Outputs
   .umma_sfb_info_valid (umma_sfb_info_set_valid), 
   .umma_sfb_local_start_column_id (umma_sfb_local_start_column_id),
   .umma_sfb_remote_start_column_id (umma_sfb_remote_start_column_id),
   .umma_sfb_entry_id (umma_sfb_set_entry_id),
   // Inputs
   .clk (clk_gated),
   .umma_instr_valid (oldest_instr_sfb_valid), 
   .umma_instr_n_size (oldest_instr_sfb_n_size),
   .umma_instr_d_mode (oldest_instr_sfb_d_mode),
   .umma_instr_wg_cnt (oldest_instr_sfb_wg_cnt),
   .umma_instr_entry_id (oldest_instr_sfb_entry_id), 
   .umma_instr_age (oldest_instr_sfb_age),
   .umma_instr_sfb_mb_addr (oldest_instr_sfb_mb_addr),
   .umma_instr_sfb_buffer_vector (oldest_instr_sfb_buffer_vector),
   .qppu2ppu_\\(.*\\)_req_umma_sfb_rd_done (qppu2ppu_\\1_req_umma_sfb_rd_done),
   .qppu2ppu_\\(.*\\)_req_umma_sfb_rd_done_wg_cnt (qppu2ppu_\\1_req_umma_sfb_rd_done_wg_cnt),

);*/
gc_ppu_mma_sfb_read_ctrl u_sfb_read_ctrl(
   `ifdef VIVANTE_DV_DEBUG
   .umma_instr_PC_plus_one (oldest_instr_sfb_PC_plus_one),
   .umma_instr_group_id (oldest_instr_sfb_group_id),  
   .umma_instr_ppu_id (oldest_instr_sfb_ppu_id),   
   .ppu2qppu_0_req_umma_sfb_PC_plus_one (ppu2qppu_0_req_umma_sfb_PC_plus_one),
   .ppu2qppu_1_req_umma_sfb_PC_plus_one (ppu2qppu_1_req_umma_sfb_PC_plus_one),
   .ppu2qppu_2_req_umma_sfb_PC_plus_one (ppu2qppu_2_req_umma_sfb_PC_plus_one),
   .ppu2qppu_3_req_umma_sfb_PC_plus_one (ppu2qppu_3_req_umma_sfb_PC_plus_one),
   `endif
/*AUTOINST*/
   );
";

foreach my $entry (0..2) {
print "
wire umma_sfb_entry_${entry}_local_start_column_id;
wire umma_sfb_entry_${entry}_remote_start_column_id;
wire umma_sfb_entry_${entry}_info_reg_en = (umma_sfb_info_set_valid & (umma_sfb_set_entry_id == 2'd${entry}));

gc_den_reg #(2)
umma_sfb_entry_${entry}_info_reg(
    .out ({umma_sfb_entry_${entry}_local_start_column_id,umma_sfb_entry_${entry}_remote_start_column_id}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_sfb_entry_${entry}_info_reg_en),
    .in  ({umma_sfb_local_start_column_id,umma_sfb_remote_start_column_id})
);

wire umma_sfb_entry_${entry}_can_send = (~(|umma_instr_${entry}_bs)) ? 1'b1 : read_sfb_valid_vector[${entry}];//once sfb be select to read mb, this instr can be issue to uop issue
";
}


print "
//cmask generate
wire oldest_instr_cmask_valid;
wire [1:0] oldest_instr_cmask_entry_id;
wire [2:0] gen_cmask_valid_vector;
wire [2:0] gen_cmask_valid_vector_nxt;
wire gen_cmask_valid_vector_reg_en = cmask_gen_done | umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
assign gen_cmask_valid_vector_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (cmask_gen_done & (cmask_gen_done_entry_id == 2'd0)) ? 1'b1 : gen_cmask_valid_vector[0];
assign gen_cmask_valid_vector_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (cmask_gen_done & (cmask_gen_done_entry_id == 2'd1)) ? 1'b1 : gen_cmask_valid_vector[1];
assign gen_cmask_valid_vector_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (cmask_gen_done & (cmask_gen_done_entry_id == 2'd2)) ? 1'b1 : gen_cmask_valid_vector[2];

gc_dren_reg #(3,{3'b0})
gen_cmask_valid_vector_reg(
    .out (gen_cmask_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (gen_cmask_valid_vector_reg_en),
    .in  (gen_cmask_valid_vector_nxt)
);

wire [2:0] umma_instr_cmask_can_sel = umma_instr_entry_valid_vector & (~gen_cmask_valid_vector);
wire [2:0] umma_instr_cmask_ready_vector;
assign umma_instr_cmask_ready_vector[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_cmask_can_sel[0] : 
                                          (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_cmask_can_sel[1] : 
                                          (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_cmask_can_sel[2] : 1'b0;
assign umma_instr_cmask_ready_vector[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_cmask_can_sel[0] : 
                                          (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_cmask_can_sel[1] : 
                                          (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_cmask_can_sel[2] : 1'b0;
assign umma_instr_cmask_ready_vector[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_cmask_can_sel[0] : 
                                          (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_cmask_can_sel[1] : 
                                          (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_cmask_can_sel[2] : 1'b0;

wire [1:0] oldest_instr_cmask_sel;
wire umma_instr_cmask_ready_vector_all_zero;
AQ_FINDLSB_3 umma_instr_cmask_find_oldest(
    .in(umma_instr_cmask_ready_vector),
    .out(oldest_instr_cmask_sel),
    .allzero(umma_instr_cmask_ready_vector_all_zero)
);

assign oldest_instr_cmask_entry_id = (oldest_instr_cmask_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                     (oldest_instr_cmask_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] :
                                     (oldest_instr_cmask_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

assign oldest_instr_cmask_valid = (~umma_instr_cmask_ready_vector_all_zero);
wire [$cmask_desc_bit_width-1:0] oldest_instr_cmask_desc = (oldest_instr_cmask_entry_id == 2'b0) ? umma_instr_0_cmask_desc : 
                                      (oldest_instr_cmask_entry_id == 2'b1) ? umma_instr_1_cmask_desc : umma_instr_2_cmask_desc;

wire oldest_instr_cmask_enable = (oldest_instr_cmask_entry_id == 2'b0) ? umma_instr_0_cmask_enable : 
                               (oldest_instr_cmask_entry_id == 2'b1) ? umma_instr_1_cmask_enable : umma_instr_2_cmask_enable;

/*gc_ppu_mma_cmask_gen AUTO_TEMPLATE(
    .clk (clk_gated),
    .umma_instr_cmask_desc (oldest_instr_cmask_desc),
    .umma_instr_valid (oldest_instr_cmask_valid),
    .umma_instr_entry_id (oldest_instr_cmask_entry_id),
    .umma_instr_cmask_enable (oldest_instr_cmask_enable),

);*/
gc_ppu_mma_cmask_gen u_instr_cmask_gen(/*AUTOINST*/
   );

";

print "
wire [1:0] umma_instr_cmask_sel;
wire umma_instr_cmask_vector_all_zero;

wire [1:0] umma_instr_cmask_entry_id;
wire [2:0] umma_instr_cmask_select_flag;//whether be select to uop
wire [2:0] umma_instr_cmask_select_flag_nxt;
assign umma_instr_cmask_select_flag_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_instr_cmask_valid & (umma_instr_cmask_entry_id == 2'h0)) ? 1'b1 : umma_instr_cmask_select_flag[0];
assign umma_instr_cmask_select_flag_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_instr_cmask_valid & (umma_instr_cmask_entry_id == 2'h1)) ? 1'b1 : umma_instr_cmask_select_flag[1];
assign umma_instr_cmask_select_flag_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_instr_cmask_valid & (umma_instr_cmask_entry_id == 2'h2)) ? 1'b1 : umma_instr_cmask_select_flag[2];
wire umma_instr_cmask_select_flag_reg_en = umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear | umma_instr_cmask_valid;

gc_dren_reg #(3, {3'b0})
umma_instr_cmask_select_flag_reg(
    .out (umma_instr_cmask_select_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_cmask_select_flag_reg_en),
    .in  (umma_instr_cmask_select_flag_nxt)
); 

wire [2:0] umma_instr_cmask_fifo_select_flag;
assign umma_instr_cmask_fifo_select_flag[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_cmask_select_flag[0] : 
                                              (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_cmask_select_flag[1] : 
                                              (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_cmask_select_flag[2] : 1'b0;
assign umma_instr_cmask_fifo_select_flag[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_cmask_select_flag[0] : 
                                              (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_cmask_select_flag[1] : 
                                              (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_cmask_select_flag[2] : 1'b0;
assign umma_instr_cmask_fifo_select_flag[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_cmask_select_flag[0] : 
                                              (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_cmask_select_flag[1] : 
                                              (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_cmask_select_flag[2] : 1'b0;

wire [2:0] umma_instr_can_issue_cmask;
assign umma_instr_can_issue_cmask[0] = umma_instr_entry_0_cmask_valid & umma_instr_uop_cmask_entry_ready;
assign umma_instr_can_issue_cmask[1] = umma_instr_entry_1_cmask_valid & umma_instr_uop_cmask_entry_ready;
assign umma_instr_can_issue_cmask[2] = umma_instr_entry_2_cmask_valid & umma_instr_uop_cmask_entry_ready;

wire [2:0] umma_instr_cmask_select_valid_vector = umma_instr_fifo_entry_valid_vector & (~umma_instr_cmask_fifo_select_flag);//mask already selected inst
AQ_FINDLSB_3 umma_instr_cmask_issue_find_oldest(
    .in(umma_instr_cmask_select_valid_vector),//select oldest instr to uop
    .out(umma_instr_cmask_sel),
    .allzero(umma_instr_cmask_vector_all_zero)
);

assign umma_instr_cmask_entry_id = (umma_instr_cmask_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                   (umma_instr_cmask_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] : 
                                   (umma_instr_cmask_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire umma_instr_fifo_entry_cmask_can_issue = (umma_instr_cmask_entry_id==2'd0) ? umma_instr_can_issue_cmask[0] :
                                             (umma_instr_cmask_entry_id==2'd1) ? umma_instr_can_issue_cmask[1] :
                                             (umma_instr_cmask_entry_id==2'd2) ? umma_instr_can_issue_cmask[2] : 1'b0;

assign umma_instr_cmask_valid = (~umma_instr_cmask_vector_all_zero) & umma_instr_fifo_entry_cmask_can_issue;

assign umma_instr_cmask = (umma_instr_cmask_entry_id == 2'b0) ? {umma_instr_entry_0_cmask_0,umma_instr_entry_0_cmask_1,umma_instr_entry_0_cmask_2,umma_instr_entry_0_cmask_3}: 
                          (umma_instr_cmask_entry_id == 2'b1) ? {umma_instr_entry_1_cmask_0,umma_instr_entry_1_cmask_1,umma_instr_entry_1_cmask_2,umma_instr_entry_1_cmask_3} 
                                                              : {umma_instr_entry_2_cmask_0,umma_instr_entry_2_cmask_1,umma_instr_entry_2_cmask_2,umma_instr_entry_2_cmask_3};
";


print "
//MBSHIFT read LS ctrl
ppu2qppu_req_umma_mbshift_t ppu2qppu_umma_mbshift_info;
assign ppu2qppu_umma_mbshift_info.wg_cnt = mbshift_instr_common_info.wg_cnt;
assign ppu2qppu_umma_mbshift_info.mb_address = mbshift_instr_bundle.g_mbshift.mb_addr;
assign ppu2qppu_umma_mbshift_info.group_id = {mbshift_instr_common_info.qppu_id,mbshift_instr_common_info.group_number};
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_umma_mbshift_info.PC_plus_one = mbshift_instr_common_info.PC_plus_one;
assign ppu2qppu_umma_mbshift_info.ppu_id = mbshift_instr_common_info.ppu_id;
assign ppu2qppu_umma_mbshift_info.qppu_id = mbshift_instr_common_info.qppu_id;
assign ppu2qppu_umma_mbshift_info.sg_num = mbshift_instr_common_info.group_number;
`endif
";

foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_req_umma_mbshift_ready;
wire ppu2qppu_${qppu}_mbshift_credit_fifo_idle;

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2qppu_${qppu}_mbshift_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_req_umma_mbshift_valid),
    .remote_data          (ppu2qppu_${qppu}_req_umma_mbshift_pkt),
    .ready_local          (ppu2qppu_${qppu}_req_umma_mbshift_ready),
    //input
    .remote_taken         (ppu2qppu_${qppu}_req_umma_mbshift_taken),
    .local_valid          (mbshift_instr_valid), 
    .local_data           (ppu2qppu_umma_mbshift_info),
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    .DATAWIDTH (\$bits\(ppu2qppu_req_umma_mbshift_t)),
    .NUM_CREDITS (PPU2QPPU_MMA_REQ_CREDIT_NUM+$ppumma2qppumma_retiming))
ppu2qppu_${qppu}_mbshift_credit_fifo(
    /*AUTOINST*/);

`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_${qppu}_req_umma_mbshift_PC_plus_one = ppu2qppu_${qppu}_req_umma_mbshift_pkt.PC_plus_one;
`endif
";
}

print "
assign ppu2qppu_req_umma_mbshift_ready = ppu2qppu_0_req_umma_mbshift_ready & ppu2qppu_1_req_umma_mbshift_ready &
                                         ppu2qppu_2_req_umma_mbshift_ready & ppu2qppu_3_req_umma_mbshift_ready ;
";

print "
//LDLSTMB read LS ctrl
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ldlstmb_rd_ls_req_PC_plus_one;
wire ldlstmb_rd_ls_req_ppu_id;
wire [",$pc_width+1+$ldlstmb_bundle_bit_width,"-1:0] ldlstmb_rd_ls_req_bundle;
`else
wire [",$ldlstmb_bundle_bit_width,"-1:0] ldlstmb_rd_ls_req_bundle;
`endif

wire [$group_id_bit_width-1:0] ldlstmb_rd_ls_req_group_id;
wire [$ls_vbase_bit_width-1:0] ldlstmb_rd_ls_req_ls_vbase;
wire [$swizzle_mode_bit_width-1:0]  ldlstmb_rd_ls_req_swizzle_mode;
wire [$decompress_bit_width-1:0] ldlstmb_rd_ls_req_decompress;
wire ldlstmb_rd_ls_req_wg_cnt;
wire [$instr_age_bit_width-1:0] ldlstmb_rd_ls_req_age;
wire [$mb_addr_bit_width-1:0] ldlstmb_rd_ls_req_mb_addr;
wire ldlstmb_rd_ls_req_qppu_last;
wire [3:0] ldlstmb_rd_ls_req_qppu_mask;
wire ldlstmb_rd_ls_req_last;
wire ldlstmb_rd_ls_req_is_4x256b;
wire [$ls_vaddr_bit_width-1:0] ldlstmb_rd_ls_req_addr;

`ifdef VIVANTE_DV_DEBUG
assign {ldlstmb_rd_ls_req_PC_plus_one,
        ldlstmb_rd_ls_req_ppu_id,
        ldlstmb_rd_ls_req_group_id,
`else
assign {ldlstmb_rd_ls_req_group_id,
`endif
        ldlstmb_rd_ls_req_ls_vbase,
        ldlstmb_rd_ls_req_swizzle_mode,
        ldlstmb_rd_ls_req_decompress,
        ldlstmb_rd_ls_req_wg_cnt,
        ldlstmb_rd_ls_req_age,
        ldlstmb_rd_ls_req_mb_addr,
        ldlstmb_rd_ls_req_qppu_last,
        ldlstmb_rd_ls_req_qppu_mask,
        ldlstmb_rd_ls_req_last,
        ldlstmb_rd_ls_req_is_4x256b,
        ldlstmb_rd_ls_req_addr} = ldlstmb_rd_ls_req_bundle;

/*gc_ppu_mma_ldlstmb_read_ctrl AUTO_TEMPLATE(
  .clk (clk_gated),
);*/
gc_ppu_mma_ldlstmb_read_ctrl u_ldlstmb_read_ctrl(
/*AUTOINST*/
   );

";

print "
wire umma_a_rd_req_grant;
wire ldlstmb_rd_req_grant;
assign umma_a_rd_req_fifo_pop = umma_a_rd_req_grant & ppu2l1lstx_rd_a_ldlstmb_req_local_ready;
assign ldlstmb_rd_req_fifo_pop = ldlstmb_rd_req_grant & ppu2l1lstx_rd_a_ldlstmb_req_local_ready;

wire [5:0] total_read_credit_cnt_dec = cbdata2ppu_a_data_buffer_credit_dec + cbdata2ppu_ldlstmb_data_buffer_credit_dec;
wire total_read_credit_cnt_inc = ldlstmb_rd_req_fifo_pop | umma_a_rd_req_fifo_pop;

wire [5:0] total_read_credit_cnt_nxt = total_read_credit_cnt + total_read_credit_cnt_inc - total_read_credit_cnt_dec;
assign total_read_credit_cnt_is_zero = total_read_credit_cnt == 6'd0;
wire total_read_credit_cnt_reg_en = total_read_credit_cnt_inc | (|total_read_credit_cnt_dec);

gc_dren_reg #(6, {6'b0})
total_read_credit_cnt_reg(
    .out (total_read_credit_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (total_read_credit_cnt_reg_en),
    .in  (total_read_credit_cnt_nxt)
); 
";


print "
//UMMA A and LDLSTMB arbiter and credit fifo
wire umma_rd_ls_a_req_high_priority = umma_rd_ls_a_req_valid & umma_rd_ls_a_req_trans_en & umma_rd_ls_a_req_trans_index;
wire ldlstmb_rd_ls_req_valid_adj = ldlstmb_rd_ls_req_valid & (!umma_rd_ls_a_req_high_priority);//ensure trans index 0 and 1 back to back issue

//gate the requests with the credit ready (same scheme as the depchk tcmbar
//arbiter): while the l1lstx side is not ready the requests drop to zero so
//the RR history inside the arbiter does not drift through unconsumed grants.
wire ldlstmb_rd_ls_req_valid_arb = ldlstmb_rd_ls_req_valid_adj & ppu2l1lstx_rd_a_ldlstmb_req_local_ready;
wire umma_rd_ls_a_req_valid_arb  = umma_rd_ls_a_req_valid & ppu2l1lstx_rd_a_ldlstmb_req_local_ready;

gc_ppu_mma_instr_arbiter u_umma_and_ldlstmb_rd_ls_arbiter(
    .clk                  (clk_gated),
    .reset_               (reset_),
    .one_wg_instr_valid   (ldlstmb_rd_ls_req_valid_arb),
    .one_wg_instr_opcode  (10'h0),
    .one_wg_instr_age     (ldlstmb_rd_ls_req_age),
    .two_wg_instr_valid   (umma_rd_ls_a_req_valid_arb),
    .two_wg_instr_opcode  (10'h0),
    .two_wg_instr_age     (umma_rd_ls_a_req_age),
    .one_wg_instr_pop     (ldlstmb_rd_req_grant),
    .two_wg_instr_pop     (umma_a_rd_req_grant)

);

wire ppu2l1lstx_rd_a_ldlstmb_req_valid_temp = (ldlstmb_rd_req_fifo_pop | umma_a_rd_req_fifo_pop);
ppu2l1lstx_rd_a_ldlstmb_req_t ppu2l1lstx_rd_a_ldlstmb_req_info_temp; 

assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.ls_vbase = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_ls_vbase : umma_rd_ls_a_req_ls_vbase;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.client = ldlstmb_rd_req_fifo_pop ? 1'b1 : 1'b0;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.is_4x256b = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_is_4x256b : 1'd0;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.decompress = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_decompress : umma_rd_ls_a_req_decompress;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.qppu_last = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_qppu_last : 1'b0;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.is_half = ldlstmb_rd_req_fifo_pop ? 1'b0 : umma_rd_ls_a_req_is_half;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.qppu_mask = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_qppu_mask : umma_rd_ls_a_req_qppu_mask;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.last = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_last : umma_rd_ls_a_req_last;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.base_address = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_addr : umma_rd_ls_a_req_addr;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.mb_address = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_mb_addr : ${mb_addr_bit_width}'d0;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.data_type = ldlstmb_rd_req_fifo_pop ? 2'd0 : umma_rd_ls_a_req_data_type;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.trans_en = ldlstmb_rd_req_fifo_pop ? 1'd0 : umma_rd_ls_a_req_trans_en;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.trans_index = ldlstmb_rd_req_fifo_pop ? 1'd0 : umma_rd_ls_a_req_trans_index;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.swizzle_mode = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_swizzle_mode : umma_rd_ls_a_req_swizzle_mode;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.entry_id = ldlstmb_rd_req_fifo_pop ? 2'd3 : umma_rd_ls_a_req_entry_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.wr_row_id = ldlstmb_rd_req_fifo_pop ? 2'd0 : umma_rd_ls_a_req_wr_row_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.wr_col_id = ldlstmb_rd_req_fifo_pop ? 1'd0 : umma_rd_ls_a_req_wr_col_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.set_id = ldlstmb_rd_req_fifo_pop ? 1'd0 : umma_rd_ls_a_req_a_set_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.group_id = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_group_id : ${group_id_bit_width}'d0;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.wg_cnt = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_wg_cnt : umma_rd_ls_a_req_wg_cnt;
`ifdef VIVANTE_DV_DEBUG
assign ppu2l1lstx_rd_a_ldlstmb_req_PC_plus_one = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_PC_plus_one : umma_rd_ls_a_req_PC_plus_one;
wire ppu2l1lstx_rd_a_ldlstmb_req_ppu_id = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_ppu_id : umma_rd_ls_a_req_ppu_id;
wire [$qppu_id_bit_width-1:0] ppu2l1lstx_rd_a_ldlstmb_req_qppu_id = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_group_id[5:4] : umma_rd_ls_a_req_group_id[5:4];
wire [$group_number_bit_width-1:0] ppu2l1lstx_rd_a_ldlstmb_req_group_number = ldlstmb_rd_req_fifo_pop ? ldlstmb_rd_ls_req_group_id[3:0] : umma_rd_ls_a_req_group_id[3:0];
wire [1:0] ppu2l1lstx_rd_a_ldlstmb_req_simple_age = ldlstmb_rd_req_fifo_pop ? 2'd0 : umma_rd_ls_a_req_simple_age;

assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.PC_plus_one = ppu2l1lstx_rd_a_ldlstmb_req_PC_plus_one;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.ppu_id = ppu2l1lstx_rd_a_ldlstmb_req_ppu_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.qppu_id = ppu2l1lstx_rd_a_ldlstmb_req_qppu_id;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.sg_num = ppu2l1lstx_rd_a_ldlstmb_req_group_number;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.instr_cnt = ppu2l1lstx_rd_a_ldlstmb_req_simple_age;
assign ppu2l1lstx_rd_a_ldlstmb_req_info_temp.ls_addr = ppu2l1lstx_rd_a_ldlstmb_req_info_temp.base_address;
`endif

wire ppu2l1lstx_rd_a_ldlstmb_req_credit_fifo_idle;

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2l1lstx_rd_a_ldlstmb_req_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2l1lstx_rd_a_ldlstmb_req_valid),
    .remote_data          (ppu2l1lstx_rd_a_ldlstmb_req_pkt),
    .ready_local          (ppu2l1lstx_rd_a_ldlstmb_req_local_ready),
    //input
    .clk                  (clk_gated),
    .remote_taken         (ppu2l1lstx_rd_a_ldlstmb_req_taken),
    .local_valid          (ppu2l1lstx_rd_a_ldlstmb_req_valid_temp), 
    .local_data           (ppu2l1lstx_rd_a_ldlstmb_req_info_temp),
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    .DATAWIDTH    (\$bits\(ppu2l1lstx_rd_a_ldlstmb_req_t)), 
    .NUM_CREDITS  (PPU2L1LSTX_MMA_REQ_CREDIT_NUM))
ppu2l1lstx_rd_a_ldlstmb_req_credit_fifo
  (/*AUTOINST*/);

";

print "
wire [1:0] umma_instr_uop_sel;
wire umma_instr_uop_vector_all_zero;

wire [1:0] umma_instr_uop_entry_id;
wire [2:0] umma_instr_select_flag;//whether be select to uop
wire [2:0] umma_instr_select_flag_nxt;
assign umma_instr_select_flag_nxt[0] = umma_instr_entry_0_clear ? 1'b0 : (umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'h0)) ? 1'b1 : umma_instr_select_flag[0];
assign umma_instr_select_flag_nxt[1] = umma_instr_entry_1_clear ? 1'b0 : (umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'h1)) ? 1'b1 : umma_instr_select_flag[1];
assign umma_instr_select_flag_nxt[2] = umma_instr_entry_2_clear ? 1'b0 : (umma_instr_uop_valid & (umma_instr_uop_entry_id == 2'h2)) ? 1'b1 : umma_instr_select_flag[2];
wire umma_instr_select_flag_reg_en = umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear | umma_instr_uop_valid;

gc_dren_reg #(3, {3'b0})
umma_instr_select_flag_reg(
    .out (umma_instr_select_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_select_flag_reg_en),
    .in  (umma_instr_select_flag_nxt)
); 

wire [2:0] umma_instr_fifo_select_flag;
assign umma_instr_fifo_select_flag[0] = (umma_instr_entry_id_vector[1:0] == 2'd0) ? umma_instr_select_flag[0] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd1) ? umma_instr_select_flag[1] : 
                                        (umma_instr_entry_id_vector[1:0] == 2'd2) ? umma_instr_select_flag[2] : 1'b0;
assign umma_instr_fifo_select_flag[1] = (umma_instr_entry_id_vector[3:2] == 2'd0) ? umma_instr_select_flag[0] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd1) ? umma_instr_select_flag[1] : 
                                        (umma_instr_entry_id_vector[3:2] == 2'd2) ? umma_instr_select_flag[2] : 1'b0;
assign umma_instr_fifo_select_flag[2] = (umma_instr_entry_id_vector[5:4] == 2'd0) ? umma_instr_select_flag[0] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd1) ? umma_instr_select_flag[1] : 
                                        (umma_instr_entry_id_vector[5:4] == 2'd2) ? umma_instr_select_flag[2] : 1'b0;

wire [2:0] umma_instr_can_issue_uop;
assign umma_instr_can_issue_uop[0] = umma_instr_entry_valid_vector[0] & umma_instr_0_dep_check_pass & umma_a_entry_0_rd_ready & umma_meta_entry_0_rd_ready & umma_sfa_entry_0_rd_ready & 
                                     umma_sfb_entry_0_can_send & umma_b_entry_0_can_send & umma_instr_uop_entry_ready;
assign umma_instr_can_issue_uop[1] = umma_instr_entry_valid_vector[1] & umma_instr_1_dep_check_pass & umma_a_entry_1_rd_ready & umma_meta_entry_1_rd_ready & umma_sfa_entry_1_rd_ready & 
                                     umma_sfb_entry_1_can_send & umma_b_entry_1_can_send & umma_instr_uop_entry_ready;
assign umma_instr_can_issue_uop[2] = umma_instr_entry_valid_vector[2] & umma_instr_2_dep_check_pass & umma_a_entry_2_rd_ready & umma_meta_entry_2_rd_ready & umma_sfa_entry_2_rd_ready & 
                                     umma_sfb_entry_2_can_send & umma_b_entry_2_can_send & umma_instr_uop_entry_ready;

wire [2:0] umma_instr_uop_select_valid_vector = umma_instr_fifo_entry_valid_vector & (~umma_instr_fifo_select_flag);//keep instr fifo pop order
AQ_FINDLSB_3 umma_instr_uop_find_oldest(
    .in(umma_instr_uop_select_valid_vector),//select oldest instr to uop
    .out(umma_instr_uop_sel),
    .allzero(umma_instr_uop_vector_all_zero)
);

assign umma_instr_uop_vector = umma_instr_can_issue_uop;

//although instr 2/3 is ready, if instr 0 is not be selected, instr 2/3 can't be selected
//if uop issue instr fifo is full, can't select next instr to uop
assign umma_instr_uop_entry_id = (umma_instr_uop_sel == 2'h0) ? umma_instr_entry_id_vector[1:0] :
                                 (umma_instr_uop_sel == 2'h1) ? umma_instr_entry_id_vector[3:2] : 
                                 (umma_instr_uop_sel == 2'h2) ? umma_instr_entry_id_vector[5:4] : 2'b11;//2'b11 is illegal

wire umma_instr_fifo_entry_uop_can_issue = (umma_instr_uop_entry_id==2'd0) ? umma_instr_can_issue_uop[0] :
                                           (umma_instr_uop_entry_id==2'd1) ? umma_instr_can_issue_uop[1] :
                                           (umma_instr_uop_entry_id==2'd2) ? umma_instr_can_issue_uop[2] : 1'b0;

assign umma_instr_uop_valid = (~umma_instr_uop_vector_all_zero) & umma_instr_fifo_entry_uop_can_issue;

assign umma_instr_uop_info = (umma_instr_uop_entry_id == 2'b0) ? umma_instr_info_0 : 
                             (umma_instr_uop_entry_id == 2'b1) ? umma_instr_info_1 : umma_instr_info_2;

assign umma_instr_uop_simple_age = (umma_instr_uop_entry_id == 2'b0) ? umma_instr_simple_age_0 : 
                                   (umma_instr_uop_entry_id == 2'b1) ? umma_instr_simple_age_1 : umma_instr_simple_age_2;

assign umma_instr_uop_a_set_id = (umma_instr_uop_entry_id == 2'b0) ? umma_a_entry_0_set_id : 
                                 (umma_instr_uop_entry_id == 2'b1) ? umma_a_entry_1_set_id : umma_a_entry_2_set_id;

assign umma_instr_uop_meta_set_id = (umma_instr_uop_entry_id == 2'b0) ? umma_meta_entry_0_set_id : 
                                    (umma_instr_uop_entry_id == 2'b1) ? umma_meta_entry_1_set_id : umma_meta_entry_2_set_id;

assign umma_instr_uop_sfa_set_id = (umma_instr_uop_entry_id == 2'b0) ? umma_sfa_entry_0_set_id : 
                                   (umma_instr_uop_entry_id == 2'b1) ? umma_sfa_entry_1_set_id : umma_sfa_entry_2_set_id;

assign umma_instr_uop_sfb_local_start_column_id = (umma_instr_uop_entry_id == 2'd0) ? (umma_sfb_entry_0_local_start_column_id & (|umma_instr_0_bs)) : 
                                                  (umma_instr_uop_entry_id == 2'd1) ? (umma_sfb_entry_1_local_start_column_id & (|umma_instr_1_bs)) :
                                                  (umma_instr_uop_entry_id == 2'd2) ? (umma_sfb_entry_2_local_start_column_id & (|umma_instr_2_bs)) : 1'b0;

assign umma_instr_uop_sfb_remote_start_column_id = (umma_instr_uop_entry_id == 2'd0) ? (umma_sfb_entry_0_remote_start_column_id & (|umma_instr_0_bs)) : 
                                                   (umma_instr_uop_entry_id == 2'd1) ? (umma_sfb_entry_1_remote_start_column_id & (|umma_instr_1_bs)) :
                                                   (umma_instr_uop_entry_id == 2'd2) ? (umma_sfb_entry_2_remote_start_column_id & (|umma_instr_2_bs)) : 1'b0;

assign umma_instr_uop_b_buffer_base_addr = (umma_instr_uop_entry_id == 2'b0) ? umma_b_entry_0_buffer_base_addr : 
                                           (umma_instr_uop_entry_id == 2'b1) ? umma_b_entry_1_buffer_base_addr : umma_b_entry_2_buffer_base_addr;

assign umma_instr_uop_b_reuse_hit = (umma_instr_uop_entry_id == 2'b0) ? umma_b_entry_0_reuse_hit : 
                                    (umma_instr_uop_entry_id == 2'b1) ? umma_b_entry_1_reuse_hit : umma_b_entry_2_reuse_hit;

assign umma_instr_uop_b_ack_cnt_inc_mask = (umma_instr_uop_entry_id == 2'b0) ? ack_cnt_entry_0_inc_mask : 
                                           (umma_instr_uop_entry_id == 2'b1) ? ack_cnt_entry_1_inc_mask : ack_cnt_entry_2_inc_mask;//use last inst mask

`ifdef VIVANTE_DV_DEBUG
assign umma_instr_uop_a_reuse_hit = (umma_instr_uop_entry_id == 2'b0) ? umma_instr_a_reuse_hit_0 : 
                                    (umma_instr_uop_entry_id == 2'b1) ? umma_instr_a_reuse_hit_1 : umma_instr_a_reuse_hit_2;
`endif



";

print "
assign instr_read_ctrl_idle = (umma_instr_fifo_entry_valid_vector == 3'd0) &
                              umma_a_read_ctrl_set_0_fifo_empty &
                              umma_a_read_ctrl_set_1_fifo_empty &
                              umma_a_read_ctrl_reuse_fifo_empty &
                              one_wg_umma_uop_issue_info_fifo_empty &
                              two_wg_umma_uop_issue_info_fifo_empty &
                              waiting_fifo_idle &
                              ppu2qppu_0_mbshift_credit_fifo_idle &
                              ppu2qppu_1_mbshift_credit_fifo_idle &
                              ppu2qppu_2_mbshift_credit_fifo_idle &
                              ppu2qppu_3_mbshift_credit_fifo_idle &
                              ppu2l1lstx_rd_a_ldlstmb_req_credit_fifo_idle &
                              ldlstmb_read_ctrl_idle &
                              a_read_ctrl_idle &
                              b_read_ctrl_idle &
                              meta_read_ctrl_idle &
                              sfa_read_ctrl_idle &
                              sfb_read_ctrl_idle;
";

print "
`ifdef ASSERT_ON
entry_clear_conflict: assert property (@(posedge clk) (umma_instr_entry_valid_vector==3'b000) |-> (~(umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear)));
//The entry id vector keeps three slots but the clear mux only carries the single clear and the
//three pairwise combinations. Three clears landing on the same cycle would fall through to the
//01 branch and keep an entry id that is already retired, so it is excluded here: the upstream
//uop issue control can retire at most two entries per cycle.
entry_clear_three_at_a_time_check: assert property (@(posedge clk)
    (~(umma_instr_entry_0_clear & umma_instr_entry_1_clear & umma_instr_entry_2_clear)))
    else \$error(\"gc_ppu_mma_instr_read_ctrl: three entries cleared on the same cycle, entry id vector would keep a retired id\");
entry_clear_three_at_a_time_cover: cover property (@(posedge clk)
    (umma_instr_entry_0_clear & umma_instr_entry_1_clear & umma_instr_entry_2_clear));
clear_instr_and_new_instr: cover property (@(posedge clk) (umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear) & umma_instr_valid);

//entry valid fsm
entry_alloc_fsm_000 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b000);
entry_alloc_fsm_001 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b001);
entry_alloc_fsm_010 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b010);
entry_alloc_fsm_011 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b011);
entry_alloc_fsm_100 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b100);
entry_alloc_fsm_101 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b101);
entry_alloc_fsm_110 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b110);
entry_alloc_fsm_111 : cover property (@(posedge clk) umma_instr_entry_valid_vector==3'b111);

entry_alloc_fsm_000_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b000) ##1 (umma_instr_entry_valid_vector==3'b001));
entry_alloc_fsm_000_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b000) ##1 (umma_instr_entry_valid_vector==3'b000));

entry_alloc_fsm_001_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b001) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_001_to_011 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b001) ##1 (umma_instr_entry_valid_vector==3'b011));
entry_alloc_fsm_001_to_010 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b001) ##1 (umma_instr_entry_valid_vector==3'b010));
entry_alloc_fsm_001_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b001) ##1 (umma_instr_entry_valid_vector==3'b001));

entry_alloc_fsm_010_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b010) ##1 (umma_instr_entry_valid_vector==3'b001));
entry_alloc_fsm_010_to_011 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b010) ##1 (umma_instr_entry_valid_vector==3'b011));
entry_alloc_fsm_010_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b010) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_010_to_010 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b010) ##1 (umma_instr_entry_valid_vector==3'b010));

entry_alloc_fsm_011_to_010 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b011) ##1 (umma_instr_entry_valid_vector==3'b010));
entry_alloc_fsm_011_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b011) ##1 (umma_instr_entry_valid_vector==3'b001));
entry_alloc_fsm_011_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b011) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_011_to_111 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b011) ##1 (umma_instr_entry_valid_vector==3'b111));
entry_alloc_fsm_011_to_011 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b011) ##1 (umma_instr_entry_valid_vector==3'b011));

entry_alloc_fsm_100_to_101 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b100) ##1 (umma_instr_entry_valid_vector==3'b101));
entry_alloc_fsm_100_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b100) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_100_to_100 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b100) ##1 (umma_instr_entry_valid_vector==3'b100));

entry_alloc_fsm_101_to_100 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b101) ##1 (umma_instr_entry_valid_vector==3'b100));
entry_alloc_fsm_101_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b101) ##1 (umma_instr_entry_valid_vector==3'b001));
entry_alloc_fsm_101_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b101) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_101_to_111 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b101) ##1 (umma_instr_entry_valid_vector==3'b111));
entry_alloc_fsm_101_to_101 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b101) ##1 (umma_instr_entry_valid_vector==3'b101));

entry_alloc_fsm_110_to_111 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b111));
entry_alloc_fsm_110_to_100 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b100));
entry_alloc_fsm_110_to_101 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b101));
entry_alloc_fsm_110_to_001 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b001));
entry_alloc_fsm_110_to_000 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b000));
entry_alloc_fsm_110_to_110 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b110) ##1 (umma_instr_entry_valid_vector==3'b110));

entry_alloc_fsm_111_to_110 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b111) ##1 (umma_instr_entry_valid_vector==3'b110));
entry_alloc_fsm_111_to_100 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b111) ##1 (umma_instr_entry_valid_vector==3'b100));
entry_alloc_fsm_111_to_101 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b111) ##1 (umma_instr_entry_valid_vector==3'b101));
entry_alloc_fsm_111_to_111 : cover property (@(posedge clk) (umma_instr_entry_valid_vector==3'b111) ##1 (umma_instr_entry_valid_vector==3'b101));

wire umma_instr_clear = umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
//000
entry_alloc_and_dealloc_000_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b000) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b001));

//001
entry_alloc_and_dealloc_001_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b001) & umma_instr_valid & umma_instr_entry_0_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b010));

entry_alloc_and_dealloc_001_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b001) & (~umma_instr_valid) & umma_instr_entry_0_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_001_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b001) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b011));

//010
entry_alloc_and_dealloc_010_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b010) & umma_instr_valid & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_010_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b010) & (~umma_instr_valid) & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_010_3: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b010) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b011));

entry_alloc_and_dealloc_010_4: cover property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b010) & umma_instr_valid & (~umma_instr_clear))##1 
                                                                 (umma_instr_entry_valid_vector==3'b011));

//011
entry_alloc_and_dealloc_011_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & umma_instr_valid & umma_instr_entry_0_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b110));

entry_alloc_and_dealloc_011_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & umma_instr_valid & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b101));

entry_alloc_and_dealloc_011_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & umma_instr_valid & umma_instr_entry_0_clear & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b100));

entry_alloc_and_dealloc_011_3: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & (!umma_instr_valid) & umma_instr_entry_0_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b010));

entry_alloc_and_dealloc_011_4: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & (!umma_instr_valid) & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_011_5: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & (!umma_instr_valid) & umma_instr_entry_0_clear & umma_instr_entry_1_clear) 
                                                             |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_011_6: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b011) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b111));

//100
entry_alloc_and_dealloc_100_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b100) & umma_instr_valid & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_100_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b100) & (!umma_instr_valid) & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_100_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b100) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b101));

//101
entry_alloc_and_dealloc_101_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & umma_instr_valid & umma_instr_entry_0_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b110));

entry_alloc_and_dealloc_101_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & umma_instr_valid & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b011));

entry_alloc_and_dealloc_101_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & umma_instr_valid & umma_instr_entry_0_clear & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b010));

entry_alloc_and_dealloc_101_3: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & (!umma_instr_valid) & umma_instr_entry_0_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b100));

entry_alloc_and_dealloc_101_4: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & (!umma_instr_valid) & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_101_5: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & (!umma_instr_valid) & umma_instr_entry_0_clear & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_101_6: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b101) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b111));

//110
entry_alloc_and_dealloc_110_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & umma_instr_valid & umma_instr_entry_1_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b101));

entry_alloc_and_dealloc_110_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & umma_instr_valid & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b011));

entry_alloc_and_dealloc_110_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & umma_instr_valid & umma_instr_entry_1_clear & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_110_3: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & (!umma_instr_valid) & umma_instr_entry_1_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b100));

entry_alloc_and_dealloc_110_4: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & (!umma_instr_valid) & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b010));

entry_alloc_and_dealloc_110_5: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & (!umma_instr_valid) & umma_instr_entry_1_clear & umma_instr_entry_2_clear) 
                                                           |=> (umma_instr_entry_valid_vector==3'b000));

entry_alloc_and_dealloc_110_6: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b110) & umma_instr_valid & (~umma_instr_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b111));

//111
entry_alloc_and_dealloc_111_0: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_0_clear & (~umma_instr_entry_1_clear) & (~umma_instr_entry_2_clear)) 
                                                             |=> (umma_instr_entry_valid_vector==3'b110));

entry_alloc_and_dealloc_111_1: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_1_clear & (~umma_instr_entry_0_clear) & (~umma_instr_entry_2_clear)) 
                                                            |=> (umma_instr_entry_valid_vector==3'b101));

entry_alloc_and_dealloc_111_2: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_2_clear & (~umma_instr_entry_0_clear) & (~umma_instr_entry_1_clear)) 
                                                            |=> (umma_instr_entry_valid_vector==3'b011));

entry_alloc_and_dealloc_111_3: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_0_clear & umma_instr_entry_1_clear) 
                                                            |=> (umma_instr_entry_valid_vector==3'b100));

entry_alloc_and_dealloc_111_4: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_1_clear & umma_instr_entry_2_clear) 
                                                            |=> (umma_instr_entry_valid_vector==3'b001));

entry_alloc_and_dealloc_111_5: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) & umma_instr_entry_0_clear & umma_instr_entry_2_clear) 
                                                            |=> (umma_instr_entry_valid_vector==3'b010));

entry_alloc_and_dealloc_111_6: assert property (@(posedge clk) ((umma_instr_entry_valid_vector==3'b111) |-> (!umma_instr_valid)));

//a read ctrl assert
a_read_ls_enable:assert property (@(posedge clk) (umma_instr_0_aloc & umma_instr_1_aloc & umma_instr_2_aloc) |-> (~oldest_instr_a_ls_valid));
a_read_mb_enable:assert property (@(posedge clk) (~(umma_instr_0_aloc | umma_instr_1_aloc | umma_instr_2_aloc)) |-> (~oldest_instr_a_mb_valid));
a_reuse_hit_set_id_1:assert property (@(posedge clk) (umma_instr_a_reuse_hit & (umma_instr_a_set_id==1'b1)) |=> (umma_instr_a_set_id==1'b1));
a_reuse_hit_set_id_0:assert property (@(posedge clk) (umma_instr_a_reuse_hit & (umma_instr_a_set_id==1'b0)) |=> (umma_instr_a_set_id==1'b0));
a_8bit_trans:cover property (@(posedge clk) (umma_rd_ls_a_req_valid & ldlstmb_rd_ls_req_valid & umma_a_rd_req_grant & umma_rd_ls_a_req_trans_en & (!umma_rd_ls_a_req_trans_index)) 
                                        |=> (umma_rd_ls_a_req_valid & umma_rd_ls_a_req_high_priority & umma_a_rd_req_grant));

meta_read_enable:assert property (@(posedge clk) (~(umma_instr_0_sp | umma_instr_1_sp | umma_instr_2_sp)) |-> (~oldest_instr_meta_valid));
sfa_sfb_read_enable:assert property (@(posedge clk) (~((|umma_instr_0_bs) | (|umma_instr_1_bs) | (|umma_instr_2_bs))) |-> ((~oldest_instr_sfa_valid)|(~oldest_instr_sfb_valid)));

a_set_id_alloc: cover property (@(posedge clk) ((!umma_instr_a_reuse_hit) & umma_instr_valid) ##1 
                                               ((!umma_instr_a_reuse_hit) & umma_instr_valid & (umma_instr_a_set_id == ~\$past(umma_instr_a_set_id))) ##1
                                               ((!umma_instr_a_reuse_hit) & umma_instr_valid & (umma_instr_a_set_id == ~\$past(umma_instr_a_set_id))) 
                                               );

//a_set_0_fifo_mb_pop : assert property (@(posedge clk) (umma_a_read_mb_set_0_pop |-> umma_instr_set_0_fifo_top_type));
//a_set_0_fifo_ls_pop : assert property (@(posedge clk) (umma_a_read_ls_set_0_reuse_pop |-> (!umma_instr_set_0_fifo_top_type)));
//a_set_1_fifo_mb_pop : assert property (@(posedge clk) (umma_a_read_mb_set_1_pop |-> umma_instr_set_1_fifo_top_type));
//a_set_1_fifo_ls_pop : assert property (@(posedge clk) (umma_a_read_ls_set_1_reuse_pop |-> (!umma_instr_set_1_fifo_top_type)));

uop_valid_entry_id: assert property (@(posedge clk) (umma_instr_uop_valid |-> (umma_instr_uop_entry_id!=2'd3)));

//cb_set_0_available : assert property (@(posedge clk) (cbdata2ppu_mma_a_rd_done & (!cbdata2ppu_mma_a_rd_pkt.set_id)) |-> ppu2cbdata_mma_a_set_0_available);
//cb_set_1_available : assert property (@(posedge clk) (cbdata2ppu_mma_a_rd_done & cbdata2ppu_mma_a_rd_pkt.set_id) |-> ppu2cbdata_mma_a_set_1_available);

d_mode_check : assert property (@(posedge clk) (umma_instr_valid |-> (umma_instr_d_mode != 3'd7)));

d_2x2_check : assert property (@(posedge clk) (umma_instr_valid & umma_instr_sparse) |-> (umma_instr_d_mode != 3'd4));

b_s_1x4_n_size_check : assert property (@(posedge clk) ((umma_instr_valid & (umma_instr_d_mode == 3'h0)) |-> ((umma_instr_n_size == 6'd8) | (umma_instr_n_size == 6'd16) | (umma_instr_n_size == 6'd32))));
b_s_4x1_n_size_check : assert property (@(posedge clk) ((umma_instr_valid & ((umma_instr_d_mode == 3'h2)|(umma_instr_d_mode == 3'h3))) |-> (umma_instr_n_size != 6'd0)));
b_d_4x1_n_size_check : assert property (@(posedge clk) ((umma_instr_valid & ((umma_instr_d_mode == 3'h5)|(umma_instr_d_mode == 3'h6))) |-> ((umma_instr_n_size != 6'd0) & (umma_instr_n_size[0] == 1'b0))));
b_s_2x2_n_size_check : assert property (@(posedge clk) ((umma_instr_valid & (umma_instr_d_mode == 3'h1)) |-> ((umma_instr_n_size == 6'd8) | (umma_instr_n_size == 6'd16) | (umma_instr_n_size == 6'd32))));
b_d_2x2_n_size_check : assert property (@(posedge clk) ((umma_instr_valid & (umma_instr_d_mode == 3'h4)) |-> ((umma_instr_n_size != 6'd0) & (umma_instr_n_size[0] == 1'b0))));

buf_sel_check : assert property (@(posedge clk) (umma_instr_valid |-> (umma_instr_p_buf_sel < umma_b_sub_buf_num)));

//a_reuse_check : assert property (@(posedge clk) (umma_instr_valid & umma_instr_a_reuse_hit) |-> ((umma_instr_d_mode == umma_instr_d_mode_flop) & (umma_instr_m_size == umma_instr_m_size_flop) & (umma_instr_wg_cnt == umma_instr_wg_cnt_flop)));

umma_inst_select_flag_check : assert property (@(posedge clk) disable iff (!reset_) (umma_instr_select_flag != 3'b111));

umma_inst_info_zero_assume : assert property (@(posedge clk) (umma_instr_valid |-> ((umma_instr_b_ls_lbo != ${lbo_bit_width}'d0)
                                                                                  & (umma_instr_b_ls_sbo != ${sbo_bit_width}'d0)
                                                                                  & (umma_b_sub_buf_num != ${b_sub_buf_num_bit_width}'d0)
                                                                                  & (umma_instr_m_size_temp != ${m_size_bit_width}'d0)
                                                                                  & (umma_instr_n_size != ${n_size_bit_width}'d0))));

a_ls_descript_zero_assume : assert property (@(posedge clk) ((umma_instr_valid & (!umma_instr_aloc)) |-> ((umma_instr_a_ls_lbo != ${lbo_bit_width}'d0) & (umma_instr_a_ls_sbo != ${sbo_bit_width}'d0))));

total_credit_number_check : assert property (@(posedge clk) (total_read_credit_cnt == 6'd0) |-> (~total_read_credit_cnt_dec));

ab_data_type_check_kind_0 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd0))
                                  |-> ((umma_instr_a_type inside {[0:1]}) && (umma_instr_b_type inside {[0:1]})));

ab_data_type_check_kind_1 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd1)) 
                                  |-> (((umma_instr_a_type == 3'd2)) && ((umma_instr_b_type == 3'd2))));

ab_data_type_check_kind_2 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd2)) 
                                  |-> ((umma_instr_a_type inside {[0:1]}) && (umma_instr_b_type inside {[0:1]})));

ab_data_type_check_kind_3 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd3)) 
                                  |-> ((umma_instr_a_type inside {[0:5]}) && (umma_instr_b_type inside {[0:5]})));

ab_data_type_check_kind_4 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd4)) 
                                  |-> ((umma_instr_a_type inside {[0:5]}) && (umma_instr_b_type inside {[0:5]})));

ab_data_type_check_kind_5 :  assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind == 3'd5))
                                  |-> ((umma_instr_a_type == 3'd1) && (umma_instr_b_type == 3'd1)));

kind_type_check : assert property (@(posedge clk) (umma_instr_valid) |-> (umma_instr_kind inside {[0:5]}));

wire [$column_shift_bit_width-1:0] umma_instr_column_shift = (umma_instr_ws & umma_instr_mask_en) ? umma_instr_mask_data[61:56] : ${column_shift_bit_width}'d0;//only ws=1 will column shift;

max_shift_check : assert property (@(posedge clk) (umma_instr_valid & (umma_instr_kind inside {[0:3]}) & (!umma_instr_ws)) |-> (umma_instr_max_shift == 2'd0));

column_shift_check_0 : assert property (@(posedge clk) (umma_instr_valid & (umma_instr_max_shift == 2'd0)) |-> (umma_instr_column_shift == 6'd0));
column_shift_check_1 : assert property (@(posedge clk) (umma_instr_valid & (umma_instr_max_shift == 2'd1)) |-> (umma_instr_column_shift <= 6'd8));
column_shift_check_2 : assert property (@(posedge clk) (umma_instr_valid & (umma_instr_max_shift == 2'd2)) |-> (umma_instr_column_shift <= 6'd16));
column_shift_check_3 : assert property (@(posedge clk) (umma_instr_valid & (umma_instr_max_shift == 2'd3)) |-> (umma_instr_column_shift <= 6'd32));

total_cb_ram_credit_cnt_overflow_check : assert property (@(posedge clk) (total_read_credit_cnt == 6'd32) |-> (~total_read_credit_cnt_inc));
total_cb_ram_credit_cnt_underflow_check : assert property (@(posedge clk) (total_read_credit_cnt == 6'd0) |-> (~(|total_read_credit_cnt_dec)));

//ls_a_set_0_available_assert : assert property( @(posedge clk) disable iff (!reset_) (umma_instr_uop_valid & (umma_instr_uop_a_set_id == 1'b0) & (!umma_instr_uop_info[$aloc_msb:$aloc_lsb])) |-> (!ppu2cbdata_mma_a_set_0_available));
//ls_a_set_1_available_assert : assert property( @(posedge clk) disable iff (!reset_) (umma_instr_uop_valid & (umma_instr_uop_a_set_id == 1'b1) & (!umma_instr_uop_info[$aloc_msb:$aloc_lsb])) |-> (!ppu2cbdata_mma_a_set_1_available));

`endif
";

print "
endmodule
";

print Standard_Footer();
