use strict vars;
use v_gen;
use flops;
use structs;
use chip_top_config;
use chip_config;
use port_gen;
use qppu_mma_ctrl_settings;

print Standard_Header();

my $module_name="gc_qppu_mma_alu_8dp_be";
my %no_declare_output = ("declare_output"=>0);
my $aqarch = $ENV{AQARCH};
my $ppus_interface_csv_path = "${aqarch}/chip/interface/ppus";
my $qppu_interface_csv_path = "${aqarch}/chip/interface/qppu";
print "
module ${module_name} (/*AUTOARG*/);
";
print"
`include \"qppu_exe_top.svh\"

input clk;
input reset_;
output gc_qppu_mma_alu_8dp_be_idle;
input testMode;
";

print"
// input data to DP 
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
foreach my $a (0..3) {
   print"
input logic [31:0] uop_req_lane${a}_in0_0;
input logic [31:0] uop_req_lane${a}_in0_1;
input logic [31:0] uop_req_lane${a}_in0_2;
input logic [31:0] uop_req_lane${a}_in0_3;
input logic [31:0] uop_req_lane${a}_in0_4;
input logic [31:0] uop_req_lane${a}_in0_5;
input logic [31:0] uop_req_lane${a}_in0_6;
input logic [31:0] uop_req_lane${a}_in0_7;

input logic [ 3:0] uop_req_lane${a}_sparse4_1;
input logic [ 3:0] uop_req_lane${a}_sparse4_0;
input logic [ 3:0] uop_req_lane${a}_sparse8_0;
input logic [ 3:0] uop_req_lane${a}_sparse8_1;
input logic [ 3:0] uop_req_lane${a}_sparse4_2;
input logic [ 3:0] uop_req_lane${a}_sparse8_2;
input logic [ 3:0] uop_req_lane${a}_sparse4_3;
input logic [ 3:0] uop_req_lane${a}_sparse8_3;
input logic [ 3:0] uop_req_lane${a}_sparse4_4;
input logic [ 3:0] uop_req_lane${a}_sparse8_4;
input logic [ 3:0] uop_req_lane${a}_sparse4_5;
input logic [ 3:0] uop_req_lane${a}_sparse8_5;
input logic [ 3:0] uop_req_lane${a}_sparse4_6;
input logic [ 3:0] uop_req_lane${a}_sparse8_6;
input logic [ 3:0] uop_req_lane${a}_sparse4_7;
input logic [ 3:0] uop_req_lane${a}_sparse8_7;

input logic [7:0] uop_req_lane${a}_mx0_0;
input logic [7:0] uop_req_lane${a}_mx0_2;
input logic [7:0] uop_req_lane${a}_mx0_4;
input logic [7:0] uop_req_lane${a}_mx0_6;
   ";
}

foreach my $a (0..3){
   foreach my $b (0..1){
      print"
output logic dp${a}_${b}_out_valid;
output logic [31:0] dp${a}_${b}_out;
";
   }
}
foreach my $a (0..3) {
   my $m = int($a/8);
   my $n = $a%8;
   foreach my $b (0..1) {
   my $p = "";
   if ($b == 1){$p = "_p1"};
   print"
// flop 1: DP ${a} ${b} instance
wire d0_dp${a}_${b}_valid           = uop_req_stage0_enable & uop_req_stage0_dp_n${b}_enable[${a}];
wire d1_dp${a}_${b}_valid           = uop_req_stage1_enable & uop_req_stage1_dp_n${b}_enable[${a}];
wire d2_dp${a}_${b}_valid           = uop_req_stage2_enable & uop_req_stage2_dp_n${b}_enable[${a}];
wire d3_dp${a}_${b}_valid           = uop_req_stage3_enable & uop_req_stage3_dp_n${b}_enable[${a}];
wire d4_dp${a}_${b}_valid           = uop_req_stage4_enable & uop_req_stage4_dp_n${b}_enable[${a}];
wire d5_dp${a}_${b}_valid           = uop_req_stage5_enable & uop_req_stage5_dp_n${b}_enable[${a}];
wire d6_dp${a}_${b}_valid           = uop_req_stage6_enable & uop_req_stage6_dp_n${b}_enable[${a}];
wire d7_dp${a}_${b}_valid           = uop_req_stage7_enable & uop_req_stage7_dp_n${b}_enable[${a}];

wire [4:0] d0_dp${a}_${b}_Atype     = uop_req_Atype;
wire [4:0] d0_dp${a}_${b}_Btype     = uop_req_Btype;
wire [2:0] d0_dp${a}_${b}_Ctype     = uop_req_Ctype;
wire d0_dp${a}_${b}_MXtype          = uop_req_MXtype;
wire d0_dp${a}_${b}_MXe4m3          = uop_req_MXe4m3;
wire d0_dp${a}_${b}_MX_a_neg        = uop_req_a_neg;
wire d0_dp${a}_${b}_MX_b_neg        = uop_req_b_neg;
wire [${umma_req_meta_sp_sel_width}-1:0] d0_dp${a}_${b}_sp = uop_req_sparse;
wire [${umma_req_uop_dscale_width}-1:0] d2_dp${a}_${b}_dscale          = uop_req_stage2_dscale;
wire d0_dp${a}_${b}_intClamp        = uop_req_intClamp;
// a data 
wire [31:0] d0_dp${a}_${b}_in0_0     = uop_req_lane${a}_in0_0;
wire [31:0] d0_dp${a}_${b}_in0_1     = uop_req_lane${a}_in0_1;
wire [31:0] d0_dp${a}_${b}_in0_2     = uop_req_lane${a}_in0_2;
wire [31:0] d0_dp${a}_${b}_in0_3     = uop_req_lane${a}_in0_3;
wire [31:0] d0_dp${a}_${b}_in0_4     = uop_req_lane${a}_in0_4;
wire [31:0] d0_dp${a}_${b}_in0_5     = uop_req_lane${a}_in0_5;
wire [31:0] d0_dp${a}_${b}_in0_6     = uop_req_lane${a}_in0_6;
wire [31:0] d0_dp${a}_${b}_in0_7     = uop_req_lane${a}_in0_7;

wire [31:0] d0_dp${a}_${b}_in1_0    = uop_req_sparse ? uop_req_b_data[512*${b}+32*0+:32] : uop_req_b_data[512*${b}+32*0+:32];
wire [31:0] d0_dp${a}_${b}_in2_0    = uop_req_b_data[512*${b}+32*1+:32];
wire [31:0] d0_dp${a}_${b}_in1_1    = uop_req_sparse ? uop_req_b_data[512*${b}+32*2+:32] : uop_req_b_data[512*${b}+32*1+:32];
wire [31:0] d0_dp${a}_${b}_in2_1    = uop_req_b_data[512*${b}+32*3+:32];
wire [31:0] d0_dp${a}_${b}_in1_2    = uop_req_sparse ? uop_req_b_data[512*${b}+32*4+:32] : uop_req_b_data[512*${b}+32*2+:32];
wire [31:0] d0_dp${a}_${b}_in2_2    = uop_req_b_data[512*${b}+32*5+:32];
wire [31:0] d0_dp${a}_${b}_in1_3    = uop_req_sparse ? uop_req_b_data[512*${b}+32*6+:32] : uop_req_b_data[512*${b}+32*3+:32];
wire [31:0] d0_dp${a}_${b}_in2_3    = uop_req_b_data[512*${b}+32*7+:32];
wire [31:0] d0_dp${a}_${b}_in1_4    = uop_req_sparse ? uop_req_b_data[512*${b}+32*8+:32] : uop_req_b_data[512*${b}+32*4+:32];
wire [31:0] d0_dp${a}_${b}_in2_4    = uop_req_b_data[512*${b}+32*9+:32];
wire [31:0] d0_dp${a}_${b}_in1_5    = uop_req_sparse ? uop_req_b_data[512*${b}+32*10+:32] : uop_req_b_data[512*${b}+32*5+:32];
wire [31:0] d0_dp${a}_${b}_in2_5    = uop_req_b_data[512*${b}+32*11+:32];
wire [31:0] d0_dp${a}_${b}_in1_6    = uop_req_sparse ? uop_req_b_data[512*${b}+32*12+:32] : uop_req_b_data[512*${b}+32*6+:32];
wire [31:0] d0_dp${a}_${b}_in2_6    = uop_req_b_data[512*${b}+32*13+:32];
wire [31:0] d0_dp${a}_${b}_in1_7    = uop_req_sparse ? uop_req_b_data[512*${b}+32*14+:32] : uop_req_b_data[512*${b}+32*7+:32];
wire [31:0] d0_dp${a}_${b}_in2_7    = uop_req_b_data[512*${b}+32*15+:32];

wire [ 3:0] d0_dp${a}_${b}_sparse4_1 = uop_req_lane${a}_sparse4_1;
wire [ 3:0] d0_dp${a}_${b}_sparse4_0 = uop_req_lane${a}_sparse4_0;
wire [ 3:0] d0_dp${a}_${b}_sparse8_0 = uop_req_lane${a}_sparse8_0;
wire [ 3:0] d0_dp${a}_${b}_sparse8_1 = uop_req_lane${a}_sparse8_1;
wire [ 3:0] d0_dp${a}_${b}_sparse4_2 = uop_req_lane${a}_sparse4_2;
wire [ 3:0] d0_dp${a}_${b}_sparse8_2 = uop_req_lane${a}_sparse8_2;
wire [ 3:0] d0_dp${a}_${b}_sparse4_3 = uop_req_lane${a}_sparse4_3;
wire [ 3:0] d0_dp${a}_${b}_sparse8_3 = uop_req_lane${a}_sparse8_3;
wire [ 3:0] d0_dp${a}_${b}_sparse4_4 = uop_req_lane${a}_sparse4_4;
wire [ 3:0] d0_dp${a}_${b}_sparse8_4 = uop_req_lane${a}_sparse8_4;
wire [ 3:0] d0_dp${a}_${b}_sparse4_5 = uop_req_lane${a}_sparse4_5;
wire [ 3:0] d0_dp${a}_${b}_sparse8_5 = uop_req_lane${a}_sparse8_5;
wire [ 3:0] d0_dp${a}_${b}_sparse4_6 = uop_req_lane${a}_sparse4_6;
wire [ 3:0] d0_dp${a}_${b}_sparse8_6 = uop_req_lane${a}_sparse8_6;
wire [ 3:0] d0_dp${a}_${b}_sparse4_7 = uop_req_lane${a}_sparse4_7;
wire [ 3:0] d0_dp${a}_${b}_sparse8_7 = uop_req_lane${a}_sparse8_7;

wire [7:0]  d0_dp${a}_${b}_mx0_0    = uop_req_lane${a}_mx0_0;
wire [7:0]  d0_dp${a}_${b}_mx0_2    = uop_req_lane${a}_mx0_2;
wire [7:0]  d0_dp${a}_${b}_mx0_4    = uop_req_lane${a}_mx0_4;
wire [7:0]  d0_dp${a}_${b}_mx0_6    = uop_req_lane${a}_mx0_6;

wire [7:0]  d0_dp${a}_${b}_mx1_0    = uop_req_sfb_data[32*${b}+8*0+:8];
wire [7:0]  d0_dp${a}_${b}_mx1_2    = uop_req_sfb_data[32*${b}+8*1+:8];
wire [7:0]  d0_dp${a}_${b}_mx1_4    = uop_req_sfb_data[32*${b}+8*2+:8];
wire [7:0]  d0_dp${a}_${b}_mx1_6    = uop_req_sfb_data[32*${b}+8*3+:8];

wire [31:0] d2_dp${a}_${b}_acc      = uop_req_stage2_acc_en ? uop_req_d_data[32*4*${b}+32*${a}+:32] : 32'd0;


AQ_MXTC_UMMA_P5_OUTREG0 dp${a}_${b}(
    .clk        (clk),
    .reset_     (reset_),
    .en_iso     (d0_dp${a}_${b}_valid    ),
    .en0        (d1_dp${a}_${b}_valid    ),
    .en1        (d2_dp${a}_${b}_valid    ),
    .en2        (d3_dp${a}_${b}_valid    ),
    .en3        (d4_dp${a}_${b}_valid    ),
    .en4        (d5_dp${a}_${b}_valid    ),
    .en5        (d6_dp${a}_${b}_valid    ),
    .en6        (d7_dp${a}_${b}_valid    ),
    .Atype      (d0_dp${a}_${b}_Atype    ),
    .Btype      (d0_dp${a}_${b}_Btype    ),
    .Ctype      (d0_dp${a}_${b}_Ctype    ),
    .MXtype     (d0_dp${a}_${b}_MXtype   ),
    .MXe4m3     (d0_dp${a}_${b}_MXe4m3   ),
    .MX_a_neg   (d0_dp${a}_${b}_MX_a_neg ),
    .MX_b_neg   (d0_dp${a}_${b}_MX_b_neg ),
    .dscale     (d2_dp${a}_${b}_dscale   ),
    .sparse     (d0_dp${a}_${b}_sp       ),
    .intClamp   (d0_dp${a}_${b}_intClamp ),
    .in0_0      (d0_dp${a}_${b}_in0_0    ),
    .in1_0      (d0_dp${a}_${b}_in1_0    ),
    .in2_0      (d0_dp${a}_${b}_in2_0    ),  //sparse use
    .sparse4_0  (d0_dp${a}_${b}_sparse4_0),
    .sparse8_0  (d0_dp${a}_${b}_sparse8_0),
    .in0_1      (d0_dp${a}_${b}_in0_1    ),
    .in1_1      (d0_dp${a}_${b}_in1_1    ),
    .in2_1      (d0_dp${a}_${b}_in2_1    ),  //sparse use
    .sparse4_1  (d0_dp${a}_${b}_sparse4_1),
    .sparse8_1  (d0_dp${a}_${b}_sparse8_1),
    .in0_2      (d0_dp${a}_${b}_in0_2    ),
    .in1_2      (d0_dp${a}_${b}_in1_2    ),
    .in2_2      (d0_dp${a}_${b}_in2_2    ),  //sparse use
    .sparse4_2  (d0_dp${a}_${b}_sparse4_2),
    .sparse8_2  (d0_dp${a}_${b}_sparse8_2),
    .in0_3      (d0_dp${a}_${b}_in0_3    ),
    .in1_3      (d0_dp${a}_${b}_in1_3    ),
    .in2_3      (d0_dp${a}_${b}_in2_3    ),  //sparse use
    .sparse4_3  (d0_dp${a}_${b}_sparse4_3),
    .sparse8_3  (d0_dp${a}_${b}_sparse8_3),
    .in0_4      (d0_dp${a}_${b}_in0_4    ),
    .in1_4      (d0_dp${a}_${b}_in1_4    ),
    .in2_4      (d0_dp${a}_${b}_in2_4    ),  //sparse use
    .sparse4_4  (d0_dp${a}_${b}_sparse4_4),
    .sparse8_4  (d0_dp${a}_${b}_sparse8_4),
    .in0_5      (d0_dp${a}_${b}_in0_5    ),
    .in1_5      (d0_dp${a}_${b}_in1_5    ),
    .in2_5      (d0_dp${a}_${b}_in2_5    ),  //sparse use
    .sparse4_5  (d0_dp${a}_${b}_sparse4_5),
    .sparse8_5  (d0_dp${a}_${b}_sparse8_5),
    .in0_6      (d0_dp${a}_${b}_in0_6    ),
    .in1_6      (d0_dp${a}_${b}_in1_6    ),
    .in2_6      (d0_dp${a}_${b}_in2_6    ),  //sparse use
    .sparse4_6  (d0_dp${a}_${b}_sparse4_6),
    .sparse8_6  (d0_dp${a}_${b}_sparse8_6),
    .in0_7      (d0_dp${a}_${b}_in0_7    ),
    .in1_7      (d0_dp${a}_${b}_in1_7    ),
    .in2_7      (d0_dp${a}_${b}_in2_7    ),  //sparse use
    .sparse4_7  (d0_dp${a}_${b}_sparse4_7),
    .sparse8_7  (d0_dp${a}_${b}_sparse8_7),
    .acc        (d2_dp${a}_${b}_acc      ),  //d2
    .mx0_0      (d0_dp${a}_${b}_mx0_0    ),  //in0_0, in0_1
    .mx1_0      (d0_dp${a}_${b}_mx1_0    ),  //in1_0, in1_1
    .mx0_2      (d0_dp${a}_${b}_mx0_2    ),  //in0_2, in0_3
    .mx1_2      (d0_dp${a}_${b}_mx1_2    ),  //in1_2, in1_3
    .mx0_4      (d0_dp${a}_${b}_mx0_4    ),  //in0_4, in0_5
    .mx1_4      (d0_dp${a}_${b}_mx1_4    ),  //in1_4, in1_5
    .mx0_6      (d0_dp${a}_${b}_mx0_6    ),  //in0_6, in0_7
    .mx1_6      (d0_dp${a}_${b}_mx1_6    ),  //in1_6, in1_7
    // output
    .out        (dp${a}_${b}_out      ),
    .outValid   (dp${a}_${b}_out_valid )
);
   "; 
}
}

print "assign gc_qppu_mma_alu_8dp_be_idle = (~uop_req_stage0_enable) & (~uop_req_stage1_enable) & (~uop_req_stage2_enable) & (~uop_req_stage3_enable) & (~uop_req_stage4_enable) & (~uop_req_stage5_enable) & (~uop_req_stage6_enable);";
print"
endmodule
";

print Standard_Footer();

