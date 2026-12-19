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

my $module_name="gc_ppu_mma_b_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
umma_instr_PC_plus_one,
umma_instr_simple_age,
umma_dbg_b_instr_valid,
umma_dbg_b_reuse_hit_valid,
umma_dbg_b_reuse_hit_PC_plus_one,
ppu2l1lstx_rd_b_req_PC_plus_one,
ppu2l1lstx_rd_b_req_wr_valid,
ppu2l1lstx_rd_b_req_normal_wr_addr,
ppu2l1lstx_rd_b_req_shift_wr_addr,
ppu2l1lstx_rd_b_req_normal_wr_quadrant_id,
ppu2l1lstx_rd_b_req_shift_wr_quadrant_id,
ppu2l1lstx_rd_b_req_is_normal_flag,
ppu2l1lstx_rd_b_req_is_shift_flag,
umma_b_buffer_p_buf_sel,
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

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_B");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "L1LSTX_B_DEBUG");

print "
input                               clk;
input                               reset_;
input                               ppu_id;

input                               umma_instr_valid;
input [",$entry_id_bit_width-1,":0]                         umma_instr_entry_id;
input                               umma_instr_ppu_id;
input [",$group_id_bit_width-1,":0]                         umma_instr_group_id;
input                               umma_instr_wg_cnt;
input                               umma_instr_ws;
input [",$b_sub_buf_num_bit_width-1,":0]                         umma_instr_b_sub_buffer_num;
input                               umma_instr_sparse;
input [",$kind_bit_width-1,":0]                         umma_instr_kind;
input [",$m_size_bit_width-1,":0]                         umma_instr_m_size;
input [",$n_size_bit_width-1,":0]                         umma_instr_n_size; //N>>3
input [",$d_mode_bit_width-1,":0]                         umma_instr_d_mode;
input [",$b_type_bit_width-1,":0]                         umma_instr_b_type; //16bit, 8bit, 32bit
input                               umma_instr_b_trans_en;
input [",$b_buf_sel_bit_width-1,":0]                         umma_instr_p_buf_sel;
input [",$b_buf_sel_bit_width-1,":0]                         umma_instr_v_buf_sel;
input [",$max_shift_bit_width-1,":0]                         umma_instr_max_shift;
input                               umma_instr_b_keep;
input                               umma_instr_b_reuse;
input [",$umma_instr_ls_desc_bit_width-1,":0]                       umma_instr_b_ls_desc_bundle;

input [",$ls_vbase_bit_width-1,":0]                        umma_entry_0_ls_vbase;
input [",$ls_vbase_bit_width-1,":0]                        umma_entry_1_ls_vbase;
input [",$ls_vbase_bit_width-1,":0]                        umma_entry_2_ls_vbase;
";

foreach my $quadrant (0..3){
print "
input                               ref_cnt_q${quadrant}_dec_valid;
input [",$local_b_buffer_addr_bit_width-1,":0]                         ref_cnt_q${quadrant}_dec_addr;";
}

foreach my $quadrant (0..3){
print "
input                               ref_cnt_q${quadrant}_clear_valid;";
}

foreach my $addr (0..7){
foreach my $quadrant (0..3){
print "
input [",$local_b_buffer_addr_bit_width-1,":0]                         ref_cnt_q${quadrant}_clear_addr_shift_${addr};";
}
}

print "
input [7:0]                         ref_cnt_clear_lane_mask;

input                               umma_normal_wr_addr_fifo_full;
input                               umma_shift_wr_addr_fifo_full;

output                              umma_b_read_stm_idle;
output                              umma_b_read_src_done;

output                              umma_b_buffer_wr_addr_fifo_push;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_normal_wr_addr;
output [1:0]                        umma_b_buffer_normal_wr_quadrant_id;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_shift_wr_addr;
output [1:0]                        umma_b_buffer_shift_wr_quadrant_id;
output                              umma_b_buffer_is_shift;
output                              umma_b_buffer_is_normal;

