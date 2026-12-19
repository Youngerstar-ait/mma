


use strict vars;
use v_gen;
use flops;
use global_settings;
use chip_top_config;
use chip_config;
use port_gen;
use ppu_mma_ctrl_settings;
use ppu_top_settings;

print Standard_Header();

my $module_name="gc_ppu_mma_instr_issue_ctrl";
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

print"
input                               clk;
input                               reset_;
input                               testMode;
input                               ppu_id;
input                               pmReg_DisableModuleClockGating_instr_issue;

";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_INST");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "DPPUMMA_INST");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_CHKDEP");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_CHKDEP_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBCTRL");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBCTRL_DEBUG");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_UMMA_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_INST_DONE");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "DPPUMMA_TCMBAR");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "DPPUMMA_DONE");

print "
//from ppu umma src read ctrl
input [",$uwf_class_number_m1,":0]                   one_wg_umma_waiting_fifo_full;
input [",$uwf_class_number_m1,":0]                   two_wg_umma_waiting_fifo_full;

input                               ldlstmb_read_ctrl_done;

//from uop issue ctrl
input                               umma_instr_entry_0_clear;
input                               umma_instr_entry_1_clear;
input                               umma_instr_entry_2_clear;

input                               umma_instr_entry_full;
input                               umma_instr_set_ctrl_fifo_ready;
input                               one_wg_umma_uop_issue_info_fifo_full;
input                               two_wg_umma_uop_issue_info_fifo_full;

//from read ctrl
input                               ppu2qppu_req_umma_mbshift_ready;
input                               one_wg_umma_inst_a_rd_mb_done;
input                               two_wg_umma_inst_a_rd_mb_done;
input                               one_wg_umma_inst_meta_rd_mb_done;
input                               two_wg_umma_inst_meta_rd_mb_done;
input                               one_wg_umma_inst_sfa_rd_mb_done;
input                               two_wg_umma_inst_sfa_rd_mb_done;
input                               one_wg_umma_inst_sfb_rd_mb_done;
input                               two_wg_umma_inst_sfb_rd_mb_done;
input                               umma_instr_a_reuse_hit;

output                              tembar_arbiter_valid;
output [$bwg_id_bit_width-1:0]                              tembar_arbiter_local_bwg_id;
input                               tembar_ls_vbase_valid;
input [$ls_vbase_bit_width-1:0]                               tembar_ls_vbase;

//instruction arbiter output
output logic                                umma_instr_valid;
output dppu_mma2ppu_mma_instr_info_t        umma_instr_bundle;
output dppu_mma2ppu_mma_instr_common_info_t umma_instr_common_info;
output logic                                mbshift_instr_valid;
output dppu_mma2ppu_mma_instr_info_t        mbshift_instr_bundle;
output dppu_mma2ppu_mma_instr_common_info_t mbshift_instr_common_info;
output logic                                ldlstmb_instr_valid;
output dppu_mma2ppu_mma_instr_info_t        ldlstmb_instr_bundle;
output dppu_mma2ppu_mma_instr_common_info_t ldlstmb_instr_common_info;

output                              ldlstmb_instr_depchk_valid;
output [$opcode_bit_width-1:0]                        ldlstmb_instr_depchk_opcode;
output                              ldlstmb_instr_depchk_wg_cnt;
output [$group_id_bit_width-1:0]                        ldlstmb_instr_depchk_group_id;

output [4:0]                        umma_inflight_cnt;//inst fifo has how many umma inst
output                              instr_issue_ctrl_idle;

//debug register
output                              one_wg_instr_valid;
output                              one_wg_all_can_pop;
output                              two_wg_instr_valid;
output                              two_wg_all_can_pop;
output                              one_wg_ldlstmb_can_pop;
output                              two_wg_ldlstmb_can_pop;
output [1:0]                        umma_inst_entry_cnt;
output                              mbshift_war_chk_pass;
output                              mbshift_raw_chk_pass;

output                              one_wg_all_fifo_full;
output                              one_wg_all_fifo_empty;
output                              two_wg_all_fifo_full;
output                              two_wg_all_fifo_empty;
output                              one_wg_ldlstmb_fifo_full;
output                              one_wg_ldlstmb_fifo_empty;
output                              two_wg_ldlstmb_fifo_full;
output                              two_wg_ldlstmb_fifo_empty;
output                              one_wg_ldlstmb_chkdep_fifo_ready;
output                              two_wg_ldlstmb_chkdep_fifo_ready;
output                              ldlstmb_issue_cnt_is_zero;

output [$opcode_bit_width-1:0]                        one_wg_all_instr_opcode;
output [$instr_age_bit_width-1:0]                        one_wg_all_instr_age;
output [$opcode_bit_width-1:0]                        two_wg_all_instr_opcode;
output [$instr_age_bit_width-1:0]                        two_wg_all_instr_age;

output [$ldlstmb_shape_bit_width-1:0]                        one_wg_all_instr_ldlstmb_shape;
output [$ldlstmb_shape_bit_width-1:0]                        two_wg_all_instr_ldlstmb_shape;

output [$ldlstmb_shape_bit_width-1:0]                        one_wg_ldlstmb_instr_shape;
output [$opcode_bit_width-1:0]                        one_wg_ldlstmb_instr_opcode;
output [$instr_age_bit_width-1:0]                        one_wg_ldlstmb_instr_age;

output [$ldlstmb_shape_bit_width-1:0]                        two_wg_ldlstmb_instr_shape;
output [$opcode_bit_width-1:0]                        two_wg_ldlstmb_instr_opcode;
output [$instr_age_bit_width-1:0]                        two_wg_ldlstmb_instr_age;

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
localparam  MBSHIFT = 10'd145;
localparam  UMMA    = 10'd144;
localparam  LDLSTMB = 10'd141;
localparam  TCMBAR  = 10'd146;
";

print "
/*AUTOWIRE*/
wire clk_gated;
wire [",$uwf_class_number_m1,":0] one_wg_tcmbar_waiting_fifo_full;
";

print "
wire one_wg_all_fifo_full;
wire two_wg_all_fifo_full;
wire one_wg_ldlstmb_fifo_full;
wire two_wg_ldlstmb_fifo_full;

wire one_wg_ldlstmb_chkdep_fifo_ready;
wire two_wg_ldlstmb_chkdep_fifo_ready;
";

print "
//1WG/2WG inst FIFO
wire one_wg_instr_valid;
cbdata2ppu_mma_instr_common_info_t one_wg_instr_common_info;
cbdata2ppu_mma_instr_info_t one_wg_instr_bundle;
wire one_wg_instr_local_ready = (!one_wg_all_fifo_full) & (!one_wg_ldlstmb_fifo_full);
wire one_wg_instr_credit_fifo_idle;

/*gc_credit_rx_ifc AUTO_TEMPLATE(
    //out
    .local_valid      (one_wg_instr_valid),
    .local_data       ({one_wg_instr_common_info,one_wg_instr_bundle}),
    .taken_remote     (cbdata2ppu_mma_instr_taken),
    .idle             (one_wg_instr_credit_fifo_idle),
    //in
    .remote_valid     (cbdata2ppu_mma_instr_valid),//cb2ppu is always 1WG inst
    .remote_data      ({cbdata2ppu_mma_instr_common_info_pkt,cbdata2ppu_mma_instr_info_pkt}),
    .local_ready      (one_wg_instr_local_ready),
    .inputValid       (),
    .BlockInterfaces  (1'b0),
    .reset_           (reset_),
);
*/
gc_credit_rx_ifc #(
    .DATAWIDTH      (\$bits\(cbdata2ppu_mma_instr_common_info_t)+\$bits\(cbdata2ppu_mma_instr_info_t)),
    .NUM_CREDITS    (CBDATA2PPU_MMA_REQ_CREDIT_NUM))//consider the pipeline between tx and rx
one_wg_instr_credit_fifo
  (/*AUTOINST*/);

wire two_wg_instr_valid;
dppu_mma2ppu_mma_instr_common_info_t two_wg_instr_common_info;
dppu_mma2ppu_mma_instr_info_t two_wg_instr_bundle;
wire two_wg_instr_local_ready = (!two_wg_all_fifo_full) & (!two_wg_ldlstmb_fifo_full);
wire two_wg_instr_credit_fifo_idle;

/*gc_credit_rx_ifc AUTO_TEMPLATE(
    //out
    .local_valid      (two_wg_instr_valid),
    .local_data       ({two_wg_instr_common_info,two_wg_instr_bundle}),
    .taken_remote     (dppu_mma2ppu_mma_instr_taken),
    .idle             (two_wg_instr_credit_fifo_idle),
    //in
    .remote_valid     (dppu_mma2ppu_mma_instr_valid),//dppu2ppu is always 2WG inst
    .remote_data      ({dppu_mma2ppu_mma_instr_common_info_pkt,dppu_mma2ppu_mma_instr_info_pkt}),
    .local_ready      (two_wg_instr_local_ready),
    .inputValid       (),
    .BlockInterfaces  (1'b0),
    .reset_           (reset_),
);
*/
gc_credit_rx_ifc #(
    .DATAWIDTH      (\$bits\(dppu_mma2ppu_mma_instr_common_info_t) + \$bits\(dppu_mma2ppu_mma_instr_info_t)),
    .NUM_CREDITS    (DPPU2PPU_MMA_REQ_CREDIT_NUM))
two_wg_instr_credit_fifo
  (/*AUTOINST*/);

";

print "
wire dppu_mma2ppu_mma_tembar_arv_credit_fifo_idle;
wire dppu_mma2ppu_mma_tembar_arv_local_valid;
dppu_mma2ppu_mma_tcmbar_info_t dppu_mma2ppu_mma_tembar_arv_local_info;
/*gc_credit_rx_ifc AUTO_TEMPLATE(
    //out
    .local_valid      (dppu_mma2ppu_mma_tembar_arv_local_valid),
    .local_data       (dppu_mma2ppu_mma_tembar_arv_local_info),
    .taken_remote     (dppu_mma2ppu_mma_tcmbar_arv_taken),
    .idle             (dppu_mma2ppu_mma_tembar_arv_credit_fifo_idle),
    //in
    .remote_valid     (dppu_mma2ppu_mma_tcmbar_arv_valid),
    .remote_data      (dppu_mma2ppu_mma_tcmbar_arv_info),
    .local_ready      (dppu_mma2ppu_mma_tembar_arv_credit_local_ready),
    .inputValid       (),
    .BlockInterfaces  (1'b0),
    .reset_           (reset_),
);
*/
gc_credit_rx_ifc #(
    .DATAWIDTH      (\$bits(dppu_mma2ppu_mma_tcmbar_info_t)\),
    .NUM_CREDITS    (DPPU2PPU_MMA_REQ_CREDIT_NUM))
