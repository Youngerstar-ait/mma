
use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use ppu_top_settings;
use gc_csrnode_config;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
   ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_PC_plus_one,
   ppu_mma2cbctrl_tembar_req_PC_plus_one,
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
   ppu2qppu_0_b_req_data_PC_plus_one,
   ppu2qppu_1_b_req_data_PC_plus_one,
   ppu2qppu_2_b_req_data_PC_plus_one,
   ppu2qppu_3_b_req_data_PC_plus_one,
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
input clk;
// synopsys sync_set_reset \"reset_\"
input reset_;
input ppu_id;
input testMode;
input [15:0] GC_CONTROL;
input [31:0] mcReg_registerTimingControl;
input pmReg_DisableModuleClockGatingThisModule_ppumma_centralbuffer;
input pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl;
input pmReg_DisableModuleClockGatingThisModule_ppumma_instrissue;
input pmReg_DisableModuleClockGatingThisModule_ppumma_instrread;
input pmReg_DisableModuleClockGatingThisModule_ppumma_uopissue;

input ECCEN;
input csr_profiling_enable;

output ppu_mma_idle;
output logic [31:0] ppummactrl2dbg_debug_info [$ppu_mma_debug_register_num-1:0];
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA");

foreach my $quadrant (0..3) {
foreach my $bank (0..7) {
print "
output                             E1_",$bank+8*$quadrant,";
output                             E2_",$bank+8*$quadrant,";
";
}
}

foreach my $bank (0..3) {
print "
output                             E1_",32+$bank,";
output                             E2_",32+$bank,";
";
}

print "
/*AUTOWIRE*/
wire pmReg_DisableModuleClockGating_ppu_mma = pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl;
wire pmReg_DisableModuleClockGating_instr_issue = pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl | pmReg_DisableModuleClockGatingThisModule_ppumma_instrissue;
wire pmReg_DisableModuleClockGating_instr_read = pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl | pmReg_DisableModuleClockGatingThisModule_ppumma_instrread;
wire pmReg_DisableModuleClockGating_uop_issue = pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl | pmReg_DisableModuleClockGatingThisModule_ppumma_uopissue;
wire pmReg_DisableModuleClockGating_center_buffer = pmReg_DisableModuleClockGatingThisModule_ppumma_ctrl | pmReg_DisableModuleClockGatingThisModule_ppumma_centralbuffer;


//uop issue info fifo occupancy, A set ownership, and the uop issue hang taps.
//Declared outside VIVANTE_DV_DEBUG because the debug register view reads them in every
//build, not only in the DV debug configuration.
wire one_wg_umma_uop_info_live;
wire two_wg_umma_uop_info_live;
wire umma_a_read_ctrl_set_0_fifo_live;
wire umma_a_read_ctrl_set_1_fifo_live;
wire pi_idle_state_dbg;
wire pi_ramp_up_state_dbg;
wire pi_warm_up_state_dbg;
wire pi_fill_dummy_state_dbg;
wire pi_active_state_dbg;
wire pi_ramp_down_wait_state_dbg;
wire pi_ramp_down_state_dbg;
wire [1:0] normal_uop_0_local_issue_cnt_dbg;
wire [1:0] normal_uop_0_remote_issue_cnt_dbg;
wire [1:0] normal_uop_1_local_issue_cnt_dbg;
wire [1:0] normal_uop_1_remote_issue_cnt_dbg;
wire [1:0] dummy_uop_0_local_issue_cnt_dbg;
wire [1:0] dummy_uop_0_remote_issue_cnt_dbg;
wire [1:0] dummy_uop_1_local_issue_cnt_dbg;
wire [1:0] dummy_uop_1_remote_issue_cnt_dbg;
wire [1:0] uop_arbiter_issue_cnt_dbg;
wire [1:0] uop_instr_0_last_cnt_dbg;
wire [1:0] uop_instr_1_last_cnt_dbg;
wire d0_uop_only_dummy_state_dbg;

`ifdef VIVANTE_DV_DEBUG
wire [",$umma_instr_info_bit_width+$pc_width+1-1,":0] umma_instr_uop_info;
wire [$pc_width-1:0] uop_read_local_b_buffer_PC_plus_one;
wire [$pc_width-1:0] uop_read_remote_b_buffer_PC_plus_one;
wire umma_instr_uop_a_reuse_hit;


wire [",$pc_width-1,":0] umma_qppu_0_uop_PC_plus_one;
wire [",$pc_width-1,":0] umma_qppu_1_uop_PC_plus_one;
wire [",$pc_width-1,":0] umma_qppu_2_uop_PC_plus_one;
wire [",$pc_width-1,":0] umma_qppu_3_uop_PC_plus_one;
`else
wire [",$umma_instr_info_bit_width-1,":0] umma_instr_uop_info;
`endif
";


print "
/*gc_ppu_mma_instr_issue_ctrl AUTO_TEMPLATE(
  .qppu2ppu_\\(.*\\) (qppu2ppu_\\1_flop),
  .ppu_mma2dppu_\\(.*\\) (ppu_mma2dppu_\\1_in),
  .ppu_mma2grpsch_\\(.*\\) (ppu_mma2grpsch_\\1_in),
  .ppu2qppu_\\(.*\\)_wg_ldlstmb_chkdep_instr_taken (ppu2qppu_\\1_wg_ldlstmb_chkdep_instr_taken_flop),
);*/
gc_ppu_mma_instr_issue_ctrl u_instr_issue_ctrl(
`ifdef VIVANTE_DV_DEBUG
   .ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_PC_plus_one (ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_PC_plus_one),
   .ppu_mma2cbctrl_tembar_req_PC_plus_one (ppu_mma2cbctrl_tembar_req_PC_plus_one),
