use strict vars;
use v_gen;
use flops;
use structs;
use chip_top_config;
use chip_config;
use port_gen;
use qppu_mma_ctrl_settings;
use ppu_top_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_alu_ctrl";
my $aqarch = $ENV{AQARCH};
my $qppu_interface_csv_path = "${aqarch}/chip/interface/qppu";
my %no_declare_output = ("declare_output"=>0);
print "
module ${module_name} (
/*AUTOARG*/);
";

print"
`include \"qppu_exe_top.svh\"
input clk;
input reset_;
input testMode;
input mma_alu_clk_gating_disabled;
input [16-1:0] GC_CONTROL;
input [32-1:0] mcReg_registerTimingControl;
input ECCEN;
// input read back data from MMA buffer
";
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "PPUMMA", "TENSORFE_UOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "PPUMMA", "TENSORFE_B_DATA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "TENSORFE_MB", "TENSORBE_TOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "TENSORFE", "TENSORBE_TOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "PPUMMA", "TENSORFE_UMMA_INST_DONE");
# input data from CB
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "THREADEU", "TENSORBE_TOP");
print"
// input data from DP
input logic dp_out_valid;
";
foreach my $m (0..31){
   foreach my $n (0..1){
      print"input logic [32-1:0] dp${m}_${n}_out;\n";
   }
}
print"
// output data to DP 
output uop_req_valid;
output uop_req_stage0_enable;
output uop_req_stage1_enable;
output uop_req_stage2_enable;
output uop_req_stage3_enable;
output uop_req_stage4_enable;
output uop_req_stage5_enable;
output uop_req_stage6_enable;
output uop_req_stage7_enable;
output [32-1:0] uop_req_stage0_dp_n0_enable;
output [32-1:0] uop_req_stage1_dp_n0_enable;
output [32-1:0] uop_req_stage2_dp_n0_enable;
output [32-1:0] uop_req_stage3_dp_n0_enable;
output [32-1:0] uop_req_stage4_dp_n0_enable;
output [32-1:0] uop_req_stage5_dp_n0_enable;
output [32-1:0] uop_req_stage6_dp_n0_enable;
output [32-1:0] uop_req_stage7_dp_n0_enable;
output [32-1:0] uop_req_stage0_dp_n1_enable;
output [32-1:0] uop_req_stage1_dp_n1_enable;
output [32-1:0] uop_req_stage2_dp_n1_enable;
output [32-1:0] uop_req_stage3_dp_n1_enable;
output [32-1:0] uop_req_stage4_dp_n1_enable;
output [32-1:0] uop_req_stage5_dp_n1_enable;
output [32-1:0] uop_req_stage6_dp_n1_enable;
output [32-1:0] uop_req_stage7_dp_n1_enable;
output [$req_uop_b_data_width-1:0] uop_req_b_data;
output [$req_uop_sfb_data_width-1:0] uop_req_sfb_data;
output [$req_uop_d_data_width-1:0] uop_req_d_data;
output [5-1:0] uop_req_Atype;
output [5-1:0] uop_req_Btype;
output [3-1:0] uop_req_Ctype;
output uop_req_MXtype;
output uop_req_MXe4m3;
output uop_req_a_neg;
output uop_req_b_neg;
output [${umma_req_uop_dscale_width}-1:0] uop_req_stage2_dscale;
output [${umma_req_meta_sp_sel_width}-1:0] uop_req_sparse;
output uop_req_intClamp;
output uop_req_stage2_acc_en;
";

print"
// output uop info to DP fe
output logic mb_a_wr_buffer_valid;
output logic [1024-1:0] mb_a_wr_buffer_data;
output logic [$umma_req_set_id_width-1:0] mb_a_wr_buffer_set_id;
output logic [$mb_a_wr_cnt_width-1:0] mb_a_wr_cnt;

output logic cb_a_wr_buffer_phase0_valid;
output logic [512-1:0] cb_a_wr_buffer_phase0_data;
output logic [$umma_req_set_id_width-1:0] cb_a_wr_buffer_phase0_set_id;
output logic [$mb_a_set_buffer_lane_id_width-1:0] cb_a_wr_buffer_phase0_lane_id;
output logic cb_a_wr_buffer_phase0_column_id;

output logic cb_a_wr_buffer_phase1_valid;
output logic [512-1:0] cb_a_wr_buffer_phase1_data;
output logic [$umma_req_set_id_width-1:0] cb_a_wr_buffer_phase1_set_id;
output logic [$mb_a_set_buffer_lane_id_width-1:0] cb_a_wr_buffer_phase1_lane_id;
output logic cb_a_wr_buffer_phase1_column_id;

output logic mb_meta_wr_buffer_valid;
output logic [1024-1:0] mb_meta_wr_buffer_data;
output logic [$umma_req_set_id_width-1:0] mb_meta_wr_buffer_set_id;
output logic mb_meta_wr_cnt;

output logic mb_sfa_wr_buffer_valid;
output logic [1024-1:0] mb_sfa_wr_buffer_data;
output logic [$umma_req_set_id_width-1:0] mb_sfa_wr_buffer_set_id;

output uop_req_is_high_half;
output uop_req_is_low_half;
output [${umma_req_set_id_width}-1:0] uop_req_meta_set_id;
output [${umma_req_set_id_width}-1:0] uop_req_sfa_set_id;
output [${umma_req_sfa_id_width}-1:0] uop_req_sfa_id;
output [${umma_req_bs_width}-1:0] uop_req_bs;
output [${umma_req_set_id_width}-1:0] uop_req_a_set_id;
output uop_req_meta_type;
";
print"
output gc_qppu_mma_alu_ctrl_idle;
output E1_8;
output E2_8;
";

print"
///////////////////////////////////////
// Auto Wire
//////////////////////////////////////
/*AUTOWIRE*/
";
foreach my $c (0..3){
      print"
wire [$mb_rd_arb_client_width-1:0] column${c}_rd_back_client;
wire column${c}_rd_back_last;
wire column${c}_rd_back_sfb_valid;
wire column${c}_rd_back_a_valid;
wire [$mma_buffer_data_width-1:0] column${c}_rd_back_a_data;
wire column${c}_rd_back_meta_valid;
wire [$mma_buffer_data_width-1:0] column${c}_rd_back_meta_data;
wire column${c}_rd_back_sfa_valid;
wire [$mma_buffer_data_width-1:0] column${c}_rd_back_sfa_data;
      ";
}
print"
// A set buffer signals
wire mb_a_wr_buffer_per_bank_last;
wire mb_a_wr_buffer_last;
wire [$mb_rd_bank_enable_width-1:0] mb_a_wr_buffer_bank_enable;
wire [$mb_column_address_width-1:0] mb_a_wr_buffer_column_id;
wire [$mb_a_wr_cnt_width-1:0] mb_a_wr_cnt_nxt;
";
print"
// meta data set buffer signals 
wire mb_meta_wr_buffer_meta_type;
wire mb_meta_wr_buffer_last;
wire [1024-1:0] mb_meta_wr_buffer_data_org;
wire [$mb_rd_bank_enable_width-1:0] mb_meta_wr_buffer_bank_enable;
wire [$mb_column_address_width-1:0] mb_meta_wr_buffer_column_id;
wire mb_meta_wr_cnt_nxt;
";
print"
wire [$mb_rd_bank_enable_width-1:0] mb_sfa_wr_buffer_bank_enable;
wire [$mb_column_address_width-1:0] mb_sfa_wr_buffer_column_id;
";

print"
wire mb_sfb_wr_buffer_valid;
wire [$mma_buffer_data_width-1:0] mb_sfb_wr_buffer_data;
wire [$mma_buffer_data_width-1:0] mb_sfb_wr_buffer_data_flopped;
wire [$mb_sfb_rd_req_pkt_width-1:0] mb_sfb_rd_req_pkt_flopped;
wire [$umma_req_sfb_set_id_width-1:0] mb_sfb_wr_buffer_set_id;
wire [$mb_rd_bank_enable_width-1:0] mb_sfb_wr_buffer_bank_enable;
wire [$mb_column_address_width-1:0] mb_sfb_wr_buffer_column_id;
wire d1_mb_sfb_wr_buffer_valid;
wire d1_mb_sfb_wr_buffer_valid_nxt;
wire [$umma_req_sfb_set_id_width-1:0] d1_mb_sfb_wr_buffer_set_id;
wire [$mb_rd_bank_enable_width-1:0] d1_mb_sfb_wr_buffer_bank_enable;
wire [$mb_column_address_width-1:0] d1_mb_sfb_wr_buffer_column_id;
wire d1_mb_sfb_wr_buffer_done;
wire [$mb_sfb_buffer_wr_cycle_width-1:0] d1_mb_sfb_wr_buffer_cnt;
wire [$mb_sfb_buffer_wr_cycle_width-1:0] d1_mb_sfb_wr_buffer_cnt_nxt;
wire d1_mb_sfb_wr_buffer_en;
wire [$mb_sfb_buffer_addr_width-1:0] d1_mb_sfb_wr_buffer_addr;
wire [$mb_sfb_buffer_width-1:0] d1_mb_sfb_wr_buffer_data;
wire mb_sfb_rd_buffer_en;
wire [$mb_sfb_buffer_addr_width-1:0] mb_sfb_rd_buffer_addr;
`ifdef VIVANTE_ECC_ENABLE
wire [$mb_sfb_buffer_with_ecc_width-1:0] mb_sfb_rd_buffer_data;
wire [$mb_sfb_buffer_with_ecc_width-1:0] mb_sfb_rd_buffer_data_flopped;
`else
wire [$mb_sfb_buffer_width-1:0] mb_sfb_rd_buffer_data;
wire [$mb_sfb_buffer_width-1:0] mb_sfb_rd_buffer_data_flopped;
`endif
wire [$mb_sfb_buffer_width-1:0] mb_sfb_rd_buffer_data_without_ecc;
";
foreach my $s (0..7){
   print"
wire [$mma_buffer_data_width-1:0] column${s}_sfb_data;
wire [$mma_buffer_data_width-1:0] column${s}_sfb_data_nxt;
wire column${s}_sfb_data_en;
   ";
}

print"
wire ppu2qppu_b_req_data_last;
wire [$mb_b_set_buffer_input_width-1:0] ppu2qppu_b_req_data;

