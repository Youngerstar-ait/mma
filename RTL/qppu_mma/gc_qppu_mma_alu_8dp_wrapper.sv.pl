use strict vars;
use v_gen;
use flops;
use structs;
use chip_top_config;
use chip_config;
use port_gen;
use qppu_mma_ctrl_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_alu_8dp_wrapper";
my $aqarch = $ENV{AQARCH};
my $qppu_interface_csv_path = "${aqarch}/chip/interface/qppu";
my %no_declare_output = ("declare_output"=>0);
print "
module ${module_name} (/*AUTOARG*/);
";

print"
`include \"qppu_exe_top.svh\"
input clk;
input reset_;
input testMode;
input mma_alu_clk_gating_disabled_dp;
input logic [3-1:0] dp_group_id;
output logic gc_qppu_mma_alu_8dp_idle;
";
# input data from ALU ctrl
print"
// input data from ALU ctrl
input logic uop_req_valid;
input logic uop_req_stage0_enable;
input logic uop_req_stage1_enable;
input logic uop_req_stage2_enable;
input logic uop_req_stage3_enable;
input logic uop_req_stage4_enable;
input logic uop_req_stage5_enable;
input logic uop_req_stage6_enable;
input logic uop_req_stage7_enable;

input logic [4-1:0] uop_req_stage0_dp_n0_enable;
input logic [4-1:0] uop_req_stage1_dp_n0_enable;
input logic [4-1:0] uop_req_stage2_dp_n0_enable;
input logic [4-1:0] uop_req_stage3_dp_n0_enable;
input logic [4-1:0] uop_req_stage4_dp_n0_enable;
input logic [4-1:0] uop_req_stage5_dp_n0_enable;
input logic [4-1:0] uop_req_stage6_dp_n0_enable;
input logic [4-1:0] uop_req_stage7_dp_n0_enable;
input logic [4-1:0] uop_req_stage0_dp_n1_enable;
input logic [4-1:0] uop_req_stage1_dp_n1_enable;
input logic [4-1:0] uop_req_stage2_dp_n1_enable;
input logic [4-1:0] uop_req_stage3_dp_n1_enable;
input logic [4-1:0] uop_req_stage4_dp_n1_enable;
input logic [4-1:0] uop_req_stage5_dp_n1_enable;
input logic [4-1:0] uop_req_stage6_dp_n1_enable;
input logic [4-1:0] uop_req_stage7_dp_n1_enable;

input logic [$req_uop_b_data_width-1:0] uop_req_b_data;
input logic [$req_uop_sfb_data_width-1:0] uop_req_sfb_data;
input logic [$req_uop_per_8dp_d_data_width-1:0] uop_req_d_data;
input logic [5-1:0] uop_req_Atype;
input logic [5-1:0] uop_req_Btype;
input logic [3-1:0] uop_req_Ctype;
input logic uop_req_MXtype;
input logic uop_req_MXe4m3;
input logic uop_req_a_neg;
input logic uop_req_b_neg;
input logic [${umma_req_uop_dscale_width}-1:0] uop_req_stage2_dscale;
input logic [${umma_req_meta_sp_sel_width}-1:0] uop_req_sparse;
input logic uop_req_intClamp;
input logic uop_req_stage2_acc_en;
";
print"
// output uop info to DP fe
input logic mb_a_wr_buffer_valid;
input logic [128-1:0] mb_a_wr_buffer_data;
input logic [$umma_req_set_id_width-1:0] mb_a_wr_buffer_set_id;
input logic [$mb_a_wr_cnt_width-1:0] mb_a_wr_cnt;

input logic cb_a_wr_buffer_phase0_valid;
input logic [512-1:0] cb_a_wr_buffer_phase0_data;
input logic [$umma_req_set_id_width-1:0] cb_a_wr_buffer_phase0_set_id;
input logic [$mb_a_set_buffer_lane_id_width-1:0] cb_a_wr_buffer_phase0_lane_id;
input logic cb_a_wr_buffer_phase0_column_id;

input logic cb_a_wr_buffer_phase1_valid;
input logic [512-1:0] cb_a_wr_buffer_phase1_data;
input logic [$umma_req_set_id_width-1:0] cb_a_wr_buffer_phase1_set_id;
input logic [$mb_a_set_buffer_lane_id_width-1:0] cb_a_wr_buffer_phase1_lane_id;
input logic cb_a_wr_buffer_phase1_column_id;

input logic mb_meta_wr_buffer_valid;
input logic [128-1:0] mb_meta_wr_buffer_data;
input logic [$umma_req_set_id_width-1:0] mb_meta_wr_buffer_set_id;
input logic mb_meta_wr_cnt;

input logic mb_sfa_wr_buffer_valid;
input logic [128-1:0] mb_sfa_wr_buffer_data;
input logic [$umma_req_set_id_width-1:0] mb_sfa_wr_buffer_set_id;

input logic uop_req_half_mask;
input logic [${umma_req_set_id_width}-1:0] uop_req_meta_set_id;
input logic [${umma_req_set_id_width}-1:0] uop_req_sfa_set_id;
input logic [${umma_req_sfa_id_width}-1:0] uop_req_sfa_id;
input logic [${umma_req_bs_width}-1:0] uop_req_bs;
input logic [${umma_req_set_id_width}-1:0] uop_req_a_set_id;
input logic uop_req_meta_type;
";

# output data to ALU_ctrl
print"
// output data to ALU_ctrl
output logic dp_out_valid;
";
foreach my $m (0..3){
   foreach my $n (0..1){
      print"output logic [32-1:0] dp${m}_${n}_out;\n";
   }
}

print"
///////////////////////////////////////
// Auto Wire
//////////////////////////////////////
/*AUTOWIRE*/
";
print"
//////////////////////////////////////////////////////////////////////////////////////////
//  clk gating
//////////////////////////////////////////////////////////////////////////////////////////

wire wake_up_alu_8dp = uop_req_valid | uop_req_stage0_enable | uop_req_stage1_enable | uop_req_stage2_enable | uop_req_stage3_enable | uop_req_stage4_enable | uop_req_stage5_enable | uop_req_stage6_enable |
                       mb_a_wr_buffer_valid | cb_a_wr_buffer_phase0_valid | cb_a_wr_buffer_phase1_valid | mb_meta_wr_buffer_valid | mb_sfa_wr_buffer_valid | dp_out_valid
                     ;
wire clk_alu_8dp;
wire alu_8dp_clk_gating_disabled = mma_alu_clk_gating_disabled_dp; // HACKED
assign gc_qppu_mma_alu_8dp_idle = gc_qppu_mma_alu_8dp_fe_idle & gc_qppu_mma_alu_8dp_be_idle;

GC_MODULE_CLOCK_GATER_SIMPLE_FASTWAKEUP u_alu_8dp_clk_gater(
    // Outputs
    .clkModule(clk_alu_8dp),
    // Inputs
    .clk(clk),
    .reset_(reset_),
    .pmReg_DisableModuleClockGatingThisModule(alu_8dp_clk_gating_disabled),
    .testMode(testMode),
    .idle(gc_qppu_mma_alu_8dp_idle),
    .WakeUp(wake_up_alu_8dp)
);
";
print"
assign dp_out_valid = dp0_0_out_valid | dp0_1_out_valid | 
                      dp1_0_out_valid | dp1_1_out_valid | 
                      dp2_0_out_valid | dp2_1_out_valid |
                      dp3_0_out_valid | dp3_1_out_valid ;
";

print"
//-----------------------{ inst 8dp fe ------------------------//
gc_qppu_mma_alu_8dp_fe u_fe(
            .clk(clk_alu_8dp),
/*AUTOINST*/);
//------------------------ inst 8dp fe }-----------------------//

//-----------------------{ inst 8dp be ------------------------//
gc_qppu_mma_alu_8dp_be u_be(
            .clk(clk_alu_8dp),
/*AUTOINST*/);
//------------------------ inst 8dp be }-----------------------//
";
print"
endmodule
";

print Standard_Footer();

