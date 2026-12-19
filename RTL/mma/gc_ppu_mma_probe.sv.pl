use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use ppu_top_settings;
use chip_top_config;
use chip_config;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_probe";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_UMMA_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SRC_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFB_SRC_DONE");

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_A_CNT_DEC");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_LDLSTMB_CNT_DEC");

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PWD");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "DPPUMMA_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CSRREG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PEER");

print "
input clk;
input reset_;
input ECCEN;

input instr_issue_ctrl_idle;
input instr_read_ctrl_idle;
input uop_issue_ctrl_idle;
input center_b_buffer_idle;

input ppu_pipe_tensor_cycles_active_inc_temp;
input ppu_pipe_tensor_subpipe_hmma_cycles_active_inc_temp;
input ppu_pipe_tensor_subpipe_imma_cycles_active_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_bf16_dst_fp32_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp16_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_fp16_dst_fp32_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utchmma_src_tf32_dst_fp32_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcimma_src_int8_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcimma_src_int8_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcimma_src_int8_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcomma_src_fp4_dst_fp32_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_on_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_off_inc_temp;
input [7:0] ppu_ops_path_tensor_op_utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_on_inc_temp;

input ppu_mma2dppu_mma_umma_done_in;
input ppu_mma2dppu_mma_mbshift_done_in;
input ppu_mma2dppu_mma_ldlstmb_done_in;

input ppu2pwd_ramp_up_apply_in;
input ppu2pwd_ramp_down_apply_in;

input ppu2peer_remote_b_data_valid_in;
output ppu2peer_remote_b_data_taken_flop;
input ppu2peer_remote_b_data_t ppu2peer_remote_b_data_pkt_in;
";

foreach my $qppu (0..3) {
print "
input ppu2qppu_${qppu}_req_umma_mbshift_taken;
input ppu2qppu_${qppu}_req_umma_meta_taken;
input ppu2qppu_${qppu}_req_umma_sfb_taken;
input ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken;
input ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken;
";
}

foreach my $bank (0..7) {
foreach my $quadrant (0..3) {
print "
input E1_",$bank+8*$quadrant,"_in;
input E2_",$bank+8*$quadrant,"_in;";
}
}

foreach my $bank (0..3) {
print "
input E1_",32+$bank,"_in;
input E2_",32+$bank,"_in;";
}

print "
output ppu_mma_idle;
output ECCEN_flop;

output cbdata2ppu_ldlstmb_data_buffer_credit_dec_flop;
output [1:0] cbdata2ppu_a_data_buffer_credit_dec_flop;

output pwd2ppu_ramp_up_grant_flop;
output pwd2ppu_ramp_down_grant_flop;

output [$ramp_down_wait_cycle_bit_width-1:0] csrreg2ppumma_ramp_down_wait_cycle_flop;
output [$ramp_down_cycle_bit_width-1:0] csrreg2ppumma_ramp_down_cycle_flop;
output [$warm_up_cycle_bit_width-1:0] csrreg2ppumma_warm_up_cycle_flop;
output [$short_term_window_bit_width-1:0] csrreg2ppumma_short_term_window_flop;
output [$short_term_threshold_bit_width-1:0] csrreg2ppumma_short_term_threshold_flop;
output [$long_term_window_bit_width-1:0] csrreg2ppumma_long_term_window_flop;
output [$long_term_threshold_bit_width-1:0] csrreg2ppumma_long_term_threshold_flop;
output [$umma_arbiter_mode_bit_width-1:0] csrreg2ppumma_umma_arbiter_mode_flop;

output peer2ppu_remote_b_data_valid_flop;
input peer2ppu_remote_b_data_taken_in;
output peer2ppu_remote_b_data_t peer2ppu_remote_b_data_pkt_flop;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PROBE_UOP");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PROBE_ACTIVE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "PROBE_MEM");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_PROBE");