wire matrix_b_set_wr_is_dummy;
wire matrix_b_set_wr_cnt_en;
wire [${mb_b_set_cycle_cnt_width}-1:0] matrix_b_set_wr_cnt_nxt;
wire [${mb_b_set_cycle_cnt_width}-1:0] matrix_b_set_wr_cnt;
wire [${mb_b_set_cycle_cnt_width}-1:0] matrix_b_set_wr_cnt_adj;
wire matrix_b_set_wr_dummy_cnt_en;
wire [${mb_b_set_cycle_cnt_width}-1:0] matrix_b_set_wr_dummy_cnt_nxt;
wire [${mb_b_set_cycle_cnt_width}-1:0] matrix_b_set_wr_dummy_cnt;
wire [$mb_b_set_id_width-1:0] matrix_b_set_id;
wire [$mb_b_set_id_width-1:0] matrix_b_set_id_adj;
wire [$mb_b_set_id_width-1:0] matrix_b_set_id_nxt;
wire matrix_b_set_id_cnt_en;
wire matrix_b_has_extra_reg_flag_nxt;
wire matrix_b_has_extra_reg_flag;
wire matrix_b_has_extra_reg_flag_en;
wire matrix_b_has_extra_reg_flag_adj;
wire matrix_b_wr_done;
wire matrix_b_wr_done_nxt;
wire matrix_b_wr_done_en;
wire d0_req_uop_b_has_new_uop_while_processing;
";
foreach my $s (0..1){
   foreach my $i (0..3){
      foreach my $n (0..7){
         print "
wire [$mb_b_set_buffer_row_width-1:0] matrix_b_set${s}_row_${n}_reg${i}_data;
wire [$mb_b_set_buffer_row_width-1:0] matrix_b_set${s}_row_${n}_reg${i}_data_nxt;
wire matrix_b_set${s}_row_${n}_reg${i}_en;
         ";
      }
   }
   print"
wire [$mb_b_set_buffer_row_width-1:0] matrix_b_set${s}_extra_reg_data_nxt;
wire [$mb_b_set_buffer_row_width-1:0] matrix_b_set${s}_extra_reg_data;
wire matrix_b_set${s}_extra_reg_en;\n";
}
foreach my $i (0..7){
print"
// UOP req signals
wire d${i}_req_uop_valid;
wire ppu2qppu_req_uop_t d${i}_req_uop_sideband_data;
wire d${i}_req_uop_wg_cnt; 
wire [${umma_req_meta_sp_sel_width}-1:0] d${i}_req_uop_sp          ; 
wire [${umma_req_sfb_set_id_width}-1:0] d${i}_req_uop_sfb_set_id  ; 
wire [${umma_req_sfb_n_width}-1:0] d${i}_req_uop_sfb_n       ; 
wire [${umma_req_sfb_id_width}-1:0] d${i}_req_uop_sfb_id      ; 
wire [${umma_req_set_id_width}-1:0] d${i}_req_uop_sfa_set_id  ; 
wire [${umma_req_sfa_id_width}-1:0] d${i}_req_uop_sfa_id      ; 
wire [${umma_req_uop_rmask_width}-1:0] d${i}_req_uop_rmask       ; 
wire [${umma_req_uop_cmask_width}-1:0] d${i}_req_uop_cmask       ; 
wire [${umma_req_set_id_width}-1:0] d${i}_req_uop_meta_set_id ; 
wire d${i}_req_uop_is_last     ; 
wire d${i}_req_uop_is_dummy     ;
wire [${umma_req_uop_dscale_width}-1:0] d${i}_req_uop_dscale      ; 
wire [${mb_address_width}-1:0] d${i}_req_uop_d_mb_address; 
wire d${i}_req_uop_d_is_half;
wire [${umma_req_bs_width}-1:0] d${i}_req_uop_bs          ; 
wire d${i}_req_uop_bs_type     ;
wire [$umma_a_type_width-1:0] d${i}_req_uop_a_type      ;
wire [$umma_b_type_width-1:0] d${i}_req_uop_b_type      ;
wire [$umma_d_type_width-1:0] d${i}_req_uop_d_type      ;
wire [$umma_kind_width-1:0] d${i}_req_uop_kind        ;
wire d${i}_req_uop_int_clamp   ;
wire d${i}_req_uop_b_neg       ; 
wire d${i}_req_uop_a_neg       ; 
wire d${i}_req_uop_acc         ; 
wire [${umma_req_set_id_width}-1:0] d${i}_req_uop_a_set_id    ; 
wire d${i}_req_uop_is_warm_up;
wire [3-1:0] d${i}_req_uop_warm_up_mode;
wire [4-1:0] d${i}_req_uop_uop_index;
wire d${i}_req_uop_b_set_id_nxt;
wire d${i}_req_uop_b_set_id;
";
}
foreach my $i (8..9){
   print"wire d${i}_req_uop_valid;\n";
   print"wire [$mb_address_width-1:0] d${i}_req_uop_d_mb_address;\n";
}

print"
wire uop_req_valid;
wire [$req_uop_b_data_width/2-1:0] uop_req_b_data_n0;
wire [$req_uop_b_data_width/2-1:0] uop_req_b_data_n1;
wire [$req_uop_b_data_width-1:0] uop_req_b_data;
wire [$mb_sfb_buffer_width-1:0] uop_req_sfb_data_column_selected;
wire [$req_uop_sfb_data_width/2-1:0] uop_req_sfb_data_n0;
wire [$req_uop_sfb_data_width/2-1:0] uop_req_sfb_data_n1;
wire [$req_uop_sfb_data_width-1:0] uop_req_sfb_data;
wire [$req_uop_d_data_width/2-1:0] uop_req_d_data_n0;
wire [$req_uop_d_data_width/2-1:0] uop_req_d_data_n1;
wire [$req_uop_d_data_width-1:0] uop_req_d_data;
wire ppu2qppu_req_uop_t uop_req_sideband_data;
wire [$req_uop_phase_cnt_width-1:0] uop_req_phase_cnt;
wire [$req_uop_phase_cnt_width-1:0] uop_req_phase_cnt_tmp_nxt;
wire [$req_uop_phase_cnt_width-1:0] uop_req_phase_cnt_tmp;
wire uop_req_has_new_uop;
wire uop_req_warm_up_cnt_en;
wire [2-1:0] uop_req_warm_up_cnt_nxt;
wire [2-1:0] uop_req_warm_up_cnt;
wire uop_req_warm_up_cnt_last;
wire [3-1:0] uop_req_warm_up_mode;
wire [4-1:0] uop_req_warm_up_index;
wire uop_req_is_warm_up;
wire [5-1:0] uop_req_warm_up_mode0_shift_bits;
wire [5-1:0] uop_req_warm_up_mode1_shift_bits;
wire [5-1:0] uop_req_warm_up_mode2_shift_bits;
wire [5-1:0] uop_req_warm_up_mode3_shift_bits;
wire [5-1:0] uop_req_warm_up_mode4_shift_bits;
wire [32-1:0] uop_req_warm_up_dp_n0_enable;
wire [32-1:0] uop_req_warm_up_dp_n1_enable;
wire uop_req_warm_up_last_cycle;
wire [32-1:0] uop_req_warm_up_dp_n0_enable_nxt;
wire [32-1:0] uop_req_warm_up_dp_n1_enable_nxt;
wire [32-1:0] uop_req_warm_up_dp_n0_enable_flopped;
wire [32-1:0] uop_req_warm_up_dp_n1_enable_flopped;

wire uop_req_wg_cnt; 
wire [${umma_req_meta_sp_sel_width}-1:0] uop_req_sp          ; 
wire [${umma_req_sfb_set_id_width}-1:0] uop_req_sfb_set_id  ; 
wire [${umma_req_sfb_n_width}-1:0] uop_req_sfb_n       ; 
wire [${umma_req_sfb_id_width}-1:0] uop_req_sfb_id      ; 
wire [${umma_req_set_id_width}-1:0] uop_req_sfa_set_id  ; 
wire [${umma_req_sfa_id_width}-1:0] uop_req_sfa_id      ; 
wire [${umma_req_uop_rmask_width}-1:0] uop_req_rmask       ; 
wire [${umma_req_uop_cmask_width}-1:0] uop_req_cmask       ; 
wire [${umma_req_set_id_width}-1:0] uop_req_meta_set_id ; 
wire uop_req_is_last     ; 
wire uop_req_is_dummy     ;
wire [${umma_req_uop_dscale_width}-1:0] uop_req_dscale      ; 
wire [${mb_address_width}-1:0] uop_req_d_mb_address; 
wire uop_req_d_is_half;
wire [${umma_req_bs_width}-1:0] uop_req_bs          ; 
wire uop_req_bs_type     ;
wire [$umma_a_type_width-1:0] uop_req_a_type      ;
wire [$umma_b_type_width-1:0] uop_req_b_type      ;
wire [$umma_d_type_width-1:0] uop_req_d_type      ;
wire [$umma_kind_width-1:0] uop_req_kind        ;
wire uop_req_int_clamp   ;
wire uop_req_b_neg       ; 
wire uop_req_a_neg       ; 
wire uop_req_acc         ; 
wire [${umma_req_set_id_width}-1:0] uop_req_a_set_id    ;
";

print"
//////////////////////////////////////////////////////////////////////////////////////////
//  clk gating
//////////////////////////////////////////////////////////////////////////////////////////

wire wake_up_mma_alu_ctrl = ppu2qppu_req_uop_valid | column_0_rd_back_valid | column_1_rd_back_valid | column_2_rd_back_valid | column_3_rd_back_valid |
                            eu2qppu_mma_ls_req_phase0_valid | eu2qppu_mma_ls_req_phase1_valid | d1_mb_sfb_wr_buffer_en;
wire clk_alu_ctrl;
wire mma_alu_ctrl_clk_gating_disabled = mma_alu_clk_gating_disabled;

GC_MODULE_CLOCK_GATER_SIMPLE_FASTWAKEUP u_mma_alu_ctrl_clk_gater(
    // Outputs
    .clkModule(clk_alu_ctrl),
    // Inputs
    .clk(clk),
    .reset_(reset_),
    .pmReg_DisableModuleClockGatingThisModule(mma_alu_ctrl_clk_gating_disabled),
    .testMode(testMode),
    .idle(gc_qppu_mma_alu_ctrl_idle),
    .WakeUp(wake_up_mma_alu_ctrl)
);

";

