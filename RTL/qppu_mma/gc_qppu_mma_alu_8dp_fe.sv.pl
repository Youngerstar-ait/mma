use strict vars;
use v_gen;
use flops;
use structs;
use chip_top_config;
use chip_config;
use port_gen;
use qppu_mma_ctrl_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_alu_8dp_fe";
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
input logic [3-1:0] dp_group_id;
";
print"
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
input logic [$mb_meta_set_buffer_width-1:0] mb_meta_wr_buffer_data;
input logic [$umma_req_set_id_width-1:0] mb_meta_wr_buffer_set_id;
input logic mb_meta_wr_cnt;

input logic mb_sfa_wr_buffer_valid;
input logic [128-1:0] mb_sfa_wr_buffer_data;
input logic [$umma_req_set_id_width-1:0] mb_sfa_wr_buffer_set_id;
";
print"
// output uop info to DP fe
input logic uop_req_half_mask;
input logic [${umma_req_set_id_width}-1:0] uop_req_meta_set_id;
input logic [${umma_req_set_id_width}-1:0] uop_req_sfa_set_id;
input logic [${umma_req_sfa_id_width}-1:0] uop_req_sfa_id;
input logic [${umma_req_bs_width}-1:0] uop_req_bs;
input logic [${umma_req_set_id_width}-1:0] uop_req_a_set_id;
input logic uop_req_meta_type;
";

foreach my $a (0..3) {
   print"
output logic [31:0] uop_req_lane${a}_in0_0;
output logic [31:0] uop_req_lane${a}_in0_1;
output logic [31:0] uop_req_lane${a}_in0_2;
output logic [31:0] uop_req_lane${a}_in0_3;
output logic [31:0] uop_req_lane${a}_in0_4;
output logic [31:0] uop_req_lane${a}_in0_5;
output logic [31:0] uop_req_lane${a}_in0_6;
output logic [31:0] uop_req_lane${a}_in0_7;

output logic [ 3:0] uop_req_lane${a}_sparse4_1;
output logic [ 3:0] uop_req_lane${a}_sparse4_0;
output logic [ 3:0] uop_req_lane${a}_sparse8_0;
output logic [ 3:0] uop_req_lane${a}_sparse8_1;
output logic [ 3:0] uop_req_lane${a}_sparse4_2;
output logic [ 3:0] uop_req_lane${a}_sparse8_2;
output logic [ 3:0] uop_req_lane${a}_sparse4_3;
output logic [ 3:0] uop_req_lane${a}_sparse8_3;
output logic [ 3:0] uop_req_lane${a}_sparse4_4;
output logic [ 3:0] uop_req_lane${a}_sparse8_4;
output logic [ 3:0] uop_req_lane${a}_sparse4_5;
output logic [ 3:0] uop_req_lane${a}_sparse8_5;
output logic [ 3:0] uop_req_lane${a}_sparse4_6;
output logic [ 3:0] uop_req_lane${a}_sparse8_6;
output logic [ 3:0] uop_req_lane${a}_sparse4_7;
output logic [ 3:0] uop_req_lane${a}_sparse8_7;

output logic [7:0] uop_req_lane${a}_mx0_0;
output logic [7:0] uop_req_lane${a}_mx0_2;
output logic [7:0] uop_req_lane${a}_mx0_4;
output logic [7:0] uop_req_lane${a}_mx0_6;
   ";
}

print"
output logic gc_qppu_mma_alu_8dp_fe_idle;
";
foreach my $s (0..($mb_a_set_num-1)) {
   foreach my $c (0..7) {
         print "
wire set${s}_matrix_a_column${c}_line_data_en;
wire [$mb_a_set_buffer_line_data_width-1:0] set${s}_matrix_a_column${c}_line_data;
wire [$mb_a_set_buffer_line_data_width-1:0] set${s}_matrix_a_column${c}_line_data_nxt;
";                                                   
   }
}
foreach my $s (0..($mb_a_set_num-1)) {
   print"
wire set_${s}_cb_req_cnt_en;
wire set_${s}_cb_req_cnt_nxt;
wire set_${s}_cb_req_cnt;
";
}
foreach my $s (0..1){
   foreach my $c (0..1){
      print "
wire [$mb_meta_set_buffer_width-1:0] set${s}_meta_column${c}_8dp_data;
wire [$mb_meta_set_buffer_width-1:0] set${s}_meta_column${c}_8dp_data_nxt;
wire set${s}_meta_column${c}_8dp_data_en;
      ";
   }
}