foreach my $qppu (0..3) {
print "
output qppu2ppu_${qppu}_umma_uop_done_flop;
output qppu2ppu_${qppu}_umma_wg_cnt_flop;
output qppu2ppu_${qppu}_umma_uop_is_last_flop;
output qppu2ppu_${qppu}_mbshift_done_flop;
output qppu2ppu_${qppu}_mbshift_wg_cnt_flop;
output [$group_id_bit_width-1:0] qppu2ppu_${qppu}_mbshift_group_id_flop;
output qppu2ppu_${qppu}_ldlstmb_done_flop;
output qppu2ppu_${qppu}_ldlstmb_wg_cnt_flop;
output [$group_id_bit_width-1:0] qppu2ppu_${qppu}_ldlstmb_group_id_flop;
output qppu2ppu_${qppu}_req_umma_a_rd_done_flop;
output [$entry_id_bit_width-1:0] qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id_flop;
output qppu2ppu_${qppu}_req_umma_meta_rd_done_flop;
output [$entry_id_bit_width-1:0] qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id_flop;
output qppu2ppu_${qppu}_req_umma_sfa_rd_done_flop;
output [$entry_id_bit_width-1:0] qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id_flop;
output qppu2ppu_${qppu}_req_umma_sfb_rd_done_flop;
output [$entry_id_bit_width-1:0] qppu2ppu_${qppu}_req_umma_sfb_rd_done_entry_id_flop;
output [$sfb_set_id_bit_width-1:0] qppu2ppu_${qppu}_req_umma_sfb_rd_done_set_id_flop;
";
}

foreach my $bank (0..7) {
foreach my $quadrant (0..3) {
print "
output                             E1_",$bank+8*$quadrant,";
output                             E2_",$bank+8*$quadrant,";";
}
}

foreach my $bank (0..3) {
print "
output                             E1_",32+$bank,";
output                             E2_",32+$bank,";";
}

print "\n";

foreach my $qppu (0..3) {
print "
output ppu2qppu_${qppu}_req_umma_mbshift_taken_flop;
output ppu2qppu_${qppu}_req_umma_meta_taken_flop;
output ppu2qppu_${qppu}_req_umma_sfb_taken_flop;
output ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken_flop;
output ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken_flop;
";
}


our @ppu_active_inc_sig = qw(
                       cycles_active_inc
                       subpipe_hmma_cycles_active_inc
                       subpipe_imma_cycles_active_inc
                       );

our @ppu_uop_inc_sig = qw(
                       utchmma_src_bf16_dst_fp32_inc
                       utchmma_src_bf16_dst_fp32_sparsity_off_inc
                       utchmma_src_bf16_dst_fp32_sparsity_on_inc
                       utchmma_src_fp16_dst_fp16_inc
                       utchmma_src_fp16_dst_fp16_sparsity_off_inc
                       utchmma_src_fp16_dst_fp16_sparsity_on_inc
                       utchmma_src_fp16_dst_fp32_inc
                       utchmma_src_fp16_dst_fp32_sparsity_off_inc
                       utchmma_src_fp16_dst_fp32_sparsity_on_inc
                       utchmma_src_tf32_dst_fp32_inc
                       utchmma_src_tf32_dst_fp32_sparsity_off_inc
                       utchmma_src_tf32_dst_fp32_sparsity_on_inc
                       utcimma_src_int8_inc
                       utcimma_src_int8_sparsity_off_inc
                       utcimma_src_int8_sparsity_on_inc
                       utcomma_src_fp4_dst_fp32_inc
                       utcomma_src_fp4_dst_fp32_sparsity_off_inc
                       utcomma_src_fp4_dst_fp32_sparsity_on_inc
                       utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_inc
                       utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_off_inc
                       utcqmma_src_mx_fp4_fp6_fp8_dst_fp32_sparsity_on_inc
                       utcqmma_src_fp4_fp6_fp8_dst_fp32_inc
                       utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_off_inc
                       utcqmma_src_fp4_fp6_fp8_dst_fp32_sparsity_on_inc
                       );


foreach my $client (@ppu_active_inc_sig){
print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_pipe_tensor_${client}_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_pipe_tensor_${client}_temp),
                    .outData        (ppu_pipe_tensor_${client})
                    );
";
}

foreach my $client (@ppu_uop_inc_sig){
print "
gc_retiming_flop_pack_self #(.WIDTH(8),.DEPTH(1)) ppu_ops_path_tensor_op_${client}_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_ops_path_tensor_op_${client}_temp),
                    .outData        (ppu_ops_path_tensor_op_${client})
                    );
