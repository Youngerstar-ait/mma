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

my $module_name="gc_qppu_mma_alu_top";
my %no_declare_output = ("declare_output"=>0);
my $aqarch = $ENV{AQARCH};
my $ppus_interface_csv_path = "${aqarch}/chip/interface/ppus";
my $qppu_interface_csv_path = "${aqarch}/chip/interface/qppu";
print "
module ${module_name} (
/*AUTOARG*/);
";
print"
`include \"qppu_exe_top.svh\"

input clk;
input reset_;
output idle_mma_alu_top;
input testMode;
input [16-1:0] GC_CONTROL;
input [32-1:0] mcReg_registerTimingControl;
input ECCEN;
input mma_alu_clk_gating_disabled;
input mma_alu_clk_gating_disabled_dp;
output E1_8;
output E2_8;
";
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "PPUMMA", "TENSORFE_UOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "PPUMMA", "TENSORFE_UMMA_INST_DONE");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "TENSORFE", "TENSORBE_TOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 3, "TENSORFE_MB", "TENSORBE_TOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_B_DATA", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 1, 1, "THREADEU", "TENSORBE_TOP");
print"
///////////////////////////////////////
// Auto Wire
//////////////////////////////////////
/*AUTOWIRE*/
";
foreach my $i (0..31){
   print"wire [32-1:0] dp${i}_0_out;\n";
   print"wire [32-1:0] dp${i}_1_out;\n";
}
foreach my $i (0..7){
   print"wire dp8_${i}_out_valid;\n";
   print"wire gc_qppu_mma_alu_8dp_${i}_idle;\n";
}
print Dr_Reg("ppu2qppu_req_uop_valid_flop_in",[["ppu2qppu_req_uop_valid_flopped","ppu2qppu_req_uop_valid",1,"1'd0"]],"clk","reset_");
print "
wire ppu2qppu_req_uop_t ppu2qppu_req_uop_pkt_flopped;
gc_den_reg #(\$bits(ppu2qppu_req_uop_t)\)
ppu2qppu_req_uop_pkt_flop_in(
    .out ({ppu2qppu_req_uop_pkt_flopped}), 
    .clk (clk), .reset_(reset_),
    .en  (ppu2qppu_req_uop_valid), 
    .in  ({ppu2qppu_req_uop_pkt})
);
";
print Dr_Reg("ppu2qppu_b_req_data_valid_flop_in",[["ppu2qppu_b_req_data_valid_flopped","ppu2qppu_b_req_data_valid",1,"1'd0"]],"clk","reset_");
print Dren_Reg("ppu2qppu_b_req_data_flop_in",[["ppu2qppu_b_req_data_pkt_flopped","ppu2qppu_b_req_data_pkt",1025,"1025'd0"]],"clk","reset_","ppu2qppu_b_req_data_valid");
print"wire dp_out_valid = dp8_0_out_valid | dp8_1_out_valid | dp8_2_out_valid | dp8_3_out_valid | dp8_4_out_valid | dp8_5_out_valid | dp8_6_out_valid | dp8_7_out_valid;\n";
print"
gc_qppu_mma_alu_ctrl alu_ctrl(
                    .ppu2qppu_req_uop_valid(ppu2qppu_req_uop_valid_flopped),
                    .ppu2qppu_req_uop_pkt(ppu2qppu_req_uop_pkt_flopped),
                    .ppu2qppu_b_req_data_valid(ppu2qppu_b_req_data_valid_flopped),
					.ppu2qppu_b_req_data_pkt(ppu2qppu_b_req_data_pkt_flopped),
/*AUTOINST*/);
";
foreach my $i (0..3){
   print"
gc_qppu_mma_alu_8dp_wrapper dp8_${i}_wrapper(
                    .mb_a_wr_buffer_data(mb_a_wr_buffer_data[${i}*128+:128]),
                    .mb_meta_wr_buffer_data(mb_meta_wr_buffer_data[${i}*128+:128]),
                    .mb_sfa_wr_buffer_data(mb_sfa_wr_buffer_data[${i}*128+:128]),
                    .uop_req_half_mask(uop_req_is_high_half),
                    .uop_req_d_data({uop_req_d_data[1024+128*${i}+:128],uop_req_d_data[128*${i}+:128]}),
                    .dp_out_valid(dp8_${i}_out_valid),
                    .dp0_0_out(dp",$i*4+0,"_0_out),
                    .dp1_0_out(dp",$i*4+1,"_0_out),
                    .dp2_0_out(dp",$i*4+2,"_0_out),
                    .dp3_0_out(dp",$i*4+3,"_0_out),
                    .dp0_1_out(dp",$i*4+0,"_1_out),
                    .dp1_1_out(dp",$i*4+1,"_1_out),
                    .dp2_1_out(dp",$i*4+2,"_1_out),
                    .dp3_1_out(dp",$i*4+3,"_1_out),
                    .uop_req_stage0_dp_n0_enable(uop_req_stage0_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage1_dp_n0_enable(uop_req_stage1_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage2_dp_n0_enable(uop_req_stage2_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage3_dp_n0_enable(uop_req_stage3_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage4_dp_n0_enable(uop_req_stage4_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage5_dp_n0_enable(uop_req_stage5_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage6_dp_n0_enable(uop_req_stage6_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage7_dp_n0_enable(uop_req_stage7_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage0_dp_n1_enable(uop_req_stage0_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage1_dp_n1_enable(uop_req_stage1_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage2_dp_n1_enable(uop_req_stage2_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage3_dp_n1_enable(uop_req_stage3_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage4_dp_n1_enable(uop_req_stage4_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage5_dp_n1_enable(uop_req_stage5_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage6_dp_n1_enable(uop_req_stage6_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage7_dp_n1_enable(uop_req_stage7_dp_n1_enable[${i}*4+:4]),
                    .dp_group_id(3'd$i),
                    .gc_qppu_mma_alu_8dp_idle(gc_qppu_mma_alu_8dp_${i}_idle),
/*AUTOINST*/);
";
}
foreach my $i (4..7){
   print"
gc_qppu_mma_alu_8dp_wrapper dp8_${i}_wrapper(
                    .mb_a_wr_buffer_data(mb_a_wr_buffer_data[${i}*128+:128]),
                    .mb_meta_wr_buffer_data(mb_meta_wr_buffer_data[${i}*128+:128]),
                    .mb_sfa_wr_buffer_data(mb_sfa_wr_buffer_data[${i}*128+:128]),
                    .uop_req_half_mask(uop_req_is_low_half),
                    .uop_req_d_data({uop_req_d_data[1024+128*${i}+:128],uop_req_d_data[128*${i}+:128]}),
                    .dp_out_valid(dp8_${i}_out_valid),
                    .dp0_0_out(dp",$i*4+0,"_0_out),
                    .dp1_0_out(dp",$i*4+1,"_0_out),
                    .dp2_0_out(dp",$i*4+2,"_0_out),
                    .dp3_0_out(dp",$i*4+3,"_0_out),
                    .dp0_1_out(dp",$i*4+0,"_1_out),
                    .dp1_1_out(dp",$i*4+1,"_1_out),
                    .dp2_1_out(dp",$i*4+2,"_1_out),
                    .dp3_1_out(dp",$i*4+3,"_1_out),
                    .uop_req_stage0_dp_n0_enable(uop_req_stage0_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage1_dp_n0_enable(uop_req_stage1_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage2_dp_n0_enable(uop_req_stage2_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage3_dp_n0_enable(uop_req_stage3_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage4_dp_n0_enable(uop_req_stage4_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage5_dp_n0_enable(uop_req_stage5_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage6_dp_n0_enable(uop_req_stage6_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage7_dp_n0_enable(uop_req_stage7_dp_n0_enable[${i}*4+:4]),
                    .uop_req_stage0_dp_n1_enable(uop_req_stage0_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage1_dp_n1_enable(uop_req_stage1_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage2_dp_n1_enable(uop_req_stage2_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage3_dp_n1_enable(uop_req_stage3_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage4_dp_n1_enable(uop_req_stage4_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage5_dp_n1_enable(uop_req_stage5_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage6_dp_n1_enable(uop_req_stage6_dp_n1_enable[${i}*4+:4]),
                    .uop_req_stage7_dp_n1_enable(uop_req_stage7_dp_n1_enable[${i}*4+:4]),
                    .dp_group_id(3'd$i),
                    .gc_qppu_mma_alu_8dp_idle(gc_qppu_mma_alu_8dp_${i}_idle),
/*AUTOINST*/);
";
}

print"
wire idle_mma_alu_top = gc_qppu_mma_alu_ctrl_idle & gc_qppu_mma_alu_8dp_0_idle & gc_qppu_mma_alu_8dp_1_idle & gc_qppu_mma_alu_8dp_2_idle & gc_qppu_mma_alu_8dp_3_idle & gc_qppu_mma_alu_8dp_4_idle & gc_qppu_mma_alu_8dp_5_idle & gc_qppu_mma_alu_8dp_6_idle & gc_qppu_mma_alu_8dp_7_idle;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] eu2qppu_mma_ls_req_p0_PC_plus_one = eu2qppu_mma_ls_req_phase0_pkt.dv.PC_plus_one;
wire [2-1:0]         eu2qppu_mma_ls_req_p0_instr_cnt = eu2qppu_mma_ls_req_phase0_pkt.dv.instr_cnt;
wire [2-1:0]         eu2qppu_mma_ls_req_p0_qppu_id = eu2qppu_mma_ls_req_phase0_pkt.dv.qppu_id;
wire [4-1:0]         eu2qppu_mma_ls_req_p0_sg_id = eu2qppu_mma_ls_req_phase0_pkt.dv.sg_id;
wire [14-1:0]        eu2qppu_mma_ls_req_p0_ls_addr = eu2qppu_mma_ls_req_phase0_pkt.dv.ls_addr;
wire                 eu2qppu_mma_ls_req_p0_ppu_id = eu2qppu_mma_ls_req_phase0_pkt.dv.ppu_id;
wire [$pc_width-1:0] eu2qppu_mma_ls_req_p1_PC_plus_one = eu2qppu_mma_ls_req_phase1_pkt.dv.PC_plus_one;
wire [2-1:0]         eu2qppu_mma_ls_req_p1_instr_cnt = eu2qppu_mma_ls_req_phase1_pkt.dv.instr_cnt;
wire [2-1:0]         eu2qppu_mma_ls_req_p1_qppu_id = eu2qppu_mma_ls_req_phase1_pkt.dv.qppu_id;
wire [4-1:0]         eu2qppu_mma_ls_req_p1_sg_id = eu2qppu_mma_ls_req_phase1_pkt.dv.sg_id;
wire [14-1:0]        eu2qppu_mma_ls_req_p1_ls_addr = eu2qppu_mma_ls_req_phase1_pkt.dv.ls_addr;
wire                 eu2qppu_mma_ls_req_p1_ppu_id = eu2qppu_mma_ls_req_phase1_pkt.dv.ppu_id;
`endif
endmodule
";

print Standard_Footer();