`endif
/*AUTOINST*/
);

/*gc_ppu_mma_instr_read_ctrl AUTO_TEMPLATE(
  .qppu2ppu_\\(.*\\) (qppu2ppu_\\1_flop),
  .cbdata2ppu_ldlstmb_\\(.*\\) (cbdata2ppu_ldlstmb_\\1_flop),
  .cbdata2ppu_a_\\(.*\\) (cbdata2ppu_a_\\1_flop),
  .ppu2qppu_\\(.*\\)_req_umma_mbshift_taken (ppu2qppu_\\1_req_umma_mbshift_taken_flop),
  .ppu2qppu_\\(.*\\)_req_umma_meta_taken (ppu2qppu_\\1_req_umma_meta_taken_flop),
  .ppu2qppu_\\(.*\\)_req_umma_sfb_taken (ppu2qppu_\\1_req_umma_sfb_taken_flop),
);*/
gc_ppu_mma_instr_read_ctrl u_instr_read_ctrl(
  `ifdef VIVANTE_DV_DEBUG
  .ppu2l1lstx_rd_b_req_PC_plus_one (ppu2l1lstx_rd_b_req_PC_plus_one),
  .ppu2l1lstx_rd_b_req_wr_valid (ppu2l1lstx_rd_b_req_wr_valid),
  .ppu2l1lstx_rd_b_req_normal_wr_addr (ppu2l1lstx_rd_b_req_normal_wr_addr),
  .ppu2l1lstx_rd_b_req_shift_wr_addr (ppu2l1lstx_rd_b_req_shift_wr_addr),
  .ppu2l1lstx_rd_b_req_normal_wr_quadrant_id (ppu2l1lstx_rd_b_req_normal_wr_quadrant_id),
  .ppu2l1lstx_rd_b_req_shift_wr_quadrant_id (ppu2l1lstx_rd_b_req_shift_wr_quadrant_id),
  .ppu2l1lstx_rd_b_req_is_normal_flag (ppu2l1lstx_rd_b_req_is_normal_flag),
  .ppu2l1lstx_rd_b_req_is_shift_flag (ppu2l1lstx_rd_b_req_is_shift_flag),
  .ppu2l1lstx_rd_a_ldlstmb_req_PC_plus_one (ppu2l1lstx_rd_a_ldlstmb_req_PC_plus_one),
  .ppu2qppu_0_req_umma_a_PC_plus_one (ppu2qppu_0_req_umma_a_PC_plus_one),
  .ppu2qppu_1_req_umma_a_PC_plus_one (ppu2qppu_1_req_umma_a_PC_plus_one),
  .ppu2qppu_2_req_umma_a_PC_plus_one (ppu2qppu_2_req_umma_a_PC_plus_one),
  .ppu2qppu_3_req_umma_a_PC_plus_one (ppu2qppu_3_req_umma_a_PC_plus_one),
  .ppu2qppu_0_req_umma_meta_PC_plus_one (ppu2qppu_0_req_umma_meta_PC_plus_one),
  .ppu2qppu_1_req_umma_meta_PC_plus_one (ppu2qppu_1_req_umma_meta_PC_plus_one),
  .ppu2qppu_2_req_umma_meta_PC_plus_one (ppu2qppu_2_req_umma_meta_PC_plus_one),
  .ppu2qppu_3_req_umma_meta_PC_plus_one (ppu2qppu_3_req_umma_meta_PC_plus_one),
  .ppu2qppu_0_req_umma_sfa_PC_plus_one (ppu2qppu_0_req_umma_sfa_PC_plus_one),
  .ppu2qppu_1_req_umma_sfa_PC_plus_one (ppu2qppu_1_req_umma_sfa_PC_plus_one),
  .ppu2qppu_2_req_umma_sfa_PC_plus_one (ppu2qppu_2_req_umma_sfa_PC_plus_one),
  .ppu2qppu_3_req_umma_sfa_PC_plus_one (ppu2qppu_3_req_umma_sfa_PC_plus_one),
  .ppu2qppu_0_req_umma_sfb_PC_plus_one (ppu2qppu_0_req_umma_sfb_PC_plus_one),
  .ppu2qppu_1_req_umma_sfb_PC_plus_one (ppu2qppu_1_req_umma_sfb_PC_plus_one),
  .ppu2qppu_2_req_umma_sfb_PC_plus_one (ppu2qppu_2_req_umma_sfb_PC_plus_one),
  .ppu2qppu_3_req_umma_sfb_PC_plus_one (ppu2qppu_3_req_umma_sfb_PC_plus_one),
  .ppu2qppu_0_req_umma_mbshift_PC_plus_one (ppu2qppu_0_req_umma_mbshift_PC_plus_one),
  .ppu2qppu_1_req_umma_mbshift_PC_plus_one (ppu2qppu_1_req_umma_mbshift_PC_plus_one),
  .ppu2qppu_2_req_umma_mbshift_PC_plus_one (ppu2qppu_2_req_umma_mbshift_PC_plus_one),
  .ppu2qppu_3_req_umma_mbshift_PC_plus_one (ppu2qppu_3_req_umma_mbshift_PC_plus_one),
  .umma_instr_uop_a_reuse_hit (umma_instr_uop_a_reuse_hit),
  `endif
/*AUTOINST*/
);

/*gc_ppu_mma_uop_issue_ctrl AUTO_TEMPLATE(
  .csrreg\\(.*\\) (csrreg\\1_flop),
  .qppu2ppu_\\(.*\\) (qppu2ppu_\\1_flop),
  .ppu2pwd_ramp_up_apply (ppu2pwd_ramp_up_apply_in),
  .ppu2pwd_ramp_down_apply (ppu2pwd_ramp_down_apply_in),
  .pwd2ppu_ramp_up_grant (pwd2ppu_ramp_up_grant_flop),
  .pwd2ppu_ramp_down_grant (pwd2ppu_ramp_down_grant_flop),

);*/
gc_ppu_mma_uop_issue_ctrl u_uop_issue_ctrl(
`ifdef VIVANTE_DV_DEBUG
  .uop_read_local_b_buffer_PC_plus_one (uop_read_local_b_buffer_PC_plus_one),
  .uop_read_remote_b_buffer_PC_plus_one (uop_read_remote_b_buffer_PC_plus_one),
  .ppu2qppu_0_dbg_req_valid (ppu2qppu_0_dbg_req_valid),
  .ppu2qppu_0_dbg_req_PC_plus_one (ppu2qppu_0_dbg_req_PC_plus_one),
  .ppu2qppu_0_req_uop_PC_plus_one (ppu2qppu_0_req_uop_PC_plus_one),
  .ppu2qppu_0_req_uop_id (ppu2qppu_0_req_uop_id),
  .ppu2qppu_0_req_uop_paddr_0 (ppu2qppu_0_req_uop_paddr_0),
  .ppu2qppu_0_req_uop_paddr_1 (ppu2qppu_0_req_uop_paddr_1),
  .ppu2qppu_0_req_uop_paddr_quadrant_id (ppu2qppu_0_req_uop_paddr_quadrant_id),
  .ppu2qppu_0_req_uop_mask_shift_bit (ppu2qppu_0_req_uop_mask_shift_bit),
  .ppu2qppu_1_dbg_req_valid (ppu2qppu_1_dbg_req_valid),
  .ppu2qppu_1_dbg_req_PC_plus_one (ppu2qppu_1_dbg_req_PC_plus_one),
  .ppu2qppu_1_req_uop_PC_plus_one (ppu2qppu_1_req_uop_PC_plus_one),
  .ppu2qppu_1_req_uop_id (ppu2qppu_1_req_uop_id),
  .ppu2qppu_1_req_uop_paddr_0 (ppu2qppu_1_req_uop_paddr_0),
  .ppu2qppu_1_req_uop_paddr_1 (ppu2qppu_1_req_uop_paddr_1),
  .ppu2qppu_1_req_uop_paddr_quadrant_id (ppu2qppu_1_req_uop_paddr_quadrant_id),
  .ppu2qppu_1_req_uop_mask_shift_bit (ppu2qppu_1_req_uop_mask_shift_bit),
  .ppu2qppu_2_dbg_req_valid (ppu2qppu_2_dbg_req_valid),
  .ppu2qppu_2_dbg_req_PC_plus_one (ppu2qppu_2_dbg_req_PC_plus_one),
  .ppu2qppu_2_req_uop_PC_plus_one (ppu2qppu_2_req_uop_PC_plus_one),
  .ppu2qppu_2_req_uop_id (ppu2qppu_2_req_uop_id),
  .ppu2qppu_2_req_uop_paddr_0 (ppu2qppu_2_req_uop_paddr_0),
  .ppu2qppu_2_req_uop_paddr_1 (ppu2qppu_2_req_uop_paddr_1),
  .ppu2qppu_2_req_uop_paddr_quadrant_id (ppu2qppu_2_req_uop_paddr_quadrant_id),
  .ppu2qppu_2_req_uop_mask_shift_bit (ppu2qppu_2_req_uop_mask_shift_bit),
  .ppu2qppu_3_dbg_req_valid (ppu2qppu_3_dbg_req_valid),
  .ppu2qppu_3_dbg_req_PC_plus_one (ppu2qppu_3_dbg_req_PC_plus_one),
  .ppu2qppu_3_req_uop_PC_plus_one (ppu2qppu_3_req_uop_PC_plus_one),
  .ppu2qppu_3_req_uop_id (ppu2qppu_3_req_uop_id),
  .ppu2qppu_3_req_uop_paddr_0 (ppu2qppu_3_req_uop_paddr_0),
  .ppu2qppu_3_req_uop_paddr_1 (ppu2qppu_3_req_uop_paddr_1),
  .ppu2qppu_3_req_uop_paddr_quadrant_id (ppu2qppu_3_req_uop_paddr_quadrant_id),
  .ppu2qppu_3_req_uop_mask_shift_bit (ppu2qppu_3_req_uop_mask_shift_bit),
  .ref_cnt_dbg_q0_dec_valid (ref_cnt_dbg_q0_dec_valid),
  .ref_cnt_dbg_q0_dec_addr (ref_cnt_dbg_q0_dec_addr),
  .ref_cnt_dbg_q1_dec_valid (ref_cnt_dbg_q1_dec_valid),
  .ref_cnt_dbg_q1_dec_addr (ref_cnt_dbg_q1_dec_addr),
  .ref_cnt_dbg_q2_dec_valid (ref_cnt_dbg_q2_dec_valid),
  .ref_cnt_dbg_q2_dec_addr (ref_cnt_dbg_q2_dec_addr),
  .ref_cnt_dbg_q3_dec_valid (ref_cnt_dbg_q3_dec_valid),
  .ref_cnt_dbg_q3_dec_addr (ref_cnt_dbg_q3_dec_addr),
  .ref_cnt_dbg_dec_PC_plus_one (ref_cnt_dbg_dec_PC_plus_one),
  .ref_cnt_dbg_q0_clear_valid (ref_cnt_dbg_q0_clear_valid),
  .ref_cnt_dbg_q0_clear_addr_0 (ref_cnt_dbg_q0_clear_addr_0),
  .ref_cnt_dbg_q0_clear_addr_1 (ref_cnt_dbg_q0_clear_addr_1),
  .ref_cnt_dbg_q0_clear_addr_2 (ref_cnt_dbg_q0_clear_addr_2),
  .ref_cnt_dbg_q0_clear_addr_3 (ref_cnt_dbg_q0_clear_addr_3),
  .ref_cnt_dbg_q0_clear_addr_4 (ref_cnt_dbg_q0_clear_addr_4),
  .ref_cnt_dbg_q0_clear_addr_5 (ref_cnt_dbg_q0_clear_addr_5),
  .ref_cnt_dbg_q0_clear_addr_6 (ref_cnt_dbg_q0_clear_addr_6),
  .ref_cnt_dbg_q0_clear_addr_7 (ref_cnt_dbg_q0_clear_addr_7),
  .ref_cnt_dbg_q1_clear_valid (ref_cnt_dbg_q1_clear_valid),
  .ref_cnt_dbg_q1_clear_addr_0 (ref_cnt_dbg_q1_clear_addr_0),
  .ref_cnt_dbg_q1_clear_addr_1 (ref_cnt_dbg_q1_clear_addr_1),
  .ref_cnt_dbg_q1_clear_addr_2 (ref_cnt_dbg_q1_clear_addr_2),
  .ref_cnt_dbg_q1_clear_addr_3 (ref_cnt_dbg_q1_clear_addr_3),
  .ref_cnt_dbg_q1_clear_addr_4 (ref_cnt_dbg_q1_clear_addr_4),
  .ref_cnt_dbg_q1_clear_addr_5 (ref_cnt_dbg_q1_clear_addr_5),
  .ref_cnt_dbg_q1_clear_addr_6 (ref_cnt_dbg_q1_clear_addr_6),
  .ref_cnt_dbg_q1_clear_addr_7 (ref_cnt_dbg_q1_clear_addr_7),
  .ref_cnt_dbg_q2_clear_valid (ref_cnt_dbg_q2_clear_valid),
  .ref_cnt_dbg_q2_clear_addr_0 (ref_cnt_dbg_q2_clear_addr_0),
  .ref_cnt_dbg_q2_clear_addr_1 (ref_cnt_dbg_q2_clear_addr_1),
  .ref_cnt_dbg_q2_clear_addr_2 (ref_cnt_dbg_q2_clear_addr_2),
  .ref_cnt_dbg_q2_clear_addr_3 (ref_cnt_dbg_q2_clear_addr_3),
  .ref_cnt_dbg_q2_clear_addr_4 (ref_cnt_dbg_q2_clear_addr_4),
  .ref_cnt_dbg_q2_clear_addr_5 (ref_cnt_dbg_q2_clear_addr_5),
  .ref_cnt_dbg_q2_clear_addr_6 (ref_cnt_dbg_q2_clear_addr_6),
  .ref_cnt_dbg_q2_clear_addr_7 (ref_cnt_dbg_q2_clear_addr_7),
  .ref_cnt_dbg_q3_clear_valid (ref_cnt_dbg_q3_clear_valid),
  .ref_cnt_dbg_q3_clear_addr_0 (ref_cnt_dbg_q3_clear_addr_0),
  .ref_cnt_dbg_q3_clear_addr_1 (ref_cnt_dbg_q3_clear_addr_1),
  .ref_cnt_dbg_q3_clear_addr_2 (ref_cnt_dbg_q3_clear_addr_2),
  .ref_cnt_dbg_q3_clear_addr_3 (ref_cnt_dbg_q3_clear_addr_3),
  .ref_cnt_dbg_q3_clear_addr_4 (ref_cnt_dbg_q3_clear_addr_4),
  .ref_cnt_dbg_q3_clear_addr_5 (ref_cnt_dbg_q3_clear_addr_5),
  .ref_cnt_dbg_q3_clear_addr_6 (ref_cnt_dbg_q3_clear_addr_6),
  .ref_cnt_dbg_q3_clear_addr_7 (ref_cnt_dbg_q3_clear_addr_7),
  .ref_cnt_dbg_clear_lane_mask (ref_cnt_dbg_clear_lane_mask),
  .ref_cnt_dbg_clear_PC_plus_one (ref_cnt_dbg_clear_PC_plus_one),
  .umma_instr_uop_a_reuse_hit (umma_instr_uop_a_reuse_hit),
  .umma_qppu_0_uop_PC_plus_one (umma_qppu_0_uop_PC_plus_one),
  .umma_qppu_1_uop_PC_plus_one (umma_qppu_1_uop_PC_plus_one),
  .umma_qppu_2_uop_PC_plus_one (umma_qppu_2_uop_PC_plus_one),
  .umma_qppu_3_uop_PC_plus_one (umma_qppu_3_uop_PC_plus_one),
