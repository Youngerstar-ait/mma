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

my $module_name="gc_ppu_mma_uop_issue_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
uop_read_local_b_buffer_PC_plus_one,
uop_read_remote_b_buffer_PC_plus_one,
umma_instr_uop_a_reuse_hit,
//align to ppu2qppu uop pkt
ppu2qppu_0_req_uop_PC_plus_one,
ppu2qppu_0_req_uop_id,
ppu2qppu_1_req_uop_PC_plus_one,
ppu2qppu_1_req_uop_id,
ppu2qppu_2_req_uop_PC_plus_one,
ppu2qppu_2_req_uop_id,
ppu2qppu_3_req_uop_PC_plus_one,
ppu2qppu_3_req_uop_id,
//align to read ram
ppu2qppu_0_dbg_req_valid,
ppu2qppu_0_dbg_req_PC_plus_one,
ppu2qppu_0_req_uop_paddr_0,
ppu2qppu_0_req_uop_paddr_1,
ppu2qppu_0_req_uop_paddr_quadrant_id,
ppu2qppu_0_req_uop_mask_shift_bit,
ppu2qppu_1_dbg_req_valid,
ppu2qppu_1_dbg_req_PC_plus_one,
ppu2qppu_1_req_uop_paddr_0,
ppu2qppu_1_req_uop_paddr_1,
ppu2qppu_1_req_uop_paddr_quadrant_id,
ppu2qppu_1_req_uop_mask_shift_bit,
ppu2qppu_2_dbg_req_valid,
ppu2qppu_2_dbg_req_PC_plus_one,
ppu2qppu_2_req_uop_paddr_0,
ppu2qppu_2_req_uop_paddr_1,
ppu2qppu_2_req_uop_paddr_quadrant_id,
ppu2qppu_2_req_uop_mask_shift_bit,
ppu2qppu_3_dbg_req_valid,
ppu2qppu_3_dbg_req_PC_plus_one,
ppu2qppu_3_req_uop_paddr_0,
ppu2qppu_3_req_uop_paddr_1,
ppu2qppu_3_req_uop_paddr_quadrant_id,
ppu2qppu_3_req_uop_mask_shift_bit,
//normal lane ref cnt dec signal
ref_cnt_dbg_q0_dec_valid,
ref_cnt_dbg_q0_dec_addr,
ref_cnt_dbg_q1_dec_valid,
ref_cnt_dbg_q1_dec_addr,
ref_cnt_dbg_q2_dec_valid,
ref_cnt_dbg_q2_dec_addr,
ref_cnt_dbg_q3_dec_valid,
ref_cnt_dbg_q3_dec_addr,
ref_cnt_dbg_dec_PC_plus_one,
//shift lane ref cnt dec signal
ref_cnt_dbg_q0_clear_valid,
ref_cnt_dbg_q0_clear_addr_0,
ref_cnt_dbg_q0_clear_addr_1,
ref_cnt_dbg_q0_clear_addr_2,
ref_cnt_dbg_q0_clear_addr_3,
ref_cnt_dbg_q0_clear_addr_4,
ref_cnt_dbg_q0_clear_addr_5,
ref_cnt_dbg_q0_clear_addr_6,
ref_cnt_dbg_q0_clear_addr_7,
ref_cnt_dbg_q1_clear_valid,
ref_cnt_dbg_q1_clear_addr_0,
ref_cnt_dbg_q1_clear_addr_1,
ref_cnt_dbg_q1_clear_addr_2,
ref_cnt_dbg_q1_clear_addr_3,
ref_cnt_dbg_q1_clear_addr_4,
ref_cnt_dbg_q1_clear_addr_5,
ref_cnt_dbg_q1_clear_addr_6,
ref_cnt_dbg_q1_clear_addr_7,
ref_cnt_dbg_q2_clear_valid,
ref_cnt_dbg_q2_clear_addr_0,
ref_cnt_dbg_q2_clear_addr_1,
ref_cnt_dbg_q2_clear_addr_2,
ref_cnt_dbg_q2_clear_addr_3,
ref_cnt_dbg_q2_clear_addr_4,
ref_cnt_dbg_q2_clear_addr_5,
ref_cnt_dbg_q2_clear_addr_6,
ref_cnt_dbg_q2_clear_addr_7,
ref_cnt_dbg_q3_clear_valid,
ref_cnt_dbg_q3_clear_addr_0,
ref_cnt_dbg_q3_clear_addr_1,
ref_cnt_dbg_q3_clear_addr_2,
ref_cnt_dbg_q3_clear_addr_3,
ref_cnt_dbg_q3_clear_addr_4,
ref_cnt_dbg_q3_clear_addr_5,
ref_cnt_dbg_q3_clear_addr_6,
ref_cnt_dbg_q3_clear_addr_7,
ref_cnt_dbg_clear_lane_mask,
ref_cnt_dbg_clear_PC_plus_one,
//uop read done
umma_qppu_0_uop_PC_plus_one,
umma_qppu_1_uop_PC_plus_one,
umma_qppu_2_uop_PC_plus_one,
umma_qppu_3_uop_PC_plus_one,
`endif
/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"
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

localparam WARM_16_UOP  = 3'h0;
localparam WARM_32_UOP  = 3'h1;
localparam WARM_64_UOP  = 3'h2;
localparam WARM_128_UOP = 3'h3;
localparam WARM_256_UOP = 3'h4;
";

print "
input                               clk;
input                               reset_;
input                               testMode;
input                               pmReg_DisableModuleClockGating_uop_issue;
input                               ppu_id;
input                               csr_profiling_enable;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_UOP");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_UOP_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PWD");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFB_SRC_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CSRREG");

print "
//from read ctrl
input                               umma_instr_uop_valid;
input [",$entry_id_bit_width-1,":0]                         umma_instr_uop_entry_id;
input [1:0]                         umma_instr_uop_simple_age;
`ifdef VIVANTE_DV_DEBUG
input [",$umma_instr_info_bit_width+$pc_width+1-1,":0]                      umma_instr_uop_info;
input                               umma_instr_uop_a_reuse_hit;
`else
input [",$umma_instr_info_bit_width-1,":0]                       umma_instr_uop_info;
`endif
input                               umma_instr_uop_a_set_id;
input                               umma_instr_uop_meta_set_id;
input                               umma_instr_uop_sfa_set_id;
input                               umma_instr_uop_sfb_local_start_column_id;
input                               umma_instr_uop_sfb_remote_start_column_id;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_instr_uop_b_buffer_base_addr;
input                               umma_instr_uop_b_reuse_hit;
input [",$local_b_buffer_depth-1,":0]                       umma_instr_uop_b_ack_cnt_inc_mask;

input                               umma_instr_cmask_valid;
input [",$cmask_data_bit_width-1,":0]                       umma_instr_cmask;

input                               peer_remote_b_data_valid;
input                               ppu2peer_remote_b_credit_cnt_inc;

//from center b buffer
input                               umma_b_data_normal_ack_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_b_data_normal_ack_paddr;
input [",$entry_id_bit_width-1,":0]                         umma_b_data_normal_ack_entry_id;
input                               umma_b_data_shift_ack_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_b_data_shift_ack_paddr;
input [",$entry_id_bit_width-1,":0]                         umma_b_data_shift_ack_entry_id;

input                               l1lstx_data_valid;
input [",$entry_id_bit_width-1,":0]                         l1lstx_data_entry_id;
input                               l1lstx_data_last;

input [4:0]                         umma_inflight_cnt;//inst fifo has how many umma inst
input                               umma_read_entry_empty;//inst read three entry all empty

//to read ctrl
output                              umma_instr_entry_0_clear;
output                              umma_instr_entry_1_clear;
output                              umma_instr_entry_2_clear;

output                              umma_instr_uop_cmask_entry_ready;
";

foreach my $qppu (0..3){
print "
output                              umma_qppu_${qppu}_uop_done;
output                              umma_qppu_${qppu}_uop_is_last;
output                              umma_qppu_${qppu}_uop_wg_cnt;
";
}

foreach my $quadrant (0..3){
print "
output                              ref_cnt_q${quadrant}_dec_valid;
output [",$local_b_buffer_addr_bit_width-1,":0]                        ref_cnt_q${quadrant}_dec_addr;";
}

foreach my $quadrant (0..3){
print "
output                              ref_cnt_q${quadrant}_clear_valid;";
}

foreach my $addr (0..7){
foreach my $quadrant (0..3){
print "
output [",$local_b_buffer_addr_bit_width-1,":0]                        ref_cnt_q${quadrant}_clear_addr_shift_${addr};";
}
}

print "
output [7:0]                        ref_cnt_clear_lane_mask;

output                              umma_instr_uop_entry_ready;
output                              umma_uop_sfb_clear_valid;
output [",4*$sfb_set_number-1,":0]                       umma_uop_sfb_clear_mask;

//to center buffer
output                              uop_read_local_b_buffer_valid;
output                              uop_read_local_b_buffer_last;
output [",$d_mode_bit_width-1,":0]                        uop_read_local_b_buffer_d_mode;
output                              uop_read_local_b_buffer_is_dummy;
output [3:0]                        uop_read_local_b_buffer_qppu_mask;
output [2:0]                        uop_read_local_b_buffer_mask_shift_bit;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q0_paddr_0;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q1_paddr_0;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q2_paddr_0;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q3_paddr_0;

output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q0_paddr_1;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q1_paddr_1;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q2_paddr_1;
output [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q3_paddr_1;
`ifdef VIVANTE_DV_DEBUG
output [",$pc_width-1,":0]                       uop_read_local_b_buffer_PC_plus_one;
`endif

output                              uop_read_remote_b_buffer_valid;
output                              uop_read_remote_b_buffer_last;
output [",$d_mode_bit_width-1,":0]                        uop_read_remote_b_buffer_d_mode;
output                              uop_read_remote_b_buffer_is_dummy;
output [3:0]                        uop_read_remote_b_buffer_qppu_mask;
`ifdef VIVANTE_DV_DEBUG
output [",$pc_width-1,":0]                       uop_read_remote_b_buffer_PC_plus_one;
`endif

output                              ppu2qppu_0_req_uop_is_local;
output                              ppu2qppu_1_req_uop_is_local;
output                              ppu2qppu_2_req_uop_is_local;
output                              ppu2qppu_3_req_uop_is_local;

output                              uop_issue_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
output [",$pc_width-1,":0]                       umma_qppu_0_uop_PC_plus_one;
output [",$pc_width-1,":0]                       umma_qppu_1_uop_PC_plus_one;
output [",$pc_width-1,":0]                       umma_qppu_2_uop_PC_plus_one;
output [",$pc_width-1,":0]                       umma_qppu_3_uop_PC_plus_one;
`endif

//debug register
output                              umma_instr_uop_local_waiting_fifo_full;
output                              umma_instr_uop_local_waiting_fifo_empty;
output                              umma_instr_uop_remote_waiting_fifo_full;
output                              umma_instr_uop_remote_waiting_fifo_empty;
output                              uop_instr_0_local_fifo_empty;
output                              uop_instr_1_local_fifo_empty;
output                              uop_instr_0_remote_fifo_empty;
output                              uop_instr_1_remote_fifo_empty;
output                              uop_instr_0_local_idle;
output                              uop_instr_0_remote_idle;
output                              uop_instr_1_local_idle;
output                              uop_instr_1_remote_idle;

output                              uop_instr_0_local_grant;
output                              uop_instr_1_local_grant;
output                              uop_instr_0_remote_grant;
output                              uop_instr_1_remote_grant;

output [7:0]                        instr_0_sfb_rd_ready_vector;
output [7:0]                        instr_1_sfb_rd_ready_vector;

output                              uop_instr_0_local_is_last;
output                              uop_instr_0_local_valid;
output [1:0]                        uop_instr_0_local_state;
output                              uop_instr_0_remote_is_last;
output                              uop_instr_0_remote_valid;
output [1:0]                        uop_instr_0_remote_state;
output                              uop_instr_1_local_is_last;
output                              uop_instr_1_local_valid;
output [1:0]                        uop_instr_1_local_state;
output                              uop_instr_1_remote_is_last;
output                              uop_instr_1_remote_valid;
output [1:0]                        uop_instr_1_remote_state;

output                              remote_b_buffer_data_cnt_is_zero;

//probe count
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcimma_src_int8_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcimma_src_int8_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcimma_src_int8_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_on_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_off_inc_temp;
output [7:0]                        ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_on_inc_temp;
//hang diagnosis: PI FSM stage, uop expansion beat, and arbiter phase
output                              pi_warm_up_state_dbg;
output                              pi_fill_dummy_state_dbg;
output                              pi_active_state_dbg;
output                              pi_ramp_down_wait_state_dbg;
output                              pi_ramp_down_state_dbg;
output                              pi_idle_state_dbg;
output                              pi_ramp_up_state_dbg;
output [1:0]                        normal_uop_0_local_issue_cnt_dbg;
output [1:0]                        normal_uop_0_remote_issue_cnt_dbg;
output [1:0]                        normal_uop_1_local_issue_cnt_dbg;
output [1:0]                        normal_uop_1_remote_issue_cnt_dbg;
output [1:0]                        dummy_uop_0_local_issue_cnt_dbg;
output [1:0]                        dummy_uop_0_remote_issue_cnt_dbg;
output [1:0]                        dummy_uop_1_local_issue_cnt_dbg;
output [1:0]                        dummy_uop_1_remote_issue_cnt_dbg;
output [1:0]                        uop_arbiter_issue_cnt_dbg;
output [1:0]                        uop_instr_0_last_cnt_dbg;
output [1:0]                        uop_instr_1_last_cnt_dbg;
output                              d0_uop_only_dummy_state_dbg;
";


print "
function [$local_b_buffer_addr_bit_width-1:0] b_buffer_paddr;
  input [$local_b_buffer_addr_bit_width-1:0] b_buffer_base_vaddr; //sub buffer base addr
  input [$local_b_buffer_addr_bit_width-1:0] b_buffer_offset; //which lane
  input [$local_b_buffer_addr_bit_width:0] b_buffer_max_vaddr;
  input [2:0] b_sub_buf_num;
  input [1:0] b_sub_buf_id;
  input [1:0] b_quadrant_id;
  input [2:0] b_quadrant_size_shift_bit;
  input [2:0] b_sub_buf_size_shift_bit;
  reg [$local_b_buffer_addr_bit_width:0] b_buffer_q0_vaddr_orig;
  reg [$local_b_buffer_addr_bit_width:0] b_buffer_q0_vaddr_adj;
  reg b_buffer_q0_vaddr_overflow;
  reg [$local_b_buffer_addr_bit_width-1:0] b_buffer_q0_vaddr;
  reg [$local_b_buffer_addr_bit_width-1:0] b_buffer_q0_vaddr_stride;
  begin
    b_buffer_q0_vaddr_orig = b_buffer_base_vaddr + b_buffer_offset;
    b_buffer_q0_vaddr_overflow = b_buffer_q0_vaddr_orig >= b_buffer_max_vaddr;
    b_buffer_q0_vaddr_adj = b_buffer_q0_vaddr_overflow ? (b_buffer_q0_vaddr_orig - b_buffer_max_vaddr) : b_buffer_q0_vaddr_orig;
    b_buffer_q0_vaddr = b_buffer_q0_vaddr_adj[$local_b_buffer_addr_bit_width-1:0];
    b_buffer_q0_vaddr_stride = (b_sub_buf_num == 3'd1) ? (b_buffer_q0_vaddr >> b_sub_buf_size_shift_bit) ://*0
                               (b_sub_buf_num == 3'd2) ? ({{b_buffer_q0_vaddr >> b_sub_buf_size_shift_bit}, 4'b0}) //*16
                                                       : ({{b_buffer_q0_vaddr >> b_sub_buf_size_shift_bit}, 4'b0} + {{b_buffer_q0_vaddr >> b_sub_buf_size_shift_bit}, 3'b0});//*24
    b_buffer_paddr = b_buffer_q0_vaddr + b_buffer_q0_vaddr_stride[",$local_b_buffer_addr_bit_width-1,":0] + (b_quadrant_id << b_quadrant_size_shift_bit) + (b_sub_buf_id << b_sub_buf_size_shift_bit);
  end
endfunction
";

print "
wire clk_gated;
wire wakeup = umma_instr_uop_valid | umma_b_data_normal_ack_valid | umma_b_data_shift_ack_valid | peer_remote_b_data_valid | umma_instr_cmask_valid |
              qppu2ppu_0_req_umma_sfb_rd_done | qppu2ppu_1_req_umma_sfb_rd_done | qppu2ppu_2_req_umma_sfb_rd_done | qppu2ppu_3_req_umma_sfb_rd_done |
              pwd2ppu_ramp_up_grant | pwd2ppu_ramp_down_grant |
              l1lstx_data_valid | (!umma_read_entry_empty) | (|umma_inflight_cnt) | ppu2peer_remote_b_credit_cnt_inc;
wire submodule_active_n = (!uop_issue_ctrl_idle);
gc_clock_gating_fastwakeup u_uop_issue_ctrl_clk_gating(
   // Outputs
   .clk_gated (clk_gated),
   // Inputs
   .clk (clk), 
   .reset_ (reset_), 
   .testMode (testMode), 
   .wakeup (wakeup), 
   .submodule_active_n (submodule_active_n),
   .pmReg_DisableModuleClockGatingThisModule (pmReg_DisableModuleClockGating_uop_issue)
   );
";

print "
/*AUTOWIRE*/
";

print "
wire                               umma_instr_uop_local_waiting_fifo_full;
wire                               umma_instr_uop_local_waiting_fifo_empty;
wire                               umma_instr_uop_remote_waiting_fifo_full;
wire                               umma_instr_uop_remote_waiting_fifo_empty;
wire [1:0]                         umma_instr_uop_local_simple_age;
wire [1:0]                         umma_instr_uop_remote_simple_age;
wire [6:0]                         remote_b_buffer_data_cnt;
wire [9:0]                         local_b_buffer_data_cnt;

wire [",$sfb_set_number-1,":0]                         umma_instr_entry_0_clear_sfb_vector;
wire [",$sfb_set_number-1,":0]                         umma_instr_entry_1_clear_sfb_vector;
wire [",$sfb_set_number-1,":0]                         umma_instr_entry_2_clear_sfb_vector;
wire                               ack_vector_clear_valid;
wire [",$entry_id_bit_width-1,":0]                         ack_vector_clear_entry_id;

wire                               pi_warm_up_state;
wire                               pi_fill_dummy_state;
wire                               pi_active_state;
wire                               pi_ramp_down_wait_state;
wire                               pi_ramp_down_state;
wire                               pi_idle_state;
wire                               pi_ramp_up_state;
//hang diagnosis taps, one to one with the internal state so the debug view shows the
//same value the issue logic acts on
assign pi_warm_up_state_dbg          = pi_warm_up_state;
assign pi_fill_dummy_state_dbg       = pi_fill_dummy_state;
assign pi_active_state_dbg           = pi_active_state;
assign pi_ramp_down_wait_state_dbg   = pi_ramp_down_wait_state;
assign pi_ramp_down_state_dbg        = pi_ramp_down_state;
assign pi_idle_state_dbg             = pi_idle_state;
assign pi_ramp_up_state_dbg          = pi_ramp_up_state;
wire                               pi_ctrl_idle;

//dummy group early-truncate control, declared up front because the beat counters
//that consume it are generated before the arbiter section that produces the grants
wire                               d0_dummy_preempt_en;
wire                               d1_dummy_preempt_en;
wire                               d0_uop_only_dummy_state;
wire                               real_uop_issue_ready;
wire                               d1_real_uop_issue_ready;
wire                               d0_dummy_preempt;
";

foreach my $entry (0..2) {
foreach my $set (0..3) {
foreach my $qppu (0..3) {
print "
wire                               qppu_${qppu}_uop_instr_entry_${entry}_sfb_set_${set}_last;";
}
}
print "\n";
}

foreach my $instr (0..1){
print "
`ifdef VIVANTE_DV_DEBUG
wire [",$umma_instr_info_bit_width+$pc_width+1-1,":0]                       d0_instr_${instr}_info;
wire                               d0_instr_${instr}_a_reuse_hit;
`else
wire [",$umma_instr_info_bit_width-1,":0]                       d0_instr_${instr}_info;
`endif
wire [",$cmask_data_bit_width-1,":0]                       d0_instr_${instr}_cmask;
wire [",$entry_id_bit_width-1,":0]                         d0_instr_${instr}_entry_id;
wire [1:0]                         d0_instr_${instr}_simple_age;
wire                               d0_instr_${instr}_a_set_id;
wire                               d0_instr_${instr}_meta_set_id;
wire                               d0_instr_${instr}_sfa_set_id;
wire                               d0_instr_${instr}_sfb_local_start_column_id;
wire                               d0_instr_${instr}_sfb_remote_start_column_id;
wire [",$local_b_buffer_addr_bit_width-1,":0]                         d0_instr_${instr}_b_buffer_base_addr;
wire                               d0_instr_${instr}_b_reuse_hit;
wire [",$sfb_set_number-1,":0]                         d0_instr_${instr}_sfb_rd_ready_vector;
";
}


foreach my $instr (0..1){
foreach my $client (qw(local remote)){
print "
wire                               d0_uop_instr_${instr}_${client}_is_last;
wire                               d0_uop_instr_${instr}_${client}_is_dummy;
wire                               d0_uop_instr_${instr}_${client}_fifo_pop;
wire                               d0_normal_uop_instr_${instr}_${client}_fifo_pop;
wire                               d0_dummy_uop_instr_${instr}_${client}_fifo_pop;
wire                               d1_uop_instr_${instr}_${client}_fifo_pop;
wire                               d1_uop_instr_${instr}_${client}_issue_en;
wire [1:0]                         d1_uop_instr_${instr}_${client}_issue_cnt;
wire                               d1_uop_instr_${instr}_${client}_is_last;
wire                               d1_uop_instr_${instr}_${client}_is_dummy;
wire                               uop_instr_${instr}_${client}_idle;
wire                               uop_instr_${instr}_${client}_split_fifo_pop;
wire                               uop_instr_${instr}_${client}_last_flop;
wire                               umma_instr_${instr}_${client}_clear;
";
}
print "
wire                               uop_instr_${instr}_fifo_empty;
wire [2:0]                         uop_instr_wb_vector_valid_${instr};
wire [3*$mb_addr_bit_width-1:0]                    uop_instr_wb_d_mb_addr_vector_${instr};//0: for qppu0/1, 1: for qppu2/3
wire [3-1:0]                       uop_instr_wb_is_half_vector_${instr};
wire                               d1_uop_instr_${instr}_is_last;
wire                               umma_instr_${instr}_clear;
wire [",$entry_id_bit_width-1,":0]                         umma_instr_${instr}_clear_entry_id;
wire                               umma_clear_instr_${instr}_dec_valid;
";
}

foreach my $qppu (0..3){
print "
wire                               ppu2qppu_${qppu}_uop_valid_e4;
ppu2qppu_req_uop_t                 ppu2qppu_${qppu}_uop_info_e4;
wire                               ppu2qppu_${qppu}_req_uop_is_local_e4;
wire                               ppu2qppu_${qppu}_req_uop_is_dummy_e4 = ppu2qppu_${qppu}_uop_info_e4.is_dummy;
";
}

foreach my $qppu (0..3){
foreach my $stage (reverse 1..4){
print "
ppu2qppu_req_uop_t ppu2qppu_${qppu}_uop_info_e",${stage}-1,";";
}
}


print "

//distribute instr cmask to 2 uop split
wire uop_cmask_round_robin_flag;
wire uop_cmask_round_robin_flag_nxt = ~uop_cmask_round_robin_flag;

gc_dren_reg #(1, {1'd0})
uop_cmask_round_robin_flag_reg(
    .out (uop_cmask_round_robin_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_cmask_valid), 
    .in  (uop_cmask_round_robin_flag_nxt)
);
";

foreach my $instr (0..1){
print "
wire d0_uop_instr_${instr}_cmask_valid;
wire d0_uop_instr_${instr}_cmask_valid_clr = umma_instr_${instr}_clear;";
if ($instr eq '0') {
print "
wire d0_uop_instr_${instr}_cmask_valid_set = (umma_instr_cmask_valid & (!uop_cmask_round_robin_flag));";
}else{
print "
wire d0_uop_instr_${instr}_cmask_valid_set = (umma_instr_cmask_valid & uop_cmask_round_robin_flag);";
}
print "
wire d0_uop_instr_${instr}_cmask_valid_nxt = d0_uop_instr_${instr}_cmask_valid_clr ? 1'b0 : d0_uop_instr_${instr}_cmask_valid_set ? 1'b1 : d0_uop_instr_${instr}_cmask_valid;
wire d0_uop_instr_${instr}_cmask_valid_reg_en = d0_uop_instr_${instr}_cmask_valid_clr | d0_uop_instr_${instr}_cmask_valid_set;
gc_dren_reg #(1, {1'd0})
d0_uop_instr_${instr}_cmask_valid_reg(
    .out (d0_uop_instr_${instr}_cmask_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_uop_instr_${instr}_cmask_valid_reg_en), 
    .in  (d0_uop_instr_${instr}_cmask_valid_nxt)
);

wire d0_instr_${instr}_cmask_reg_en = d0_uop_instr_${instr}_cmask_valid_set;
gc_den_reg #($cmask_data_bit_width)
d0_instr_${instr}_cmask_reg(
    .out (d0_instr_${instr}_cmask), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_instr_${instr}_cmask_reg_en),
    .in  (umma_instr_cmask)
);
";
}

print "
assign umma_instr_uop_cmask_entry_ready = ((!d0_uop_instr_0_cmask_valid) & (!d0_uop_instr_1_cmask_valid)) |
                                          (d0_uop_instr_0_cmask_valid & (!d0_uop_instr_1_cmask_valid) & uop_cmask_round_robin_flag) |
                                          ((!d0_uop_instr_0_cmask_valid) & d0_uop_instr_1_cmask_valid & (!uop_cmask_round_robin_flag));
";

print "
//distribute instr to 2 uop split
wire uop_instr_round_robin_flag;
wire uop_instr_round_robin_flag_nxt = ~uop_instr_round_robin_flag;

gc_dren_reg #(1, {1'd0})
uop_instr_round_robin_flag_reg(
    .out (uop_instr_round_robin_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_uop_valid), 
    .in  (uop_instr_round_robin_flag_nxt)
);

wire umma_instr_uop_is_2wg = umma_instr_uop_info[$wg_cnt_msb:$wg_cnt_lsb];
wire [1:0] uop_split_idle_vector;
assign uop_split_idle_vector[0] = uop_instr_0_local_fifo_empty & uop_instr_0_remote_fifo_empty & (!uop_instr_round_robin_flag);
assign uop_split_idle_vector[1] = uop_instr_1_local_fifo_empty & uop_instr_1_remote_fifo_empty & uop_instr_round_robin_flag;

wire uop_split_0_local_valid = uop_split_idle_vector[0] & umma_instr_uop_valid;//all d-mode will use local
wire uop_split_1_local_valid = (!uop_split_idle_vector[0]) & uop_split_idle_vector[1] & umma_instr_uop_valid;

wire uop_split_0_remote_valid = uop_split_idle_vector[0] & umma_instr_uop_valid & umma_instr_uop_is_2wg;
wire uop_split_1_remote_valid = (!uop_split_idle_vector[0]) & uop_split_idle_vector[1] & umma_instr_uop_valid & umma_instr_uop_is_2wg;
";

print "
//keep instr info in reg, this info will not change during uop split";

foreach my $instr (0..1){
print "
wire umma_instr_${instr}_valid;
wire umma_instr_${instr}_valid_nxt = uop_split_${instr}_local_valid ? 1'b1 : (umma_instr_${instr}_clear ? 1'b0 : umma_instr_${instr}_valid);
wire umma_instr_${instr}_valid_reg_en = uop_split_${instr}_local_valid | umma_instr_${instr}_clear;
gc_dren_reg #(1, {1'd0})
umma_instr_${instr}_valid_reg(
    .out (umma_instr_${instr}_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_${instr}_valid_reg_en), 
    .in  (umma_instr_${instr}_valid_nxt)
);

wire d0_uop_split_${instr}_local_valid;
gc_dren_reg #(1, {1'd0})
d0_uop_split_${instr}_local_valid_reg(
    .out (d0_uop_split_${instr}_local_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{uop_split_${instr}_local_valid,d0_uop_split_${instr}_local_valid}), 
    .in  (uop_split_${instr}_local_valid)
);

wire d0_uop_split_${instr}_remote_valid;
gc_dren_reg #(1, {1'd0})
d0_uop_split_${instr}_remote_valid_reg(
    .out (d0_uop_split_${instr}_remote_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{uop_split_${instr}_remote_valid,d0_uop_split_${instr}_remote_valid}), 
    .in  (uop_split_${instr}_remote_valid)
);