print"
// decode input data
";
foreach my $c (0..3){
      print"
assign column${c}_rd_back_client = column_${c}_rd_back_pkt[4-1:1];
assign column${c}_rd_back_last = column_${c}_rd_back_pkt[0];
assign column${c}_rd_back_sfb_valid = column_${c}_rd_back_valid & (column${c}_rd_back_client == 3'd4);
assign column${c}_rd_back_a_valid = column_${c}_rd_back_valid & (column${c}_rd_back_client == 3'd1);
assign column${c}_rd_back_a_data = column_${c}_rd_back_data & {1024{column${c}_rd_back_a_valid}};
assign column${c}_rd_back_meta_valid = column_${c}_rd_back_valid & (column${c}_rd_back_client == 3'd2);
assign column${c}_rd_back_meta_data = column_${c}_rd_back_data & {1024{column${c}_rd_back_meta_valid}};
assign column${c}_rd_back_sfa_valid = column_${c}_rd_back_valid & (column${c}_rd_back_client == 3'd3);
assign column${c}_rd_back_sfa_data = column_${c}_rd_back_data & {1024{column${c}_rd_back_sfa_valid}};
      ";
}
print"
//-----------------------{ Matrix A set buffer --------------------------//
// temperary store the data for the whole column
assign mb_a_wr_buffer_valid = column0_rd_back_a_valid |
                              column1_rd_back_a_valid |
                              column2_rd_back_a_valid |
                              column3_rd_back_a_valid ;
assign {mb_a_wr_buffer_set_id,mb_a_wr_buffer_last,mb_a_wr_buffer_bank_enable,mb_a_wr_buffer_column_id} = mb_a_rd_req_pkt;
assign mb_a_wr_buffer_data = (mb_a_wr_buffer_column_id[1:0] == 2'd3) ? {{256{mb_a_wr_buffer_bank_enable[3]}},{256{mb_a_wr_buffer_bank_enable[2]}},{256{mb_a_wr_buffer_bank_enable[1]}},{256{mb_a_wr_buffer_bank_enable[0]}}} & column3_rd_back_a_data :
                             (mb_a_wr_buffer_column_id[1:0] == 2'd2) ? {{256{mb_a_wr_buffer_bank_enable[3]}},{256{mb_a_wr_buffer_bank_enable[2]}},{256{mb_a_wr_buffer_bank_enable[1]}},{256{mb_a_wr_buffer_bank_enable[0]}}} & column2_rd_back_a_data :
                             (mb_a_wr_buffer_column_id[1:0] == 2'd1) ? {{256{mb_a_wr_buffer_bank_enable[3]}},{256{mb_a_wr_buffer_bank_enable[2]}},{256{mb_a_wr_buffer_bank_enable[1]}},{256{mb_a_wr_buffer_bank_enable[0]}}} & column1_rd_back_a_data :
                                                                       {{256{mb_a_wr_buffer_bank_enable[3]}},{256{mb_a_wr_buffer_bank_enable[2]}},{256{mb_a_wr_buffer_bank_enable[1]}},{256{mb_a_wr_buffer_bank_enable[0]}}} & column0_rd_back_a_data ;

// request from MMA buffer
assign mb_a_wr_cnt_nxt = mb_a_wr_buffer_last ? ${mb_a_wr_cnt_width}'b0 : mb_a_wr_cnt + 1'd1;
",
Dren_Reg("mb_a_wr_counter",[["mb_a_wr_cnt","mb_a_wr_cnt_nxt",$mb_a_wr_cnt_width,"${mb_a_wr_cnt_width}'d0"]],"clk_alu_ctrl","reset_","mb_a_wr_buffer_valid",\%no_declare_output)
,"
// request from CB
assign cb_a_wr_buffer_phase0_valid = eu2qppu_mma_ls_req_phase0_valid & (eu2qppu_mma_ls_req_phase0_client == 1'b0);
assign cb_a_wr_buffer_phase1_valid = eu2qppu_mma_ls_req_phase1_valid & (eu2qppu_mma_ls_req_phase1_client == 1'b0);
assign {cb_a_wr_buffer_phase0_set_id,cb_a_wr_buffer_phase0_lane_id,cb_a_wr_buffer_phase0_column_id} = {eu2qppu_mma_ls_req_phase0_pkt.de.umma_a.set_id,eu2qppu_mma_ls_req_phase0_pkt.de.umma_a.row_id,eu2qppu_mma_ls_req_phase0_pkt.de.umma_a.column_id};
assign {cb_a_wr_buffer_phase1_set_id,cb_a_wr_buffer_phase1_lane_id,cb_a_wr_buffer_phase1_column_id} = {eu2qppu_mma_ls_req_phase1_pkt.de.umma_a.set_id,eu2qppu_mma_ls_req_phase1_pkt.de.umma_a.row_id,eu2qppu_mma_ls_req_phase1_pkt.de.umma_a.column_id};
assign cb_a_wr_buffer_phase0_data = eu2qppu_mma_ls_req_phase0_data;
assign cb_a_wr_buffer_phase1_data = eu2qppu_mma_ls_req_phase1_data;
";
print"
//------------------------ Matrix A set buffer }-------------------------//
";
print"
//-----------------------{ Matrix Meta set buffer -----------------------//
assign mb_meta_wr_buffer_valid = column0_rd_back_meta_valid |
                                 column1_rd_back_meta_valid | 
                                 column2_rd_back_meta_valid |
                                 column3_rd_back_meta_valid ;
assign {mb_meta_wr_buffer_meta_type,mb_meta_wr_buffer_set_id,mb_meta_wr_buffer_last,mb_meta_wr_buffer_bank_enable,mb_meta_wr_buffer_column_id} = mb_meta_rd_req_pkt;
assign mb_meta_wr_buffer_data_org = (mb_meta_wr_buffer_column_id[1:0] == 2'd3) ? {{256{mb_meta_wr_buffer_bank_enable[3]}},{256{mb_meta_wr_buffer_bank_enable[2]}},{256{mb_meta_wr_buffer_bank_enable[1]}},{256{mb_meta_wr_buffer_bank_enable[0]}}} & column3_rd_back_meta_data :
                                    (mb_meta_wr_buffer_column_id[1:0] == 2'd2) ? {{256{mb_meta_wr_buffer_bank_enable[3]}},{256{mb_meta_wr_buffer_bank_enable[2]}},{256{mb_meta_wr_buffer_bank_enable[1]}},{256{mb_meta_wr_buffer_bank_enable[0]}}} & column2_rd_back_meta_data :
                                    (mb_meta_wr_buffer_column_id[1:0] == 2'd1) ? {{256{mb_meta_wr_buffer_bank_enable[3]}},{256{mb_meta_wr_buffer_bank_enable[2]}},{256{mb_meta_wr_buffer_bank_enable[1]}},{256{mb_meta_wr_buffer_bank_enable[0]}}} & column1_rd_back_meta_data :
                                                                                 {{256{mb_meta_wr_buffer_bank_enable[3]}},{256{mb_meta_wr_buffer_bank_enable[2]}},{256{mb_meta_wr_buffer_bank_enable[1]}},{256{mb_meta_wr_buffer_bank_enable[0]}}} & column0_rd_back_meta_data ;
assign mb_meta_wr_buffer_data = mb_meta_wr_buffer_meta_type ? meta_reorder(mb_meta_wr_buffer_data_org) : mb_meta_wr_buffer_data_org;

assign mb_meta_wr_cnt_nxt = mb_meta_wr_buffer_last ? 1'b0 : mb_meta_wr_cnt + 1'b1;
",
Dren_Reg("mb_meta_wr_counter",[["mb_meta_wr_cnt","mb_meta_wr_cnt_nxt",1,"1'd0"]],"clk_alu_ctrl","reset_","mb_meta_wr_buffer_valid",\%no_declare_output)
,"

//------------------------ Matrix Meta set buffer }----------------------//
";

print"
//-----------------------{ Matrix SFA set buffer ------------------------//
assign mb_sfa_wr_buffer_valid = column0_rd_back_sfa_valid |
                                column1_rd_back_sfa_valid | 
                                column2_rd_back_sfa_valid |
                                column3_rd_back_sfa_valid ;
assign {mb_sfa_wr_buffer_set_id,mb_sfa_wr_buffer_bank_enable,mb_sfa_wr_buffer_column_id} = mb_sfa_rd_req_pkt;
assign mb_sfa_wr_buffer_data = (mb_sfa_wr_buffer_column_id[1:0] == 2'd3) ? {{256{mb_sfa_wr_buffer_bank_enable[3]}},{256{mb_sfa_wr_buffer_bank_enable[2]}},{256{mb_sfa_wr_buffer_bank_enable[1]}},{256{mb_sfa_wr_buffer_bank_enable[0]}}} & column3_rd_back_sfa_data :
                               (mb_sfa_wr_buffer_column_id[1:0] == 2'd2) ? {{256{mb_sfa_wr_buffer_bank_enable[3]}},{256{mb_sfa_wr_buffer_bank_enable[2]}},{256{mb_sfa_wr_buffer_bank_enable[1]}},{256{mb_sfa_wr_buffer_bank_enable[0]}}} & column2_rd_back_sfa_data :
                               (mb_sfa_wr_buffer_column_id[1:0] == 2'd1) ? {{256{mb_sfa_wr_buffer_bank_enable[3]}},{256{mb_sfa_wr_buffer_bank_enable[2]}},{256{mb_sfa_wr_buffer_bank_enable[1]}},{256{mb_sfa_wr_buffer_bank_enable[0]}}} & column1_rd_back_sfa_data :
                                                                           {{256{mb_sfa_wr_buffer_bank_enable[3]}},{256{mb_sfa_wr_buffer_bank_enable[2]}},{256{mb_sfa_wr_buffer_bank_enable[1]}},{256{mb_sfa_wr_buffer_bank_enable[0]}}} & column0_rd_back_sfa_data ;

//------------------------ Matrix SFA set buffer }-----------------------//
";
print"
//-----------------------{ Matrix SFB set buffer ------------------------//
assign mb_sfb_wr_buffer_valid = column0_rd_back_sfb_valid |
                                column1_rd_back_sfb_valid | 
                                column2_rd_back_sfb_valid |
                                column3_rd_back_sfb_valid ;
assign {mb_sfb_wr_buffer_set_id,mb_sfb_wr_buffer_bank_enable,mb_sfb_wr_buffer_column_id} = mb_sfb_rd_req_pkt;
assign mb_sfb_wr_buffer_data = (mb_sfb_wr_buffer_column_id[1:0] == 2'd3) ? {{256{mb_sfb_wr_buffer_bank_enable[3]}},{256{mb_sfb_wr_buffer_bank_enable[2]}},{256{mb_sfb_wr_buffer_bank_enable[1]}},{256{mb_sfb_wr_buffer_bank_enable[0]}}} & column_3_rd_back_data :
                               (mb_sfb_wr_buffer_column_id[1:0] == 2'd2) ? {{256{mb_sfb_wr_buffer_bank_enable[3]}},{256{mb_sfb_wr_buffer_bank_enable[2]}},{256{mb_sfb_wr_buffer_bank_enable[1]}},{256{mb_sfb_wr_buffer_bank_enable[0]}}} & column_2_rd_back_data :
                               (mb_sfb_wr_buffer_column_id[1:0] == 2'd1) ? {{256{mb_sfb_wr_buffer_bank_enable[3]}},{256{mb_sfb_wr_buffer_bank_enable[2]}},{256{mb_sfb_wr_buffer_bank_enable[1]}},{256{mb_sfb_wr_buffer_bank_enable[0]}}} & column_1_rd_back_data :
                                                                           {{256{mb_sfb_wr_buffer_bank_enable[3]}},{256{mb_sfb_wr_buffer_bank_enable[2]}},{256{mb_sfb_wr_buffer_bank_enable[1]}},{256{mb_sfb_wr_buffer_bank_enable[0]}}} & column_0_rd_back_data ;
";
print Den_Reg("mb_sfb_wr_buffer_data_register",[["mb_sfb_wr_buffer_data_flopped","mb_sfb_wr_buffer_data",$mma_buffer_data_width],
                                                ["mb_sfb_rd_req_pkt_flopped","mb_sfb_rd_req_pkt",$mb_sfb_rd_req_pkt_width],
                                                ],"clk_alu_ctrl","mb_sfb_wr_buffer_valid",\%no_declare_output);
print Dr_Reg("mb_sfb_wr_buffer_valid_register",[["d1_mb_sfb_wr_buffer_valid","d1_mb_sfb_wr_buffer_valid_nxt",1,"1'b0"]],"clk_alu_ctrl","reset_",\%no_declare_output);
print"
assign d1_mb_sfb_wr_buffer_valid_nxt = d1_mb_sfb_wr_buffer_done ? mb_sfb_wr_buffer_valid : (mb_sfb_wr_buffer_valid | d1_mb_sfb_wr_buffer_valid);
assign d1_mb_sfb_wr_buffer_cnt_nxt = d1_mb_sfb_wr_buffer_done ? ${mb_sfb_buffer_wr_cycle_width}'d0 : d1_mb_sfb_wr_buffer_cnt + ${mb_sfb_buffer_wr_cycle_width}'d1;
";
print Dren_Reg("mb_sfb_wr_counter",[["d1_mb_sfb_wr_buffer_cnt","d1_mb_sfb_wr_buffer_cnt_nxt",$mb_sfb_buffer_wr_cycle_width,"${mb_sfb_buffer_wr_cycle_width}'d0"]],"clk_alu_ctrl","reset_","d1_mb_sfb_wr_buffer_valid",\%no_declare_output);
print"
assign d1_mb_sfb_wr_buffer_done = d1_mb_sfb_wr_buffer_valid & (d1_mb_sfb_wr_buffer_cnt == ${mb_sfb_buffer_wr_cycle_width}'d",$mb_sfb_buffer_wr_cycle_num-1,");
assign {d1_mb_sfb_wr_buffer_set_id,d1_mb_sfb_wr_buffer_bank_enable,d1_mb_sfb_wr_buffer_column_id} = mb_sfb_rd_req_pkt_flopped;
assign d1_mb_sfb_wr_buffer_en = d1_mb_sfb_wr_buffer_valid;
assign d1_mb_sfb_wr_buffer_addr = d1_mb_sfb_wr_buffer_set_id * ${mb_sfb_buffer_wr_cycle_num} + d1_mb_sfb_wr_buffer_cnt;
assign d1_mb_sfb_wr_buffer_data = mb_sfb_wr_buffer_data_flopped[${mb_sfb_buffer_width}*d1_mb_sfb_wr_buffer_cnt+:${mb_sfb_buffer_width}];

gc_${mb_sfb_buffer_depth}x${mb_sfb_buffer_width}_ecc_in_ram_wrapper sfb_buffer(
                           .rData0 (mb_sfb_rd_buffer_data),
                           .rAddr0 (mb_sfb_rd_buffer_addr),
                           .rEn0_  (~mb_sfb_rd_buffer_en),
                           .rclk0  (clk_alu_ctrl),
                           .wAddr0 (d1_mb_sfb_wr_buffer_addr),
                           .wData0 (d1_mb_sfb_wr_buffer_data),
                           .wEn0_  (~d1_mb_sfb_wr_buffer_en),
                           .wclk0  (clk_alu_ctrl),
                           .ECCEN  (ECCEN),
                           /*AUTOINST*/);
";
print"
// SFB buffer read
assign mb_sfb_rd_buffer_en = d2_req_uop_valid & (d2_req_uop_bs != 2'd0);
assign mb_sfb_rd_buffer_addr = d2_req_uop_sfb_set_id * 4 + d2_req_uop_sfb_n;
";
print"`ifdef VIVANTE_ECC_ENABLE \n";
print Den_Reg("mb_sfb_rd_buffer_data_flop_out",[["mb_sfb_rd_buffer_data_flopped","mb_sfb_rd_buffer_data",$mb_sfb_buffer_with_ecc_width],],"clk_alu_ctrl","d3_req_uop_valid",\%no_declare_output);
print"`else \n";
print Den_Reg("mb_sfb_rd_buffer_data_flop_out",[["mb_sfb_rd_buffer_data_flopped","mb_sfb_rd_buffer_data",$mb_sfb_buffer_width],],"clk_alu_ctrl","d3_req_uop_valid",\%no_declare_output);
print"`endif \n";
print"
wire E1_pre;
wire E2_pre;
gc_ram_ecc_${mb_sfb_buffer_width}_out ecc_decoder(
                            .ECCEN(ECCEN),
                            .E1(E1_pre),
                            .E2(E2_pre),
                            .clk(clk_alu_ctrl),
                            .reset_(reset_),
                            .rEn0_pre_(~(d4_req_uop_valid & (d4_req_uop_bs != 2'd0))),
                            .rData0_ram(mb_sfb_rd_buffer_data_flopped),
                            .rData0(mb_sfb_rd_buffer_data_without_ecc)
                            );
";
print Dr_Reg("error_bits_register",[["E1_8","E1_pre",1,"1'd0"],
                                    ["E2_8","E2_pre",1,"1'd0"],],"clk_alu_ctrl","reset_");
print"
//------------------------ Matrix SFB set buffer }-----------------------//

//-----------------------{ Matrix B set buffer --------------------------//
assign {ppu2qppu_b_req_data_last,ppu2qppu_b_req_data} = ppu2qppu_b_req_data_pkt;
assign matrix_b_set_wr_cnt_en = ppu2qppu_b_req_data_valid;
assign matrix_b_set_wr_cnt_nxt = ppu2qppu_b_req_data_last ? ${mb_b_set_cycle_cnt_width}'d0 : (matrix_b_set_wr_cnt + (!matrix_b_set_wr_is_dummy));
assign matrix_b_set_wr_dummy_cnt_en = ppu2qppu_b_req_data_valid;
assign matrix_b_set_wr_dummy_cnt_nxt = ppu2qppu_b_req_data_last ? ${mb_b_set_cycle_cnt_width}'d0 : (matrix_b_set_wr_dummy_cnt + matrix_b_set_wr_is_dummy);
assign matrix_b_set_id_nxt = d0_req_uop_b_has_new_uop_while_processing & matrix_b_wr_done ? matrix_b_set_id_adj : (matrix_b_set_id_adj + ${mb_b_set_id_width}'b1);
assign matrix_b_set_id_cnt_en = matrix_b_set_wr_cnt_en & ppu2qppu_b_req_data_last | d0_req_uop_b_has_new_uop_while_processing & matrix_b_wr_done;
assign matrix_b_has_extra_reg_flag_nxt = ppu2qppu_b_req_data_last ? 1'd1 : 1'd0;
assign matrix_b_has_extra_reg_flag_en = matrix_b_set_wr_cnt_en | matrix_b_set_wr_dummy_cnt_en;
assign matrix_b_set_wr_cnt_adj = matrix_b_set_wr_is_dummy ? matrix_b_set_wr_dummy_cnt : matrix_b_set_wr_cnt;
assign matrix_b_wr_done_en = matrix_b_set_wr_cnt_en | d3_req_uop_valid;
assign matrix_b_wr_done_nxt = d3_req_uop_valid ? 1'b0 : ppu2qppu_b_req_data_last;
assign matrix_b_set_wr_is_dummy = d0_req_uop_valid ? d0_req_uop_is_dummy :
                                  d1_req_uop_valid ? d1_req_uop_is_dummy :
                                  d2_req_uop_valid ? d2_req_uop_is_dummy : d3_req_uop_is_dummy;
",
Dren_Reg("matrix_b_set_wr_counter",[["matrix_b_set_wr_cnt","matrix_b_set_wr_cnt_nxt",$mb_b_set_cycle_cnt_width,"${mb_b_set_cycle_cnt_width}'d0"]],"clk_alu_ctrl","reset_","matrix_b_set_wr_cnt_en",\%no_declare_output),
Dren_Reg("matrix_b_set_wr_dummy_counter",[["matrix_b_set_wr_dummy_cnt","matrix_b_set_wr_dummy_cnt_nxt",$mb_b_set_cycle_cnt_width,"${mb_b_set_cycle_cnt_width}'d0"]],"clk_alu_ctrl","reset_","matrix_b_set_wr_dummy_cnt_en",\%no_declare_output),
Dren_Reg("matrix_b_set_id_register",[["matrix_b_set_id","matrix_b_set_id_nxt",${mb_b_set_id_width},"${mb_b_set_id_width}'d0"]],"clk_alu_ctrl","reset_","matrix_b_set_id_cnt_en",\%no_declare_output),
Dren_Reg("matrix_b_has_extra_register",[["matrix_b_has_extra_reg_flag","matrix_b_has_extra_reg_flag_nxt",1,"1'd1"]],"clk_alu_ctrl","reset_","matrix_b_has_extra_reg_flag_en",\%no_declare_output),
Dren_Reg("matrix_b_wr_done_register",[["matrix_b_wr_done","matrix_b_wr_done_nxt",1,"1'd1"]],"clk_alu_ctrl","reset_","matrix_b_wr_done_en",\%no_declare_output),
"
assign matrix_b_has_extra_reg_flag_adj = matrix_b_has_extra_reg_flag | (d0_req_uop_valid & (d1_req_uop_valid | d2_req_uop_valid | d3_req_uop_valid));
assign matrix_b_set_id_adj = d0_req_uop_b_has_new_uop_while_processing & matrix_b_wr_done ? (matrix_b_set_id - ${mb_b_set_id_width}'d1) : matrix_b_set_id;
";
foreach my $s (0..($mb_b_set_num-1)){
   foreach my $i (0..($mb_b_set_cycle_num-1)){
      foreach my $n (0..7) {
         print Den_Reg("matrix_b_set${s}_row_${n}_reg${i}",[["matrix_b_set${s}_row_${n}_reg${i}_data","matrix_b_set${s}_row_${n}_reg${i}_data_nxt",$mb_b_set_buffer_row_width]],"clk_alu_ctrl","matrix_b_set${s}_row_${n}_reg${i}_en",\%no_declare_output);
         if (($n==7) & ($i==0)) {
            print "assign matrix_b_set${s}_row_${n}_reg${i}_en = matrix_b_set_wr_cnt_en & (matrix_b_set_id_adj == ${s}) & (matrix_b_set_wr_cnt_adj == ${i}) & (~matrix_b_has_extra_reg_flag_adj) | matrix_b_set_wr_cnt_en & (matrix_b_set_id_adj == ${s}) & (matrix_b_set_wr_cnt_adj == ",$i+1,");\n";
            print "assign matrix_b_set${s}_row_${n}_reg${i}_data_nxt = (matrix_b_set_wr_cnt_adj == ",$i+1,") ? matrix_b_set${s}_extra_reg_data : ppu2qppu_b_req_data[${n}*${mb_b_set_buffer_row_width}+:${mb_b_set_buffer_row_width}];\n";
         }
         else{
            print "assign matrix_b_set${s}_row_${n}_reg${i}_en = matrix_b_set_wr_cnt_en & (matrix_b_set_id_adj == ${s}) & (matrix_b_set_wr_cnt_adj == ${i});\n";
            print "assign matrix_b_set${s}_row_${n}_reg${i}_data_nxt = ppu2qppu_b_req_data[${n}*${mb_b_set_buffer_row_width}+:${mb_b_set_buffer_row_width}];\n";
         }
      }
   }
   print"
assign matrix_b_set${s}_extra_reg_en = matrix_b_set_wr_cnt_en & (matrix_b_set_id_adj == ${s}) & (matrix_b_set_wr_cnt_adj == 0) & matrix_b_has_extra_reg_flag_adj;
assign matrix_b_set${s}_extra_reg_data_nxt = ppu2qppu_b_req_data[7*${mb_b_set_buffer_row_width}+:${mb_b_set_buffer_row_width}];\n";
   print Den_Reg("matrix_b_set${s}_extra_reg",[["matrix_b_set${s}_extra_reg_data","matrix_b_set${s}_extra_reg_data_nxt",$mb_b_set_buffer_row_width]],"clk_alu_ctrl","matrix_b_set${s}_extra_reg_en",\%no_declare_output);
}
print"
//------------------------ Matrix B set buffer }-------------------------//

//-----------------------{ Prepare output to alu ------------------------//
// d0----------d1----------d2-----------d3-------------d4----------d5------------d6
// set rd p0---set rd p1---set rd p2----set rd p3----------------------------------
// ------------dp in p0----dp in p1-----dp in p2-------dp in p3--------------------
// d rd p0-----d rd p1 ----d rd p2------d rd p3------------------------------------
// ------------------------d rrb p0-----d rrb p1 ------d rrb p2----d rrb p3--------  // only consider mb flop in no flop out
// -------------------------------------dp d p0--------dp d p1 ----dp d p2-------dp d p3

assign d0_req_uop_valid         = ppu2qppu_req_uop_valid;
assign d0_req_uop_sideband_data = ppu2qppu_req_uop_pkt;
assign d0_req_uop_b_set_id = matrix_b_set_id_adj;
assign d0_req_uop_b_has_new_uop_while_processing = d0_req_uop_valid & (d1_req_uop_valid | d2_req_uop_valid | d3_req_uop_valid);
assign d0_req_uop_is_dummy = d0_req_uop_sideband_data.is_dummy;
`ifdef VIVANTE_DV_DEBUG
wire [6-1:0] d0_req_uop_dbg_uop_id = ppu2qppu_req_uop_pkt.uop_id;
wire [32-1:0] d0_req_uop_dbg_d_mb_address_orig = ppu2qppu_req_uop_pkt.d_mb_address_orig;
wire [$group_number_bit_width-1:0] d0_req_uop_dbg_sg_num = ppu2qppu_req_uop_pkt.sg_num;
wire [2-1:0] d0_req_uop_dbg_qppu_id = ppu2qppu_req_uop_pkt.qppu_id;
wire [2-1:0] d0_req_uop_dbg_instr_cnt = ppu2qppu_req_uop_pkt.instr_cnt;
wire [$pc_width-1:0] d0_req_uop_dbg_PC_plus_one = ppu2qppu_req_uop_pkt.PC_plus_one;
wire d0_req_uop_dbg_ppu_id = ppu2qppu_req_uop_pkt.ppu_id;
`endif
";
foreach my $i (0..6) {
   my $i_p1 = $i + 1;
   print Dr_Reg("d${i_p1}_req_uop_valid_reg",[["d${i_p1}_req_uop_valid","d${i}_req_uop_valid",1,"1'd0"]],"clk_alu_ctrl","reset_",\%no_declare_output);
   print"
gc_den_reg #(\$bits(ppu2qppu_req_uop_t)\)
d${i_p1}_req_uop_sideband_data_reg(
    .out ({d${i_p1}_req_uop_sideband_data}), 
    .clk (clk_alu_ctrl), .reset_(reset_),
    .en  (d${i}_req_uop_valid), 
    .in  ({d${i}_req_uop_sideband_data})
);
   ";
   print Den_Reg("d${i_p1}_req_uop_b_set_id_reg",[["d${i_p1}_req_uop_b_set_id","d${i}_req_uop_b_set_id",1]],"clk_alu_ctrl","d${i}_req_uop_valid",\%no_declare_output);
   print"
assign d${i_p1}_req_uop_wg_cnt       = d${i_p1}_req_uop_sideband_data.wg_cnt       ;
assign d${i_p1}_req_uop_sp           = d${i_p1}_req_uop_sideband_data.sp           ;
assign d${i_p1}_req_uop_sfb_set_id   = d${i_p1}_req_uop_sideband_data.sfb_set_id   ;
assign d${i_p1}_req_uop_sfb_n        = d${i_p1}_req_uop_sideband_data.sfb_n        ;
assign d${i_p1}_req_uop_sfb_id       = d${i_p1}_req_uop_sideband_data.sfb_id       ;
assign d${i_p1}_req_uop_sfa_set_id   = d${i_p1}_req_uop_sideband_data.sfa_set_id   ;
assign d${i_p1}_req_uop_sfa_id       = d${i_p1}_req_uop_sideband_data.sfa_id       ;
assign d${i_p1}_req_uop_rmask        = d${i_p1}_req_uop_sideband_data.rmask        ;
assign d${i_p1}_req_uop_cmask        = d${i_p1}_req_uop_sideband_data.cmask        ;
assign d${i_p1}_req_uop_meta_set_id  = d${i_p1}_req_uop_sideband_data.meta_set_id  ;
assign d${i_p1}_req_uop_is_last      = d${i_p1}_req_uop_sideband_data.is_last      ;
assign d${i_p1}_req_uop_is_dummy     = d${i_p1}_req_uop_sideband_data.is_dummy     ;
assign d${i_p1}_req_uop_dscale       = d${i_p1}_req_uop_sideband_data.dscale       ;
assign d${i_p1}_req_uop_d_mb_address = d${i_p1}_req_uop_sideband_data.d_mb_address ;
assign d${i_p1}_req_uop_d_is_half    = d${i_p1}_req_uop_sideband_data.d_is_half    ;
assign d${i_p1}_req_uop_bs           = d${i_p1}_req_uop_sideband_data.bs           ;
assign d${i_p1}_req_uop_bs_type      = d${i_p1}_req_uop_sideband_data.bs_type      ;
assign d${i_p1}_req_uop_a_type       = d${i_p1}_req_uop_sideband_data.a_type       ;
assign d${i_p1}_req_uop_b_type       = d${i_p1}_req_uop_sideband_data.b_type       ;
assign d${i_p1}_req_uop_d_type       = d${i_p1}_req_uop_sideband_data.d_type       ;
assign d${i_p1}_req_uop_kind         = d${i_p1}_req_uop_sideband_data.kind         ;
assign d${i_p1}_req_uop_int_clamp    = d${i_p1}_req_uop_sideband_data.int_clamp    ;
assign d${i_p1}_req_uop_b_neg        = d${i_p1}_req_uop_sideband_data.b_neg        ;
assign d${i_p1}_req_uop_a_neg        = d${i_p1}_req_uop_sideband_data.a_neg        ;
assign d${i_p1}_req_uop_acc          = d${i_p1}_req_uop_sideband_data.acc          ;
assign d${i_p1}_req_uop_a_set_id     = d${i_p1}_req_uop_sideband_data.a_set_id     ;
assign d${i_p1}_req_uop_is_warm_up   = d${i_p1}_req_uop_sideband_data.is_warm_up   ;
assign d${i_p1}_req_uop_warm_up_mode = d${i_p1}_req_uop_sideband_data.warm_up_mode ;
assign d${i_p1}_req_uop_uop_index    = d${i_p1}_req_uop_sideband_data.uop_index    ;
   ";
}
print"
assign uop_req_valid  = d4_req_uop_valid |
                        d5_req_uop_valid |
                        d6_req_uop_valid |
                        d7_req_uop_valid ;
assign uop_req_has_new_uop = d4_req_uop_valid & (d5_req_uop_valid | d6_req_uop_valid | d7_req_uop_valid);
assign uop_req_phase_cnt_tmp_nxt = uop_req_phase_cnt + 2'd1;
assign uop_req_phase_cnt = uop_req_has_new_uop ? 2'd0 : uop_req_phase_cnt_tmp;
";
print Dren_Reg("uop_req_phase_counter",[["uop_req_phase_cnt_tmp","uop_req_phase_cnt_tmp_nxt",2,"2'd0"]],"clk_alu_ctrl","reset_","uop_req_valid",\%no_declare_output);
print"
assign uop_req_warm_up_cnt_en = (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid & (d4_req_uop_is_warm_up | d5_req_uop_is_warm_up | d6_req_uop_is_warm_up | d7_req_uop_is_warm_up);
assign uop_req_warm_up_cnt_nxt = uop_req_warm_up_cnt_last ? 2'd0 : (uop_req_warm_up_cnt + 2'd1);
assign uop_req_warm_up_cnt_last = (uop_req_warm_up_mode == 3'd4) ? (uop_req_warm_up_cnt == 2'd3) :
                                  (uop_req_warm_up_mode == 3'd3) ? (uop_req_warm_up_cnt == 2'd1) : 
                                                                   (uop_req_warm_up_cnt == 2'd0) ;
";
print Dren_Reg("uop_req_warm_up_counter",[["uop_req_warm_up_cnt","uop_req_warm_up_cnt_nxt",2,"2'd0"]],"clk_alu_ctrl","reset_","uop_req_warm_up_cnt_en",\%no_declare_output);
print"
assign uop_req_warm_up_mode0_shift_bits = uop_req_phase_cnt_tmp[0] * 16;
assign uop_req_warm_up_mode1_shift_bits = uop_req_phase_cnt_tmp * 8;
assign uop_req_warm_up_mode2_shift_bits = uop_req_phase_cnt_tmp * 4 + uop_req_warm_up_index[0] * 16 + uop_req_warm_up_index[3:2];
assign uop_req_warm_up_mode3_shift_bits = uop_req_phase_cnt_tmp[1] * 4 + uop_req_warm_up_cnt * 8 + uop_req_warm_up_index[0] * 16 + uop_req_warm_up_index[3:2];
assign uop_req_warm_up_mode4_shift_bits = uop_req_warm_up_cnt * 4 + uop_req_warm_up_index[0] * 16 + uop_req_warm_up_index[3:2];
assign uop_req_warm_up_dp_n0_enable = uop_req_is_warm_up ? (uop_req_warm_up_mode == 3'd0) & (~uop_req_phase_cnt_tmp[1]) ? (({16'b0,{4{(4'd1 << uop_req_warm_up_index[1:0])}}} << uop_req_warm_up_mode0_shift_bits) | uop_req_warm_up_dp_n0_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd1) & (~uop_req_warm_up_index[0]) ? (({24'b0,{2{(4'd1 << uop_req_warm_up_index[2:1])}}} << uop_req_warm_up_mode1_shift_bits) | uop_req_warm_up_dp_n0_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd2) & (~uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode2_shift_bits) | uop_req_warm_up_dp_n0_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd3) & (~uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode3_shift_bits) | uop_req_warm_up_dp_n0_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd4) & (~uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode4_shift_bits) | uop_req_warm_up_dp_n0_enable_flopped) :
                                                                                                                          uop_req_warm_up_dp_n0_enable_flopped :
                                                           32'hffffffff;
assign uop_req_warm_up_dp_n1_enable = uop_req_is_warm_up ? (uop_req_warm_up_mode == 3'd0) & uop_req_is_warm_up & (uop_req_phase_cnt_tmp[1]) ? (({16'b0,{4{(4'd1 << uop_req_warm_up_index[1:0])}}} << uop_req_warm_up_mode0_shift_bits) | uop_req_warm_up_dp_n1_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd1) & uop_req_is_warm_up & (uop_req_warm_up_index[0]) ? (({24'b0,{2{(4'd1 << uop_req_warm_up_index[2:1])}}} << uop_req_warm_up_mode1_shift_bits) | uop_req_warm_up_dp_n1_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd2) & uop_req_is_warm_up & (uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode2_shift_bits) | uop_req_warm_up_dp_n1_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd3) & uop_req_is_warm_up & (uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode3_shift_bits) | uop_req_warm_up_dp_n1_enable_flopped) :
                                                           (uop_req_warm_up_mode == 3'd4) & uop_req_is_warm_up & (uop_req_warm_up_index[1]) ? ((32'd1 << uop_req_warm_up_mode4_shift_bits) | uop_req_warm_up_dp_n1_enable_flopped) :
                                                                                                                                              uop_req_warm_up_dp_n1_enable_flopped :
                                                           32'hffffffff;
assign uop_req_warm_up_last_cycle = (uop_req_warm_up_mode == 3'd0) & uop_req_is_warm_up ? (uop_req_warm_up_index == 4'd3) & (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid :
                                    (uop_req_warm_up_mode == 3'd1) & uop_req_is_warm_up ? (uop_req_warm_up_index == 4'd7) & (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid :
                                    (uop_req_warm_up_mode == 3'd2) & uop_req_is_warm_up ? (uop_req_warm_up_index == 4'd15) & (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid :
                                    (uop_req_warm_up_mode == 3'd3) & uop_req_is_warm_up ? (uop_req_warm_up_index == 4'd15) & (uop_req_warm_up_cnt == 2'd1) & (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid :
                                                                                          (uop_req_warm_up_index == 4'd15) & (uop_req_warm_up_cnt == 2'd3) & (uop_req_phase_cnt_tmp == 2'd3) & uop_req_valid ;
assign uop_req_warm_up_dp_n0_enable_nxt = uop_req_warm_up_last_cycle ? 32'd0 : uop_req_warm_up_dp_n0_enable;
assign uop_req_warm_up_dp_n1_enable_nxt = uop_req_warm_up_last_cycle ? 32'd0 : uop_req_warm_up_dp_n1_enable;
";
print Dren_Reg("uop_req_warm_up_dp_n0_enable_register",[["uop_req_warm_up_dp_n0_enable_flopped","uop_req_warm_up_dp_n0_enable_nxt",32,"32'd0"]],"clk_alu_ctrl","reset_","uop_req_valid & uop_req_is_warm_up",\%no_declare_output);
print Dren_Reg("uop_req_warm_up_dp_n1_enable_register",[["uop_req_warm_up_dp_n1_enable_flopped","uop_req_warm_up_dp_n1_enable_nxt",32,"32'd0"]],"clk_alu_ctrl","reset_","uop_req_valid & uop_req_is_warm_up",\%no_declare_output);
print"
assign uop_req_sideband_data = d4_req_uop_valid ? d4_req_uop_sideband_data :
                               d5_req_uop_valid ? d5_req_uop_sideband_data :
                               d6_req_uop_valid ? d6_req_uop_sideband_data :
                                                  d7_req_uop_sideband_data ;
                                                  
wire uop_req_b_masked_n0 = d4_req_uop_valid ? d4_req_uop_cmask[0] & d4_req_uop_acc : 
                           d5_req_uop_valid ? d5_req_uop_cmask[2] & d5_req_uop_acc :
                           d6_req_uop_valid ? d6_req_uop_cmask[4] & d6_req_uop_acc :
                           d7_req_uop_valid ? d7_req_uop_cmask[6] & d7_req_uop_acc : 1'b0;
wire uop_req_b_masked_n1 = d4_req_uop_valid ? d4_req_uop_cmask[1] & d4_req_uop_acc : 
                           d5_req_uop_valid ? d5_req_uop_cmask[3] & d5_req_uop_acc :
                           d6_req_uop_valid ? d6_req_uop_cmask[5] & d6_req_uop_acc :
                           d7_req_uop_valid ? d7_req_uop_cmask[7] & d7_req_uop_acc : 1'b0;

assign uop_req_b_data_n0 = uop_req_b_masked_n0 ? ",$req_uop_b_data_width/2,"'d0 :
                           (uop_req_phase_cnt == 2'd0) ? d4_req_uop_b_set_id ? {matrix_b_set1_row_0_reg3_data,matrix_b_set1_row_0_reg2_data,matrix_b_set1_row_0_reg1_data,matrix_b_set1_row_0_reg0_data} :
                                                                               {matrix_b_set0_row_0_reg3_data,matrix_b_set0_row_0_reg2_data,matrix_b_set0_row_0_reg1_data,matrix_b_set0_row_0_reg0_data} :
                           (uop_req_phase_cnt == 2'd1) ? d5_req_uop_b_set_id ? {matrix_b_set1_row_2_reg3_data,matrix_b_set1_row_2_reg2_data,matrix_b_set1_row_2_reg1_data,matrix_b_set1_row_2_reg0_data} :
                                                                               {matrix_b_set0_row_2_reg3_data,matrix_b_set0_row_2_reg2_data,matrix_b_set0_row_2_reg1_data,matrix_b_set0_row_2_reg0_data} :
                           (uop_req_phase_cnt == 2'd2) ? d6_req_uop_b_set_id ? {matrix_b_set1_row_4_reg3_data,matrix_b_set1_row_4_reg2_data,matrix_b_set1_row_4_reg1_data,matrix_b_set1_row_4_reg0_data} :
                                                                               {matrix_b_set0_row_4_reg3_data,matrix_b_set0_row_4_reg2_data,matrix_b_set0_row_4_reg1_data,matrix_b_set0_row_4_reg0_data} :
                                                         d7_req_uop_b_set_id ? {matrix_b_set1_row_6_reg3_data,matrix_b_set1_row_6_reg2_data,matrix_b_set1_row_6_reg1_data,matrix_b_set1_row_6_reg0_data} :
                                                                               {matrix_b_set0_row_6_reg3_data,matrix_b_set0_row_6_reg2_data,matrix_b_set0_row_6_reg1_data,matrix_b_set0_row_6_reg0_data} ;
assign uop_req_b_data_n1 = uop_req_b_masked_n1 ? ",$req_uop_b_data_width/2,"'d0 :
                           (uop_req_phase_cnt == 2'd0) ? d4_req_uop_b_set_id ? {matrix_b_set1_row_1_reg3_data,matrix_b_set1_row_1_reg2_data,matrix_b_set1_row_1_reg1_data,matrix_b_set1_row_1_reg0_data} :
                                                                               {matrix_b_set0_row_1_reg3_data,matrix_b_set0_row_1_reg2_data,matrix_b_set0_row_1_reg1_data,matrix_b_set0_row_1_reg0_data} :
                           (uop_req_phase_cnt == 2'd1) ? d5_req_uop_b_set_id ? {matrix_b_set1_row_3_reg3_data,matrix_b_set1_row_3_reg2_data,matrix_b_set1_row_3_reg1_data,matrix_b_set1_row_3_reg0_data} :
                                                                               {matrix_b_set0_row_3_reg3_data,matrix_b_set0_row_3_reg2_data,matrix_b_set0_row_3_reg1_data,matrix_b_set0_row_3_reg0_data} :
                           (uop_req_phase_cnt == 2'd2) ? d6_req_uop_b_set_id ? {matrix_b_set1_row_5_reg3_data,matrix_b_set1_row_5_reg2_data,matrix_b_set1_row_5_reg1_data,matrix_b_set1_row_5_reg0_data} :
                                                                               {matrix_b_set0_row_5_reg3_data,matrix_b_set0_row_5_reg2_data,matrix_b_set0_row_5_reg1_data,matrix_b_set0_row_5_reg0_data} :
                                                         d7_req_uop_b_set_id ? {matrix_b_set1_row_7_reg3_data,matrix_b_set1_row_7_reg2_data,matrix_b_set1_row_7_reg1_data,matrix_b_set1_row_7_reg0_data} :
                                                                               {matrix_b_set0_row_7_reg3_data,matrix_b_set0_row_7_reg2_data,matrix_b_set0_row_7_reg1_data,matrix_b_set0_row_7_reg0_data} ;
assign uop_req_sfb_data_column_selected = mb_sfb_rd_buffer_data_without_ecc;
assign uop_req_sfb_data_n0 = (uop_req_phase_cnt == 2'd0) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[0*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[0*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[0*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[0*32+d4_req_uop_sfb_id*8+:8]}}  :
                             (uop_req_phase_cnt == 2'd1) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[2*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[2*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[2*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[2*32+d4_req_uop_sfb_id*8+:8]}}  :
                             (uop_req_phase_cnt == 2'd2) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[4*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[4*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[4*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[4*32+d4_req_uop_sfb_id*8+:8]}}  :
                                                           (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[6*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[6*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[6*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[6*32+d4_req_uop_sfb_id*8+:8]}}  ;
assign uop_req_sfb_data_n1 = (uop_req_phase_cnt == 2'd0) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[1*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[1*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[1*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[1*32+d4_req_uop_sfb_id*8+:8]}}  :
                             (uop_req_phase_cnt == 2'd1) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[3*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[3*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[3*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[3*32+d4_req_uop_sfb_id*8+:8]}}  :
                             (uop_req_phase_cnt == 2'd2) ? (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[5*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[5*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[5*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[5*32+d4_req_uop_sfb_id*8+:8]}}  :
                                                           (d4_req_uop_bs == 2'd3) ? {uop_req_sfb_data_column_selected[7*32+:32]} :
                                                           (d4_req_uop_bs == 2'd2) ? {{2{uop_req_sfb_data_column_selected[7*32+d4_req_uop_sfb_id[1]*16+8+:8]}},{2{uop_req_sfb_data_column_selected[7*32+d4_req_uop_sfb_id[1]*16+:8]}}} :
                                                                                     {4{uop_req_sfb_data_column_selected[7*32+d4_req_uop_sfb_id*8+:8]}}  ;
assign uop_req_b_data = {uop_req_b_data_n1,uop_req_b_data_n0};
assign uop_req_sfb_data = {uop_req_sfb_data_n1,uop_req_sfb_data_n0};

";                                                                                   
foreach my $i (7..8){
   my $i_p1 = $i + 1;
   print Dr_Reg("d${i_p1}_req_uop_valid_reg",[["d${i_p1}_req_uop_valid","d${i}_req_uop_valid",1,"1'd0"]],"clk_alu_ctrl","reset_",\%no_declare_output);
   print Den_Reg("d${i_p1}_req_uop_d_mb_address_reg",[["d${i_p1}_req_uop_d_mb_address","d${i}_req_uop_d_mb_address",$mb_address_width]],"clk_alu_ctrl","d${i}_req_uop_valid",\%no_declare_output);
}
print "
// flop the mb rd back data for the read operation is 1 flop earlier
// add this flop is used to fix M2R timing issue
";
print"
assign uop_req_d_data_n0 = d6_req_uop_valid ? (d6_req_uop_d_mb_address[1:0] == 2'd3) ? {column_3_rd_back_data} :
                                              (d6_req_uop_d_mb_address[1:0] == 2'd2) ? {column_2_rd_back_data} :
                                              (d6_req_uop_d_mb_address[1:0] == 2'd1) ? {column_1_rd_back_data} :
                                                                                       {column_0_rd_back_data} :
                           d7_req_uop_valid ? (d7_req_uop_d_mb_address[1:0] == 2'd3) ? {column_1_rd_back_data} :
                                              (d7_req_uop_d_mb_address[1:0] == 2'd2) ? {column_0_rd_back_data} :
                                              (d7_req_uop_d_mb_address[1:0] == 2'd1) ? {column_3_rd_back_data} :
                                                                                       {column_2_rd_back_data} :
                           d8_req_uop_valid ? (d8_req_uop_d_mb_address[1:0] == 2'd3) ? {column_3_rd_back_data} :
                                              (d8_req_uop_d_mb_address[1:0] == 2'd2) ? {column_2_rd_back_data} :
                                              (d8_req_uop_d_mb_address[1:0] == 2'd1) ? {column_1_rd_back_data} :
                                                                                       {column_0_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd3) ? {column_1_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd2) ? {column_0_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd1) ? {column_3_rd_back_data} :
                                                                                       {column_2_rd_back_data} ;

assign uop_req_d_data_n1 = d6_req_uop_valid ? (d6_req_uop_d_mb_address[1:0] == 2'd3) ? {column_0_rd_back_data} :
                                              (d6_req_uop_d_mb_address[1:0] == 2'd2) ? {column_3_rd_back_data} :
                                              (d6_req_uop_d_mb_address[1:0] == 2'd1) ? {column_2_rd_back_data} :
                                                                                       {column_1_rd_back_data} :
                           d7_req_uop_valid ? (d7_req_uop_d_mb_address[1:0] == 2'd3) ? {column_2_rd_back_data} :
                                              (d7_req_uop_d_mb_address[1:0] == 2'd2) ? {column_1_rd_back_data} :
                                              (d7_req_uop_d_mb_address[1:0] == 2'd1) ? {column_0_rd_back_data} :
                                                                                       {column_3_rd_back_data} :
                           d8_req_uop_valid ? (d8_req_uop_d_mb_address[1:0] == 2'd3) ? {column_0_rd_back_data} :
                                              (d8_req_uop_d_mb_address[1:0] == 2'd2) ? {column_3_rd_back_data} :
                                              (d8_req_uop_d_mb_address[1:0] == 2'd1) ? {column_2_rd_back_data} :
                                                                                       {column_1_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd3) ? {column_2_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd2) ? {column_1_rd_back_data} :
                                              (d9_req_uop_d_mb_address[1:0] == 2'd1) ? {column_0_rd_back_data} :
                                                                                       {column_3_rd_back_data} ;
assign uop_req_d_data = {uop_req_d_data_n1,uop_req_d_data_n0};
";
print"
//------------------------ Prepare output to alu }-----------------------//

//-----------------------{ Bypass Uop info til DP done ------------------//
assign uop_req_wg_cnt        = uop_req_sideband_data.wg_cnt       ;
assign uop_req_sp            = uop_req_sideband_data.sp           ;
assign uop_req_sfb_set_id    = uop_req_sideband_data.sfb_set_id   ;
assign uop_req_sfb_n         = uop_req_sideband_data.sfb_n        ;
assign uop_req_sfb_id        = uop_req_sideband_data.sfb_id       ;
assign uop_req_sfa_set_id    = uop_req_sideband_data.sfa_set_id   ;
assign uop_req_sfa_id        = uop_req_sideband_data.sfa_id       ;
assign uop_req_rmask         = uop_req_sideband_data.rmask        ;
assign uop_req_cmask         = uop_req_sideband_data.cmask        ;
assign uop_req_meta_set_id   = uop_req_sideband_data.meta_set_id  ;
assign uop_req_is_last       = uop_req_sideband_data.is_last      ;
assign uop_req_is_dummy      = uop_req_sideband_data.is_dummy     ;
assign uop_req_dscale        = uop_req_sideband_data.dscale       ;
assign uop_req_d_mb_address  = uop_req_sideband_data.d_mb_address ;
assign uop_req_d_is_half     = uop_req_sideband_data.d_is_half    ;
assign uop_req_bs            = uop_req_sideband_data.bs           ;
assign uop_req_bs_type       = uop_req_sideband_data.bs_type      ;
assign uop_req_a_type        = uop_req_sideband_data.a_type       ;
assign uop_req_b_type        = uop_req_sideband_data.b_type       ;
assign uop_req_d_type        = uop_req_sideband_data.d_type       ;
assign uop_req_kind          = uop_req_sideband_data.kind         ;
assign uop_req_int_clamp     = uop_req_sideband_data.int_clamp    ;
assign uop_req_b_neg         = uop_req_sideband_data.b_neg        ;
assign uop_req_a_neg         = uop_req_sideband_data.a_neg        ;
assign uop_req_acc           = uop_req_sideband_data.acc          ;
assign uop_req_a_set_id      = uop_req_sideband_data.a_set_id     ;
assign uop_req_warm_up_mode  = uop_req_sideband_data.warm_up_mode ;
assign uop_req_warm_up_index = uop_req_sideband_data.uop_index    ;
assign uop_req_is_warm_up    = uop_req_sideband_data.is_warm_up   ;

wire [4:0] uop_req_Atype    = (uop_req_kind == 3'd1) & (uop_req_a_type == 3'd2) ? 5'h1  : // TF32
                              (uop_req_kind == 3'd0) & (uop_req_a_type == 3'd0) ? 5'h2  : // FP16
                              (uop_req_kind == 3'd0) & (uop_req_a_type == 3'd1) ? 5'h3  : // BF16
                              (uop_req_kind == 3'd3) & (uop_req_a_type == 3'd1) |
                              (uop_req_kind == 3'd4) & (uop_req_a_type == 3'd1) ? 5'h5  : // SE5M2
                              (uop_req_kind == 3'd3) & (uop_req_a_type == 3'd0) |
                              (uop_req_kind == 3'd4) & (uop_req_a_type == 3'd0) ? 5'h6  : // SE4M3
                              (uop_req_kind == 3'd3) & (uop_req_a_type == 3'd4) |
                              (uop_req_kind == 3'd4) & (uop_req_a_type == 3'd4) ? 5'h14 : // SE3M2
                              (uop_req_kind == 3'd3) & (uop_req_a_type == 3'd3) |
                              (uop_req_kind == 3'd4) & (uop_req_a_type == 3'd3) ? 5'h15 : // SE2M3
                              (uop_req_kind == 3'd3) & (uop_req_a_type == 3'd5) |
                              (uop_req_kind == 3'd4) & (uop_req_a_type == 3'd5) ? 5'h16 : // SE2M1_b8
                              (uop_req_kind == 3'd5) & (uop_req_a_type == 3'd1) ? 5'h17 : // SE2M1 fp4
                              (uop_req_kind == 3'd2) & (uop_req_a_type == 3'd0) ? 5'h8  : // U8
                                                                                  5'hb  ; // S8
wire [4:0] uop_req_Btype    = (uop_req_kind == 3'd1) & (uop_req_b_type == 3'd2) ? 5'h1  : // TF32
                              (uop_req_kind == 3'd0) & (uop_req_b_type == 3'd0) ? 5'h2  : // FP16
                              (uop_req_kind == 3'd0) & (uop_req_b_type == 3'd1) ? 5'h3  : // BF16
                              (uop_req_kind == 3'd3) & (uop_req_b_type == 3'd1) |
                              (uop_req_kind == 3'd4) & (uop_req_b_type == 3'd1) ? 5'h5  : // SE5M2
                              (uop_req_kind == 3'd3) & (uop_req_b_type == 3'd0) |
                              (uop_req_kind == 3'd4) & (uop_req_b_type == 3'd0) ? 5'h6  : // SE4M3
                              (uop_req_kind == 3'd3) & (uop_req_b_type == 3'd4) |
                              (uop_req_kind == 3'd4) & (uop_req_b_type == 3'd4) ? 5'h14 : // SE3M2
                              (uop_req_kind == 3'd3) & (uop_req_b_type == 3'd3) |
                              (uop_req_kind == 3'd4) & (uop_req_b_type == 3'd3) ? 5'h15 : // SE2M3
                              (uop_req_kind == 3'd3) & (uop_req_b_type == 3'd5) |
                              (uop_req_kind == 3'd4) & (uop_req_b_type == 3'd5) ? 5'h16 : // SE2M1_b8
                              (uop_req_kind == 3'd5) & (uop_req_b_type == 3'd1) ? 5'h17 : // SE2M1 fp4
                              (uop_req_kind == 3'd2) & (uop_req_b_type == 3'd0) ? 5'h8  : // U8
                                                                                  5'hb  ; // S8
wire [2:0] uop_req_Ctype    = (uop_req_kind == 3'd1) & (uop_req_d_type == 3'd1) |
                              (uop_req_kind == 3'd0) & (uop_req_d_type == 3'd1) ? 3'h0 : // FP32
                              (uop_req_kind == 3'd0) & (uop_req_d_type == 3'd0) |
                              (uop_req_kind == 3'd3) & (uop_req_d_type == 3'd0) ? 3'h2 : // FP16
                              (uop_req_kind == 3'd2) & (uop_req_d_type == 3'd2) ? 3'h6 : // S32
                              (uop_req_kind == 3'd2) & (uop_req_d_type == 3'd3) ? 3'h3 : // U32
                                                                                  3'h0 ; // FP32
wire       uop_req_MXtype   = (uop_req_bs != 2'd0);
wire       uop_req_MXe4m3   = (~uop_req_bs_type);
wire [${umma_req_meta_sp_sel_width}-1:0] uop_req_sparse   = uop_req_sp;
wire       uop_req_intClamp = uop_req_int_clamp;
wire       uop_req_Atype_is_32bit = (uop_req_Atype == 5'h1);
wire       uop_req_Atype_is_16bit = (uop_req_Atype == 5'h2) | (uop_req_Atype == 5'h3);
wire       uop_req_meta_type      = (uop_req_Atype_is_32bit | uop_req_Atype_is_16bit); // type == 0: 4/8bit; type == 1: 16/32bit
wire       uop_req_is_high_half = uop_req_d_is_half & (uop_req_d_mb_address[16+:5] == 5'd16);
wire       uop_req_is_low_half = uop_req_d_is_half & (uop_req_d_mb_address[16+:5] == 5'd0);
wire       uop_req_acc_en   = uop_req_acc;

wire uop_req_stage0_enable = uop_req_valid;
wire [32-1:0] uop_req_stage0_dp_n0_enable = uop_req_warm_up_dp_n0_enable;
wire [32-1:0] uop_req_stage0_dp_n1_enable = uop_req_warm_up_dp_n1_enable;
wire uop_req_discard_output = uop_req_is_dummy | uop_req_is_warm_up;
wire [$mma_alu_uop_sideband_pkt_width-1:0] uop_req_stage0_bypass_data= {uop_req_phase_cnt     ,
                                                                        uop_req_acc           ,
                                                                        uop_req_wg_cnt        ,
                                                                        uop_req_rmask         ,
                                                                        uop_req_cmask         ,
                                                                        uop_req_is_last       ,
                                                                        uop_req_discard_output,
                                                                        uop_req_d_mb_address  ,
                                                                        uop_req_d_is_half     };
wire uop_req_stage0_acc_en = uop_req_acc_en;
wire [$umma_req_uop_dscale_width-1:0] uop_req_stage0_dscale = uop_req_dscale;
";
foreach my $i (0..6){
   my $i_p1 = $i + 1;
   print Dr_Reg("uop_req_stage${i_p1}_enable_reg",[["uop_req_stage${i_p1}_enable","uop_req_stage${i}_enable",1,"1'd0"]],"clk_alu_ctrl","reset_");
   print Den_Reg("uop_req_stage${i_p1}_dp_n0_enable_reg",[["uop_req_stage${i_p1}_dp_n0_enable","uop_req_stage${i}_dp_n0_enable",32,"32'd0"]],"clk_alu_ctrl","uop_req_stage${i}_enable");
   print Den_Reg("uop_req_stage${i_p1}_dp_n1_enable_reg",[["uop_req_stage${i_p1}_dp_n1_enable","uop_req_stage${i}_dp_n1_enable",32,"32'd0"]],"clk_alu_ctrl","uop_req_stage${i}_enable");
   print Den_Reg("uop_req_stage${i_p1}_bypass_data_reg",[["uop_req_stage${i_p1}_bypass_data","uop_req_stage${i}_bypass_data",$mma_alu_uop_sideband_pkt_width]],"clk_alu_ctrl","uop_req_stage${i}_enable");
}
print Den_Reg("uop_req_stage1_d_related_info_reg",[["uop_req_stage1_acc_en","uop_req_stage0_acc_en",1],
                                                   ["uop_req_stage1_dscale","uop_req_stage0_dscale",$umma_req_uop_dscale_width],
                                                   ],"clk_alu_ctrl","uop_req_stage0_enable");
print Den_Reg("uop_req_stage2_d_related_info_reg",[["uop_req_stage2_acc_en","uop_req_stage1_acc_en",1],
                                                   ["uop_req_stage2_dscale","uop_req_stage1_dscale",$umma_req_uop_dscale_width],
                                                   ],"clk_alu_ctrl","uop_req_stage1_enable");                                                
# DP output stage
print"
// flop3 decoding
wire [2-1:0] uop_req_stage4_phase_cnt = uop_req_stage4_bypass_data[$mma_alu_uop_sideband_pkt_width-1-:2];
wire [${mb_address_width}-1:0] uop_req_stage4_d_mb_address = uop_req_stage4_bypass_data[1+:$mb_address_width];
wire [${umma_req_uop_cmask_width}-1:0] uop_req_stage4_cmask = uop_req_stage4_bypass_data[1+$mb_address_width+1+1+:$umma_req_uop_cmask_width];
wire [${umma_req_uop_rmask_width}-1:0] uop_req_stage4_rmask = uop_req_stage4_bypass_data[1+$mb_address_width+1+1+$umma_req_uop_cmask_width+:$umma_req_uop_rmask_width];
wire uop_req_stage4_discard_output = uop_req_stage4_bypass_data[1+$mb_address_width+:1];
wire uop_req_stage4_d_is_half = uop_req_stage4_bypass_data[0];

// prepare for d write mb check for mbshift in flop 6
wire uop_req_stage4_d_column_maksed_n0 = uop_req_stage4_cmask[uop_req_stage4_phase_cnt*2+:1];
wire uop_req_stage4_d_column_maksed_n1 = uop_req_stage4_cmask[uop_req_stage4_phase_cnt*2+1+:1];
wire [$mb_column_address_width-1:0] uop_req_stage4_d_column_local_n0 = uop_req_stage4_d_mb_address[$mb_column_address_width-1:0] + uop_req_stage4_phase_cnt * 2;
wire [$mb_column_address_width-1:0] uop_req_stage4_d_column_local_n1 = uop_req_stage4_d_column_local_n0 + ${mb_column_address_width}'d1;
wire uop_req_stage4_d_lo_half_en = uop_req_stage4_d_is_half ? (uop_req_stage4_d_mb_address[$mb_column_address_width+:5] == 5'd0) : 1'b1;
wire uop_req_stage4_d_hi_half_en = uop_req_stage4_d_is_half ? (uop_req_stage4_d_mb_address[$mb_column_address_width+:5] == 5'd16): 1'b1;
wire uop_req_stage4_d_row_not_all_maksed = |((~uop_req_stage4_rmask) & {{16{uop_req_stage4_d_hi_half_en}},{16{uop_req_stage4_d_lo_half_en}}});
";
foreach my $c (0..3){
   print"
assign mbe2mfe_mbshift_wr_column${c}_ready = (~((uop_req_stage4_d_column_local_n0[1:0] == $c) & uop_req_stage4_enable & (~uop_req_stage4_d_column_maksed_n0) & uop_req_stage4_d_row_not_all_maksed & (~uop_req_stage4_discard_output) |
                                                (uop_req_stage4_d_column_local_n1[1:0] == $c) & uop_req_stage4_enable & (~uop_req_stage4_d_column_maksed_n1) & uop_req_stage4_d_row_not_all_maksed & (~uop_req_stage4_discard_output) ));
   ";
}

print"
// flop 6 decoding
wire [2-1:0] uop_req_stage7_phase_cnt;
wire uop_req_stage7_wg_cnt      ; 
wire uop_req_stage7_acc         ;
wire [${umma_req_uop_rmask_width}-1:0] uop_req_stage7_rmask       ; 
wire [${umma_req_uop_cmask_width}-1:0] uop_req_stage7_cmask       ; 
wire uop_req_stage7_is_last     ; 
wire uop_req_stage7_discard_output    ;
wire [${mb_address_width}-1:0] uop_req_stage7_d_mb_address; 
wire uop_req_stage7_d_is_half;

assign {uop_req_stage7_phase_cnt,
        uop_req_stage7_acc      ,
        uop_req_stage7_wg_cnt,
        uop_req_stage7_rmask       ,
        uop_req_stage7_cmask       ,
        uop_req_stage7_is_last,
        uop_req_stage7_discard_output,
        uop_req_stage7_d_mb_address,
        uop_req_stage7_d_is_half
    } = uop_req_stage7_bypass_data;

// prepare for d data output in flop 8
wire uop_req_stage7_d_column_tie0_n0 = (uop_req_stage7_phase_cnt == 2'd0) ? uop_req_stage7_cmask[0] & (~uop_req_stage7_acc) : 
                                       (uop_req_stage7_phase_cnt == 2'd1) ? uop_req_stage7_cmask[2] & (~uop_req_stage7_acc) :
                                       (uop_req_stage7_phase_cnt == 2'd2) ? uop_req_stage7_cmask[4] & (~uop_req_stage7_acc) :
                                       (uop_req_stage7_phase_cnt == 2'd3) ? uop_req_stage7_cmask[6] & (~uop_req_stage7_acc) : 1'b0;
wire uop_req_stage7_d_column_tie0_n1 = (uop_req_stage7_phase_cnt == 2'd0) ? uop_req_stage7_cmask[1] & (~uop_req_stage7_acc) : 
                                       (uop_req_stage7_phase_cnt == 2'd1) ? uop_req_stage7_cmask[3] & (~uop_req_stage7_acc) :
                                       (uop_req_stage7_phase_cnt == 2'd2) ? uop_req_stage7_cmask[5] & (~uop_req_stage7_acc) :
                                       (uop_req_stage7_phase_cnt == 2'd3) ? uop_req_stage7_cmask[7] & (~uop_req_stage7_acc) : 1'b0;

wire [$mb_column_address_width-1:0] uop_req_stage7_d_column_local_n0 = uop_req_stage7_d_mb_address[$mb_column_address_width-1:0] + uop_req_stage7_phase_cnt * 2;
wire [$mb_column_address_width-1:0] uop_req_stage7_d_column_local_n1 = uop_req_stage7_d_column_local_n0 + ${mb_column_address_width}'d1;
wire uop_req_stage7_d_lo_half_en = uop_req_stage7_d_is_half ? (uop_req_stage7_d_mb_address[$mb_column_address_width+:5] == 5'd0) : 1'b1;
wire uop_req_stage7_d_hi_half_en = uop_req_stage7_d_is_half ? (uop_req_stage7_d_mb_address[$mb_column_address_width+:5] == 5'd16): 1'b1;
wire uop_req_stage7_d_row_not_all_maksed = |((~uop_req_stage7_rmask) & {{16{uop_req_stage7_d_hi_half_en}},{16{uop_req_stage7_d_lo_half_en}}});
wire uop_req_stage7_d_discard_output = uop_req_stage7_discard_output;
";

foreach my $n (0..1){
   print"
assign mbe2mfe_inst_umma_d_n${n}_valid = dp_out_valid & uop_req_stage7_d_row_not_all_maksed & (~uop_req_stage7_d_discard_output); 
assign mbe2mfe_inst_umma_d_n${n}_data = uop_req_stage7_d_column_tie0_n${n} ? 1024'd0 : 
                                        {dp31_${n}_out,
                                         dp30_${n}_out,
                                         dp29_${n}_out,
                                         dp28_${n}_out,
                                         dp27_${n}_out,
                                         dp26_${n}_out,
                                         dp25_${n}_out,
                                         dp24_${n}_out,
                                         dp23_${n}_out,
                                         dp22_${n}_out,
                                         dp21_${n}_out,
                                         dp20_${n}_out,
                                         dp19_${n}_out,
                                         dp18_${n}_out,
                                         dp17_${n}_out,
                                         dp16_${n}_out,
                                         dp15_${n}_out,
                                         dp14_${n}_out,
                                         dp13_${n}_out,
                                         dp12_${n}_out,
                                         dp11_${n}_out,
                                         dp10_${n}_out,
                                         dp9_${n}_out,
                                         dp8_${n}_out,
                                         dp7_${n}_out,
                                         dp6_${n}_out,
                                         dp5_${n}_out,
                                         dp4_${n}_out,
                                         dp3_${n}_out,
                                         dp2_${n}_out,
                                         dp1_${n}_out,
                                         dp0_${n}_out};
assign mbe2mfe_inst_umma_d_n${n}_addr = uop_req_stage7_d_column_local_n",$n,"[2+:7];
assign mbe2mfe_inst_umma_d_n${n}_mask = ((~uop_req_stage7_rmask) & {{16{uop_req_stage7_d_hi_half_en}},{16{uop_req_stage7_d_lo_half_en}}});
assign mbe2mfe_inst_umma_d_n${n}_column_id = uop_req_stage7_d_column_local_n",$n,"[0+:2] ;
";
}
print"
wire qppu2ppu_umma_uop_done_pre = dp_out_valid & (uop_req_stage7_phase_cnt == 2'd3) & (~uop_req_stage7_d_discard_output);
wire qppu2ppu_umma_wg_cnt_pre = uop_req_stage7_wg_cnt;
wire qppu2ppu_umma_uop_is_last_pre = uop_req_stage7_is_last;
",
Dr_Reg("qppu2ppu_umma_uop_done_flop_out",[["qppu2ppu_umma_uop_done","qppu2ppu_umma_uop_done_pre",1,"1'd0"]],"clk_alu_ctrl","reset_",\%no_declare_output),
Dren_Reg("qppu2ppu_umma_wg_cnt_flop_out",[["qppu2ppu_umma_wg_cnt","qppu2ppu_umma_wg_cnt_pre",1,"1'd0"],
                                          ["qppu2ppu_umma_uop_is_last","qppu2ppu_umma_uop_is_last_pre",1,"1'd0"],
                                         ],"clk_alu_ctrl","reset_","qppu2ppu_umma_uop_done_pre",\%no_declare_output)
,"

`ifdef VIVANTE_DV_DEBUG
// debug signals bypass
";
foreach my $i (0..13) {
   my $i_p1 = $i + 1;
   print"
wire [6-1:0] d${i_p1}_req_uop_dbg_uop_id;
wire [32-1:0] d${i_p1}_req_uop_dbg_d_mb_address_orig;
wire [$group_number_bit_width-1:0] d${i_p1}_req_uop_dbg_sg_num;
wire [2-1:0] d${i_p1}_req_uop_dbg_qppu_id;
wire [2-1:0] d${i_p1}_req_uop_dbg_instr_cnt;
wire [$pc_width-1:0] d${i_p1}_req_uop_dbg_PC_plus_one;
wire d${i_p1}_req_uop_dbg_ppu_id;
gc_dr_reg #(6+32+$group_number_bit_width+2+2+$pc_width+1, {6'd0, 32'd0, ${group_number_bit_width}'d0, 2'd0, 2'd0, ${pc_width}'d0,1'd0})
d${i_p1}_uop_req_dbg_reg(
    .out ({d${i_p1}_req_uop_dbg_uop_id, d${i_p1}_req_uop_dbg_d_mb_address_orig, d${i_p1}_req_uop_dbg_sg_num, d${i_p1}_req_uop_dbg_qppu_id, d${i_p1}_req_uop_dbg_instr_cnt, d${i_p1}_req_uop_dbg_PC_plus_one,d${i_p1}_req_uop_dbg_ppu_id}), 
    .clk (clk_alu_ctrl), .reset_(reset_), 
    .in  ({d${i}_req_uop_dbg_uop_id, d${i}_req_uop_dbg_d_mb_address_orig, d${i}_req_uop_dbg_sg_num, d${i}_req_uop_dbg_qppu_id, d${i}_req_uop_dbg_instr_cnt, d${i}_req_uop_dbg_PC_plus_one,d${i}_req_uop_dbg_ppu_id})
);";
}
print"
wire [2-1:0] dbg_mb_wr_uop_phase = uop_req_stage7_phase_cnt;
wire [6-1:0] req_uop_dbg_uop_id = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_uop_id : 
                                  (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_uop_id :
                                  (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_uop_id :
                                                                  d14_req_uop_dbg_uop_id ;
wire [32-1:0] req_uop_dbg_d_mb_address_orig = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_d_mb_address_orig : 
                                              (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_d_mb_address_orig :
                                              (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_d_mb_address_orig :
                                                                              d14_req_uop_dbg_d_mb_address_orig ;
wire [$group_number_bit_width-1:0] req_uop_dbg_sg_num = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_sg_num : 
                                                        (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_sg_num :
                                                        (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_sg_num :
                                                                                        d14_req_uop_dbg_sg_num ;
wire [2-1:0] req_uop_dbg_qppu_id = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_qppu_id : 
                                   (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_qppu_id :
                                   (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_qppu_id :
                                                                   d14_req_uop_dbg_qppu_id ;
wire [2-1:0] req_uop_dbg_instr_cnt = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_instr_cnt : 
                                     (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_instr_cnt :
                                     (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_instr_cnt :
                                                                     d14_req_uop_dbg_instr_cnt ;
wire [$pc_width-1:0] req_uop_dbg_PC_plus_one = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_PC_plus_one : 
                                               (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_PC_plus_one :
                                               (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_PC_plus_one :
                                                                               d14_req_uop_dbg_PC_plus_one ;
wire req_uop_dbg_ppu_id = (dbg_mb_wr_uop_phase == 2'd0) ? d11_req_uop_dbg_ppu_id : 
                          (dbg_mb_wr_uop_phase == 2'd1) ? d12_req_uop_dbg_ppu_id :
                          (dbg_mb_wr_uop_phase == 2'd2) ? d13_req_uop_dbg_ppu_id :
                                                          d14_req_uop_dbg_ppu_id ;
// debug signals for d address
wire [$mb_column_address_width-1:0] dbg_mb_wr_global_address_n0 = uop_req_stage7_d_column_local_n0;
wire [$mb_column_address_width-1:0] dbg_mb_wr_global_address_n1 = uop_req_stage7_d_column_local_n1;
wire [$mb_column_address_width-1:0] dbg_mb_wr_local_address_n0 = uop_req_stage7_d_column_local_n0 - req_uop_dbg_d_mb_address_orig;
wire [$mb_column_address_width-1:0] dbg_mb_wr_local_address_n1 = uop_req_stage7_d_column_local_n1 - req_uop_dbg_d_mb_address_orig;
wire [$mb_column_address_width-1:0] dbg_mb_column0_wr_local_addr = (mbe2mfe_inst_umma_d_n1_column_id == 2'd0) ? dbg_mb_wr_local_address_n1 : dbg_mb_wr_local_address_n0;
wire [$mb_column_address_width-1:0] dbg_mb_column1_wr_local_addr = (mbe2mfe_inst_umma_d_n1_column_id == 2'd1) ? dbg_mb_wr_local_address_n1 : dbg_mb_wr_local_address_n0;
wire [$mb_column_address_width-1:0] dbg_mb_column2_wr_local_addr = (mbe2mfe_inst_umma_d_n1_column_id == 2'd2) ? dbg_mb_wr_local_address_n1 : dbg_mb_wr_local_address_n0;
wire [$mb_column_address_width-1:0] dbg_mb_column3_wr_local_addr = (mbe2mfe_inst_umma_d_n1_column_id == 2'd3) ? dbg_mb_wr_local_address_n1 : dbg_mb_wr_local_address_n0;
wire dbg_mb_wr_uop_is_last = uop_req_stage7_is_last & (uop_req_stage7_phase_cnt == 2'd3);
wire dbg_mb_wr_wg_cnt = uop_req_stage7_wg_cnt;
";
print"
`endif
//------------------------ Bypass Uop info til DP done }-----------------//

//-----------------------{ Generate Idle signal -------------------------//
wire gc_qppu_mma_alu_ctrl_idle = (~column_0_rd_back_valid)
                               & (~column_1_rd_back_valid)
                               & (~column_2_rd_back_valid)
                               & (~column_3_rd_back_valid)
                               & (~d1_mb_sfb_wr_buffer_valid)
                               & (~mb_sfb_rd_buffer_en)
                               & (~d1_mb_sfb_wr_buffer_en)
                               & (~d0_req_uop_valid)
                               & (~d1_req_uop_valid)
                               & (~d2_req_uop_valid)
                               & (~d3_req_uop_valid)
                               & (~d4_req_uop_valid)
                               & (~d5_req_uop_valid)
                               & (~d6_req_uop_valid)
                               & (~d7_req_uop_valid)
                               & (~d8_req_uop_valid)
                               & (~d9_req_uop_valid)
                               & (~uop_req_stage0_enable)
                               & (~uop_req_stage1_enable)
                               & (~uop_req_stage2_enable)
                               & (~uop_req_stage3_enable)
                               & (~uop_req_stage4_enable)
                               & (~uop_req_stage5_enable)
                               & (~uop_req_stage6_enable)
                               & (~uop_req_stage7_enable);
                              
//------------------------ Generate Idle signal }------------------------//
";
print"
function [256*4-1:0] meta_reorder;
input [256*4-1:0] in_data;
begin 
    meta_reorder = {in_data[512*1+32*15+16*1+:16],in_data[512*1+32*7+16*1+:16],
                    in_data[512*1+32*14+16*1+:16],in_data[512*1+32*6+16*1+:16],
                    in_data[512*1+32*13+16*1+:16],in_data[512*1+32*5+16*1+:16],
                    in_data[512*1+32*12+16*1+:16],in_data[512*1+32*4+16*1+:16],
                    in_data[512*1+32*11+16*1+:16],in_data[512*1+32*3+16*1+:16],
                    in_data[512*1+32*10+16*1+:16],in_data[512*1+32*2+16*1+:16],
                    in_data[512*1+32*9 +16*1+:16],in_data[512*1+32*1+16*1+:16],
                    in_data[512*1+32*8 +16*1+:16],in_data[512*1+32*0+16*1+:16],
                    in_data[512*1+32*15+16*0+:16],in_data[512*1+32*7+16*0+:16],
                    in_data[512*1+32*14+16*0+:16],in_data[512*1+32*6+16*0+:16],
                    in_data[512*1+32*13+16*0+:16],in_data[512*1+32*5+16*0+:16],
                    in_data[512*1+32*12+16*0+:16],in_data[512*1+32*4+16*0+:16],
                    in_data[512*1+32*11+16*0+:16],in_data[512*1+32*3+16*0+:16],
                    in_data[512*1+32*10+16*0+:16],in_data[512*1+32*2+16*0+:16],
                    in_data[512*1+32*9 +16*0+:16],in_data[512*1+32*1+16*0+:16],
                    in_data[512*1+32*8 +16*0+:16],in_data[512*1+32*0+16*0+:16],
                    in_data[512*0+32*15+16*1+:16],in_data[512*0+32*7+16*1+:16],
                    in_data[512*0+32*14+16*1+:16],in_data[512*0+32*6+16*1+:16],
                    in_data[512*0+32*13+16*1+:16],in_data[512*0+32*5+16*1+:16],
                    in_data[512*0+32*12+16*1+:16],in_data[512*0+32*4+16*1+:16],
                    in_data[512*0+32*11+16*1+:16],in_data[512*0+32*3+16*1+:16],
                    in_data[512*0+32*10+16*1+:16],in_data[512*0+32*2+16*1+:16],
                    in_data[512*0+32*9 +16*1+:16],in_data[512*0+32*1+16*1+:16],
                    in_data[512*0+32*8 +16*1+:16],in_data[512*0+32*0+16*1+:16],
                    in_data[512*0+32*15+16*0+:16],in_data[512*0+32*7+16*0+:16],
                    in_data[512*0+32*14+16*0+:16],in_data[512*0+32*6+16*0+:16],
                    in_data[512*0+32*13+16*0+:16],in_data[512*0+32*5+16*0+:16],
                    in_data[512*0+32*12+16*0+:16],in_data[512*0+32*4+16*0+:16],
                    in_data[512*0+32*11+16*0+:16],in_data[512*0+32*3+16*0+:16],
                    in_data[512*0+32*10+16*0+:16],in_data[512*0+32*2+16*0+:16],
                    in_data[512*0+32*9 +16*0+:16],in_data[512*0+32*1+16*0+:16],
                    in_data[512*0+32*8 +16*0+:16],in_data[512*0+32*0+16*0+:16]};
end
endfunction

function [$mb_sfa_set_buffer_width-1:0] sfa_data_sel;
input [$mb_sfa_set_buffer_width-1:0] in_sfa_data;
input [2-1:0] in_sfa_id;
input [2-1:0] in_bs_mode;
begin 
    sfa_data_sel = (in_bs_mode == 2'd3) ? in_sfa_data :
                   (in_bs_mode == 2'd2) ? {16'd0,in_sfa_data[32*31+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*30+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*29+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*28+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*27+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*26+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*25+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*24+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*23+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*22+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*21+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*20+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*19+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*18+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*17+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*16+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*15+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*14+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*13+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*12+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*11+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*10+in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*9 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*8 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*7 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*6 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*5 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*4 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*3 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*2 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*1 +in_sfa_id*8+:16],
                                           16'd0,in_sfa_data[32*0 +in_sfa_id*8+:16]} :
                   (in_bs_mode == 2'd1) ? {24'd0,in_sfa_data[32*31+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*30+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*29+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*28+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*27+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*26+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*25+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*24+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*23+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*22+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*21+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*20+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*19+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*18+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*17+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*16+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*15+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*14+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*13+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*12+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*11+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*10+in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*9 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*8 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*7 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*6 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*5 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*4 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*3 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*2 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*1 +in_sfa_id*8+:8],
                                           24'd0,in_sfa_data[32*0 +in_sfa_id*8+:8]} : ${mma_buffer_data_width}'b0;
end

endfunction
";
print"
endmodule
";

print Standard_Footer();