";
}

print "
wire qppu2ppu_0_mem_tensor_cycles_active_inc_flop;
wire qppu2ppu_1_mem_tensor_cycles_active_inc_flop;
wire qppu2ppu_2_mem_tensor_cycles_active_inc_flop;
wire qppu2ppu_3_mem_tensor_cycles_active_inc_flop;
gc_retiming_flop_pack_self #(.WIDTH(4),.DEPTH(1)) qppu2ppu_mem_tensor_cycles_active_inc_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         ({qppu2ppu_0_mem_tensor_cycles_active_inc,qppu2ppu_1_mem_tensor_cycles_active_inc,qppu2ppu_2_mem_tensor_cycles_active_inc,qppu2ppu_3_mem_tensor_cycles_active_inc}),
                    .outData        ({qppu2ppu_0_mem_tensor_cycles_active_inc_flop,qppu2ppu_1_mem_tensor_cycles_active_inc_flop,qppu2ppu_2_mem_tensor_cycles_active_inc_flop,qppu2ppu_3_mem_tensor_cycles_active_inc_flop})
                    );

wire ppu_mem_tensor_cycles_active_inc_nxt = qppu2ppu_0_mem_tensor_cycles_active_inc_flop | qppu2ppu_1_mem_tensor_cycles_active_inc_flop | qppu2ppu_2_mem_tensor_cycles_active_inc_flop | qppu2ppu_3_mem_tensor_cycles_active_inc_flop;

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_mem_tensor_cycles_active_inc_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_mem_tensor_cycles_active_inc_nxt),
                    .outData        (ppu_mem_tensor_cycles_active_inc)
                    );
";


foreach my $qppu (0..3) {
print "
//inst done
gc_retiming_flop_pack #(.WIDTH(1+1),.DEPTH(2)) qppu2ppu_${qppu}_umma_done_reg ( //flop 2 for ICG timing
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_umma_uop_done),
                    .inData         ({qppu2ppu_${qppu}_umma_wg_cnt,qppu2ppu_${qppu}_umma_uop_is_last}),
                    .outDataValid   (qppu2ppu_${qppu}_umma_uop_done_flop),
                    .outData        ({qppu2ppu_${qppu}_umma_wg_cnt_flop,qppu2ppu_${qppu}_umma_uop_is_last_flop})
                    );

gc_retiming_flop_pack #(.WIDTH(1+$group_id_bit_width),.DEPTH(1+$ppumma2qppumma_retiming)) qppu2ppu_${qppu}_mbshift_done_reg_1 (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_mbshift_done),
                    .inData         ({qppu2ppu_${qppu}_mbshift_wg_cnt,qppu2ppu_${qppu}_mbshift_group_id}),
                    .outDataValid   (qppu2ppu_${qppu}_mbshift_done_flop),
                    .outData        ({qppu2ppu_${qppu}_mbshift_wg_cnt_flop,qppu2ppu_${qppu}_mbshift_group_id_flop})
                    );

gc_retiming_flop_pack #(.WIDTH(1+$group_id_bit_width),.DEPTH(1+$ppumma2qppumma_retiming)) qppu2ppu_${qppu}_ldlstmb_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_ldlstmb_done),
                    .inData         ({qppu2ppu_${qppu}_ldlstmb_wg_cnt,qppu2ppu_${qppu}_ldlstmb_group_id}),
                    .outDataValid   (qppu2ppu_${qppu}_ldlstmb_done_flop),
                    .outData        ({qppu2ppu_${qppu}_ldlstmb_wg_cnt_flop,qppu2ppu_${qppu}_ldlstmb_group_id_flop})
                    );

//src read done
gc_retiming_flop_pack #(.WIDTH($entry_id_bit_width),.DEPTH(2)) qppu2ppu_${qppu}_req_umma_a_src_done_reg (//flop 2 for ICG timing
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_req_umma_a_rd_done),
                    .inData         (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id),
                    .outDataValid   (qppu2ppu_${qppu}_req_umma_a_rd_done_flop),
                    .outData        (qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id_flop)
                    );