foreach my $s (0..1){
   print "
wire [$mb_sfa_set_buffer_width-1:0] set${s}_sfa_8dp_data;
wire [$mb_sfa_set_buffer_width-1:0] set${s}_sfa_8dp_data_nxt;
wire set${s}_sfa_8dp_data_en;
   ";
}
foreach my $k (0..7){
   print"
wire [$mb_a_set_buffer_line_data_width-1:0] uop_req_column${k}_line_a_data;
";
}
print"
wire [$mb_meta_set_buffer_width*2-1:0] uop_req_meta_data;
wire [$mb_sfa_set_buffer_width-1:0] uop_req_sfa_data_muxed;
wire [$mb_sfa_set_buffer_width-1:0] uop_req_sfa_data;
";

print"
//-----------------------{ Matrix A set buffer --------------------------//
";
foreach my $s (0..($mb_a_set_num-1)) {
   foreach my $c (0..7) {
         print Den_Reg("set${s}_matrix_a_column${c}_line_reg",[["set${s}_matrix_a_column${c}_line_data","set${s}_matrix_a_column${c}_line_data_nxt",$mb_a_set_buffer_line_data_width]],"clk","set${s}_matrix_a_column${c}_line_data_en",\%no_declare_output);
         print"assign set${s}_matrix_a_column${c}_line_data_en = mb_a_wr_buffer_valid & (mb_a_wr_buffer_set_id == ${s}) & (mb_a_wr_cnt == ${c}) |
                                                                 cb_a_wr_buffer_phase0_valid & (cb_a_wr_buffer_phase0_set_id == ${s}) & (cb_a_wr_buffer_phase0_column_id == (${c}/4)) & (cb_a_wr_buffer_phase0_lane_id*2 == dp_group_id) |
                                                                 cb_a_wr_buffer_phase1_valid & (cb_a_wr_buffer_phase1_set_id == ${s}) & (cb_a_wr_buffer_phase1_column_id == (${c}/4)) & (cb_a_wr_buffer_phase1_lane_id*2 + 1 == dp_group_id) ;\n";
         print"assign set${s}_matrix_a_column${c}_line_data_nxt = mb_a_wr_buffer_valid & (mb_a_wr_buffer_set_id == ${s}) ? mb_a_wr_buffer_data : 
                                                                  cb_a_wr_buffer_phase1_valid & (cb_a_wr_buffer_phase1_set_id == ${s}) & (cb_a_wr_buffer_phase1_column_id == (${c}/4)) & (cb_a_wr_buffer_phase1_lane_id*2 + 1 == dp_group_id) ? {cb_a_wr_buffer_phase1_data[128*3+(${c}%4)*32+:32],cb_a_wr_buffer_phase1_data[128*2+(${c}%4)*32+:32],cb_a_wr_buffer_phase1_data[128*1+(${c}%4)*32+:32],cb_a_wr_buffer_phase1_data[128*0+(${c}%4)*32+:32]} : 
                                                                                                                                                                                                                                                {cb_a_wr_buffer_phase0_data[128*3+(${c}%4)*32+:32],cb_a_wr_buffer_phase0_data[128*2+(${c}%4)*32+:32],cb_a_wr_buffer_phase0_data[128*1+(${c}%4)*32+:32],cb_a_wr_buffer_phase0_data[128*0+(${c}%4)*32+:32]} ;\n";                                                   
   }
}
print"
//------------------------ Matrix A set buffer }-------------------------//
";
print"
//-----------------------{ Matrix Meta set buffer -----------------------//
";
foreach my $s (0..1){
   foreach my $c (0..1){
      print Den_Reg("set${s}_meta_column${c}_8dp_reg",[["set${s}_meta_column${c}_8dp_data","set${s}_meta_column${c}_8dp_data_nxt",$mb_meta_set_buffer_width]],"clk","set${s}_meta_column${c}_8dp_data_en",\%no_declare_output);
      print "assign set${s}_meta_column${c}_8dp_data_en = mb_meta_wr_buffer_valid & (mb_meta_wr_buffer_set_id == ${s}) & (mb_meta_wr_cnt == ${c});\n";
      print "assign set${s}_meta_column${c}_8dp_data_nxt = mb_meta_wr_buffer_data;\n";
   }
}
print"
//------------------------ Matrix Meta set buffer }----------------------//
";