`endif
/*AUTOINST*/
);

/*gc_ppu_mma_center_b_buffer AUTO_TEMPLATE(
  .ECCEN (ECCEN_flop),
  .E1_\\(.*\\) (E1_\\1_in),
  .E2_\\(.*\\) (E2_\\1_in),
  .peer2ppu_remote_b_data_valid (peer2ppu_remote_b_data_valid_flop),
  .peer2ppu_remote_b_data_taken (peer2ppu_remote_b_data_taken_in),
  .peer2ppu_remote_b_data_pkt (peer2ppu_remote_b_data_pkt_flop),
  .ppu2peer_remote_b_data_valid (ppu2peer_remote_b_data_valid_in),
  .ppu2peer_remote_b_data_taken (ppu2peer_remote_b_data_taken_flop),
  .ppu2peer_remote_b_data_pkt (ppu2peer_remote_b_data_pkt_in),
);*/
gc_ppu_mma_center_b_buffer u_center_b_buffer(
`ifdef VIVANTE_DV_DEBUG
  .uop_read_local_b_buffer_PC_plus_one (uop_read_local_b_buffer_PC_plus_one),
  .uop_read_remote_b_buffer_PC_plus_one (uop_read_remote_b_buffer_PC_plus_one),
  .ppu2qppu_0_b_req_data_PC_plus_one (ppu2qppu_0_b_req_data_PC_plus_one),
  .ppu2qppu_1_b_req_data_PC_plus_one (ppu2qppu_1_b_req_data_PC_plus_one),
  .ppu2qppu_2_b_req_data_PC_plus_one (ppu2qppu_2_b_req_data_PC_plus_one),
  .ppu2qppu_3_b_req_data_PC_plus_one (ppu2qppu_3_b_req_data_PC_plus_one),
