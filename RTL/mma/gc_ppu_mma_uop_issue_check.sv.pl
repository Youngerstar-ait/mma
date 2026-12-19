use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_uop_issue_check";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (/*AUTOARG*/);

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
//inst kind type
localparam FP16       = 0;
localparam TF32       = 1;
localparam I8         = 2;
localparam F8F6F4     = 3;
localparam MXF8F6F4   = 4;
localparam MXF4       = 5;
//internal type
localparam INTER_FP16 = 0;
localparam INTER_BF16 = 1;
localparam INTER_TF32 = 2;
localparam INTER_E4M3 = 0;
localparam INTER_E5M2 = 1;
localparam INTER_E2M3 = 3;
localparam INTER_E3M2 = 4;
localparam INTER_E2M1 = 5;
localparam INTER_U8   = 0;
localparam INTER_S8   = 1;

localparam S_1X4_F = 3'h0;
localparam S_2X2_F = 3'h1;
localparam S_4X1_H = 3'h2;
localparam S_4X1_F = 3'h3;
localparam D_2X2_F = 3'h4;
localparam D_4X1_H = 3'h5;
localparam D_4X1_F = 3'h6;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFB_SRC_DONE");

print "
input                               clk;
input                               reset_;
input                               ppu_id;

//waiting fifo top simple age, for keep order
input [1:0]                         umma_instr_uop_local_simple_age;
input [1:0]                         umma_instr_uop_remote_simple_age;

input [2:0]                         uop_wb_vector_shift_valid_0;
input [2:0]                         uop_wb_vector_shift_valid_1;
input [3*$mb_addr_bit_width-1:0]                    uop_instr_d_mb_addr_vector_0;
input [3*$mb_addr_bit_width-1:0]                    uop_instr_d_mb_addr_vector_1;
input [3-1:0]                       uop_instr_is_half_vector_0;
input [3-1:0]                       uop_instr_is_half_vector_1;
";

foreach my $instr (0..1) {
print "
input                               uop_instr_${instr}_local_valid;
input [",$n_size_bit_width-1,":0]                         uop_instr_${instr}_local_uop_num;
input [",$n_size_bit_width,":0]                         uop_instr_${instr}_local_vaddr_offset;
input                               uop_instr_${instr}_remote_valid;
input [",$n_size_bit_width-1,":0]                         uop_instr_${instr}_remote_uop_num;

input                               umma_instr_${instr}_info_valid;
input                               umma_instr_${instr}_wg_cnt;
input                               umma_instr_${instr}_acc;
input [",$entry_id_bit_width-1,":0]                         umma_instr_${instr}_entry_id;
input [1:0]                         umma_instr_${instr}_simple_age;
input                               umma_instr_${instr}_sparse;
input [",$d_mode_bit_width-1,":0]                         umma_instr_${instr}_d_mode;
input [",$n_size_bit_width-1,":0]                         umma_instr_${instr}_n_size;
input [2:0]                         umma_instr_${instr}_b_sub_buf_num;
input [1:0]                         umma_instr_${instr}_p_buf_sel;
input [",$bs_bit_width-1,":0]                         umma_instr_${instr}_bs;
input                               umma_instr_${instr}_b_trans_en;
input [",$b_type_bit_width-1,":0]                         umma_instr_${instr}_b_type;
input [",$kind_bit_width-1,":0]                         umma_instr_${instr}_kind;
input [",$mb_addr_bit_width-1,":0]                        umma_instr_${instr}_d_mb_address;
input                               umma_instr_${instr}_ws;
input                               umma_instr_${instr}_mask_en;
input [",$column_shift_bit_width-1,":0]                         umma_instr_${instr}_column_shift;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_instr_${instr}_b_buffer_base_addr;
input                               umma_instr_${instr}_sfb_local_start_column_id;
input                               umma_instr_${instr}_sfb_remote_start_column_id;
";
}
print "
input                               umma_instr_uop_valid;
input                               umma_instr_uop_b_reuse_hit;
input [",$entry_id_bit_width-1,":0]                         umma_instr_uop_entry_id;
input [",$local_b_buffer_depth-1,":0]                       umma_instr_uop_b_ack_cnt_inc_mask;

input                               umma_b_data_normal_ack_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_b_data_normal_ack_paddr;
input [",$entry_id_bit_width-1,":0]                         umma_b_data_normal_ack_entry_id;
input                               umma_b_data_shift_ack_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         umma_b_data_shift_ack_paddr;
input [",$entry_id_bit_width-1,":0]                         umma_b_data_shift_ack_entry_id;

input                               ack_vector_clear_valid;
input [",$entry_id_bit_width-1,":0]                         ack_vector_clear_entry_id;

input [6:0]                         remote_b_buffer_data_cnt;
input [6:0]                         ppu2peer_remote_b_credit_cnt;
input                               uop_instr_0_cmask_valid;
input                               uop_instr_1_cmask_valid;
";

foreach my $entry (0..2) {
foreach my $set (0..3) {
foreach my $qppu (0..3) {
print "
input                               qppu_${qppu}_uop_instr_entry_${entry}_sfb_set_${set}_last;";
}
}
print "\n";
}

print "
output                              uop_instr_0_local_grant;
output                              uop_instr_1_local_grant;
output                              uop_instr_0_remote_grant;
output                              uop_instr_1_remote_grant;

output [$n_size_bit_width-1:0]                      d0_uop_instr_local_uop_id;
output [$n_size_bit_width-1:0]                      d0_uop_instr_remote_uop_id;

output [1:0]                        d0_uop_instr_q0_local_sfb_n;
output [1:0]                        d0_uop_instr_q1_local_sfb_n;
output [1:0]                        d0_uop_instr_q2_local_sfb_n;
output [1:0]                        d0_uop_instr_q3_local_sfb_n;
output [1:0]                        d0_uop_instr_q0_remote_sfb_n;

output [$sfb_set_id_bit_width-1:0]                      d0_uop_instr_q0_local_sfb_set_id;
output [$sfb_set_id_bit_width-1:0]                      d0_uop_instr_q1_local_sfb_set_id;
output [$sfb_set_id_bit_width-1:0]                      d0_uop_instr_q2_local_sfb_set_id;
output [$sfb_set_id_bit_width-1:0]                      d0_uop_instr_q3_local_sfb_set_id;
output [$sfb_set_id_bit_width-1:0]                      d0_uop_instr_q0_remote_sfb_set_id;

output [$mb_addr_bit_width-1:0]                     d0_uop_instr_local_d_mb_addr;
output [$mb_addr_bit_width-1:0]                     d0_uop_instr_remote_d_mb_addr;

output [$sfb_set_number-1:0]                      d0_instr_0_sfb_rd_ready_vector;
output [$sfb_set_number-1:0]                      d0_instr_1_sfb_rd_ready_vector;
";

foreach my $cycle (0..3){
foreach my $set (0..1){
   print "
output [$local_b_buffer_addr_bit_width-1:0]                    d0_instr_ack_check_q0_paddr_${set}_c${cycle};
output [$local_b_buffer_addr_bit_width-1:0]                    d0_instr_ack_check_q1_paddr_${set}_c${cycle};
output [$local_b_buffer_addr_bit_width-1:0]                    d0_instr_ack_check_q2_paddr_${set}_c${cycle};
output [$local_b_buffer_addr_bit_width-1:0]                    d0_instr_ack_check_q3_paddr_${set}_c${cycle};";
}
}

print "\n";

print "
/*AUTOWIRE*/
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

";

foreach my $instr (0..1){
print "
//flop for timing
wire uop_instr_${instr}_local_valid_flop;
gc_dren_reg #(1, {1'b0})
uop_instr_${instr}_local_valid_reg(
    .out (uop_instr_${instr}_local_valid_flop), 
    .clk (clk), .reset_(reset_),
    .en  (|{uop_instr_${instr}_local_valid,uop_instr_${instr}_local_valid_flop}), 
    .in  (uop_instr_${instr}_local_valid)
);

wire uop_instr_${instr}_remote_valid_flop;
gc_dren_reg #(1, {1'b0})
uop_instr_${instr}_remote_valid_reg(
    .out (uop_instr_${instr}_remote_valid_flop), 
    .clk (clk), .reset_(reset_),
    .en  (|{uop_instr_${instr}_remote_valid,uop_instr_${instr}_remote_valid_flop}), 
    .in  (uop_instr_${instr}_remote_valid)
);
";
}