`ifdef VIVANTE_DV_DEBUG
gc_den_reg #(",$umma_instr_info_bit_width+$pc_width+1+$entry_id_bit_width+2+1+3+2+$local_b_buffer_addr_bit_width+1,")
`else
gc_den_reg #(",$umma_instr_info_bit_width+$entry_id_bit_width+2+3+2+$local_b_buffer_addr_bit_width+1,")
`endif
d0_instr_${instr}_uop_bundle_reg(
    .out ({d0_instr_${instr}_info,
           d0_instr_${instr}_entry_id,
           d0_instr_${instr}_simple_age,
           d0_instr_${instr}_a_set_id,
`ifdef VIVANTE_DV_DEBUG
           d0_instr_${instr}_a_reuse_hit,
`endif
           d0_instr_${instr}_meta_set_id,
           d0_instr_${instr}_sfa_set_id,
           d0_instr_${instr}_sfb_local_start_column_id,
           d0_instr_${instr}_sfb_remote_start_column_id,
           d0_instr_${instr}_b_buffer_base_addr,
           d0_instr_${instr}_b_reuse_hit}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_split_${instr}_local_valid),
    .in  ({umma_instr_uop_info,
           umma_instr_uop_entry_id,
           umma_instr_uop_simple_age,
           umma_instr_uop_a_set_id,
`ifdef VIVANTE_DV_DEBUG
           umma_instr_uop_a_reuse_hit,
`endif
           umma_instr_uop_meta_set_id,
           umma_instr_uop_sfa_set_id,
           umma_instr_uop_sfb_local_start_column_id,
           umma_instr_uop_sfb_remote_start_column_id,
           umma_instr_uop_b_buffer_base_addr,
           umma_instr_uop_b_reuse_hit})
);

wire [$instr_age_bit_width-1:0] d0_instr_${instr}_age = d0_instr_${instr}_info[$instr_age_msb:$instr_age_lsb];
wire         d0_instr_${instr}_wg_cnt = d0_instr_${instr}_info[$wg_cnt_msb:$wg_cnt_lsb];
wire [$d_mode_bit_width-1:0] d0_instr_${instr}_d_mode = d0_instr_${instr}_info[$d_mode_msb:$d_mode_lsb];
wire [$b_sub_buf_num_bit_width-1:0] d0_instr_${instr}_b_sub_buf_num = d0_instr_${instr}_info[$b_sub_buf_num_msb:$b_sub_buf_num_lsb];
wire [$kind_bit_width-1:0] d0_instr_${instr}_kind = d0_instr_${instr}_info[$kind_msb:$kind_lsb];
wire [$b_buf_sel_bit_width-1:0] d0_instr_${instr}_p_buf_sel = d0_instr_${instr}_info[$p_buf_sel_msb:$p_buf_sel_lsb];
wire [$b_buf_sel_bit_width-1:0] d0_instr_${instr}_v_buf_sel = d0_instr_${instr}_info[$v_buf_sel_msb:$v_buf_sel_lsb];
wire [$dscale_bit_width-1:0] d0_instr_${instr}_dscale = d0_instr_${instr}_info[$dscale_msb:$dscale_lsb];
wire         d0_instr_${instr}_acc = d0_instr_${instr}_info[$acc_msb:$acc_lsb];
wire         d0_instr_${instr}_aloc = d0_instr_${instr}_info[$aloc_msb:$aloc_lsb];
wire         d0_instr_${instr}_ws = d0_instr_${instr}_info[$ws_msb:$ws_lsb];
wire [$bs_bit_width-1:0] d0_instr_${instr}_bs = d0_instr_${instr}_info[$bs_msb:$bs_lsb];
wire         d0_instr_${instr}_sparse = d0_instr_${instr}_info[$sp_msb:$sp_lsb];
wire         d0_instr_${instr}_a_keep = d0_instr_${instr}_info[$a_keep_msb:$a_keep_lsb];
wire         d0_instr_${instr}_a_reuse = d0_instr_${instr}_info[$a_reuse_msb:$a_reuse_lsb];
wire         d0_instr_${instr}_b_keep = d0_instr_${instr}_info[$b_keep_msb:$b_keep_lsb];
wire         d0_instr_${instr}_b_reuse = d0_instr_${instr}_info[$b_reuse_msb:$b_reuse_lsb];
wire [$mb_addr_bit_width-1:0] d0_instr_${instr}_a_mb_addr = d0_instr_${instr}_info[$a_mb_addr_msb:$a_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d0_instr_${instr}_meta_mb_addr = d0_instr_${instr}_info[$meta_mb_addr_msb:$meta_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d0_instr_${instr}_sfa_mb_addr = d0_instr_${instr}_info[$sfa_mb_addr_msb:$sfa_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d0_instr_${instr}_sfb_mb_addr = d0_instr_${instr}_info[$sfb_mb_addr_msb:$sfb_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d0_instr_${instr}_d_mb_address = d0_instr_${instr}_info[$d_mb_addr_msb:$d_mb_addr_lsb];
wire [$sp_sel_bit_width-1:0] d0_instr_${instr}_sp_sel = d0_instr_${instr}_info[$sp_sel_msb:$sp_sel_lsb];
wire         d0_instr_${instr}_int_clamp = d0_instr_${instr}_info[$int_clamp_msb:$int_clamp_lsb];
wire [$d_type_bit_width-1:0] d0_instr_${instr}_d_type = d0_instr_${instr}_info[$d_type_msb:$d_type_lsb];
wire [$sfb_id_bit_width-1:0] d0_instr_${instr}_sfb_id = d0_instr_${instr}_info[$sfb_id_msb:$sfb_id_lsb];
wire [$a_type_bit_width-1:0] d0_instr_${instr}_a_type = d0_instr_${instr}_info[$a_type_msb:$a_type_lsb];
wire [$b_type_bit_width-1:0] d0_instr_${instr}_b_type = d0_instr_${instr}_info[$b_type_msb:$b_type_lsb];
wire         d0_instr_${instr}_a_neg = d0_instr_${instr}_info[$a_neg_msb:$a_neg_lsb];
wire         d0_instr_${instr}_b_neg = d0_instr_${instr}_info[$b_neg_msb:$b_neg_lsb];
wire         d0_instr_${instr}_a_trans_en = d0_instr_${instr}_info[$a_trans_msb:$a_trans_lsb];
wire         d0_instr_${instr}_b_trans_en = d0_instr_${instr}_info[$b_trans_msb:$b_trans_lsb];
wire [$n_size_bit_width-1:0] d0_instr_${instr}_n_size = d0_instr_${instr}_info[$n_size_msb:$n_size_lsb];
wire         d0_instr_${instr}_bs_type = d0_instr_${instr}_info[$bs_type_msb:$bs_type_lsb];
wire [$m_size_bit_width-1:0] d0_instr_${instr}_m_size = d0_instr_${instr}_info[$m_size_msb:$m_size_lsb];
wire [$sfa_id_bit_width-1:0] d0_instr_${instr}_sfa_id = d0_instr_${instr}_info[$sfa_id_msb:$sfa_id_lsb];
wire [$max_shift_bit_width-1:0] d0_instr_${instr}_max_shift = d0_instr_${instr}_info[$max_shift_msb:$max_shift_lsb];
wire [$mask_data_bit_width-1:0] d0_instr_${instr}_rmask = d0_instr_${instr}_info[$rmask_msb:$rmask_lsb];
wire [$cmask_desc_bit_width-1:0] d0_instr_${instr}_cmask_desc = d0_instr_${instr}_info[$cmask_desc_msb:$cmask_desc_lsb];
wire         d0_instr_${instr}_mask_en = d0_instr_${instr}_info[$mask_en_msb:$mask_en_lsb];
wire         d0_instr_${instr}_cmask_enable = d0_instr_${instr}_mask_en & d0_instr_${instr}_ws;
wire         d0_instr_${instr}_rmask_enable = d0_instr_${instr}_mask_en & (!d0_instr_${instr}_ws);
wire [$column_shift_bit_width-1:0] d0_instr_${instr}_column_shift = d0_instr_${instr}_cmask_enable ? d0_instr_${instr}_cmask_desc[61:56] : 6'd0;//only ws=1 will column shift
wire [$qppu_id_bit_width-1:0] d0_instr_${instr}_qppu_id = d0_instr_${instr}_info[$qppu_id_msb:$qppu_id_lsb];
wire [$group_number_bit_width-1:0] d0_instr_${instr}_group_number = d0_instr_${instr}_info[$group_number_msb:$group_number_lsb];
wire [$group_id_bit_width-1:0] d0_instr_${instr}_group_id = {d0_instr_${instr}_qppu_id,d0_instr_${instr}_group_number};
wire d0_instr_${instr}_ppu_id = d0_instr_${instr}_info[$ppu_id_msb:$ppu_id_lsb];
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d0_instr_${instr}_PC_plus_one = d0_instr_${instr}_info[$umma_instr_info_bit_width+$pc_width-1:$umma_instr_info_bit_width];
`endif

wire d0_instr_${instr}_local_is_top = (d0_instr_${instr}_simple_age == umma_instr_uop_local_simple_age);
wire d0_instr_${instr}_remote_is_top = (d0_instr_${instr}_simple_age == umma_instr_uop_remote_simple_age);
";
}


print "
//uop issue waiting fifo to keep 2WG inst order
wire umma_instr_uop_local_waiting_fifo_push = umma_instr_uop_valid & (!umma_instr_uop_local_waiting_fifo_full);
wire umma_instr_uop_local_waiting_fifo_pop = (umma_instr_0_local_clear & d0_instr_0_local_is_top & (!umma_instr_uop_local_waiting_fifo_empty))|
                                             (umma_instr_1_local_clear & d0_instr_1_local_is_top & (!umma_instr_uop_local_waiting_fifo_empty));

AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(2))
umma_instr_uop_local_waiting_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_instr_uop_local_waiting_fifo_push),
            .inData  (umma_instr_uop_simple_age),
            .pop     (umma_instr_uop_local_waiting_fifo_pop),
            .outData (umma_instr_uop_local_simple_age),
            .full    (umma_instr_uop_local_waiting_fifo_full),
            .empty   (umma_instr_uop_local_waiting_fifo_empty),
            .halfFull(),
            .idle    ());

wire umma_instr_uop_remote_waiting_fifo_push = umma_instr_uop_valid & umma_instr_uop_is_2wg & (!umma_instr_uop_remote_waiting_fifo_full);
wire umma_instr_uop_remote_waiting_fifo_pop = (umma_instr_0_remote_clear & d0_instr_0_remote_is_top & d0_instr_0_wg_cnt & (!umma_instr_uop_remote_waiting_fifo_empty))|
                                              (umma_instr_1_remote_clear & d0_instr_1_remote_is_top & d0_instr_1_wg_cnt & (!umma_instr_uop_remote_waiting_fifo_empty));

AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(2))
umma_instr_uop_remote_waiting_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_instr_uop_remote_waiting_fifo_push),
            .inData  (umma_instr_uop_simple_age),
            .pop     (umma_instr_uop_remote_waiting_fifo_pop),
            .outData (umma_instr_uop_remote_simple_age),
            .full    (umma_instr_uop_remote_waiting_fifo_full),
            .empty   (umma_instr_uop_remote_waiting_fifo_empty),
            .halfFull(),
            .idle    ());
";

foreach my $instr (0..1){
print "
wire uop_instr_${instr}_local_valid;
wire [",1+$n_size_bit_width+1+$n_size_bit_width-1,":0] uop_instr_${instr}_local_output_info;
assign uop_instr_${instr}_local_split_fifo_pop = (d1_uop_instr_${instr}_local_fifo_pop & (~d1_uop_instr_${instr}_local_is_dummy));

/*gc_ppu_mma_uop_split_ctrl AUTO_TEMPLATE(
   // Outputs
   .uop_instr_valid (uop_instr_${instr}_local_valid),
   .uop_instr_output_info (uop_instr_${instr}_local_output_info),
   .uop_instr_split_idle (uop_instr_${instr}_local_idle),
   .uop_instr_fifo_empty (uop_instr_${instr}_local_fifo_empty),
   .uop_instr_split_state (uop_instr_${instr}_local_state),
   // Inputs
   .clk (clk_gated),
   .d0_instr_valid (d0_uop_split_${instr}_local_valid), 
   .d0_instr_d_mode (d0_instr_${instr}_d_mode), 
   .d0_instr_n_size (d0_instr_${instr}_n_size), 
   .d0_instr_ws (d0_instr_${instr}_ws),
   .d0_instr_max_shift (d0_instr_${instr}_max_shift),
   .d0_instr_column_shift (d0_instr_${instr}_column_shift),
   .uop_instr_fifo_pop (uop_instr_${instr}_local_split_fifo_pop),
);*/
gc_ppu_mma_uop_split_ctrl u_uop_split_local_ctrl_${instr}(/*AUTOINST*/

   );  

wire [",$n_size_bit_width-1,":0] uop_instr_${instr}_local_uop_num = uop_instr_${instr}_local_output_info[",$n_size_bit_width-1,":0];
wire [",$n_size_bit_width,":0] uop_instr_${instr}_local_vaddr_offset = uop_instr_${instr}_local_output_info[",$n_size_bit_width+$n_size_bit_width+1-1,":$n_size_bit_width];
wire uop_instr_${instr}_local_is_last = uop_instr_${instr}_local_output_info[",$n_size_bit_width+$n_size_bit_width+1,"];

wire uop_instr_${instr}_remote_valid;
wire [",1+$n_size_bit_width+1+$n_size_bit_width-1,":0] uop_instr_${instr}_remote_output_info;
assign uop_instr_${instr}_remote_split_fifo_pop = (d1_uop_instr_${instr}_remote_fifo_pop & (~d1_uop_instr_${instr}_remote_is_dummy));

/*gc_ppu_mma_uop_split_ctrl AUTO_TEMPLATE(
   // Outputs
   .uop_instr_valid (uop_instr_${instr}_remote_valid),
   .uop_instr_output_info (uop_instr_${instr}_remote_output_info),
   .uop_instr_split_idle (uop_instr_${instr}_remote_idle),
   .uop_instr_fifo_empty (uop_instr_${instr}_remote_fifo_empty),
   .uop_instr_split_state (uop_instr_${instr}_remote_state),
   // Inputs
   .clk (clk_gated),
   .d0_instr_valid (d0_uop_split_${instr}_remote_valid), 
   .d0_instr_d_mode (d0_instr_${instr}_d_mode), 
   .d0_instr_n_size (d0_instr_${instr}_n_size), 
   .d0_instr_ws (d0_instr_${instr}_ws),
   .d0_instr_max_shift (d0_instr_${instr}_max_shift),
   .d0_instr_column_shift (d0_instr_${instr}_column_shift),
   .uop_instr_fifo_pop (uop_instr_${instr}_remote_split_fifo_pop),
);*/
gc_ppu_mma_uop_split_ctrl u_uop_split_remote_ctrl_${instr}(/*AUTOINST*/

   );

wire [",$n_size_bit_width-1,":0] uop_instr_${instr}_remote_uop_num = uop_instr_${instr}_remote_output_info[",$n_size_bit_width-1,":0];
wire uop_instr_${instr}_remote_is_last = uop_instr_${instr}_remote_output_info[",$n_size_bit_width+$n_size_bit_width+1,"];
";
}

print "
assign uop_instr_0_fifo_empty = uop_instr_0_local_fifo_empty & uop_instr_0_remote_fifo_empty;
assign uop_instr_1_fifo_empty = uop_instr_1_local_fifo_empty & uop_instr_1_remote_fifo_empty;
wire uop_fifo_empty = uop_instr_0_fifo_empty & uop_instr_1_fifo_empty;
assign umma_instr_uop_entry_ready = (((!uop_instr_round_robin_flag) & uop_instr_0_fifo_empty) | (uop_instr_round_robin_flag & uop_instr_1_fifo_empty)) & (!umma_instr_uop_local_waiting_fifo_full) & (!umma_instr_uop_remote_waiting_fifo_full);
";