`endif
/*AUTOINST*/
);

/*gc_ppu_mma_probe AUTO_TEMPLATE(
);*/
gc_ppu_mma_probe u_mma_probe(/*AUTOINST*/
);
";

print "
// reg_0 : issue FIFO empty/full + alloc
wire [31:0] ppu_mma_ctrl_debug_reg_0 = {6'd0,
                                   umma_instr_uop_vector,
                                   umma_instr_entry_valid_vector,
                                   umma_inst_entry_cnt,
                                   one_wg_all_fifo_empty,
                                   one_wg_all_fifo_full,
                                   two_wg_all_fifo_empty,
                                   two_wg_all_fifo_full,
                                   one_wg_ldlstmb_fifo_empty,
                                   one_wg_ldlstmb_fifo_full,
                                   two_wg_ldlstmb_fifo_empty,
                                   two_wg_ldlstmb_fifo_full,
                                   one_wg_ldlstmb_chkdep_fifo_ready,
                                   two_wg_ldlstmb_chkdep_fifo_ready,
                                   one_wg_all_can_pop,
                                   two_wg_all_can_pop,
                                   one_wg_ldlstmb_can_pop,
                                   two_wg_ldlstmb_can_pop,
                                   one_wg_instr_valid,
                                   two_wg_instr_valid,
                                   umma_instr_entry_full,
                                   umma_read_entry_empty};

// reg_1 : uop waiting fifo + req queue ready
wire [31:0] ppu_mma_ctrl_debug_reg_1 = {11'd0,
                                   d0_uop_only_dummy_state_dbg,
                                   umma_instr_uop_local_waiting_fifo_empty,
                                   umma_instr_uop_local_waiting_fifo_full,
                                   umma_instr_uop_remote_waiting_fifo_empty,
                                   umma_instr_uop_remote_waiting_fifo_full,
                                   uop_instr_0_local_fifo_empty,
                                   uop_instr_0_remote_fifo_empty,
                                   uop_instr_1_local_fifo_empty,
                                   uop_instr_1_remote_fifo_empty,
                                   sfb_req_fifo_empty,
                                   sfb_req_queue_ready,
                                   sfb_credit_fifo_local_ready,
                                   sfa_req_queue_ready,
                                   meta_req_queue_ready,
                                   a_mb_req_queue_ready,
                                   a_ls_req_queue_ready,
                                   b_rd_req_fifo_empty,
                                   b_req_queue_ready};

// reg_2 : idle + entry ready
wire [31:0] ppu_mma_ctrl_debug_reg_2 = {7'd0,
                                   pi_idle_state_dbg,
                                   pi_ramp_up_state_dbg,
                                   pi_warm_up_state_dbg,
                                   pi_fill_dummy_state_dbg,
                                   pi_active_state_dbg,
                                   pi_ramp_down_wait_state_dbg,
                                   pi_ramp_down_state_dbg,
                                   instr_issue_ctrl_idle,
                                   instr_read_ctrl_idle,
                                   b_read_ctrl_idle,
                                   a_read_ctrl_idle,
                                   meta_read_ctrl_idle,
                                   sfa_read_ctrl_idle,
                                   sfb_read_ctrl_idle,
                                   ldlstmb_read_ctrl_idle,
                                   uop_issue_ctrl_idle,
                                   uop_instr_0_local_idle,
                                   uop_instr_0_remote_idle,
                                   uop_instr_1_local_idle,
                                   uop_instr_1_remote_idle,
                                   center_b_buffer_idle,
                                   local_b_buffer_idle,
                                   umma_instr_uop_entry_ready,
                                   umma_instr_uop_cmask_entry_ready,
                                   umma_instr_set_ctrl_fifo_ready};

// reg_3 : peer b data + wr_addr fifo + local_ready
wire [31:0] ppu_mma_ctrl_debug_reg_3 = {normal_uop_0_local_issue_cnt_dbg,
                                   normal_uop_0_remote_issue_cnt_dbg,
                                   normal_uop_1_local_issue_cnt_dbg,
                                   normal_uop_1_remote_issue_cnt_dbg,
                                   uop_arbiter_issue_cnt_dbg,
                                   uop_instr_0_last_cnt_dbg,
                                   uop_instr_1_last_cnt_dbg,
                                   peer2ppu_remote_b_data_fifo_empty_0,
                                   peer2ppu_remote_b_data_fifo_full_0,
                                   peer2ppu_remote_b_data_fifo_empty_1,
                                   peer2ppu_remote_b_data_fifo_full_1,
                                   peer2ppu_remote_b_data_fifo_empty_2,
                                   peer2ppu_remote_b_data_fifo_full_2,
                                   peer2ppu_remote_b_data_fifo_empty_3,
                                   peer2ppu_remote_b_data_fifo_full_3,
                                   umma_normal_wr_addr_fifo_empty,
                                   umma_normal_wr_addr_fifo_full,
                                   umma_shift_wr_addr_fifo_empty,
                                   umma_shift_wr_addr_fifo_full,
                                   l1lstx2ppu_b_req_data_local_ready,
                                   ppu2l1lstx_rd_a_ldlstmb_req_local_ready,
                                   ppu2qppu_0_req_umma_mbshift_ready,
                                   ppu2qppu_1_req_umma_mbshift_ready,
                                   ppu2qppu_2_req_umma_mbshift_ready,
                                   ppu2qppu_3_req_umma_mbshift_ready};

// reg_4 : credit/cnt is_zero + chk_pass
wire [31:0] ppu_mma_ctrl_debug_reg_4 = {13'd0,
                                   dummy_uop_0_local_issue_cnt_dbg,
                                   dummy_uop_0_remote_issue_cnt_dbg,
                                   dummy_uop_1_local_issue_cnt_dbg,
                                   dummy_uop_1_remote_issue_cnt_dbg,
                                   total_read_credit_cnt_is_zero,
                                   a_ls_read_credit_cnt_is_zero,
                                   remote_b_buffer_data_cnt_is_zero,
                                   umma_b_remain_req_cnt_is_zero,
                                   sfb_set_cnt_is_zero,
                                   sfa_set_cnt_is_zero,
                                   meta_set_cnt_is_zero,
                                   ldlstmb_issue_cnt_is_zero,
                                   ppu2peer_remote_b_credit_cnt_inc,
                                   mbshift_raw_chk_pass,
                                   mbshift_war_chk_pass};

// reg_5 : reuse hit + read_ctrl state
wire [31:0] ppu_mma_ctrl_debug_reg_5 = {10'd0,
                                   sfb_can_sel_set_vector,
                                   b_stm_state,
                                   a_ls_state,
                                   a_mb_state,
                                   meta_state,
                                   sfa_state,
                                   sfb_state,
                                   b_reuse_hit,
                                   a_ls_reuse_hit,
                                   a_mb_reuse_hit,
                                   meta_reuse_hit,
                                   sfa_reuse_hit};

// reg_6 : uop instr0/1 valid-last-state-grant
wire [31:0] ppu_mma_ctrl_debug_reg_6 = {12'd0,
                                   uop_instr_0_local_state,
                                   uop_instr_0_remote_state,
                                   uop_instr_1_local_state,
                                   uop_instr_1_remote_state,
                                   uop_instr_0_local_valid,
                                   uop_instr_0_local_is_last,
                                   uop_instr_0_remote_valid,
                                   uop_instr_0_remote_is_last,
                                   uop_instr_1_local_valid,
                                   uop_instr_1_local_is_last,
                                   uop_instr_1_remote_valid,
                                   uop_instr_1_remote_is_last,
                                   uop_instr_0_local_grant,
                                   uop_instr_0_remote_grant,
                                   uop_instr_1_local_grant,
                                   uop_instr_1_remote_grant};

// reg_7 : umma entry rd_ready + sfb rd_ready vec + entry_id_vector
wire [31:0] ppu_mma_ctrl_debug_reg_7 = {1'd0,
                                   instr_0_sfb_rd_ready_vector,
                                   instr_1_sfb_rd_ready_vector,
                                   umma_instr_entry_id_vector,
                                   umma_a_entry_0_rd_ready,
                                   umma_a_entry_1_rd_ready,
                                   umma_a_entry_2_rd_ready,
                                   umma_meta_entry_0_rd_ready,
                                   umma_meta_entry_1_rd_ready,
                                   umma_meta_entry_2_rd_ready,
                                   umma_sfa_entry_0_rd_ready,
                                   umma_sfa_entry_1_rd_ready,
                                   umma_sfa_entry_2_rd_ready};

// reg_8 : umma ready_vector + set/info live
wire [31:0] ppu_mma_ctrl_debug_reg_8 = {10'd0,
                                   umma_instr_b_ready_vector,
                                   umma_instr_a_mb_ready_vector,
                                   umma_instr_a_ls_ready_vector,
                                   umma_instr_meta_ready_vector,
                                   umma_instr_sfa_ready_vector,
                                   umma_instr_sfb_ready_vector,
                                   umma_a_read_ctrl_set_0_fifo_live,
                                   umma_a_read_ctrl_set_1_fifo_live,
                                   one_wg_umma_uop_info_live,
                                   two_wg_umma_uop_info_live};

// reg_9 : done_cnt is_zero (one/two wg x umma/ldlstmb/mbshift x qppu0-3)
wire [31:0] ppu_mma_ctrl_debug_reg_9 = {8'd0,
                                   one_wg_ldlstmb_qppu0_done_cnt_is_zero,
                                   one_wg_ldlstmb_qppu1_done_cnt_is_zero,
                                   one_wg_ldlstmb_qppu2_done_cnt_is_zero,
                                   one_wg_ldlstmb_qppu3_done_cnt_is_zero,
                                   one_wg_mbshift_qppu0_done_cnt_is_zero,
                                   one_wg_mbshift_qppu1_done_cnt_is_zero,
                                   one_wg_mbshift_qppu2_done_cnt_is_zero,
                                   one_wg_mbshift_qppu3_done_cnt_is_zero,
                                   one_wg_umma_qppu0_done_cnt_is_zero,
                                   one_wg_umma_qppu1_done_cnt_is_zero,
                                   one_wg_umma_qppu2_done_cnt_is_zero,
                                   one_wg_umma_qppu3_done_cnt_is_zero,
                                   two_wg_ldlstmb_qppu0_done_cnt_is_zero,
                                   two_wg_ldlstmb_qppu1_done_cnt_is_zero,
                                   two_wg_ldlstmb_qppu2_done_cnt_is_zero,
                                   two_wg_ldlstmb_qppu3_done_cnt_is_zero,
                                   two_wg_mbshift_qppu0_done_cnt_is_zero,
                                   two_wg_mbshift_qppu1_done_cnt_is_zero,
                                   two_wg_mbshift_qppu2_done_cnt_is_zero,
                                   two_wg_mbshift_qppu3_done_cnt_is_zero,
                                   two_wg_umma_qppu0_done_cnt_is_zero,
                                   two_wg_umma_qppu1_done_cnt_is_zero,
                                   two_wg_umma_qppu2_done_cnt_is_zero,
                                   two_wg_umma_qppu3_done_cnt_is_zero};

// reg_10 : umma waiting fifo empty (one/two wg)
wire [31:0] ppu_mma_ctrl_debug_reg_10 = {16'd0,
                                   one_wg_umma_waiting_fifo_empty[7:0],
                                   two_wg_umma_waiting_fifo_empty[7:0]};

// reg_11 : umma instr0 灞炴€?+ one_wg_instr_age
wire [31:0] ppu_mma_ctrl_debug_reg_11 = {one_wg_all_instr_age,
                                   umma_instr_0_n_size,
                                   umma_instr_0_d_mode,
                                   umma_instr_0_b_sub_buf_num,
                                   umma_instr_0_v_buf_sel,
                                   umma_instr_0_bs,
                                   umma_instr_0_max_shift,
                                   umma_instr_0_wg_cnt,
                                   umma_instr_0_aloc};

// reg_12 : umma instr1 灞炴€?+ one_wg_ldlstmb_instr_age
wire [31:0] ppu_mma_ctrl_debug_reg_12 = {one_wg_ldlstmb_instr_age,
                                   umma_instr_1_n_size,
                                   umma_instr_1_d_mode,
                                   umma_instr_1_b_sub_buf_num,
                                   umma_instr_1_v_buf_sel,
                                   umma_instr_1_bs,
                                   umma_instr_1_max_shift,
                                   umma_instr_1_wg_cnt,
                                   umma_instr_1_aloc};

// reg_13 : umma instr2 灞炴€?+ two_wg_instr_age
wire [31:0] ppu_mma_ctrl_debug_reg_13 = {two_wg_all_instr_age,
                                   umma_instr_2_n_size,
                                   umma_instr_2_d_mode,
                                   umma_instr_2_b_sub_buf_num,
                                   umma_instr_2_v_buf_sel,
                                   umma_instr_2_bs,
                                   umma_instr_2_max_shift,
                                   umma_instr_2_wg_cnt,
                                   umma_instr_2_aloc};

// reg_14 : opcode/shape one_wg
wire [31:0] ppu_mma_ctrl_debug_reg_14 = {6'd0,
                                   one_wg_all_instr_opcode,
                                   one_wg_ldlstmb_instr_opcode,
                                   one_wg_all_instr_ldlstmb_shape,
                                   one_wg_ldlstmb_instr_shape};

// reg_15 : opcode/shape two_wg
wire [31:0] ppu_mma_ctrl_debug_reg_15 = {6'd0,
                                   two_wg_all_instr_opcode,
                                   two_wg_ldlstmb_instr_opcode,
                                   two_wg_all_instr_ldlstmb_shape,
                                   two_wg_ldlstmb_instr_shape};

// reg_16 : two_wg_ldlstmb_instr_age
wire [31:0] ppu_mma_ctrl_debug_reg_16 = {20'd0,
                                   two_wg_ldlstmb_instr_age};
";

my $dbg_num_m1 = $ppu_mma_debug_register_num-1;

foreach my $dbg (0..$dbg_num_m1) {
print "
assign ppummactrl2dbg_debug_info[${dbg}] = ppu_mma_ctrl_debug_reg_${dbg};";
}

print "
`ifdef ASSERT_ON
wire [",12-1,":0] dut_req_id = {ppu2l1lstx_rd_b_req_pkt.is_shift,
                          ppu2l1lstx_rd_b_req_pkt.is_normal,
                          ppu2l1lstx_rd_b_req_pkt.data_type,
                          ppu2l1lstx_rd_b_req_pkt.entry_id,
                          ppu2l1lstx_rd_b_req_pkt.last,
                          ppu2l1lstx_rd_b_req_pkt.swizzle_mode,
                          ppu2l1lstx_rd_b_req_pkt.trans_index,
                          ppu2l1lstx_rd_b_req_pkt.trans_en};