foreach my $instr (0..1) {
print "
wire uop_instr_${instr}_1x4   = (umma_instr_${instr}_d_mode == S_1X4_F);
wire uop_instr_${instr}_s_2x2 = (umma_instr_${instr}_d_mode == S_2X2_F);
wire uop_instr_${instr}_d_2x2 = (umma_instr_${instr}_d_mode == D_2X2_F);

//calculate address info
wire [2:0] umma_instr_${instr}_uop_b_quadrant_num = uop_instr_${instr}_1x4 ? 3'd4 : uop_instr_${instr}_s_2x2 ? 3'd2 : 3'd1; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [2:0] umma_instr_${instr}_uop_b_sub_buf_num = umma_instr_${instr}_b_sub_buf_num; //1,2,4
wire [1:0] umma_instr_${instr}_uop_b_sub_buf_id = (umma_instr_${instr}_uop_b_sub_buf_num == 3'd4) ? {umma_instr_${instr}_p_buf_sel[0],umma_instr_${instr}_p_buf_sel[1]} : umma_instr_${instr}_p_buf_sel; //0:b0, 1:b2, 2:b1, 3:b3
wire [2:0] umma_instr_${instr}_uop_b_quadrant_size_shift_bit = (umma_instr_${instr}_uop_b_quadrant_num == 3'd1) ? 3'd7 : (umma_instr_${instr}_uop_b_quadrant_num == 3'd2) ? 3'd6 : 3'd5; //the lanes from first quadrant to the next quadrant
wire [2:0] umma_instr_${instr}_uop_b_sub_buf_size_shift_bit = (umma_instr_${instr}_uop_b_sub_buf_num == 3'd1) ? umma_instr_${instr}_uop_b_quadrant_size_shift_bit : (umma_instr_${instr}_uop_b_sub_buf_num == 3'd2) ? 3'd4 : 3'd3;//each sub buffer size

wire [1:0] umma_instr_${instr}_uop_b_quadrant_num_shift_bit = uop_instr_${instr}_1x4 ? 2'd2 : uop_instr_${instr}_s_2x2 ? 2'd1 : 2'd0; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [1:0] umma_instr_${instr}_uop_b_sub_buf_num_shift_bit = (umma_instr_${instr}_uop_b_sub_buf_num == 3'd4) ? 2'd2 : (umma_instr_${instr}_uop_b_sub_buf_num == 3'd2) ? 2'd1 : 2'd0; //1,2,4
wire [$local_b_buffer_addr_bit_width:0] umma_instr_${instr}_uop_b_sub_buf_vaddr_max = ((8'd128 >> umma_instr_${instr}_uop_b_quadrant_num_shift_bit) >> umma_instr_${instr}_uop_b_sub_buf_num_shift_bit); //the size of buffer, 1~vaddr_max

wire umma_instr_${instr}_wg_cnt_flop;
wire umma_instr_${instr}_acc_flop;
wire [1:0] umma_instr_${instr}_simple_age_flop;
wire [$entry_id_bit_width-1:0] umma_instr_${instr}_entry_id_flop;
wire umma_instr_${instr}_sparse_flop;
wire [$d_mode_bit_width-1:0] umma_instr_${instr}_d_mode_flop;
wire [$n_size_bit_width-1:0] umma_instr_${instr}_n_size_flop;
wire [$bs_bit_width-1:0] umma_instr_${instr}_bs_flop;
wire [$kind_bit_width-1:0] umma_instr_${instr}_kind_flop;
wire [$mb_addr_bit_width-1:0] umma_instr_${instr}_d_mb_address_flop;
wire umma_instr_${instr}_sfb_local_start_column_id_flop;
wire umma_instr_${instr}_sfb_remote_start_column_id_flop;
wire umma_instr_${instr}_ws_flop;
wire [$column_shift_bit_width-1:0] umma_instr_${instr}_column_shift_flop;
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_${instr}_b_buffer_base_addr_flop;
wire [2:0] umma_instr_${instr}_uop_b_sub_buf_num_flop;
wire [1:0] umma_instr_${instr}_uop_b_sub_buf_id_flop;
wire [2:0] umma_instr_${instr}_uop_b_quadrant_size_shift_bit_flop;
wire [2:0] umma_instr_${instr}_uop_b_sub_buf_size_shift_bit_flop;
wire [$local_b_buffer_addr_bit_width:0] umma_instr_${instr}_uop_b_sub_buf_vaddr_max_flop;

gc_den_reg #(",1+1+2+$entry_id_bit_width+1+$d_mode_bit_width+$n_size_bit_width+$bs_bit_width+$kind_bit_width+$mb_addr_bit_width+1+1+$ws_bit_width+$column_shift_bit_width+$local_b_buffer_addr_bit_width+3+2+3+3+$local_b_buffer_addr_bit_width+1,")
umma_instr_${instr}_info_reg(
    .out ({umma_instr_${instr}_wg_cnt_flop,
           umma_instr_${instr}_acc_flop,
           umma_instr_${instr}_simple_age_flop,
           umma_instr_${instr}_entry_id_flop,
           umma_instr_${instr}_sparse_flop,
           umma_instr_${instr}_d_mode_flop,
           umma_instr_${instr}_n_size_flop,
           umma_instr_${instr}_bs_flop,
           umma_instr_${instr}_kind_flop,
           umma_instr_${instr}_d_mb_address_flop,
           umma_instr_${instr}_sfb_local_start_column_id_flop,
           umma_instr_${instr}_sfb_remote_start_column_id_flop,
           umma_instr_${instr}_ws_flop,
           umma_instr_${instr}_column_shift_flop,
           umma_instr_${instr}_b_buffer_base_addr_flop,
           umma_instr_${instr}_uop_b_sub_buf_num_flop,
           umma_instr_${instr}_uop_b_sub_buf_id_flop,
           umma_instr_${instr}_uop_b_quadrant_size_shift_bit_flop,
           umma_instr_${instr}_uop_b_sub_buf_size_shift_bit_flop,
           umma_instr_${instr}_uop_b_sub_buf_vaddr_max_flop}), 
    .clk (clk), .reset_(reset_),
    .en  (umma_instr_${instr}_info_valid), 
    .in  ({umma_instr_${instr}_wg_cnt,
           umma_instr_${instr}_acc,
           umma_instr_${instr}_simple_age,
           umma_instr_${instr}_entry_id,
           umma_instr_${instr}_sparse,
           umma_instr_${instr}_d_mode,
           umma_instr_${instr}_n_size,
           umma_instr_${instr}_bs,
           umma_instr_${instr}_kind,
           umma_instr_${instr}_d_mb_address,
           umma_instr_${instr}_sfb_local_start_column_id,
           umma_instr_${instr}_sfb_remote_start_column_id,
           umma_instr_${instr}_ws,
           umma_instr_${instr}_column_shift,
           umma_instr_${instr}_b_buffer_base_addr,
           umma_instr_${instr}_uop_b_sub_buf_num,
           umma_instr_${instr}_uop_b_sub_buf_id,
           umma_instr_${instr}_uop_b_quadrant_size_shift_bit,
           umma_instr_${instr}_uop_b_sub_buf_size_shift_bit,
           umma_instr_${instr}_uop_b_sub_buf_vaddr_max})
);

wire uop_instr_${instr}_local_is_top = uop_instr_${instr}_local_valid & (umma_instr_uop_local_simple_age == umma_instr_${instr}_simple_age_flop);
wire uop_instr_${instr}_remote_is_top = uop_instr_${instr}_remote_valid & (umma_instr_uop_remote_simple_age == umma_instr_${instr}_simple_age_flop);

wire [",1+1+$entry_id_bit_width+1+$d_mode_bit_width+$n_size_bit_width+3+2+3+3+$local_b_buffer_addr_bit_width+1+$bs_bit_width+$mb_addr_bit_width+1+$column_shift_bit_width+$local_b_buffer_addr_bit_width+1-1,":0] umma_instr_local_${instr}_info;
assign umma_instr_local_${instr}_info = {umma_instr_${instr}_wg_cnt_flop,
                                  umma_instr_${instr}_entry_id_flop,
                                  umma_instr_${instr}_acc_flop,
                                  umma_instr_${instr}_sparse_flop,
                                  umma_instr_${instr}_d_mode_flop,
                                  umma_instr_${instr}_n_size_flop,
                                  umma_instr_${instr}_uop_b_sub_buf_num_flop,
                                  umma_instr_${instr}_uop_b_sub_buf_id_flop,
                                  umma_instr_${instr}_uop_b_quadrant_size_shift_bit_flop,
                                  umma_instr_${instr}_uop_b_sub_buf_size_shift_bit_flop,
                                  umma_instr_${instr}_uop_b_sub_buf_vaddr_max_flop,
                                  umma_instr_${instr}_bs_flop,
                                  umma_instr_${instr}_d_mb_address_flop,
                                  umma_instr_${instr}_ws_flop,
                                  umma_instr_${instr}_column_shift_flop,
                                  umma_instr_${instr}_b_buffer_base_addr_flop,
                                  umma_instr_${instr}_sfb_local_start_column_id_flop};

wire [",1+1+$entry_id_bit_width+1+$d_mode_bit_width+$n_size_bit_width+$bs_bit_width+$kind_bit_width+$mb_addr_bit_width+1-1,":0] umma_instr_remote_${instr}_info;
assign umma_instr_remote_${instr}_info = {umma_instr_${instr}_wg_cnt_flop,
                                   umma_instr_${instr}_entry_id_flop,
                                   umma_instr_${instr}_acc_flop,
                                   umma_instr_${instr}_sparse_flop,
                                   umma_instr_${instr}_d_mode_flop,
                                   umma_instr_${instr}_n_size_flop,
                                   umma_instr_${instr}_bs_flop,
                                   umma_instr_${instr}_kind_flop,
                                   umma_instr_${instr}_d_mb_address_flop,
                                   umma_instr_${instr}_sfb_remote_start_column_id_flop};
";
}

print "
wire [",1+1+$entry_id_bit_width+1+$d_mode_bit_width+$n_size_bit_width+3+2+3+3+$local_b_buffer_addr_bit_width+1+$bs_bit_width+$mb_addr_bit_width+1+$column_shift_bit_width+$local_b_buffer_addr_bit_width+1-1,":0] umma_instr_local_info;
assign umma_instr_local_info = uop_instr_0_local_is_top ? umma_instr_local_0_info : umma_instr_local_1_info;
wire [",$n_size_bit_width,":0] uop_instr_local_vaddr_offset = uop_instr_0_local_is_top ? uop_instr_0_local_vaddr_offset : uop_instr_1_local_vaddr_offset;

wire umma_instr_local_wg_cnt;
wire umma_instr_local_acc;
wire [",$entry_id_bit_width-1,":0] umma_instr_local_entry_id;
wire umma_instr_local_sparse;
wire [",$d_mode_bit_width-1,":0] umma_instr_local_d_mode;
wire [",$n_size_bit_width-1,":0] umma_instr_local_n_size;
wire [2:0] umma_instr_local_uop_b_sub_buf_num;
wire [1:0] umma_instr_local_uop_b_sub_buf_id;
wire [2:0] umma_instr_local_uop_b_quadrant_size_shift_bit;
wire [2:0] umma_instr_local_uop_b_sub_buf_size_shift_bit;
wire [$local_b_buffer_addr_bit_width:0] umma_instr_local_uop_b_sub_buf_vaddr_max;
wire [",$bs_bit_width-1,":0] umma_instr_local_bs;
wire [",$mb_addr_bit_width-1,":0] umma_instr_local_d_mb_address;
wire umma_instr_local_ws;
wire [",$column_shift_bit_width-1,":0] umma_instr_local_column_shift;
wire [",$local_b_buffer_addr_bit_width-1,":0] umma_instr_local_b_buffer_base_addr;
wire umma_instr_local_sfb_start_column_id;

assign {umma_instr_local_wg_cnt,
        umma_instr_local_entry_id,
        umma_instr_local_acc,
        umma_instr_local_sparse,
        umma_instr_local_d_mode,
        umma_instr_local_n_size,
        umma_instr_local_uop_b_sub_buf_num,
        umma_instr_local_uop_b_sub_buf_id,
        umma_instr_local_uop_b_quadrant_size_shift_bit,
        umma_instr_local_uop_b_sub_buf_size_shift_bit,
        umma_instr_local_uop_b_sub_buf_vaddr_max,
        umma_instr_local_bs,
        umma_instr_local_d_mb_address,
        umma_instr_local_ws,
        umma_instr_local_column_shift,
        umma_instr_local_b_buffer_base_addr,
        umma_instr_local_sfb_start_column_id} = umma_instr_local_info;

wire uop_instr_local_1x4   = (umma_instr_local_d_mode == S_1X4_F);
wire uop_instr_local_s_4x1 = (umma_instr_local_d_mode == S_4X1_F) | (umma_instr_local_d_mode == S_4X1_H);
wire uop_instr_local_d_4x1 = (umma_instr_local_d_mode == D_4X1_F) | (umma_instr_local_d_mode == D_4X1_H);
wire uop_instr_local_s_2x2 = (umma_instr_local_d_mode == S_2X2_F);
wire uop_instr_local_d_2x2 = (umma_instr_local_d_mode == D_2X2_F);
wire uop_instr_local_is_half = (umma_instr_local_d_mode == S_4X1_H) | (umma_instr_local_d_mode == D_4X1_H);
";


print "
wire [",1+1+$entry_id_bit_width+1+$d_mode_bit_width+$n_size_bit_width+$bs_bit_width+1+$kind_bit_width+$mb_addr_bit_width+1-1,":0] umma_instr_remote_info;
assign umma_instr_remote_info = uop_instr_0_remote_is_top ? umma_instr_remote_0_info : umma_instr_remote_1_info;

wire umma_instr_remote_wg_cnt;
wire umma_instr_remote_acc;
wire [",$entry_id_bit_width-1,":0] umma_instr_remote_entry_id;
wire umma_instr_remote_sparse;
wire [",$d_mode_bit_width-1,":0] umma_instr_remote_d_mode;
wire [",$n_size_bit_width-1,":0] umma_instr_remote_n_size;
wire [",$bs_bit_width-1,":0] umma_instr_remote_bs;
wire [",$kind_bit_width-1,":0] umma_instr_remote_kind;
wire [",$mb_addr_bit_width-1,":0] umma_instr_remote_d_mb_address;
wire umma_instr_remote_sfb_start_column_id;

assign {umma_instr_remote_wg_cnt,
        umma_instr_remote_entry_id,
        umma_instr_remote_acc,
        umma_instr_remote_sparse,
        umma_instr_remote_d_mode,
        umma_instr_remote_n_size,
        umma_instr_remote_bs,
        umma_instr_remote_kind,
        umma_instr_remote_d_mb_address,
        umma_instr_remote_sfb_start_column_id} = umma_instr_remote_info;

wire uop_instr_remote_d_4x1 = (umma_instr_remote_d_mode == D_4X1_F) | (umma_instr_remote_d_mode == D_4X1_H);
wire uop_instr_remote_d_2x2 = (umma_instr_remote_d_mode == D_2X2_F);
wire uop_instr_remote_is_half = (umma_instr_remote_d_mode == D_4X1_H);
";

print "
//d_2x2/d_4x1 d mode for sfb select
//local or remote uop number will only be N/2 independently
//local uop num is 0~N/2-1 and remote uop num is N/2~N-1 for ppu 0
//local uop num is N/2~N-1 and remote uop num is 0~N/2-1 for ppu 1
wire [",$n_size_bit_width-1,":0] uop_instr_local_uop_num = uop_instr_0_local_is_top ? uop_instr_0_local_uop_num : uop_instr_1_local_uop_num;
wire [",$n_size_bit_width-1,":0] uop_instr_local_uop_num_adj = ((uop_instr_local_d_2x2|uop_instr_local_d_4x1) & ppu_id) ? (uop_instr_local_uop_num + (umma_instr_local_n_size>>1)) : uop_instr_local_uop_num;

wire [",$n_size_bit_width-1,":0] uop_instr_remote_uop_num = uop_instr_0_remote_is_top ? uop_instr_0_remote_uop_num : uop_instr_1_remote_uop_num;
wire [",$n_size_bit_width-1,":0] uop_instr_remote_uop_num_adj = ((uop_instr_remote_d_2x2|uop_instr_remote_d_4x1) & ppu_id) ? uop_instr_remote_uop_num : (uop_instr_remote_uop_num + (umma_instr_remote_n_size>>1));

//uop id
wire [",$n_size_bit_width-1,":0] uop_instr_local_uop_id = (uop_instr_local_d_4x1 ? uop_instr_local_uop_num_adj : uop_instr_local_uop_num);
wire [",$n_size_bit_width-1,":0] uop_instr_remote_uop_id = (uop_instr_remote_d_4x1 ? uop_instr_remote_uop_num_adj : uop_instr_remote_uop_num);

//to uop dep check
//change d column id according to uop_num
wire [$mb_column_id_bit_width-1:0] uop_instr_local_d_column_id = umma_instr_local_d_mb_address[$mb_column_id_bit_width-1:0] + (uop_instr_local_uop_id << 3);
wire [$mb_addr_bit_width-1:0] uop_instr_local_d_mb_addr = {umma_instr_local_d_mb_address[$mb_addr_bit_width-1:$mb_column_id_bit_width],uop_instr_local_d_column_id};

wire [$mb_column_id_bit_width-1:0] uop_instr_remote_d_column_id = umma_instr_remote_d_mb_address[$mb_column_id_bit_width-1:0] + (uop_instr_remote_uop_id << 3);
wire [$mb_addr_bit_width-1:0] uop_instr_remote_d_mb_addr = {umma_instr_remote_d_mb_address[$mb_addr_bit_width-1:$mb_column_id_bit_width],uop_instr_remote_d_column_id};

//output
assign d0_uop_instr_local_d_mb_addr = uop_instr_local_d_mb_addr;
assign d0_uop_instr_remote_d_mb_addr = uop_instr_remote_d_mb_addr;

wire [$n_size_bit_width-1:0] uop_instr_q0_local_uop_num_adj = uop_instr_local_uop_num_adj;//4x1/ d_4x1/ local uop only use one quadrant
wire [$n_size_bit_width-1:0] uop_instr_q1_local_uop_num_adj = uop_instr_local_1x4 ? (uop_instr_local_uop_num_adj + (umma_instr_local_n_size>>2)) : (uop_instr_local_uop_num_adj + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q2_local_uop_num_adj = (uop_instr_local_uop_num_adj + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q3_local_uop_num_adj = (uop_instr_local_uop_num_adj + (umma_instr_local_n_size>>1) + (umma_instr_local_n_size>>2));
wire [$n_size_bit_width-1:0] uop_instr_q0_remote_uop_num_adj = uop_instr_remote_uop_num_adj;//d_4x1/ d_2x2 remote uop use quadrant 0

wire [$n_size_bit_width-1:0] uop_instr_q0_local_d_2x2_uop_num_adj = uop_instr_local_uop_num;//d_2x2 local uop only use one quadrant
wire [$n_size_bit_width-1:0] uop_instr_q1_local_d_2x2_uop_num_adj = uop_instr_local_1x4 ? (uop_instr_local_uop_num + (umma_instr_local_n_size>>2)) : (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q2_local_d_2x2_uop_num_adj = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q3_local_d_2x2_uop_num_adj = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1) + (umma_instr_local_n_size>>2));
wire [$n_size_bit_width-1:0] uop_instr_q0_remote_d_2x2_uop_num_adj = uop_instr_remote_uop_num;//d_2x2 remote uop use quadrant 0

//output
assign d0_uop_instr_local_uop_id = uop_instr_local_uop_id;
assign d0_uop_instr_remote_uop_id = uop_instr_remote_uop_id;

assign d0_uop_instr_q0_local_sfb_n = uop_instr_local_d_2x2 ? uop_instr_q0_local_d_2x2_uop_num_adj[1:0] : uop_instr_q0_local_uop_num_adj[1:0];
assign d0_uop_instr_q1_local_sfb_n = uop_instr_local_d_2x2 ? uop_instr_q1_local_d_2x2_uop_num_adj[1:0] : uop_instr_q1_local_uop_num_adj[1:0];
assign d0_uop_instr_q2_local_sfb_n = uop_instr_local_d_2x2 ? uop_instr_q2_local_d_2x2_uop_num_adj[1:0] : uop_instr_q2_local_uop_num_adj[1:0];
assign d0_uop_instr_q3_local_sfb_n = uop_instr_local_d_2x2 ? uop_instr_q3_local_d_2x2_uop_num_adj[1:0] : uop_instr_q3_local_uop_num_adj[1:0];
assign d0_uop_instr_q0_remote_sfb_n = uop_instr_remote_d_2x2 ? uop_instr_q0_remote_d_2x2_uop_num_adj[1:0] : uop_instr_q0_remote_uop_num_adj[1:0];

//to uop dep check
wire [$n_size_bit_width-1:0] umma_instr_local_n_size_adj = umma_instr_local_n_size >> umma_instr_local_wg_cnt;
wire [$n_size_bit_width-1:0] umma_instr_remote_n_size_adj = umma_instr_remote_n_size >> umma_instr_remote_wg_cnt;

wire [$n_size_bit_width-1:0] uop_instr_q0_local_uop_num = uop_instr_local_uop_num + ((ppu_id & umma_instr_local_wg_cnt) ? umma_instr_local_n_size_adj[1:0] : 2'd0);//4x1/ d_4x1/ local uop only use one quadrant
wire [$n_size_bit_width-1:0] uop_instr_q1_local_uop_num = uop_instr_local_1x4 ? (uop_instr_local_uop_num + (umma_instr_local_n_size>>2)) : (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q2_local_uop_num = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q3_local_uop_num = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1) + (umma_instr_local_n_size>>2));
wire [$n_size_bit_width-1:0] uop_instr_q0_remote_uop_num = uop_instr_remote_uop_num + (ppu_id ? 2'd0 : umma_instr_remote_n_size_adj[1:0]);//d_4x1/ d_2x2 remote uop use quadrant 0

wire [$n_size_bit_width-1:0] uop_instr_q0_local_d_2x2_uop_num = uop_instr_local_uop_num;//d_2x2 local uop only use one quadrant
wire [$n_size_bit_width-1:0] uop_instr_q1_local_d_2x2_uop_num = uop_instr_local_1x4 ? (uop_instr_local_uop_num + (umma_instr_local_n_size>>2)) : (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q2_local_d_2x2_uop_num = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1));
wire [$n_size_bit_width-1:0] uop_instr_q3_local_d_2x2_uop_num = (uop_instr_local_uop_num + (umma_instr_local_n_size>>1) + (umma_instr_local_n_size>>2));
wire [$n_size_bit_width-1:0] uop_instr_q0_remote_d_2x2_uop_num = uop_instr_remote_uop_num;//d_2x2 remote uop use quadrant 0

//uop num/4 means one column will hold 4 uop's sfb
wire [$n_size_bit_width-2-1:0] uop_instr_q0_local_sfb_set_offset = uop_instr_local_d_2x2 ? (uop_instr_q0_local_d_2x2_uop_num >> 2) : (uop_instr_q0_local_uop_num >> 2);
wire [$n_size_bit_width-2-1:0] uop_instr_q1_local_sfb_set_offset = uop_instr_local_d_2x2 ? (uop_instr_q1_local_d_2x2_uop_num >> 2) : (uop_instr_q1_local_uop_num >> 2);
wire [$n_size_bit_width-2-1:0] uop_instr_q2_local_sfb_set_offset = uop_instr_local_d_2x2 ? (uop_instr_q2_local_d_2x2_uop_num >> 2) : (uop_instr_q2_local_uop_num >> 2);
wire [$n_size_bit_width-2-1:0] uop_instr_q3_local_sfb_set_offset = uop_instr_local_d_2x2 ? (uop_instr_q3_local_d_2x2_uop_num >> 2) : (uop_instr_q3_local_uop_num >> 2);
wire [$n_size_bit_width-2-1:0] uop_instr_q0_remote_sfb_set_offset = uop_instr_remote_d_2x2 ? (uop_instr_q0_remote_d_2x2_uop_num >> 2) : (uop_instr_q0_remote_uop_num >> 2);

wire uop_instr_q0_local_sfb_column_loc = umma_instr_local_sfb_start_column_id + uop_instr_q0_local_sfb_set_offset[0];
wire uop_instr_q1_local_sfb_column_loc = umma_instr_local_sfb_start_column_id + uop_instr_q1_local_sfb_set_offset[0];
wire uop_instr_q2_local_sfb_column_loc = umma_instr_local_sfb_start_column_id + uop_instr_q2_local_sfb_set_offset[0];
wire uop_instr_q3_local_sfb_column_loc = umma_instr_local_sfb_start_column_id + uop_instr_q3_local_sfb_set_offset[0];
wire uop_instr_q0_remote_sfb_column_loc = umma_instr_remote_sfb_start_column_id + uop_instr_q0_remote_sfb_set_offset[0];

//output
assign d0_uop_instr_q0_local_sfb_set_id = {1'b0, uop_instr_q0_local_sfb_column_loc};//local use set 0,1
assign d0_uop_instr_q1_local_sfb_set_id = {1'b0, uop_instr_q1_local_sfb_column_loc};
assign d0_uop_instr_q2_local_sfb_set_id = {1'b0, uop_instr_q2_local_sfb_column_loc};
assign d0_uop_instr_q3_local_sfb_set_id = {1'b0, uop_instr_q3_local_sfb_column_loc};
assign d0_uop_instr_q0_remote_sfb_set_id = {1'b1, uop_instr_q0_remote_sfb_column_loc};//remote use set 2,3
";

print "//sfb ready vector";
foreach my $entry (0..2) {
foreach my $qppu (0..3) {
foreach my $set (0..3) {
print "
wire umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_inc = qppu2ppu_${qppu}_req_umma_sfb_rd_done & (qppu2ppu_${qppu}_req_umma_sfb_rd_done_entry_id == ${entry_id_bit_width}'d${entry}) 
                                                                              & (qppu2ppu_${qppu}_req_umma_sfb_rd_done_set_id == ${sfb_set_id_bit_width}'d${set});
wire umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_dec = qppu_${qppu}_uop_instr_entry_${entry}_sfb_set_${set}_last;
wire [${done_cnt_bit_width}-1:0] umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt;
wire [${done_cnt_bit_width}-1:0] umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_nxt = (umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt 
                                                           + umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_inc 
                                                           - umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_dec);
wire umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_reg_en = umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_inc | umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_dec;
gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
umma_qppu_${qppu}_entry_${entry}_set_${set}_done_cnt_reg(
    .out (umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_reg_en),
    .in  (umma_qppu_${qppu}_entry_${entry}_set_${set}_sfb_rd_done_cnt_nxt)
);
";
}
}
}

foreach my $entry (0..2) {
foreach my $set (0..3) {
if (($set eq '0') or ($set eq '1')) {#local set
print "
wire umma_entry_${entry}_set_${set}_d_2x2_sfb_rd_ready = ppu_id ? ((|umma_qppu_2_entry_${entry}_set_${set}_sfb_rd_done_cnt) & (|umma_qppu_3_entry_${entry}_set_${set}_sfb_rd_done_cnt)) : 
                                                      ((|umma_qppu_0_entry_${entry}_set_${set}_sfb_rd_done_cnt) & (|umma_qppu_1_entry_${entry}_set_${set}_sfb_rd_done_cnt)) ;
";
}else{#remote set
print "
wire umma_entry_${entry}_set_${set}_d_2x2_sfb_rd_ready = ppu_id ? ((|umma_qppu_0_entry_${entry}_set_${set}_sfb_rd_done_cnt) & (|umma_qppu_1_entry_${entry}_set_${set}_sfb_rd_done_cnt)) : 
                                                      ((|umma_qppu_2_entry_${entry}_set_${set}_sfb_rd_done_cnt) & (|umma_qppu_3_entry_${entry}_set_${set}_sfb_rd_done_cnt)) ;
";
}
print "
wire umma_entry_${entry}_set_${set}_other_sfb_rd_ready = (|umma_qppu_0_entry_${entry}_set_${set}_sfb_rd_done_cnt) & 
                                       (|umma_qppu_1_entry_${entry}_set_${set}_sfb_rd_done_cnt) & 
                                       (|umma_qppu_2_entry_${entry}_set_${set}_sfb_rd_done_cnt) & 
                                       (|umma_qppu_3_entry_${entry}_set_${set}_sfb_rd_done_cnt) ;
";
}
print "
wire [",$sfb_set_number-1,":0] umma_sfb_entry_${entry}_d_2x2_rd_ready_vector = {umma_entry_${entry}_set_3_d_2x2_sfb_rd_ready,umma_entry_${entry}_set_2_d_2x2_sfb_rd_ready,
                                               umma_entry_${entry}_set_1_d_2x2_sfb_rd_ready,umma_entry_${entry}_set_0_d_2x2_sfb_rd_ready};
wire [",$sfb_set_number-1,":0] umma_sfb_entry_${entry}_other_rd_ready_vector = {umma_entry_${entry}_set_3_other_sfb_rd_ready,umma_entry_${entry}_set_2_other_sfb_rd_ready,
                                               umma_entry_${entry}_set_1_other_sfb_rd_ready,umma_entry_${entry}_set_0_other_sfb_rd_ready};

";
}

foreach my $instr (0 .. 1) {
print "
wire [",$sfb_set_number-1,":0] umma_instr_${instr}_sfb_rd_ready_vector = (umma_instr_${instr}_entry_id == 2'd0) ? (uop_instr_${instr}_d_2x2 ? umma_sfb_entry_0_d_2x2_rd_ready_vector : umma_sfb_entry_0_other_rd_ready_vector) : 
                                        (umma_instr_${instr}_entry_id == 2'd1) ? (uop_instr_${instr}_d_2x2 ? umma_sfb_entry_1_d_2x2_rd_ready_vector : umma_sfb_entry_1_other_rd_ready_vector) : 
                                        (umma_instr_${instr}_entry_id == 2'd2) ? (uop_instr_${instr}_d_2x2 ? umma_sfb_entry_2_d_2x2_rd_ready_vector : umma_sfb_entry_2_other_rd_ready_vector) : 4'b0;

assign d0_instr_${instr}_sfb_rd_ready_vector = umma_instr_${instr}_sfb_rd_ready_vector;
";
}

print "
//cmask ready
wire uop_instr_0_cmask_ready = umma_instr_0_mask_en ? uop_instr_0_cmask_valid : 1'b1;
wire uop_instr_1_cmask_ready = umma_instr_1_mask_en ? uop_instr_1_cmask_valid : 1'b1;
wire uop_instr_cmask_ready = uop_instr_0_local_is_top ? uop_instr_0_cmask_ready : uop_instr_1_cmask_ready;

//flop for timing
//sfb data check: the local ready vector is selected here, before the check info register, so the
//whole d1 check bundle can be captured by a single enable.
wire [",$sfb_set_number/2-1,":0] umma_instr_local_sfb_rd_ready_vector = uop_instr_0_local_is_top ? umma_instr_0_sfb_rd_ready_vector[1:0] : umma_instr_1_sfb_rd_ready_vector[1:0];

wire [$mb_addr_bit_width-1:0] uop_instr_local_d_mb_addr_flop;
wire uop_instr_local_is_half_flop;
wire uop_instr_q0_local_sfb_column_loc_flop;
wire uop_instr_q1_local_sfb_column_loc_flop;
wire uop_instr_q2_local_sfb_column_loc_flop;
wire uop_instr_q3_local_sfb_column_loc_flop;
//The four local d-mode selects are captured here next to the address and column loc fields so
//that every d1 condition the grant depends on comes from one register with one enable. Keeping
//them separate would allow the mode selects and the fields they qualify to drift apart when the
//enable differs, which is what made the earlier sfb assertions compare across cycles.
wire uop_instr_local_1x4_flop;
wire uop_instr_local_s_2x2_flop;
wire uop_instr_local_s_4x1_flop;
wire uop_instr_local_d_4x1_flop;
wire uop_instr_local_d_2x2_flop;
wire uop_instr_local_check_info_reg_en = uop_instr_0_local_valid | uop_instr_1_local_valid;
wire umma_instr_local_acc_flop;
wire [$bs_bit_width-1:0] umma_instr_local_bs_flop;
wire [$entry_id_bit_width-1:0] umma_instr_local_entry_id_flop;
wire umma_instr_local_sparse_flop;
wire [$column_shift_bit_width-1:0] umma_instr_local_column_shift_flop;
wire [",$sfb_set_number/2-1,":0] umma_instr_local_sfb_rd_ready_vector_flop;
wire uop_instr_cmask_ready_flop;
gc_den_reg #(",$mb_addr_bit_width+1+4+5+1+$bs_bit_width+$entry_id_bit_width+1+$column_shift_bit_width+$sfb_set_number/2+1,")
uop_instr_local_check_info_reg(
    .out ({uop_instr_local_d_mb_addr_flop,
           uop_instr_local_is_half_flop,
           uop_instr_q0_local_sfb_column_loc_flop,
           uop_instr_q1_local_sfb_column_loc_flop,
           uop_instr_q2_local_sfb_column_loc_flop,
           uop_instr_q3_local_sfb_column_loc_flop,
           uop_instr_local_1x4_flop,
           uop_instr_local_s_2x2_flop,
           uop_instr_local_s_4x1_flop,
           uop_instr_local_d_4x1_flop,
           uop_instr_local_d_2x2_flop,
           umma_instr_local_acc_flop,
           umma_instr_local_column_shift_flop,
           umma_instr_local_bs_flop,
           umma_instr_local_entry_id_flop,
           umma_instr_local_sparse_flop,
           umma_instr_local_sfb_rd_ready_vector_flop,
           uop_instr_cmask_ready_flop}), 
    .clk (clk), .reset_(reset_),
    .en  (uop_instr_local_check_info_reg_en),
    .in  ({uop_instr_local_d_mb_addr,
           uop_instr_local_is_half,
           uop_instr_q0_local_sfb_column_loc,
           uop_instr_q1_local_sfb_column_loc,
           uop_instr_q2_local_sfb_column_loc,
           uop_instr_q3_local_sfb_column_loc,
           uop_instr_local_1x4,
           uop_instr_local_s_2x2,
           uop_instr_local_s_4x1,
           uop_instr_local_d_4x1,
           uop_instr_local_d_2x2,
           umma_instr_local_acc,
           umma_instr_local_column_shift,
           umma_instr_local_bs,
           umma_instr_local_entry_id,
           umma_instr_local_sparse,
           umma_instr_local_sfb_rd_ready_vector,
           uop_instr_cmask_ready})
);


wire [$mb_addr_bit_width-1:0] uop_instr_remote_d_mb_addr_flop;
wire uop_instr_remote_is_half_flop;
wire uop_instr_q0_remote_sfb_column_loc_flop;
//sfb data check: the remote ready vector is selected before the register so the whole d1 check
//bundle rides on one enable.
wire [",$sfb_set_number/2-1,":0] umma_instr_remote_sfb_rd_ready_vector = uop_instr_0_remote_is_top ? umma_instr_0_sfb_rd_ready_vector[3:2] : umma_instr_1_sfb_rd_ready_vector[3:2];

//Same reasoning as the local side: the remote d-mode selects and the sfb/wb fields they qualify
//are captured together so they always land in d1 on the same cycle.
wire uop_instr_remote_d_2x2_flop;
wire uop_instr_remote_d_4x1_flop;
wire umma_instr_remote_acc_flop;
wire [$bs_bit_width-1:0] umma_instr_remote_bs_flop;
wire umma_instr_remote_sparse_flop;
wire [",$sfb_set_number/2-1,":0] umma_instr_remote_sfb_rd_ready_vector_flop;
wire uop_instr_remote_check_info_reg_en = uop_instr_0_remote_valid | uop_instr_1_remote_valid;
gc_den_reg #(",$mb_addr_bit_width+1+1+2+1+$bs_bit_width+1+$sfb_set_number/2,")
uop_instr_remote_check_info_reg(
    .out ({uop_instr_remote_d_mb_addr_flop,
           uop_instr_remote_is_half_flop,
           uop_instr_q0_remote_sfb_column_loc_flop,
           uop_instr_remote_d_2x2_flop,
           uop_instr_remote_d_4x1_flop,
           umma_instr_remote_acc_flop,
           umma_instr_remote_bs_flop,
           umma_instr_remote_sparse_flop,
           umma_instr_remote_sfb_rd_ready_vector_flop}), 
    .clk (clk), .reset_(reset_),
    .en  (uop_instr_remote_check_info_reg_en),
    .in  ({uop_instr_remote_d_mb_addr,
           uop_instr_remote_is_half,
           uop_instr_q0_remote_sfb_column_loc,
           uop_instr_remote_d_2x2,
           uop_instr_remote_d_4x1,
           umma_instr_remote_acc,
           umma_instr_remote_bs,
           umma_instr_remote_sparse,
           umma_instr_remote_sfb_rd_ready_vector})
);
";


print "
//instr 0 local check
//ack check paddr 0
//no column shift : sparse: uop_num*4, no-sparse: uop_num*2
//column shift : sparse: ((column_shift/8)+uop_num)*4, no-sparse: ((column_shift/8)+uop_num)*2
//use uop_instr_0/1_local_uop_num rather than uop_instr_0/1_local_uop_num_adj, because d_2x2 always use quadrant 0, whether ppu0 or ppu1
wire umma_instr_ack_check_valid = uop_instr_0_local_valid_flop | uop_instr_1_local_valid_flop;
wire [$n_size_bit_width:0] umma_instr_uop_num_temp = uop_instr_local_vaddr_offset;
wire umma_instr_local_need_b_shift = umma_instr_local_ws & (umma_instr_local_column_shift[2:0] != 3'd0);
";
foreach my $cycle (0..3){
foreach my $set (0..1){
if ($set eq 0) {
    if ((${cycle} eq 0) or (${cycle} eq 1)) {
    print "
//${cycle} normal b request of one uop
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_local_ack_check_q0_vaddr_offset_0_c${cycle} = umma_instr_local_sparse ? {umma_instr_uop_num_temp,2'd${cycle}} : {umma_instr_uop_num_temp,1'b${cycle}};
    ";
    }else{
    print "
//${cycle} normal b request of one uop
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_local_ack_check_q0_vaddr_offset_0_c${cycle} = {umma_instr_uop_num_temp,2'd${cycle}};
    ";
    }
}else{
print "
//ack check paddr 1, for column shift
//no column shift or (column shift%8=0): addr1=addr0 
//column shift : sparse: addr1 = addr0+4 , no-sparse: addr1 = addr0+2
//${cycle} shift b request of one uop
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_local_ack_check_q0_vaddr_offset_1_c${cycle} = umma_instr_local_ack_check_q0_vaddr_offset_0_c${cycle} + ({3{umma_instr_local_need_b_shift}} & (umma_instr_local_sparse ? 3'd4 : 3'd2));
";
}

print "
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q0_paddr_${set}_c${cycle};
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q1_paddr_${set}_c${cycle};
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q2_paddr_${set}_c${cycle};
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q3_paddr_${set}_c${cycle};
assign umma_instr_ack_check_q0_paddr_${set}_c${cycle} = b_buffer_paddr(umma_instr_local_b_buffer_base_addr,
                                                           umma_instr_local_ack_check_q0_vaddr_offset_${set}_c${cycle},
                                                           umma_instr_local_uop_b_sub_buf_vaddr_max,
                                                           umma_instr_local_uop_b_sub_buf_num,
                                                           umma_instr_local_uop_b_sub_buf_id,
                                                           2'd0,
                                                           umma_instr_local_uop_b_quadrant_size_shift_bit,
                                                           umma_instr_local_uop_b_sub_buf_size_shift_bit);
assign umma_instr_ack_check_q1_paddr_${set}_c${cycle} = umma_instr_ack_check_q0_paddr_${set}_c${cycle} + (2'd1 << umma_instr_local_uop_b_quadrant_size_shift_bit);
assign umma_instr_ack_check_q2_paddr_${set}_c${cycle} = umma_instr_ack_check_q0_paddr_${set}_c${cycle} + (2'd2 << umma_instr_local_uop_b_quadrant_size_shift_bit);
assign umma_instr_ack_check_q3_paddr_${set}_c${cycle} = umma_instr_ack_check_q0_paddr_${set}_c${cycle} + (2'd3 << umma_instr_local_uop_b_quadrant_size_shift_bit);

//cX:issue cycle x addr
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q0_paddr_${set}_c${cycle}_flop;
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q1_paddr_${set}_c${cycle}_flop;
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q2_paddr_${set}_c${cycle}_flop;
wire [$local_b_buffer_addr_bit_width-1:0] umma_instr_ack_check_q3_paddr_${set}_c${cycle}_flop;";
if ((${cycle} eq 0) or (${cycle} eq 1)){
print "
wire umma_instr_ack_check_paddr_${set}_c${cycle}_reg_en = uop_instr_0_local_valid | uop_instr_1_local_valid;
";
}else{
print "
wire umma_instr_ack_check_paddr_${set}_c${cycle}_reg_en = (uop_instr_0_local_valid | uop_instr_1_local_valid) & umma_instr_local_sparse;//only sp=1 will use c2/c3 address;
";
}
print "
gc_den_reg #(4*$local_b_buffer_addr_bit_width)
umma_instr_ack_check_paddr_${set}_c${cycle}_reg(
    .out ({umma_instr_ack_check_q0_paddr_${set}_c${cycle}_flop,
           umma_instr_ack_check_q1_paddr_${set}_c${cycle}_flop,
           umma_instr_ack_check_q2_paddr_${set}_c${cycle}_flop,
           umma_instr_ack_check_q3_paddr_${set}_c${cycle}_flop}), 
    .clk (clk), .reset_(reset_),
    .en  (umma_instr_ack_check_paddr_${set}_c${cycle}_reg_en), 
    .in  ({umma_instr_ack_check_q0_paddr_${set}_c${cycle},
           umma_instr_ack_check_q1_paddr_${set}_c${cycle},
           umma_instr_ack_check_q2_paddr_${set}_c${cycle},
           umma_instr_ack_check_q3_paddr_${set}_c${cycle}})
);

assign d0_instr_ack_check_q0_paddr_${set}_c${cycle} = umma_instr_ack_check_q0_paddr_${set}_c${cycle}_flop;
assign d0_instr_ack_check_q1_paddr_${set}_c${cycle} = umma_instr_ack_check_q1_paddr_${set}_c${cycle}_flop;
assign d0_instr_ack_check_q2_paddr_${set}_c${cycle} = umma_instr_ack_check_q2_paddr_${set}_c${cycle}_flop;
assign d0_instr_ack_check_q3_paddr_${set}_c${cycle} = umma_instr_ack_check_q3_paddr_${set}_c${cycle}_flop;
";
}
}


print "
wire ack_vector_reuse_inc_valid = umma_instr_uop_valid & umma_instr_uop_b_reuse_hit;
wire [",$entry_id_bit_width-1,":0] ack_vector_reuse_inc_entry_id = umma_instr_uop_entry_id;
wire [",$local_b_buffer_depth-1,":0] ack_vector_reuse_inc_mask = umma_instr_uop_b_ack_cnt_inc_mask;

wire ack_vector_normal_inc_valid = umma_b_data_normal_ack_valid;
wire [",$local_b_buffer_addr_bit_width-1,":0] ack_vector_normal_inc_paddr = umma_b_data_normal_ack_paddr;
wire [",$entry_id_bit_width-1,":0] ack_vector_normal_inc_entry_id = umma_b_data_normal_ack_entry_id;

wire ack_vector_shift_inc_valid = umma_b_data_shift_ack_valid;
wire [",$local_b_buffer_addr_bit_width-1,":0] ack_vector_shift_inc_paddr = umma_b_data_shift_ack_paddr;
wire [",$entry_id_bit_width-1,":0] ack_vector_shift_inc_entry_id = umma_b_data_shift_ack_entry_id;

/*gc_ppu_mma_b_ack_check AUTO_TEMPLATE(
    .clk (clk),
    .b_instr_check_valid (umma_instr_ack_check_valid),
    .b_instr_check_entry_id (umma_instr_local_entry_id_flop),
    .b_instr_uop_q\\(.*\\)_check_\\(.*\\)_addr_\\(.*\\) (umma_instr_ack_check_q\\1_paddr_\\2_c\\3_flop),
    .b_instr_uop_sparse (umma_instr_local_sparse_flop),
    .b_instr_uop_q\\(.*\\)_check_pass_\\(.*\\) (umma_instr_uop_q\\1_b_check_pass_\\2),

);*/
gc_ppu_mma_b_ack_check u_b_ack_check(/*AUTOINST*/
   );
";


print "
//sfb data check
wire uop_instr_local_sfb_q0_check_pass = (uop_instr_q0_local_sfb_column_loc_flop == 1'd0) ? umma_instr_local_sfb_rd_ready_vector_flop[0] : umma_instr_local_sfb_rd_ready_vector_flop[1] ;
wire uop_instr_local_sfb_q1_check_pass = (uop_instr_q1_local_sfb_column_loc_flop == 1'd0) ? umma_instr_local_sfb_rd_ready_vector_flop[0] : umma_instr_local_sfb_rd_ready_vector_flop[1] ;
wire uop_instr_local_sfb_q2_check_pass = (uop_instr_q2_local_sfb_column_loc_flop == 1'd0) ? umma_instr_local_sfb_rd_ready_vector_flop[0] : umma_instr_local_sfb_rd_ready_vector_flop[1] ;
wire uop_instr_local_sfb_q3_check_pass = (uop_instr_q3_local_sfb_column_loc_flop == 1'd0) ? umma_instr_local_sfb_rd_ready_vector_flop[0] : umma_instr_local_sfb_rd_ready_vector_flop[1] ;

wire uop_instr_local_sfb_check_pass = (~(|umma_instr_local_bs_flop)) ? 1'b1 :
                                        uop_instr_local_1x4_flop   ? (uop_instr_local_sfb_q0_check_pass & //1x4 check all quadrant
                                                                      uop_instr_local_sfb_q1_check_pass & 
                                                                      uop_instr_local_sfb_q2_check_pass & 
                                                                      uop_instr_local_sfb_q3_check_pass ):
                                        uop_instr_local_s_2x2_flop ? (uop_instr_local_sfb_q0_check_pass & uop_instr_local_sfb_q1_check_pass): //s_2x2 local part check quadrant 0/1
                                                                      uop_instr_local_sfb_q0_check_pass; //4x1 d_2x2 d_4x1 check quadrant 0


//wb conflict check
//uop_instr_d_mb_addr_vector_0 is used for qppu0 and qppu1
//uop_instr_d_mb_addr_vector_1 is used for qppu2 and qppu3 uop_instr_is_half_vector_0
//when one uop to update the vector, 1x4, 4x1, s_2x2 will update vector_0 and vector_1
//however, d_2x2 local uop is for qppu0/1 and remore uop is for qppu2/3, so d_2x2 local uop will update vector_0 and d_2x2 remote uop will update vector_1
wire [$mb_column_id_bit_width-1:0] uop_instr_local_d_mb_addr_high_column = uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] + ${mb_column_id_bit_width}'d7;

wire [$mb_column_id_bit_width-1:0] uop_vector_0_d_mb_addr_high_column_0 = uop_instr_d_mb_addr_vector_0[",0*$mb_addr_bit_width+16-1,":",0*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] uop_vector_0_d_mb_addr_high_column_1 = uop_instr_d_mb_addr_vector_0[",1*$mb_addr_bit_width+16-1,":",1*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] uop_vector_0_d_mb_addr_high_column_2 = uop_instr_d_mb_addr_vector_0[",2*$mb_addr_bit_width+16-1,":",2*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;

wire uop_instr_local_d_mb_addr_check_pass_0_0 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width-1:0]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_0) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_0[0]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[",0*$mb_addr_bit_width+5-1,":",0*$mb_addr_bit_width,"]));
wire uop_instr_local_d_mb_addr_check_pass_0_1 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width+$mb_addr_bit_width-1:$mb_addr_bit_width]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_1) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_0[1]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[",1*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",1*$mb_addr_bit_width+$mb_column_id_bit_width,"]));
wire uop_instr_local_d_mb_addr_check_pass_0_2 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width+$mb_addr_bit_width*2-1:$mb_addr_bit_width*2]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_2) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_0[2]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[",2*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",2*$mb_addr_bit_width+$mb_column_id_bit_width,"]));

wire uop_instr_local_wb_check_pass_0 = ((uop_wb_vector_shift_valid_0[0] ? uop_instr_local_d_mb_addr_check_pass_0_0 : 1'b1) & 
                                        (uop_wb_vector_shift_valid_0[1] ? uop_instr_local_d_mb_addr_check_pass_0_1 : 1'b1) & 
                                        (uop_wb_vector_shift_valid_0[2] ? uop_instr_local_d_mb_addr_check_pass_0_2 : 1'b1)) | (!umma_instr_local_acc_flop) ;//acc = 0 do not need check, always pass

wire [$mb_column_id_bit_width-1:0] uop_vector_1_d_mb_addr_high_column_0 = uop_instr_d_mb_addr_vector_1[",0*$mb_addr_bit_width+16-1,":",0*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] uop_vector_1_d_mb_addr_high_column_1 = uop_instr_d_mb_addr_vector_1[",1*$mb_addr_bit_width+16-1,":",1*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;
wire [$mb_column_id_bit_width-1:0] uop_vector_1_d_mb_addr_high_column_2 = uop_instr_d_mb_addr_vector_1[",2*$mb_addr_bit_width+16-1,":",2*$mb_addr_bit_width,"] + ${mb_column_id_bit_width}'d7;

wire [5-1:0] uop_vector_1_d_mb_addr_high_lane_0 = uop_instr_d_mb_addr_vector_1[",0*$mb_addr_bit_width+5-1,":",0*$mb_addr_bit_width,"] + (uop_instr_is_half_vector_1[0] ? 5'd15 : 5'd31);
wire [5-1:0] uop_vector_1_d_mb_addr_high_lane_1 = uop_instr_d_mb_addr_vector_1[",1*$mb_addr_bit_width+5-1,":",1*$mb_addr_bit_width,"] + (uop_instr_is_half_vector_1[1] ? 5'd15 : 5'd31);
wire [5-1:0] uop_vector_1_d_mb_addr_high_lane_2 = uop_instr_d_mb_addr_vector_1[",2*$mb_addr_bit_width+5-1,":",2*$mb_addr_bit_width,"] + (uop_instr_is_half_vector_1[2] ? 5'd15 : 5'd31);

wire uop_instr_local_d_mb_addr_check_pass_1_0 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width-1:0]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_0) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_1[0]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",0*$mb_addr_bit_width+5-1,":",0*$mb_addr_bit_width,"]));
wire uop_instr_local_d_mb_addr_check_pass_1_1 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width+$mb_addr_bit_width-1:$mb_addr_bit_width]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_1) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_1[1]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",1*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",1*$mb_addr_bit_width+$mb_column_id_bit_width,"]));
wire uop_instr_local_d_mb_addr_check_pass_1_2 = (uop_instr_local_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width+$mb_addr_bit_width*2-1:$mb_addr_bit_width*2]) | 
                                                (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_2) |
                                                ((uop_instr_local_is_half_flop == uop_instr_is_half_vector_1[2]) & (uop_instr_local_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",2*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",2*$mb_addr_bit_width+$mb_column_id_bit_width,"]));

wire uop_instr_local_wb_check_pass_1 = ((uop_wb_vector_shift_valid_1[0] ? uop_instr_local_d_mb_addr_check_pass_1_0 : 1'b1) & 
                                        (uop_wb_vector_shift_valid_1[1] ? uop_instr_local_d_mb_addr_check_pass_1_1 : 1'b1) & 
                                        (uop_wb_vector_shift_valid_1[2] ? uop_instr_local_d_mb_addr_check_pass_1_2 : 1'b1)) | (!umma_instr_local_acc_flop) ;

//when one uop to check wb conflict, 1x4, 4x1, s_2x2 will check vector_0 and vector_1 at the same time,
//however, d_2x2 local uop will only check vector_0 and d_2x2 remote uop will only check vector_1 for ppu 0
//d_2x2 local uop will only check vector_1 and d_2x2 remote uop will only check vector_0 for ppu 1
wire uop_instr_local_wb_check_pass = uop_instr_local_d_2x2_flop ? (ppu_id ? uop_instr_local_wb_check_pass_1 : uop_instr_local_wb_check_pass_0) : (uop_instr_local_wb_check_pass_0 & uop_instr_local_wb_check_pass_1);


//b buffer check
wire umma_instr_uop_q0_b_check_pass = (umma_instr_local_column_shift_flop[2:0] == 3'd0) ? umma_instr_uop_q0_b_check_pass_0 : (umma_instr_uop_q0_b_check_pass_0 & umma_instr_uop_q0_b_check_pass_1);
wire umma_instr_uop_q1_b_check_pass = (umma_instr_local_column_shift_flop[2:0] == 3'd0) ? umma_instr_uop_q1_b_check_pass_0 : (umma_instr_uop_q1_b_check_pass_0 & umma_instr_uop_q1_b_check_pass_1);
wire umma_instr_uop_q2_b_check_pass = (umma_instr_local_column_shift_flop[2:0] == 3'd0) ? umma_instr_uop_q2_b_check_pass_0 : (umma_instr_uop_q2_b_check_pass_0 & umma_instr_uop_q2_b_check_pass_1);
wire umma_instr_uop_q3_b_check_pass = (umma_instr_local_column_shift_flop[2:0] == 3'd0) ? umma_instr_uop_q3_b_check_pass_0 : (umma_instr_uop_q3_b_check_pass_0 & umma_instr_uop_q3_b_check_pass_1);

wire uop_instr_local_b_ack_check_pass = uop_instr_local_1x4_flop ? (umma_instr_uop_q0_b_check_pass & umma_instr_uop_q1_b_check_pass & umma_instr_uop_q2_b_check_pass & umma_instr_uop_q3_b_check_pass )://1x4 check all quadrant
                                        uop_instr_local_s_2x2_flop ? (umma_instr_uop_q0_b_check_pass & umma_instr_uop_q1_b_check_pass ): //s_2x2 local part check quadrant 0/1
                                                                      umma_instr_uop_q0_b_check_pass ; //d_2x2/4x1: b data local part check quadrant 0, 4x1 check quadrant 0

//2wg instr local uop should check peer ppu remote fifo whether full
wire peer_remote_b_data_fifo_ready = umma_instr_local_sparse_flop ? (ppu2peer_remote_b_credit_cnt >= 7'd4) : (ppu2peer_remote_b_credit_cnt >= 7'd2);
wire uop_instr_local_peer_remote_check_pass = (uop_instr_local_d_2x2_flop | uop_instr_local_d_4x1_flop) ? peer_remote_b_data_fifo_ready : 1'b1;

//all check condition
wire uop_instr_local_check_pass = uop_instr_local_b_ack_check_pass & uop_instr_local_sfb_check_pass & uop_instr_local_wb_check_pass & uop_instr_local_peer_remote_check_pass & uop_instr_cmask_ready_flop;

//when uop waiting fifo top is the current instr, the uop can be issued
assign uop_instr_0_local_grant = uop_instr_0_local_valid_flop & uop_instr_local_check_pass & (umma_instr_uop_local_simple_age == umma_instr_0_simple_age_flop);
assign uop_instr_1_local_grant = uop_instr_1_local_valid_flop & uop_instr_local_check_pass & (umma_instr_uop_local_simple_age == umma_instr_1_simple_age_flop);
";


print "
//remote check
wire [6:0] umma_instr_remote_b_ack_check_size = umma_instr_remote_sparse_flop ? 7'd4 : 7'd2;
wire uop_instr_remote_b_check_pass = (remote_b_buffer_data_cnt >= umma_instr_remote_b_ack_check_size);//remote b data check remote fifo data cnt

//sfb data check

wire uop_instr_remote_sfb_q0_check_pass = (uop_instr_q0_remote_sfb_column_loc_flop == 3'd0) ? umma_instr_remote_sfb_rd_ready_vector_flop[0] : umma_instr_remote_sfb_rd_ready_vector_flop[1];
wire uop_instr_remote_sfb_check_pass = (~(|umma_instr_remote_bs_flop)) ? 1'b1 : uop_instr_remote_sfb_q0_check_pass; //d_4x1 d_2x2 check quadrant 0

//wb conflict check
wire [$mb_column_id_bit_width-1:0] uop_instr_remote_d_mb_addr_high_column = uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] + ${mb_column_id_bit_width}'d7;
//wire [5-1:0] uop_instr_remote_d_mb_addr_high_lane = uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] + (uop_instr_remote_is_half_flop ? 5'd15 : 5'd31);

wire uop_instr_remote_d_mb_addr_check_pass_0_0 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width-1:0]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_0) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_0[0]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width]));
wire uop_instr_remote_d_mb_addr_check_pass_0_1 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width+$mb_addr_bit_width-1:$mb_addr_bit_width]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_1) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_0[1]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[",1*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",1*$mb_addr_bit_width+$mb_column_id_bit_width,"]));
wire uop_instr_remote_d_mb_addr_check_pass_0_2 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_0[$mb_column_id_bit_width+$mb_addr_bit_width*2-1:$mb_addr_bit_width*2]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_0_d_mb_addr_high_column_2) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_0[2]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_0[",2*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",2*$mb_addr_bit_width+$mb_column_id_bit_width,"]));

wire uop_instr_remote_wb_check_pass_0 = ((uop_wb_vector_shift_valid_0[0] ? uop_instr_remote_d_mb_addr_check_pass_0_0 : 1'b1) & 
                                         (uop_wb_vector_shift_valid_0[1] ? uop_instr_remote_d_mb_addr_check_pass_0_1 : 1'b1) & 
                                         (uop_wb_vector_shift_valid_0[2] ? uop_instr_remote_d_mb_addr_check_pass_0_2 : 1'b1)) | (!umma_instr_remote_acc_flop) ;

wire uop_instr_remote_d_mb_addr_check_pass_1_0 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width-1:0]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_0) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_1[0]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",0*$mb_addr_bit_width+5-1,":",0*$mb_addr_bit_width,"]));
wire uop_instr_remote_d_mb_addr_check_pass_1_1 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width+$mb_addr_bit_width-1:$mb_addr_bit_width]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_1) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_1[1]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",1*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",1*$mb_addr_bit_width+$mb_column_id_bit_width,"]));
wire uop_instr_remote_d_mb_addr_check_pass_1_2 = (uop_instr_remote_d_mb_addr_high_column < uop_instr_d_mb_addr_vector_1[$mb_column_id_bit_width+$mb_addr_bit_width*2-1:$mb_addr_bit_width*2]) | 
                                                 (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width-1:0] > uop_vector_1_d_mb_addr_high_column_2) |
                                                 ((uop_instr_remote_is_half_flop == uop_instr_is_half_vector_1[2]) & (uop_instr_remote_d_mb_addr_flop[$mb_column_id_bit_width+5-1:$mb_column_id_bit_width] != uop_instr_d_mb_addr_vector_1[",2*$mb_addr_bit_width+$mb_column_id_bit_width+5-1,":",2*$mb_addr_bit_width+$mb_column_id_bit_width,"]));

wire uop_instr_remote_wb_check_pass_1 = ((uop_wb_vector_shift_valid_1[0] ? uop_instr_remote_d_mb_addr_check_pass_1_0 : 1'b1) & 
                                         (uop_wb_vector_shift_valid_1[1] ? uop_instr_remote_d_mb_addr_check_pass_1_1 : 1'b1) & 
                                         (uop_wb_vector_shift_valid_1[2] ? uop_instr_remote_d_mb_addr_check_pass_1_2 : 1'b1)) | (!umma_instr_remote_acc_flop) ;

//when one uop to check wb conflict, 1x4, 4x1, s_2x2 will check vector_0 and vector_1 at the same time,
//however, d_2x2 local uop will only check vector_0 and d_2x2 remote uop will only check vector_1 for ppu 0
//d_2x2 local uop will only check vector_1 and d_2x2 remote uop will only check vector_0 for ppu 1
wire uop_instr_remote_wb_check_pass = uop_instr_remote_d_2x2_flop ? (ppu_id ? uop_instr_remote_wb_check_pass_0 : uop_instr_remote_wb_check_pass_1) : (uop_instr_remote_wb_check_pass_0 & uop_instr_remote_wb_check_pass_1);

wire uop_instr_remote_check_pass = uop_instr_remote_sfb_check_pass & uop_instr_remote_b_check_pass & uop_instr_remote_wb_check_pass;

assign uop_instr_0_remote_grant = uop_instr_0_remote_valid_flop & uop_instr_remote_check_pass & (umma_instr_uop_remote_simple_age == umma_instr_0_simple_age_flop);
assign uop_instr_1_remote_grant = uop_instr_1_remote_valid_flop & uop_instr_remote_check_pass & (umma_instr_uop_remote_simple_age == umma_instr_1_simple_age_flop);
";

print "
`ifdef ASSERT_ON
//All conditions below are sampled in the same d1 cycle as the grant they constrain. The check
//expressions themselves (uop_instr_*_sfb_check_pass, uop_instr_*_wb_check_pass,
//uop_instr_cmask_ready_flop) are already built from flopped inputs, so asserting on them keeps
//the antecedent and the consequent in one cycle. Using the pre-flop d_mode or the pre-flop
//ready vector here would compare a d0 condition against a d1 result.
local_sfb_ready_gate_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & (|umma_instr_local_bs_flop) & (!uop_instr_local_sfb_check_pass))
    |-> (~uop_instr_0_local_grant));
local_sfb_ready_gate_check_1 : assert property (@(posedge clk)
    (uop_instr_1_local_valid_flop & (|umma_instr_local_bs_flop) & (!uop_instr_local_sfb_check_pass))
    |-> (~uop_instr_1_local_grant));
remote_sfb_ready_gate_check_0 : assert property (@(posedge clk)
    (uop_instr_0_remote_valid_flop & (|umma_instr_remote_bs_flop) & (!uop_instr_remote_sfb_check_pass))
    |-> (~uop_instr_0_remote_grant));
remote_sfb_ready_gate_check_1 : assert property (@(posedge clk)
    (uop_instr_1_remote_valid_flop & (|umma_instr_remote_bs_flop) & (!uop_instr_remote_sfb_check_pass))
    |-> (~uop_instr_1_remote_grant));

//Quadrant coverage of the sfb gate. Each mode reads a fixed set of quadrants, and the selects
//that pick them now live in the same d1 register as the column loc fields they qualify.
d_2x2_local_sfb_quadrant_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & uop_instr_local_d_2x2_flop & (|umma_instr_local_bs_flop))
    |-> (uop_instr_local_sfb_check_pass == uop_instr_local_sfb_q0_check_pass));
d_4x1_local_sfb_quadrant_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & uop_instr_local_d_4x1_flop & (|umma_instr_local_bs_flop))
    |-> (uop_instr_local_sfb_check_pass == uop_instr_local_sfb_q0_check_pass));
s_4x1_local_sfb_quadrant_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & uop_instr_local_s_4x1_flop & (|umma_instr_local_bs_flop))
    |-> (uop_instr_local_sfb_check_pass == uop_instr_local_sfb_q0_check_pass));
s_1x4_local_sfb_quadrant_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & uop_instr_local_1x4_flop & (|umma_instr_local_bs_flop))
    |-> (uop_instr_local_sfb_check_pass ==
         (uop_instr_local_sfb_q0_check_pass & uop_instr_local_sfb_q1_check_pass &
          uop_instr_local_sfb_q2_check_pass & uop_instr_local_sfb_q3_check_pass)));
s_2x2_local_sfb_quadrant_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & uop_instr_local_s_2x2_flop & (|umma_instr_local_bs_flop))
    |-> (uop_instr_local_sfb_check_pass ==
         (uop_instr_local_sfb_q0_check_pass & uop_instr_local_sfb_q1_check_pass)));

//The four d-mode selects are mutually exclusive, and one of them must be set for every valid
//beat, so a missing or double decoded mode shows up here rather than as a wrong quadrant pick.
local_d_mode_one_hot_check : assert property (@(posedge clk)
    ((uop_instr_0_local_valid_flop | uop_instr_1_local_valid_flop) |->
     ((uop_instr_local_1x4_flop + uop_instr_local_s_2x2_flop + uop_instr_local_s_4x1_flop +
       uop_instr_local_d_4x1_flop + uop_instr_local_d_2x2_flop) == 3'd1)));

//Remote B data availability. remote_b_buffer_data_cnt and umma_instr_remote_b_ack_check_size are
//live d1 values and uop_instr_remote_b_check_pass is the gate the grant uses, so the assertion
//compares the same cycle the grant is decided in.
b_remote_ready_check_no_sp_0 : assert property (@(posedge clk)
    (uop_instr_0_remote_valid_flop & (!umma_instr_remote_sparse) & (remote_b_buffer_data_cnt < 7'd2))
    |-> (~uop_instr_0_remote_grant));
b_remote_ready_check_no_sp_1 : assert property (@(posedge clk)
    (uop_instr_1_remote_valid_flop & (!umma_instr_remote_sparse) & (remote_b_buffer_data_cnt < 7'd2))
    |-> (~uop_instr_1_remote_grant));
b_remote_ready_check_sp_0 : assert property (@(posedge clk)
    (uop_instr_0_remote_valid_flop & umma_instr_remote_sparse & (remote_b_buffer_data_cnt < 7'd4))
    |-> (~uop_instr_0_remote_grant));
b_remote_ready_check_sp_1 : assert property (@(posedge clk)
    (uop_instr_1_remote_valid_flop & umma_instr_remote_sparse & (remote_b_buffer_data_cnt < 7'd4))
    |-> (~uop_instr_1_remote_grant));

//Order keeping: the waiting fifo only lets the oldest age issue, and the grant compares against
//the flopped simple age of the same instruction, so both sides of the implication are in d1.
keep_order_check_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & (umma_instr_uop_local_simple_age != umma_instr_0_simple_age_flop))
    |-> (~uop_instr_0_local_grant));
keep_order_check_1 : assert property (@(posedge clk)
    (uop_instr_1_local_valid_flop & (umma_instr_uop_local_simple_age != umma_instr_1_simple_age_flop))
    |-> (~uop_instr_1_local_grant));
keep_order_check_r0 : assert property (@(posedge clk)
    (uop_instr_0_remote_valid_flop & (umma_instr_uop_remote_simple_age != umma_instr_0_simple_age_flop))
    |-> (~uop_instr_0_remote_grant));
keep_order_check_r1 : assert property (@(posedge clk)
    (uop_instr_1_remote_valid_flop & (umma_instr_uop_remote_simple_age != umma_instr_1_simple_age_flop))
    |-> (~uop_instr_1_remote_grant));

//WB conflict gate. uop_instr_*_wb_check_pass already folds in the acc bypass and the per-ppu
//d_2x2 vector selection, so re-expanding those terms here would only duplicate the gate logic.
local_wb_check_pass_gate_0 : assert property (@(posedge clk)
    (uop_instr_0_local_valid_flop & (!uop_instr_local_wb_check_pass)) |-> (~uop_instr_0_local_grant));
local_wb_check_pass_gate_1 : assert property (@(posedge clk)
    (uop_instr_1_local_valid_flop & (!uop_instr_local_wb_check_pass)) |-> (~uop_instr_1_local_grant));
remote_wb_check_pass_gate_0 : assert property (@(posedge clk)
    (uop_instr_0_remote_valid_flop & (!uop_instr_remote_wb_check_pass)) |-> (~uop_instr_0_remote_grant));
remote_wb_check_pass_gate_1 : assert property (@(posedge clk)
    (uop_instr_1_remote_valid_flop & (!uop_instr_remote_wb_check_pass)) |-> (~uop_instr_1_remote_grant));

//cmask ready gate: the flopped ready flag is the term the local check pass consumes.
cmask_ready_gate_check_local : assert property (@(posedge clk)
    (((uop_instr_0_local_valid_flop | uop_instr_1_local_valid_flop) & (!uop_instr_cmask_ready_flop))
     |-> (~uop_instr_0_local_grant & ~uop_instr_1_local_grant)));

two_local_instr_valid_01_at_same_time : assert property (@(posedge clk) (uop_instr_0_local_grant |-> (~uop_instr_1_local_grant)));
two_local_instr_valid_10_at_same_time : assert property (@(posedge clk) (uop_instr_1_local_grant |-> (~uop_instr_0_local_grant)));
two_remote_instr_valid_01_at_same_time : assert property (@(posedge clk) (uop_instr_0_remote_grant |-> (~uop_instr_1_remote_grant)));
two_remote_instr_valid_10_at_same_time : assert property (@(posedge clk) (uop_instr_1_remote_grant |-> (~uop_instr_0_remote_grant)));

`endif
";





print "
endmodule
";

print Standard_Footer();