foreach my $client (qw(local remote)){
foreach my $instr (0..1){
print "
//instr ${instr} ${client} issue cnt
wire [1:0] normal_uop_instr_${instr}_${client}_issue_cnt;
assign normal_uop_${instr}_${client}_issue_cnt_dbg = normal_uop_instr_${instr}_${client}_issue_cnt;

wire normal_uop_instr_${instr}_${client}_wait_flag;
wire normal_uop_instr_${instr}_${client}_wait_flag_nxt = (d0_normal_uop_instr_${instr}_${client}_fifo_pop) ? 1'b1 : 
                                              (normal_uop_instr_${instr}_${client}_issue_cnt == 2'd3) ? 1'b0 : normal_uop_instr_${instr}_${client}_wait_flag;
wire normal_uop_instr_${instr}_${client}_wait_flag_reg_en = d0_normal_uop_instr_${instr}_${client}_fifo_pop | (normal_uop_instr_${instr}_${client}_issue_cnt == 2'd3);

gc_dren_reg #(1, {1'd0})
normal_uop_instr_${instr}_${client}_wait_flag_reg(
    .out (normal_uop_instr_${instr}_${client}_wait_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (normal_uop_instr_${instr}_${client}_wait_flag_reg_en),
    .in  (normal_uop_instr_${instr}_${client}_wait_flag_nxt)
);

wire [1:0] normal_uop_instr_${instr}_${client}_issue_cnt_nxt = (normal_uop_instr_${instr}_${client}_issue_cnt + 2'd1);
wire normal_uop_instr_${instr}_${client}_issue_cnt_reg_en = d0_normal_uop_instr_${instr}_${client}_fifo_pop | normal_uop_instr_${instr}_${client}_wait_flag;

gc_dren_reg #(2, {2'd0})
normal_uop_instr_${instr}_${client}_issue_cnt_reg(
    .out (normal_uop_instr_${instr}_${client}_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (normal_uop_instr_${instr}_${client}_issue_cnt_reg_en), 
    .in  (normal_uop_instr_${instr}_${client}_issue_cnt_nxt)
);

//flop for info select
wire normal_uop_instr_${instr}_${client}_issue_en;
gc_dren_reg #(1, {1'd0})
normal_uop_instr_${instr}_${client}_issue_en_reg(
    .out (normal_uop_instr_${instr}_${client}_issue_en), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{normal_uop_instr_${instr}_${client}_issue_cnt_reg_en,normal_uop_instr_${instr}_${client}_issue_en}), 
    .in  (normal_uop_instr_${instr}_${client}_issue_cnt_reg_en)
);
";
}
}

print "
assign d0_uop_only_dummy_state = ((pi_warm_up_state | pi_fill_dummy_state | pi_ramp_down_wait_state | pi_ramp_down_state) | 
                                 (!(normal_uop_instr_0_local_issue_cnt_reg_en | normal_uop_instr_1_local_issue_cnt_reg_en | 
                                   normal_uop_instr_0_remote_issue_cnt_reg_en | normal_uop_instr_1_remote_issue_cnt_reg_en)));
assign d0_uop_only_dummy_state_dbg = d0_uop_only_dummy_state;//no normal uop pop
";

foreach my $client (qw(local remote)){
foreach my $instr (0..1){
print "
//instr ${instr} ${client} issue cnt
wire [1:0] dummy_uop_instr_${instr}_${client}_issue_cnt;
assign dummy_uop_${instr}_${client}_issue_cnt_dbg = dummy_uop_instr_${instr}_${client}_issue_cnt;
wire dummy_uop_instr_${instr}_${client}_wait_flag;
//In FILL_DUMMY/ACTIVE a dummy group is cut as soon as a real uop is grantable, so a single
//beat is enough: the group is not even given a second cycle. wait_flag is still zero on the
//pop beat itself, so the truncate decision has to accept the pop event of that same beat as
//this group is in flight, otherwise beat 0 could never be cut and the real uop would wait
//three more beats for the phase to wrap. Truncating on the pop beat leaves the dummy with one
//valid beat that also carries last; downstream only ever uses dummy data as filler so a
//one beat group retires its B set slot correctly.
//Truncation is only legal on a group that carries dummy uops alone. In a mixed group a real
//uop already drives the phase, so cutting the dummy half would not free anything and would
//break the d0/d1 pairing of issue_en against issue_cnt.
wire dummy_uop_instr_${instr}_${client}_preempt = d0_dummy_preempt_en & d0_uop_only_dummy_state & real_uop_issue_ready & (dummy_uop_instr_${instr}_${client}_wait_flag | d0_dummy_uop_instr_${instr}_${client}_fifo_pop);
//preempt outranks pop: a pop that is immediately truncated must not restart the beat counter
wire dummy_uop_instr_${instr}_${client}_wait_flag_nxt = (dummy_uop_instr_${instr}_${client}_preempt) ? 1'b0 :
                                              (d0_dummy_uop_instr_${instr}_${client}_fifo_pop) ? 1'b1 :
                                              (dummy_uop_instr_${instr}_${client}_issue_cnt == 2'd3) ? 1'b0 : dummy_uop_instr_${instr}_${client}_wait_flag;
wire dummy_uop_instr_${instr}_${client}_wait_flag_reg_en = dummy_uop_instr_${instr}_${client}_preempt | d0_dummy_uop_instr_${instr}_${client}_fifo_pop | (dummy_uop_instr_${instr}_${client}_issue_cnt == 2'd3);

gc_dren_reg #(1, {1'd0})
dummy_uop_instr_${instr}_${client}_wait_flag_reg(
    .out (dummy_uop_instr_${instr}_${client}_wait_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (dummy_uop_instr_${instr}_${client}_wait_flag_reg_en),
    .in  (dummy_uop_instr_${instr}_${client}_wait_flag_nxt)
);

//A truncated dummy group must put the beat counter back to zero instead of letting it wrap on
//its own. The original design only ever reached zero by wrapping at beat 3, so a group cut at
//beat 0 used to leave the counter parked at 1 and every later dummy group then started one
//beat late, which also kept uop_issue_ctrl_idle from ever asserting again.
wire [1:0] dummy_uop_instr_${instr}_${client}_issue_cnt_nxt = dummy_uop_instr_${instr}_${client}_preempt ? 2'd0 :
                                                             (dummy_uop_instr_${instr}_${client}_issue_cnt + 2'd1);
wire dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en = d0_dummy_uop_instr_${instr}_${client}_fifo_pop | dummy_uop_instr_${instr}_${client}_wait_flag | dummy_uop_instr_${instr}_${client}_preempt;

gc_dren_reg #(2, {2'd0})
dummy_uop_instr_${instr}_${client}_issue_cnt_reg(
    .out (dummy_uop_instr_${instr}_${client}_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en), 
    .in  (dummy_uop_instr_${instr}_${client}_issue_cnt_nxt)
);

//flop for info select
wire dummy_uop_instr_${instr}_${client}_issue_en;
gc_dren_reg #(1, {1'd0})
dummy_uop_instr_${instr}_${client}_issue_en_reg(
    .out (dummy_uop_instr_${instr}_${client}_issue_en), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en,dummy_uop_instr_${instr}_${client}_issue_en}), 
    .in  (dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en)
);
";
}
}

print "
wire d0_instr_0_1x4   = (d0_instr_0_d_mode == S_1X4_F);
wire d0_instr_0_s_4x1 = (d0_instr_0_d_mode == S_4X1_H)|(d0_instr_0_d_mode == S_4X1_F);
wire d0_instr_0_d_4x1 = (d0_instr_0_d_mode == D_4X1_F)|(d0_instr_0_d_mode == D_4X1_H);
wire d0_instr_0_s_2x2 = (d0_instr_0_d_mode == S_2X2_F);
wire d0_instr_0_d_2x2 = (d0_instr_0_d_mode == D_2X2_F);
wire d0_instr_0_is_half = (d0_instr_0_d_mode == S_4X1_H)|(d0_instr_0_d_mode == D_4X1_H);

wire d0_instr_1_1x4   = (d0_instr_1_d_mode == S_1X4_F);
wire d0_instr_1_s_4x1 = (d0_instr_1_d_mode == S_4X1_H)|(d0_instr_1_d_mode == S_4X1_F);
wire d0_instr_1_d_4x1 = (d0_instr_1_d_mode == D_4X1_F)|(d0_instr_1_d_mode == D_4X1_H);
wire d0_instr_1_s_2x2 = (d0_instr_1_d_mode == S_2X2_F);
wire d0_instr_1_d_2x2 = (d0_instr_1_d_mode == D_2X2_F);
wire d0_instr_1_is_half = (d0_instr_1_d_mode == S_4X1_H)|(d0_instr_1_d_mode == D_4X1_H);
";

print "
//remote b buffer cnt
wire remote_b_buffer_data_cnt_dec = d0_normal_uop_instr_0_remote_fifo_pop | d0_normal_uop_instr_1_remote_fifo_pop ;
wire [2:0] remote_b_buffer_data_cnt_dec_size = d0_normal_uop_instr_0_remote_fifo_pop ? (d0_instr_0_sparse ? 3'd4 : 3'd2) :
                                               d0_normal_uop_instr_1_remote_fifo_pop ? (d0_instr_1_sparse ? 3'd4 : 3'd2) : 3'd0;
wire [6:0] remote_b_buffer_data_cnt_nxt = remote_b_buffer_data_cnt + peer_remote_b_data_valid - ({3{remote_b_buffer_data_cnt_dec}} & remote_b_buffer_data_cnt_dec_size);
wire remote_b_buffer_data_cnt_reg_en = peer_remote_b_data_valid | remote_b_buffer_data_cnt_dec;

gc_dren_reg #(7,{7'd0})
remote_b_buffer_data_cnt_reg(
    .out (remote_b_buffer_data_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (remote_b_buffer_data_cnt_reg_en),
    .in  (remote_b_buffer_data_cnt_nxt)
);

assign remote_b_buffer_data_cnt_is_zero = remote_b_buffer_data_cnt == 7'd0;

//local b buffer cnt is maintained after the b buffer ref cnt clear logic, which is the only
//place where the max shift margin lanes are retired. See local b buffer data count below.
wire [6:0] ppu2peer_remote_b_credit_cnt;
wire ppu2peer_remote_b_credit_cnt_dec = (d0_normal_uop_instr_0_local_fifo_pop & (d0_instr_0_d_4x1 | d0_instr_0_d_2x2)) | (d0_normal_uop_instr_1_local_fifo_pop & (d0_instr_1_d_4x1 | d0_instr_1_d_2x2));
wire [2:0] ppu2peer_remote_b_credit_cnt_dec_cnt = (d0_normal_uop_instr_0_local_fifo_pop & (d0_instr_0_d_4x1 | d0_instr_0_d_2x2)) ? (d0_instr_0_sparse ? 3'd4 : 3'd2) :
                                                  (d0_normal_uop_instr_1_local_fifo_pop & (d0_instr_1_d_4x1 | d0_instr_1_d_2x2)) ? (d0_instr_1_sparse ? 3'd4 : 3'd2) : 3'd0;
wire [6:0] ppu2peer_remote_b_credit_cnt_nxt = ppu2peer_remote_b_credit_cnt - ppu2peer_remote_b_credit_cnt_dec_cnt + ppu2peer_remote_b_credit_cnt_inc;
wire ppu2peer_remote_b_credit_cnt_reg_en = ppu2peer_remote_b_credit_cnt_dec | ppu2peer_remote_b_credit_cnt_inc;

gc_dren_reg #(7,{7'd64})
ppu2peer_remote_b_credit_cnt_reg(
    .out (ppu2peer_remote_b_credit_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2peer_remote_b_credit_cnt_reg_en),
    .in  (ppu2peer_remote_b_credit_cnt_nxt)
);
";

print "
//uop check
/*gc_ppu_mma_uop_issue_check AUTO_TEMPLATE(
    .clk (clk_gated),
    .umma_instr_\\(.*\\)_info_valid (d0_uop_split_\\1_local_valid),
    .umma_instr_\\(.*\\) (d0_instr_\\1),
    .umma_instr_uop_local_simple_age (umma_instr_uop_local_simple_age),
    .umma_instr_uop_remote_simple_age (umma_instr_uop_remote_simple_age),
    .umma_instr_uop_valid(umma_instr_uop_valid), 
	.umma_instr_uop_b_reuse_hit(umma_instr_uop_b_reuse_hit), 
	.umma_instr_uop_entry_id(umma_instr_uop_entry_id), 
	.umma_instr_uop_b_ack_cnt_inc_mask(umma_instr_uop_b_ack_cnt_inc_mask),
    .qppu_\\(.*\\)_uop_instr_entry_\\(.*\\)_sfb_set_\\(.*\\)_last(qppu_\\1_uop_instr_entry_\\2_sfb_set_\\3_last),
    .uop_instr_\\(.*\\)_local_valid (uop_instr_\\1_local_valid),
    .uop_instr_\\(.*\\)_local_vaddr_offset (uop_instr_\\1_local_vaddr_offset),
    .uop_instr_\\(.*\\)_remote_valid (uop_instr_\\1_remote_valid),
    .uop_instr_\\(.*\\)_grant (normal_uop_instr_\\1_grant),
    .uop_instr_\\(.*\\)_d_mb_addr(uop_instr_\\1_d_mb_addr),
	.uop_instr_\\(.*\\)_sfb_column_loc(uop_instr_\\1_sfb_column_loc),
    .uop_instr_\\(.*\\)_cmask_valid (d0_uop_instr_\\1_cmask_valid),

);*/
gc_ppu_mma_uop_issue_check u_uop_issue_check(/*AUTOINST*/
   );

assign instr_0_sfb_rd_ready_vector = d0_instr_0_sfb_rd_ready_vector;
assign instr_1_sfb_rd_ready_vector = d0_instr_1_sfb_rd_ready_vector;
";

foreach my ${instr} (0..1) {
foreach my ${client} (qw(local remote)) {
print "
wire normal_uop_instr_${instr}_${client}_grant_flop;
gc_dren_reg #(1, {1'd0})
normal_uop_instr_${instr}_${client}_grant_reg(
    .out (normal_uop_instr_${instr}_${client}_grant_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{normal_uop_instr_${instr}_${client}_grant,normal_uop_instr_${instr}_${client}_grant_flop}), 
    .in  (normal_uop_instr_${instr}_${client}_grant)
);
";
}
}

print "
wire [1:0] uop_arbiter_issue_cnt;
assign uop_arbiter_issue_cnt_dbg = uop_arbiter_issue_cnt;
//Two ways the phase returns to zero. The normal one is that nobody is issuing any more,
//which is how the counter stopped in the original design and is kept for full length groups.
//The second one fires on the very cycle a dummy group is cut short: waiting for the beat
//counter to drain first would cost the waiting real uop two of the three beats this change
//is meant to recover.
assign d0_dummy_preempt = dummy_uop_instr_0_local_preempt | dummy_uop_instr_1_local_preempt |
                          dummy_uop_instr_0_remote_preempt | dummy_uop_instr_1_remote_preempt;

wire uop_arbiter_issue_cnt_reg_en = normal_uop_instr_0_local_issue_cnt_reg_en | 
                                    normal_uop_instr_1_local_issue_cnt_reg_en | 
                                    normal_uop_instr_0_remote_issue_cnt_reg_en | 
                                    normal_uop_instr_1_remote_issue_cnt_reg_en |
                                    dummy_uop_instr_0_local_issue_cnt_reg_en | 
                                    dummy_uop_instr_1_local_issue_cnt_reg_en | 
                                    dummy_uop_instr_0_remote_issue_cnt_reg_en | 
                                    dummy_uop_instr_1_remote_issue_cnt_reg_en;

//Only a truncated dummy group clears the phase early. The clear must also open the register
//enable: the original counter simply held its value on an idle cycle, so driving the next
//state to zero while en stayed low left the phase frozen at a non-zero value and no pop could
//ever happen again, which is a hard deadlock. Enabling on clear as well makes the recycle
//actually happen.
wire uop_arbiter_issue_cnt_clr = d0_dummy_preempt;
wire [1:0] uop_arbiter_issue_cnt_nxt = uop_arbiter_issue_cnt_clr ? 2'd0 : (uop_arbiter_issue_cnt + 2'd1);
wire uop_arbiter_issue_cnt_en = uop_arbiter_issue_cnt_reg_en | uop_arbiter_issue_cnt_clr;

gc_dren_reg #(2, {2'd0})
uop_arbiter_issue_cnt_reg(
    .out (uop_arbiter_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_arbiter_issue_cnt_en), 
    .in  (uop_arbiter_issue_cnt_nxt)
);

wire uop_arbiter_issue_cycle = uop_arbiter_issue_cnt == 2'd0;
wire pi_cycle_update_en = uop_arbiter_issue_cnt_reg_en;

//real_uop_issue_ready delayed by one cycle: matches the d0->d1 skew of the beat counters
//so the dummy truncate decision is taken on one single (beat, grant) pair in both domains
gc_dr_reg #(1, {1'd0})
d1_real_uop_issue_ready_reg(
    .out (d1_real_uop_issue_ready),
    .clk (clk_gated), .reset_(reset_),
    .in  (real_uop_issue_ready)
);

//d_4x1 d mode local and remote arbiter
//inst0 and inst 1 local/remote uop will not be selected at the same time,
//however, inst 0 local and inst1 remote will be selected at the same time
localparam LOCAL_FISRT  = 2'd0;
localparam REMOTE_FISRT = 2'd1;
localparam ROUND_ROBIN  = 2'd2;
localparam DATA_MORE_FIRST  = 2'd3;

wire uop_arbiter_local_first = csrreg2ppumma_umma_arbiter_mode == LOCAL_FISRT;
wire uop_arbiter_remote_first = csrreg2ppumma_umma_arbiter_mode == REMOTE_FISRT;
wire uop_arbiter_round_robin_first = csrreg2ppumma_umma_arbiter_mode == ROUND_ROBIN;
wire uop_arbiter_data_more_first = csrreg2ppumma_umma_arbiter_mode == DATA_MORE_FIRST;

assign real_uop_issue_ready = (normal_uop_instr_0_local_grant | normal_uop_instr_0_remote_grant | normal_uop_instr_1_local_grant | normal_uop_instr_1_remote_grant);

wire normal_uop_can_issue = pi_active_state;
wire normal_uop_instr_0_local_grant_adj = normal_uop_instr_0_local_grant_flop & normal_uop_can_issue;
wire normal_uop_instr_1_local_grant_adj = normal_uop_instr_1_local_grant_flop & normal_uop_can_issue;
wire normal_uop_instr_0_remote_grant_adj = normal_uop_instr_0_remote_grant_flop & normal_uop_can_issue;
wire normal_uop_instr_1_remote_grant_adj = normal_uop_instr_1_remote_grant_flop & normal_uop_can_issue;

wire normal_uop_instr_local_is_d_2x2 = normal_uop_instr_0_local_grant_adj ? d0_instr_0_d_2x2 : d0_instr_1_d_2x2;
wire normal_uop_instr_remote_is_d_2x2 = normal_uop_instr_0_remote_grant_adj ? d0_instr_0_d_2x2 : d0_instr_1_d_2x2;

wire [$instr_age_bit_width-1:0] d0_instr_local_normal_arb_age  = normal_uop_instr_0_local_grant_adj ? d0_instr_0_age : d0_instr_1_age;
wire [$instr_age_bit_width-1:0] d0_instr_remote_normal_arb_age = normal_uop_instr_0_remote_grant_adj ? d0_instr_0_age : d0_instr_1_age;

//local and remote are all d_2x2 can be sent at the same time
wire normal_uop_instr_local_grant_adj = (normal_uop_instr_0_local_grant_adj | normal_uop_instr_1_local_grant_adj);
wire normal_uop_instr_remote_grant_adj = (normal_uop_instr_0_remote_grant_adj | normal_uop_instr_1_remote_grant_adj);
wire normal_uop_all_valid = normal_uop_instr_local_grant_adj & normal_uop_instr_remote_grant_adj;
wire normal_uop_need_arbiter = normal_uop_all_valid ? (~(normal_uop_instr_local_is_d_2x2 & normal_uop_instr_remote_is_d_2x2)) : 1'b1;

wire normal_local_age_comp_corner = (d0_instr_local_normal_arb_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b11) & (d0_instr_remote_normal_arb_age[",$instr_age_bit_width-1,":",$instr_age_bit_width-2,"]==2'b00);
wire normal_local_age_is_small = normal_local_age_comp_corner | (d0_instr_local_normal_arb_age < d0_instr_remote_normal_arb_age);
wire normal_age_is_same = d0_instr_local_normal_arb_age == d0_instr_remote_normal_arb_age;
wire normal_local_data_size_is_more = local_b_buffer_data_cnt >= {3'd0, remote_b_buffer_data_cnt};

wire [1:0] normal_uop_round_robin_request = {normal_uop_instr_local_grant_adj,normal_uop_instr_remote_grant_adj};
wire [1:0] normal_uop_round_robin_grant_adj;
//update the RR history only on the beat the RR result is actually consumed
//(issue beat, both sides eligible, same age, RR mode). Otherwise the grant
//flops stay asserted across the whole 4-beat group and the mask would advance
//four times per consumed decision, locking the RR phase to one fixed winner.
wire normal_uop_round_robin_update_en = uop_arbiter_issue_cycle & normal_uop_all_valid &
                                       normal_age_is_same & uop_arbiter_round_robin_first &
                                       normal_uop_need_arbiter;
AQ_arbiter_with_gated_en #(2) normal_uop_round_robin_arbiter (
                 .grant   (normal_uop_round_robin_grant_adj  ) ,
                 .clk     (clk_gated          ) ,
                 .reset_  (reset_             ) ,
                 .update_en (normal_uop_round_robin_update_en),
                 .request (normal_uop_round_robin_request)
);

wire local_normal_rr_win = normal_uop_round_robin_grant_adj[1];
wire remote_normal_rr_win = normal_uop_round_robin_grant_adj[0];

wire local_normal_uop_win = normal_uop_all_valid ? ((normal_local_age_is_small) | 
                                                    (normal_age_is_same & uop_arbiter_local_first) | 
                                                    (normal_age_is_same & normal_local_data_size_is_more & uop_arbiter_data_more_first) |
                                                    (normal_age_is_same & local_normal_rr_win & uop_arbiter_round_robin_first)) 
                                                 : normal_uop_instr_local_grant_adj;//small age first, then arbiter mode
wire remote_normal_uop_win = normal_uop_all_valid ? (((!normal_local_age_is_small) & (!normal_age_is_same)) | 
                                                     (normal_age_is_same & uop_arbiter_remote_first) |
                                                     (normal_age_is_same & (!normal_local_data_size_is_more) & uop_arbiter_data_more_first) |
                                                     (normal_age_is_same & remote_normal_rr_win & uop_arbiter_round_robin_first)) 
                                                  : normal_uop_instr_remote_grant_adj;//small age first, then arbiter mode

assign d0_normal_uop_instr_0_local_fifo_pop = uop_arbiter_issue_cycle & 
                                             ((normal_uop_need_arbiter & local_normal_uop_win & normal_uop_instr_0_local_grant_adj) | 
                                             ((!normal_uop_need_arbiter) & normal_uop_instr_0_local_grant_adj & normal_uop_instr_local_is_d_2x2));
assign d0_normal_uop_instr_1_local_fifo_pop = uop_arbiter_issue_cycle & 
                                             ((normal_uop_need_arbiter & local_normal_uop_win & normal_uop_instr_1_local_grant_adj) | 
                                             ((!normal_uop_need_arbiter) & normal_uop_instr_1_local_grant_adj & normal_uop_instr_local_is_d_2x2));
assign d0_normal_uop_instr_0_remote_fifo_pop = uop_arbiter_issue_cycle & 
                                              ((normal_uop_need_arbiter & remote_normal_uop_win & normal_uop_instr_0_remote_grant_adj) | 
                                              ((!normal_uop_need_arbiter) & normal_uop_instr_0_remote_grant_adj & normal_uop_instr_remote_is_d_2x2));
assign d0_normal_uop_instr_1_remote_fifo_pop = uop_arbiter_issue_cycle & 
                                              ((normal_uop_need_arbiter & remote_normal_uop_win & normal_uop_instr_1_remote_grant_adj) | 
                                              ((!normal_uop_need_arbiter) & normal_uop_instr_1_remote_grant_adj & normal_uop_instr_remote_is_d_2x2));

wire d1_normal_uop_need_arbiter_reg_en = d0_normal_uop_instr_0_local_fifo_pop | d0_normal_uop_instr_1_local_fifo_pop | d0_normal_uop_instr_0_remote_fifo_pop | d0_normal_uop_instr_1_remote_fifo_pop;
";


print "
//dummy uop check
wire dummy_instr_0_is_not_d_2x2 = (d0_instr_0_d_4x1 | d0_instr_0_s_2x2 | d0_instr_0_s_4x1 | d0_instr_0_1x4);
wire dummy_instr_1_is_not_d_2x2 = (d0_instr_1_d_4x1 | d0_instr_1_s_2x2 | d0_instr_1_s_4x1 | d0_instr_1_1x4);
wire dummy_local_0_uop_mask = ((!uop_instr_0_local_fifo_empty) & dummy_instr_0_is_not_d_2x2 & d0_normal_uop_instr_0_local_fifo_pop) |
                              ((!uop_instr_1_local_fifo_empty) & dummy_instr_1_is_not_d_2x2 & d0_normal_uop_instr_1_local_fifo_pop) |
                              ((!uop_instr_0_remote_fifo_empty) & d0_instr_0_d_4x1 & d0_normal_uop_instr_0_remote_fifo_pop) |
                              ((!uop_instr_1_remote_fifo_empty) & (d0_instr_1_d_4x1 | d0_instr_1_d_2x2) & d0_normal_uop_instr_1_remote_fifo_pop);

wire dummy_local_1_uop_mask = ((!uop_instr_0_local_fifo_empty) & dummy_instr_0_is_not_d_2x2 & d0_normal_uop_instr_0_local_fifo_pop) |
                              ((!uop_instr_1_local_fifo_empty) & dummy_instr_1_is_not_d_2x2 & d0_normal_uop_instr_1_local_fifo_pop) |
                              ((!uop_instr_0_remote_fifo_empty) & (d0_instr_0_d_4x1 | d0_instr_0_d_2x2) & d0_normal_uop_instr_0_remote_fifo_pop) |
                              ((!uop_instr_1_remote_fifo_empty) & d0_instr_1_d_4x1 & d0_normal_uop_instr_1_remote_fifo_pop) |
                              pi_warm_up_state | pi_fill_dummy_state | pi_ramp_down_wait_state | pi_ramp_down_state;

wire dummy_remote_uop_mask = ((!uop_instr_0_local_fifo_empty) & dummy_instr_0_is_not_d_2x2 & d0_normal_uop_instr_0_local_fifo_pop) |
                             ((!uop_instr_1_local_fifo_empty) & dummy_instr_1_is_not_d_2x2 & d0_normal_uop_instr_1_local_fifo_pop) |
                             ((!uop_instr_0_remote_fifo_empty) & (d0_instr_0_d_4x1 | d0_instr_0_d_2x2) & d0_normal_uop_instr_0_remote_fifo_pop) |
                             ((!uop_instr_1_remote_fifo_empty) & (d0_instr_1_d_4x1 | d0_instr_1_d_2x2) & d0_normal_uop_instr_1_remote_fifo_pop) |
                              pi_warm_up_state | pi_fill_dummy_state | pi_ramp_down_wait_state | pi_ramp_down_state;

wire dummy_instr_0_local_d_2x2_corner = d0_instr_0_remote_is_top & (!uop_instr_0_remote_fifo_empty) & d0_instr_0_d_2x2 & (!d0_normal_uop_instr_0_local_fifo_pop) & (!d0_normal_uop_instr_1_local_fifo_pop);
wire dummy_instr_1_local_d_2x2_corner = d0_instr_1_remote_is_top & (!uop_instr_1_remote_fifo_empty) & d0_instr_1_d_2x2 & (!d0_normal_uop_instr_0_local_fifo_pop) & (!d0_normal_uop_instr_1_local_fifo_pop);
wire dummy_instr_0_remote_d_2x2_corner = d0_instr_0_local_is_top & (!uop_instr_0_local_fifo_empty) & d0_instr_0_d_2x2 & (!d0_normal_uop_instr_0_remote_fifo_pop) & (!d0_normal_uop_instr_1_remote_fifo_pop);
wire dummy_instr_1_remote_d_2x2_corner = d0_instr_1_local_is_top & (!uop_instr_1_local_fifo_empty) & d0_instr_1_d_2x2 & (!d0_normal_uop_instr_0_remote_fifo_pop) & (!d0_normal_uop_instr_1_remote_fifo_pop);

wire dummy_uop_instr_0_local_grant_en = (dummy_instr_0_local_d_2x2_corner | (d0_instr_0_local_is_top & (~d0_normal_uop_instr_0_local_fifo_pop)));
wire dummy_uop_instr_1_local_grant_en = (dummy_instr_1_local_d_2x2_corner | (d0_instr_1_local_is_top & (~d0_normal_uop_instr_1_local_fifo_pop)));
wire dummy_uop_instr_0_remote_grant_en = (dummy_instr_0_remote_d_2x2_corner | (d0_instr_0_remote_is_top & (~d0_normal_uop_instr_0_remote_fifo_pop) & d0_instr_0_d_2x2));
wire dummy_uop_instr_1_remote_grant_en = (dummy_instr_1_remote_d_2x2_corner | (d0_instr_1_remote_is_top & (~d0_normal_uop_instr_1_remote_fifo_pop) & d0_instr_1_d_2x2));

//A dummy group may be cut short only in FILL_DUMMY and ACTIVE, where it exists purely to
//keep the pipe busy. WARM_UP fills a fixed cycle budget and RAMP_DOWN states only shrink
//the qppu mask, so their dummy groups must keep the full four issue beats.
assign d0_dummy_preempt_en = pi_fill_dummy_state | pi_active_state;
wire dummy_uop_instr_0_local_grant = d0_uop_only_dummy_state ? 1'b1 : ((!dummy_local_0_uop_mask) & (uop_instr_0_fifo_empty ? uop_instr_1_fifo_empty : dummy_uop_instr_0_local_grant_en));
wire dummy_uop_instr_1_local_grant = d0_uop_only_dummy_state ? 1'b0 : ((!dummy_local_1_uop_mask) & (uop_instr_1_fifo_empty ? 1'b0 : dummy_uop_instr_1_local_grant_en));
wire dummy_uop_instr_0_remote_grant = d0_uop_only_dummy_state ? 1'b0 : ((!dummy_remote_uop_mask) & (uop_instr_0_fifo_empty ? (uop_instr_1_fifo_empty & d0_instr_0_d_2x2) : dummy_uop_instr_0_remote_grant_en));
wire dummy_uop_instr_1_remote_grant = d0_uop_only_dummy_state ? 1'b0 : ((!dummy_remote_uop_mask) & (uop_instr_1_fifo_empty ? 1'b0 : dummy_uop_instr_1_remote_grant_en));

wire dummy_uop_instr_local_is_d_2x2 = dummy_uop_instr_0_local_grant ? d0_instr_0_d_2x2 : d0_instr_1_d_2x2;
wire dummy_uop_instr_remote_is_d_2x2 = dummy_uop_instr_0_remote_grant ? d0_instr_0_d_2x2 : d0_instr_1_d_2x2;

//local and remote are all d_2x2 can be sent at the same time
wire dummy_uop_instr_local_grant = (dummy_uop_instr_0_local_grant | dummy_uop_instr_1_local_grant);
wire dummy_uop_instr_remote_grant = (dummy_uop_instr_0_remote_grant | dummy_uop_instr_1_remote_grant);
wire dummy_uop_all_valid = dummy_uop_instr_local_grant & dummy_uop_instr_remote_grant;
wire dummy_uop_need_arbiter = dummy_uop_all_valid ? (~(dummy_uop_instr_local_is_d_2x2 & dummy_uop_instr_remote_is_d_2x2)) : 1'b1;

wire dummy_uop_can_issue = pi_warm_up_state | pi_fill_dummy_state | pi_active_state | pi_ramp_down_wait_state | pi_ramp_down_state;
assign d0_dummy_uop_instr_0_local_fifo_pop = uop_arbiter_issue_cycle & dummy_uop_instr_0_local_grant & dummy_uop_can_issue;
assign d0_dummy_uop_instr_1_local_fifo_pop = uop_arbiter_issue_cycle & dummy_uop_instr_1_local_grant & dummy_uop_can_issue;
assign d0_dummy_uop_instr_0_remote_fifo_pop = uop_arbiter_issue_cycle & dummy_uop_instr_0_remote_grant & dummy_uop_can_issue;
assign d0_dummy_uop_instr_1_remote_fifo_pop = uop_arbiter_issue_cycle & dummy_uop_instr_1_remote_grant & dummy_uop_can_issue;
";

print "
assign uop_instr_0_local_grant = normal_uop_instr_0_local_grant | dummy_uop_instr_0_local_grant;
assign uop_instr_1_local_grant = normal_uop_instr_1_local_grant | dummy_uop_instr_1_local_grant;
assign uop_instr_0_remote_grant = normal_uop_instr_0_remote_grant | dummy_uop_instr_0_remote_grant;
assign uop_instr_1_remote_grant = normal_uop_instr_1_remote_grant | dummy_uop_instr_1_remote_grant;

assign d0_uop_instr_0_local_fifo_pop = d0_normal_uop_instr_0_local_fifo_pop | d0_dummy_uop_instr_0_local_fifo_pop;
assign d0_uop_instr_1_local_fifo_pop = d0_normal_uop_instr_1_local_fifo_pop | d0_dummy_uop_instr_1_local_fifo_pop;
assign d0_uop_instr_0_remote_fifo_pop = d0_normal_uop_instr_0_remote_fifo_pop | d0_dummy_uop_instr_0_remote_fifo_pop;
assign d0_uop_instr_1_remote_fifo_pop = d0_normal_uop_instr_1_remote_fifo_pop | d0_dummy_uop_instr_1_remote_fifo_pop;

//warm up uop issue
wire d0_uop_is_warm_up = (d0_uop_instr_0_local_fifo_pop | d0_uop_instr_1_local_fifo_pop | d0_uop_instr_0_remote_fifo_pop | d0_uop_instr_1_remote_fifo_pop) & pi_warm_up_state;
//uop_mode: 0: warm_up_16, 1: warm_up_32, 2: warm_up_64, 3: warm_up_128, 4: warm_up_256
wire [2:0] d0_uop_mode = (pi_warm_up_state & (csrreg2ppumma_warm_up_cycle == ${warm_up_cycle_bit_width}'d32))  ? WARM_32_UOP :
                         (pi_warm_up_state & (csrreg2ppumma_warm_up_cycle == ${warm_up_cycle_bit_width}'d64))  ? WARM_64_UOP :
                         (pi_warm_up_state & (csrreg2ppumma_warm_up_cycle == ${warm_up_cycle_bit_width}'d128)) ? WARM_128_UOP :
                         (pi_warm_up_state & (csrreg2ppumma_warm_up_cycle == ${warm_up_cycle_bit_width}'d256)) ? WARM_256_UOP : WARM_16_UOP;

wire [",$uop_index_bit_width-1,":0] d0_warm_up_uop_index = (d0_uop_mode == WARM_16_UOP) ? warm_up_cycle[",$uop_index_bit_width+2-1,":2] :
                                    (d0_uop_mode == WARM_32_UOP) ? warm_up_cycle[",$uop_index_bit_width+2-1,":2] :
                                    (d0_uop_mode == WARM_64_UOP) ? warm_up_cycle[",$uop_index_bit_width+2-1,":2] :
                                    (d0_uop_mode == WARM_128_UOP) ? warm_up_cycle[",$uop_index_bit_width+3-1,":3] :
                                    (d0_uop_mode == WARM_256_UOP) ? warm_up_cycle[",$uop_index_bit_width+4-1,":4] : ${uop_index_bit_width}'d0;//0~15

//uop qppu mask
wire [3:0] d0_uop_ramp_down_qppu_mask = (csrreg2ppumma_ramp_down_cycle == ${ramp_down_cycle_bit_width}'d16) ? ((ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 2'd0) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 2'd1) ? 4'b1110 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 2'd2) ? 4'b1100 : 4'b1000) :
                                        (csrreg2ppumma_ramp_down_cycle == ${ramp_down_cycle_bit_width}'d32) ? ((ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":3] == 2'd0) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":3] == 2'd1) ? 4'b1110 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":3] == 2'd2) ? 4'b1100 : 4'b1000) :
                                        (csrreg2ppumma_ramp_down_cycle == ${ramp_down_cycle_bit_width}'d48) ? ((ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd0) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd1) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd2) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd3) ? 4'b1110 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd4) ? 4'b1110 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd5) ? 4'b1110 : 
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd6) ? 4'b1100 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd7) ? 4'b1100 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":2] == 4'd8) ? 4'b1100 : 4'b1000) :
                                        (csrreg2ppumma_ramp_down_cycle == ${ramp_down_cycle_bit_width}'d64) ? ((ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":4] == 2'd0) ? 4'b1111 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":4] == 2'd1) ? 4'b1110 :
                                                                                    (ramp_down_cycle[",$ramp_down_cycle_bit_width-1,":4] == 2'd2) ? 4'b1100 : 4'b1000) : 4'b1111;

wire [3:0] d0_uop_qppu_mask = pi_warm_up_state ? ((d0_uop_mode == WARM_128_UOP) ? ((warm_up_cycle[",$warm_up_cycle_bit_width-1-1,":",$warm_up_cycle_bit_width-3,"] == 2'd0) ? 4'b0011 : 4'b1111 ) :
                                                  (d0_uop_mode == WARM_256_UOP) ? ((warm_up_cycle[",$warm_up_cycle_bit_width-1-1,":",$warm_up_cycle_bit_width-3,"] == 2'd0) ? 4'b0001 : 
                                                                                   (warm_up_cycle[",$warm_up_cycle_bit_width-1-1,":",$warm_up_cycle_bit_width-3,"] == 2'd1) ? 4'b0011 : 
                                                                                   (warm_up_cycle[",$warm_up_cycle_bit_width-1-1,":",$warm_up_cycle_bit_width-3,"] == 2'd2) ? 4'b0111 : 4'b1111) : 4'b1111) :
                              pi_ramp_down_state ? d0_uop_ramp_down_qppu_mask : 4'b1111;

wire d0_uop_need_arbiter = normal_uop_need_arbiter | dummy_uop_need_arbiter;
wire d1_uop_is_warm_up;
wire d1_uop_only_dummy_state;
wire d1_uop_need_arbiter;
wire [2:0] d1_uop_mode;
wire [3:0] d1_uop_qppu_mask;
wire [",$uop_index_bit_width-1,":0] d1_warm_up_uop_index;
wire d1_per_uop_common_info_reg_en = d0_uop_instr_0_local_fifo_pop | d0_uop_instr_1_local_fifo_pop | d0_uop_instr_0_remote_fifo_pop | d0_uop_instr_1_remote_fifo_pop;
gc_dren_reg #(1+1+1+1+3+4+$uop_index_bit_width,{1+1+1+1+3+4+${uop_index_bit_width}{1'b0}})
d1_per_uop_common_info_reg(
    .out ({d1_dummy_preempt_en,d1_uop_only_dummy_state,d1_uop_need_arbiter,d1_uop_is_warm_up,d1_uop_mode,d1_uop_qppu_mask,d1_warm_up_uop_index}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_per_uop_common_info_reg_en), 
    .in  ({d0_dummy_preempt_en,d0_uop_only_dummy_state,d0_uop_need_arbiter,d0_uop_is_warm_up,d0_uop_mode,d0_uop_qppu_mask,d0_warm_up_uop_index})
);

`ifdef ASSERT_ON
wire                               d1_warm_up_state;
wire                               d1_fill_dummy_state;
wire                               d1_active_state;
wire                               d1_ramp_down_wait_state;
wire                               d1_ramp_down_state;
gc_dren_reg #(5,{5'b0})
d1_debug_per_uop_common_info_reg(
    .out ({d1_warm_up_state,d1_fill_dummy_state,d1_active_state,d1_ramp_down_wait_state,d1_ramp_down_state}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_per_uop_common_info_reg_en), 
    .in  ({pi_warm_up_state,pi_fill_dummy_state,pi_active_state,pi_ramp_down_wait_state,pi_ramp_down_state})
);
`endif
";

print "//flop for info select
//align to pop cycle";
foreach my $client (qw(local remote)){
foreach my $instr (0..1){
print "
gc_dren_reg #(1, {1'd0})
d1_uop_instr_${instr}_${client}_fifo_pop_reg(
    .out (d1_uop_instr_${instr}_${client}_fifo_pop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{d0_uop_instr_${instr}_${client}_fifo_pop,d1_uop_instr_${instr}_${client}_fifo_pop}), 
    .in  (d0_uop_instr_${instr}_${client}_fifo_pop)
);

wire d0_uop_instr_${instr}_${client}_issue_en = normal_uop_instr_${instr}_${client}_issue_cnt_reg_en | dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en;
wire [1:0] d0_uop_instr_${instr}_${client}_issue_cnt = normal_uop_instr_${instr}_${client}_issue_cnt_reg_en ? normal_uop_instr_${instr}_${client}_issue_cnt : dummy_uop_instr_${instr}_${client}_issue_cnt;//first use normal cnt

gc_dren_reg #(1, {1'd0})
d1_uop_instr_${instr}_${client}_issue_en_reg(
    .out (d1_uop_instr_${instr}_${client}_issue_en), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{d0_uop_instr_${instr}_${client}_issue_en,d1_uop_instr_${instr}_${client}_issue_en}), 
    .in  (d0_uop_instr_${instr}_${client}_issue_en)
);

gc_dren_reg #(2, {2'd0})
d1_uop_instr_${instr}_${client}_issue_cnt_flop_reg(
    .out (d1_uop_instr_${instr}_${client}_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_uop_instr_${instr}_${client}_issue_en), 
    .in  (d0_uop_instr_${instr}_${client}_issue_cnt)
);
";
}
}


foreach my $instr (0..1) {
print "
wire d0_instr_${instr}_src_is_bf16 = (d0_instr_${instr}_kind == ${kind_bit_width}'d0) & (d0_instr_${instr}_a_type == ${a_type_bit_width}'d1) & (d0_instr_${instr}_b_type == ${a_type_bit_width}'d1);
wire d0_instr_${instr}_dst_is_fp32_k0 = (d0_instr_${instr}_kind == ${kind_bit_width}'d0) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d1);
wire d0_instr_${instr}_src_is_fp16 = (d0_instr_${instr}_kind == ${kind_bit_width}'d0) & (d0_instr_${instr}_a_type == ${a_type_bit_width}'d0) & (d0_instr_${instr}_b_type == ${a_type_bit_width}'d0);
wire d0_instr_${instr}_dst_is_fp16_k0 = (d0_instr_${instr}_kind == ${kind_bit_width}'d0) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d0);
wire d0_instr_${instr}_src_is_tf32 = (d0_instr_${instr}_kind == ${kind_bit_width}'d1) & (d0_instr_${instr}_a_type == ${a_type_bit_width}'d2) & (d0_instr_${instr}_b_type == ${a_type_bit_width}'d2);
wire d0_instr_${instr}_dst_is_fp32_k1 = (d0_instr_${instr}_kind == ${kind_bit_width}'d1) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d1);
wire d0_instr_${instr}_src_is_int8 = (d0_instr_${instr}_kind == ${kind_bit_width}'d2);
wire d0_instr_${instr}_src_is_fp4 = (d0_instr_${instr}_kind == ${kind_bit_width}'d5);//mxf4
wire d0_instr_${instr}_dst_is_fp32_k5 = (d0_instr_${instr}_kind == ${kind_bit_width}'d5) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d1);
wire d0_instr_${instr}_src_is_mx_fp4_fp6_fp8 = (d0_instr_${instr}_kind == ${kind_bit_width}'d4);//mxfp4_fp6_fp8
wire d0_instr_${instr}_dst_is_fp32_k4 = (d0_instr_${instr}_kind == ${kind_bit_width}'d4) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d1);
wire d0_instr_${instr}_src_is_fp4_fp6_fp8 = (d0_instr_${instr}_kind == ${kind_bit_width}'d3);//fp4_fp6_fp8
wire d0_instr_${instr}_dst_is_fp32_k3 = (d0_instr_${instr}_kind == ${kind_bit_width}'d3) & (d0_instr_${instr}_d_type == ${a_type_bit_width}'d1);

wire [7:0] d0_instr_${instr}_k_size = (d0_instr_${instr}_src_is_tf32 & (!d0_instr_${instr}_sparse)) ? 8'd8 :
                            (d0_instr_${instr}_src_is_tf32 & d0_instr_${instr}_sparse) ? 8'd16 :
                            ((d0_instr_${instr}_src_is_bf16 | d0_instr_${instr}_src_is_fp16) & (!d0_instr_${instr}_sparse)) ? 8'd16 :
                            ((d0_instr_${instr}_src_is_bf16 | d0_instr_${instr}_src_is_fp16) & d0_instr_${instr}_sparse) ? 8'd32 :
                            ((d0_instr_${instr}_src_is_int8 | d0_instr_${instr}_src_is_mx_fp4_fp6_fp8 | d0_instr_${instr}_src_is_fp4_fp6_fp8) & (!d0_instr_${instr}_sparse)) ? 8'd32 :
                            ((d0_instr_${instr}_src_is_int8 | d0_instr_${instr}_src_is_mx_fp4_fp6_fp8 | d0_instr_${instr}_src_is_fp4_fp6_fp8) & d0_instr_${instr}_sparse) ? 8'd64 :
                            (d0_instr_${instr}_src_is_fp4 & (!d0_instr_${instr}_sparse)) ? 8'd64 :
                            (d0_instr_${instr}_src_is_fp4 & d0_instr_${instr}_sparse) ? 8'd128 : 8'd0;

wire [17:0] d0_instr_${instr}_per_quad_op_size_temp = ((({{18-${m_size_bit_width}{1'd0}},d0_instr_${instr}_m_size} << 5) * d0_instr_${instr}_k_size) << 2);//M*2*K*2op/2048
wire [6:0] d0_instr_${instr}_per_quad_op_size = d0_instr_${instr}_per_quad_op_size_temp >> 11;// div 2048
";
}


print "
wire [$n_size_bit_width-1:0] d1_uop_instr_local_uop_id;
wire [1:0] d1_uop_instr_q0_local_sfb_n;
wire [1:0] d1_uop_instr_q1_local_sfb_n;
wire [1:0] d1_uop_instr_q2_local_sfb_n;
wire [1:0] d1_uop_instr_q3_local_sfb_n;
wire [",$sfb_set_id_bit_width-1,":0] d1_uop_instr_q0_local_sfb_set_id;
wire [",$sfb_set_id_bit_width-1,":0] d1_uop_instr_q1_local_sfb_set_id;
wire [",$sfb_set_id_bit_width-1,":0] d1_uop_instr_q2_local_sfb_set_id;
wire [",$sfb_set_id_bit_width-1,":0] d1_uop_instr_q3_local_sfb_set_id;
wire [$mb_addr_bit_width-1:0] d1_uop_instr_local_d_mb_addr;
wire d0_uop_instr_local_fifo_pop = d0_uop_instr_0_local_fifo_pop | d0_uop_instr_1_local_fifo_pop;

gc_den_reg #(",$n_size_bit_width+4*2+4*$sfb_set_id_bit_width+$mb_addr_bit_width,")
d1_uop_instr_local_info_reg(
    .out ({d1_uop_instr_local_uop_id,
           d1_uop_instr_q0_local_sfb_n,
           d1_uop_instr_q1_local_sfb_n,
           d1_uop_instr_q2_local_sfb_n,
           d1_uop_instr_q3_local_sfb_n,
           d1_uop_instr_q0_local_sfb_set_id,
           d1_uop_instr_q1_local_sfb_set_id,
           d1_uop_instr_q2_local_sfb_set_id,
           d1_uop_instr_q3_local_sfb_set_id,
           d1_uop_instr_local_d_mb_addr}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_uop_instr_local_fifo_pop), 
    .in  ({d0_uop_instr_local_uop_id,
           d0_uop_instr_q0_local_sfb_n,
           d0_uop_instr_q1_local_sfb_n,
           d0_uop_instr_q2_local_sfb_n,
           d0_uop_instr_q3_local_sfb_n,
           d0_uop_instr_q0_local_sfb_set_id,
           d0_uop_instr_q1_local_sfb_set_id,
           d0_uop_instr_q2_local_sfb_set_id,
           d0_uop_instr_q3_local_sfb_set_id,
           d0_uop_instr_local_d_mb_addr})
);

wire [$n_size_bit_width-1:0] d1_uop_instr_remote_uop_id;
wire [1:0] d1_uop_instr_q0_remote_sfb_n;
wire [",$sfb_set_id_bit_width-1,":0] d1_uop_instr_q0_remote_sfb_set_id;
wire [$mb_addr_bit_width-1:0] d1_uop_instr_remote_d_mb_addr;
wire d0_uop_instr_remote_fifo_pop = d0_uop_instr_0_remote_fifo_pop | d0_uop_instr_1_remote_fifo_pop;

gc_den_reg #(",$n_size_bit_width+2+$sfb_set_id_bit_width+$mb_addr_bit_width,")
d1_uop_instr_remote_info_reg(
    .out ({d1_uop_instr_remote_uop_id,
           d1_uop_instr_q0_remote_sfb_n,
           d1_uop_instr_q0_remote_sfb_set_id,
           d1_uop_instr_remote_d_mb_addr}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_uop_instr_remote_fifo_pop), 
    .in  ({d0_uop_instr_remote_uop_id,
           d0_uop_instr_q0_remote_sfb_n,
           d0_uop_instr_q0_remote_sfb_set_id,
           d0_uop_instr_remote_d_mb_addr})
);
";


foreach my $instr (0..1){
foreach my $client (qw(local remote)){
print "
assign d0_uop_instr_${instr}_${client}_is_dummy = dummy_uop_instr_${instr}_${client}_issue_cnt_reg_en;
assign d0_uop_instr_${instr}_${client}_is_last = d0_uop_instr_${instr}_${client}_fifo_pop & uop_instr_${instr}_${client}_is_last & (~d0_uop_instr_${instr}_${client}_is_dummy);

gc_dren_reg #(2,2'b0)
d1_uop_instr_${instr}_${client}_info_reg(
    .out ({d1_uop_instr_${instr}_${client}_is_last,
           d1_uop_instr_${instr}_${client}_is_dummy}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d0_uop_instr_${instr}_${client}_fifo_pop), 
    .in  ({d0_uop_instr_${instr}_${client}_is_last,
           d0_uop_instr_${instr}_${client}_is_dummy})
);
";
}
}

foreach my $client (qw(local remote)){
print "
`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$umma_instr_info_bit_width-1,":0] d0_instr_${client}_info = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_info : d0_instr_1_info;
wire [1:0] d0_instr_${client}_simple_age = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_simple_age : d0_instr_1_simple_age;
wire d0_instr_${client}_a_reuse_hit = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_a_reuse_hit : d0_instr_1_a_reuse_hit;
`else
wire [",$umma_instr_info_bit_width-1,":0] d0_instr_${client}_info = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_info : d0_instr_1_info;
`endif
wire [$cmask_data_bit_width-1:0] d0_instr_${client}_cmask = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_cmask : d0_instr_1_cmask;
wire d0_instr_${client}_a_set_id = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_a_set_id : d0_instr_1_a_set_id;
wire d0_instr_${client}_meta_set_id = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_meta_set_id : d0_instr_1_meta_set_id;
wire d0_instr_${client}_sfa_set_id = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_sfa_set_id : d0_instr_1_sfa_set_id;
wire [$local_b_buffer_addr_bit_width-1:0] d0_instr_${client}_b_buffer_base_addr = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_b_buffer_base_addr : d0_instr_1_b_buffer_base_addr;
wire d0_instr_${client}_b_reuse_hit = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_b_reuse_hit : d0_instr_1_b_reuse_hit;
wire [",$entry_id_bit_width-1,":0] d0_instr_${client}_entry_id = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_entry_id : d0_instr_1_entry_id;
//probe cnt
wire d0_instr_${client}_src_is_bf16 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_bf16 : d0_instr_1_src_is_bf16;
wire d0_instr_${client}_dst_is_fp32_k0 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp32_k0 : d0_instr_1_dst_is_fp32_k0;
wire d0_instr_${client}_src_is_fp16 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_fp16 : d0_instr_1_src_is_fp16;
wire d0_instr_${client}_dst_is_fp16_k0 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp16_k0 : d0_instr_1_dst_is_fp16_k0;
wire d0_instr_${client}_src_is_tf32 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_tf32 : d0_instr_1_src_is_tf32;
wire d0_instr_${client}_dst_is_fp32_k1 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp32_k1 : d0_instr_1_dst_is_fp32_k1;
wire d0_instr_${client}_src_is_int8 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_int8 : d0_instr_1_src_is_int8;
wire d0_instr_${client}_src_is_fp4 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_fp4 : d0_instr_1_src_is_fp4;
wire d0_instr_${client}_dst_is_fp32_k5 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp32_k5 : d0_instr_1_dst_is_fp32_k5;
wire d0_instr_${client}_src_is_mx_fp4_fp6_fp8 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_mx_fp4_fp6_fp8 : d0_instr_1_src_is_mx_fp4_fp6_fp8;
wire d0_instr_${client}_dst_is_fp32_k4 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp32_k4 : d0_instr_1_dst_is_fp32_k4;
wire d0_instr_${client}_src_is_fp4_fp6_fp8 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_src_is_fp4_fp6_fp8 : d0_instr_1_src_is_fp4_fp6_fp8;
wire d0_instr_${client}_dst_is_fp32_k3 = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_dst_is_fp32_k3 : d0_instr_1_dst_is_fp32_k3;
wire [6:0] d0_instr_${client}_per_quad_op_size = d0_uop_instr_0_${client}_issue_en ? d0_instr_0_per_quad_op_size : d0_instr_1_per_quad_op_size;

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$umma_instr_info_bit_width-1,":0] d1_instr_${client}_info;
wire [1:0] d1_instr_${client}_simple_age;
wire d1_instr_${client}_a_reuse_hit;
`else
wire [",$umma_instr_info_bit_width-1,":0] d1_instr_${client}_info;
`endif
wire [",$entry_id_bit_width-1,":0] d1_instr_${client}_entry_id;
wire [$cmask_data_bit_width-1:0] d1_instr_${client}_cmask;
wire d1_instr_${client}_a_set_id;
wire d1_instr_${client}_meta_set_id;
wire d1_instr_${client}_sfa_set_id;
wire [$local_b_buffer_addr_bit_width-1:0] d1_instr_${client}_b_buffer_base_addr;
wire d1_instr_${client}_b_reuse_hit;

//wire d1_instr_${client}_uop_bundle_reg_en = d0_uop_instr_0_${client}_fifo_pop | d0_uop_instr_1_${client}_fifo_pop;
wire d1_instr_${client}_uop_bundle_reg_en = uop_arbiter_issue_cycle & (!pi_ctrl_idle);

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+1+2+$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,"-1:0] d0_instr_${client}_uop_bundle_info;
wire [",$pc_width+1+1+2+$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,"-1:0] d1_instr_${client}_uop_bundle_info;
assign d0_instr_${client}_uop_bundle_info = {d0_instr_${client}_simple_age,
                                             d0_instr_${client}_a_reuse_hit,
                                             d0_instr_${client}_info,
                                             d0_instr_${client}_entry_id,
                                             d0_instr_${client}_cmask,
                                             d0_instr_${client}_a_set_id,
                                             d0_instr_${client}_meta_set_id,
                                             d0_instr_${client}_sfa_set_id,
                                             d0_instr_${client}_b_buffer_base_addr,
                                             d0_instr_${client}_b_reuse_hit};

gc_den_reg #(",$pc_width+1+1+2+$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,")
`else
wire [",$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,"-1:0] d0_instr_${client}_uop_bundle_info;
wire [",$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,"-1:0] d1_instr_${client}_uop_bundle_info;
assign d0_instr_${client}_uop_bundle_info = {d0_instr_${client}_info,
                                             d0_instr_${client}_entry_id,
                                             d0_instr_${client}_cmask,
                                             d0_instr_${client}_a_set_id,
                                             d0_instr_${client}_meta_set_id,
                                             d0_instr_${client}_sfa_set_id,
                                             d0_instr_${client}_b_buffer_base_addr,
                                             d0_instr_${client}_b_reuse_hit};

gc_den_reg #(",$umma_instr_info_bit_width+$entry_id_bit_width+$cmask_data_bit_width+3+$local_b_buffer_addr_bit_width+1,")
`endif
d1_instr_${client}_uop_bundle_reg(
    .out (d1_instr_${client}_uop_bundle_info), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_instr_${client}_uop_bundle_reg_en),
    .in  (d0_instr_${client}_uop_bundle_info)
);

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_${client}_simple_age,
        d1_instr_${client}_a_reuse_hit,
        d1_instr_${client}_info,
        d1_instr_${client}_entry_id,
        d1_instr_${client}_cmask,
        d1_instr_${client}_a_set_id,
        d1_instr_${client}_meta_set_id,
        d1_instr_${client}_sfa_set_id,
        d1_instr_${client}_b_buffer_base_addr,
        d1_instr_${client}_b_reuse_hit} = d1_instr_${client}_uop_bundle_info;
`else
assign {d1_instr_${client}_info,
        d1_instr_${client}_entry_id,
        d1_instr_${client}_cmask,
        d1_instr_${client}_a_set_id,
        d1_instr_${client}_meta_set_id,
        d1_instr_${client}_sfa_set_id,
        d1_instr_${client}_b_buffer_base_addr,
        d1_instr_${client}_b_reuse_hit} = d1_instr_${client}_uop_bundle_info;
`endif

wire d1_instr_${client}_src_is_bf16;
wire d1_instr_${client}_dst_is_fp32_k0;
wire d1_instr_${client}_src_is_fp16;
wire d1_instr_${client}_dst_is_fp16_k0;
wire d1_instr_${client}_src_is_tf32;
wire d1_instr_${client}_dst_is_fp32_k1;
wire d1_instr_${client}_src_is_int8;
wire d1_instr_${client}_src_is_fp4;
wire d1_instr_${client}_dst_is_fp32_k5;
wire d1_instr_${client}_src_is_mx_fp4_fp6_fp8;
wire d1_instr_${client}_dst_is_fp32_k4;
wire d1_instr_${client}_src_is_fp4_fp6_fp8;
wire d1_instr_${client}_dst_is_fp32_k3;
wire [6:0] d1_instr_${client}_per_quad_op_size;
wire d1_instr_${client}_probe_reg_en = (d0_normal_uop_instr_0_${client}_fifo_pop | d0_normal_uop_instr_1_${client}_fifo_pop) & csr_profiling_enable;

gc_den_reg #(13+7)
d1_instr_${client}_probe_reg(
    .out ({d1_instr_${client}_src_is_bf16,
           d1_instr_${client}_dst_is_fp32_k0,
           d1_instr_${client}_src_is_fp16,
           d1_instr_${client}_dst_is_fp16_k0,
           d1_instr_${client}_src_is_tf32,
           d1_instr_${client}_dst_is_fp32_k1,
           d1_instr_${client}_src_is_int8,
           d1_instr_${client}_src_is_fp4,
           d1_instr_${client}_dst_is_fp32_k5,
           d1_instr_${client}_src_is_mx_fp4_fp6_fp8,
           d1_instr_${client}_dst_is_fp32_k4,
           d1_instr_${client}_src_is_fp4_fp6_fp8,
           d1_instr_${client}_dst_is_fp32_k3,
           d1_instr_${client}_per_quad_op_size}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_instr_${client}_probe_reg_en),
    .in  ({d0_instr_${client}_src_is_bf16,
           d0_instr_${client}_dst_is_fp32_k0,
           d0_instr_${client}_src_is_fp16,
           d0_instr_${client}_dst_is_fp16_k0,
           d0_instr_${client}_src_is_tf32,
           d0_instr_${client}_dst_is_fp32_k1,
           d0_instr_${client}_src_is_int8,
           d0_instr_${client}_src_is_fp4,
           d0_instr_${client}_dst_is_fp32_k5,
           d0_instr_${client}_src_is_mx_fp4_fp6_fp8,
           d0_instr_${client}_dst_is_fp32_k4,
           d0_instr_${client}_src_is_fp4_fp6_fp8,
           d0_instr_${client}_dst_is_fp32_k3,
           d0_instr_${client}_per_quad_op_size})
);

wire [$instr_age_bit_width-1:0] d1_instr_${client}_age = d1_instr_${client}_info[$instr_age_msb:$instr_age_lsb];
wire         d1_instr_${client}_wg_cnt = d1_instr_${client}_info[$wg_cnt_msb:$wg_cnt_lsb];
wire [$d_mode_bit_width-1:0] d1_instr_${client}_d_mode = d1_instr_${client}_info[$d_mode_msb:$d_mode_lsb];
wire [$b_sub_buf_num_bit_width-1:0] d1_instr_${client}_b_sub_buf_num = d1_instr_${client}_info[$b_sub_buf_num_msb:$b_sub_buf_num_lsb];
wire [$kind_bit_width-1:0] d1_instr_${client}_kind = d1_instr_${client}_info[$kind_msb:$kind_lsb];
wire [$b_buf_sel_bit_width-1:0] d1_instr_${client}_p_buf_sel = d1_instr_${client}_info[$p_buf_sel_msb:$p_buf_sel_lsb];
wire [$b_buf_sel_bit_width-1:0] d1_instr_${client}_v_buf_sel = d1_instr_${client}_info[$v_buf_sel_msb:$v_buf_sel_lsb];
wire [$dscale_bit_width-1:0] d1_instr_${client}_dscale = d1_instr_${client}_info[$dscale_msb:$dscale_lsb];
wire         d1_instr_${client}_acc = d1_instr_${client}_info[$acc_msb:$acc_lsb];
wire         d1_instr_${client}_aloc = d1_instr_${client}_info[$aloc_msb:$aloc_lsb];
wire         d1_instr_${client}_ws = d1_instr_${client}_info[$ws_msb:$ws_lsb];
wire [$bs_bit_width-1:0] d1_instr_${client}_bs = d1_instr_${client}_info[$bs_msb:$bs_lsb];
wire         d1_instr_${client}_sparse = d1_instr_${client}_info[$sp_msb:$sp_lsb];
wire [$mb_addr_bit_width-1:0] d1_instr_${client}_a_mb_addr = d1_instr_${client}_info[$a_mb_addr_msb:$a_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d1_instr_${client}_meta_mb_addr = d1_instr_${client}_info[$meta_mb_addr_msb:$meta_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d1_instr_${client}_sfa_mb_addr = d1_instr_${client}_info[$sfa_mb_addr_msb:$sfa_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d1_instr_${client}_sfb_mb_addr = d1_instr_${client}_info[$sfb_mb_addr_msb:$sfb_mb_addr_lsb];
wire [$mb_addr_bit_width-1:0] d1_instr_${client}_d_mb_address = d1_instr_${client}_info[$d_mb_addr_msb:$d_mb_addr_lsb];
wire [$sp_sel_bit_width-1:0] d1_instr_${client}_sp_sel = d1_instr_${client}_info[$sp_sel_msb:$sp_sel_lsb];
wire         d1_instr_${client}_int_clamp = d1_instr_${client}_info[$int_clamp_msb:$int_clamp_lsb];
wire [$d_type_bit_width-1:0] d1_instr_${client}_d_type = d1_instr_${client}_info[$d_type_msb:$d_type_lsb];
wire [$sfb_id_bit_width-1:0] d1_instr_${client}_sfb_id = d1_instr_${client}_info[$sfb_id_msb:$sfb_id_lsb];
wire [$a_type_bit_width-1:0] d1_instr_${client}_a_type = d1_instr_${client}_info[$a_type_msb:$a_type_lsb];
wire [$b_type_bit_width-1:0] d1_instr_${client}_b_type = d1_instr_${client}_info[$b_type_msb:$b_type_lsb];
wire         d1_instr_${client}_a_neg = d1_instr_${client}_info[$a_neg_msb:$a_neg_lsb];
wire         d1_instr_${client}_b_neg = d1_instr_${client}_info[$b_neg_msb:$b_neg_lsb];
wire [$n_size_bit_width-1:0] d1_instr_${client}_n_size = d1_instr_${client}_info[$n_size_msb:$n_size_lsb];
wire         d1_instr_${client}_bs_type = d1_instr_${client}_info[$bs_type_msb:$bs_type_lsb];
wire [$m_size_bit_width-1:0] d1_instr_${client}_m_size = d1_instr_${client}_info[$m_size_msb:$m_size_lsb];
wire [$sfa_id_bit_width-1:0] d1_instr_${client}_sfa_id = d1_instr_${client}_info[$sfa_id_msb:$sfa_id_lsb];
wire [$max_shift_bit_width-1:0] d1_instr_${client}_max_shift = d1_instr_${client}_info[$max_shift_msb:$max_shift_lsb];
wire [$mask_data_bit_width-1:0] d1_instr_${client}_rmask = d1_instr_${client}_info[$rmask_msb:$rmask_lsb];
wire [$cmask_desc_bit_width-1:0] d1_instr_${client}_cmask_desc = d1_instr_${client}_info[$cmask_desc_msb:$cmask_desc_lsb];
wire         d1_instr_${client}_mask_en = d1_instr_${client}_info[$mask_en_msb:$mask_en_lsb];
wire         d1_instr_${client}_cmask_enable = d1_instr_${client}_mask_en & d1_instr_${client}_ws;
wire         d1_instr_${client}_rmask_enable = d1_instr_${client}_mask_en & (!d1_instr_${client}_ws);
wire [$column_shift_bit_width-1:0] d1_instr_${client}_column_shift = d1_instr_${client}_cmask_enable ? d1_instr_${client}_cmask_desc[61:56] : 6'd0;//only ws=1 & mask_en will column shift
wire [$qppu_id_bit_width-1:0] d1_instr_${client}_qppu_id = d1_instr_${client}_info[$qppu_id_msb:$qppu_id_lsb];
wire [$group_number_bit_width-1:0] d1_instr_${client}_group_number = d1_instr_${client}_info[$group_number_msb:$group_number_lsb];
wire [$group_id_bit_width-1:0] d1_instr_${client}_group_id = {d1_instr_${client}_qppu_id,d1_instr_${client}_group_number};
wire d1_instr_${client}_ppu_id = d1_instr_${client}_info[$ppu_id_msb:$ppu_id_lsb];
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d1_instr_${client}_PC_plus_one = d1_instr_${client}_info[$umma_instr_info_bit_width+$pc_width-1:$umma_instr_info_bit_width];
wire [1:0] d1_instr_${client}_instr_cnt = d1_instr_${client}_simple_age;
`endif

wire d1_instr_${client}_1x4     = (d1_instr_${client}_d_mode == S_1X4_F);
wire d1_instr_${client}_s_4x1_f = (d1_instr_${client}_d_mode == S_4X1_F);
wire d1_instr_${client}_s_4x1_h = (d1_instr_${client}_d_mode == S_4X1_H);
wire d1_instr_${client}_s_4x1   = (d1_instr_${client}_d_mode == S_4X1_H)|(d1_instr_${client}_d_mode == S_4X1_F);
wire d1_instr_${client}_d_4x1_f = (d1_instr_${client}_d_mode == D_4X1_F);
wire d1_instr_${client}_d_4x1_h = (d1_instr_${client}_d_mode == D_4X1_H);
wire d1_instr_${client}_d_4x1   = (d1_instr_${client}_d_mode == D_4X1_F)|(d1_instr_${client}_d_mode == D_4X1_H);
wire d1_instr_${client}_s_2x2   = (d1_instr_${client}_d_mode == S_2X2_F);
wire d1_instr_${client}_d_2x2   = (d1_instr_${client}_d_mode == D_2X2_F);
wire d1_instr_${client}_is_half = (d1_instr_${client}_s_4x1_h|d1_instr_${client}_d_4x1_h);
";
}

print "
wire d0_uop_instr_read_b_buffer_paddr_normal_en = (d0_uop_instr_0_local_issue_en & (d0_uop_instr_0_local_issue_cnt == 2'd0))|
                                                  (d0_uop_instr_1_local_issue_en & (d0_uop_instr_1_local_issue_cnt == 2'd0));
wire d0_uop_instr_read_b_buffer_paddr_sp_en = (d0_uop_instr_0_local_issue_en & (d0_uop_instr_0_local_issue_cnt == 2'd2) & d0_instr_0_sparse)|
                                              (d0_uop_instr_1_local_issue_en & (d0_uop_instr_1_local_issue_cnt == 2'd2) & d0_instr_1_sparse);
";

foreach my $addr (0..1) {
foreach my $quadrant (0..3) {
print "
wire [$local_b_buffer_addr_bit_width-1:0] d0_instr_uop_q${quadrant}_paddr_${addr}_c0 = d0_uop_instr_read_b_buffer_paddr_normal_en ? d0_instr_ack_check_q${quadrant}_paddr_${addr}_c0 : d0_instr_ack_check_q${quadrant}_paddr_${addr}_c2;
wire [$local_b_buffer_addr_bit_width-1:0] d1_instr_uop_q${quadrant}_paddr_${addr}_c0;

wire [$local_b_buffer_addr_bit_width-1:0] d0_instr_uop_q${quadrant}_paddr_${addr}_c1 = d0_uop_instr_read_b_buffer_paddr_normal_en ? d0_instr_ack_check_q${quadrant}_paddr_${addr}_c1 : d0_instr_ack_check_q${quadrant}_paddr_${addr}_c3;
wire [$local_b_buffer_addr_bit_width-1:0] d1_instr_uop_q${quadrant}_paddr_${addr}_c1;
";
}
}


print "
//only local uop use
wire d1_uop_read_b_buffer_paddr_reg_en =  d0_uop_instr_read_b_buffer_paddr_normal_en | d0_uop_instr_read_b_buffer_paddr_sp_en ;

gc_den_reg #(16*$local_b_buffer_addr_bit_width)
d1_uop_read_b_buffer_paddr_reg(
    .out ({d1_instr_uop_q3_paddr_1_c0,d1_instr_uop_q3_paddr_1_c1,
           d1_instr_uop_q3_paddr_0_c0,d1_instr_uop_q3_paddr_0_c1,
           d1_instr_uop_q2_paddr_1_c0,d1_instr_uop_q2_paddr_1_c1,
           d1_instr_uop_q2_paddr_0_c0,d1_instr_uop_q2_paddr_0_c1,
           d1_instr_uop_q1_paddr_1_c0,d1_instr_uop_q1_paddr_1_c1,
           d1_instr_uop_q1_paddr_0_c0,d1_instr_uop_q1_paddr_0_c1,
           d1_instr_uop_q0_paddr_1_c0,d1_instr_uop_q0_paddr_1_c1,
           d1_instr_uop_q0_paddr_0_c0,d1_instr_uop_q0_paddr_0_c1}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_uop_read_b_buffer_paddr_reg_en), 
    .in  ({d0_instr_uop_q3_paddr_1_c0,d0_instr_uop_q3_paddr_1_c1,
           d0_instr_uop_q3_paddr_0_c0,d0_instr_uop_q3_paddr_0_c1,
           d0_instr_uop_q2_paddr_1_c0,d0_instr_uop_q2_paddr_1_c1,
           d0_instr_uop_q2_paddr_0_c0,d0_instr_uop_q2_paddr_0_c1,
           d0_instr_uop_q1_paddr_1_c0,d0_instr_uop_q1_paddr_1_c1,
           d0_instr_uop_q1_paddr_0_c0,d0_instr_uop_q1_paddr_0_c1,
           d0_instr_uop_q0_paddr_1_c0,d0_instr_uop_q0_paddr_1_c1,
           d0_instr_uop_q0_paddr_0_c0,d0_instr_uop_q0_paddr_0_c1})
);
";

foreach my $client (qw(local remote)){
print "
wire d1_${client}_uop_instr_valid = d1_uop_instr_0_${client}_fifo_pop | d1_uop_instr_1_${client}_fifo_pop;
wire d1_${client}_uop_issue_en = d1_uop_instr_0_${client}_issue_en | d1_uop_instr_1_${client}_issue_en;
wire d1_${client}_uop_instr_is_dummy = d1_uop_instr_0_${client}_issue_en ? d1_uop_instr_0_${client}_is_dummy : d1_uop_instr_1_${client}_is_dummy;
wire [",$n_size_bit_width-1,":0] d1_${client}_uop_instr_uop_id = d1_uop_instr_${client}_uop_id;
wire [1:0] d1_${client}_uop_issue_cnt = d1_uop_instr_0_${client}_issue_en ? d1_uop_instr_0_${client}_issue_cnt : d1_uop_instr_1_${client}_issue_cnt;
wire d1_${client}_uop_instr_0_is_last = d1_uop_instr_0_${client}_is_last & d1_uop_instr_0_${client}_fifo_pop;
wire d1_${client}_uop_instr_1_is_last = d1_uop_instr_1_${client}_is_last & d1_uop_instr_1_${client}_fifo_pop;
wire d1_${client}_uop_split_last_flag = d1_uop_instr_0_${client}_issue_en ? d1_${client}_uop_instr_0_is_last : d1_${client}_uop_instr_1_is_last;
wire d1_${client}_uop_instr_is_last = d1_uop_instr_0_${client}_issue_en ? (d1_instr_${client}_d_2x2 ? d1_${client}_uop_instr_0_is_last : d1_uop_instr_0_is_last) : 
                                                                  (d1_instr_${client}_d_2x2 ? d1_${client}_uop_instr_1_is_last : d1_uop_instr_1_is_last);
";
}

foreach my $addr (0..1) {
foreach my $quadrant (0..3) {
print "
wire [$local_b_buffer_addr_bit_width-1:0] d1_uop_read_b_buffer_q${quadrant}_paddr_${addr};
assign d1_uop_read_b_buffer_q${quadrant}_paddr_${addr} = (d1_local_uop_issue_cnt == 2'd0) ? d1_instr_uop_q${quadrant}_paddr_${addr}_c0 :
                                         (d1_local_uop_issue_cnt == 2'd1) ? d1_instr_uop_q${quadrant}_paddr_${addr}_c1 :
                                         (d1_local_uop_issue_cnt == 2'd2) ? d1_instr_uop_q${quadrant}_paddr_${addr}_c0 : 
                                                                            d1_instr_uop_q${quadrant}_paddr_${addr}_c1;";
print "\n";
}
}

print "
wire d1_instr_local_probe_valid = d1_local_uop_instr_valid & (~d1_local_uop_instr_is_dummy);
wire d1_instr_remote_probe_valid = d1_remote_uop_instr_valid & (~d1_remote_uop_instr_is_dummy);

//2wg : per_quad_op_size use m_orig to calculate, it should be m_orig/2, so here need /2
//1x4 : 4 uop together
//s_2x2 : 2 uop together
wire [7:0] d1_instr_local_total_op_size = (d1_instr_local_1x4) ? (d1_instr_local_per_quad_op_size << 2) :
                                          (d1_instr_local_s_2x2) ? (d1_instr_local_per_quad_op_size << 1) :
                                          (d1_instr_local_d_2x2 | d1_instr_local_d_4x1_f | d1_instr_local_d_4x1_h) ? (d1_instr_local_per_quad_op_size >> 1) :
                                          (d1_instr_local_s_4x1_f | d1_instr_local_s_4x1_h) ? d1_instr_local_per_quad_op_size : 8'd0;

wire [7:0] d1_instr_remote_total_op_size = (d1_instr_remote_d_4x1_h | d1_instr_remote_d_2x2 | d1_instr_remote_d_4x1_f) ? (d1_instr_remote_per_quad_op_size >> 1) : 8'd0;
";
my @probe_cat = (
    # base                              src            dst                k note
    [ 'utchmma_src_bf16_dst_fp32',     'src_is_bf16', 'dst_is_fp32_k0',  '' ],
    [ 'utchmma_src_fp16_dst_fp16',     'src_is_fp16', 'dst_is_fp16_k0',  '' ],
    [ 'utchmma_src_fp16_dst_fp32',     'src_is_fp16', 'dst_is_fp32_k0',  '' ],
    [ 'utchmma_src_tf32_dst_fp32',     'src_is_tf32', 'dst_is_fp32_k1',  '' ],
    [ 'utcimma_src_int8',              'src_is_int8', '',                '' ],
    [ 'utcomma_src_fp4_dst_fp32',      'src_is_fp4',  'dst_is_fp32_k5',  '' ],
    [ 'utcqmma_src_mx_fp4_fp6_fp8_dst_fp32', 'src_is_mx_fp4_fp6_fp8', 'dst_is_fp32_k4', '' ],
    [ 'utcqmma_src_fp4_fp6_fp8_dst_fp32',    'src_is_fp4_fp6_fp8',    'dst_is_fp32_k3', '' ],
);

foreach my $c (@probe_cat) {
    my ($base, $src, $dst) = @$c;
    foreach my $v (['',          ''],                 # dense + sparse
                   ['_sparsity_off', '(!%s_sparse)'],
                   ['_sparsity_on',  '(%s_sparse)' ]) {
        my ($sfx, $sp) = @$v;
        my $loc = join(' & ', grep {$_} ('d1_instr_local_probe_valid',
                                          "d1_instr_local_$src",
                                          ($dst ? "d1_instr_local_$dst" : ''),
                                          ($sp  ? sprintf($sp,'d1_instr_local')  : '')));
        my $rem = join(' & ', grep {$_} ('d1_instr_remote_probe_valid',
                                          "d1_instr_remote_$src",
                                          ($dst ? "d1_instr_remote_$dst" : ''),
                                          ($sp  ? sprintf($sp,'d1_instr_remote') : '')));
        print "
assign ppu_ops_path_tensor_op_${base}${sfx}_inc_temp =
    (($loc)  ? d1_instr_local_total_op_size  : 8'd0) +
    (($rem) ? d1_instr_remote_total_op_size : 8'd0);
";
    }
}


print "
//clear sfb mask";

foreach my $qppu (0..3) {
print "
wire uop_instr_qppu_${qppu}_uop_use_sfb = |(ppu2qppu_${qppu}_uop_info_e1.bs);
wire uop_instr_qppu_${qppu}_sfb_clear_valid = umma_qppu_${qppu}_uop_done & uop_instr_qppu_${qppu}_uop_use_sfb;
wire [",$sfb_n_bit_width-1,":0] uop_instr_qppu_${qppu}_sfb_n = ppu2qppu_${qppu}_uop_info_e1.sfb_n;
wire [",$sfb_set_id_bit_width-1,":0] uop_instr_qppu_${qppu}_sfb_set_id = ppu2qppu_${qppu}_uop_info_e1.sfb_set_id;
";
}

print "
//umma local uop sfb clear
assign umma_uop_sfb_clear_valid = uop_instr_qppu_0_sfb_clear_valid | 
                                  uop_instr_qppu_1_sfb_clear_valid |
                                  uop_instr_qppu_2_sfb_clear_valid |
                                  uop_instr_qppu_3_sfb_clear_valid ;

wire [",4*$sfb_set_number-1,":0] umma_uop_sfb_qppu_0_clear_mask = ((uop_instr_qppu_0_sfb_set_id == ${sfb_set_id_bit_width}'d0) ? ((",4*$sfb_set_number,"'h0001)<<uop_instr_qppu_0_sfb_n) :
                                                  (uop_instr_qppu_0_sfb_set_id == ${sfb_set_id_bit_width}'d1) ? ((",4*$sfb_set_number,"'h0010)<<uop_instr_qppu_0_sfb_n) :
                                                  (uop_instr_qppu_0_sfb_set_id == ${sfb_set_id_bit_width}'d2) ? ((",4*$sfb_set_number,"'h0100)<<uop_instr_qppu_0_sfb_n) :
                                                  (uop_instr_qppu_0_sfb_set_id == ${sfb_set_id_bit_width}'d3) ? ((",4*$sfb_set_number,"'h1000)<<uop_instr_qppu_0_sfb_n) : ",4*$sfb_set_number,"'b0);

wire [",4*$sfb_set_number-1,":0] umma_uop_sfb_qppu_1_clear_mask = ((uop_instr_qppu_1_sfb_set_id == ${sfb_set_id_bit_width}'d0) ? ((",4*$sfb_set_number,"'h0001)<<uop_instr_qppu_1_sfb_n) :
                                                  (uop_instr_qppu_1_sfb_set_id == ${sfb_set_id_bit_width}'d1) ? ((",4*$sfb_set_number,"'h0010)<<uop_instr_qppu_1_sfb_n) :
                                                  (uop_instr_qppu_1_sfb_set_id == ${sfb_set_id_bit_width}'d2) ? ((",4*$sfb_set_number,"'h0100)<<uop_instr_qppu_1_sfb_n) :
                                                  (uop_instr_qppu_1_sfb_set_id == ${sfb_set_id_bit_width}'d3) ? ((",4*$sfb_set_number,"'h1000)<<uop_instr_qppu_1_sfb_n) :",4*$sfb_set_number,"'b0);

wire [",4*$sfb_set_number-1,":0] umma_uop_sfb_qppu_2_clear_mask = ((uop_instr_qppu_2_sfb_set_id == ${sfb_set_id_bit_width}'d0) ? ((",4*$sfb_set_number,"'h0001)<<uop_instr_qppu_2_sfb_n) :
                                                  (uop_instr_qppu_2_sfb_set_id == ${sfb_set_id_bit_width}'d1) ? ((",4*$sfb_set_number,"'h0010)<<uop_instr_qppu_2_sfb_n) :
                                                  (uop_instr_qppu_2_sfb_set_id == ${sfb_set_id_bit_width}'d2) ? ((",4*$sfb_set_number,"'h0100)<<uop_instr_qppu_2_sfb_n) :
                                                  (uop_instr_qppu_2_sfb_set_id == ${sfb_set_id_bit_width}'d3) ? ((",4*$sfb_set_number,"'h1000)<<uop_instr_qppu_2_sfb_n) :",4*$sfb_set_number,"'b0);

wire [",4*$sfb_set_number-1,":0] umma_uop_sfb_qppu_3_clear_mask = ((uop_instr_qppu_3_sfb_set_id == ${sfb_set_id_bit_width}'d0) ? ((",4*$sfb_set_number,"'h0001)<<uop_instr_qppu_3_sfb_n) :
                                                  (uop_instr_qppu_3_sfb_set_id == ${sfb_set_id_bit_width}'d1) ? ((",4*$sfb_set_number,"'h0010)<<uop_instr_qppu_3_sfb_n) :
                                                  (uop_instr_qppu_3_sfb_set_id == ${sfb_set_id_bit_width}'d2) ? ((",4*$sfb_set_number,"'h0100)<<uop_instr_qppu_3_sfb_n) :
                                                  (uop_instr_qppu_3_sfb_set_id == ${sfb_set_id_bit_width}'d3) ? ((",4*$sfb_set_number,"'h1000)<<uop_instr_qppu_3_sfb_n) :",4*$sfb_set_number,"'b0);

assign umma_uop_sfb_clear_mask = ({",4*$sfb_set_number,"{uop_instr_qppu_0_sfb_clear_valid}} & umma_uop_sfb_qppu_0_clear_mask) | 
                                 ({",4*$sfb_set_number,"{uop_instr_qppu_1_sfb_clear_valid}} & umma_uop_sfb_qppu_1_clear_mask) | 
                                 ({",4*$sfb_set_number,"{uop_instr_qppu_2_sfb_clear_valid}} & umma_uop_sfb_qppu_2_clear_mask) | 
                                 ({",4*$sfb_set_number,"{uop_instr_qppu_3_sfb_clear_valid}} & umma_uop_sfb_qppu_3_clear_mask) ;
";


print "
//cmask gen
wire [$cmask_0_data_bit_width-1:0] d1_instr_local_cmask_0 = (!d1_instr_local_cmask_enable) ? ${cmask_0_data_bit_width}'b0 : d1_instr_local_cmask[",$cmask_0_data_bit_width+$cmask_1_data_bit_width+$cmask_2_data_bit_width+$cmask_3_data_bit_width-1,":",$cmask_1_data_bit_width+$cmask_2_data_bit_width+$cmask_3_data_bit_width,"];
wire [$cmask_1_data_bit_width-1:0] d1_instr_local_cmask_1 = (!d1_instr_local_cmask_enable) ? ${cmask_1_data_bit_width}'b0 : d1_instr_local_cmask[",$cmask_1_data_bit_width+$cmask_2_data_bit_width+$cmask_3_data_bit_width-1,":",$cmask_2_data_bit_width+$cmask_3_data_bit_width,"];
wire [$cmask_2_data_bit_width-1:0] d1_instr_local_cmask_2 = (!d1_instr_local_cmask_enable) ? ${cmask_2_data_bit_width}'b0 : d1_instr_local_cmask[",$cmask_2_data_bit_width+$cmask_3_data_bit_width-1,":$cmask_3_data_bit_width];
wire [$cmask_3_data_bit_width-1:0] d1_instr_local_cmask_3 = (!d1_instr_local_cmask_enable) ? ${cmask_3_data_bit_width}'b0 : d1_instr_local_cmask[",$cmask_3_data_bit_width-1,":0];

//ws=1, cmask only has local
wire d1_instr_local_cmask_1x4 = d1_instr_local_ws & (d1_instr_local_d_mode == S_1X4_F);//ws=1
wire d1_instr_local_cmask_2x2 = d1_instr_local_ws & (d1_instr_local_d_mode == S_2X2_F);
wire d1_instr_local_cmask_4x1 = d1_instr_local_ws & (d1_instr_local_d_mode == S_4X1_F);

wire [7:0] d1_instr_q0_cmask_1x4 = (d1_uop_instr_local_uop_id == 6'd0) ? d1_instr_local_cmask_0[1*8-1:0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1) ? d1_instr_local_cmask_0[2*8-1:1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2) ? d1_instr_local_cmask_0[3*8-1:2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3) ? d1_instr_local_cmask_0[4*8-1:3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4) ? d1_instr_local_cmask_0[5*8-1:4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5) ? d1_instr_local_cmask_0[6*8-1:5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6) ? d1_instr_local_cmask_0[7*8-1:6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7) ? d1_instr_local_cmask_0[8*8-1:7*8] : 8'b0;

wire [7:0] d1_instr_q1_cmask_1x4 = (d1_uop_instr_local_uop_id == 6'd0) ? d1_instr_local_cmask_1[1*8-1:0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1) ? d1_instr_local_cmask_1[2*8-1:1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2) ? d1_instr_local_cmask_1[3*8-1:2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3) ? d1_instr_local_cmask_1[4*8-1:3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4) ? d1_instr_local_cmask_1[5*8-1:4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5) ? d1_instr_local_cmask_1[6*8-1:5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6) ? d1_instr_local_cmask_1[7*8-1:6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7) ? d1_instr_local_cmask_1[8*8-1:7*8] : 8'b0;

wire [7:0] d1_instr_q2_cmask_1x4 = (d1_uop_instr_local_uop_id == 6'd0) ? d1_instr_local_cmask_2[1*8-1:0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1) ? d1_instr_local_cmask_2[2*8-1:1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2) ? d1_instr_local_cmask_2[3*8-1:2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3) ? d1_instr_local_cmask_2[4*8-1:3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4) ? d1_instr_local_cmask_2[5*8-1:4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5) ? d1_instr_local_cmask_2[6*8-1:5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6) ? d1_instr_local_cmask_2[7*8-1:6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7) ? d1_instr_local_cmask_2[8*8-1:7*8] : 8'b0;

wire [7:0] d1_instr_q3_cmask_1x4 = (d1_uop_instr_local_uop_id == 6'd0) ? d1_instr_local_cmask_3[1*8-1:0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1) ? d1_instr_local_cmask_3[2*8-1:1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2) ? d1_instr_local_cmask_3[3*8-1:2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3) ? d1_instr_local_cmask_3[4*8-1:3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4) ? d1_instr_local_cmask_3[5*8-1:4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5) ? d1_instr_local_cmask_3[6*8-1:5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6) ? d1_instr_local_cmask_3[7*8-1:6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7) ? d1_instr_local_cmask_3[8*8-1:7*8] : 8'b0;

wire [7:0] d1_instr_q0_cmask_2x2 = (d1_uop_instr_local_uop_id == 6'd0 ) ? d1_instr_local_cmask_0[0*64+1*8-1:0*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1 ) ? d1_instr_local_cmask_0[0*64+2*8-1:0*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2 ) ? d1_instr_local_cmask_0[0*64+3*8-1:0*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3 ) ? d1_instr_local_cmask_0[0*64+4*8-1:0*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4 ) ? d1_instr_local_cmask_0[0*64+5*8-1:0*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5 ) ? d1_instr_local_cmask_0[0*64+6*8-1:0*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6 ) ? d1_instr_local_cmask_0[0*64+7*8-1:0*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7 ) ? d1_instr_local_cmask_0[0*64+8*8-1:0*64+7*8] :
                                   (d1_uop_instr_local_uop_id == 6'd8 ) ? d1_instr_local_cmask_0[1*64+1*8-1:1*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd9 ) ? d1_instr_local_cmask_0[1*64+2*8-1:1*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd10) ? d1_instr_local_cmask_0[1*64+3*8-1:1*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd11) ? d1_instr_local_cmask_0[1*64+4*8-1:1*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd12) ? d1_instr_local_cmask_0[1*64+5*8-1:1*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd13) ? d1_instr_local_cmask_0[1*64+6*8-1:1*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd14) ? d1_instr_local_cmask_0[1*64+7*8-1:1*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd15) ? d1_instr_local_cmask_0[1*64+8*8-1:1*64+7*8] : 8'b0;

wire [7:0] d1_instr_q1_cmask_2x2 = (d1_uop_instr_local_uop_id == 6'd0 ) ? d1_instr_local_cmask_1[0*64+1*8-1:0*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1 ) ? d1_instr_local_cmask_1[0*64+2*8-1:0*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2 ) ? d1_instr_local_cmask_1[0*64+3*8-1:0*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3 ) ? d1_instr_local_cmask_1[0*64+4*8-1:0*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4 ) ? d1_instr_local_cmask_1[0*64+5*8-1:0*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5 ) ? d1_instr_local_cmask_1[0*64+6*8-1:0*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6 ) ? d1_instr_local_cmask_1[0*64+7*8-1:0*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7 ) ? d1_instr_local_cmask_1[0*64+8*8-1:0*64+7*8] :
                                   (d1_uop_instr_local_uop_id == 6'd8 ) ? d1_instr_local_cmask_1[1*64+1*8-1:1*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd9 ) ? d1_instr_local_cmask_1[1*64+2*8-1:1*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd10) ? d1_instr_local_cmask_1[1*64+3*8-1:1*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd11) ? d1_instr_local_cmask_1[1*64+4*8-1:1*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd12) ? d1_instr_local_cmask_1[1*64+5*8-1:1*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd13) ? d1_instr_local_cmask_1[1*64+6*8-1:1*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd14) ? d1_instr_local_cmask_1[1*64+7*8-1:1*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd15) ? d1_instr_local_cmask_1[1*64+8*8-1:1*64+7*8] : 8'b0;

wire [7:0] d1_instr_q0_cmask_4x1 = (d1_uop_instr_local_uop_id == 6'd0)  ? d1_instr_local_cmask_0[0*64+1*8-1:0*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd1)  ? d1_instr_local_cmask_0[0*64+2*8-1:0*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd2)  ? d1_instr_local_cmask_0[0*64+3*8-1:0*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd3)  ? d1_instr_local_cmask_0[0*64+4*8-1:0*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd4)  ? d1_instr_local_cmask_0[0*64+5*8-1:0*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd5)  ? d1_instr_local_cmask_0[0*64+6*8-1:0*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd6)  ? d1_instr_local_cmask_0[0*64+7*8-1:0*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd7)  ? d1_instr_local_cmask_0[0*64+8*8-1:0*64+7*8] :
                                   (d1_uop_instr_local_uop_id == 6'd8)  ? d1_instr_local_cmask_0[1*64+1*8-1:1*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd9)  ? d1_instr_local_cmask_0[1*64+2*8-1:1*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd10) ? d1_instr_local_cmask_0[1*64+3*8-1:1*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd11) ? d1_instr_local_cmask_0[1*64+4*8-1:1*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd12) ? d1_instr_local_cmask_0[1*64+5*8-1:1*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd13) ? d1_instr_local_cmask_0[1*64+6*8-1:1*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd14) ? d1_instr_local_cmask_0[1*64+7*8-1:1*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd15) ? d1_instr_local_cmask_0[1*64+8*8-1:1*64+7*8] :
                                   (d1_uop_instr_local_uop_id == 6'd16) ? d1_instr_local_cmask_0[2*64+1*8-1:2*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd17) ? d1_instr_local_cmask_0[2*64+2*8-1:2*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd18) ? d1_instr_local_cmask_0[2*64+3*8-1:2*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd19) ? d1_instr_local_cmask_0[2*64+4*8-1:2*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd20) ? d1_instr_local_cmask_0[2*64+5*8-1:2*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd21) ? d1_instr_local_cmask_0[2*64+6*8-1:2*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd22) ? d1_instr_local_cmask_0[2*64+7*8-1:2*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd23) ? d1_instr_local_cmask_0[2*64+8*8-1:2*64+7*8] :
                                   (d1_uop_instr_local_uop_id == 6'd24) ? d1_instr_local_cmask_0[3*64+1*8-1:3*64+0*8] :
                                   (d1_uop_instr_local_uop_id == 6'd25) ? d1_instr_local_cmask_0[3*64+2*8-1:3*64+1*8] :
                                   (d1_uop_instr_local_uop_id == 6'd26) ? d1_instr_local_cmask_0[3*64+3*8-1:3*64+2*8] :
                                   (d1_uop_instr_local_uop_id == 6'd27) ? d1_instr_local_cmask_0[3*64+4*8-1:3*64+3*8] :
                                   (d1_uop_instr_local_uop_id == 6'd28) ? d1_instr_local_cmask_0[3*64+5*8-1:3*64+4*8] :
                                   (d1_uop_instr_local_uop_id == 6'd29) ? d1_instr_local_cmask_0[3*64+6*8-1:3*64+5*8] :
                                   (d1_uop_instr_local_uop_id == 6'd30) ? d1_instr_local_cmask_0[3*64+7*8-1:3*64+6*8] :
                                   (d1_uop_instr_local_uop_id == 6'd31) ? d1_instr_local_cmask_0[3*64+8*8-1:3*64+7*8] : 8'b0;
";


print "
//ws=0, only s_4x1_h, s_4x1_f, d_2x2, d_4x1_h, d_4x1_f
wire d1_instr_local_d_half_lane = (d1_instr_local_d_mb_address[${mb_addr_bit_width}-1:${mb_column_id_bit_width}]==${mb_column_id_bit_width}'d16) ? 1'b1 : 1'b0;
wire [31:0] d1_instr_local_q0_rmask = (!d1_instr_local_rmask_enable) ? 32'b0 :
                                      (d1_instr_local_s_4x1_h | d1_instr_local_d_4x1_h) ? (d1_instr_local_d_half_lane ? {d1_instr_local_rmask[31:16],16'd0} : {16'd0,d1_instr_local_rmask[15:0]}) :
                                      (d1_instr_local_d_2x2) ? d1_instr_local_rmask[31:0] :
                                      (d1_instr_local_s_4x1_f | d1_instr_local_d_4x1_f) ? d1_instr_local_rmask[31:0] : 32'b0;

wire [31:0] d1_instr_local_q1_rmask = (!d1_instr_local_rmask_enable) ? 32'b0 :
                                      (d1_instr_local_s_4x1_h | d1_instr_local_d_4x1_h) ? (d1_instr_local_d_half_lane ? {d1_instr_local_rmask[63:48],16'd0} : {16'd0,d1_instr_local_rmask[47:32]}) :
                                      (d1_instr_local_d_2x2) ? d1_instr_local_rmask[63:32] :
                                      (d1_instr_local_s_4x1_f | d1_instr_local_d_4x1_f) ? d1_instr_local_rmask[63:32] : 32'b0;

wire [31:0] d1_instr_local_q2_rmask = (!d1_instr_local_rmask_enable) ? 32'b0 :
                                      (d1_instr_local_s_4x1_h | d1_instr_local_d_4x1_h) ? (d1_instr_local_d_half_lane ? {d1_instr_local_rmask[95:80],16'd0} : {16'd0,d1_instr_local_rmask[79:64]}) :
                                      (d1_instr_local_d_2x2) ? d1_instr_local_rmask[95:64] ://always same as [31:0]
                                      (d1_instr_local_s_4x1_f | d1_instr_local_d_4x1_f) ? d1_instr_local_rmask[95:64] : 32'b0;

wire [31:0] d1_instr_local_q3_rmask = (!d1_instr_local_rmask_enable) ? 32'b0 :
                                      (d1_instr_local_s_4x1_h | d1_instr_local_d_4x1_h) ? (d1_instr_local_d_half_lane ? {d1_instr_local_rmask[127:112],16'd0} : {16'd0,d1_instr_local_rmask[111:96]}) :
                                      (d1_instr_local_d_2x2) ? d1_instr_local_rmask[127:96] ://always same as [63:32]
                                      (d1_instr_local_s_4x1_f | d1_instr_local_d_4x1_f) ? d1_instr_local_rmask[127:96] : 32'b0;

wire d1_instr_remote_d_half_lane = (d1_instr_remote_d_mb_address[${mb_addr_bit_width}-1:${mb_column_id_bit_width}]==${mb_column_id_bit_width}'d16) ? 1'b1 : 1'b0;
wire [31:0] d1_instr_remote_q0_rmask = (!d1_instr_remote_rmask_enable) ? 32'b0 :
                                       (d1_instr_remote_s_4x1_h | d1_instr_remote_d_4x1_h) ? (d1_instr_remote_d_half_lane ? {d1_instr_remote_rmask[31:16],16'd0} : {16'd0,d1_instr_remote_rmask[15:0]}) :
                                       (d1_instr_remote_d_2x2) ? d1_instr_remote_rmask[31:0] :
                                       (d1_instr_remote_s_4x1_f | d1_instr_remote_d_4x1_f) ? d1_instr_remote_rmask[31:0] : 32'b0;

wire [31:0] d1_instr_remote_q1_rmask = (!d1_instr_remote_rmask_enable) ? 32'b0 :
                                       (d1_instr_remote_s_4x1_h | d1_instr_remote_d_4x1_h) ? (d1_instr_remote_d_half_lane ? {d1_instr_remote_rmask[63:48],16'd0} : {16'd0,d1_instr_remote_rmask[47:32]}) :
                                       (d1_instr_remote_d_2x2) ? d1_instr_remote_rmask[63:32] :
                                       (d1_instr_remote_s_4x1_f | d1_instr_remote_d_4x1_f) ? d1_instr_remote_rmask[63:32] : 32'b0;

wire [31:0] d1_instr_remote_q2_rmask = (!d1_instr_remote_rmask_enable) ? 32'b0 :
                                       (d1_instr_remote_s_4x1_h | d1_instr_remote_d_4x1_h) ? (d1_instr_remote_d_half_lane ? {d1_instr_remote_rmask[95:80],16'd0} : {16'd0,d1_instr_remote_rmask[79:64]}) :
                                       (d1_instr_remote_d_2x2) ? d1_instr_remote_rmask[95:64] ://always same as [31:0]
                                       (d1_instr_remote_s_4x1_f | d1_instr_remote_d_4x1_f) ? d1_instr_remote_rmask[95:64] : 32'b0;

wire [31:0] d1_instr_remote_q3_rmask = (!d1_instr_remote_rmask_enable) ? 32'b0 :
                                       (d1_instr_remote_s_4x1_h | d1_instr_remote_d_4x1_h) ? (d1_instr_remote_d_half_lane ? {d1_instr_remote_rmask[127:112],16'd0} : {16'd0,d1_instr_remote_rmask[111:96]}) :
                                       (d1_instr_remote_d_2x2) ? d1_instr_remote_rmask[127:96] ://always same as [63:32]
                                       (d1_instr_remote_s_4x1_f | d1_instr_remote_d_4x1_f) ? d1_instr_remote_rmask[127:96] : 32'b0;
";


print "
/*gc_ppu_mma_pi_ctrl AUTO_TEMPLATE(
  // Inputs
  .clk (clk_gated),
  .local_uop_issue_en (d1_local_uop_issue_en), 
  .remote_uop_issue_en (d1_remote_uop_issue_en),
  .ppu_ramp_up_grant (pwd2ppu_ramp_up_grant),
  .ppu_ramp_down_grant (pwd2ppu_ramp_down_grant),
  .ppu_ramp_up_apply (ppu2pwd_ramp_up_apply),
  .ppu_ramp_down_apply (ppu2pwd_ramp_down_apply),
  .warm_up_state (pi_warm_up_state),
  .fill_dummy_state (pi_fill_dummy_state),
  .active_state (pi_active_state),
  .ramp_down_wait_state (pi_ramp_down_wait_state),
  .ramp_down_state (pi_ramp_down_state),
  .idle_state (pi_idle_state),
  .ramp_up_state (pi_ramp_up_state),
);*/
gc_ppu_mma_pi_ctrl u_mma_pi_ctrl(/*AUTOINST*/
);
";

print "
//select local uop read b buffer paddr
//uop_read_b_buffer addr 0
//no column shift : sparse: uop_num*4+issue_cnt, no-sparse: uop_num*2+issue_cnt[0]
//column shift : sparse: ((column_shift/8)+uop_num)*4+issue_cnt[1:0], no-sparse: ((column_shift/8)+uop_num)*2+issue_cnt[0]
//uop_read_b_buffer addr 1, for column shift
//no column shift or (column shift%8=0): addr1=addr0 
//column shift : sparse: addr1 = addr0+4 , no-sparse: addr1 = addr0+2
//only for local uop
//A dummy group exists only to keep the pipe busy, so in FILL_DUMMY/ACTIVE its tail may be cut
//as soon as a real uop is grantable. The cut may happen on any beat including the pop beat
//itself: the group keeps exactly one valid beat that also carries last, and dummy data is
//discarded downstream, so a one beat group retires its B set slot correctly.
//d1_real_uop_issue_ready is real_uop_issue_ready delayed by exactly one cycle, which is the
//same skew as d1_uop_instr_*_issue_cnt against d0_uop_instr_*_issue_cnt. Both halves of the
//decision therefore look at one single (beat, grant) pair, so the group tail and the phase
//recycle cannot land on different cycles.
wire dummy_local_uop_preempt = d1_dummy_preempt_en & d1_uop_only_dummy_state & d1_real_uop_issue_ready &
                               d1_local_uop_issue_en;
wire dummy_remote_uop_preempt = d1_dummy_preempt_en & d1_uop_only_dummy_state & d1_real_uop_issue_ready &
                                d1_remote_uop_issue_en;
assign uop_read_local_b_buffer_valid = d1_uop_only_dummy_state ? d1_local_uop_issue_en : ((!d1_instr_local_sparse) ? ((d1_local_uop_issue_cnt < 2'd2) & d1_local_uop_issue_en) : d1_local_uop_issue_en);//dummy also need B data
assign uop_read_local_b_buffer_last = d1_uop_only_dummy_state ? (((d1_local_uop_issue_cnt == 2'd3) | dummy_local_uop_preempt) & d1_local_uop_issue_en) : 
                                                            ((!d1_instr_local_sparse) ? ((d1_local_uop_issue_cnt == 2'd1) & d1_local_uop_issue_en) : ((d1_local_uop_issue_cnt == 2'd3) & d1_local_uop_issue_en));
assign uop_read_local_b_buffer_d_mode = d1_uop_only_dummy_state ? ${d_mode_bit_width}'d3 : d1_instr_local_d_mode;
assign uop_read_local_b_buffer_is_dummy = d1_local_uop_instr_is_dummy;
assign uop_read_local_b_buffer_qppu_mask = d1_uop_qppu_mask;
//addr mask: which bank will use addr0 / addr1
assign uop_read_local_b_buffer_mask_shift_bit = d1_uop_only_dummy_state ? 3'd0 : (d1_instr_local_column_shift[2:0] & {3{d1_instr_local_ws}});
assign uop_read_b_buffer_q0_paddr_0 = d1_uop_read_b_buffer_q0_paddr_0;
assign uop_read_b_buffer_q1_paddr_0 = d1_uop_read_b_buffer_q1_paddr_0;
assign uop_read_b_buffer_q2_paddr_0 = d1_uop_read_b_buffer_q2_paddr_0;
assign uop_read_b_buffer_q3_paddr_0 = d1_uop_read_b_buffer_q3_paddr_0;
assign uop_read_b_buffer_q0_paddr_1 = d1_uop_read_b_buffer_q0_paddr_1;
assign uop_read_b_buffer_q1_paddr_1 = d1_uop_read_b_buffer_q1_paddr_1;
assign uop_read_b_buffer_q2_paddr_1 = d1_uop_read_b_buffer_q2_paddr_1;
assign uop_read_b_buffer_q3_paddr_1 = d1_uop_read_b_buffer_q3_paddr_1;
`ifdef VIVANTE_DV_DEBUG
assign uop_read_local_b_buffer_PC_plus_one = d1_instr_local_PC_plus_one;
`endif

//pop remote b buffer
assign uop_read_remote_b_buffer_valid = d1_uop_only_dummy_state ? d1_remote_uop_issue_en : ((!d1_instr_remote_sparse) ? ((d1_remote_uop_issue_cnt < 2'd2) & d1_remote_uop_issue_en) : d1_remote_uop_issue_en);
assign uop_read_remote_b_buffer_d_mode = d1_uop_only_dummy_state ? ${d_mode_bit_width}'d3 : d1_instr_remote_d_mode;
assign uop_read_remote_b_buffer_last = d1_uop_only_dummy_state ? (((d1_remote_uop_issue_cnt == 2'd3) | dummy_remote_uop_preempt) & d1_remote_uop_issue_en) : 
                                                             ((!d1_instr_remote_sparse) ? ((d1_remote_uop_issue_cnt == 2'd1) & d1_remote_uop_issue_en) : ((d1_remote_uop_issue_cnt == 2'd3) & d1_remote_uop_issue_en));
assign uop_read_remote_b_buffer_is_dummy = d1_remote_uop_instr_is_dummy;
assign uop_read_remote_b_buffer_qppu_mask = d1_uop_qppu_mask;
`ifdef VIVANTE_DV_DEBUG
assign uop_read_remote_b_buffer_PC_plus_one = d1_instr_remote_PC_plus_one;
`endif
";

print "
//ref cnt dec
//whether column shift, ref cnt dec will dec in order by uop, mbshift ref cnt will clear by umma_instr_clear
wire d1_local_uop_instr_last_flag = d1_uop_instr_0_local_issue_en ? d1_uop_instr_0_local_is_last : d1_uop_instr_1_local_is_last;
wire b_read_req_cnt_last = d1_local_uop_issue_en & (~d1_local_uop_instr_is_dummy) & d1_local_uop_instr_last_flag & (d1_local_uop_issue_cnt == 2'd3);
wire [6:0] b_read_req_cnt;
wire b_read_req_cnt_inc = (uop_read_local_b_buffer_valid & (!uop_read_local_b_buffer_is_dummy));
wire [6:0] b_read_req_cnt_nxt = b_read_req_cnt_last ? 7'd0 : b_read_req_cnt_inc ? (b_read_req_cnt + 1'b1) : b_read_req_cnt;
wire b_read_req_cnt_reg_en = b_read_req_cnt_inc | b_read_req_cnt_last;
gc_dren_reg #(7, {7'b0}) b_read_req_cnt_reg(.clk(clk_gated), .reset_(reset_),
  .en (b_read_req_cnt_reg_en),
  .in (b_read_req_cnt_nxt),
  .out(b_read_req_cnt)
);

wire [2:0] ref_cnt_uop_b_quadrant_num = d1_instr_local_1x4 ? 3'd4 : d1_instr_local_s_2x2 ? 3'd2 : 3'd1; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [2:0] ref_cnt_uop_b_sub_buf_num = d1_instr_local_b_sub_buf_num; //1,2,4
wire [1:0] ref_cnt_uop_b_sub_buf_id = (ref_cnt_uop_b_sub_buf_num == 3'd4) ? {d1_instr_local_p_buf_sel[0],d1_instr_local_p_buf_sel[1]} : d1_instr_local_p_buf_sel; //0:b0, 1:b2, 2:b1, 3:b3
wire [2:0] ref_cnt_uop_b_quadrant_size_shift_bit = (ref_cnt_uop_b_quadrant_num == 3'd1) ? 3'd7 : (ref_cnt_uop_b_quadrant_num == 3'd2) ? 3'd6 : 3'd5; //the lanes from first quadrant to the next quadrant
wire [2:0] ref_cnt_uop_b_sub_buf_size_shift_bit = (ref_cnt_uop_b_sub_buf_num == 3'd1) ? ref_cnt_uop_b_quadrant_size_shift_bit : (ref_cnt_uop_b_sub_buf_num == 3'd2) ? 3'd4 : 3'd3;//each sub buffer size

wire [1:0] ref_cnt_uop_b_quadrant_num_shift_bit = d1_instr_local_1x4 ? 2'd2 : d1_instr_local_s_2x2 ? 2'd1 : 2'd0; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [1:0] ref_cnt_uop_b_sub_buf_num_shift_bit = (ref_cnt_uop_b_sub_buf_num == 3'd4) ? 2'd2 : (ref_cnt_uop_b_sub_buf_num == 3'd2) ? 2'd1 : 2'd0; //1,2,4
wire [$local_b_buffer_addr_bit_width:0] ref_cnt_uop_b_sub_buf_vaddr_max = ((8'd128 >> ref_cnt_uop_b_quadrant_num_shift_bit) >> ref_cnt_uop_b_sub_buf_num_shift_bit); //the size of buffer, 1~vaddr_max

wire [$local_b_buffer_addr_bit_width-1:0] ref_cnt_q0_dec_paddr_temp;
assign ref_cnt_q0_dec_paddr_temp = b_buffer_paddr(d1_instr_local_b_buffer_base_addr,
                                                  b_read_req_cnt,
                                                  ref_cnt_uop_b_sub_buf_vaddr_max,
                                                  ref_cnt_uop_b_sub_buf_num,
                                                  ref_cnt_uop_b_sub_buf_id,
                                                  2'd0,
                                                  ref_cnt_uop_b_quadrant_size_shift_bit,
                                                  ref_cnt_uop_b_sub_buf_size_shift_bit);

wire [",$local_b_buffer_addr_bit_width-1,":0] ref_cnt_q1_dec_paddr_temp = ref_cnt_q0_dec_paddr_temp + (2'd1 << ref_cnt_uop_b_quadrant_size_shift_bit); //quadrant1
wire [",$local_b_buffer_addr_bit_width-1,":0] ref_cnt_q2_dec_paddr_temp = ref_cnt_q0_dec_paddr_temp + (2'd2 << ref_cnt_uop_b_quadrant_size_shift_bit); //quadrant2
wire [",$local_b_buffer_addr_bit_width-1,":0] ref_cnt_q3_dec_paddr_temp = ref_cnt_q0_dec_paddr_temp + (2'd3 << ref_cnt_uop_b_quadrant_size_shift_bit); //quadrant3

wire ref_cnt_normal_dec_valid = uop_read_local_b_buffer_valid & (!uop_read_local_b_buffer_is_dummy);
wire ref_cnt_q0_dec_valid_temp = ref_cnt_normal_dec_valid;
wire ref_cnt_q1_dec_valid_temp = (d1_instr_local_1x4 | d1_instr_local_s_2x2) ? ref_cnt_normal_dec_valid : 1'b0;
wire ref_cnt_q2_dec_valid_temp = d1_instr_local_1x4 & ref_cnt_normal_dec_valid;
wire ref_cnt_q3_dec_valid_temp = d1_instr_local_1x4 & ref_cnt_normal_dec_valid;
";

foreach my $quadrant (0...3){
print "
gc_dren_reg #(1, {1'd0})
ref_cnt_q${quadrant}_dec_valid_reg(
    .out (ref_cnt_q${quadrant}_dec_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{ref_cnt_q${quadrant}_dec_valid_temp,ref_cnt_q${quadrant}_dec_valid}), 
    .in  (ref_cnt_q${quadrant}_dec_valid_temp)
);

gc_den_reg #($local_b_buffer_addr_bit_width)
ref_cnt_q${quadrant}_dec_paddr_reg(
    .out (ref_cnt_q${quadrant}_dec_addr), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ref_cnt_q${quadrant}_dec_valid_temp), 
    .in  (ref_cnt_q${quadrant}_dec_paddr_temp)
);

`ifdef VIVANTE_DV_DEBUG
assign ref_cnt_dbg_q${quadrant}_dec_valid = ref_cnt_q${quadrant}_dec_valid;
assign ref_cnt_dbg_q${quadrant}_dec_addr = ref_cnt_q${quadrant}_dec_addr;
`endif
";
}

print "
`ifdef VIVANTE_DV_DEBUG
gc_den_reg #($pc_width)
ref_cnt_dec_PC_plus_one_reg(
    .out (ref_cnt_dbg_dec_PC_plus_one), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ref_cnt_normal_dec_valid), 
    .in  (d1_instr_local_PC_plus_one)
);
`endif
";

foreach my $instr (0..1){
print "
//clear inst ${instr}
wire [1:0] uop_instr_${instr}_last_cnt;
assign uop_instr_${instr}_last_cnt_dbg = uop_instr_${instr}_last_cnt;
wire uop_instr_${instr}_local_last_inc = d0_normal_uop_instr_${instr}_local_fifo_pop & uop_instr_${instr}_local_is_last;
wire uop_instr_${instr}_remote_last_inc = d0_normal_uop_instr_${instr}_remote_fifo_pop & uop_instr_${instr}_remote_is_last;
wire [1:0] uop_instr_${instr}_last_cnt_nxt = umma_instr_${instr}_clear ? 2'd0 : (uop_instr_${instr}_last_cnt + uop_instr_${instr}_local_last_inc + uop_instr_${instr}_remote_last_inc);

wire uop_instr_${instr}_last_cnt_reg_en = uop_instr_${instr}_local_last_inc | uop_instr_${instr}_remote_last_inc | umma_instr_${instr}_clear;

gc_dren_reg #(2, {2'd0})
d1_uop_instr_${instr}_last_cnt_reg(
    .out (uop_instr_${instr}_last_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_instr_${instr}_last_cnt_reg_en), 
    .in  (uop_instr_${instr}_last_cnt_nxt)
);

//flop flag to wait LS data all return
wire uop_instr_${instr}_local_last = umma_instr_${instr}_local_clear ? 1'd0 : uop_instr_${instr}_local_last_inc ? 1'b1 : uop_instr_${instr}_local_last_flop;
wire uop_instr_${instr}_local_last_flop_reg_en = umma_instr_${instr}_local_clear | uop_instr_${instr}_local_last_inc;
gc_dren_reg #(1, {1'd0})
uop_instr_${instr}_local_last_flop_reg(
    .out (uop_instr_${instr}_local_last_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_instr_${instr}_local_last_flop_reg_en), 
    .in  (uop_instr_${instr}_local_last)
);

wire uop_instr_${instr}_remote_last = uop_instr_${instr}_remote_last_inc;
gc_dren_reg #(1, {1'd0})
uop_instr_${instr}_remote_last_flop_reg(
    .out (uop_instr_${instr}_remote_last_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{uop_instr_${instr}_remote_last,uop_instr_${instr}_remote_last_flop}), 
    .in  (uop_instr_${instr}_remote_last)
);

wire d1_uop_instr_${instr}_2wg_last = (uop_instr_${instr}_last_cnt == 2'd2);
wire d1_uop_instr_${instr}_1wg_last = uop_instr_${instr}_local_last_flop;
assign d1_uop_instr_${instr}_is_last = (d0_instr_${instr}_d_2x2 | d0_instr_${instr}_d_4x1) ? d1_uop_instr_${instr}_2wg_last : d1_uop_instr_${instr}_1wg_last;
";
}


print "
wire [$d_mode_bit_width-1:0] d0_instr_local_d_mode = d0_instr_local_info[$d_mode_msb:$d_mode_lsb];
wire [$b_sub_buf_num_bit_width-1:0] d0_instr_local_b_sub_buf_num = d0_instr_local_info[$b_sub_buf_num_msb:$b_sub_buf_num_lsb];
wire [$b_buf_sel_bit_width-1:0] d0_instr_local_p_buf_sel = d0_instr_local_info[$p_buf_sel_msb:$p_buf_sel_lsb];
wire         d0_instr_local_ws = d0_instr_local_info[$ws_msb:$ws_lsb];
wire         d0_instr_local_sparse = d0_instr_local_info[$sp_msb:$sp_lsb];
wire [$n_size_bit_width-1:0] d0_instr_local_n_size = d0_instr_local_info[$n_size_msb:$n_size_lsb];
wire [$max_shift_bit_width-1:0] d0_instr_local_max_shift = d0_instr_local_info[$max_shift_msb:$max_shift_lsb];
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d0_instr_local_PC_plus_one = d0_instr_local_info[$umma_instr_info_bit_width+$pc_width-1:$umma_instr_info_bit_width];
`endif

wire umma_clear_ws;
wire umma_clear_sparse;
wire [",$d_mode_bit_width-1,":0] umma_clear_d_mode;
wire [",$b_sub_buf_num_bit_width-1,":0] umma_clear_sub_buf_num;
wire [",$b_buf_sel_bit_width-1,":0] umma_clear_p_buf_sel;
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_clear_b_buffer_base_addr;
wire umma_clear_b_reuse_hit;
wire [",$max_shift_bit_width-1,":0] umma_clear_max_shift;
wire [",$n_size_bit_width-1,":0] umma_clear_n_size;

wire umma_instr_local_clear_info_reg_en = uop_instr_0_local_last_inc | uop_instr_1_local_last_inc;
gc_den_reg #(",1+1+$d_mode_bit_width+$b_sub_buf_num_bit_width+$b_buf_sel_bit_width+$local_b_buffer_addr_bit_width+1+$max_shift_bit_width+$n_size_bit_width,")
umma_instr_local_clear_info_reg(
    .out ({umma_clear_ws,
           umma_clear_sparse,
           umma_clear_d_mode,
           umma_clear_sub_buf_num,
           umma_clear_p_buf_sel,
           umma_clear_b_buffer_base_addr,
           umma_clear_b_reuse_hit,
           umma_clear_max_shift,
           umma_clear_n_size}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_local_clear_info_reg_en), 
    .in  ({d0_instr_local_ws,
           d0_instr_local_sparse,
           d0_instr_local_d_mode,
           d0_instr_local_b_sub_buf_num,
           d0_instr_local_p_buf_sel,
           d0_instr_local_b_buffer_base_addr,
           d0_instr_local_b_reuse_hit,
           d0_instr_local_max_shift,
           d0_instr_local_n_size})
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] umma_clear_PC_plus_one;
gc_den_reg #($pc_width)
umma_clear_PC_plus_one_reg(
    .out (umma_clear_PC_plus_one), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_instr_local_clear_info_reg_en), 
    .in  (d0_instr_local_PC_plus_one)
);
`endif
";

foreach my $entry (0 .. $entry_number_m1) {
print "
wire l1lstx_data_entry_${entry}_last = l1lstx_data_valid & l1lstx_data_last & (l1lstx_data_entry_id == ${entry_id_bit_width}'d${entry});
wire l1lstx_data_entry_${entry}_last_flop;

wire l1lstx_data_entry_${entry}_last_flop_nxt = umma_instr_entry_${entry}_clear ? 1'b0 : (l1lstx_data_entry_${entry}_last ? 1'b1 : l1lstx_data_entry_${entry}_last_flop);
wire l1lstx_data_entry_${entry}_last_flop_reg_en = l1lstx_data_entry_${entry}_last | umma_instr_entry_${entry}_clear;
gc_dren_reg #(1, {1'd0})
l1lstx_data_entry_${entry}_last_flop_reg(
    .out (l1lstx_data_entry_${entry}_last_flop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (l1lstx_data_entry_${entry}_last_flop_reg_en), 
    .in  (l1lstx_data_entry_${entry}_last_flop_nxt)
);
";
}

foreach my $instr (0..1){
print "
wire l1lstx_data_instr_${instr}_last_flop = (umma_instr_${instr}_valid & (d0_instr_${instr}_entry_id == 2'd0)) ? l1lstx_data_entry_0_last_flop :
                                     (umma_instr_${instr}_valid & (d0_instr_${instr}_entry_id == 2'd1)) ? l1lstx_data_entry_1_last_flop :
                                     (umma_instr_${instr}_valid & (d0_instr_${instr}_entry_id == 2'd2)) ? l1lstx_data_entry_2_last_flop : 1'b0;

wire umma_instr_${instr}_last = (d0_instr_${instr}_d_2x2 | d0_instr_${instr}_d_4x1) ? d1_uop_instr_${instr}_2wg_last : d1_uop_instr_${instr}_1wg_last;
assign umma_instr_${instr}_clear = d0_instr_${instr}_b_reuse_hit ? umma_instr_${instr}_last : (l1lstx_data_instr_${instr}_last_flop & umma_instr_${instr}_last);
assign umma_instr_${instr}_clear_entry_id = d0_instr_${instr}_entry_id;

assign umma_instr_${instr}_local_clear = d0_instr_${instr}_b_reuse_hit ? d1_uop_instr_${instr}_1wg_last : (l1lstx_data_instr_${instr}_last_flop & d1_uop_instr_${instr}_1wg_last);
assign umma_instr_${instr}_remote_clear = uop_instr_${instr}_remote_last_flop;

assign umma_clear_instr_${instr}_dec_valid = umma_instr_${instr}_local_clear;//only local
";
}

foreach my $entry (0 .. 2) {
print "
assign umma_instr_entry_${entry}_clear = (umma_instr_0_clear & (umma_instr_0_clear_entry_id == 2'd${entry})) | (umma_instr_1_clear & (umma_instr_1_clear_entry_id == 2'd${entry}));";
}

print " 

//clear max shift dec ref/ack cnt
assign ack_vector_clear_valid = umma_instr_0_local_clear | umma_instr_1_local_clear;
assign ack_vector_clear_entry_id = umma_instr_0_local_clear ? d0_instr_0_entry_id : d0_instr_1_entry_id;

wire umma_cnt_need_clear = umma_clear_ws & (umma_clear_max_shift != 2'd0);
wire umma_clear_dec_valid = (umma_clear_instr_0_dec_valid | umma_clear_instr_1_dec_valid) & umma_cnt_need_clear;
wire umma_clear_1x4 = (umma_clear_d_mode == S_1X4_F);
wire umma_clear_s_2x2 = (umma_clear_d_mode == S_2X2_F);

wire [2:0] umma_clear_b_quadrant_num = umma_clear_1x4 ? 3'd4 : umma_clear_s_2x2 ? 3'd2 : 3'd1; //1:4x1 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [2:0] umma_clear_b_sub_buf_num = umma_clear_sub_buf_num; //1,2,4
wire [1:0] umma_clear_b_sub_buf_id = (umma_clear_sub_buf_num == 3'd4) ? {umma_clear_p_buf_sel[0],umma_clear_p_buf_sel[1]} : umma_clear_p_buf_sel; //0:b0, 1:b2, 2:b1, 3:b3
wire [2:0] umma_clear_b_quadrant_size_shift_bit = (umma_clear_b_quadrant_num == 3'd1) ? 3'd7 : (umma_clear_b_quadrant_num == 3'd2) ? 3'd6 : 3'd5; 
wire [2:0] umma_clear_b_sub_buf_size_shift_bit = (umma_clear_sub_buf_num == 3'd1) ? umma_clear_b_quadrant_size_shift_bit : (umma_clear_sub_buf_num == 3'd2) ? 3'd4 : 3'd3;//each sub buffer size

wire [1:0] umma_clear_b_quadrant_num_shift_bit = umma_clear_1x4 ? 2'd2 : umma_clear_s_2x2 ? 2'd1 : 2'd0; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [1:0] umma_clear_b_sub_buf_num_shift_bit = (umma_clear_b_sub_buf_num == 3'd4) ? 2'd2 : (umma_clear_b_sub_buf_num == 3'd2) ? 2'd1 : 2'd0; //1,2,4
wire [$local_b_buffer_addr_bit_width:0] umma_clear_b_sub_buf_vaddr_max = ((8'd128 >> umma_clear_b_quadrant_num_shift_bit) >> umma_clear_b_sub_buf_num_shift_bit); //the size of buffer, 1~vaddr_max

//calculate the maxshift clear range
wire [4:0] umma_clear_per_quad_max_shift_lane = umma_clear_sparse ? (umma_clear_max_shift == 2'd3) ? (3'd4<<2) : (umma_clear_max_shift<<2) :
                                                                    (umma_clear_max_shift == 2'd3) ? (3'd4<<1) : (umma_clear_max_shift<<1) ;//16,8,4,2
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_clear_normal_b_lane = umma_clear_sparse ? (umma_clear_n_size<<2) : (umma_clear_n_size<<1);
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_clear_per_quad_normal_b_lane;
assign umma_clear_per_quad_normal_b_lane = umma_clear_1x4 ? (umma_clear_normal_b_lane >> 2) :
                                           umma_clear_s_2x2 ? (umma_clear_normal_b_lane >> 1) : umma_clear_normal_b_lane;
";

print "
//2 cycle to clear maxshift lane: up to 8 lanes per quadrant per cycle covers the largest
//max_shift case (16 lanes) in two beats. The short burst also keeps the whole clear inside
//the window before the next instruction's last-uop pulse can reload the geometry registers,
//so a later clear cannot be cut in half by its successor.
wire umma_cnt_clear_cnt_clr_valid;
wire umma_cnt_clear_flag;
wire umma_cnt_clear_flag_set_valid = umma_clear_dec_valid;
wire umma_cnt_clear_flag_clr_valid = umma_cnt_clear_cnt_clr_valid;
wire umma_cnt_clear_flag_nxt = umma_cnt_clear_flag_clr_valid ? 1'b0 : (umma_cnt_clear_flag_set_valid ? 1'b1 : umma_cnt_clear_flag);
wire umma_cnt_clear_flag_reg_en = umma_cnt_clear_flag_clr_valid | umma_cnt_clear_flag_set_valid;

gc_dren_reg #(1, {1'd0})
umma_cnt_clear_flag_reg(
    .out (umma_cnt_clear_flag), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_cnt_clear_flag_reg_en), 
    .in  (umma_cnt_clear_flag_nxt)
);

wire umma_cnt_clear_cnt;
wire umma_cnt_clear_cnt_set_valid = umma_clear_dec_valid | umma_cnt_clear_flag;
assign umma_cnt_clear_cnt_clr_valid = (umma_clear_per_quad_max_shift_lane == 5'd16) ? (umma_cnt_clear_cnt == 1'd1) : (umma_cnt_clear_cnt == 1'd0);
wire umma_cnt_clear_cnt_nxt = umma_cnt_clear_cnt_clr_valid ? 1'd0 : (umma_cnt_clear_cnt_set_valid ? (umma_cnt_clear_cnt + 1'd1) : umma_cnt_clear_cnt);
wire umma_cnt_clear_cnt_reg_en = umma_cnt_clear_cnt_clr_valid | umma_cnt_clear_cnt_set_valid;

gc_dren_reg #(1, {1'd0})
umma_cnt_clear_cnt_reg(
    .out (umma_cnt_clear_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_cnt_clear_cnt_reg_en), 
    .in  (umma_cnt_clear_cnt_nxt)
);

wire umma_cnt_q0_clear_flag = umma_cnt_clear_cnt_set_valid;
wire umma_cnt_q1_clear_flag = (umma_clear_s_2x2 | umma_clear_1x4) & umma_cnt_clear_cnt_set_valid;
wire umma_cnt_q2_clear_flag = umma_clear_1x4 & umma_cnt_clear_cnt_set_valid;
wire umma_cnt_q3_clear_flag = umma_clear_1x4 & umma_cnt_clear_cnt_set_valid;

//each cycle clears up to 8 lanes. max_shift=1 and sp=0 needs only 2 lanes, max_shift=2
//or max_shift=1 with sp=1 needs 4, and everything above uses all 8.
wire [7:0] umma_cnt_clear_lane_mask = (umma_clear_per_quad_max_shift_lane == 5'd2) ? 8'b0000_0011 :
                                      (umma_clear_per_quad_max_shift_lane == 5'd4) ? 8'b0000_1111 : 8'b1111_1111;

gc_den_reg #(8)
ref_cnt_clear_lane_mask_reg(
    .out (ref_cnt_clear_lane_mask), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_cnt_clear_cnt_set_valid), 
    .in  (umma_cnt_clear_lane_mask)
);

`ifdef VIVANTE_DV_DEBUG
assign ref_cnt_dbg_clear_lane_mask = ref_cnt_clear_lane_mask;

gc_den_reg #($pc_width)
ref_cnt_dbg_clear_PC_plus_one_reg(
    .out (ref_cnt_dbg_clear_PC_plus_one), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_cnt_clear_cnt_set_valid), 
    .in  (umma_clear_PC_plus_one)
);
`endif
";


foreach my $shift (0..7) {
   print "
wire [$local_b_buffer_addr_bit_width-1:0] umma_clear_b_buffer_shift_offset_vaddr_${shift} = umma_clear_per_quad_normal_b_lane + ${local_b_buffer_addr_bit_width}'d${shift} + (umma_cnt_clear_cnt << 3);
wire [$local_b_buffer_addr_bit_width-1:0] umma_cnt_q0_clear_addr_shift_${shift};
assign umma_cnt_q0_clear_addr_shift_${shift} = b_buffer_paddr(umma_clear_b_buffer_base_addr,
                                                  umma_clear_b_buffer_shift_offset_vaddr_${shift},//jump normal b lane to clear maxshift
                                                  umma_clear_b_sub_buf_vaddr_max,
                                                  umma_clear_b_sub_buf_num,
                                                  umma_clear_b_sub_buf_id,
                                                  2'd0,
                                                  umma_clear_b_quadrant_size_shift_bit,
                                                  umma_clear_b_sub_buf_size_shift_bit);

wire [",$local_b_buffer_addr_bit_width-1,":0] umma_cnt_q1_clear_addr_shift_${shift} = umma_cnt_q0_clear_addr_shift_${shift} + (2'd1 << umma_clear_b_quadrant_size_shift_bit); //quadrant1
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_cnt_q2_clear_addr_shift_${shift} = umma_cnt_q0_clear_addr_shift_${shift} + (2'd2 << umma_clear_b_quadrant_size_shift_bit); //quadrant2
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_cnt_q3_clear_addr_shift_${shift} = umma_cnt_q0_clear_addr_shift_${shift} + (2'd3 << umma_clear_b_quadrant_size_shift_bit); //quadrant3

gc_dren_reg #(4*$local_b_buffer_addr_bit_width, {4*${local_b_buffer_addr_bit_width}{1'd0}})
ref_cnt_clear_addr_shift_${shift}_reg(
    .out ({ref_cnt_q0_clear_addr_shift_${shift},
           ref_cnt_q1_clear_addr_shift_${shift},
           ref_cnt_q2_clear_addr_shift_${shift},
           ref_cnt_q3_clear_addr_shift_${shift}}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_cnt_clear_cnt_set_valid), 
    .in  ({umma_cnt_q0_clear_addr_shift_${shift},
           umma_cnt_q1_clear_addr_shift_${shift},
           umma_cnt_q2_clear_addr_shift_${shift},
           umma_cnt_q3_clear_addr_shift_${shift}})
);


`ifdef VIVANTE_DV_DEBUG
assign ref_cnt_dbg_q0_clear_addr_${shift} = ref_cnt_q0_clear_addr_shift_${shift};
assign ref_cnt_dbg_q1_clear_addr_${shift} = ref_cnt_q1_clear_addr_shift_${shift};
assign ref_cnt_dbg_q2_clear_addr_${shift} = ref_cnt_q2_clear_addr_shift_${shift};
assign ref_cnt_dbg_q3_clear_addr_${shift} = ref_cnt_q3_clear_addr_shift_${shift};
`endif
";

}

foreach my $quadrant (0..3) {
print "
gc_dren_reg #(1, {1'd0})
ref_cnt_q${quadrant}_clear_valid_reg(
    .out (ref_cnt_q${quadrant}_clear_valid), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{umma_cnt_q${quadrant}_clear_flag,ref_cnt_q${quadrant}_clear_valid}), 
    .in  (umma_cnt_q${quadrant}_clear_flag)
);

`ifdef VIVANTE_DV_DEBUG
assign ref_cnt_dbg_q${quadrant}_clear_valid = ref_cnt_q${quadrant}_clear_valid;
`endif
";
}



print "
// =========================================================================
// Local B buffer data count
// Beats resident in local B buffer that are not yet consumed by an issued local
// uop. It mirrors the b buffer ref cnt bookkeeping, so the two cases where the
// legacy pop times 2/4 accounting drifted are covered by the same events that the
// ref cnt itself uses: a reuse instruction loads nothing but consumes a whole
// sub buffer (inc one image at handoff), and the max shift margin lanes are
// loaded but never consumed by a uop (dec them with the ref cnt clear window).
// inc: each returned l1lstx beat, plus the reused sub buffer image at handoff
// dec: each consumed local uop beat, plus each retired max shift margin lane
// =========================================================================

wire [6:0] d0_instr_0_b_lane_normal = (d0_instr_0_d_2x2 | d0_instr_0_d_4x1) ? d0_instr_0_sparse ? ((d0_instr_0_n_size>>1)<<2) : ((d0_instr_0_n_size>>1)<<1): //N/2 and sp
                                                                              d0_instr_0_sparse ? (d0_instr_0_n_size<<2) : (d0_instr_0_n_size<<1);//N and sp
wire [4:0] d0_instr_0_b_lane_shift = d0_instr_0_sparse ? (d0_instr_0_max_shift == 2'd3) ? (3'd4<<2) : (d0_instr_0_max_shift<<2) :
                                                         (d0_instr_0_max_shift == 2'd3) ? (3'd4<<1) : (d0_instr_0_max_shift<<1) ;

wire [6:0] d0_instr_1_b_lane_normal = (d0_instr_1_d_2x2 | d0_instr_1_d_4x1) ? d0_instr_1_sparse ? ((d0_instr_1_n_size>>1)<<2) : ((d0_instr_1_n_size>>1)<<1): //N/2 and sp
                                                                              d0_instr_1_sparse ? (d0_instr_1_n_size<<2) : (d0_instr_1_n_size<<1);//N and sp
wire [4:0] d0_instr_1_b_lane_shift = d0_instr_1_sparse ? (d0_instr_1_max_shift == 2'd3) ? (3'd4<<2) : (d0_instr_1_max_shift<<2) :
                                                         (d0_instr_1_max_shift == 2'd3) ? (3'd4<<1) : (d0_instr_1_max_shift<<1) ;

wire [6:0] d0_b_lane_normal = ({7{d0_uop_split_0_local_valid}} & d0_instr_0_b_lane_normal) | ({7{d0_uop_split_1_local_valid}} & d0_instr_1_b_lane_normal);
wire [6:0] d0_b_lane_shift = ({7{d0_uop_split_0_local_valid}} & d0_instr_0_b_lane_shift) | ({7{d0_uop_split_1_local_valid}} & d0_instr_1_b_lane_shift);

wire local_b_cnt_reuse_inc_valid = (d0_uop_split_0_local_valid & d0_instr_0_b_reuse_hit) | (d0_uop_split_1_local_valid & d0_instr_1_b_reuse_hit);
wire [7:0] local_b_cnt_reuse_inc_num = {1'b0, d0_b_lane_normal} + {1'b0, d0_b_lane_shift};

wire local_b_cnt_beat_inc_valid = l1lstx_data_valid | local_b_cnt_reuse_inc_valid;
wire [7:0] local_b_cnt_beat_inc_num = {7'd0, l1lstx_data_valid} + ({8{local_b_cnt_reuse_inc_valid}} & local_b_cnt_reuse_inc_num);

//consumed lanes per cycle, reuse included: a reuse uop reads the buffer as well.
//ref_cnt_qX_dec_valid are the exact registered pulses the ref cnt itself consumes,
//one lane per active quadrant, so a multi quadrant d-mode decs all its quadrants in
//the same cycle and any back to back behaviour is inherited instead of re-derived
wire [2:0] local_b_cnt_beat_dec_num = {2'd0, ref_cnt_q0_dec_valid} + {2'd0, ref_cnt_q1_dec_valid} + {2'd0, ref_cnt_q2_dec_valid} + {2'd0, ref_cnt_q3_dec_valid};
wire local_b_cnt_beat_dec_valid = ref_cnt_q0_dec_valid | ref_cnt_q1_dec_valid | ref_cnt_q2_dec_valid | ref_cnt_q3_dec_valid;

//margin lanes are retired quadrant by quadrant, popcount(lane_mask) lanes per
//active quadrant and per cycle, which is exactly what the ref cnt clears
wire [3:0] local_b_cnt_margin_lane_num = {3'd0, ref_cnt_clear_lane_mask[0]} + {3'd0, ref_cnt_clear_lane_mask[1]} +
                                         {3'd0, ref_cnt_clear_lane_mask[2]} + {3'd0, ref_cnt_clear_lane_mask[3]} +
                                         {3'd0, ref_cnt_clear_lane_mask[4]} + {3'd0, ref_cnt_clear_lane_mask[5]} +
                                         {3'd0, ref_cnt_clear_lane_mask[6]} + {3'd0, ref_cnt_clear_lane_mask[7]};
wire local_b_cnt_margin_dec_valid = ref_cnt_q0_clear_valid | ref_cnt_q1_clear_valid | ref_cnt_q2_clear_valid | ref_cnt_q3_clear_valid;
wire [5:0] local_b_cnt_margin_dec_num = ({6{local_b_cnt_margin_dec_valid}} & {2'd0, local_b_cnt_margin_lane_num});

//width: 128 lanes x at most 3 owners (b buffer ref cnt is 2 bit) plus the in flight
//margin, so the count can never wrap before the buffer is drained
wire [9:0] local_b_buffer_data_cnt_nxt = local_b_buffer_data_cnt
                                       + {2'd0, local_b_cnt_beat_inc_num}
                                       - {7'd0, local_b_cnt_beat_dec_num}
                                       - {4'd0, local_b_cnt_margin_dec_num};
wire local_b_buffer_data_cnt_reg_en = local_b_cnt_beat_inc_valid | local_b_cnt_beat_dec_valid |
                                      local_b_cnt_margin_dec_valid;

gc_dren_reg #(10,{10'd0})
local_b_buffer_data_cnt_reg(
    .out (local_b_buffer_data_cnt),
    .clk (clk_gated), .reset_(reset_),
    .en  (local_b_buffer_data_cnt_reg_en),
    .in  (local_b_buffer_data_cnt_nxt)
);

wire local_b_buffer_data_cnt_is_zero = local_b_buffer_data_cnt == 10'd0;
";

print "
wire d1_local_d_2x2_uop_valid = d1_local_uop_instr_valid & d1_instr_local_d_2x2;
wire d1_remote_d_2x2_uop_valid = d1_remote_uop_instr_valid & d1_instr_remote_d_2x2;
wire d1_local_d_4x1_uop_valid = d1_local_uop_instr_valid & (!d1_remote_uop_instr_valid) & d1_instr_local_d_4x1;
wire d1_local_other_uop_valid = d1_local_uop_instr_valid & (!d1_instr_local_d_4x1) & (!d1_instr_local_d_2x2);
wire d1_arbiter_uop_valid = d1_uop_need_arbiter & (d1_local_uop_instr_valid | d1_remote_uop_instr_valid);
wire d1_dummy_uop_valid = d1_local_uop_instr_valid | d1_remote_uop_instr_valid;

assign ppu2qppu_0_req_uop_is_local_e4 = d1_uop_only_dummy_state ? 1'b1 :
                                          ((d1_uop_need_arbiter & d1_instr_local_d_4x1 & d1_local_d_4x1_uop_valid) | //qppu 0 arbiter out local for d_4x1
                                           (d1_uop_need_arbiter & (!ppu_id) & d1_local_d_2x2_uop_valid) |
                                           (d1_uop_need_arbiter & d1_local_other_uop_valid) |
                                           ((!d1_uop_need_arbiter) & (!ppu_id) & d1_local_d_2x2_uop_valid)); //ppu 0 qppu 0 local for d_2x2

assign ppu2qppu_1_req_uop_is_local_e4 = d1_uop_only_dummy_state ? 1'b1 :
                                          ((d1_uop_need_arbiter & d1_instr_local_d_4x1 & d1_local_d_4x1_uop_valid) | //qppu 1 arbiter out local for d_4x1
                                          (d1_uop_need_arbiter & (!ppu_id) & d1_local_d_2x2_uop_valid) |
                                          (d1_uop_need_arbiter & d1_local_other_uop_valid) |
                                          ((!d1_uop_need_arbiter) & (!ppu_id) & d1_local_d_2x2_uop_valid)); //ppu 0 qppu 1 local for d_2x2

assign ppu2qppu_2_req_uop_is_local_e4 = d1_uop_only_dummy_state ? 1'b1 :
                                          ((d1_uop_need_arbiter & d1_instr_local_d_4x1 & d1_local_d_4x1_uop_valid) | //qppu 2 arbiter out local for d_4x1
                                          (d1_uop_need_arbiter & ppu_id & d1_local_d_2x2_uop_valid) |
                                          (d1_uop_need_arbiter & d1_local_other_uop_valid) |
                                          ((!d1_uop_need_arbiter) & ppu_id & d1_local_d_2x2_uop_valid)); //ppu 0 qppu 2 local for d_2x2

assign ppu2qppu_3_req_uop_is_local_e4 = d1_uop_only_dummy_state ? 1'b1 :
                                          ((d1_uop_need_arbiter & d1_instr_local_d_4x1 & d1_local_d_4x1_uop_valid) | //qppu 3 arbiter out local for d_4x1
                                          (d1_uop_need_arbiter & ppu_id & d1_local_d_2x2_uop_valid) |
                                          (d1_uop_need_arbiter & d1_local_other_uop_valid) |
                                          ((!d1_uop_need_arbiter) & ppu_id & d1_local_d_2x2_uop_valid)); //ppu 0 qppu 3 local for d_2x2

wire ppu2qppu_0_uop_is_d_2x2 = ppu2qppu_0_req_uop_is_local_e4 ? d1_instr_local_d_2x2 : d1_instr_remote_d_2x2;
wire ppu2qppu_1_uop_is_d_2x2 = ppu2qppu_1_req_uop_is_local_e4 ? d1_instr_local_d_2x2 : d1_instr_remote_d_2x2;
wire ppu2qppu_2_uop_is_d_2x2 = ppu2qppu_2_req_uop_is_local_e4 ? d1_instr_local_d_2x2 : d1_instr_remote_d_2x2;
wire ppu2qppu_3_uop_is_d_2x2 = ppu2qppu_3_req_uop_is_local_e4 ? d1_instr_local_d_2x2 : d1_instr_remote_d_2x2;

assign ppu2qppu_0_uop_valid_e4 = d1_uop_only_dummy_state ? (d1_uop_qppu_mask[0] & d1_dummy_uop_valid)
                                                         : ((d1_uop_need_arbiter ? (ppu2qppu_0_uop_is_d_2x2 ? (ppu_id ? d1_remote_uop_instr_valid : d1_local_uop_instr_valid) : d1_arbiter_uop_valid)
                                                                                 : (ppu_id ? d1_remote_d_2x2_uop_valid : d1_local_d_2x2_uop_valid)) & d1_uop_qppu_mask[0]);
assign ppu2qppu_1_uop_valid_e4 = d1_uop_only_dummy_state ? (d1_uop_qppu_mask[1] & d1_dummy_uop_valid) 
                                                         : ((d1_uop_need_arbiter ? (ppu2qppu_1_uop_is_d_2x2 ? (ppu_id ? d1_remote_uop_instr_valid : d1_local_uop_instr_valid) : d1_arbiter_uop_valid)
                                                                                 : (ppu_id ? d1_remote_d_2x2_uop_valid : d1_local_d_2x2_uop_valid)) & d1_uop_qppu_mask[1]);
assign ppu2qppu_2_uop_valid_e4 = d1_uop_only_dummy_state ? (d1_uop_qppu_mask[2] & d1_dummy_uop_valid) 
                                                         : ((d1_uop_need_arbiter ? (ppu2qppu_2_uop_is_d_2x2 ? (ppu_id ? d1_local_uop_instr_valid : d1_remote_uop_instr_valid) : d1_arbiter_uop_valid)
                                                                                 : (ppu_id ? d1_local_d_2x2_uop_valid : d1_remote_d_2x2_uop_valid)) & d1_uop_qppu_mask[2]);
assign ppu2qppu_3_uop_valid_e4 = d1_uop_only_dummy_state ? (d1_uop_qppu_mask[3] & d1_dummy_uop_valid) 
                                                         : ((d1_uop_need_arbiter ? (ppu2qppu_3_uop_is_d_2x2 ? (ppu_id ? d1_local_uop_instr_valid : d1_remote_uop_instr_valid) : d1_arbiter_uop_valid)
                                                                                 : (ppu_id ? d1_local_d_2x2_uop_valid : d1_remote_d_2x2_uop_valid)) & d1_uop_qppu_mask[3]);

`ifdef VIVANTE_DV_DEBUG
wire dbg_local_uop_instr_valid = ((!d1_instr_local_sparse) ? ((d1_local_uop_issue_cnt < 2'd2) & d1_local_uop_issue_en) : d1_local_uop_issue_en) & (~d1_local_uop_instr_is_dummy);
wire dbg_remote_uop_instr_valid = ((!d1_instr_remote_sparse) ? ((d1_remote_uop_issue_cnt < 2'd2) & d1_remote_uop_issue_en) : d1_remote_uop_issue_en) & (~d1_remote_uop_instr_is_dummy);
wire dbg_local_d_2x2_uop_valid = dbg_local_uop_instr_valid & d1_instr_local_d_2x2;
wire dbg_local_d_4x1_uop_valid = dbg_local_uop_instr_valid & (!dbg_remote_uop_instr_valid) & d1_instr_local_d_4x1;
wire dbg_local_other_uop_valid = dbg_local_uop_instr_valid & (!d1_instr_local_d_4x1) & (!d1_instr_local_d_2x2);

assign ppu2qppu_0_dbg_req_valid = (d1_uop_need_arbiter & d1_instr_local_d_4x1 & dbg_local_d_4x1_uop_valid) | 
                                  (d1_uop_need_arbiter & (!ppu_id) & dbg_local_d_2x2_uop_valid) |
                                  (d1_uop_need_arbiter & dbg_local_other_uop_valid) |
                                  ((!d1_uop_need_arbiter) & (!ppu_id) & dbg_local_d_2x2_uop_valid); 

assign ppu2qppu_1_dbg_req_valid = (d1_uop_need_arbiter & d1_instr_local_d_4x1 & dbg_local_d_4x1_uop_valid) | 
                                  (d1_uop_need_arbiter & (!ppu_id) & dbg_local_d_2x2_uop_valid) |
                                  (d1_uop_need_arbiter & dbg_local_other_uop_valid) |
                                  ((!d1_uop_need_arbiter) & (!ppu_id) & dbg_local_d_2x2_uop_valid);

assign ppu2qppu_2_dbg_req_valid = (d1_uop_need_arbiter & d1_instr_local_d_4x1 & dbg_local_d_4x1_uop_valid) | 
                                  (d1_uop_need_arbiter & ppu_id & dbg_local_d_2x2_uop_valid) |
                                  (d1_uop_need_arbiter & dbg_local_other_uop_valid) |
                                  ((!d1_uop_need_arbiter) & ppu_id & dbg_local_d_2x2_uop_valid);

assign ppu2qppu_3_dbg_req_valid = (d1_uop_need_arbiter & d1_instr_local_d_4x1 & dbg_local_d_4x1_uop_valid) | 
                                  (d1_uop_need_arbiter & ppu_id & dbg_local_d_2x2_uop_valid) |
                                  (d1_uop_need_arbiter & dbg_local_other_uop_valid) |
                                  ((!d1_uop_need_arbiter) & ppu_id & dbg_local_d_2x2_uop_valid);

assign ppu2qppu_0_dbg_req_PC_plus_one = d1_instr_local_PC_plus_one;
assign ppu2qppu_1_dbg_req_PC_plus_one = d1_instr_local_PC_plus_one;
assign ppu2qppu_2_dbg_req_PC_plus_one = d1_instr_local_PC_plus_one;
assign ppu2qppu_3_dbg_req_PC_plus_one = d1_instr_local_PC_plus_one;

assign ppu2qppu_0_req_uop_mask_shift_bit = uop_read_local_b_buffer_mask_shift_bit;
assign ppu2qppu_1_req_uop_mask_shift_bit = uop_read_local_b_buffer_mask_shift_bit;
assign ppu2qppu_2_req_uop_mask_shift_bit = uop_read_local_b_buffer_mask_shift_bit;
assign ppu2qppu_3_req_uop_mask_shift_bit = uop_read_local_b_buffer_mask_shift_bit;

assign ppu2qppu_0_req_uop_paddr_0 = uop_read_b_buffer_q0_paddr_0; 
assign ppu2qppu_1_req_uop_paddr_0 = d1_instr_local_1x4 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;
assign ppu2qppu_2_req_uop_paddr_0 = d1_instr_local_1x4 ? uop_read_b_buffer_q2_paddr_0 : 
                                    d1_instr_local_s_2x2 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;
assign ppu2qppu_3_req_uop_paddr_0 = d1_instr_local_1x4 ? uop_read_b_buffer_q3_paddr_0 : 
                                    d1_instr_local_s_2x2 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;

assign ppu2qppu_0_req_uop_paddr_1 = uop_read_b_buffer_q0_paddr_1; 
assign ppu2qppu_1_req_uop_paddr_1 = d1_instr_local_1x4 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;
assign ppu2qppu_2_req_uop_paddr_1 = d1_instr_local_1x4 ? uop_read_b_buffer_q2_paddr_1 : 
                                    d1_instr_local_s_2x2 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;
assign ppu2qppu_3_req_uop_paddr_1 = d1_instr_local_1x4 ? uop_read_b_buffer_q3_paddr_1 : 
                                    d1_instr_local_s_2x2 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;

assign ppu2qppu_0_req_uop_paddr_quadrant_id = 2'd0;
assign ppu2qppu_1_req_uop_paddr_quadrant_id = d1_instr_local_1x4 ? 2'd1 : 2'd0;
assign ppu2qppu_2_req_uop_paddr_quadrant_id = d1_instr_local_1x4 ? 2'd2 : d1_instr_local_s_2x2 ? 2'd1 : 2'd0;
assign ppu2qppu_3_req_uop_paddr_quadrant_id = d1_instr_local_1x4 ? 2'd3 : d1_instr_local_s_2x2 ? 2'd1 : 2'd0;
`endif
";

foreach my $part (0..1) {
if ($part eq 0) {
print "
//wb d column id vector
wire uop_wb_vector_update_valid_${part} = (ppu2qppu_0_uop_valid_e4 & (~ppu2qppu_0_req_uop_is_dummy_e4)) | (ppu2qppu_1_uop_valid_e4 & (~ppu2qppu_1_req_uop_is_dummy_e4));
wire uop_instr_wb_is_half_${part} = (ppu2qppu_0_uop_valid_e4 & (~ppu2qppu_0_req_uop_is_dummy_e4)) ? ppu2qppu_0_uop_info_e4.d_is_half :
                              (ppu2qppu_1_uop_valid_e4 & (~ppu2qppu_1_req_uop_is_dummy_e4)) ? ppu2qppu_1_uop_info_e4.d_is_half : 1'b0;
wire [",$mb_addr_bit_width-1,":0] uop_instr_wb_d_mb_addr_${part} = (ppu2qppu_0_uop_valid_e4 & (~ppu2qppu_0_req_uop_is_dummy_e4)) ? ppu2qppu_0_uop_info_e4.d_mb_address :
                                       (ppu2qppu_1_uop_valid_e4 & (~ppu2qppu_1_req_uop_is_dummy_e4)) ? ppu2qppu_1_uop_info_e4.d_mb_address : ${mb_addr_bit_width}'b0;
";
}else{
print "
//wb d column id vector
wire uop_wb_vector_update_valid_${part} = (ppu2qppu_2_uop_valid_e4 & (~ppu2qppu_2_req_uop_is_dummy_e4)) | (ppu2qppu_3_uop_valid_e4 & (~ppu2qppu_3_req_uop_is_dummy_e4));
wire uop_instr_wb_is_half_${part} = (ppu2qppu_2_uop_valid_e4 & (~ppu2qppu_2_req_uop_is_dummy_e4)) ? ppu2qppu_2_uop_info_e4.d_is_half :
                              (ppu2qppu_3_uop_valid_e4 & (~ppu2qppu_3_req_uop_is_dummy_e4)) ? ppu2qppu_3_uop_info_e4.d_is_half : 1'b0;
wire [",$mb_addr_bit_width-1,":0] uop_instr_wb_d_mb_addr_${part} = (ppu2qppu_2_uop_valid_e4 & (~ppu2qppu_2_req_uop_is_dummy_e4)) ? ppu2qppu_2_uop_info_e4.d_mb_address :
                                       (ppu2qppu_3_uop_valid_e4 & (~ppu2qppu_3_req_uop_is_dummy_e4)) ? ppu2qppu_3_uop_info_e4.d_mb_address : ${mb_addr_bit_width}'b0;
";
}
print "
wire [1:0] uop_wb_vector_rr_cnt_${part};
wire uop_wb_vector_rr_cnt_${part}_clr = uop_wb_vector_update_valid_${part} & (uop_wb_vector_rr_cnt_${part} == 2'd2);//3 entry to round-robin
wire [1:0] uop_wb_vector_rr_cnt_${part}_nxt = uop_wb_vector_rr_cnt_${part}_clr ? 2'd0 : uop_wb_vector_update_valid_${part} ? (uop_wb_vector_rr_cnt_${part} + 1'b1) : uop_wb_vector_rr_cnt_${part};
wire uop_wb_vector_rr_cnt_${part}_reg_en = uop_wb_vector_rr_cnt_${part}_clr | uop_wb_vector_update_valid_${part};

gc_dren_reg #(2, {2'd0})
uop_wb_vector_rr_cnt_${part}_reg(
    .out (uop_wb_vector_rr_cnt_${part}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_wb_vector_rr_cnt_${part}_reg_en), 
    .in  (uop_wb_vector_rr_cnt_${part}_nxt)
);
";
foreach my $vec (0..2){
   print "
wire [3:0] uop_wb_vector_valid_${part}_cnt_${vec};
wire uop_wb_vector_valid_${part}_${vec};
wire uop_wb_vector_valid_${part}_${vec}_set = uop_wb_vector_update_valid_${part} & (uop_wb_vector_rr_cnt_${part} == 2'd${vec});
wire uop_wb_vector_valid_${part}_${vec}_clr = uop_wb_vector_valid_${part}_${vec} & (uop_wb_vector_valid_${part}_cnt_${vec} == 4'd9);//rd -> wr latency is 10 cycle
wire uop_wb_vector_valid_${part}_${vec}_nxt = uop_wb_vector_valid_${part}_${vec}_clr ? 1'b0 : (uop_wb_vector_valid_${part}_${vec}_set ? 1'b1 : uop_wb_vector_valid_${part}_${vec});
wire uop_wb_vector_valid_${part}_${vec}_reg_en = uop_wb_vector_valid_${part}_${vec}_clr | uop_wb_vector_valid_${part}_${vec}_set;

gc_dren_reg #(1, {1'd0})
uop_wb_vector_valid_${part}_${vec}_reg(
    .out (uop_wb_vector_valid_${part}_${vec}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_wb_vector_valid_${part}_${vec}_reg_en), 
    .in  (uop_wb_vector_valid_${part}_${vec}_nxt)
);

wire uop_wb_vector_valid_${part}_cnt_${vec}_clr = uop_wb_vector_valid_${part}_${vec}_clr;
wire [3:0] uop_wb_vector_valid_${part}_cnt_${vec}_nxt = uop_wb_vector_valid_${part}_cnt_${vec}_clr ? 4'd0 : uop_wb_vector_valid_${part}_${vec} ? (uop_wb_vector_valid_${part}_cnt_${vec} + 1'b1) : uop_wb_vector_valid_${part}_cnt_${vec};
wire uop_wb_vector_valid_${part}_cnt_${vec}_reg_en = uop_wb_vector_rr_cnt_${part}_clr | uop_wb_vector_valid_${part}_${vec};

gc_dren_reg #(4, {4'd0})
uop_wb_vector_valid_${part}_cnt_${vec}_reg(
    .out (uop_wb_vector_valid_${part}_cnt_${vec}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_wb_vector_valid_${part}_cnt_${vec}_reg_en), 
    .in  (uop_wb_vector_valid_${part}_cnt_${vec}_nxt)
);

wire [",$mb_addr_bit_width-1,":0] uop_wb_vector_d_mb_addr_${part}_${vec};
wire uop_wb_vector_is_half_${part}_${vec};
wire uop_wb_vector_data_${part}_${vec}_reg_en = uop_wb_vector_valid_${part}_${vec}_set;

gc_dren_reg #(",$mb_addr_bit_width+1,")
uop_wb_vector_data_${part}_${vec}_reg(
    .out ({uop_wb_vector_is_half_${part}_${vec},uop_wb_vector_d_mb_addr_${part}_${vec}}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_wb_vector_data_${part}_${vec}_reg_en), 
    .in  ({uop_instr_wb_is_half_${part},uop_instr_wb_d_mb_addr_${part}})
);
";
}
print "
assign uop_instr_wb_vector_valid_${part} = {uop_wb_vector_valid_${part}_2,uop_wb_vector_valid_${part}_1,uop_wb_vector_valid_${part}_0};
assign uop_instr_wb_d_mb_addr_vector_${part} = {uop_wb_vector_d_mb_addr_${part}_2,uop_wb_vector_d_mb_addr_${part}_1,uop_wb_vector_d_mb_addr_${part}_0};
assign uop_instr_wb_is_half_vector_${part} = {uop_wb_vector_is_half_${part}_2,uop_wb_vector_is_half_${part}_1,uop_wb_vector_is_half_${part}_0};
";
}

print "
wire [$entry_id_bit_width-1:0] ppu2qppu_0_req_uop_entry_id = ppu2qppu_0_req_uop_is_local_e4 ? d1_instr_local_entry_id : d1_instr_remote_entry_id;
wire [$entry_id_bit_width-1:0] ppu2qppu_1_req_uop_entry_id = ppu2qppu_1_req_uop_is_local_e4 ? d1_instr_local_entry_id : d1_instr_remote_entry_id;
wire [$entry_id_bit_width-1:0] ppu2qppu_2_req_uop_entry_id = ppu2qppu_2_req_uop_is_local_e4 ? d1_instr_local_entry_id : d1_instr_remote_entry_id;
wire [$entry_id_bit_width-1:0] ppu2qppu_3_req_uop_entry_id = ppu2qppu_3_req_uop_is_local_e4 ? d1_instr_local_entry_id : d1_instr_remote_entry_id;

wire ppu2qppu_0_req_uop_split_last_flag = ppu2qppu_0_req_uop_is_local_e4 ? d1_local_uop_split_last_flag : d1_remote_uop_split_last_flag;
wire ppu2qppu_1_req_uop_split_last_flag = ppu2qppu_1_req_uop_is_local_e4 ? d1_local_uop_split_last_flag : d1_remote_uop_split_last_flag;
wire ppu2qppu_2_req_uop_split_last_flag = ppu2qppu_2_req_uop_is_local_e4 ? d1_local_uop_split_last_flag : d1_remote_uop_split_last_flag;
wire ppu2qppu_3_req_uop_split_last_flag = ppu2qppu_3_req_uop_is_local_e4 ? d1_local_uop_split_last_flag : d1_remote_uop_split_last_flag;
";

print "
//dummy uop a/meta/sfa set id
wire d1_instr_dummy_a_set_id;
wire d1_instr_dummy_a_set_id_nxt = d1_instr_dummy_a_set_id + 1'b1;
wire d1_instr_dummy_a_set_id_reg_en = (ppu2qppu_0_uop_valid_e4 & ppu2qppu_0_uop_info_e4.is_dummy) | 
                                      (ppu2qppu_1_uop_valid_e4 & ppu2qppu_1_uop_info_e4.is_dummy) | 
                                      (ppu2qppu_2_uop_valid_e4 & ppu2qppu_2_uop_info_e4.is_dummy) | 
                                      (ppu2qppu_3_uop_valid_e4 & ppu2qppu_3_uop_info_e4.is_dummy) ;

gc_dren_reg #(1, {1'd0})
d1_instr_dummy_a_set_id_reg(
    .out (d1_instr_dummy_a_set_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_instr_dummy_a_set_id_reg_en), 
    .in  (d1_instr_dummy_a_set_id_nxt)
);

wire [$mb_column_id_bit_width-1:0] d1_instr_dummy_d_column_id;
wire [$mb_column_id_bit_width-1:0] d1_instr_dummy_d_column_id_nxt = d1_instr_dummy_d_column_id + ${mb_column_id_bit_width}'d8;
wire d1_instr_dummy_d_column_id_reg_en = (ppu2qppu_0_uop_valid_e4 & ppu2qppu_0_uop_info_e4.is_dummy) | 
                                         (ppu2qppu_1_uop_valid_e4 & ppu2qppu_1_uop_info_e4.is_dummy) | 
                                         (ppu2qppu_2_uop_valid_e4 & ppu2qppu_2_uop_info_e4.is_dummy) | 
                                         (ppu2qppu_3_uop_valid_e4 & ppu2qppu_3_uop_info_e4.is_dummy) ;

gc_dren_reg #($mb_column_id_bit_width, {${mb_column_id_bit_width}'d0})
d1_instr_dummy_d_column_id_reg(
    .out (d1_instr_dummy_d_column_id), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_instr_dummy_d_column_id_reg_en), 
    .in  (d1_instr_dummy_d_column_id_nxt)
);

wire [$mb_addr_bit_width-1:0] d1_instr_dummy_d_mb_address = {${mb_lane_id_bit_width}'d0,d1_instr_dummy_d_column_id};
";

foreach my $qppu (0 .. 3) {
print "
assign ppu2qppu_${qppu}_uop_info_e4.is_dummy     = ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_local_uop_instr_is_dummy : d1_remote_uop_instr_is_dummy;
assign ppu2qppu_${qppu}_uop_info_e4.wg_cnt       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_wg_cnt : d1_instr_remote_wg_cnt;
assign ppu2qppu_${qppu}_uop_info_e4.is_last      = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_local_uop_instr_is_last : d1_remote_uop_instr_is_last;
assign ppu2qppu_${qppu}_uop_info_e4.sp           = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${sp_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_sparse : d1_instr_remote_sparse;
assign ppu2qppu_${qppu}_uop_info_e4.bs           = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${bs_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_bs : d1_instr_remote_bs;
assign ppu2qppu_${qppu}_uop_info_e4.bs_type      = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${bs_type_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_bs_type : d1_instr_remote_bs_type;//UE8M0:1, UE4M3:0
assign ppu2qppu_${qppu}_uop_info_e4.a_type       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${a_type_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_a_type : d1_instr_remote_a_type;
assign ppu2qppu_${qppu}_uop_info_e4.b_type       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${b_type_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_b_type : d1_instr_remote_b_type;
assign ppu2qppu_${qppu}_uop_info_e4.d_type       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${d_type_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_d_type : d1_instr_remote_d_type;
assign ppu2qppu_${qppu}_uop_info_e4.kind         = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${kind_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_kind : d1_instr_remote_kind;
assign ppu2qppu_${qppu}_uop_info_e4.int_clamp    = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_int_clamp : d1_instr_remote_int_clamp;
assign ppu2qppu_${qppu}_uop_info_e4.d_is_half    = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${kind_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_is_half : d1_instr_remote_is_half;
assign ppu2qppu_${qppu}_uop_info_e4.sfa_id       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${sfa_id_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_sfa_id : d1_instr_remote_sfa_id; //select sfa byte
assign ppu2qppu_${qppu}_uop_info_e4.sfb_id       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${sfb_id_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_sfb_id : d1_instr_remote_sfb_id; //select sfb byte
assign ppu2qppu_${qppu}_uop_info_e4.dscale       = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${dscale_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_dscale : d1_instr_remote_dscale;
assign ppu2qppu_${qppu}_uop_info_e4.acc          = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${acc_bit_width}'b1 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_acc : d1_instr_remote_acc;
assign ppu2qppu_${qppu}_uop_info_e4.a_neg        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${a_neg_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_a_neg : d1_instr_remote_a_neg;
assign ppu2qppu_${qppu}_uop_info_e4.b_neg        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${b_neg_bit_width}'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_b_neg : d1_instr_remote_b_neg;
assign ppu2qppu_${qppu}_uop_info_e4.rmask        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 32'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_q${qppu}_rmask : d1_instr_remote_q${qppu}_rmask;
assign ppu2qppu_${qppu}_uop_info_e4.meta_set_id  = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_meta_set_id : d1_instr_remote_meta_set_id;
assign ppu2qppu_${qppu}_uop_info_e4.sfa_set_id   = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'b0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_sfa_set_id : d1_instr_remote_sfa_set_id;
assign ppu2qppu_${qppu}_uop_info_e4.d_mb_address = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? d1_instr_dummy_d_mb_address : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_uop_instr_local_d_mb_addr : d1_uop_instr_remote_d_mb_addr;
assign ppu2qppu_${qppu}_uop_info_e4.a_set_id     = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? d1_instr_dummy_a_set_id : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_a_set_id : d1_instr_remote_a_set_id;
assign ppu2qppu_${qppu}_uop_info_e4.is_warm_up   = d1_uop_is_warm_up;
assign ppu2qppu_${qppu}_uop_info_e4.warm_up_mode = d1_uop_mode;
assign ppu2qppu_${qppu}_uop_info_e4.uop_index    = d1_warm_up_uop_index;
`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] ppu2qppu_${qppu}_uop_PC_plus_one_e4        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${pc_width}'d0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_PC_plus_one : d1_instr_remote_PC_plus_one;
wire [",$n_size_bit_width-1,":0] ppu2qppu_${qppu}_uop_id_e4        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_local_uop_instr_uop_id : d1_remote_uop_instr_uop_id;

assign ppu2qppu_${qppu}_uop_info_e4.PC_plus_one        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? ${pc_width}'d0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_PC_plus_one : d1_instr_remote_PC_plus_one;
assign ppu2qppu_${qppu}_uop_info_e4.ppu_id             = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 1'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_ppu_id : d1_instr_remote_ppu_id;
assign ppu2qppu_${qppu}_uop_info_e4.d_mb_address_orig  = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_d_mb_address : d1_instr_remote_d_mb_address;
assign ppu2qppu_${qppu}_uop_info_e4.d_mode             = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_d_mode : d1_instr_remote_d_mode;
assign ppu2qppu_${qppu}_uop_info_e4.n_size             = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_n_size : d1_instr_remote_n_size;
assign ppu2qppu_${qppu}_uop_info_e4.uop_id             = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_local_uop_instr_uop_id : d1_remote_uop_instr_uop_id;
assign ppu2qppu_${qppu}_uop_info_e4.qppu_id            = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_group_id[5:4] : d1_instr_remote_group_id[5:4];
assign ppu2qppu_${qppu}_uop_info_e4.sg_num             = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_group_id[3:0] : d1_instr_remote_group_id[3:0];
assign ppu2qppu_${qppu}_uop_info_e4.instr_cnt          = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_instr_cnt : d1_instr_remote_instr_cnt;
assign ppu2qppu_${qppu}_uop_info_e4.a_reuse_hit        = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_a_reuse_hit : d1_instr_remote_a_reuse_hit;
assign ppu2qppu_${qppu}_uop_info_e4.aloc               = ppu2qppu_${qppu}_uop_info_e4.is_dummy ? 'd0 : ppu2qppu_${qppu}_req_uop_is_local_e4 ? d1_instr_local_aloc : d1_instr_remote_aloc;
`endif

//flop to keep four cycle
gc_dren_reg #(1, {1'd0})
ppu2qppu_${qppu}_req_uop_is_local_reg(
    .out (ppu2qppu_${qppu}_req_uop_is_local), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2qppu_${qppu}_uop_valid_e4), 
    .in  (ppu2qppu_${qppu}_req_uop_is_local_e4)
);
";
}


print "
assign ppu2qppu_0_uop_info_e4.sfb_set_id = ppu2qppu_0_uop_info_e4.is_dummy ? ${sfb_set_id_bit_width}'b0 : 
                                           ppu2qppu_0_req_uop_is_local_e4 ? d1_uop_instr_q0_local_sfb_set_id : d1_uop_instr_q0_remote_sfb_set_id; 
assign ppu2qppu_1_uop_info_e4.sfb_set_id = ppu2qppu_1_uop_info_e4.is_dummy ? ${sfb_set_id_bit_width}'b0 : 
                                           ppu2qppu_1_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q1_local_sfb_set_id : d1_uop_instr_q0_local_sfb_set_id)  
                                                                          : d1_uop_instr_q0_remote_sfb_set_id; 
assign ppu2qppu_2_uop_info_e4.sfb_set_id = ppu2qppu_2_uop_info_e4.is_dummy ? ${sfb_set_id_bit_width}'b0 : 
                                           ppu2qppu_2_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q2_local_sfb_set_id : 
                                                                             d1_instr_local_s_2x2 ? d1_uop_instr_q1_local_sfb_set_id : d1_uop_instr_q0_local_sfb_set_id)
                                                                          : d1_uop_instr_q0_remote_sfb_set_id;
assign ppu2qppu_3_uop_info_e4.sfb_set_id = ppu2qppu_3_uop_info_e4.is_dummy ? ${sfb_set_id_bit_width}'b0 : 
                                           ppu2qppu_3_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q3_local_sfb_set_id : 
                                                                             d1_instr_local_s_2x2 ? d1_uop_instr_q1_local_sfb_set_id : d1_uop_instr_q0_local_sfb_set_id)
                                                                          : d1_uop_instr_q0_remote_sfb_set_id;

//current uop's sfb data in which n in one column set
//the current uop sfb data start in one column, 0:n=0~7, 1:n=8~15 ...
assign ppu2qppu_0_uop_info_e4.sfb_n = ppu2qppu_0_uop_info_e4.is_dummy ? ${sfb_n_bit_width}'b0 : 
                                      ppu2qppu_0_req_uop_is_local_e4 ? d1_uop_instr_q0_local_sfb_n : d1_uop_instr_q0_remote_sfb_n; 
assign ppu2qppu_1_uop_info_e4.sfb_n = ppu2qppu_1_uop_info_e4.is_dummy ? ${sfb_n_bit_width}'b0 : 
                                      ppu2qppu_1_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q1_local_sfb_n : d1_uop_instr_q0_local_sfb_n) : d1_uop_instr_q0_remote_sfb_n; 
assign ppu2qppu_2_uop_info_e4.sfb_n = ppu2qppu_2_uop_info_e4.is_dummy ? ${sfb_n_bit_width}'b0 : 
                                      ppu2qppu_2_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q2_local_sfb_n : d1_instr_local_s_2x2 ? d1_uop_instr_q1_local_sfb_n : d1_uop_instr_q0_local_sfb_n) 
                                                                     : d1_uop_instr_q0_remote_sfb_n;
assign ppu2qppu_3_uop_info_e4.sfb_n = ppu2qppu_3_uop_info_e4.is_dummy ? ${sfb_n_bit_width}'b0 : 
                                      ppu2qppu_3_req_uop_is_local_e4 ? (d1_instr_local_1x4 ? d1_uop_instr_q3_local_sfb_n : d1_instr_local_s_2x2 ? d1_uop_instr_q1_local_sfb_n : d1_uop_instr_q0_local_sfb_n) 
                                                                     : d1_uop_instr_q0_remote_sfb_n;

//cmask, only local
assign ppu2qppu_0_uop_info_e4.cmask = (ppu2qppu_0_req_uop_is_local_e4 & (!ppu2qppu_0_uop_info_e4.is_dummy)) ? (d1_instr_local_cmask_1x4 ? d1_instr_q0_cmask_1x4 : 
                                                                                                               d1_instr_local_cmask_2x2 ? d1_instr_q0_cmask_2x2 : 
                                                                                                               d1_instr_local_cmask_4x1 ? d1_instr_q0_cmask_4x1 : 8'd0) : 8'd0;
assign ppu2qppu_1_uop_info_e4.cmask = (ppu2qppu_1_req_uop_is_local_e4 & (!ppu2qppu_1_uop_info_e4.is_dummy)) ? (d1_instr_local_cmask_1x4 ? d1_instr_q1_cmask_1x4 : 
                                                                                                               d1_instr_local_cmask_2x2 ? d1_instr_q0_cmask_2x2 : 
                                                                                                               d1_instr_local_cmask_4x1 ? d1_instr_q0_cmask_4x1 : 8'd0) : 8'd0;
assign ppu2qppu_2_uop_info_e4.cmask = (ppu2qppu_2_req_uop_is_local_e4 & (!ppu2qppu_2_uop_info_e4.is_dummy)) ? (d1_instr_local_cmask_1x4 ? d1_instr_q2_cmask_1x4 : 
                                                                                                               d1_instr_local_cmask_2x2 ? d1_instr_q1_cmask_2x2 : 
                                                                                                               d1_instr_local_cmask_4x1 ? d1_instr_q0_cmask_4x1 : 8'd0) : 8'd0;
assign ppu2qppu_3_uop_info_e4.cmask = (ppu2qppu_3_req_uop_is_local_e4 & (!ppu2qppu_3_uop_info_e4.is_dummy)) ? (d1_instr_local_cmask_1x4 ? d1_instr_q3_cmask_1x4 : 
                                                                                                               d1_instr_local_cmask_2x2 ? d1_instr_q1_cmask_2x2 : 
                                                                                                               d1_instr_local_cmask_4x1 ? d1_instr_q0_cmask_4x1 : 8'd0) : 8'd0;
";

print "
//align to b buffer read valid";

foreach my $qppu (0 .. 3) {
print "
wire ppu2qppu_${qppu}_uop_valid_e3;
wire ppu2qppu_${qppu}_uop_valid_e2;
wire ppu2qppu_${qppu}_uop_valid_e1;
wire ppu2qppu_${qppu}_uop_valid_e0;
gc_dren_reg #(4, {4'd0})
ppu2qppu_${qppu}_uop_valid_reg(
    .out ({ppu2qppu_${qppu}_uop_valid_e3,ppu2qppu_${qppu}_uop_valid_e2,ppu2qppu_${qppu}_uop_valid_e1,ppu2qppu_${qppu}_uop_valid_e0}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{ppu2qppu_${qppu}_uop_valid_e4,ppu2qppu_${qppu}_uop_valid_e3,ppu2qppu_${qppu}_uop_valid_e2,ppu2qppu_${qppu}_uop_valid_e1,ppu2qppu_${qppu}_uop_valid_e0}), 
    .in  ({ppu2qppu_${qppu}_uop_valid_e4,ppu2qppu_${qppu}_uop_valid_e3,ppu2qppu_${qppu}_uop_valid_e2,ppu2qppu_${qppu}_uop_valid_e1})
);
";
foreach my $stage (reverse 1..4){
print "
gc_den_reg #(\$bits(ppu2qppu_req_uop_t)\)
ppu2qppu_${qppu}_uop_info_e",${stage}-1,"_reg(
    .out (ppu2qppu_${qppu}_uop_info_e",${stage}-1,"), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2qppu_${qppu}_uop_valid_e${stage}), 
    .in  (ppu2qppu_${qppu}_uop_info_e${stage})
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2qppu_${qppu}_uop_PC_plus_one_e",${stage}-1,";
wire [$n_size_bit_width-1:0] ppu2qppu_${qppu}_uop_id_e",${stage}-1,";
gc_den_reg #($pc_width+$n_size_bit_width)
ppu2qppu_${qppu}_debug_uop_info_e",${stage}-1,"_reg(
    .out ({ppu2qppu_${qppu}_uop_PC_plus_one_e",${stage}-1,",ppu2qppu_${qppu}_uop_id_e",${stage}-1,"}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ppu2qppu_${qppu}_uop_valid_e${stage}), 
    .in  ({ppu2qppu_${qppu}_uop_PC_plus_one_e${stage},ppu2qppu_${qppu}_uop_id_e${stage}})
);
`endif
";
}
print "
assign ppu2qppu_${qppu}_req_uop_valid = ppu2qppu_${qppu}_uop_valid_e0;
assign ppu2qppu_${qppu}_req_uop_pkt = ppu2qppu_${qppu}_uop_info_e0;
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_${qppu}_req_uop_PC_plus_one = ppu2qppu_${qppu}_uop_PC_plus_one_e0;
assign ppu2qppu_${qppu}_req_uop_id = ppu2qppu_${qppu}_uop_id_e0;
`endif
";
}

print "
//early uop done, make sure
//latency : last uop done -> current inst set release -> next inst src wr set
//bigger than 
//latency : last uop issue -> qppu rd set data done";

foreach my $qppu (0..3){
print "
assign umma_qppu_${qppu}_uop_done = ppu2qppu_${qppu}_uop_valid_e1 & (!ppu2qppu_${qppu}_uop_info_e1.is_dummy);
assign umma_qppu_${qppu}_uop_is_last = ppu2qppu_${qppu}_uop_info_e1.is_last;
assign umma_qppu_${qppu}_uop_wg_cnt = ppu2qppu_${qppu}_uop_info_e1.wg_cnt;
`ifdef VIVANTE_DV_DEBUG
assign umma_qppu_${qppu}_uop_PC_plus_one = ppu2qppu_${qppu}_uop_PC_plus_one_e1;
`endif
";
}

foreach my $entry (0..2) {
foreach my $set (0..3) {
foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_entry_${entry}_set_${set}_req_uop_split_last = ppu2qppu_${qppu}_req_uop_split_last_flag | (ppu2qppu_${qppu}_uop_valid_e4 & (ppu2qppu_${qppu}_uop_info_e4.sfb_n == ${sfb_n_bit_width}'d3));
assign qppu_${qppu}_uop_instr_entry_${entry}_sfb_set_${set}_last = ppu2qppu_${qppu}_uop_valid_e4 & (!ppu2qppu_${qppu}_uop_info_e4.is_dummy) & (|ppu2qppu_${qppu}_uop_info_e4.bs) &
                                                        (ppu2qppu_${qppu}_uop_info_e4.sfb_set_id == ${sfb_set_id_bit_width}'d${set}) & 
                                                         ppu2qppu_${qppu}_entry_${entry}_set_${set}_req_uop_split_last & 
                                                        (ppu2qppu_${qppu}_req_uop_entry_id == 2'd${entry});
";
}
}
}

print "
assign uop_issue_ctrl_idle = (!umma_instr_uop_valid) & 
                             umma_instr_uop_local_waiting_fifo_empty &
                             umma_instr_uop_remote_waiting_fifo_empty &
                             uop_instr_0_local_idle &
                             uop_instr_0_remote_idle &
                             uop_instr_1_local_idle &
                             uop_instr_1_remote_idle &
                             uop_instr_0_local_fifo_empty &
                             uop_instr_0_remote_fifo_empty &
                             uop_instr_1_local_fifo_empty &
                             uop_instr_1_remote_fifo_empty &
                             (uop_instr_0_last_cnt == 2'd0) &
                             (uop_instr_1_last_cnt == 2'd0) &
                             (ppu2peer_remote_b_credit_cnt == 7'd64) &
                             remote_b_buffer_data_cnt_is_zero &
                             local_b_buffer_data_cnt_is_zero &
                             pi_ctrl_idle;
                             

";

print "
`ifdef ASSERT_ON
instr_0_remote_clear_dec_and_inc_valid_at_the_same_time : cover property (@(posedge clk) (d0_instr_0_d_2x2) & (uop_instr_0_local_last_inc) & (uop_instr_0_remote_last_inc));
instr_1_remote_clear_dec_and_inc_valid_at_the_same_time : cover property (@(posedge clk) (d0_instr_1_d_2x2) & (uop_instr_1_local_last_inc) & (uop_instr_1_remote_last_inc));
instr_0_local_clear_dec_and_inc_valid_at_the_same_time : assert property (@(posedge clk) (~d0_instr_0_d_2x2) |-> ({uop_instr_0_local_last_inc, uop_instr_0_remote_last_inc} != 2'b11));
instr_1_local_clear_dec_and_inc_valid_at_the_same_time : assert property (@(posedge clk) (~d0_instr_1_d_2x2) |-> ({uop_instr_1_local_last_inc, uop_instr_1_remote_last_inc} != 2'b11));
uop_waiting_fifo_full_check : assert property (@(posedge clk) (umma_instr_uop_valid |-> umma_instr_uop_entry_ready));
pi_dummy_check : assert property (@(posedge clk) ((d1_local_uop_instr_valid | d1_remote_uop_instr_valid) & (d1_fill_dummy_state | d1_active_state | d1_ramp_down_wait_state)) |-> (ppu2qppu_0_uop_valid_e4 & ppu2qppu_1_uop_valid_e4 & ppu2qppu_2_uop_valid_e4 & ppu2qppu_3_uop_valid_e4));

//local b buffer data count must be a real conservation law: it only reads zero when the
//whole submodule is drained, and it must never wrap
local_b_buffer_data_cnt_drain_check : assert property (@(posedge clk) (uop_issue_ctrl_idle) |-> (local_b_buffer_data_cnt == 10'd0));

//A truncated dummy group must still carry a valid beat, otherwise the B set slot it retires
//would have no writer at all. The beat number itself can be 0..3: the truncate decision is
//taken in d1 against the delayed grant, so the group may be cut anywhere in its lifetime.
dummy_local_preempt_valid_beat_check : assert property (@(posedge clk)
    (dummy_local_uop_preempt |-> (d1_local_uop_issue_en & d1_local_uop_instr_is_dummy)))
    else \$error(\"gc_ppu_mma_uop_issue_ctrl: local dummy group truncated without a valid dummy beat\");
dummy_remote_preempt_valid_beat_check : assert property (@(posedge clk)
    (dummy_remote_uop_preempt |-> (d1_remote_uop_issue_en & d1_remote_uop_instr_is_dummy)))
    else \$error(\"gc_ppu_mma_uop_issue_ctrl: remote dummy group truncated without a valid dummy beat\");

//A truncated dummy group must hand the phase back on the very next cycle, otherwise the real
//uop that won the grant still waits the leftover beats of the dummy group.
uop_phase_recycle_check : assert property (@(posedge clk)
    ((uop_arbiter_issue_cnt_clr) |=> (uop_arbiter_issue_cnt == 2'd0)))
    else \$error(\"gc_ppu_mma_uop_issue_ctrl: uop arbiter phase did not recycle, real uop delayed\");

//Truncation is only legal in FILL_DUMMY and ACTIVE. WARM_UP fills a fixed cycle budget and the
//RAMP_DOWN states only shrink the qppu mask, so their dummy groups must keep all four beats.
dummy_preempt_state_scope_check : assert property (@(posedge clk)
    ((dummy_local_uop_preempt | dummy_remote_uop_preempt) |-> (d1_fill_dummy_state | d1_active_state)))
    else \$error(\"gc_ppu_mma_uop_issue_ctrl: dummy uop truncated outside FILL_DUMMY/ACTIVE\");
local_b_buffer_data_cnt_no_underflow_check : assert property (@(posedge clk) (local_b_buffer_data_cnt >= ({7'd0, local_b_cnt_beat_dec_num} + {4'd0, local_b_cnt_margin_dec_num})));
local_b_buffer_data_cnt_reuse_inc_check : assert property (@(posedge clk) (local_b_cnt_reuse_inc_valid) |-> (|local_b_cnt_reuse_inc_num));
`endif
";


print "
endmodule
";

print Standard_Footer();