gc_retiming_flop_pack #(.WIDTH($entry_id_bit_width),.DEPTH(2)) qppu2ppu_${qppu}_req_umma_meta_src_done_reg (//flop 2 for ICG timing
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_req_umma_meta_rd_done),
                    .inData         (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id),
                    .outDataValid   (qppu2ppu_${qppu}_req_umma_meta_rd_done_flop),
                    .outData        (qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id_flop)
                    );

gc_retiming_flop_pack #(.WIDTH($entry_id_bit_width),.DEPTH(1)) qppu2ppu_${qppu}_req_umma_sfa_src_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_req_umma_sfa_rd_done),
                    .inData         (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id),
                    .outDataValid   (qppu2ppu_${qppu}_req_umma_sfa_rd_done_flop),
                    .outData        (qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id_flop)
                    );

gc_retiming_flop_pack #(.WIDTH($entry_id_bit_width+$sfb_set_id_bit_width),.DEPTH(1)) qppu2ppu_${qppu}_req_umma_sfb_src_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (qppu2ppu_${qppu}_req_umma_sfb_rd_done),
                    .inData         ({qppu2ppu_${qppu}_req_umma_sfb_rd_done_entry_id,qppu2ppu_${qppu}_req_umma_sfb_rd_done_set_id}),
                    .outDataValid   (qppu2ppu_${qppu}_req_umma_sfb_rd_done_flop),
                    .outData        ({qppu2ppu_${qppu}_req_umma_sfb_rd_done_entry_id_flop,qppu2ppu_${qppu}_req_umma_sfb_rd_done_set_id_flop})
                    );
";
}

##output retiming
print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_mma2dppu_mma_umma_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_mma2dppu_mma_umma_done_in),
                    .outData        (ppu_mma2dppu_mma_umma_done)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_mma2dppu_mma_mbshift_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_mma2dppu_mma_mbshift_done_in),
                    .outData        (ppu_mma2dppu_mma_mbshift_done)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_mma2dppu_mma_ldlstmb_done_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_mma2dppu_mma_ldlstmb_done_in),
                    .outData        (ppu_mma2dppu_mma_ldlstmb_done)
                    );
";


print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) cbdata2ppu_ldlstmb_data_buffer_credit_dec_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (cbdata2ppu_ldlstmb_data_buffer_credit_dec),
                    .outData        (cbdata2ppu_ldlstmb_data_buffer_credit_dec_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(2),.DEPTH(1)) cbdata2ppu_a_data_buffer_credit_dec_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (cbdata2ppu_a_data_buffer_credit_dec),
                    .outData        (cbdata2ppu_a_data_buffer_credit_dec_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu2pwd_ramp_up_apply_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2pwd_ramp_up_apply_in),
                    .outData        (ppu2pwd_ramp_up_apply)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu2pwd_ramp_down_apply_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2pwd_ramp_down_apply_in),
                    .outData        (ppu2pwd_ramp_down_apply)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu2pwd_ramp_up_grant_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (pwd2ppu_ramp_up_grant),
                    .outData        (pwd2ppu_ramp_up_grant_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu2pwd_ramp_down_grant_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (pwd2ppu_ramp_down_grant),
                    .outData        (pwd2ppu_ramp_down_grant_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($ramp_down_wait_cycle_bit_width),.DEPTH(1)) csrreg2ppumma_ramp_down_wait_cycle_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_ramp_down_wait_cycle),
                    .outData        (csrreg2ppumma_ramp_down_wait_cycle_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($ramp_down_cycle_bit_width),.DEPTH(1)) csrreg2ppumma_ramp_down_cycle_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_ramp_down_cycle),
                    .outData        (csrreg2ppumma_ramp_down_cycle_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($warm_up_cycle_bit_width),.DEPTH(1)) csrreg2ppumma_warm_up_cycle_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_warm_up_cycle),
                    .outData        (csrreg2ppumma_warm_up_cycle_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($short_term_window_bit_width),.DEPTH(1)) csrreg2ppumma_short_term_window_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_short_term_window),
                    .outData        (csrreg2ppumma_short_term_window_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($short_term_threshold_bit_width),.DEPTH(1)) csrreg2ppumma_short_term_threshold_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_short_term_threshold),
                    .outData        (csrreg2ppumma_short_term_threshold_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($long_term_window_bit_width),.DEPTH(1)) csrreg2ppumma_long_term_window_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_long_term_window),
                    .outData        (csrreg2ppumma_long_term_window_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($long_term_threshold_bit_width),.DEPTH(1)) csrreg2ppumma_long_term_threshold_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_long_term_threshold),
                    .outData        (csrreg2ppumma_long_term_threshold_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH($umma_arbiter_mode_bit_width),.DEPTH(1)) csrreg2ppumma_umma_arbiter_mode_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (csrreg2ppumma_umma_arbiter_mode),
                    .outData        (csrreg2ppumma_umma_arbiter_mode_flop)
                    );