two_wg_tcmbar_instr_credit_fifo (
  /*AUTOINST*/);

";

print "
wire wakeup = one_wg_instr_valid | two_wg_instr_valid | dppu_mma2ppu_mma_tembar_arv_local_valid |
              ldlstmb_read_ctrl_done | one_wg_umma_inst_a_rd_mb_done | two_wg_umma_inst_a_rd_mb_done |
              umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear | 
              qppu2ppu_0_umma_uop_done | qppu2ppu_1_umma_uop_done | qppu2ppu_2_umma_uop_done | qppu2ppu_3_umma_uop_done |
              qppu2ppu_0_mbshift_done | qppu2ppu_1_mbshift_done | qppu2ppu_2_mbshift_done | qppu2ppu_3_mbshift_done |
              qppu2ppu_0_ldlstmb_done | qppu2ppu_1_ldlstmb_done | qppu2ppu_2_ldlstmb_done | qppu2ppu_3_ldlstmb_done ;
wire submodule_active_n = (!instr_issue_ctrl_idle);
gc_clock_gating_fastwakeup u_instr_issue_ctrl_clk_gating(
   // Outputs
   .clk_gated (clk_gated),
   // Inputs
   .clk (clk), 
   .reset_ (reset_), 
   .testMode (testMode), 
   .wakeup (wakeup), 
   .submodule_active_n (submodule_active_n),
   .pmReg_DisableModuleClockGatingThisModule (pmReg_DisableModuleClockGating_instr_issue)
   );
";

print "
//1WG/2WG all inst FIFO
cbdata2ppu_mma_instr_info_t one_wg_all_instr_bundle;
cbdata2ppu_mma_instr_common_info_t one_wg_all_instr_common_info;
wire one_wg_all_instr_push = one_wg_instr_valid & one_wg_instr_local_ready;
wire one_wg_all_instr_pop_temp;
wire one_wg_all_instr_pop;
wire one_wg_all_fifo_empty;

AQ_fifo_flopped #(
    .DWIDTH   (\$bits\(cbdata2ppu_mma_instr_info_t) + \$bits\(cbdata2ppu_mma_instr_common_info_t)),
    .DEPTH    (5))
one_wg_all_instr_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({one_wg_all_instr_common_info,one_wg_all_instr_bundle}),
   .full      (one_wg_all_fifo_full),
   .empty     (one_wg_all_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({one_wg_instr_common_info,one_wg_instr_bundle}),
   .push      (one_wg_all_instr_push),
   .pop       (one_wg_all_instr_pop)
);

dppu_mma2ppu_mma_instr_common_info_t one_wg_all_instr_common_info_adj;
assign one_wg_all_instr_common_info_adj.opcode = one_wg_all_instr_common_info.opcode;
assign one_wg_all_instr_common_info_adj.wg_cnt = one_wg_all_instr_common_info.wg_cnt;
assign one_wg_all_instr_common_info_adj.instr_age = one_wg_all_instr_common_info.instr_age;
assign one_wg_all_instr_common_info_adj.group_number = one_wg_all_instr_common_info.group_number;
assign one_wg_all_instr_common_info_adj.qppu_id = one_wg_all_instr_common_info.qppu_id;
assign one_wg_all_instr_common_info_adj.local_bwg_id = one_wg_all_instr_common_info.local_bwg_id;
assign one_wg_all_instr_common_info_adj.ppu_id = ppu_id;

`ifdef VIVANTE_DV_DEBUG
assign one_wg_all_instr_common_info_adj.PC_plus_one = one_wg_all_instr_common_info.PC_plus_one;
`endif

dppu_mma2ppu_mma_instr_info_t two_wg_all_instr_bundle;
dppu_mma2ppu_mma_instr_common_info_t two_wg_all_instr_common_info;
wire two_wg_all_instr_push = two_wg_instr_valid & two_wg_instr_local_ready;
wire two_wg_all_instr_pop_temp;
wire two_wg_all_instr_pop;
wire two_wg_all_fifo_empty;

AQ_fifo_flopped #(
    .DWIDTH   (\$bits\(dppu_mma2ppu_mma_instr_info_t) + \$bits\(dppu_mma2ppu_mma_instr_common_info_t)),
    .DEPTH    (5))
two_wg_all_instr_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({two_wg_all_instr_common_info,two_wg_all_instr_bundle}),
   .full      (two_wg_all_fifo_full),
   .empty     (two_wg_all_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({two_wg_instr_common_info,two_wg_instr_bundle}),
   .push      (two_wg_all_instr_push),
   .pop       (two_wg_all_instr_pop)
);
";

print "
//debug register cnt
wire one_wg_umma_inflight_cnt_inc = one_wg_all_instr_push & (one_wg_instr_common_info.opcode == UMMA);
wire two_wg_umma_inflight_cnt_inc = two_wg_all_instr_push & (two_wg_instr_common_info.opcode == UMMA);
wire umma_inflight_cnt_dec = umma_instr_valid;

wire [4:0] umma_inflight_cnt_nxt = umma_inflight_cnt + one_wg_umma_inflight_cnt_inc + two_wg_umma_inflight_cnt_inc - umma_inflight_cnt_dec;
wire umma_inflight_cnt_reg_en = umma_inflight_cnt_dec | one_wg_umma_inflight_cnt_inc | two_wg_umma_inflight_cnt_inc;

gc_dren_reg #(5, {5'b0})
umma_inflight_cnt_reg(
    .out (umma_inflight_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inflight_cnt_reg_en),
    .in  (umma_inflight_cnt_nxt)
);
";

print "
//1WG/2WG LDLSTMB inst FIFO
cbdata2ppu_mma_instr_info_t one_wg_ldlstmb_instr_bundle;
cbdata2ppu_mma_instr_common_info_t one_wg_ldlstmb_instr_common_info;
wire one_wg_ldlstmb_instr_push = one_wg_instr_valid & one_wg_instr_local_ready & (one_wg_instr_common_info.opcode == LDLSTMB);
wire one_wg_ldlstmb_instr_pop_temp;
wire one_wg_ldlstmb_instr_pop;
wire one_wg_ldlstmb_fifo_empty;

AQ_fifo_flopped #(
    .DWIDTH   (\$bits\(cbdata2ppu_mma_instr_info_t) + \$bits\(cbdata2ppu_mma_instr_common_info_t)),
    .DEPTH    (5))
one_wg_ldlstmb_instr_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({one_wg_ldlstmb_instr_common_info,one_wg_ldlstmb_instr_bundle}),
   .full      (one_wg_ldlstmb_fifo_full),
   .empty     (one_wg_ldlstmb_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({one_wg_instr_common_info,one_wg_instr_bundle}),
   .push      (one_wg_ldlstmb_instr_push),
   .pop       (one_wg_ldlstmb_instr_pop)
);

dppu_mma2ppu_mma_instr_common_info_t one_wg_ldlstmb_instr_common_info_adj;
assign one_wg_ldlstmb_instr_common_info_adj.opcode = one_wg_ldlstmb_instr_common_info.opcode;
assign one_wg_ldlstmb_instr_common_info_adj.wg_cnt = one_wg_ldlstmb_instr_common_info.wg_cnt;
assign one_wg_ldlstmb_instr_common_info_adj.instr_age = one_wg_ldlstmb_instr_common_info.instr_age;
assign one_wg_ldlstmb_instr_common_info_adj.group_number = one_wg_ldlstmb_instr_common_info.group_number;
assign one_wg_ldlstmb_instr_common_info_adj.qppu_id = one_wg_ldlstmb_instr_common_info.qppu_id;
assign one_wg_ldlstmb_instr_common_info_adj.local_bwg_id = one_wg_ldlstmb_instr_common_info.local_bwg_id;
assign one_wg_ldlstmb_instr_common_info_adj.ppu_id = ppu_id;

`ifdef VIVANTE_DV_DEBUG
assign one_wg_ldlstmb_instr_common_info_adj.PC_plus_one = one_wg_ldlstmb_instr_common_info.PC_plus_one;
`endif

dppu_mma2ppu_mma_instr_info_t two_wg_ldlstmb_instr_bundle;
dppu_mma2ppu_mma_instr_common_info_t two_wg_ldlstmb_instr_common_info;
wire two_wg_ldlstmb_instr_push = two_wg_instr_valid & two_wg_instr_local_ready & (two_wg_instr_common_info.opcode == LDLSTMB);
wire two_wg_ldlstmb_instr_pop_temp;
wire two_wg_ldlstmb_instr_pop;
wire two_wg_ldlstmb_fifo_empty;

AQ_fifo_flopped #(
    .DWIDTH   (\$bits\(dppu_mma2ppu_mma_instr_info_t) + \$bits\(dppu_mma2ppu_mma_instr_common_info_t)),
    .DEPTH    (5))
two_wg_ldlstmb_instr_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({two_wg_ldlstmb_instr_common_info,two_wg_ldlstmb_instr_bundle}),
   .full      (two_wg_ldlstmb_fifo_full),
   .empty     (two_wg_ldlstmb_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({two_wg_instr_common_info,two_wg_instr_bundle}),
   .push      (two_wg_ldlstmb_instr_push),
   .pop       (two_wg_ldlstmb_instr_pop)
);
";