//update entry inst info
output                              umma_b_info_valid;
output [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_base_addr;
output                              umma_b_reuse_hit;
output [",$entry_id_bit_width-1,":0]                        umma_b_entry_id;

output                              umma_b_done_flag;
output [",$b_buf_sel_bit_width-1,":0]                         umma_b_p_buf_sel;
output [",$entry_id_bit_width-1,":0]                        umma_b_done_entry_id;

output                              ack_cnt_inc_mask_update_valid;
output [",$local_b_buffer_depth-1,":0]                             ack_cnt_inc_mask;
output [",$entry_id_bit_width-1,":0]                             ack_cnt_inc_entry_id;

output                              b_read_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
input [$pc_width-1:0]                        umma_instr_PC_plus_one;
input [1:0]                         umma_instr_simple_age;
output                              umma_dbg_b_instr_valid;
output                              umma_dbg_b_reuse_hit_valid;
output [$pc_width-1:0]                        umma_dbg_b_reuse_hit_PC_plus_one;
output [",$b_buf_sel_bit_width-1,":0]                         umma_b_buffer_p_buf_sel;
`endif

//debug register
output                              b_req_queue_ready;
output                              b_rd_req_fifo_empty;
output [2:0]                        b_stm_state;
output                              b_reuse_hit;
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
/*AUTOWIRE*/
";
foreach my $buf (qw(0 1 2 3)) {
print "
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_b${buf}_buffer_base_addr;
";
}


print "
//input flop
wire d0_instr_valid = umma_instr_valid;
wire d1_instr_valid;
gc_dren_reg #(1, {1'b0}) dx_instr_valid_reg(.clk(clk), .reset_(reset_),
  .en(|{d0_instr_valid, d1_instr_valid}),
  .in (d0_instr_valid),
  .out(d1_instr_valid)
);

wire d0_valid_rise_edge = d0_instr_valid & (!d1_instr_valid);
wire d1_valid_rise_edge;

gc_dren_reg #(1, {1'b0}) 
d1_valid_rise_edge_reg(.clk(clk), .reset_(reset_),
  .en(|{d0_valid_rise_edge, d1_valid_rise_edge}),
  .in (d0_valid_rise_edge),
  .out(d1_valid_rise_edge)
);

wire d0_instr_1x4 = (umma_instr_d_mode == S_1X4_F);
wire d0_instr_s_4x1 = (umma_instr_d_mode == S_4X1_H) | (umma_instr_d_mode == S_4X1_F); 
wire d0_instr_d_4x1 = (umma_instr_d_mode == D_4X1_F) | (umma_instr_d_mode == D_4X1_H);//only N/2
wire d0_instr_s_2x2 = (umma_instr_d_mode == S_2X2_F);
wire d0_instr_d_2x2 = (umma_instr_d_mode == D_2X2_F);//like 4x1, but only N/2

wire [$matrix_start_addr_bit_width-1:0] d0_instr_b_ls_addr = umma_instr_b_ls_desc_bundle[13:0];
wire [$lbo_bit_width-1:0] d0_instr_b_lbo = umma_instr_b_ls_desc_bundle[27:14];
wire [$sbo_bit_width-1:0] d0_instr_b_sbo = umma_instr_b_ls_desc_bundle[41:28];
wire [$swizzle_mode_bit_width-1:0] d0_instr_b_sw = umma_instr_b_ls_desc_bundle[44:42];

wire d0_instr_4bit = ((umma_instr_kind == F8F6F4)|(umma_instr_kind == MXF8F6F4)) ? (umma_instr_b_type == INTER_E2M1) :
                                                   (umma_instr_kind == MXF4)   ? (umma_instr_b_type == INTER_E2M1) : 1'b0;

wire d0_instr_8bit = ((umma_instr_kind == F8F6F4)|(umma_instr_kind == MXF8F6F4)) ? ((umma_instr_b_type == INTER_E4M3)|
                                                                                (umma_instr_b_type == INTER_E5M2)|
                                                                                (umma_instr_b_type == INTER_E2M3)|
                                                                                (umma_instr_b_type == INTER_E3M2)) :
                                                   (umma_instr_kind == I8)     ? ((umma_instr_b_type == INTER_U8)|
                                                                                (umma_instr_b_type == INTER_S8)) : 1'b0;

wire d0_instr_16bit = (umma_instr_kind == FP16) ? ((umma_instr_b_type == INTER_FP16)|(umma_instr_b_type == INTER_BF16)) : 1'b0;
wire d0_instr_32bit = (umma_instr_kind == TF32) ? (umma_instr_b_type == INTER_TF32) : 1'b0;

wire d0_instr_8bit_adj = d0_instr_4bit | d0_instr_8bit;

//B reuse check: {WG_id(wg_cnt,ppu_id,group_id), qppu_id, sg_num}, kind, data_type, M, N, trans, swizzle, sp, ws
wire [$b_keep_info_bit_width-1:0] umma_instr_reuse_index = {umma_instr_wg_cnt,umma_instr_ppu_id,umma_instr_group_id,
                                        umma_instr_v_buf_sel,umma_instr_kind,umma_instr_b_type,umma_instr_m_size,
                                        umma_instr_n_size,umma_instr_b_trans_en,d0_instr_b_sw,umma_instr_sparse,
                                        umma_instr_ws,umma_instr_max_shift};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+2+$src_b_input_info_bit_width-1,":0] d0_instr_info = {umma_instr_PC_plus_one,
                           umma_instr_simple_age,
                           umma_instr_entry_id, 
`else
wire [",$src_b_input_info_bit_width-1,":0] d0_instr_info = {umma_instr_entry_id,
`endif
                           umma_instr_ppu_id,
                           umma_instr_group_id,
                           umma_instr_wg_cnt,
                           umma_instr_ws,
                           umma_instr_b_sub_buffer_num,
                           umma_instr_sparse,
                           umma_instr_kind,
                           umma_instr_n_size,
                           umma_instr_d_mode,
                           umma_instr_b_type,
                           umma_instr_b_trans_en,
                           umma_instr_v_buf_sel,
                           umma_instr_p_buf_sel,
                           umma_instr_max_shift,
                           umma_instr_b_keep,
                           umma_instr_b_reuse,
                           umma_instr_b_ls_desc_bundle};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+2+$src_b_input_info_bit_width-1,":0] d1_instr_info;
gc_den_reg #(",$pc_width+2+$src_b_input_info_bit_width,")
`else
wire [",$src_b_input_info_bit_width-1,":0] d1_instr_info;
gc_den_reg #($src_b_input_info_bit_width)
`endif
umma_instr_info_reg(
    .out (d1_instr_info), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_instr_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] d1_instr_PC_plus_one;
wire [1:0] d1_instr_simple_age;
`endif
wire d1_instr_ppu_id;
wire [$group_id_bit_width-1:0] d1_instr_group_id;
wire [$entry_id_bit_width-1:0] d1_instr_entry_id;
wire [$ls_vbase_bit_width-1:0] d1_instr_ls_vbase = (d1_instr_entry_id == ${entry_id_bit_width}'d0) ? umma_entry_0_ls_vbase :
                                  (d1_instr_entry_id == ${entry_id_bit_width}'d1) ? umma_entry_1_ls_vbase :
                                  (d1_instr_entry_id == ${entry_id_bit_width}'d2) ? umma_entry_2_ls_vbase : ${ls_vbase_bit_width}'d0;
wire       d1_instr_wg_cnt;
wire       d1_instr_ws;
wire [$b_sub_buf_num_bit_width-1:0] d1_instr_b_sub_buffer_num;
wire       d1_instr_sparse;
wire [$kind_bit_width-1:0] d1_instr_kind; 
wire [$n_size_bit_width-1:0] d1_instr_n_size; 
wire [$d_mode_bit_width-1:0] d1_instr_d_mode;
wire [$b_type_bit_width-1:0] d1_instr_b_type; 
wire       d1_instr_b_trans_en;
wire [$b_buf_sel_bit_width-1:0] d1_instr_v_buf_sel;
wire [$b_buf_sel_bit_width-1:0] d1_instr_p_buf_sel;
wire [$max_shift_bit_width-1:0] d1_instr_max_shift;
wire       d1_instr_b_keep;
wire       d1_instr_b_reuse;
wire [$umma_instr_ls_desc_bit_width-1:0] d1_instr_b_ls_desc_bundle;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_PC_plus_one,
        d1_instr_simple_age,
        d1_instr_entry_id,
`else
assign {d1_instr_entry_id,
`endif
        d1_instr_ppu_id,
        d1_instr_group_id,
        d1_instr_wg_cnt,
        d1_instr_ws,
        d1_instr_b_sub_buffer_num,
        d1_instr_sparse,
        d1_instr_kind,
        d1_instr_n_size,
        d1_instr_d_mode,
        d1_instr_b_type,
        d1_instr_b_trans_en,
        d1_instr_v_buf_sel,
        d1_instr_p_buf_sel,
        d1_instr_max_shift,
        d1_instr_b_keep,
        d1_instr_b_reuse,
        d1_instr_b_ls_desc_bundle} = d1_instr_info;

wire d1_instr_4bit = ((d1_instr_kind == F8F6F4)|(d1_instr_kind == MXF8F6F4)) ? (d1_instr_b_type == INTER_E2M1) :
                                                   (d1_instr_kind == MXF4)   ? (d1_instr_b_type == INTER_E2M1) : 1'b0;

wire d1_instr_8bit = ((d1_instr_kind == F8F6F4)|(d1_instr_kind == MXF8F6F4)) ? ((d1_instr_b_type == INTER_E4M3)|
                                                                                (d1_instr_b_type == INTER_E5M2)|
                                                                                (d1_instr_b_type == INTER_E2M3)|
                                                                                (d1_instr_b_type == INTER_E3M2)) :
                                                   (d1_instr_kind == I8)     ? ((d1_instr_b_type == INTER_U8)|
                                                                                (d1_instr_b_type == INTER_S8)) : 1'b0;

wire d1_instr_16bit = (d1_instr_kind == FP16) ? ((d1_instr_b_type == INTER_FP16)|(d1_instr_b_type == INTER_BF16)) : 1'b0;
wire d1_instr_32bit = (d1_instr_kind == TF32) ? (d1_instr_b_type == INTER_TF32) : 1'b0;

wire d1_instr_8bit_adj = d1_instr_4bit | d1_instr_8bit;

wire d1_instr_1x4 = (d1_instr_d_mode == S_1X4_F);
wire d1_instr_s_4x1 = (d1_instr_d_mode == S_4X1_H) | (d1_instr_d_mode == S_4X1_F); 
wire d1_instr_d_4x1 = (d1_instr_d_mode == D_4X1_F) | (d1_instr_d_mode == D_4X1_H);//only N/2
wire d1_instr_s_2x2 = (d1_instr_d_mode == S_2X2_F);
wire d1_instr_d_2x2 = (d1_instr_d_mode == D_2X2_F);//like 4x1, but only N/2
";


print "
wire d0_b_buffer_keep_clear = d0_valid_rise_edge & ((umma_instr_d_mode != d1_instr_d_mode) | (umma_instr_b_sub_buffer_num != d1_instr_b_sub_buffer_num) | 
                                                    ((umma_instr_ws == 1'b1) & ((umma_instr_n_size != d1_instr_n_size) | (umma_instr_sparse != d1_instr_sparse))));
";

foreach my $buf (qw(0 1 2 3)) {
print "
//per virtual sub buffer keep
wire d1_instr_b${buf}_keep;
wire [$b_keep_info_bit_width-1:0] d1_instr_b${buf}_reuse_index;
wire d0_b${buf}_keep_set = (d0_valid_rise_edge & (umma_instr_p_buf_sel == 2'd${buf}));
wire d0_instr_b${buf}_keep = d0_b${buf}_keep_set ? umma_instr_b_keep : d0_b_buffer_keep_clear ? 1'b0 : d1_instr_b${buf}_keep;
wire d1_b_buffer_${buf}_keep_reg_en = d0_b${buf}_keep_set | d0_b_buffer_keep_clear;

gc_dren_reg #($b_keep_info_bit_width+1,{${b_keep_info_bit_width}'d0,1'b0})
d1_b_buffer_${buf}_keep_info_reg(
    .out ({d1_instr_b${buf}_reuse_index,d1_instr_b${buf}_keep}), 
    .clk (clk), .reset_(reset_),
    .en  (d1_b_buffer_${buf}_keep_reg_en),
    .in  ({umma_instr_reuse_index,umma_instr_b_keep})
);

wire d0_b${buf}_reuse_hit = (!d0_b_buffer_keep_clear) & d0_valid_rise_edge & umma_instr_b_reuse & d1_instr_b${buf}_keep & (umma_instr_reuse_index == d1_instr_b${buf}_reuse_index);
";
}

print "
wire d1_reuse_hit;
wire d0_reuse_hit = (umma_instr_p_buf_sel == 2'd3) ? d0_b3_reuse_hit : 
                    (umma_instr_p_buf_sel == 2'd2) ? d0_b2_reuse_hit :
                    (umma_instr_p_buf_sel == 2'd1) ? d0_b1_reuse_hit : d0_b0_reuse_hit;

gc_dren_reg #(1,{1'b0})
d1_reuse_reg(
    .out (d1_reuse_hit), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_reuse_hit)
);
";


print "
//stm to control read
localparam IDLE  = 3'd0;
localparam START = 3'd1;
localparam NORMAL_READ  = 3'd2;
localparam NORMAL_WAIT  = 3'd3;
localparam SHIFT_READ  = 3'd4;
localparam SHIFT_WAIT  = 3'd5;
localparam DONE  = 3'd6;

wire d1_instr_use_b_shift = (d1_instr_max_shift != 2'd0) & d1_instr_ws & (~((d1_instr_kind == MXF8F6F4) | (d1_instr_kind == MXF4)));

wire b_req_queue_ready;
wire b_read_start_flag = d1_valid_rise_edge;
wire b_normal_read_last_flag;
wire b_shift_read_last_flag;
wire b_read_ls_req_last = d1_instr_use_b_shift ? b_shift_read_last_flag : b_normal_read_last_flag;

wire [2:0] state;
reg  [2:0] state_nxt;

wire idle_state = state == IDLE;
wire normal_read_state = state == NORMAL_READ;
wire shift_read_state = state == SHIFT_READ;
wire normal_wait_state = state == NORMAL_WAIT;
wire shift_wait_state = state == SHIFT_WAIT;
wire done_state = state == DONE;

assign umma_b_read_stm_idle = idle_state;
//src_done now marks the cycle that emits the last real request. At that point
//d1_instr_* and d1_total_per_quad_b_lane are already final, so the NORMAL_READ and
//SHIFT_READ paths can return to IDLE directly and DONE is left to the reuse phantom.
//The request signals are declared further down with the request payload; forward
//declarations keep the assignment order readable.
wire d1_b_rd_req_valid;
wire d1_b_rd_req_finish;
assign umma_b_read_src_done = d1_b_rd_req_valid & d1_b_rd_req_finish;

wire state_en = b_read_start_flag | idle_state | normal_read_state | shift_read_state | normal_wait_state | shift_wait_state | done_state;

gc_dren_reg #(3, {3'd0})
state_reg(
    .out (state), 
    .clk (clk), .reset_(reset_),
    .en  (state_en), 
    .in  (state_nxt)
);

always@(*) begin
    state_nxt = state;
    case(state) 
        IDLE: 
            state_nxt = b_read_start_flag ? (d1_reuse_hit ? DONE : (b_req_queue_ready ? NORMAL_READ : NORMAL_WAIT)) : IDLE;
        NORMAL_READ: 
            state_nxt = (b_normal_read_last_flag & d1_instr_use_b_shift) ? SHIFT_READ :
                         b_normal_read_last_flag ? IDLE : 
                         b_req_queue_ready ? NORMAL_READ : NORMAL_WAIT;
        SHIFT_READ:
            state_nxt = b_shift_read_last_flag ? IDLE : b_req_queue_ready ? SHIFT_READ : SHIFT_WAIT;
        NORMAL_WAIT:
            state_nxt = b_req_queue_ready ? NORMAL_READ : NORMAL_WAIT;
        SHIFT_WAIT:
            state_nxt = b_req_queue_ready ? SHIFT_READ : SHIFT_WAIT;
        DONE: 
            state_nxt = b_req_queue_ready ? IDLE : DONE;
        default: 
            state_nxt = IDLE;
    endcase
end

//K dim cnt
wire [2:0] d1_k_dim_cnt;//max sp=0:2, sp=1/8bit&trans:4, 8bit&trans&sp:8
wire d1_k_dim_cnt_last;
wire [2:0] d1_k_dim_cnt_nxt = d1_k_dim_cnt_last ? 3'd0 : (d1_k_dim_cnt + 3'd1);
wire d1_k_dim_cnt_reg_en = (normal_read_state | shift_read_state) & b_req_queue_ready;

gc_dren_reg #(3, {3'd0})
d1_k_dim_cnt_reg(
    .out (d1_k_dim_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_cnt_reg_en), 
    .in  (d1_k_dim_cnt_nxt)
);

assign d1_k_dim_cnt_last = (d1_instr_sparse & d1_instr_8bit_adj & d1_instr_b_trans_en) ? ((d1_k_dim_cnt == 3'd7) & d1_k_dim_cnt_reg_en) : 
                           (d1_instr_8bit_adj & d1_instr_b_trans_en) ? ((d1_k_dim_cnt == 3'd3) & d1_k_dim_cnt_reg_en) :
                            d1_instr_sparse ? ((d1_k_dim_cnt == 3'd3) & d1_k_dim_cnt_reg_en) : ((d1_k_dim_cnt == 3'd1) & d1_k_dim_cnt_reg_en);

//k dim last cnt
wire [1:0] d1_k_dim_last_cnt;//
wire d1_k_dim_last_cnt_last;
wire [1:0] d1_k_dim_last_cnt_nxt = d1_k_dim_last_cnt_last ? 2'd0 : (d1_k_dim_last_cnt + 2'd1);
wire d1_k_dim_last_cnt_reg_en = normal_read_state & d1_k_dim_cnt_last & b_req_queue_ready;

gc_dren_reg #(2, {2'd0})
d1_k_dim_cnt_last_cnt_reg(
    .out (d1_k_dim_last_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_last_cnt_reg_en), 
    .in  (d1_k_dim_last_cnt_nxt)
);

assign d1_k_dim_last_cnt_last = d1_instr_1x4 ? ((d1_k_dim_last_cnt == 2'd3) & d1_k_dim_cnt_last) :
                                d1_instr_s_2x2 ? ((d1_k_dim_last_cnt == 2'd1) & d1_k_dim_cnt_last) : 
                                                   d1_k_dim_cnt_last;//4x1, d_2x2_f

//n dim round start 
wire [5:0] d1_n_dim_round_start;//max (256+maxshift)/8-1 = 31
wire d1_n_dim_round_start_last;
wire [5:0] d1_n_dim_round_start_nxt = d1_n_dim_round_start_last ? 6'd0 : (d1_n_dim_round_start + 6'd1);
wire d1_n_dim_round_start_reg_en = normal_read_state & d1_k_dim_last_cnt_last & b_req_queue_ready;

gc_dren_reg #(6, {6'd0})
d1_n_dim_round_start_reg(
    .out (d1_n_dim_round_start), 
    .clk (clk), .reset_(reset_),
    .en  (d1_n_dim_round_start_reg_en),
    .in  (d1_n_dim_round_start_nxt)
);

//maxshift only be 0/16/32 when 8 bit trans
wire [5:0] d1_instr_n_size_adj = (d1_instr_8bit_adj & d1_instr_b_trans_en) ? (d1_instr_n_size>>1) : d1_instr_n_size;//8bit trans, one core matrix n=16, N step is 16, n_size is n>>3, so need to n_size>>1
assign d1_n_dim_round_start_last = d1_instr_1x4 ? ((d1_n_dim_round_start == ((d1_instr_n_size_adj>>2)-1)) & d1_k_dim_last_cnt_last) ://1x4, cnt need round N/4 times
                                  (d1_instr_s_2x2|d1_instr_d_2x2|d1_instr_d_4x1) ? ((d1_n_dim_round_start == ((d1_instr_n_size_adj>>1)-1)) & d1_k_dim_last_cnt_last): //2x2,d_4x1, cnt need round N/2 times
                                                                                   ((d1_n_dim_round_start == (d1_instr_n_size_adj-1)) & d1_k_dim_last_cnt_last);//s_4x1, cnt need round N times

//n dim stride cnt
wire [5:0] d1_n_dim_inc = d1_instr_1x4 ? (d1_instr_n_size_adj>>2) : d1_instr_s_2x2 ? (d1_instr_n_size_adj>>1) : 6'd0;//same as d1_n_dim_round_start_last condition
wire [5:0] d1_n_dim_stride_cnt;
wire d1_n_dim_stride_cnt_last;
wire [5:0] d1_n_dim_stride_cnt_nxt = d1_n_dim_stride_cnt_last ? 6'd0 : (d1_n_dim_stride_cnt + d1_n_dim_inc);
wire d1_n_dim_stride_cnt_reg_en = normal_read_state & d1_k_dim_cnt_last & b_req_queue_ready;

gc_dren_reg #(6, {6'd0})
d1_n_dim_stride_cnt_reg(
    .out (d1_n_dim_stride_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_n_dim_stride_cnt_reg_en), 
    .in  (d1_n_dim_stride_cnt_nxt)
);

assign d1_n_dim_stride_cnt_last = d1_instr_1x4 ? ((d1_n_dim_stride_cnt == ((d1_instr_n_size_adj>>1)+(d1_instr_n_size_adj>>2))) & (d1_k_dim_cnt_last)) ://only 0, N/4, N/2, 3N/4, last is 3N/4
                                  d1_instr_s_2x2 ? ((d1_n_dim_stride_cnt == (d1_instr_n_size_adj>>1)) & (d1_k_dim_cnt_last)) : //only 0, N/2, last is N/2
                                                   ((d1_n_dim_stride_cnt == 6'd0) & (d1_k_dim_cnt_last));//only 0, d_2x2_f/4x1

//N dim cnt
wire d1_n_dim_cnt_last;
wire [5:0] d1_n_dim_cnt = d1_n_dim_stride_cnt + d1_n_dim_round_start;

assign d1_n_dim_cnt_last = (d1_instr_d_2x2|d1_instr_d_4x1) ? ((d1_n_dim_cnt == ((d1_instr_n_size_adj>>1)-1)) & d1_n_dim_stride_cnt_last) ://last is N/2-1
                                                             ((d1_n_dim_cnt == (d1_instr_n_size_adj-1)) & d1_n_dim_stride_cnt_last) ;//last is N-1
assign b_normal_read_last_flag = d1_n_dim_cnt_last & b_req_queue_ready;
";

print "
//bshift cnt
//8bit trans, one core matrix n=16, N step is 16, n_size is n>>3, so need to n_size>>1
wire [2:0] d1_instr_max_shift_adj = (d1_instr_8bit_adj & d1_instr_b_trans_en) ? (d1_instr_max_shift == 2'd3) ? 3'd2 : (d1_instr_max_shift>>1) :
                                                                                (d1_instr_max_shift == 2'd3) ? 3'd4 : d1_instr_max_shift ;
wire [5:0] d1_instr_bshift_n_size = (d1_instr_8bit_adj & d1_instr_b_trans_en) ? ((d1_instr_n_size>>1) + d1_instr_max_shift_adj) : (d1_instr_n_size + d1_instr_max_shift_adj);

//bshift k dim last cnt
wire [1:0] d1_bshift_k_dim_last_cnt;//maxshift max 4 req
wire d1_bshift_k_dim_last_cnt_last;
wire [1:0] d1_bshift_k_dim_last_cnt_nxt = d1_bshift_k_dim_last_cnt_last ? 2'd0 : (d1_bshift_k_dim_last_cnt + 2'd1);
wire d1_bshift_k_dim_last_cnt_reg_en = shift_read_state & d1_k_dim_cnt_last & b_req_queue_ready;

gc_dren_reg #(2, {2'd0})
d1_bshift_k_dim_cnt_reg(
    .out (d1_bshift_k_dim_last_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_bshift_k_dim_last_cnt_reg_en), 
    .in  (d1_bshift_k_dim_last_cnt_nxt)
);

assign d1_bshift_k_dim_last_cnt_last = ((d1_bshift_k_dim_last_cnt == (d1_instr_max_shift_adj-3'd1)) & d1_k_dim_cnt_last) & shift_read_state;

wire d1_max_shift_cnt_last;
wire [",$n_size_bit_width-1,":0] d1_bshift_n_cnt = d1_instr_n_size_adj + d1_bshift_k_dim_last_cnt;

assign d1_max_shift_cnt_last = (d1_bshift_n_cnt == (d1_instr_bshift_n_size-6'd1)) & d1_bshift_k_dim_last_cnt_last & shift_read_state;
assign b_shift_read_last_flag = d1_max_shift_cnt_last;
";



print "
//calculate B LS read address 
wire [$matrix_start_addr_bit_width-1:0] d1_instr_b_ls_addr = d1_instr_b_ls_desc_bundle[13:0];
wire [$lbo_bit_width-1:0] d1_instr_b_lbo = d1_instr_b_ls_desc_bundle[27:14];
wire [$sbo_bit_width-1:0] d1_instr_b_sbo = d1_instr_b_ls_desc_bundle[41:28];
wire [$swizzle_mode_bit_width-1:0] d1_instr_b_sw = d1_instr_b_ls_desc_bundle[44:42];

wire [",$n_size_bit_width-1,":0] d1_n_dim_cnt_adj = ((!d1_instr_b_trans_en) | (d1_instr_b_sw == 3'd0)) ? (shift_read_state ? d1_bshift_n_cnt : d1_n_dim_cnt) ://no trans | no swizzle
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd6)) ? (shift_read_state ? (d1_bshift_n_cnt>>1) : (d1_n_dim_cnt>>1)) ://32B swizzle will jump 2 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd4)) ? (shift_read_state ? (d1_bshift_n_cnt>>2) : (d1_n_dim_cnt>>2)) ://64B swizzle will jump 4 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd2)) ? (shift_read_state ? (d1_bshift_n_cnt>>3) : (d1_n_dim_cnt>>3)) ://128B swizzle will jump 8 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd1)) ? (shift_read_state ? (d1_bshift_n_cnt>>2) : (d1_n_dim_cnt>>2)) ://128B 32atomic will jump 4 normalized matrix
                                                                                 (shift_read_state ? d1_bshift_n_cnt : d1_n_dim_cnt);

wire [",$n_size_bit_width-1,":0] d1_swizzle_group_n_dim_cnt = (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd6)) ? (shift_read_state ? d1_bshift_n_cnt[0] : d1_n_dim_cnt[0]) ://32B swizzle will jump 2 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd4)) ? (shift_read_state ? d1_bshift_n_cnt[1:0] : d1_n_dim_cnt[1:0]) ://64B swizzle will jump 4 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd2)) ? (shift_read_state ? d1_bshift_n_cnt[2:0] : d1_n_dim_cnt[2:0]) ://128B swizzle will jump 8 normalized matrix
                               (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd1)) ? (shift_read_state ? d1_bshift_n_cnt[1:0] : d1_n_dim_cnt[1:0]) : ${n_size_bit_width}'d0;//128B 32atomic will jump 4 normalized matrix

//offset 16B align
wire [",$lbo_bit_width-1,":0] d1_k_dim_offset = ((!d1_instr_b_trans_en) & (d1_instr_b_sw == 3'd0)) ? d1_instr_b_lbo ://K-major and no-swizzle, k-dim is lbo
                              ((!d1_instr_b_trans_en) & (d1_instr_b_sw != 3'd0)) ? 14'd1 ://K-major and swizzle_enable, fixed 16B
                              (d1_instr_b_trans_en & (d1_instr_b_sw == 3'd0)) ? d1_instr_b_lbo :
                              (d1_instr_b_trans_en & (d1_instr_b_sw != 3'd0)) ? d1_instr_b_sbo : d1_instr_b_lbo;

wire [",$sbo_bit_width-1,":0] d1_n_dim_offset = ((!d1_instr_b_trans_en) | (d1_instr_b_sw == 3'd0)) ? d1_instr_b_sbo ://K-major or no-swizzle, n-dim is sbo
                              (d1_instr_b_trans_en & (d1_instr_b_sw != 3'd0)) ? d1_instr_b_lbo : d1_instr_b_sbo;//N-major and swizzle_enable, n-dim is lbo

wire [1:0] d1_swizzle_group_n_dim_offset = (d1_instr_b_trans_en & (d1_instr_b_sw != 3'd0)) ? ((d1_instr_b_sw == 3'd1) ? 2'd2 : 2'd1) : 2'd0;
";

print "
//base addr alloc
//no matter 8bit trans, all b data lane is (sp=1, 4*N, sp=0, 2*N)
wire [",$local_b_buffer_addr_bit_width-1,":0] d0_total_b_lane_normal = (d0_instr_d_2x2 | d0_instr_d_4x1) ? umma_instr_sparse ? ((umma_instr_n_size>>1)<<2) : ((umma_instr_n_size>>1)<<1): //N/2 and sp
                                                                        umma_instr_sparse ? (umma_instr_n_size<<2) : (umma_instr_n_size<<1);//N and sp

wire [",$local_b_buffer_addr_bit_width-1,":0] d0_per_quad_b_lane_normal = d0_instr_1x4 ? (d0_total_b_lane_normal >> 2) : d0_instr_s_2x2 ? (d0_total_b_lane_normal >> 1) : d0_total_b_lane_normal;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_per_quad_b_lane_normal;
gc_dren_reg #($local_b_buffer_addr_bit_width, {${local_b_buffer_addr_bit_width}'d0})
d1_per_quad_b_lane_normal_reg(
    .out (d1_per_quad_b_lane_normal), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_per_quad_b_lane_normal)
);

wire [4:0] d1_per_quad_b_lane_shift = d1_instr_sparse ? (d1_instr_max_shift == 2'd3) ? (3'd4<<2) : (d1_instr_max_shift<<2) :
                                                        (d1_instr_max_shift == 2'd3) ? (3'd4<<1) : (d1_instr_max_shift<<1) ;

wire [",$local_b_buffer_addr_bit_width-1,":0] d1_total_per_quad_b_lane = d1_per_quad_b_lane_normal + d1_per_quad_b_lane_shift;

wire [1:0] d1_b_quadrant_num_shift_bit = d1_instr_1x4 ? 2'd2 : d1_instr_s_2x2 ? 2'd1 : 2'd0; //1:4x1/d_2x2 d-mode, 2:2x2 d-mode 4:1x4 d-mode
wire [1:0] d1_b_sub_buf_num_shift_bit = (d1_instr_b_sub_buffer_num == 3'd4) ? 2'd2 : (d1_instr_b_sub_buffer_num == 3'd2) ? 2'd1 : 2'd0; //1,2,4
wire [$local_b_buffer_addr_bit_width:0] d1_b_sub_buf_vaddr_max = ((8'd128 >> d1_b_quadrant_num_shift_bit) >> d1_b_sub_buf_num_shift_bit); //the size of buffer, 1~vaddr_max
//sub buffer size is always a power of two, so (size-1) is the exact modulo mask
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_b_sub_buf_vaddr_mask = ((8'd127 >> d1_b_quadrant_num_shift_bit) >> d1_b_sub_buf_num_shift_bit);
";

foreach my $buf (0..3) {
print "
//per virtual sub buffer keep
wire [$local_b_buffer_addr_bit_width-1:0] d1_b${buf}_buffer_v_base_addr;

wire [$local_b_buffer_addr_bit_width:0] b${buf}_buffer_start_addr;
wire [$local_b_buffer_addr_bit_width:0] b${buf}_buffer_end_addr;

wire [$local_b_buffer_addr_bit_width:0] b${buf}_buffer_start_addr_nxt = d0_b_buffer_keep_clear ? ",$local_b_buffer_addr_bit_width+1,"'d0 : b${buf}_buffer_end_addr;
wire b${buf}_buffer_start_addr_reg_en = (d0_valid_rise_edge & (umma_instr_p_buf_sel == 2'd${buf}) & (!d0_reuse_hit)) | d0_b_buffer_keep_clear;

gc_dren_reg #($local_b_buffer_addr_bit_width+1, {$local_b_buffer_addr_bit_width+1{1'd0}})
b${buf}_buffer_start_addr_reg(
    .out (b${buf}_buffer_start_addr), 
    .clk (clk), .reset_(reset_),
    .en  (b${buf}_buffer_start_addr_reg_en),
    .in  (b${buf}_buffer_start_addr_nxt)
);


wire [$local_b_buffer_addr_bit_width:0] b${buf}_buffer_end_addr_nxt = b${buf}_buffer_start_addr + d1_total_per_quad_b_lane;
wire b${buf}_buffer_end_addr_reg_en = umma_b_read_src_done & (d1_instr_p_buf_sel == 2'd${buf}) & (!d1_reuse_hit);

gc_dren_reg #($local_b_buffer_addr_bit_width+1, {$local_b_buffer_addr_bit_width+1{1'd0}})
b${buf}_buffer_end_addr_reg(
    .out (b${buf}_buffer_end_addr), 
    .clk (clk), .reset_(reset_),
    .en  (b${buf}_buffer_end_addr_reg_en),
    .in  (b${buf}_buffer_end_addr_nxt)
);

//sub buffer base address = start pointer modulo sub buffer size
//a conditional subtract removes only one wrap; once the pointer passes 2*vaddr_max the base
//stays >= vaddr_max and its carry into paddr[6:5] breaks the vbank read/write decode
assign d1_b${buf}_buffer_base_addr = b${buf}_buffer_start_addr[",$local_b_buffer_addr_bit_width-1,":0] & d1_b_sub_buf_vaddr_mask;
";
}

print "
//calculate B buffer write address
wire [2:0] d1_b_quadrant_num = d1_instr_1x4 ? 3'd4 : d1_instr_s_2x2 ? 3'd2 : 3'd1; //1:4x1/d_2x2 d-mode, 2:s_2x2 d-mode 4:1x4 d-mode
wire [1:0] d1_b_quadrant_id = shift_read_state ? (d1_instr_1x4 ? 2'd3 : d1_instr_s_2x2 ? 2'd1 : 2'd0) : d1_k_dim_last_cnt; //0:q0, 1:q1, 2:q2, 3:q3
wire [2:0] d1_b_sub_buf_num = d1_instr_b_sub_buffer_num; //1,2,4
wire [2:0] d1_b_quadrant_size_shift_bit = (d1_b_quadrant_num == 3'd1) ? 3'd7 : (d1_b_quadrant_num == 3'd2) ? 3'd6 : 3'd5; //the lanes from first quadrant to the next quadrant
wire [2:0] d1_b_sub_buf_size_shift_bit = (d1_b_sub_buf_num == 3'd1) ? d1_b_quadrant_size_shift_bit : (d1_b_sub_buf_num == 3'd2) ? 3'd4 : 3'd3;//each sub buffer size
wire [1:0] d1_b_sub_buf_id = (d1_b_sub_buf_num == 3'd4) ? {d1_instr_p_buf_sel[0],d1_instr_p_buf_sel[1]} : d1_instr_p_buf_sel; //sub num = 4: 0:b0, 1:b2, 2:b1, 3:b3

//8bit sp=0 trans=1, left shift low 2 bit [1:0] -> [0:1]
//0,1,2,3,4,5,6,7 -> 0,2,1,3,4,6,5,7
//8bit sp=1 trans=1, left shift low 3 bit [2:0] -> {[1:0],[2]}
//0,1,2,3,4,5,6,7 -> 0,2,4,6,1,3,5,7
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_q0_b_wr_vaddr_in_order = d1_instr_sparse ? {d1_n_dim_round_start,d1_k_dim_cnt[1:0]} : {d1_n_dim_round_start,d1_k_dim_cnt[0]};//16b/32b/8b no trans
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_q0_b_offset_vaddr = (d1_instr_sparse & d1_instr_8bit_adj & d1_instr_b_trans_en) ? {d1_n_dim_round_start,d1_k_dim_cnt[0],d1_k_dim_cnt[2:1]} : //8bit trans sp=1
                                         ((!d1_instr_sparse) & d1_instr_8bit_adj & d1_instr_b_trans_en) ? {d1_n_dim_round_start,d1_k_dim_cnt[0],d1_k_dim_cnt[1]} ://8bit trans sp=0
                                                                        d1_normal_q0_b_wr_vaddr_in_order;//16b/32b/8b no trans

wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_q0_b_base_vaddr = (d1_instr_p_buf_sel == 2'd0) ? d1_b0_buffer_base_addr :
                                       (d1_instr_p_buf_sel == 2'd1) ? d1_b1_buffer_base_addr :
                                       (d1_instr_p_buf_sel == 2'd2) ? d1_b2_buffer_base_addr : d1_b3_buffer_base_addr;//select for different sub_buf base addr
wire [1:0] d1_b_normal_quadrant_id = d1_b_quadrant_id;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_b_buffer_wr_paddr_0 = b_buffer_paddr(d1_normal_q0_b_base_vaddr,
                                                          d1_normal_q0_b_offset_vaddr,
                                                          d1_b_sub_buf_vaddr_max,
                                                          d1_b_sub_buf_num,
                                                          d1_b_sub_buf_id,
                                                          d1_b_normal_quadrant_id,
                                                          d1_b_quadrant_size_shift_bit,
                                                          d1_b_sub_buf_size_shift_bit);
";

print "
//add a bshift addr fifo and bshift flag, when data is bshift data, will push address to bshift addr fifo and when bshift data come from LS, will pop bshift fifo
wire d1_bshift_enable = d1_instr_use_b_shift;
wire d1_bshift_in_normal_flag = d1_bshift_enable & normal_read_state & ((d1_b_quadrant_id != 2'd0) & (d1_n_dim_round_start < d1_instr_max_shift_adj)) & b_req_queue_ready;//bshift req in normal read req
wire d1_bshift_own_flag = shift_read_state & b_req_queue_ready; //bshift last own req
wire d1_bshift_flag = d1_bshift_in_normal_flag | d1_bshift_own_flag;
//bshift in normal read
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_shift_b_base_vaddr = d1_normal_q0_b_base_vaddr;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_in_normal_b_base_vaddr = d1_normal_q0_b_offset_vaddr + d1_bshift_shift_b_base_vaddr;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_in_normal_b_offset_vaddr = d1_per_quad_b_lane_normal;

//bshift in shift read
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_shift_b_wr_vaddr_in_order = d1_instr_sparse ? {d1_bshift_k_dim_last_cnt,d1_k_dim_cnt[1:0]} : {d1_bshift_k_dim_last_cnt,d1_k_dim_cnt[0]};
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_shift_b_offset_vaddr_temp = (d1_instr_sparse & d1_instr_8bit_adj & d1_instr_b_trans_en) ? {d1_bshift_k_dim_last_cnt,d1_k_dim_cnt[0],d1_k_dim_cnt[2:1]} : //8bit trans sp=1
                                            ((!d1_instr_sparse) & d1_instr_8bit_adj & d1_instr_b_trans_en) ? {d1_bshift_k_dim_last_cnt,d1_k_dim_cnt[0],d1_k_dim_cnt[1]} ://8bit trans sp=0
                                                                                                          d1_bshift_shift_b_wr_vaddr_in_order;//16b/32b/8b no trans
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_bshift_shift_b_offset_vaddr = d1_bshift_shift_b_offset_vaddr_temp + d1_per_quad_b_lane_normal;
//calculate bshift final address
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_shift_b_base_vaddr = d1_bshift_own_flag ? d1_bshift_shift_b_base_vaddr : d1_bshift_in_normal_b_base_vaddr;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_shift_b_offset_vaddr = d1_bshift_own_flag ? d1_bshift_shift_b_offset_vaddr : d1_bshift_in_normal_b_offset_vaddr;

wire [1:0] d1_b_shift_quadrant_id = d1_bshift_in_normal_flag ? (d1_b_quadrant_id-2'b1) : d1_b_quadrant_id;
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_shift_b_buffer_wr_paddr_0 = b_buffer_paddr(d1_shift_b_base_vaddr,
                                                          d1_shift_b_offset_vaddr,
                                                          d1_b_sub_buf_vaddr_max,
                                                          d1_b_sub_buf_num,
                                                          d1_b_sub_buf_id,
                                                          d1_b_shift_quadrant_id,
                                                          d1_b_quadrant_size_shift_bit,
                                                          d1_b_sub_buf_size_shift_bit);
";


foreach my $addr (1..7){
print "
//normal b paddr
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_q0_b_offset_vaddr_${addr} = d1_normal_q0_b_offset_vaddr + ${local_b_buffer_addr_bit_width}'d${addr};
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_normal_b_buffer_wr_paddr_${addr} = b_buffer_paddr(d1_normal_q0_b_base_vaddr,
                                                          d1_normal_q0_b_offset_vaddr_${addr},
                                                          d1_b_sub_buf_vaddr_max,
                                                          d1_b_sub_buf_num,
                                                          d1_b_sub_buf_id,
                                                          d1_b_normal_quadrant_id,
                                                          d1_b_quadrant_size_shift_bit,
                                                          d1_b_sub_buf_size_shift_bit);

//shift b paddr
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_shift_b_offset_vaddr_${addr} = d1_shift_b_offset_vaddr + ${local_b_buffer_addr_bit_width}'d${addr};
wire [",$local_b_buffer_addr_bit_width-1,":0] d1_shift_b_buffer_wr_paddr_${addr} = b_buffer_paddr(d1_shift_b_base_vaddr,
                                                          d1_shift_b_offset_vaddr_${addr},
                                                          d1_b_sub_buf_vaddr_max,
                                                          d1_b_sub_buf_num,
                                                          d1_b_sub_buf_id,
                                                          d1_b_shift_quadrant_id,
                                                          d1_b_quadrant_size_shift_bit,
                                                          d1_b_sub_buf_size_shift_bit);
";
}

print "
wire [1:0] d1_normal_b_buffer_wr_quadrant_id = d1_b_normal_quadrant_id;
wire [1:0] d1_shift_b_buffer_wr_quadrant_id = d1_b_shift_quadrant_id;
";

print "
//The DONE slot no longer emits a phantom request for a normal instruction: the
//finish marker rides on the last real request instead, so no pop slot is burnt.
//Only a reuse instruction, which issues zero requests, still needs a phantom.
assign d1_b_rd_req_valid = (normal_read_state | shift_read_state | (done_state & d1_reuse_hit)) & b_req_queue_ready;
wire d1_b_rd_is_bshift_own_flag = d1_bshift_own_flag;
wire d1_b_rd_is_bshift_in_normal_flag = d1_bshift_in_normal_flag;
wire d1_b_rd_is_normal = normal_read_state & b_req_queue_ready;
wire d1_b_rd_req_last = b_read_ls_req_last;
wire d1_b_rd_reuse_hit = d1_reuse_hit;
//finish: this request is the last one of the instruction. It reuses the slot that
//used to carry done_flag, so the fifo payload width is unchanged.
//b_normal_read_last_flag carries no state qualifier of its own while
//b_shift_read_last_flag already implies shift_read_state, so the normal term is
//explicitly qualified to keep the two mutually exclusive.
assign d1_b_rd_req_finish = done_state ? d1_reuse_hit : ((normal_read_state & b_normal_read_last_flag & (!d1_instr_use_b_shift)) | b_shift_read_last_flag);
wire [$ls_vaddr_bit_width-1:0] d1_k_dim_stride = d1_k_dim_cnt * d1_k_dim_offset;
wire [$ls_vaddr_bit_width-1:0] d1_n_dim_stride = (d1_n_dim_cnt_adj * d1_n_dim_offset) + (d1_swizzle_group_n_dim_cnt * d1_swizzle_group_n_dim_offset);//d1_swizzle_group_n_dim_cnt * 16B
wire [1:0] d1_b_data_type = d1_instr_32bit ? 2'd0 : d1_instr_16bit ? 2'd1 : d1_instr_8bit_adj ? 2'd2 : 2'd3;//32b/16b/8b/4b
wire d1_b_rd_req_trans_en = d1_instr_b_trans_en;
wire [2:0] d1_b_rd_req_trans_index = (d1_instr_b_trans_en & d1_instr_8bit_adj) ? d1_k_dim_cnt : 3'd0;//transpose index, only 8 bit trans will need 2 req back to back issue
wire [$swizzle_mode_bit_width-1:0] d1_b_rd_req_swizzle_mode = d1_instr_b_sw;
wire [$local_b_buffer_addr_bit_width-1:0] d1_b_buffer_base_vaddr = d1_normal_q0_b_base_vaddr;
//0: no decompress, mxf8/mxf4; 1: 6b_to_8b; 2: 4b_to_8b; 3: reserve
wire [$decompress_bit_width-1:0] d1_b_rd_req_decompress = (((d1_instr_kind == MXF8F6F4)|(d1_instr_kind == F8F6F4)) & ((d1_instr_b_type == INTER_E2M3)|(d1_instr_b_type == INTER_E3M2))) ? 2'd1 :
                                                          (((d1_instr_kind == MXF8F6F4)|(d1_instr_kind == F8F6F4)) &  (d1_instr_b_type == INTER_E2M1)) ? 2'd2 : 2'd0 ;
";

print "
`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$group_id_bit_width+2+$src_b_rd_req_fifo_bit_width,"-1:0] b_rd_req_input_info = {d1_instr_PC_plus_one,
                               d1_instr_ppu_id,
                               d1_instr_group_id,
                               d1_instr_simple_age,
                               d1_b_rd_req_finish,
`else
wire [$src_b_rd_req_fifo_bit_width-1:0] b_rd_req_input_info = {d1_b_rd_req_finish,
`endif
                               d1_b_rd_reuse_hit,
                               d1_instr_d_mode,
                               d1_instr_8bit_adj,
                               d1_instr_sparse,
                               d1_instr_ls_vbase,
                               d1_instr_wg_cnt,
                               d1_instr_entry_id,
                               d1_normal_b_buffer_wr_quadrant_id,
                               d1_shift_b_buffer_wr_quadrant_id,
                               d1_instr_p_buf_sel,
                               d1_instr_v_buf_sel,
                               d1_b_rd_is_bshift_own_flag,
                               d1_b_rd_is_bshift_in_normal_flag,
                               d1_shift_b_buffer_wr_paddr_0,
                               d1_shift_b_buffer_wr_paddr_1,
                               d1_shift_b_buffer_wr_paddr_2,
                               d1_shift_b_buffer_wr_paddr_3,
                               d1_shift_b_buffer_wr_paddr_4,
                               d1_shift_b_buffer_wr_paddr_5,
                               d1_shift_b_buffer_wr_paddr_6,
                               d1_shift_b_buffer_wr_paddr_7,
                               d1_b_rd_is_normal,
                               d1_normal_b_buffer_wr_paddr_0,
                               d1_normal_b_buffer_wr_paddr_1,
                               d1_normal_b_buffer_wr_paddr_2,
                               d1_normal_b_buffer_wr_paddr_3,
                               d1_normal_b_buffer_wr_paddr_4,
                               d1_normal_b_buffer_wr_paddr_5,
                               d1_normal_b_buffer_wr_paddr_6,
                               d1_normal_b_buffer_wr_paddr_7,
                               d1_b_rd_req_last,
                               d1_instr_b_ls_addr,
                               d1_k_dim_stride,
                               d1_n_dim_stride,
                               d1_b_data_type,
                               d1_b_rd_req_decompress,
                               d1_b_rd_req_swizzle_mode,
                               d1_b_rd_req_trans_index,
                               d1_b_rd_req_trans_en};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$group_id_bit_width+2+$src_b_rd_req_fifo_bit_width,"-1:0] b_rd_req_output_info;
wire [$pc_width-1:0] d2_instr_PC_plus_one;
wire [$group_id_bit_width-1:0] d2_instr_group_id;
wire d2_instr_ppu_id;
wire [1:0] d2_instr_simple_age;
`else
wire [$src_b_rd_req_fifo_bit_width-1:0] b_rd_req_output_info;
`endif
//the fifo bit that used to carry done_flag now carries finish
wire d2_b_rd_req_finish;
wire d2_b_rd_reuse_hit;
wire [$d_mode_bit_width-1:0] d2_instr_d_mode;
wire d2_instr_8bit_adj;
wire d2_instr_sparse;
wire [$ls_vbase_bit_width-1:0] d2_instr_ls_vbase;
wire d2_instr_wg_cnt;
wire [$entry_id_bit_width-1:0] d2_instr_entry_id;
wire [1:0] d2_normal_b_buffer_wr_quadrant_id;
wire [1:0] d2_shift_b_buffer_wr_quadrant_id;
wire [$b_buf_sel_bit_width-1:0] d2_instr_p_buf_sel;
wire [$b_buf_sel_bit_width-1:0] d2_instr_v_buf_sel;
wire d2_b_wr_buffer_is_bshift_own_flag;
wire d2_b_wr_buffer_is_bshift_in_normal_flag;
wire d2_b_wr_buffer_is_shift = d2_b_wr_buffer_is_bshift_own_flag | d2_b_wr_buffer_is_bshift_in_normal_flag;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_1;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_2;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_3;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_4;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_5;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_6;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr_7;
wire d2_b_wr_buffer_is_normal;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_1;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_2;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_3;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_4;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_5;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_6;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr_7;
wire d2_b_rd_req_last;
wire [$ls_vaddr_bit_width-1:0] d2_instr_b_ls_addr;
wire [$ls_vaddr_bit_width-1:0] d2_k_dim_stride;
wire [$ls_vaddr_bit_width-1:0] d2_n_dim_stride;
//b req to l1lstx address
wire [$ls_vaddr_bit_width-1:0] d2_b_rd_req_addr = d2_instr_b_ls_addr + d2_k_dim_stride + d2_n_dim_stride;
wire [1:0] d2_b_rd_req_data_type;
wire [$decompress_bit_width-1:0] d2_b_rd_req_decompress;
wire [$swizzle_mode_bit_width-1:0] d2_b_rd_req_swizzle_mode;
wire [2:0] d2_b_rd_req_trans_index;
wire d2_b_rd_req_trans_en;

wire b_rd_req_fifo_full;
assign b_req_queue_ready = (!b_rd_req_fifo_full);
wire b_rd_req_fifo_empty;
wire b_rd_req_fifo_push = d1_b_rd_req_valid & (!b_rd_req_fifo_full);
wire b_buffer_check_pass = (d2_b_wr_buffer_is_normal & d2_b_wr_buffer_is_shift) ? (b_buffer_normal_check_pass & b_buffer_shift_check_pass) : 
                                                       d2_b_wr_buffer_is_normal ? b_buffer_normal_check_pass :
                                                       d2_b_wr_buffer_is_shift  ? b_buffer_shift_check_pass : 1'b0;
//Only the reuse phantom pops unconditionally; every real request, the last one
//included, still waits for the b buffer check and the downstream ready.
wire umma_normal_wr_addr_fifo_ready = (!d2_b_wr_buffer_is_normal) | (!umma_normal_wr_addr_fifo_full);
wire umma_shift_wr_addr_fifo_ready = (!d2_b_wr_buffer_is_shift) | (!umma_shift_wr_addr_fifo_full);
wire b_rd_req_fifo_pop = (d2_b_rd_reuse_hit | (b_buffer_check_pass & ppu2l1lstx_rd_b_req_local_ready)) & (~b_rd_req_fifo_empty) & umma_normal_wr_addr_fifo_ready & umma_shift_wr_addr_fifo_ready;

`ifdef VIVANTE_DV_DEBUG
AQ_fifo_flopped #(.DWIDTH($pc_width+1+$group_id_bit_width+2+$src_b_rd_req_fifo_bit_width),.DEPTH(16))
`else
AQ_fifo_flopped #(.DWIDTH($src_b_rd_req_fifo_bit_width),.DEPTH(16))
`endif
d2_b_rd_req_fifo (.clk(clk),.reset_(reset_),
            .push    (b_rd_req_fifo_push),
            .inData  (b_rd_req_input_info),
            .pop     (b_rd_req_fifo_pop),
            .outData (b_rd_req_output_info),
            .full    (b_rd_req_fifo_full),
            .empty   (b_rd_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire fifo_top_b_wr_buffer_valid = ~b_rd_req_fifo_empty;

`ifdef VIVANTE_DV_DEBUG
assign {d2_instr_PC_plus_one,
        d2_instr_ppu_id,
        d2_instr_group_id,
        d2_instr_simple_age,
        d2_b_rd_req_finish,
`else
assign {d2_b_rd_req_finish,
`endif
        d2_b_rd_reuse_hit,
        d2_instr_d_mode,
        d2_instr_8bit_adj,
        d2_instr_sparse,
        d2_instr_ls_vbase,
        d2_instr_wg_cnt,
        d2_instr_entry_id,
        d2_normal_b_buffer_wr_quadrant_id,
        d2_shift_b_buffer_wr_quadrant_id,
        d2_instr_p_buf_sel,
        d2_instr_v_buf_sel,
        d2_b_wr_buffer_is_bshift_own_flag,
        d2_b_wr_buffer_is_bshift_in_normal_flag,
        d2_shift_b_buffer_wr_paddr_0,
        d2_shift_b_buffer_wr_paddr_1,
        d2_shift_b_buffer_wr_paddr_2,
        d2_shift_b_buffer_wr_paddr_3,
        d2_shift_b_buffer_wr_paddr_4,
        d2_shift_b_buffer_wr_paddr_5,
        d2_shift_b_buffer_wr_paddr_6,
        d2_shift_b_buffer_wr_paddr_7,
        d2_b_wr_buffer_is_normal,
        d2_normal_b_buffer_wr_paddr_0,
        d2_normal_b_buffer_wr_paddr_1,
        d2_normal_b_buffer_wr_paddr_2,
        d2_normal_b_buffer_wr_paddr_3,
        d2_normal_b_buffer_wr_paddr_4,
        d2_normal_b_buffer_wr_paddr_5,
        d2_normal_b_buffer_wr_paddr_6,
        d2_normal_b_buffer_wr_paddr_7,
        d2_b_rd_req_last,
        d2_instr_b_ls_addr,
        d2_k_dim_stride,
        d2_n_dim_stride,
        d2_b_rd_req_data_type,
        d2_b_rd_req_decompress,
        d2_b_rd_req_swizzle_mode,
        d2_b_rd_req_trans_index,
        d2_b_rd_req_trans_en} = b_rd_req_output_info;
";

foreach my $addr (0..7){
print "
wire [",$local_b_buffer_addr_bit_width-1,":0] b_wr_normal_check_addr_${addr} = d2_normal_b_buffer_wr_paddr_${addr};
wire [",$local_b_buffer_addr_bit_width-1,":0] b_wr_shift_check_addr_${addr} = d2_shift_b_buffer_wr_paddr_${addr};";
}

print "
//b buffer resource check
//The last real request now carries finish, so it must still go through the check;
//only the reuse phantom, which carries no data, skips it.
wire b_wr_check_valid = fifo_top_b_wr_buffer_valid & (!d2_b_rd_reuse_hit);
//base paddr
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_normal_b_buffer_wr_paddr = d2_normal_b_buffer_wr_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] d2_shift_b_buffer_wr_paddr = d2_shift_b_buffer_wr_paddr_0;
//no reuse normal: per req inc ref cnt
wire ref_cnt_normal_inc_valid = b_rd_req_fifo_pop & (!d2_b_rd_reuse_hit) & d2_b_wr_buffer_is_normal;
wire [",$local_b_buffer_addr_bit_width-1,":0] ref_cnt_normal_inc_paddr = d2_normal_b_buffer_wr_paddr;

//no reuse shift: per req inc ref cnt
wire ref_cnt_shift_inc_valid = b_rd_req_fifo_pop & (!d2_b_rd_reuse_hit) & d2_b_wr_buffer_is_shift;
wire [",$local_b_buffer_addr_bit_width-1,":0] ref_cnt_shift_inc_paddr = d2_shift_b_buffer_wr_paddr;

//if reuse, do not need sent req to LS, but need add refcnt
wire [",$local_b_buffer_depth-1,":0] current_ref_cnt_inc_mask_temp;
";

foreach my $bit (0..127) {
print "
assign current_ref_cnt_inc_mask_temp[${bit}] = (ref_cnt_normal_inc_valid & (d2_normal_b_buffer_wr_paddr == ${local_b_buffer_addr_bit_width}'d${bit})) | 
                                          (ref_cnt_shift_inc_valid & (d2_shift_b_buffer_wr_paddr == ${local_b_buffer_addr_bit_width}'d${bit})) ;";
}

print "
wire current_ref_cnt_done = b_rd_req_fifo_pop & d2_b_rd_req_finish;
wire [",$local_b_buffer_depth-1,":0] current_ref_cnt_inc_mask;
wire [",$local_b_buffer_depth-1,":0] current_ref_cnt_inc_mask_nxt = current_ref_cnt_done ? ${local_b_buffer_depth}'d0 : (current_ref_cnt_inc_mask | current_ref_cnt_inc_mask_temp);
wire current_ref_cnt_inc_mask_update_valid = b_rd_req_fifo_pop;

gc_dren_reg #($local_b_buffer_depth, {${local_b_buffer_depth}'d0})
current_ref_cnt_inc_mask_reg(
    .out (current_ref_cnt_inc_mask), 
    .clk (clk), .reset_(reset_),
    .en  (current_ref_cnt_inc_mask_update_valid),
    .in  (current_ref_cnt_inc_mask_nxt)
);
";

foreach my $buf (0..3) {
print "
wire [",$local_b_buffer_depth-1,":0] sub_buffer_${buf}_ref_cnt_inc_mask;
//The snapshot used to happen one cycle after the last request, so the last lane had
//already been folded into current_ref_cnt_inc_mask. finish now rides on that request,
//so the same-cycle lane from current_ref_cnt_inc_mask_temp must be merged in here.
wire [",$local_b_buffer_depth-1,":0] sub_buffer_${buf}_ref_cnt_inc_mask_nxt = (current_ref_cnt_inc_mask | current_ref_cnt_inc_mask_temp);
wire sub_buffer_${buf}_ref_cnt_inc_mask_reg_en = b_rd_req_fifo_pop & d2_b_rd_req_finish & (!d2_b_rd_reuse_hit) & (d2_instr_p_buf_sel == ${b_buf_sel_bit_width}'d${buf});
gc_dren_reg #($local_b_buffer_depth, {${local_b_buffer_depth}'d0})
sub_buffer_${buf}_ref_cnt_inc_mask_reg(
    .out (sub_buffer_${buf}_ref_cnt_inc_mask), 
    .clk (clk), .reset_(reset_),
    .en  (sub_buffer_${buf}_ref_cnt_inc_mask_reg_en),
    .in  (sub_buffer_${buf}_ref_cnt_inc_mask_nxt)
);
";
}


print "
wire ref_cnt_done_inc_valid = b_rd_req_fifo_pop & d2_b_rd_req_finish & d2_b_rd_reuse_hit;
wire [",$local_b_buffer_depth-1,":0] ref_cnt_done_inc_mask = (d2_instr_p_buf_sel == ${b_buf_sel_bit_width}'d3) ? sub_buffer_3_ref_cnt_inc_mask :
                                     (d2_instr_p_buf_sel == ${b_buf_sel_bit_width}'d2) ? sub_buffer_2_ref_cnt_inc_mask :
                                     (d2_instr_p_buf_sel == ${b_buf_sel_bit_width}'d1) ? sub_buffer_1_ref_cnt_inc_mask : sub_buffer_0_ref_cnt_inc_mask;//reuse inc

wire ref_cnt_each_inc_valid = b_rd_req_fifo_pop & (!d2_b_rd_reuse_hit);
wire [",$local_b_buffer_depth-1,":0] ref_cnt_each_inc_mask = current_ref_cnt_inc_mask_temp;//no reuse inc

assign ack_cnt_inc_mask_update_valid = b_rd_req_fifo_pop & d2_b_rd_req_finish & d2_b_rd_reuse_hit;//keep reuse inst inc mask for ack cnt inc
assign ack_cnt_inc_mask = ref_cnt_done_inc_mask;
assign ack_cnt_inc_entry_id = d2_instr_entry_id;

wire b_8bit_trans_first_req = d2_b_rd_req_trans_en & d2_instr_8bit_adj & (d2_b_rd_req_trans_index == 3'd0);

/*gc_ppu_mma_b_buffer_check AUTO_TEMPLATE(
    .clk (clk),
    .reset_ (reset_),
    .b_wr_sparse (d2_instr_sparse),
    .ref_cnt_clear_lane_mask (ref_cnt_clear_lane_mask),
    .ref_cnt_\\(.*\\)_clear_\\(.*\\) (ref_cnt_\\1_clear_\\2),
);*/
gc_ppu_mma_b_buffer_check u_b_buffer_check(/*AUTOINST*/
);

`ifdef VIVANTE_DV_DEBUG
assign umma_dbg_b_instr_valid = b_rd_req_fifo_pop & d2_b_rd_req_finish;
assign umma_dbg_b_reuse_hit_valid = ref_cnt_done_inc_valid;
assign umma_dbg_b_reuse_hit_PC_plus_one = d2_instr_PC_plus_one;
`endif
";


print "
wire ppu2l1lstx_rd_b_req_valid_temp = b_rd_req_fifo_pop & (!d2_b_rd_reuse_hit);
ppu2l1lstx_rd_b_req_t ppu2l1lstx_rd_b_req_pkt_temp;
assign ppu2l1lstx_rd_b_req_pkt_temp.ls_vbase = d2_instr_ls_vbase;
assign ppu2l1lstx_rd_b_req_pkt_temp.base_address = d2_b_rd_req_addr;
assign ppu2l1lstx_rd_b_req_pkt_temp.data_type = d2_b_rd_req_data_type;
assign ppu2l1lstx_rd_b_req_pkt_temp.wg_cnt = d2_instr_wg_cnt;
assign ppu2l1lstx_rd_b_req_pkt_temp.entry_id = d2_instr_entry_id;
assign ppu2l1lstx_rd_b_req_pkt_temp.last = d2_b_rd_req_last;
assign ppu2l1lstx_rd_b_req_pkt_temp.swizzle_mode = d2_b_rd_req_swizzle_mode;
assign ppu2l1lstx_rd_b_req_pkt_temp.decompress = d2_b_rd_req_decompress;
assign ppu2l1lstx_rd_b_req_pkt_temp.trans_en = d2_b_rd_req_trans_en;
assign ppu2l1lstx_rd_b_req_pkt_temp.trans_index = d2_b_rd_req_trans_index[0];
assign ppu2l1lstx_rd_b_req_pkt_temp.is_normal = d2_b_wr_buffer_is_normal;
assign ppu2l1lstx_rd_b_req_pkt_temp.is_shift = d2_b_wr_buffer_is_shift;
`ifdef VIVANTE_DV_DEBUG
assign ppu2l1lstx_rd_b_req_pkt_temp.PC_plus_one = d2_instr_PC_plus_one;
assign ppu2l1lstx_rd_b_req_pkt_temp.ppu_id = d2_instr_ppu_id;
assign ppu2l1lstx_rd_b_req_pkt_temp.qppu_id = d2_instr_group_id[5:4];
assign ppu2l1lstx_rd_b_req_pkt_temp.sg_num = d2_instr_group_id[3:0];
assign ppu2l1lstx_rd_b_req_pkt_temp.instr_cnt = d2_instr_simple_age;
assign ppu2l1lstx_rd_b_req_pkt_temp.ls_addr = d2_b_rd_req_addr;
`endif

assign umma_b_buffer_wr_addr_fifo_push = ppu2l1lstx_rd_b_req_valid_temp;
assign umma_b_buffer_is_shift = ppu2l1lstx_rd_b_req_pkt_temp.is_shift;
assign umma_b_buffer_is_normal = ppu2l1lstx_rd_b_req_pkt_temp.is_normal;
assign umma_b_buffer_shift_wr_quadrant_id = d2_shift_b_buffer_wr_quadrant_id;
assign umma_b_buffer_shift_wr_addr = d2_shift_b_buffer_wr_paddr;
assign umma_b_buffer_normal_wr_quadrant_id = d2_normal_b_buffer_wr_quadrant_id;
assign umma_b_buffer_normal_wr_addr = d2_normal_b_buffer_wr_paddr;

`ifdef VIVANTE_DV_DEBUG
assign ppu2l1lstx_rd_b_req_wr_valid = umma_b_buffer_wr_addr_fifo_push;
assign ppu2l1lstx_rd_b_req_normal_wr_addr = umma_b_buffer_normal_wr_addr;
assign ppu2l1lstx_rd_b_req_shift_wr_addr = umma_b_buffer_shift_wr_addr;
assign ppu2l1lstx_rd_b_req_normal_wr_quadrant_id = umma_b_buffer_normal_wr_quadrant_id;
assign ppu2l1lstx_rd_b_req_shift_wr_quadrant_id = umma_b_buffer_shift_wr_quadrant_id;
assign ppu2l1lstx_rd_b_req_is_normal_flag = umma_b_buffer_is_normal;
assign ppu2l1lstx_rd_b_req_is_shift_flag = umma_b_buffer_is_shift;
assign umma_b_buffer_p_buf_sel = d2_instr_p_buf_sel;
assign ppu2l1lstx_rd_b_req_PC_plus_one = ppu2l1lstx_rd_b_req_pkt_temp.PC_plus_one;
`endif

wire ppu2l1lstx_rd_b_req_credit_fifo_idle;

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2l1lstx_rd_b_req_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2l1lstx_rd_b_req_valid),
    .remote_data          (ppu2l1lstx_rd_b_req_pkt),
    .ready_local          (ppu2l1lstx_rd_b_req_local_ready),
    //input
    .remote_taken         (ppu2l1lstx_rd_b_req_taken),
    .local_valid          (ppu2l1lstx_rd_b_req_valid_temp),
    .local_data           (ppu2l1lstx_rd_b_req_pkt_temp),
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    .DATAWIDTH    (\$bits\(ppu2l1lstx_rd_b_req_t)), 
    .NUM_CREDITS  (PPU2QPPU_MMA_REQ_CREDIT_NUM))
ppu2l1lstx_rd_b_req_credit_fifo
  (/*AUTOINST*/);

";

print "
assign umma_b_info_valid = d1_valid_rise_edge;
assign umma_b_buffer_base_addr = d1_b_buffer_base_vaddr;
assign umma_b_reuse_hit = d1_reuse_hit;
assign umma_b_entry_id = d1_instr_entry_id;

assign umma_b_done_flag = b_rd_req_fifo_pop & d2_b_rd_req_finish;
assign umma_b_p_buf_sel = d2_instr_p_buf_sel;
assign umma_b_done_entry_id = d2_instr_entry_id;
";

print "
assign b_read_ctrl_idle = ppu2l1lstx_rd_b_req_credit_fifo_idle & b_rd_req_fifo_empty & idle_state;
assign b_stm_state = state;
assign b_reuse_hit = d2_b_rd_reuse_hit;
";

print "
`ifdef ASSERT_ON
b_read_8bit_trans: cover property (@(posedge clk) (ppu2l1lstx_rd_b_req_valid & ppu2l1lstx_rd_b_req_taken & (ppu2l1lstx_rd_b_req_pkt.data_type==2'd2) & ppu2l1lstx_rd_b_req_pkt.trans_en & (~ppu2l1lstx_rd_b_req_pkt.trans_index))
                                              |=> (ppu2l1lstx_rd_b_req_valid & (ppu2l1lstx_rd_b_req_pkt.data_type==2'd2) & ppu2l1lstx_rd_b_req_pkt.trans_en & ppu2l1lstx_rd_b_req_pkt.trans_index));

b_reuse_hit_assert: assert property (@(posedge clk) (d0_valid_rise_edge & ((umma_instr_n_size != d1_instr_n_size) | (umma_instr_wg_cnt != d1_instr_wg_cnt) | (umma_instr_wg_cnt == 1'b1) | (umma_instr_ws != d1_instr_ws) | (umma_instr_ws == 1'b0) | (umma_instr_sparse != d1_instr_sparse))) |=> (~d1_reuse_hit));

//fsm
b_read_fsm_idle : cover property (@(posedge clk) idle_state);
b_read_fsm_normal_read : cover property (@(posedge clk) normal_read_state);
b_read_fsm_normal_wait : cover property (@(posedge clk) normal_wait_state);
b_read_fsm_shift_read : cover property (@(posedge clk) shift_read_state);
b_read_fsm_shift_wait : cover property (@(posedge clk) shift_wait_state);
b_read_fsm_done : cover property (@(posedge clk) done_state);//reuse phantom only

b_read_fsm_idle_to_normal_read : cover property (@(posedge clk) idle_state |=> normal_read_state);
b_read_fsm_idle_to_normal_wait : cover property (@(posedge clk) idle_state |=> normal_wait_state);
b_read_fsm_idle_to_done : cover property (@(posedge clk) idle_state |=> done_state);//reuse phantom only
b_read_fsm_idle_to_idle : cover property (@(posedge clk) idle_state |=> idle_state);
b_read_fsm_normal_read_to_normal_wait : cover property (@(posedge clk) normal_read_state |=> normal_wait_state);
b_read_fsm_normal_read_to_shift_read : cover property (@(posedge clk) normal_read_state |=> shift_read_state);
b_read_fsm_normal_read_to_idle : cover property (@(posedge clk) normal_read_state |=> idle_state);
b_read_fsm_normal_read_to_normal_read : cover property (@(posedge clk) normal_read_state |=> normal_read_state);
b_read_fsm_shift_read_to_shift_wait : cover property (@(posedge clk) shift_read_state |=> shift_wait_state);
b_read_fsm_shift_read_to_idle : cover property (@(posedge clk) shift_read_state |=> idle_state);
b_read_fsm_shift_read_to_shift_read : cover property (@(posedge clk) shift_read_state |=> shift_read_state);
b_read_fsm_normal_wait_to_normal_read : cover property (@(posedge clk) normal_wait_state |=> normal_read_state);
b_read_fsm_normal_wait_to_normal_wait : cover property (@(posedge clk) normal_wait_state |=> normal_wait_state);
b_read_fsm_shift_wait_to_shift_read : cover property (@(posedge clk) shift_wait_state |=> shift_read_state);
b_read_fsm_shift_wait_to_shift_wait : cover property (@(posedge clk) shift_wait_state |=> shift_wait_state);
b_read_fsm_done_to_idle : cover property (@(posedge clk) done_state |=> idle_state);

//finish must be asserted exactly once per instruction: the last real request for a
//normal instruction, the phantom for a reuse instruction. Until the fsm returns to
//IDLE no second finish may appear.
b_finish_once_per_instr : assert property (@(posedge clk) disable iff (!reset_)
    (d1_b_rd_req_valid & d1_b_rd_req_finish) |-> 
    (!\$past(d1_b_rd_req_valid & d1_b_rd_req_finish) || \$past(b_read_start_flag)))
    else \$error(\"b_read_ctrl: finish asserted twice within one instruction\");

//A real request must never carry reuse_hit; only the phantom may. The whole
//done_flag to finish rewrite relies on this mutual exclusion.
b_reuse_hit_only_phantom : assert property (@(posedge clk) disable iff (!reset_)
    (d1_b_rd_req_valid & d1_b_rd_reuse_hit) |-> (done_state | d1_reuse_hit))
    else \$error(\"b_read_ctrl: reuse_hit asserted on a real request\");

//NORMAL_READ and SHIFT_READ must leave to IDLE, never to DONE: DONE is reuse only.
b_no_normal_read_to_done : assert property (@(posedge clk) disable iff (!reset_)
    (normal_read_state | shift_read_state) |=> (!done_state))
    else \$error(\"b_read_ctrl: non-reuse instruction entered DONE\");

//1x4, no trans, no shift, no sparse
//n only 64,128,256
b_1x4_no_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));
b_1x4_no_trans_no_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0)));
b_1x4_no_trans_no_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0)));

b_1x4_no_trans_no_shift_no_sp_n_64_test: cover property (@(posedge clk) (d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0) 
                                                                       & b_req_queue_ready & idle_state & b_read_start_flag) ##1
                                                                        (d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0) 
                                                                       & b_req_queue_ready & normal_read_state)##16
                                                                        (d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0) 
                                                                       & d1_b_rd_req_valid & d1_b_rd_req_finish)##1
                                                                        (d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0) 
                                                                       & b_req_queue_ready & idle_state));

//s_4x1, no trans, no shift, no sparse
b_s_4x1_no_trans_no_shift_no_sp_n_8: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd1) & (d1_instr_max_shift == 2'd0)));
b_s_4x1_no_trans_no_shift_no_sp_n_16: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd2) & (d1_instr_max_shift == 2'd0)));
b_s_4x1_no_trans_no_shift_no_sp_n_32: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd4) & (d1_instr_max_shift == 2'd0)));
b_s_4x1_no_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));
b_s_4x1_no_trans_no_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0)));
b_s_4x1_no_trans_no_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0)));

//d_4x1, no trans, no shift, no sparse
b_d_4x1_no_trans_no_shift_no_sp_n_16: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd2) & (d1_instr_max_shift == 2'd0)));
b_d_4x1_no_trans_no_shift_no_sp_n_32: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd4) & (d1_instr_max_shift == 2'd0)));
b_d_4x1_no_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));
b_d_4x1_no_trans_no_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0)));
b_d_4x1_no_trans_no_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0)));

//s_2x2, no trans, no shift, no sparse
//n only 64,128,256
b_s_2x2_no_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));
b_s_2x2_no_trans_no_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0)));
b_s_2x2_no_trans_no_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0)));

//d_2x2, no trans, no shift, no sparse
b_d_2x2_no_trans_no_shift_no_sp_n_16: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd2) & (d1_instr_max_shift == 2'd0)));
b_d_2x2_no_trans_no_shift_no_sp_n_32: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd4) & (d1_instr_max_shift == 2'd0)));
b_d_2x2_no_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));
b_d_2x2_no_trans_no_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0)));
b_d_2x2_no_trans_no_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_d_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0)));


//1x4, no trans, shift, no sparse
//n only 64,128,256
b_1x4_no_trans_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));
b_1x4_no_trans_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift != 2'd0)));
b_1x4_no_trans_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift != 2'd0)));

//s_4x1, no trans, shift, no sparse
b_s_4x1_no_trans_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));
b_s_4x1_no_trans_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift != 2'd0)));
b_s_4x1_no_trans_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift != 2'd0)));

//s_2x2, no trans, shift, no sparse
//n only 64,128,256
b_s_2x2_no_trans_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));
b_s_2x2_no_trans_shift_no_sp_n_128: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift != 2'd0)));
b_s_2x2_no_trans_shift_no_sp_n_256: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift != 2'd0)));

//8bits trans enable, no sparse
b_1x4_trans_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & d1_instr_8bit_adj & d1_instr_b_trans_en & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));

b_1x4_trans_no_shift_no_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & d1_instr_8bit_adj & d1_instr_b_trans_en & (!d1_instr_sparse) & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));

b_1x4_trans_shift_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & d1_instr_8bit_adj & d1_instr_b_trans_en & d1_instr_sparse & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));

//sparse
b_1x4_no_trans_no_shift_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & d1_instr_sparse & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift == 2'd0)));

b_1x4_no_trans_shift_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_1x4 & (!d1_instr_b_trans_en) & d1_instr_sparse & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));

//8bits trans enable, sparse
b_s_2x2_trans_shift_sp_n_64: cover property (@(posedge clk) ((!d1_reuse_hit) & d1_instr_s_2x2 & (d1_instr_b_trans_en) & d1_instr_8bit_adj & d1_instr_sparse & d1_b_rd_req_valid & d1_b_rd_req_finish & (d1_instr_n_size == 6'd8) & (d1_instr_max_shift != 2'd0)));


b_d_4x1_multi_instr_simple: cover property (@(posedge clk) (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state & b_read_start_flag) ##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & normal_read_state)##16
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & d1_b_rd_req_valid & d1_b_rd_req_finish)##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state)##1
                                                           (idle_state)##3
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state & b_read_start_flag)##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & normal_read_state)##16
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & d1_b_rd_req_valid & d1_b_rd_req_finish)##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd16) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state));

b_d_4x1_one_instr_simple: cover property (@(posedge clk) (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state & b_read_start_flag) ##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & normal_read_state)##32
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0) 
                                                           & d1_b_rd_req_valid & d1_b_rd_req_finish)##1
                                                           (d1_instr_d_4x1 & (!d1_instr_b_trans_en) & (!d1_instr_sparse) & (d1_instr_n_size == 6'd32) & (d1_instr_max_shift == 2'd0) 
                                                           & b_req_queue_ready & idle_state));

b_reuse_check : assert property (@(posedge clk) (d0_valid_rise_edge & d0_reuse_hit) |-> ((d1_instr_wg_cnt == umma_instr_wg_cnt) & (umma_instr_d_mode == d1_instr_d_mode) & (umma_instr_n_size == d1_instr_n_size)));

b_s_1x4_8bit_trans_n_size_check : assert property (@(posedge clk) ((d1_valid_rise_edge & (d1_instr_d_mode == 3'h0) & d1_instr_8bit_adj & d1_instr_b_trans_en) 
                                                                  |-> ((d1_instr_n_size == 6'd8) | (d1_instr_n_size == 6'd16) | (d1_instr_n_size == 6'd32))));
b_s_4x1_8bit_trans_n_size_check : assert property (@(posedge clk) ((d1_valid_rise_edge & ((d1_instr_d_mode == 3'h2)|(d1_instr_d_mode == 3'h3)) & d1_instr_8bit_adj & d1_instr_b_trans_en) 
                                                                  |-> ((d1_instr_n_size != 6'd0) & (d1_instr_n_size[0] == 1'b0))));//16 stride
b_d_4x1_8bit_trans_n_size_check : assert property (@(posedge clk) ((d1_valid_rise_edge & ((d1_instr_d_mode == 3'h5)|(d1_instr_d_mode == 3'h6)) & d1_instr_8bit_adj & d1_instr_b_trans_en) 
                                                                  |-> ((d1_instr_n_size != 6'd0) & (d1_instr_n_size[1:0] == 2'b0))));//32 stride
b_s_2x2_8bit_trans_n_size_check : assert property (@(posedge clk) ((d1_valid_rise_edge & (d1_instr_d_mode == 3'h1) & d1_instr_8bit_adj & d1_instr_b_trans_en) 
                                                                  |-> ((d1_instr_n_size == 6'd8) | (d1_instr_n_size == 6'd16) | (d1_instr_n_size == 6'd32))));
b_d_2x2_8bit_trans_n_size_check : assert property (@(posedge clk) ((d1_valid_rise_edge & (d1_instr_d_mode == 3'h4) & d1_instr_8bit_adj & d1_instr_b_trans_en) 
                                                                  |-> ((d1_instr_n_size != 6'd0) & (d1_instr_n_size[1:0] == 2'b0))));//32 stride

b_8bit_trans_maxshift_check : assert property (@(posedge clk) ((d1_valid_rise_edge & d1_instr_8bit_adj & d1_instr_b_trans_en) |-> (d1_instr_max_shift != 3'd1)));

b_n_size_zero_check : assert property (@(posedge clk) (d1_valid_rise_edge |-> (d1_instr_n_size_adj != 6'd0)));
";

foreach my $buf (0..3) {
print "
b${buf}_buffer_base_addr_range_check : assert property (@(posedge clk) (d1_valid_rise_edge |-> (d1_b${buf}_buffer_base_addr < d1_b_sub_buf_vaddr_max))) 
                                       else \$error(\"b${buf} sub buffer base address out of its sub buffer range\");
";
}

print "

`endif
";

print "
endmodule
";

print Standard_Footer();