print"
//-----------------------{ Matrix SFA set buffer ------------------------//
";
foreach my $s (0..1){
   print Den_Reg("set${s}_sfa_8dp_reg",[["set${s}_sfa_8dp_data","set${s}_sfa_8dp_data_nxt",$mb_sfa_set_buffer_width]],"clk","set${s}_sfa_8dp_data_en",\%no_declare_output);
   print "assign set${s}_sfa_8dp_data_en = mb_sfa_wr_buffer_valid & (mb_sfa_wr_buffer_set_id == ${s});\n";
   print "assign set${s}_sfa_8dp_data_nxt = mb_sfa_wr_buffer_data;\n";
}
print"
//------------------------ Matrix SFA set buffer }-----------------------//

//-----------------------{ Prepare output to alu ------------------------//
assign uop_req_meta_data = uop_req_meta_set_id ? {set1_meta_column1_8dp_data,set1_meta_column0_8dp_data} : {set0_meta_column1_8dp_data,set0_meta_column0_8dp_data} ;
assign uop_req_sfa_data_muxed = uop_req_sfa_set_id ? set1_sfa_8dp_data : set0_sfa_8dp_data;
assign uop_req_sfa_data = sfa_data_sel(uop_req_sfa_data_muxed,uop_req_sfa_id,uop_req_bs);
";
foreach my $k (0..7){
      print"assign uop_req_column${k}_line_a_data = uop_req_a_set_id ? set1_matrix_a_column${k}_line_data : set0_matrix_a_column${k}_line_data;\n";
}
foreach my $a (0..3){
   print"
assign uop_req_lane${a}_in0_0 = uop_req_column0_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_1 = uop_req_column1_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_2 = uop_req_column2_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_3 = uop_req_column3_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_4 = uop_req_column4_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_5 = uop_req_column5_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_6 = uop_req_column6_line_a_data[32*${a}+:32];
assign uop_req_lane${a}_in0_7 = uop_req_column7_line_a_data[32*${a}+:32];
                              
assign uop_req_lane${a}_sparse4_0 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*0+:4]     : uop_req_meta_data[32*${a}+4*0+:4];
assign uop_req_lane${a}_sparse8_0 = (~uop_req_meta_type) ? uop_req_meta_data[32*${a}+4*1+:4]     : 4'd0;
assign uop_req_lane${a}_sparse4_1 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*1+:4]     : uop_req_meta_data[32*${a}+4*2+:4];
assign uop_req_lane${a}_sparse8_1 = (~uop_req_meta_type) ? uop_req_meta_data[32*${a}+4*3+:4]     : 4'b0;
assign uop_req_lane${a}_sparse4_2 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*2+:4]     : uop_req_meta_data[32*${a}+4*4+:4];
assign uop_req_lane${a}_sparse8_2 = (~uop_req_meta_type) ? uop_req_meta_data[32*${a}+4*5+:4]     : 4'b0;
assign uop_req_lane${a}_sparse4_3 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*3+:4]     : uop_req_meta_data[32*${a}+4*6+:4];
assign uop_req_lane${a}_sparse8_3 = (~uop_req_meta_type) ? uop_req_meta_data[32*${a}+4*7+:4]     : 4'b0;
assign uop_req_lane${a}_sparse4_4 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*4+:4]     : uop_req_meta_data[128+32*${a}+4*0+:4];
assign uop_req_lane${a}_sparse8_4 = (~uop_req_meta_type) ? uop_req_meta_data[128+32*${a}+4*1+:4] : 4'b0;
assign uop_req_lane${a}_sparse4_5 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*5+:4]     : uop_req_meta_data[128+32*${a}+4*2+:4];
assign uop_req_lane${a}_sparse8_5 = (~uop_req_meta_type) ? uop_req_meta_data[128+32*${a}+4*3+:4] : 4'b0;
assign uop_req_lane${a}_sparse4_6 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*6+:4]     : uop_req_meta_data[128+32*${a}+4*4+:4];
assign uop_req_lane${a}_sparse8_6 = (~uop_req_meta_type) ? uop_req_meta_data[128+32*${a}+4*5+:4] : 4'b0;
assign uop_req_lane${a}_sparse4_7 = uop_req_meta_type    ? uop_req_meta_data[32*${a}+4*7+:4]     : uop_req_meta_data[128+32*${a}+4*6+:4];
assign uop_req_lane${a}_sparse8_7 = (~uop_req_meta_type) ? uop_req_meta_data[128+32*${a}+4*7+:4] : 4'b0;