print "
//instruction arbiter
wire [$opcode_bit_width-1:0] one_wg_all_instr_opcode = one_wg_all_instr_common_info.opcode;
wire [$opcode_bit_width-1:0] two_wg_all_instr_opcode = two_wg_all_instr_common_info.opcode;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] one_wg_all_instr_PC_plus_one = one_wg_all_instr_common_info.PC_plus_one;
wire [$pc_width-1:0] two_wg_all_instr_PC_plus_one = two_wg_all_instr_common_info.PC_plus_one;
`endif

wire one_wg_fifo_top_is_umma = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == UMMA);
wire two_wg_fifo_top_is_umma = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == UMMA);

wire one_wg_fifo_top_is_other_ldlstmb = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == LDLSTMB) & (one_wg_all_instr_bundle.g_ldlstmb.shape != ${ldlstmb_shape_bit_width}'b1);
wire two_wg_fifo_top_is_other_ldlstmb = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == LDLSTMB) & (two_wg_all_instr_bundle.g_ldlstmb.shape != ${ldlstmb_shape_bit_width}'b1);

wire one_wg_fifo_top_is_ldlstmb_4x256 = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == LDLSTMB) & (one_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1);
wire two_wg_fifo_top_is_ldlstmb_4x256 = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == LDLSTMB) & (two_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1);

wire one_wg_fifo_top_is_mbshift = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == MBSHIFT);
wire two_wg_fifo_top_is_mbshift = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == MBSHIFT);

wire one_wg_fifo_top_is_tcmbar = (!one_wg_all_fifo_empty) & (one_wg_all_instr_opcode == TCMBAR);
wire two_wg_fifo_top_is_tcmbar = (!two_wg_all_fifo_empty) & (two_wg_all_instr_opcode == TCMBAR);

//per inst pop check
wire umma_inst_entry_cnt_dec = umma_instr_entry_0_clear | umma_instr_entry_1_clear | umma_instr_entry_2_clear;
wire [$entry_id_bit_width-1:0] umma_inst_entry_cnt;
wire [$entry_id_bit_width-1:0] umma_inst_entry_cnt_nxt = umma_inst_entry_cnt + umma_instr_valid - umma_instr_entry_0_clear - umma_instr_entry_1_clear - umma_instr_entry_2_clear;
wire umma_inst_entry_cnt_reg_en = umma_instr_valid | umma_inst_entry_cnt_dec;

gc_dren_reg #($entry_id_bit_width, {${entry_id_bit_width}'b0})
umma_inst_entry_cnt_reg(
    .out (umma_inst_entry_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (umma_inst_entry_cnt_reg_en),
    .in  (umma_inst_entry_cnt_nxt)
);

//read ctrl keeps two parameter slots, so up to two LDLSTMB instructions may be
//in flight. Request emission is still serial inside the read ctrl.
wire [1:0] ldlstmb_issue_cnt;
wire ldlstmb_issue_cnt_inc = one_wg_ldlstmb_instr_pop_temp | two_wg_ldlstmb_instr_pop_temp;
wire ldlstmb_issue_cnt_dec = ldlstmb_read_ctrl_done;
wire [1:0] ldlstmb_issue_cnt_nxt = ldlstmb_issue_cnt + ldlstmb_issue_cnt_inc - ldlstmb_issue_cnt_dec;
wire ldlstmb_issue_cnt_reg_en = ldlstmb_issue_cnt_inc | ldlstmb_issue_cnt_dec;

gc_dren_reg #(2, {2'd0})
ldlstmb_issue_cnt_reg(
    .out (ldlstmb_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ldlstmb_issue_cnt_reg_en), 
    .in  (ldlstmb_issue_cnt_nxt)
);

wire ldlstmb_can_issue_to_read_ctrl = ldlstmb_issue_cnt != 2'd2;

//debug view: the counter is two bits wide now, so only its empty indication fits
//in the debug register
wire ldlstmb_issue_cnt_is_zero = (ldlstmb_issue_cnt == 2'd0);

wire one_wg_all_umma_ready;
wire one_wg_all_ldlstmb_4x256_ready;
wire one_wg_all_other_ldlstmb_ready;
wire one_wg_all_mbshift_ready;
wire one_wg_all_tcmbar_ready;

wire two_wg_all_umma_ready;
wire two_wg_all_ldlstmb_4x256_ready;
wire two_wg_all_other_ldlstmb_ready;
wire two_wg_all_mbshift_ready;

wire one_wg_mbshift_war_chk_pass;
wire two_wg_mbshift_war_chk_pass;
assign mbshift_war_chk_pass = one_wg_mbshift_war_chk_pass & two_wg_mbshift_war_chk_pass;
wire one_wg_mbshift_raw_chk_pass;
wire two_wg_mbshift_raw_chk_pass;
assign mbshift_raw_chk_pass = one_wg_mbshift_raw_chk_pass & two_wg_mbshift_raw_chk_pass;

wire all_arbiter_issue_cnt;
wire all_arbiter_issue_cnt_nxt = all_arbiter_issue_cnt + 1'b1;
wire all_arbiter_issue_cnt_reg_en = one_wg_all_instr_pop_temp | one_wg_all_instr_pop | two_wg_all_instr_pop_temp | two_wg_all_instr_pop;

gc_dren_reg #(1, {1'b0})
all_arbiter_issue_cnt_reg(
    .out (all_arbiter_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (all_arbiter_issue_cnt_reg_en),
    .in  (all_arbiter_issue_cnt_nxt)
);

wire one_wg_all_can_pop = (!one_wg_all_fifo_empty) & (all_arbiter_issue_cnt == 1'b0) &
                          (one_wg_fifo_top_is_umma ? one_wg_all_umma_ready:
                           one_wg_fifo_top_is_ldlstmb_4x256 ? one_wg_all_ldlstmb_4x256_ready://a full waiting fifo of the top instruction's class blocks this pop
                           one_wg_fifo_top_is_other_ldlstmb ? one_wg_all_other_ldlstmb_ready:
                           one_wg_fifo_top_is_mbshift ? one_wg_all_mbshift_ready : (one_wg_fifo_top_is_tcmbar & one_wg_all_tcmbar_ready));

wire two_wg_all_can_pop = (!two_wg_all_fifo_empty) & (all_arbiter_issue_cnt == 1'b0) &
                          (two_wg_fifo_top_is_umma ? two_wg_all_umma_ready:
                           two_wg_fifo_top_is_ldlstmb_4x256 ? two_wg_all_ldlstmb_4x256_ready: //a full waiting fifo of the top instruction's class blocks this pop
                           two_wg_fifo_top_is_other_ldlstmb ? two_wg_all_other_ldlstmb_ready: 
                           two_wg_fifo_top_is_mbshift ? two_wg_all_mbshift_ready : two_wg_fifo_top_is_tcmbar);

wire ldlstmb_arbiter_issue_cnt;//2 cycle issue one ldlstmb inst
wire ldlstmb_arbiter_issue_cnt_nxt = ldlstmb_arbiter_issue_cnt + 1'b1;
wire ldlstmb_arbiter_issue_cnt_reg_en = one_wg_ldlstmb_instr_pop_temp | one_wg_ldlstmb_instr_pop | two_wg_ldlstmb_instr_pop_temp | two_wg_ldlstmb_instr_pop;

gc_dren_reg #(1, {1'b0})
ldlstmb_arbiter_issue_cnt_reg(
    .out (ldlstmb_arbiter_issue_cnt), 
    .clk (clk_gated), .reset_(reset_),
    .en  (ldlstmb_arbiter_issue_cnt_reg_en),
    .in  (ldlstmb_arbiter_issue_cnt_nxt)
);

wire one_wg_ldlstmb_can_pop = (!one_wg_ldlstmb_fifo_empty) & (ldlstmb_arbiter_issue_cnt == 1'b0) & ldlstmb_can_issue_to_read_ctrl;//credit cnt check in read ctrl
wire two_wg_ldlstmb_can_pop = (!two_wg_ldlstmb_fifo_empty) & (ldlstmb_arbiter_issue_cnt == 1'b0) & ldlstmb_can_issue_to_read_ctrl;

wire [$group_number_bit_width-1:0] one_wg_all_instr_group_number = one_wg_all_instr_common_info.group_number;
wire [$qppu_id_bit_width-1:0] one_wg_all_instr_qppu_id = one_wg_all_instr_common_info.qppu_id;
wire [$group_number_bit_width-1:0] two_wg_all_instr_group_number = two_wg_all_instr_common_info.group_number;
wire [$qppu_id_bit_width-1:0] two_wg_all_instr_qppu_id = two_wg_all_instr_common_info.qppu_id;

//class of the inst FIFO top: {qppu_id,group_number[0]}, picks the waiting FIFO full bit
wire [",$uwf_class_id_bit_width-1,":0] one_wg_all_instr_class_id = {one_wg_all_instr_qppu_id,one_wg_all_instr_group_number[0]};
wire [",$uwf_class_id_bit_width-1,":0] two_wg_all_instr_class_id = {two_wg_all_instr_qppu_id,two_wg_all_instr_group_number[0]};

wire [$instr_age_bit_width-1:0] one_wg_all_instr_age = one_wg_all_instr_common_info.instr_age;
wire [$instr_age_bit_width-1:0] two_wg_all_instr_age = two_wg_all_instr_common_info.instr_age;

gc_ppu_mma_instr_arbiter u_all_instr_fifo_arbiter(
    .clk                  (clk_gated),
    .reset_               (reset_),
    .one_wg_instr_valid   (one_wg_all_can_pop),
    .one_wg_instr_opcode  (one_wg_all_instr_opcode),
    .one_wg_instr_age     (one_wg_all_instr_age),
    .two_wg_instr_valid   (two_wg_all_can_pop),
    .two_wg_instr_opcode  (two_wg_all_instr_opcode),
    .two_wg_instr_age     (two_wg_all_instr_age),
    .one_wg_instr_pop     (one_wg_all_instr_pop_temp),
    .two_wg_instr_pop     (two_wg_all_instr_pop_temp)
);

wire [$instr_age_bit_width-1:0] one_wg_ldlstmb_instr_age;
wire [$instr_age_bit_width-1:0] two_wg_ldlstmb_instr_age;

assign one_wg_ldlstmb_instr_age = one_wg_ldlstmb_instr_common_info.instr_age;
assign two_wg_ldlstmb_instr_age = two_wg_ldlstmb_instr_common_info.instr_age;

gc_ppu_mma_instr_arbiter u_ldlstmb_instr_fifo_arbiter(
    .clk                  (clk_gated),
    .reset_               (reset_),
    .one_wg_instr_valid   (one_wg_ldlstmb_can_pop),
    .one_wg_instr_opcode  (LDLSTMB),
    .one_wg_instr_age     (one_wg_ldlstmb_instr_age),
    .two_wg_instr_valid   (two_wg_ldlstmb_can_pop),
    .two_wg_instr_opcode  (LDLSTMB),
    .two_wg_instr_age     (two_wg_ldlstmb_instr_age),
    .one_wg_instr_pop     (one_wg_ldlstmb_instr_pop_temp),
    .two_wg_instr_pop     (two_wg_ldlstmb_instr_pop_temp)
);
";

foreach my $client (qw(all ldlstmb)) {
print "
gc_dren_reg #(1, {1'b0})
one_wg_${client}_instr_pop_reg(
    .out (one_wg_${client}_instr_pop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{one_wg_${client}_instr_pop_temp,one_wg_${client}_instr_pop}),
    .in  (one_wg_${client}_instr_pop_temp)
);

gc_dren_reg #(1, {1'b0})
two_wg_${client}_instr_pop_reg(
    .out (two_wg_${client}_instr_pop), 
    .clk (clk_gated), .reset_(reset_),
    .en  (|{two_wg_${client}_instr_pop_temp,two_wg_${client}_instr_pop}),
    .in  (two_wg_${client}_instr_pop_temp)
);
";
}

print "
//umma ready
wire one_wg_umma_matrix_a_rd_valid_vector_full;
wire two_wg_umma_matrix_a_rd_valid_vector_full;
wire one_wg_umma_matrix_meta_rd_valid_vector_full;
wire two_wg_umma_matrix_meta_rd_valid_vector_full;
wire one_wg_umma_matrix_sfa_rd_valid_vector_full;
wire two_wg_umma_matrix_sfa_rd_valid_vector_full;
wire one_wg_umma_matrix_sfb_rd_valid_vector_full;
wire two_wg_umma_matrix_sfb_rd_valid_vector_full;
wire one_wg_umma_matrix_d_wr_valid_vector_full;
wire two_wg_umma_matrix_d_wr_valid_vector_full;
//waiting fifo ready comes from the class of the instruction at the top of the inst FIFO
wire one_wg_umma_waiting_fifo_ready = ~one_wg_umma_waiting_fifo_full[one_wg_all_instr_class_id];
wire two_wg_umma_waiting_fifo_ready = ~two_wg_umma_waiting_fifo_full[two_wg_all_instr_class_id];

//the tcmbar waiting fifo is also per class, so the same top-of-fifo class selects
//which full bit throttles the pop
wire one_wg_tcmbar_waiting_fifo_ready = ~one_wg_tcmbar_waiting_fifo_full[one_wg_all_instr_class_id];

wire one_wg_umma_mbshift_dep_vector_ready = (!one_wg_umma_matrix_a_rd_valid_vector_full) & 
                                            (!one_wg_umma_matrix_meta_rd_valid_vector_full) & 
                                            (!one_wg_umma_matrix_sfa_rd_valid_vector_full) & 
                                            (!one_wg_umma_matrix_sfb_rd_valid_vector_full) & 
                                            (!one_wg_umma_matrix_d_wr_valid_vector_full);

wire two_wg_umma_mbshift_dep_vector_ready = (!two_wg_umma_matrix_a_rd_valid_vector_full) & 
                                            (!two_wg_umma_matrix_meta_rd_valid_vector_full) & 
                                            (!two_wg_umma_matrix_sfa_rd_valid_vector_full) & 
                                            (!two_wg_umma_matrix_sfb_rd_valid_vector_full) & 
                                            (!two_wg_umma_matrix_d_wr_valid_vector_full);

wire one_wg_all_umma_instr_pop = (one_wg_all_instr_pop & (one_wg_all_instr_common_info.opcode == UMMA));
assign one_wg_all_umma_ready = (!umma_instr_entry_full) & 
                                umma_instr_set_ctrl_fifo_ready & 
                               (!one_wg_umma_uop_issue_info_fifo_full) & 
                                one_wg_umma_waiting_fifo_ready & 
                                one_wg_umma_mbshift_dep_vector_ready & 
                                one_wg_tcmbar_waiting_fifo_ready;

wire two_wg_all_umma_instr_pop = (two_wg_all_instr_pop & (two_wg_all_instr_common_info.opcode == UMMA));
assign two_wg_all_umma_ready = (!umma_instr_entry_full) & 
                                umma_instr_set_ctrl_fifo_ready & 
                               (!two_wg_umma_uop_issue_info_fifo_full) & 
                                two_wg_umma_waiting_fifo_ready & 
                                two_wg_umma_mbshift_dep_vector_ready;

//mbshift ready
wire one_wg_all_mbshift_instr_pop = (one_wg_all_instr_pop & (one_wg_all_instr_common_info.opcode == MBSHIFT));
assign one_wg_all_mbshift_ready = one_wg_mbshift_war_chk_pass & 
                                  one_wg_mbshift_raw_chk_pass & 
                                  ppu2qppu_req_umma_mbshift_ready & 
                                  one_wg_ldlstmb_chkdep_fifo_ready & 
                                  one_wg_umma_waiting_fifo_ready & 
                                  one_wg_tcmbar_waiting_fifo_ready;

wire two_wg_all_mbshift_instr_pop = (two_wg_all_instr_pop & (two_wg_all_instr_common_info.opcode == MBSHIFT));
assign two_wg_all_mbshift_ready = two_wg_mbshift_war_chk_pass & 
                                  two_wg_mbshift_raw_chk_pass & 
                                  ppu2qppu_req_umma_mbshift_ready & 
                                  two_wg_ldlstmb_chkdep_fifo_ready & 
                                  two_wg_umma_waiting_fifo_ready;

//ldlstmb_4x256 ready
wire one_wg_all_ldlstmb_4x256_instr_pop = (one_wg_all_instr_pop & (one_wg_all_instr_common_info.opcode == LDLSTMB) & (one_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1));
assign one_wg_all_ldlstmb_4x256_ready = one_wg_ldlstmb_chkdep_fifo_ready & 
                                        one_wg_umma_waiting_fifo_ready & 
                                        one_wg_tcmbar_waiting_fifo_ready;

wire two_wg_all_ldlstmb_4x256_instr_pop = (two_wg_all_instr_pop & (two_wg_all_instr_common_info.opcode == LDLSTMB) & (two_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1));
assign two_wg_all_ldlstmb_4x256_ready = two_wg_ldlstmb_chkdep_fifo_ready & 
                                        two_wg_umma_waiting_fifo_ready;

//other ldlstmb ready
wire one_wg_all_other_ldlstmb_instr_pop = (one_wg_all_instr_pop & (one_wg_all_instr_common_info.opcode == LDLSTMB) & (one_wg_all_instr_bundle.g_ldlstmb.shape != ${ldlstmb_shape_bit_width}'b1));
assign one_wg_all_other_ldlstmb_ready = one_wg_umma_waiting_fifo_ready & 
                                        one_wg_tcmbar_waiting_fifo_ready;

wire two_wg_all_other_ldlstmb_instr_pop = (two_wg_all_instr_pop & (two_wg_all_instr_common_info.opcode == LDLSTMB) & (two_wg_all_instr_bundle.g_ldlstmb.shape != ${ldlstmb_shape_bit_width}'b1));
assign two_wg_all_other_ldlstmb_ready = two_wg_umma_waiting_fifo_ready;

//all ldlstmb ready
wire one_wg_all_ldlstmb_instr_pop = one_wg_all_ldlstmb_4x256_instr_pop | one_wg_all_other_ldlstmb_instr_pop;
wire two_wg_all_ldlstmb_instr_pop = two_wg_all_ldlstmb_4x256_instr_pop | two_wg_all_other_ldlstmb_instr_pop;

//tcmbar fifo ready
assign one_wg_all_tcmbar_ready = one_wg_tcmbar_waiting_fifo_ready;
";


foreach my $wg (qw(one two)) {
print "
wire ${wg}_wg_umma_inst_wr_done;
";
foreach my $qppu (qw(0 1 2 3)) {
if (${wg} eq 'one') {
print "
wire ${wg}_wg_umma_wr_done_cnt_${qppu}_inc = (qppu2ppu_${qppu}_umma_uop_done & (!qppu2ppu_${qppu}_umma_wg_cnt) & qppu2ppu_${qppu}_umma_uop_is_last);";
}else {
print "
wire ${wg}_wg_umma_wr_done_cnt_${qppu}_inc = (qppu2ppu_${qppu}_umma_uop_done & (qppu2ppu_${qppu}_umma_wg_cnt) & qppu2ppu_${qppu}_umma_uop_is_last);";
}
print "
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_umma_wr_done_cnt_${qppu};
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_umma_wr_done_cnt_${qppu}_nxt = ${wg}_wg_umma_wr_done_cnt_${qppu} + ${wg}_wg_umma_wr_done_cnt_${qppu}_inc - ${wg}_wg_umma_inst_wr_done;
wire ${wg}_wg_umma_wr_done_cnt_${qppu}_reg_en = ${wg}_wg_umma_wr_done_cnt_${qppu}_inc | ${wg}_wg_umma_inst_wr_done;
gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
${wg}_wg_umma_wr_done_cnt_${qppu}_reg(
    .out (${wg}_wg_umma_wr_done_cnt_${qppu}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_wr_done_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_umma_wr_done_cnt_${qppu}_nxt)
);
`ifdef ASSERT_ON
${wg}_wg_umma_wr_done_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&${wg}_wg_umma_wr_done_cnt_${qppu}) |-> (!${wg}_wg_umma_wr_done_cnt_${qppu}_inc)));
${wg}_wg_umma_wr_done_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|${wg}_wg_umma_wr_done_cnt_${qppu})) |-> (!${wg}_wg_umma_inst_wr_done)));
`endif
";
}
print "
assign ${wg}_wg_umma_inst_wr_done = (|${wg}_wg_umma_wr_done_cnt_0) & 
                                  (|${wg}_wg_umma_wr_done_cnt_1) & 
                                  (|${wg}_wg_umma_wr_done_cnt_2) & 
                                  (|${wg}_wg_umma_wr_done_cnt_3) ;
";
}

foreach my $wg (qw(one two)){
print "
//umma->mbshift, src A
wire ${wg}_wg_umma_matrix_a_rd_mb_valid = ${wg}_wg_all_umma_instr_pop & ${wg}_wg_all_instr_bundle.g_umma.aloc & (!umma_instr_a_reuse_hit);//only a from mb need check, reuse do not need check
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_a_rd_mb_column = ${wg}_wg_all_instr_bundle.g_umma.a_ls_desc[${mb_column_id_bit_width}-1:0];

wire [3-1:0] ${wg}_wg_umma_matrix_a_rd_valid_vector;
assign ${wg}_wg_umma_matrix_a_rd_valid_vector_full = (${wg}_wg_umma_matrix_a_rd_valid_vector == 3'b111);
wire [3-1:0] ${wg}_wg_umma_matrix_a_rd_valid_vector_nxt = (${wg}_wg_umma_matrix_a_rd_valid_vector == 3'b110) ? (${wg}_wg_umma_matrix_a_rd_mb_valid ? {2'b11,(!${wg}_wg_umma_inst_a_rd_mb_done)} : {1'b1,(!${wg}_wg_umma_inst_a_rd_mb_done),1'b0}) : 
                                                          (${wg}_wg_umma_matrix_a_rd_valid_vector == 3'b100) ? (${wg}_wg_umma_matrix_a_rd_mb_valid ? {1'b1,(!${wg}_wg_umma_inst_a_rd_mb_done),1'b0} : {(!${wg}_wg_umma_inst_a_rd_mb_done),2'b00}) : 
                                                                                                               (${wg}_wg_umma_matrix_a_rd_mb_valid ? {1'b1,${wg}_wg_umma_matrix_a_rd_valid_vector[2:1]} : {${wg}_wg_umma_matrix_a_rd_valid_vector[2:1],(!${wg}_wg_umma_inst_a_rd_mb_done)});

wire ${wg}_wg_umma_matrix_a_rd_valid_vector_reg_en = ${wg}_wg_umma_matrix_a_rd_mb_valid | ${wg}_wg_umma_inst_a_rd_mb_done;

gc_dren_reg #(3,{3'd0})
${wg}_wg_umma_matrix_a_rd_valid_vector_reg(
    .out (${wg}_wg_umma_matrix_a_rd_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_a_rd_valid_vector_reg_en),
    .in  (${wg}_wg_umma_matrix_a_rd_valid_vector_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_a_rd_valid_empty_but_done : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_inst_a_rd_mb_done |-> (${wg}_wg_umma_matrix_a_rd_valid_vector != 3'b000)));
${wg}_wg_a_rd_valid_full_but_new_valid : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_a_rd_mb_valid |-> (${wg}_wg_umma_matrix_a_rd_valid_vector != 3'b111)));
${wg}_wg_a_rd_legal_valid_vector : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_a_rd_valid_vector inside {3'b110, 3'b100, 3'b000, 3'b111}));
`endif

wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_a_rd_vector;
wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_a_rd_vector_nxt = ${wg}_wg_umma_matrix_a_rd_mb_valid ? {${wg}_wg_umma_matrix_a_rd_mb_column,${wg}_wg_umma_matrix_a_rd_vector[3*${mb_column_id_bit_width}-1:1*${mb_column_id_bit_width}]} : ${wg}_wg_umma_matrix_a_rd_vector;
gc_den_reg #(3*${mb_column_id_bit_width})
${wg}_wg_umma_matrix_a_rd_vector_reg(
    .out (${wg}_wg_umma_matrix_a_rd_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_a_rd_mb_valid),
    .in  (${wg}_wg_umma_matrix_a_rd_vector_nxt)
);

//umma->mbshift, Meta
wire ${wg}_wg_umma_matrix_meta_rd_mb_valid = ${wg}_wg_all_umma_instr_pop & ${wg}_wg_all_instr_bundle.g_umma.sp & (!umma_instr_a_reuse_hit);//only sp need check, reuse do not need check
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_meta_rd_mb_column = ${wg}_wg_all_instr_bundle.g_umma.meta_mb_addr[${mb_column_id_bit_width}-1:0];

wire [3-1:0] ${wg}_wg_umma_matrix_meta_rd_valid_vector;
assign ${wg}_wg_umma_matrix_meta_rd_valid_vector_full = (${wg}_wg_umma_matrix_meta_rd_valid_vector == 3'b111);
wire [3-1:0] ${wg}_wg_umma_matrix_meta_rd_valid_vector_nxt = (${wg}_wg_umma_matrix_meta_rd_valid_vector == 3'b110) ? (${wg}_wg_umma_matrix_meta_rd_mb_valid ? {2'b11,(!${wg}_wg_umma_inst_meta_rd_mb_done)} : {1'b1,(!${wg}_wg_umma_inst_meta_rd_mb_done),1'b0}) : 
                                                        (${wg}_wg_umma_matrix_meta_rd_valid_vector == 3'b100) ? (${wg}_wg_umma_matrix_meta_rd_mb_valid ? {1'b1,(!${wg}_wg_umma_inst_meta_rd_mb_done),1'b0} : {(!${wg}_wg_umma_inst_meta_rd_mb_done),2'b00}) : 
                                                                                                             (${wg}_wg_umma_matrix_meta_rd_mb_valid ? {1'b1,${wg}_wg_umma_matrix_meta_rd_valid_vector[2:1]} : {${wg}_wg_umma_matrix_meta_rd_valid_vector[2:1],(!${wg}_wg_umma_inst_meta_rd_mb_done)});

wire ${wg}_wg_umma_matrix_meta_rd_valid_vector_reg_en = ${wg}_wg_umma_matrix_meta_rd_mb_valid | ${wg}_wg_umma_inst_meta_rd_mb_done;

gc_dren_reg #(3,{3'd0})
${wg}_wg_umma_matrix_meta_rd_valid_vector_reg(
    .out (${wg}_wg_umma_matrix_meta_rd_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_meta_rd_valid_vector_reg_en),
    .in  (${wg}_wg_umma_matrix_meta_rd_valid_vector_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_meta_rd_valid_empty_but_done : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_inst_meta_rd_mb_done |-> (${wg}_wg_umma_matrix_meta_rd_valid_vector != 3'b000)));
${wg}_wg_meta_rd_valid_full_but_new_valid : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_meta_rd_mb_valid |-> (${wg}_wg_umma_matrix_meta_rd_valid_vector != 3'b111)));
${wg}_wg_meta_rd_legal_valid_vector : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_meta_rd_valid_vector inside {3'b110, 3'b100, 3'b000, 3'b111}));
`endif

wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_meta_rd_vector;
wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_meta_rd_vector_nxt = ${wg}_wg_umma_matrix_meta_rd_mb_valid ? {${wg}_wg_umma_matrix_meta_rd_mb_column,${wg}_wg_umma_matrix_meta_rd_vector[3*${mb_column_id_bit_width}-1:1*${mb_column_id_bit_width}]} : ${wg}_wg_umma_matrix_meta_rd_vector;
gc_den_reg #(3*${mb_column_id_bit_width})
${wg}_wg_umma_matrix_meta_rd_vector_reg(
    .out (${wg}_wg_umma_matrix_meta_rd_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_meta_rd_mb_valid),
    .in  (${wg}_wg_umma_matrix_meta_rd_vector_nxt)
);

//umma->mbshift, sfa
wire ${wg}_wg_umma_matrix_sfa_rd_mb_valid = ${wg}_wg_all_umma_instr_pop & (|${wg}_wg_all_instr_bundle.g_umma.bs) & (!umma_instr_a_reuse_hit);//only bs!=0 need check, reuse do not need check
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_sfa_rd_mb_column = ${wg}_wg_all_instr_bundle.g_umma.sfa_mb_addr[${mb_column_id_bit_width}-1:0];

wire [3-1:0] ${wg}_wg_umma_matrix_sfa_rd_valid_vector;
assign ${wg}_wg_umma_matrix_sfa_rd_valid_vector_full = (${wg}_wg_umma_matrix_sfa_rd_valid_vector == 3'b111);
wire [3-1:0] ${wg}_wg_umma_matrix_sfa_rd_valid_vector_nxt = (${wg}_wg_umma_matrix_sfa_rd_valid_vector == 3'b110) ? (${wg}_wg_umma_matrix_sfa_rd_mb_valid ? {2'b11,(!${wg}_wg_umma_inst_sfa_rd_mb_done)} : {1'b1,(!${wg}_wg_umma_inst_sfa_rd_mb_done),1'b0}) : 
                                                        (${wg}_wg_umma_matrix_sfa_rd_valid_vector == 3'b100) ? (${wg}_wg_umma_matrix_sfa_rd_mb_valid ? {1'b1,(!${wg}_wg_umma_inst_sfa_rd_mb_done),1'b0} : {(!${wg}_wg_umma_inst_sfa_rd_mb_done),2'b00}) : 
                                                                                                             (${wg}_wg_umma_matrix_sfa_rd_mb_valid ? {1'b1,${wg}_wg_umma_matrix_sfa_rd_valid_vector[2:1]} : {${wg}_wg_umma_matrix_sfa_rd_valid_vector[2:1],(!${wg}_wg_umma_inst_sfa_rd_mb_done)});

wire ${wg}_wg_umma_matrix_sfa_rd_valid_vector_reg_en = ${wg}_wg_umma_matrix_sfa_rd_mb_valid | ${wg}_wg_umma_inst_sfa_rd_mb_done;

gc_dren_reg #(3,{3'd0})
${wg}_wg_umma_matrix_sfa_rd_valid_vector_reg(
    .out (${wg}_wg_umma_matrix_sfa_rd_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_sfa_rd_valid_vector_reg_en),
    .in  (${wg}_wg_umma_matrix_sfa_rd_valid_vector_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_sfa_rd_valid_empty_but_done : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_inst_sfa_rd_mb_done |-> (${wg}_wg_umma_matrix_sfa_rd_valid_vector != 3'b000)));
${wg}_wg_sfa_rd_valid_full_but_new_valid : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_sfa_rd_mb_valid |-> (${wg}_wg_umma_matrix_sfa_rd_valid_vector != 3'b111)));
${wg}_wg_sfa_rd_legal_valid_vector : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_sfa_rd_valid_vector inside {3'b110, 3'b100, 3'b000, 3'b111}));
`endif

wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_sfa_rd_vector;
wire [3*${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_sfa_rd_vector_nxt = ${wg}_wg_umma_matrix_sfa_rd_mb_valid ? {${wg}_wg_umma_matrix_sfa_rd_mb_column,${wg}_wg_umma_matrix_sfa_rd_vector[3*${mb_column_id_bit_width}-1:1*${mb_column_id_bit_width}]} : ${wg}_wg_umma_matrix_sfa_rd_vector;
gc_den_reg #(3*${mb_column_id_bit_width})
${wg}_wg_umma_matrix_sfa_rd_vector_reg(
    .out (${wg}_wg_umma_matrix_sfa_rd_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_sfa_rd_mb_valid),
    .in  (${wg}_wg_umma_matrix_sfa_rd_vector_nxt)
);

//umma->mbshift, sfb
wire ${wg}_wg_umma_matrix_sfb_rd_mb_valid = ${wg}_wg_all_umma_instr_pop & (|${wg}_wg_all_instr_bundle.g_umma.bs);//only bs!=0 need check, reuse do not need check
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_sfb_rd_mb_column = ${wg}_wg_all_instr_bundle.g_umma.sfb_mb_addr[${mb_column_id_bit_width}-1:0];
";
if (${wg} eq 'one'){
   print "
wire [$n_size_bit_width-1:0] ${wg}_wg_umma_matrix_sfb_rd_mb_n_size_adj = ${wg}_wg_all_instr_bundle.g_umma.n_size;//1wg Local use total";
}else{
   print "
wire ${wg}_wg_umma_matrix_sfb_is_d_2x2 = (${wg}_wg_all_instr_common_info.wg_cnt & (!${wg}_wg_all_instr_bundle.g_umma.sp) & (${wg}_wg_all_instr_bundle.g_umma.m_size == 4'h4) & (!${wg}_wg_all_instr_bundle.g_umma.ws));
wire [$n_size_bit_width-1:0] ${wg}_wg_umma_matrix_sfb_rd_mb_n_size_adj = ${wg}_wg_umma_matrix_sfb_is_d_2x2 ? (${wg}_wg_all_instr_bundle.g_umma.n_size >> 1) : ${wg}_wg_all_instr_bundle.g_umma.n_size;//2wg D_2x2 Local and Remote use half part";
}
print "
wire [2:0] ${wg}_wg_umma_matrix_sfb_rd_mb_size_m1 = (|${wg}_wg_umma_matrix_sfb_rd_mb_n_size_adj[1:0]) ? (${wg}_wg_umma_matrix_sfb_rd_mb_n_size_adj>>2) : ((${wg}_wg_umma_matrix_sfb_rd_mb_n_size_adj>>2)-1'b1);//at most 8 column

wire [3-1:0] ${wg}_wg_umma_matrix_sfb_rd_valid_vector;
assign ${wg}_wg_umma_matrix_sfb_rd_valid_vector_full = (${wg}_wg_umma_matrix_sfb_rd_valid_vector == 3'b111);
wire [3-1:0] ${wg}_wg_umma_matrix_sfb_rd_valid_vector_nxt = (${wg}_wg_umma_matrix_sfb_rd_valid_vector == 3'b110) ? (${wg}_wg_umma_matrix_sfb_rd_mb_valid ? {2'b11,(!${wg}_wg_umma_inst_sfb_rd_mb_done)} : {1'b1,(!${wg}_wg_umma_inst_sfb_rd_mb_done),1'b0}) : 
                                                        (${wg}_wg_umma_matrix_sfb_rd_valid_vector == 3'b100) ? (${wg}_wg_umma_matrix_sfb_rd_mb_valid ? {1'b1,(!${wg}_wg_umma_inst_sfb_rd_mb_done),1'b0} : {(!${wg}_wg_umma_inst_sfb_rd_mb_done),2'b00}) : 
                                                                                                             (${wg}_wg_umma_matrix_sfb_rd_mb_valid ? {1'b1,${wg}_wg_umma_matrix_sfb_rd_valid_vector[2:1]} : {${wg}_wg_umma_matrix_sfb_rd_valid_vector[2:1],(!${wg}_wg_umma_inst_sfb_rd_mb_done)});

wire ${wg}_wg_umma_matrix_sfb_rd_valid_vector_reg_en = ${wg}_wg_umma_matrix_sfb_rd_mb_valid | ${wg}_wg_umma_inst_sfb_rd_mb_done;

gc_dren_reg #(3,{3'd0})
${wg}_wg_umma_matrix_sfb_rd_valid_vector_reg(
    .out (${wg}_wg_umma_matrix_sfb_rd_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_sfb_rd_valid_vector_reg_en),
    .in  (${wg}_wg_umma_matrix_sfb_rd_valid_vector_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_sfb_rd_valid_empty_but_done : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_inst_sfb_rd_mb_done |-> (${wg}_wg_umma_matrix_sfb_rd_valid_vector != 3'b000)));
${wg}_wg_sfb_rd_valid_full_but_new_valid : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_sfb_rd_mb_valid |-> (${wg}_wg_umma_matrix_sfb_rd_valid_vector != 3'b111)));
${wg}_wg_sfb_rd_legal_valid_vector : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_sfb_rd_valid_vector inside {3'b110, 3'b100, 3'b000, 3'b111}));
`endif

wire [3*",${mb_column_id_bit_width}+3,"-1:0] ${wg}_wg_umma_matrix_sfb_rd_vector;
wire [3*",${mb_column_id_bit_width}+3,"-1:0] ${wg}_wg_umma_matrix_sfb_rd_vector_nxt = ${wg}_wg_umma_matrix_sfb_rd_mb_valid ? {{${wg}_wg_umma_matrix_sfb_rd_mb_size_m1,${wg}_wg_umma_matrix_sfb_rd_mb_column},${wg}_wg_umma_matrix_sfb_rd_vector[3*${mb_column_id_bit_width}-1:1*${mb_column_id_bit_width}]} : ${wg}_wg_umma_matrix_sfb_rd_vector;
gc_den_reg #(3*",${mb_column_id_bit_width}+3,")
${wg}_wg_umma_matrix_sfb_rd_vector_reg(
    .out (${wg}_wg_umma_matrix_sfb_rd_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_sfb_rd_mb_valid),
    .in  (${wg}_wg_umma_matrix_sfb_rd_vector_nxt)
);

//umma->mbshift, src D
wire ${wg}_wg_umma_matrix_d_wr_valid = ${wg}_wg_all_umma_instr_pop;
wire [${mb_column_id_bit_width}-1:0] ${wg}_wg_umma_matrix_d_wr_mb_column_id = ${wg}_wg_all_instr_bundle.g_umma.d_mb_addr[${mb_column_id_bit_width}-1:0];
wire [${n_size_bit_width}-1:0] ${wg}_wg_umma_matrix_d_wr_n_size = ${wg}_wg_all_instr_bundle.g_umma.n_size;

wire [3-1:0] ${wg}_wg_umma_matrix_d_wr_valid_vector;
assign ${wg}_wg_umma_matrix_d_wr_valid_vector_full = (${wg}_wg_umma_matrix_d_wr_valid_vector == 3'b111);
wire [3-1:0] ${wg}_wg_umma_matrix_d_wr_valid_vector_nxt = (${wg}_wg_umma_matrix_d_wr_valid_vector == 3'b110) ? (${wg}_wg_umma_matrix_d_wr_valid ? {2'b11,(!${wg}_wg_umma_inst_wr_done)} : {1'b1,(!${wg}_wg_umma_inst_wr_done),1'b0}) : 
                                                        (${wg}_wg_umma_matrix_d_wr_valid_vector == 3'b100) ? (${wg}_wg_umma_matrix_d_wr_valid ? {1'b1,(!${wg}_wg_umma_inst_wr_done),1'b0} : {(!${wg}_wg_umma_inst_wr_done),2'b00}) : 
                                                                                                             (${wg}_wg_umma_matrix_d_wr_valid ? {1'b1,${wg}_wg_umma_matrix_d_wr_valid_vector[2:1]} : {${wg}_wg_umma_matrix_d_wr_valid_vector[2:1],(!${wg}_wg_umma_inst_wr_done)});

wire ${wg}_wg_umma_matrix_d_wr_valid_vector_reg_en = ${wg}_wg_umma_inst_wr_done | ${wg}_wg_umma_matrix_d_wr_valid;

gc_dren_reg #(3,{3'd0})
${wg}_wg_umma_matrix_d_wr_valid_vector_reg(
    .out (${wg}_wg_umma_matrix_d_wr_valid_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_d_wr_valid_vector_reg_en),
    .in  (${wg}_wg_umma_matrix_d_wr_valid_vector_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_d_wr_valid_empty_but_done : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_inst_wr_done |-> (${wg}_wg_umma_matrix_d_wr_valid_vector != 3'b000)));
${wg}_wg_d_wr_valid_full_but_new_valid : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_d_wr_valid |-> (${wg}_wg_umma_matrix_d_wr_valid_vector != 3'b111)));
${wg}_wg_d_wr_legal_valid_vector : assert property (@(posedge clk) disable iff (!reset_) (${wg}_wg_umma_matrix_d_wr_valid_vector inside {3'b110, 3'b100, 3'b000, 3'b111}));
`endif

wire [3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:0] ${wg}_wg_umma_matrix_d_wr_vector;
wire [3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:0] ${wg}_wg_umma_matrix_d_wr_vector_nxt = ${wg}_wg_umma_matrix_d_wr_valid ? {{${wg}_wg_umma_matrix_d_wr_n_size,${wg}_wg_umma_matrix_d_wr_mb_column_id},${wg}_wg_umma_matrix_d_wr_vector[3*",${mb_column_id_bit_width}+${n_size_bit_width},"-1:1*",${mb_column_id_bit_width}+${n_size_bit_width},"]} : ${wg}_wg_umma_matrix_d_wr_vector;

gc_den_reg #(3*${mb_column_id_bit_width}+3*${n_size_bit_width})
${wg}_wg_umma_matrix_d_wr_vector_reg(
    .out (${wg}_wg_umma_matrix_d_wr_vector), 
    .clk (clk_gated), .reset_(reset_),
    .en  (${wg}_wg_umma_matrix_d_wr_valid),
    .in  (${wg}_wg_umma_matrix_d_wr_vector_nxt)
);
";
}


print "
//output to read ctrl
assign umma_instr_valid = (one_wg_all_umma_instr_pop) | (two_wg_all_umma_instr_pop);
assign umma_instr_bundle = (one_wg_all_umma_instr_pop) ? one_wg_all_instr_bundle : two_wg_all_instr_bundle;
`ifdef VIVANTE_DV_DEBUG
assign umma_instr_common_info = (one_wg_all_umma_instr_pop) ? one_wg_all_instr_common_info_adj : two_wg_all_instr_common_info;
`else
assign umma_instr_common_info = (one_wg_all_umma_instr_pop) ? one_wg_all_instr_common_info : two_wg_all_instr_common_info;
`endif

assign mbshift_instr_valid = (one_wg_all_mbshift_instr_pop) | (two_wg_all_mbshift_instr_pop);
assign mbshift_instr_bundle = (one_wg_all_mbshift_instr_pop) ? one_wg_all_instr_bundle : two_wg_all_instr_bundle;
assign mbshift_instr_common_info = (one_wg_all_mbshift_instr_pop) ? one_wg_all_instr_common_info_adj : two_wg_all_instr_common_info;

//instr ldlstmb from ldlstmb instr fifo will be issue to send read request to LS
assign ldlstmb_instr_valid = (one_wg_ldlstmb_instr_pop) | (two_wg_ldlstmb_instr_pop);
assign ldlstmb_instr_bundle = (one_wg_ldlstmb_instr_pop) ? one_wg_ldlstmb_instr_bundle : two_wg_ldlstmb_instr_bundle;
assign ldlstmb_instr_common_info = (one_wg_ldlstmb_instr_pop) ? one_wg_ldlstmb_instr_common_info_adj : two_wg_ldlstmb_instr_common_info;

//instr ldlstmb from all instr fifo will to check dependency with umma
assign ldlstmb_instr_depchk_valid = (one_wg_all_ldlstmb_instr_pop) | (two_wg_all_ldlstmb_instr_pop);
assign ldlstmb_instr_depchk_opcode = (one_wg_all_ldlstmb_instr_pop) ? one_wg_all_instr_common_info.opcode : two_wg_all_instr_common_info.opcode;
assign ldlstmb_instr_depchk_wg_cnt = (one_wg_all_ldlstmb_instr_pop) ? one_wg_all_instr_common_info.wg_cnt : two_wg_all_instr_common_info.wg_cnt;
assign ldlstmb_instr_depchk_group_id = (one_wg_all_ldlstmb_instr_pop) ? {one_wg_all_instr_common_info.qppu_id,one_wg_all_instr_common_info.group_number} : 
                                                                        {two_wg_all_instr_common_info.qppu_id,two_wg_all_instr_common_info.group_number};
";


print "
//ppu2hppu inst for ldlstmb 4x256b depchk
wire one_wg_ldlstmb_chkdep_instr_valid = (one_wg_all_instr_pop & (((one_wg_all_instr_opcode == LDLSTMB) & (one_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1)) | (one_wg_all_instr_opcode == MBSHIFT)));//shape = 1, 4x256b
wire two_wg_ldlstmb_chkdep_instr_valid = (two_wg_all_instr_pop & (((two_wg_all_instr_opcode == LDLSTMB) & (two_wg_all_instr_bundle.g_ldlstmb.shape == ${ldlstmb_shape_bit_width}'b1)) | (two_wg_all_instr_opcode == MBSHIFT)));//shape = 1, 4x256b

wire one_wg_ldlstmb_chkdep_instr_client = (one_wg_all_instr_opcode == MBSHIFT) ? 1'b0 : 1'b1; 
wire two_wg_ldlstmb_chkdep_instr_client = (two_wg_all_instr_opcode == MBSHIFT) ? 1'b0 : 1'b1; 
";

foreach my $qppu (qw(0 1 2 3)) {
print "
wire one_wg_ldlstmb_chkdep_ready_${qppu};
wire two_wg_ldlstmb_chkdep_ready_${qppu};
`ifdef VIVANTE_DV_DEBUG
wire [",1+$pc_width-1,":0] one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info = {one_wg_ldlstmb_chkdep_instr_client,one_wg_all_instr_PC_plus_one};
wire [",1+$pc_width-1,":0] one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

assign {ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_client,
        ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_PC_plus_one} = one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

wire [",1+$pc_width-1,":0] two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info = {two_wg_ldlstmb_chkdep_instr_client,two_wg_all_instr_PC_plus_one};
wire [",1+$pc_width-1,":0] two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

assign {ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_client,
        ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_PC_plus_one} = two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

`else
wire one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info = {one_wg_ldlstmb_chkdep_instr_client};
wire one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

assign ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_client = one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

wire two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info = {two_wg_ldlstmb_chkdep_instr_client};
wire two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;

assign ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_client = two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info;
`endif

wire one_wg_ldlstmb_chkdep_credit_fifo_${qppu}_idle;
/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (one_wg_ldlstmb_chkdep_credit_fifo_${qppu}_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_valid),
    .remote_data          (one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info),
    .ready_local          (one_wg_ldlstmb_chkdep_ready_${qppu}),
    //input
    .clk (clk_gated),
    .remote_taken         (ppu2qppu_${qppu}_one_wg_ldlstmb_chkdep_instr_taken),
    .local_valid          (one_wg_ldlstmb_chkdep_instr_valid), 
    .local_data           (one_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info),
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    ($pc_width+1), 
    `else
    .DATAWIDTH    (1), 
    `endif
    .NUM_CREDITS  (PPU2QPPU_MMA_DEP_CREDIT_NUM+$ppumma2qppumma_retiming))
one_wg_ldlstmb_chkdep_credit_fifo_${qppu}
  (/*AUTOINST*/);

wire two_wg_ldlstmb_chkdep_credit_fifo_${qppu}_idle;
/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (two_wg_ldlstmb_chkdep_credit_fifo_${qppu}_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_valid),
    .remote_data          (two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_out_info),
    .ready_local          (two_wg_ldlstmb_chkdep_ready_${qppu}),
    //input
    .clk (clk_gated),
    .remote_taken         (ppu2qppu_${qppu}_two_wg_ldlstmb_chkdep_instr_taken),
    .local_valid          (two_wg_ldlstmb_chkdep_instr_valid), 
    .local_data           (two_wg_ldlstmb_chkdep_credit_fifo_qppu${qppu}_in_info),
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    ($pc_width+1), 
    `else
    .DATAWIDTH    (1), 
    `endif
    .NUM_CREDITS  (PPU2QPPU_MMA_DEP_CREDIT_NUM+$ppumma2qppumma_retiming))
two_wg_ldlstmb_chkdep_credit_fifo_${qppu}
  (/*AUTOINST*/);

";
}

print "
assign one_wg_ldlstmb_chkdep_fifo_ready = one_wg_ldlstmb_chkdep_ready_0 & one_wg_ldlstmb_chkdep_ready_1 & one_wg_ldlstmb_chkdep_ready_2 & one_wg_ldlstmb_chkdep_ready_3;
assign two_wg_ldlstmb_chkdep_fifo_ready = two_wg_ldlstmb_chkdep_ready_0 & two_wg_ldlstmb_chkdep_ready_1 & two_wg_ldlstmb_chkdep_ready_2 & two_wg_ldlstmb_chkdep_ready_3;
";

print" 
wire [$mb_addr_bit_width-1:0] one_wg_all_instr_mbshift_mb_addr = one_wg_all_instr_bundle.g_mbshift.mb_addr;
wire [$mb_addr_bit_width-1:0] two_wg_all_instr_mbshift_mb_addr = two_wg_all_instr_bundle.g_mbshift.mb_addr;

wire one_wg_all_instr_tcmbar_multicast = one_wg_all_instr_bundle.g_tembar.multicast;
wire [$tcmbar_addr_bit_width-1:0] one_wg_all_instr_tcmbar_mbar_addr = one_wg_all_instr_bundle.g_tembar.mbar_addr;
wire [$tcmbar_wg_mask_bit_width-1:0] one_wg_all_instr_tcmbar_wg_mask = one_wg_all_instr_bundle.g_tembar.wg_mask;
wire [$wg_rank_width-1:0] one_wg_all_instr_tcmbar_wg_rank = one_wg_all_instr_bundle.g_tembar.wg_rank;
wire [",$qppu_id_bit_width-1,":0] one_wg_all_instr_tcmbar_qppu_id = one_wg_all_instr_common_info.qppu_id;
wire [",$group_number_bit_width-1,":0] one_wg_all_instr_tcmbar_group_number = one_wg_all_instr_common_info.group_number;
wire [$bwg_id_bit_width-1:0] one_wg_all_instr_tcmbar_local_bwg_id = one_wg_all_instr_common_info.local_bwg_id;

/*gc_ppu_mma_depchk AUTO_TEMPLATE(
                            .one_wg_\\(.*\\) (one_wg_\\1),
                            .two_wg_\\(.*\\) (two_wg_\\1),
                            .qppu\\(.*\\)    (qppu\\1),
                            .dppu_mma2ppu_mma_tcmbar_arv_valid (dppu_mma2ppu_mma_tembar_arv_local_valid),
                            .dppu_mma2ppu_mma_tcmbar_arv_info (dppu_mma2ppu_mma_tembar_arv_local_info),

);*/
gc_ppu_mma_depchk u_umma_depchk(
                 `ifdef VIVANTE_DV_DEBUG
                  .one_wg_all_instr_PC_plus_one (one_wg_all_instr_PC_plus_one),
                  .ppu_mma2cbctrl_tembar_req_PC_plus_one (ppu_mma2cbctrl_tembar_req_PC_plus_one),
                  .ppu_id (ppu_id),
                  .two_wg_all_instr_local_bwg_id (two_wg_all_instr_common_info.local_bwg_id),
                  .one_wg_all_instr_local_bwg_id (one_wg_all_instr_common_info.local_bwg_id),
                 `endif
                 /*AUTOINST*/);
";


print "
assign instr_issue_ctrl_idle = one_wg_instr_credit_fifo_idle & 
                               two_wg_instr_credit_fifo_idle & 
                               dppu_mma2ppu_mma_tembar_arv_credit_fifo_idle &
                               one_wg_all_fifo_empty & 
                               two_wg_all_fifo_empty & 
                               one_wg_ldlstmb_fifo_empty &
                               two_wg_ldlstmb_fifo_empty &
                               (umma_inst_entry_cnt == ${entry_id_bit_width}'d0) &
                               ldlstmb_issue_cnt_is_zero &
                               one_wg_ldlstmb_chkdep_credit_fifo_0_idle & 
                               one_wg_ldlstmb_chkdep_credit_fifo_1_idle & 
                               one_wg_ldlstmb_chkdep_credit_fifo_2_idle & 
                               one_wg_ldlstmb_chkdep_credit_fifo_3_idle & 
                               two_wg_ldlstmb_chkdep_credit_fifo_0_idle & 
                               two_wg_ldlstmb_chkdep_credit_fifo_1_idle & 
                               two_wg_ldlstmb_chkdep_credit_fifo_2_idle & 
                               two_wg_ldlstmb_chkdep_credit_fifo_3_idle &
                               depchk_idle;

assign one_wg_all_instr_ldlstmb_shape = one_wg_all_instr_bundle.g_ldlstmb.shape;
assign two_wg_all_instr_ldlstmb_shape = two_wg_all_instr_bundle.g_ldlstmb.shape;

assign one_wg_ldlstmb_instr_shape = one_wg_ldlstmb_instr_bundle.g_ldlstmb.shape;
assign one_wg_ldlstmb_instr_opcode = one_wg_ldlstmb_instr_common_info.opcode;

assign two_wg_ldlstmb_instr_shape = two_wg_ldlstmb_instr_bundle.g_ldlstmb.shape;
assign two_wg_ldlstmb_instr_opcode = two_wg_ldlstmb_instr_common_info.opcode;
";

print "
`ifdef ASSERT_ON
umma_instr_can_be_valid: cover property (@(posedge clk) (umma_instr_valid==1'b1));
//mbshift_instr_can_be_valid: cover property (@(posedge clk) ((mbshift_instr_valid==1'b1) & (umma_matrix_a_rd_valid_vector != 3'd0) & (umma_matrix_d_wr_valid_vector != 3'd0)));
ldlstmb_instr_can_be_valid: cover property (@(posedge clk) (ldlstmb_instr_valid==1'b1));


`endif
";

print "
`ifdef VIVANTE_DV_DEBUG
//two wg umma done and info
wire two_wg_umma_instr_done_fifo_empty;
wire two_wg_umma_instr_done_fifo_full;
wire two_wg_umma_instr_done_fifo_push = ~two_wg_umma_instr_done_fifo_full & two_wg_all_umma_instr_pop;
wire two_wg_umma_instr_done_ppu_id = two_wg_all_instr_common_info.ppu_id;
wire [$pc_width-1:0] two_wg_umma_instr_done_PC_plus_one = two_wg_all_instr_common_info.PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_umma_instr_done_instr_opcode = two_wg_all_instr_common_info.opcode;
wire [$bwg_id_bit_width-1:0] two_wg_umma_instr_done_local_bwg_id = two_wg_all_instr_common_info.local_bwg_id;

wire two_wg_umma_instr_done_fifo_pop = ppu_mma2dppu_mma_umma_done & ~two_wg_umma_instr_done_fifo_empty;
wire two_wg_umma_done_valid = two_wg_umma_instr_done_fifo_pop;
wire two_wg_umma_done_ppu_id;
wire two_wg_umma_done_wg_cnt = 1'd1;
wire [$pc_width-1:0] two_wg_umma_done_PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_umma_done_instr_opcode;
wire [$bwg_id_bit_width-1:0] two_wg_umma_done_local_bwg_id;

AQ_fifo_flopped #(
    .DWIDTH   ({1+$pc_width+$opcode_bit_width+$bwg_id_bit_width}),
    .DEPTH    (32))
two_wg_umma_instr_done_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({two_wg_umma_done_ppu_id, two_wg_umma_done_PC_plus_one, two_wg_umma_done_instr_opcode,two_wg_umma_done_local_bwg_id}),
   .full      (two_wg_umma_instr_done_fifo_full),
   .empty     (two_wg_umma_instr_done_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({two_wg_umma_instr_done_ppu_id, two_wg_umma_instr_done_PC_plus_one, two_wg_umma_instr_done_instr_opcode,two_wg_umma_instr_done_local_bwg_id}),
   .push      (two_wg_umma_instr_done_fifo_push),
   .pop       (two_wg_umma_instr_done_fifo_pop)
);

//two wg ldlstmb done and info
wire two_wg_ldlstmb_instr_done_fifo_empty;
wire two_wg_ldlstmb_instr_done_fifo_full;
wire two_wg_ldlstmb_instr_done_fifo_push = ~two_wg_ldlstmb_instr_done_fifo_full & (two_wg_all_ldlstmb_4x256_instr_pop | two_wg_all_other_ldlstmb_instr_pop);
wire two_wg_ldlstmb_instr_done_ppu_id = two_wg_all_instr_common_info.ppu_id;
wire [$pc_width-1:0] two_wg_ldlstmb_instr_done_PC_plus_one = two_wg_all_instr_common_info.PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_ldlstmb_instr_done_instr_opcode = two_wg_all_instr_common_info.opcode;
wire [$bwg_id_bit_width-1:0] two_wg_ldlstmb_instr_done_local_bwg_id = two_wg_all_instr_common_info.local_bwg_id;

wire two_wg_ldlstmb_instr_done_fifo_pop = ppu_mma2dppu_mma_ldlstmb_done & ~two_wg_ldlstmb_instr_done_fifo_empty;
wire two_wg_ldlstmb_done_valid = two_wg_ldlstmb_instr_done_fifo_pop;
wire two_wg_ldlstmb_done_ppu_id;
wire two_wg_ldlstmb_done_wg_cnt = 1'd1;
wire [$pc_width-1:0] two_wg_ldlstmb_done_PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_ldlstmb_done_instr_opcode;
wire [$bwg_id_bit_width-1:0] two_wg_ldlstmb_done_local_bwg_id;

AQ_fifo_flopped #(
    .DWIDTH   ({1+$pc_width+$opcode_bit_width+$bwg_id_bit_width}),
    .DEPTH    (32))
two_wg_ldlstmb_instr_done_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({two_wg_ldlstmb_done_ppu_id, two_wg_ldlstmb_done_PC_plus_one, two_wg_ldlstmb_done_instr_opcode, two_wg_ldlstmb_done_local_bwg_id}),
   .full      (two_wg_ldlstmb_instr_done_fifo_full),
   .empty     (two_wg_ldlstmb_instr_done_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({two_wg_ldlstmb_instr_done_ppu_id, two_wg_ldlstmb_instr_done_PC_plus_one, two_wg_ldlstmb_instr_done_instr_opcode, two_wg_ldlstmb_instr_done_local_bwg_id}),
   .push      (two_wg_ldlstmb_instr_done_fifo_push),
   .pop       (two_wg_ldlstmb_instr_done_fifo_pop)
);

//two wg mbshift done and info
wire two_wg_mbshift_instr_done_fifo_empty;
wire two_wg_mbshift_instr_done_fifo_full;
wire two_wg_mbshift_instr_done_fifo_push = ~two_wg_mbshift_instr_done_fifo_full & two_wg_all_mbshift_instr_pop;
wire two_wg_mbshift_instr_done_ppu_id = two_wg_all_instr_common_info.ppu_id;
wire [$pc_width-1:0] two_wg_mbshift_instr_done_PC_plus_one = two_wg_all_instr_common_info.PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_mbshift_instr_done_instr_opcode = two_wg_all_instr_common_info.opcode;
wire [$bwg_id_bit_width-1:0] two_wg_mbshift_instr_done_local_bwg_id = two_wg_all_instr_common_info.local_bwg_id;

wire two_wg_mbshift_instr_done_fifo_pop = ppu_mma2dppu_mma_mbshift_done & ~two_wg_mbshift_instr_done_fifo_empty;
wire two_wg_mbshift_done_valid = two_wg_mbshift_instr_done_fifo_pop;
wire two_wg_mbshift_done_ppu_id;
wire two_wg_mbshift_done_wg_cnt = 1'd1;
wire [$pc_width-1:0] two_wg_mbshift_done_PC_plus_one;
wire [$opcode_bit_width-1:0] two_wg_mbshift_done_instr_opcode;
wire [$bwg_id_bit_width-1:0] two_wg_mbshift_done_local_bwg_id;

AQ_fifo_flopped #(
    .DWIDTH   ({1+$pc_width+$opcode_bit_width+$bwg_id_bit_width}),
    .DEPTH    (32))
two_wg_mbshift_instr_done_fifo(
   .clk       (clk_gated), 
   .reset_    (reset_),
   // Outputs
   .outData   ({two_wg_mbshift_done_ppu_id, two_wg_mbshift_done_PC_plus_one, two_wg_mbshift_done_instr_opcode,two_wg_mbshift_done_local_bwg_id}),
   .full      (two_wg_mbshift_instr_done_fifo_full),
   .empty     (two_wg_mbshift_instr_done_fifo_empty),
   .halfFull  (),
   .idle      (),
   // Inputs
   .inData    ({two_wg_mbshift_instr_done_ppu_id, two_wg_mbshift_instr_done_PC_plus_one, two_wg_mbshift_instr_done_instr_opcode,two_wg_mbshift_instr_done_local_bwg_id}),
   .push      (two_wg_mbshift_instr_done_fifo_push),
   .pop       (two_wg_mbshift_instr_done_fifo_pop)
);


`endif
";

print "
endmodule
";

print Standard_Footer();