wire [",12-1,":0] ext_ack_id = {l1lstx2ppu_b_req_data_pkt.is_shift,
                          l1lstx2ppu_b_req_data_pkt.is_normal,
                          l1lstx2ppu_b_req_data_pkt.data_type,
                          l1lstx2ppu_b_req_data_pkt.entry_id,
                          l1lstx2ppu_b_req_data_pkt.last,
                          l1lstx2ppu_b_req_data_pkt.swizzle_mode,
                          l1lstx2ppu_b_req_data_pkt.trans_index,
                          l1lstx2ppu_b_req_data_pkt.trans_en};

wire b_req_fifo_full;
wire b_req_fifo_empty;

wire [",12-1,":0] dut_req_out_id;
AQ_fifo_flopped #(.DWIDTH(12),.DEPTH(32))
b_req_fifo (.clk(clk),.reset_(reset_),
            .push    (ppu2l1lstx_rd_b_req_valid),
            .inData  (dut_req_id),
            .pop     (l1lstx2ppu_b_req_data_valid),
            .outData (dut_req_out_id),
            .full    (b_req_fifo_full),
            .empty   (b_req_fifo_empty),
            .halfFull(),
            .idle    ());

b_ack_keep_order_check : assert property( @(posedge clk) disable iff (!reset_) (l1lstx2ppu_b_req_data_valid |-> ((!b_req_fifo_empty) & (ext_ack_id == dut_req_out_id))));
b_data_taken_check : assert property (@(posedge clk) disable iff (!reset_) (ppu2l1lstx_rd_b_req_taken |-> (!b_req_fifo_empty)));
";