assign uop_req_lane${a}_mx0_0 = uop_req_sfa_data[32*${a}+8*0+:8];
assign uop_req_lane${a}_mx0_2 = uop_req_sfa_data[32*${a}+8*1+:8];
assign uop_req_lane${a}_mx0_4 = uop_req_sfa_data[32*${a}+8*2+:8];
assign uop_req_lane${a}_mx0_6 = uop_req_sfa_data[32*${a}+8*3+:8];
";
}

print"
//-----------------------{ Generate Idle signal -------------------------//
assign gc_qppu_mma_alu_8dp_fe_idle = (~mb_a_wr_buffer_valid) &
                                     (~cb_a_wr_buffer_phase0_valid) &
                                     (~cb_a_wr_buffer_phase1_valid) &
                                     (~mb_meta_wr_buffer_valid) &
                                     (~mb_sfa_wr_buffer_valid) ;
//------------------------ Generate Idle signal }------------------------//
function [$mb_sfa_set_buffer_width-1:0] sfa_data_sel;
input [$mb_sfa_set_buffer_width-1:0] in_sfa_data;
input [2-1:0] in_sfa_id;
input [2-1:0] in_bs_mode;
begin 
    sfa_data_sel = (in_bs_mode == 2'd3) ? in_sfa_data :
                   (in_bs_mode == 2'd2) ? {{2{in_sfa_data[32*31+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*31+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*30+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*30+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*29+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*29+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*28+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*28+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*27+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*27+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*26+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*26+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*25+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*25+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*24+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*24+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*23+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*23+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*22+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*22+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*21+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*21+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*20+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*20+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*19+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*19+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*18+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*18+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*17+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*17+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*16+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*16+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*15+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*15+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*14+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*14+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*13+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*13+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*12+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*12+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*11+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*11+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*10+in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*10+in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*9 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*9 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*8 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*8 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*7 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*7 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*6 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*6 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*5 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*5 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*4 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*4 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*3 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*3 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*2 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*2 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*1 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*1 +in_sfa_id[1]*16+:8]}},
                                           {2{in_sfa_data[32*0 +in_sfa_id[1]*16+8+:8]}},{2{in_sfa_data[32*0 +in_sfa_id[1]*16+:8]}}} :
                   (in_bs_mode == 2'd1) ? {{4{in_sfa_data[32*31+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*30+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*29+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*28+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*27+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*26+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*25+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*24+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*23+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*22+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*21+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*20+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*19+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*18+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*17+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*16+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*15+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*14+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*13+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*12+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*11+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*10+in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*9 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*8 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*7 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*6 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*5 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*4 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*3 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*2 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*1 +in_sfa_id*8+:8]}},
                                           {4{in_sfa_data[32*0 +in_sfa_id*8+:8]}}} : ${mma_buffer_data_width}'b0;
end

endfunction
";
print"
endmodule
";

print Standard_Footer();