wire ppu_mma_idle_in = instr_issue_ctrl_idle & instr_read_ctrl_idle & uop_issue_ctrl_idle & center_b_buffer_idle;

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu_mma_idle_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu_mma_idle_in),
                    .outData        (ppu_mma_idle)
                    );
";

print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ECCEN_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ECCEN),
                    .outData        (ECCEN_flop)
                    );
";

foreach my $bank (0..3) {
print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) E1_",32+$bank,"_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (E1_",32+$bank,"_in),
                    .outData        (E1_",32+$bank,")
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) E2_",32+$bank,"_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (E2_",32+$bank,"_in),
                    .outData        (E2_",32+$bank,")
                    );
";
}

foreach my $bank (0..7) {
foreach my $quadrant (0..3) {
print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) E1_",$bank+8*$quadrant,"_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (E1_",$bank+8*$quadrant,"_in),
                    .outData        (E1_",$bank+8*$quadrant,")
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) E2_",$bank+8*$quadrant,"_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (E2_",$bank+8*$quadrant,"_in),
                    .outData        (E2_",$bank+8*$quadrant,")
                    );

";
}
}

foreach my $qppu (0..3) {
print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH($ppumma2qppumma_retiming)) ppu2qppu_${qppu}_req_umma_mbshift_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2qppu_${qppu}_req_umma_mbshift_taken),
                    .outData        (ppu2qppu_${qppu}_req_umma_mbshift_taken_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH($ppumma2qppumma_retiming)) ppu2qppu_${qppu}_req_umma_meta_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2qppu_${qppu}_req_umma_meta_taken),
                    .outData        (ppu2qppu_${qppu}_req_umma_meta_taken_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH($ppumma2qppumma_retiming)) ppu2qppu_${qppu}_req_umma_sfb_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2qppu_${qppu}_req_umma_sfb_taken),
                    .outData        (ppu2qppu_${qppu}_req_umma_sfb_taken_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH($ppumma2qppumma_retiming)) ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken),
                    .outData        (ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken_flop)
                    );

gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH($ppumma2qppumma_retiming)) ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken),
                    .outData        (ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken_flop)
                    );
";
}

print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) peer2ppu_remote_b_data_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (peer2ppu_remote_b_data_taken_in),
                    .outData        (peer2ppu_remote_b_data_taken)
                    );

gc_retiming_flop_pack #(.WIDTH(\$bits\(peer2ppu_remote_b_data_t)),.DEPTH(1)) peer2ppu_remote_b_data_pkt_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (peer2ppu_remote_b_data_valid),
                    .inData         (peer2ppu_remote_b_data_pkt),
                    .outDataValid   (peer2ppu_remote_b_data_valid_flop),
                    .outData        (peer2ppu_remote_b_data_pkt_flop)
                    );
";

print "
gc_retiming_flop_pack_self #(.WIDTH(1),.DEPTH(1)) ppu2peer_remote_b_data_taken_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inData         (ppu2peer_remote_b_data_taken),
                    .outData        (ppu2peer_remote_b_data_taken_flop)
                    );

gc_retiming_flop_pack #(.WIDTH(\$bits\(ppu2peer_remote_b_data_t)),.DEPTH(1)) ppu2peer_remote_b_data_pkt_reg (
                    .clk            (clk),    
                    .reset_         (reset_),      
                    .inDataValid    (ppu2peer_remote_b_data_valid_in),
                    .inData         (ppu2peer_remote_b_data_pkt_in),
                    .outDataValid   (ppu2peer_remote_b_data_valid),
                    .outData        (ppu2peer_remote_b_data_pkt)
                    );
";


print "
endmodule
";

print Standard_Footer();