print "
//uop done cnt";

foreach my $qppu (0..3) {
print "
wire [4:0] qppu_${qppu}_uop_send_req_cnt;
wire qppu_${qppu}_uop_send_req_cnt_inc = ppu2qppu_${qppu}_req_uop_valid & (~ppu2qppu_${qppu}_req_uop_pkt.is_dummy);
wire [4:0] qppu_${qppu}_uop_send_req_cnt_nxt = qppu_${qppu}_uop_send_req_cnt + qppu_${qppu}_uop_send_req_cnt_inc ;
wire qppu_${qppu}_uop_send_req_cnt_reg_en = qppu_${qppu}_uop_send_req_cnt_inc;

gc_dren_reg #(5, {5'd0})
qppu_${qppu}_uop_send_req_cnt_reg(
    .out (qppu_${qppu}_uop_send_req_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (qppu_${qppu}_uop_send_req_cnt_reg_en), 
    .in  (qppu_${qppu}_uop_send_req_cnt_nxt)
);

wire [4:0] qppu_${qppu}_uop_ack_req_cnt;
wire qppu_${qppu}_uop_ack_req_cnt_dec = qppu2ppu_${qppu}_umma_uop_done;
wire [4:0] qppu_${qppu}_uop_ack_req_cnt_nxt = qppu_${qppu}_uop_ack_req_cnt + qppu_${qppu}_uop_ack_req_cnt_dec;
wire qppu_${qppu}_uop_ack_req_cnt_reg_en = qppu_${qppu}_uop_ack_req_cnt_dec;

gc_dren_reg #(5, {5'd0})
qppu_${qppu}_uop_ack_req_cnt_reg(
    .out (qppu_${qppu}_uop_ack_req_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (qppu_${qppu}_uop_ack_req_cnt_reg_en), 
    .in  (qppu_${qppu}_uop_ack_req_cnt_nxt)
);

wire qppu_${qppu}_req_fifo_push = ppu2qppu_${qppu}_req_uop_valid & (~ppu2qppu_${qppu}_req_uop_pkt.is_dummy);
wire qppu_${qppu}_req_fifo_pop = qppu2ppu_${qppu}_umma_uop_done;
wire [",1+5-1,":0] qppu_${qppu}_uop_send_req_id = {ppu2qppu_${qppu}_req_uop_pkt.is_last,qppu_${qppu}_uop_send_req_cnt};
wire [",1+5-1,":0] qppu_${qppu}_uop_ext_req_id = {qppu2ppu_${qppu}_umma_uop_is_last,qppu_${qppu}_uop_ack_req_cnt};
wire [",1+5-1,":0] qppu_${qppu}_uop_ack_req_id;
wire qppu_${qppu}_uop_req_fifo_full, qppu_${qppu}_uop_req_fifo_empty;
AQ_fifo_flopped #(.DWIDTH(1+5),.DEPTH(32))
qppu_${qppu}_req_fifo (.clk(clk),.reset_(reset_),
            .push    (qppu_${qppu}_req_fifo_push),
            .inData  (qppu_${qppu}_uop_send_req_id),
            .pop     (qppu_${qppu}_req_fifo_pop),
            .outData (qppu_${qppu}_uop_ack_req_id),
            .full    (qppu_${qppu}_uop_req_fifo_full),
            .empty   (qppu_${qppu}_uop_req_fifo_empty),
            .halfFull(),
            .idle    ());

qppu_${qppu}_uop_ack_check : assert property( @(posedge clk) disable iff (!reset_) (qppu2ppu_${qppu}_umma_uop_done |-> ((!qppu_${qppu}_uop_req_fifo_empty) & (qppu_${qppu}_uop_ack_req_id == qppu_${qppu}_uop_ext_req_id))));
";
}


foreach my $qppu (0..3) {
print "
//read src ready assume
wire [",2-1,":0] qppu_${qppu}_a_read_ext_req_id = qppu2ppu_${qppu}_req_umma_a_rd_done_entry_id;

wire [",2-1,":0] qppu_${qppu}_a_read_mb_send_req_id = ppu2qppu_${qppu}_req_umma_a_pkt.entry_id;
wire [",2-1,":0] qppu_${qppu}_a_read_mb_ack_req_id;
wire qppu_${qppu}_a_read_mb_req_fifo_full,qppu_${qppu}_a_read_mb_req_fifo_empty;

AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(5))
qppu_${qppu}_a_read_mb_req_fifo (.clk(clk),.reset_(reset_),
            .push    (ppu2qppu_${qppu}_req_umma_a_valid),
            .inData  (qppu_${qppu}_a_read_mb_send_req_id),
            .pop     (qppu2ppu_${qppu}_req_umma_a_rd_done),
            .outData (qppu_${qppu}_a_read_mb_ack_req_id),
            .full    (qppu_${qppu}_a_read_mb_req_fifo_full),
            .empty   (qppu_${qppu}_a_read_mb_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire [",1+2-1,":0] qppu_${qppu}_a_read_ls_ack_req_id;
wire qppu_${qppu}_a_read_ls_req_fifo_full,qppu_${qppu}_a_read_ls_req_fifo_empty;
wire qppu_${qppu}_a_read_ls_req_fifo_push = ppu2l1lstx_rd_a_ldlstmb_req_valid & (ppu2l1lstx_rd_a_ldlstmb_req_pkt.last) & (!ppu2l1lstx_rd_a_ldlstmb_req_pkt.client) & (!qppu_${qppu}_a_read_ls_req_fifo_full);//0 is A matrix
wire qppu_${qppu}_a_read_ls_req_fifo_pop = ((cbdata2ppu_mma_a_rd_done & (!cbdata2ppu_mma_a_rd_pkt.set_id) & (!qppu_${qppu}_a_read_ls_ack_req_id[2])) | (cbdata2ppu_mma_a_rd_done & cbdata2ppu_mma_a_rd_pkt.set_id & qppu_${qppu}_a_read_ls_ack_req_id[2])) & (!qppu_${qppu}_a_read_ls_req_fifo_empty);
wire [",1+2-1,":0] qppu_${qppu}_a_read_ls_send_req_id = {ppu2l1lstx_rd_a_ldlstmb_req_pkt.set_id,ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id};


AQ_fifo_flopped #(.DWIDTH(1+2),.DEPTH(5))
qppu_${qppu}_a_read_ls_req_fifo (.clk(clk),.reset_(reset_),
            .push    (qppu_${qppu}_a_read_ls_req_fifo_push),
            .inData  (qppu_${qppu}_a_read_ls_send_req_id),
            .pop     (qppu_${qppu}_a_read_ls_req_fifo_pop),
            .outData (qppu_${qppu}_a_read_ls_ack_req_id),
            .full    (qppu_${qppu}_a_read_ls_req_fifo_full),
            .empty   (qppu_${qppu}_a_read_ls_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire qppu_${qppu}_cbdata_a_dec_fifo_full,qppu_${qppu}_cbdata_a_dec_fifo_empty;
wire qppu_${qppu}_cbdata_a_dec_fifo_push = qppu_${qppu}_a_read_ls_req_fifo_pop & (!qppu_${qppu}_cbdata_a_dec_fifo_full);
wire qppu_${qppu}_cbdata_a_dec_fifo_pop = qppu2ppu_${qppu}_req_umma_a_rd_done & (!qppu_${qppu}_cbdata_a_dec_fifo_empty);
wire [",2-1,":0] qppu_${qppu}_cbdata_a_dec_send_req_id = qppu_${qppu}_a_read_ls_ack_req_id[1:0];
wire [",2-1,":0] qppu_${qppu}_cbdata_a_dec_ack_req_id;


AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(5))
qppu_${qppu}_cbdata_a_dec_fifo (.clk(clk),.reset_(reset_),
            .push    (qppu_${qppu}_cbdata_a_dec_fifo_push),
            .inData  (qppu_${qppu}_cbdata_a_dec_send_req_id),
            .pop     (qppu_${qppu}_cbdata_a_dec_fifo_pop),
            .outData (qppu_${qppu}_cbdata_a_dec_ack_req_id),
            .full    (qppu_${qppu}_cbdata_a_dec_fifo_full),
            .empty   (qppu_${qppu}_cbdata_a_dec_fifo_empty),
            .halfFull(),
            .idle    ());


qppu_${qppu}_a_rd_done_ack_check : assert property( @(posedge clk) disable iff (!reset_) (qppu2ppu_${qppu}_req_umma_a_rd_done |-> 
                                                                                           (((!qppu_${qppu}_a_read_mb_req_fifo_empty) & (qppu_${qppu}_a_read_ext_req_id == qppu_${qppu}_a_read_mb_ack_req_id)) | 
                                                                                            ((!qppu_${qppu}_cbdata_a_dec_fifo_empty) & (qppu_${qppu}_a_read_ext_req_id == qppu_${qppu}_cbdata_a_dec_ack_req_id)))));


wire [",2-1,":0] qppu_${qppu}_meta_read_ext_req_id = qppu2ppu_${qppu}_req_umma_meta_rd_done_entry_id;
wire [",2-1,":0] qppu_${qppu}_meta_read_mb_send_req_id = ppu2qppu_${qppu}_req_umma_meta_pkt.entry_id;
wire [",2-1,":0] qppu_${qppu}_meta_read_mb_ack_req_id;
wire qppu_${qppu}_meta_read_mb_req_fifo_full,qppu_${qppu}_meta_read_mb_req_fifo_empty;

AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(5))
qppu_${qppu}_meta_read_mb_req_fifo (.clk(clk),.reset_(reset_),
            .push    (ppu2qppu_${qppu}_req_umma_meta_valid & (!qppu_${qppu}_meta_read_mb_req_fifo_full)),
            .inData  (qppu_${qppu}_meta_read_mb_send_req_id),
            .pop     (qppu2ppu_${qppu}_req_umma_meta_rd_done & (!qppu_${qppu}_meta_read_mb_req_fifo_empty)),
            .outData (qppu_${qppu}_meta_read_mb_ack_req_id),
            .full    (qppu_${qppu}_meta_read_mb_req_fifo_full),
            .empty   (qppu_${qppu}_meta_read_mb_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire [",2-1,":0] qppu_${qppu}_sfa_read_mb_ack_req_id;
qppu_${qppu}_meta_rd_done_ack_check : assert property( @(posedge clk) disable iff (!reset_) (qppu2ppu_${qppu}_req_umma_meta_rd_done |-> 
                                                                                           (((!qppu_${qppu}_meta_read_mb_req_fifo_empty) & (qppu_${qppu}_meta_read_ext_req_id == qppu_${qppu}_meta_read_mb_ack_req_id)))));

wire [",2-1,":0] qppu_${qppu}_sfa_read_ext_req_id = qppu2ppu_${qppu}_req_umma_sfa_rd_done_entry_id;
wire [",2-1,":0] qppu_${qppu}_sfa_read_mb_send_req_id = ppu2qppu_${qppu}_req_umma_sfa_pkt.entry_id;
wire qppu_${qppu}_sfa_read_mb_req_fifo_full,qppu_${qppu}_sfa_read_mb_req_fifo_empty;

AQ_fifo_flopped #(.DWIDTH(2),.DEPTH(5))
qppu_${qppu}_sfa_read_mb_req_fifo (.clk(clk),.reset_(reset_),
            .push    (ppu2qppu_${qppu}_req_umma_sfa_valid & (!qppu_${qppu}_sfa_read_mb_req_fifo_full)),
            .inData  (qppu_${qppu}_sfa_read_mb_send_req_id),
            .pop     (qppu2ppu_${qppu}_req_umma_sfa_rd_done & (!qppu_${qppu}_sfa_read_mb_req_fifo_empty)),
            .outData (qppu_${qppu}_sfa_read_mb_ack_req_id),
            .full    (qppu_${qppu}_sfa_read_mb_req_fifo_full),
            .empty   (qppu_${qppu}_sfa_read_mb_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire [",3+2-1,":0] qppu_${qppu}_sfb_read_mb_ack_req_id;
qppu_${qppu}_sfa_rd_done_ack_check : assert property( @(posedge clk) disable iff (!reset_) (qppu2ppu_${qppu}_req_umma_sfa_rd_done |-> 
                                                                                           (((!qppu_${qppu}_sfa_read_mb_req_fifo_empty) & (qppu_${qppu}_sfa_read_ext_req_id == qppu_${qppu}_sfa_read_mb_ack_req_id)))));

wire [",3+2-1,":0] qppu_${qppu}_sfb_read_ext_req_id = {qppu2ppu_${qppu}_req_umma_sfb_rd_done_set_id,qppu2ppu_${qppu}_req_umma_sfb_rd_done_entry_id};
wire [",3+2-1,":0] qppu_${qppu}_sfb_read_mb_send_req_id = {ppu2qppu_${qppu}_req_umma_sfb_pkt.set_id,ppu2qppu_${qppu}_req_umma_sfb_pkt.entry_id};
wire qppu_${qppu}_sfb_read_mb_req_fifo_full,qppu_${qppu}_sfb_read_mb_req_fifo_empty;

AQ_fifo_flopped #(.DWIDTH(3+2),.DEPTH(8))
qppu_${qppu}_sfb_read_mb_req_fifo (.clk(clk),.reset_(reset_),
            .push    (ppu2qppu_${qppu}_req_umma_sfb_valid & (!qppu_${qppu}_sfb_read_mb_req_fifo_full)),
            .inData  (qppu_${qppu}_sfb_read_mb_send_req_id),
            .pop     (qppu2ppu_${qppu}_req_umma_sfb_rd_done & (!qppu_${qppu}_sfb_read_mb_req_fifo_empty)),
            .outData (qppu_${qppu}_sfb_read_mb_ack_req_id),
            .full    (qppu_${qppu}_sfb_read_mb_req_fifo_full),
            .empty   (qppu_${qppu}_sfb_read_mb_req_fifo_empty),
            .halfFull(),
            .idle    ());

qppu_${qppu}_sfb_rd_done_ack_check : assert property( @(posedge clk) disable iff (!reset_) (qppu2ppu_${qppu}_req_umma_sfb_rd_done |-> 
                                                                                           (((!qppu_${qppu}_sfb_read_mb_req_fifo_empty) & (qppu_${qppu}_sfb_read_ext_req_id == qppu_${qppu}_sfb_read_mb_ack_req_id)))));

";
}

print "
cbdata_a_set_0_dec_ack_check : assert property( @(posedge clk) disable iff (!reset_) ((cbdata2ppu_mma_a_rd_done & (!cbdata2ppu_mma_a_rd_pkt.set_id)) |-> ((!qppu_0_a_read_ls_req_fifo_empty) & (!qppu_1_a_read_ls_req_fifo_empty) & (!qppu_2_a_read_ls_req_fifo_empty) & (!qppu_3_a_read_ls_req_fifo_empty))));
cbdata_a_set_1_dec_ack_check : assert property( @(posedge clk) disable iff (!reset_) ((cbdata2ppu_mma_a_rd_done & cbdata2ppu_mma_a_rd_pkt.set_id) |-> ((!qppu_0_a_read_ls_req_fifo_empty) & (!qppu_1_a_read_ls_req_fifo_empty) & (!qppu_2_a_read_ls_req_fifo_empty) & (!qppu_3_a_read_ls_req_fifo_empty))));
";

print "
umma_s_4x1_inst_simple : cover property( @(posedge clk) disable iff (!reset_) (cbdata2ppu_mma_instr_valid) ##[1:\$] 
                                                                              (ppu2qppu_3_req_uop_valid & ppu2qppu_3_req_uop_pkt.is_last));

`endif
";



print "
endmodule
";

print Standard_Footer();
