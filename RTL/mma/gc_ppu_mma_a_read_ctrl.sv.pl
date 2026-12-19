use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use ppu_top_settings;
use chip_config;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_a_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";



print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
umma_instr_a_ls_PC_plus_one,
umma_instr_a_ls_ppu_id,
umma_instr_a_ls_group_id,
umma_instr_a_ls_simple_age,
umma_instr_a_mb_PC_plus_one,
umma_instr_a_mb_group_id,
umma_instr_a_mb_ppu_id,
ppu2qppu_0_req_umma_a_PC_plus_one,
ppu2qppu_1_req_umma_a_PC_plus_one,
ppu2qppu_2_req_umma_a_PC_plus_one,
ppu2qppu_3_req_umma_a_PC_plus_one,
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

localparam MB_IDLE  = 2'd0;
localparam MB_READ  = 2'd1;
localparam MB_WAIT  = 2'd2;
localparam MB_DONE  = 2'd3;

localparam LS_IDLE  = 2'd0;
localparam LS_READ  = 2'd1;
localparam LS_WAIT  = 2'd2;
localparam LS_DONE  = 2'd3;

";

print "
input                               clk;
input                               reset_;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_A_CNT_DEC");
print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_A_READ");

print "
input                                umma_instr_ls_valid;
input [",$entry_id_bit_width-1,":0]                          umma_instr_ls_entry_id;
input [",$instr_age_bit_width-1,":0]                         umma_instr_ls_age;
input                                umma_instr_ls_wg_cnt;
input [",$kind_bit_width-1,":0]                          umma_instr_ls_kind;
input [",$m_size_bit_width-1,":0]                          umma_instr_ls_m_size; //M>>5
input [",$d_mode_bit_width-1,":0]                          umma_instr_ls_d_mode;
input [",$a_type_bit_width-1,":0]                          umma_instr_ls_a_type; //16bit, 8bit, 32bit
input                                umma_instr_ls_a_trans_en;
input                                umma_instr_ls_a_set_id;
input                                umma_instr_ls_a_reuse_hit;
input [",$mb_addr_bit_width-1,":0]                         umma_instr_ls_d_mb_addr;
input [",$umma_instr_ls_desc_bit_width-1,":0] umma_instr_a_ls_desc_bundle;

input                               umma_instr_mb_valid;
input [",$entry_id_bit_width-1,":0]                         umma_instr_mb_entry_id;
input [1:0]                         umma_instr_mb_age;
input [",$d_mode_bit_width-1,":0]                         umma_instr_mb_d_mode;
input [",$m_size_bit_width-1,":0]                         umma_instr_mb_m_size; //M>>5
input                               umma_instr_mb_a_set_id;
input                               umma_instr_mb_a_reuse_hit;
input [",$mb_addr_bit_width-1,":0]                        umma_instr_a_mb_addr;

input                               umma_instr_mb_a_set_0_available;
input [",$entry_id_bit_width-1,":0]                        umma_instr_mb_a_set_0_entry_id;
input                               umma_instr_mb_a_set_1_available;
input [",$entry_id_bit_width-1,":0]                        umma_instr_mb_a_set_1_entry_id;

input [5:0]                         total_read_credit_cnt;
input                               umma_a_rd_req_fifo_pop;
input                               umma_a_rd_req_trans_en;
input                               umma_a_rd_req_trans_index;

input [",$ls_vbase_bit_width-1,":0]                         umma_entry_0_ls_vbase;
input [",$ls_vbase_bit_width-1,":0]                         umma_entry_1_ls_vbase;
input [",$ls_vbase_bit_width-1,":0]                         umma_entry_2_ls_vbase;

//read LS
output                              umma_rd_ls_a_req_valid;
`ifdef VIVANTE_DV_DEBUG
output [",$pc_width+1+$group_id_bit_width+2+$src_a_ls_req_bundle_bit_width,"-1:0]                     umma_rd_ls_a_req_bundle;
`else
output [$src_a_ls_req_bundle_bit_width-1:0]                     umma_rd_ls_a_req_bundle;
`endif

//read MB
output                              umma_a_read_mb_stm_idle;
output                              umma_a_read_mb_src_done;
";

print "
//reuse check
output                              umma_a_ls_info_valid;
output                              umma_a_ls_set_id;
output [",$entry_id_bit_width-1,":0]                        umma_a_ls_entry_id;
output                              umma_a_ls_reuse_hit;

output                              umma_a_mb_info_valid;
output                              umma_a_mb_set_id;
output [",$entry_id_bit_width-1,":0]                        umma_a_mb_entry_id;
output                              umma_a_mb_reuse_hit;

output                              umma_a_mb_reuse_ready;
output                              umma_a_ls_reuse_ready;
output [",$entry_id_bit_width-1,":0]                        umma_a_mb_reuse_ready_entry_id;
output [",$entry_id_bit_width-1,":0]                        umma_a_ls_reuse_ready_entry_id;

output                              umma_a_read_ls_stm_idle;
output                              umma_a_read_ls_src_done;

output                              a_read_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
input [1:0]                         umma_instr_a_ls_simple_age;
input                               umma_instr_a_ls_ppu_id;
input [",$group_id_bit_width-1,":0]                         umma_instr_a_ls_group_id;
input [",$pc_width-1,":0]                         umma_instr_a_ls_PC_plus_one;
input [",$pc_width-1,":0]                         umma_instr_a_mb_PC_plus_one;
input [",$group_id_bit_width-1,":0]               umma_instr_a_mb_group_id;
input                               umma_instr_a_mb_ppu_id;
`endif

//debug register
output                              a_ls_req_queue_ready;
output                              a_mb_req_queue_ready;
output [1:0]                        a_ls_state;
output [1:0]                        a_mb_state;
output                              a_ls_read_credit_cnt_is_zero;
output                              a_ls_reuse_hit;
output                              a_mb_reuse_hit;
";

print "
/*AUTOWIRE*/
";

print "
//input flop
wire d0_instr_mb_valid = umma_instr_mb_valid;
wire d1_instr_mb_valid;
gc_dren_reg #(1, {1'b0}) 
dx_instr_mb_valid_reg(.clk(clk), .reset_(reset_),
  .en(|{d0_instr_mb_valid, d1_instr_mb_valid}),
  .in (d0_instr_mb_valid),
  .out(d1_instr_mb_valid)
);

wire d0_mb_valid_rise_edge = d0_instr_mb_valid & (!d1_instr_mb_valid);
wire d1_mb_valid_rise_edge;

gc_dren_reg #(1, {1'b0}) 
d1_mb_valid_rise_edge_reg(.clk(clk), .reset_(reset_),
  .en(|{d0_mb_valid_rise_edge, d1_mb_valid_rise_edge}),
  .in (d0_mb_valid_rise_edge),
  .out(d1_mb_valid_rise_edge)
);

//LS instruction accept. The arbiter delivers a level valid that is already
//qualified by ls_idle_state, and the FSM leaves IDLE on accept, so a single
//cycle pulse is produced without an edge detector.
wire ls_instr_accept;
";


print "
//ls info flop
`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$group_id_bit_width+2+$src_a_ls_input_info_bit_width-1,":0] d0_instr_ls_info = {umma_instr_a_ls_PC_plus_one,
              umma_instr_a_ls_ppu_id,
              umma_instr_a_ls_group_id,
              umma_instr_a_ls_simple_age,
              umma_instr_ls_entry_id,
`else
wire [",$src_a_ls_input_info_bit_width-1,":0] d0_instr_ls_info = {umma_instr_ls_entry_id,
`endif
              umma_instr_ls_age,
              umma_instr_ls_wg_cnt,
              umma_instr_ls_kind,
              umma_instr_ls_m_size,
              umma_instr_ls_d_mode,
              umma_instr_ls_a_type,
              umma_instr_ls_a_trans_en,
              umma_instr_ls_a_set_id,
              umma_instr_ls_a_reuse_hit,
              umma_instr_ls_d_mb_addr,
              umma_instr_a_ls_desc_bundle};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+$group_id_bit_width+2+$src_a_ls_input_info_bit_width,"-1:0] d1_instr_ls_info;
gc_den_reg #(",$pc_width+1+$group_id_bit_width+2+$src_a_ls_input_info_bit_width,")
`else
wire [$src_a_ls_input_info_bit_width-1:0] d1_instr_ls_info;
gc_den_reg #($src_a_ls_input_info_bit_width)
`endif
d1_instr_ls_info_reg(
    .out (d1_instr_ls_info), 
    .clk (clk), .reset_(reset_),
    .en  (ls_instr_accept),
    .in  (d0_instr_ls_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d1_instr_ls_PC_plus_one;
wire d1_instr_ls_ppu_id;
wire [$group_id_bit_width-1:0] d1_instr_ls_group_id;
wire [1:0] d1_instr_ls_simple_age;
`endif
wire [$entry_id_bit_width-1:0]  d1_instr_ls_entry_id;
wire [$ls_vbase_bit_width-1:0] d1_instr_ls_vbase = (d1_instr_ls_entry_id == ${entry_id_bit_width}'d0) ? umma_entry_0_ls_vbase :
                                  (d1_instr_ls_entry_id == ${entry_id_bit_width}'d1) ? umma_entry_1_ls_vbase :
                                  (d1_instr_ls_entry_id == ${entry_id_bit_width}'d2) ? umma_entry_2_ls_vbase : ${ls_vbase_bit_width}'d0;
wire [$instr_age_bit_width-1:0] d1_instr_ls_age;
wire          d1_instr_ls_wg_cnt;
wire [$kind_bit_width-1:0]  d1_instr_ls_kind;
wire [$m_size_bit_width-1:0]  d1_instr_ls_m_size; 
wire [$d_mode_bit_width-1:0]  d1_instr_ls_d_mode;
wire [$a_type_bit_width-1:0]  d1_instr_ls_a_type; 
wire          d1_instr_ls_a_trans_en;
wire          d1_instr_ls_a_reuse_hit;
wire          d1_instr_ls_a_set_id;
wire [$mb_addr_bit_width-1:0] d1_instr_ls_d_mb_addr;
wire [$umma_instr_ls_desc_bit_width-1:0] d1_instr_a_ls_desc_bundle;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_ls_PC_plus_one,
        d1_instr_ls_ppu_id,
        d1_instr_ls_group_id,
        d1_instr_ls_simple_age,
        d1_instr_ls_entry_id,
`else
assign {d1_instr_ls_entry_id,
`endif
        d1_instr_ls_age,
        d1_instr_ls_wg_cnt,
        d1_instr_ls_kind,
        d1_instr_ls_m_size,
        d1_instr_ls_d_mode,
        d1_instr_ls_a_type,
        d1_instr_ls_a_trans_en,
        d1_instr_ls_a_set_id,
        d1_instr_ls_a_reuse_hit,
        d1_instr_ls_d_mb_addr,
        d1_instr_a_ls_desc_bundle} = d1_instr_ls_info;

wire d1_instr_ls_4bit = ((d1_instr_ls_kind == F8F6F4)|(d1_instr_ls_kind == MXF8F6F4)) ? (d1_instr_ls_a_type == INTER_E2M1) :
                                                   (d1_instr_ls_kind == MXF4)   ? (d1_instr_ls_a_type == INTER_E2M1) : 1'b0;

wire d1_instr_ls_8bit = ((d1_instr_ls_kind == F8F6F4)|(d1_instr_ls_kind == MXF8F6F4)) ? ((d1_instr_ls_a_type == INTER_E4M3)|
                                                                                (d1_instr_ls_a_type == INTER_E5M2)|
                                                                                (d1_instr_ls_a_type == INTER_E2M3)|
                                                                                (d1_instr_ls_a_type == INTER_E3M2)) :
                                                   (d1_instr_ls_kind == I8)     ? ((d1_instr_ls_a_type == INTER_U8)|
                                                                                (d1_instr_ls_a_type == INTER_S8)) : 1'b0;

wire d1_instr_ls_16bit = (d1_instr_ls_kind == FP16) ? ((d1_instr_ls_a_type == INTER_FP16)|(d1_instr_ls_a_type == INTER_BF16)) : 1'b0;
wire d1_instr_ls_32bit = (d1_instr_ls_kind == TF32) ? (d1_instr_ls_a_type == INTER_TF32) : 1'b0;

wire d1_instr_ls_8bit_adj = d1_instr_ls_4bit | d1_instr_ls_8bit;

wire d1_instr_ls_1x4 = (d1_instr_ls_d_mode == S_1X4_F);
wire d1_instr_ls_4x1 = (d1_instr_ls_d_mode == S_4X1_H) | (d1_instr_ls_d_mode == S_4X1_F)| 
                       (d1_instr_ls_d_mode == D_4X1_F) | (d1_instr_ls_d_mode == D_4X1_H);
wire d1_instr_ls_2x2 = (d1_instr_ls_d_mode == S_2X2_F) | (d1_instr_ls_d_mode == D_2X2_F);
wire d1_instr_ls_is_half = (d1_instr_ls_d_mode == S_4X1_H) | (d1_instr_ls_d_mode == D_4X1_H);

wire d1_instr_ls_d_lane_id_is_16 = d1_instr_ls_is_half & (d1_instr_ls_d_mb_addr[31:16] == 16'd16);

//0: no decompress, mxf8/mxf4; 1: 6b_to_8b; 2: 4b_to_8b; 3: reserve
wire [2-1:0] d1_a_rd_req_decompress = (((d1_instr_ls_kind == MXF8F6F4)|(d1_instr_ls_kind == F8F6F4)) & ((d1_instr_ls_a_type == INTER_E2M3)|(d1_instr_ls_a_type == INTER_E3M2))) ? 2'd1 :
                                      (((d1_instr_ls_kind == MXF8F6F4)|(d1_instr_ls_kind == F8F6F4)) &  (d1_instr_ls_a_type == INTER_E2M1)) ? 2'd2 : 2'd0 ;
";

print "
//mb info flop
`ifdef VIVANTE_DV_DEBUG
wire [1:0] umma_instr_a_mb_qppu_id = umma_instr_a_mb_group_id[5:4];
wire [$group_number_bit_width-1:0] umma_instr_a_mb_sg_num = umma_instr_a_mb_group_id[3:0];
wire [",$pc_width+$src_a_mb_input_info_bit_width+1+2+$group_number_bit_width,"-1:0] d0_instr_mb_info = {umma_instr_a_mb_PC_plus_one,
                umma_instr_a_mb_ppu_id,
                umma_instr_a_mb_qppu_id,
                umma_instr_a_mb_sg_num,
                umma_instr_mb_entry_id,
`else
wire [$src_a_mb_input_info_bit_width-1:0] d0_instr_mb_info = {umma_instr_mb_entry_id,
`endif
                umma_instr_mb_age,
                umma_instr_mb_d_mode,
                umma_instr_mb_m_size,
                umma_instr_mb_a_set_id,
                umma_instr_mb_a_reuse_hit,
                umma_instr_a_mb_addr};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+$src_a_mb_input_info_bit_width+1+2+$group_number_bit_width,"-1:0] d1_instr_mb_info;
gc_den_reg #(",$pc_width+$src_a_mb_input_info_bit_width+1+2+$group_number_bit_width,")
`else
wire [$src_a_mb_input_info_bit_width-1:0] d1_instr_mb_info;
gc_den_reg #($src_a_mb_input_info_bit_width)
`endif
d1_instr_mb_info_reg(
    .out (d1_instr_mb_info), 
    .clk (clk), .reset_(reset_),
    .en  (d0_mb_valid_rise_edge),
    .in  (d0_instr_mb_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d1_instr_mb_PC_plus_one;
wire  d1_instr_mb_ppu_id;
wire [1:0] d1_instr_mb_qppu_id;
wire [$group_number_bit_width-1:0] d1_instr_mb_sg_num;
`endif
wire [$entry_id_bit_width-1:0]  d1_instr_mb_entry_id;
wire [1:0]  d1_instr_mb_age;
wire [$d_mode_bit_width-1:0]  d1_instr_mb_d_mode; 
wire [$m_size_bit_width-1:0]  d1_instr_mb_m_size; 
wire        d1_instr_mb_a_set_id;
wire        d1_instr_mb_a_reuse_hit;
wire [$mb_addr_bit_width-1:0] d1_instr_a_mb_addr;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_mb_PC_plus_one,
        d1_instr_mb_ppu_id,
        d1_instr_mb_qppu_id,
        d1_instr_mb_sg_num,
        d1_instr_mb_entry_id,        
`else
assign {d1_instr_mb_entry_id,
`endif
        d1_instr_mb_age,
        d1_instr_mb_d_mode,
        d1_instr_mb_m_size,
        d1_instr_mb_a_set_id,
        d1_instr_mb_a_reuse_hit,
        d1_instr_a_mb_addr} = d1_instr_mb_info;

wire d1_instr_mb_is_half = (d1_instr_mb_d_mode == S_4X1_H) | (d1_instr_mb_d_mode == D_4X1_H);
";



print "
//stm to control read
wire ls_req_queue_ready;
wire ls_read_start_flag = ls_instr_accept;
wire ls_read_last_flag;
wire ls_finish_flag;//single cycle: the last request of this instruction is enqueued

wire [1:0] ls_state;
reg  [1:0] ls_state_nxt;

wire ls_idle_state = ls_state == LS_IDLE;
wire ls_read_state = ls_state == LS_READ;
wire ls_wait_state = ls_state == LS_WAIT;
wire ls_done_state = ls_state == LS_DONE;

//The parent arbiter drives a level valid that is already qualified by
//ls_idle_state, so a single-cycle accept pulse needs no edge detector. This
//change only removes the DONE parking cycle and the two edge-detect stages;
//accepting the next instruction on the last read cycle is out of scope.
assign ls_instr_accept = umma_instr_ls_valid & ls_idle_state;
assign ls_finish_flag = ls_read_state & ls_read_last_flag;

assign umma_a_read_ls_stm_idle = ls_idle_state;
assign umma_a_read_ls_src_done = ls_done_state | ls_finish_flag;

wire ls_state_en = ls_instr_accept | ls_read_state | ls_wait_state | ls_done_state;

gc_dren_reg #(2, {2'd0})
ls_state_reg(
    .out (ls_state), 
    .clk (clk), .reset_(reset_),
    .en  (ls_state_en), 
    .in  (ls_state_nxt)
);

always@(*) begin
    ls_state_nxt = ls_state;
    case(ls_state) 
        LS_IDLE: 
            ls_state_nxt = ls_instr_accept ? (umma_instr_ls_a_reuse_hit ? LS_DONE : (ls_req_queue_ready ? LS_READ : LS_WAIT)) : LS_IDLE;
        LS_READ:
            ls_state_nxt = ls_read_last_flag ? LS_IDLE : ls_req_queue_ready ? LS_READ : LS_WAIT;
        LS_WAIT:
            ls_state_nxt = ls_req_queue_ready ? LS_READ : LS_WAIT;
        LS_DONE: 
            ls_state_nxt = LS_IDLE;
        default: 
            ls_state_nxt = LS_IDLE;
    endcase
end

wire [",$m_size_bit_width+2-1,":0] d1_real_m_size = (({2'b0,d1_instr_ls_m_size}<<2)>>d1_instr_ls_wg_cnt);//1WG m size max 128, real_m_size = m>>3, one represents 8 row

//K dim cnt
wire [1:0] d1_k_dim_cnt;//8bit trans: 4, else: 2
wire d1_k_dim_cnt_last;
wire [1:0] d1_k_dim_cnt_nxt = d1_k_dim_cnt_last ? 2'd0 : (d1_k_dim_cnt + 2'd1);
wire d1_k_dim_cnt_reg_en = ls_read_state & ls_req_queue_ready;

gc_dren_reg #(2, {2'd0})
d1_k_dim_cnt_reg(
    .out (d1_k_dim_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_cnt_reg_en), 
    .in  (d1_k_dim_cnt_nxt)
);

assign d1_k_dim_cnt_last = (d1_instr_ls_8bit_adj & d1_instr_ls_a_trans_en) ? ((d1_k_dim_cnt == 2'd3) & d1_k_dim_cnt_reg_en) : ((d1_k_dim_cnt == 2'd1) & d1_k_dim_cnt_reg_en);

//k dim last cnt
wire [1:0] d1_k_dim_last_cnt;
wire d1_k_dim_last_cnt_last;
wire [1:0] d1_k_dim_last_cnt_nxt = d1_k_dim_last_cnt_last ? 2'd0 : (d1_k_dim_last_cnt + 2'd1);
wire d1_k_dim_last_cnt_reg_en = ls_read_state & d1_k_dim_cnt_last & ls_req_queue_ready;

gc_dren_reg #(2, {2'd0})
d1_k_dim_cnt_last_cnt_reg(
    .out (d1_k_dim_last_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_last_cnt_reg_en), 
    .in  (d1_k_dim_last_cnt_nxt)
);

assign d1_k_dim_last_cnt_last = d1_instr_ls_4x1 ? ((d1_k_dim_last_cnt == 2'd3) & d1_k_dim_cnt_last) :
                                d1_instr_ls_2x2 ? ((d1_k_dim_last_cnt == 2'd1) & d1_k_dim_cnt_last) : d1_k_dim_cnt_last;

//m dim round start 
wire [4:0] d1_m_dim_round_start;//max 128/8-1 = 15
wire d1_m_dim_round_start_last;
wire [4:0] d1_m_dim_round_start_nxt = d1_m_dim_round_start_last ? 5'd0 : (d1_m_dim_round_start + 5'd1);
wire d1_m_dim_round_start_reg_en = ls_read_state & d1_k_dim_last_cnt_last & ls_req_queue_ready;

gc_dren_reg #(5, {5'd0})
d1_m_dim_round_start_reg(
    .out (d1_m_dim_round_start), 
    .clk (clk), .reset_(reset_),
    .en  (d1_m_dim_round_start_reg_en),
    .in  (d1_m_dim_round_start_nxt)
);

wire [",$m_size_bit_width+2-1,":0] d1_real_m_size_adj = (d1_instr_ls_8bit_adj & d1_instr_ls_a_trans_en) ? (d1_real_m_size>>1) : d1_real_m_size;//8bit trans, one core matrix m=16, M step is 16, m_size is m>>3, so need to m_size>>1
assign d1_m_dim_round_start_last = d1_instr_ls_4x1 ? ((d1_m_dim_round_start == ((d1_real_m_size_adj>>2)-1)) & d1_k_dim_last_cnt_last) ://4x1, cnt need round M/4 times
                                   d1_instr_ls_2x2 ? ((d1_m_dim_round_start == ((d1_real_m_size_adj>>1)-1)) & d1_k_dim_last_cnt_last) ://2x2, cnt need round M/2 times
                                                     ((d1_m_dim_round_start == (d1_real_m_size_adj-1)) & d1_k_dim_last_cnt_last);//4x1, cnt need round M times

//m dim stride cnt
wire [4:0] d1_m_dim_inc = d1_instr_ls_4x1 ? (d1_real_m_size_adj>>2) : d1_instr_ls_2x2 ? (d1_real_m_size_adj>>1) : 5'd0;//same as d1_n_dim_round_start_last condition
wire [4:0] d1_m_dim_stride_cnt;
wire d1_m_dim_stride_cnt_last;
wire [4:0] d1_m_dim_stride_cnt_nxt = d1_m_dim_stride_cnt_last ? 5'd0 : (d1_m_dim_stride_cnt + d1_m_dim_inc);
wire d1_m_dim_stride_cnt_reg_en = ls_read_state & d1_k_dim_cnt_last & ls_req_queue_ready;

gc_dren_reg #(5, {5'd0})
d1_m_dim_stride_cnt_reg(
    .out (d1_m_dim_stride_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_m_dim_stride_cnt_reg_en), 
    .in  (d1_m_dim_stride_cnt_nxt)
);

assign d1_m_dim_stride_cnt_last = d1_instr_ls_4x1 ? ((d1_m_dim_stride_cnt == ((d1_real_m_size_adj>>1)+(d1_real_m_size_adj>>2))) & (d1_k_dim_cnt_last)) ://only 0, N/4, N/2, 3N/4, last is 3N/4
                                  d1_instr_ls_2x2 ? ((d1_m_dim_stride_cnt == (d1_real_m_size_adj>>1)) & (d1_k_dim_cnt_last)) : //only 0, N/2, last is N/2
                                                    ((d1_m_dim_stride_cnt == 5'd0) & (d1_k_dim_cnt_last));//only 0

//m dim cnt
wire d1_m_dim_cnt_last;
wire [4:0] d1_m_dim_cnt = d1_m_dim_stride_cnt + d1_m_dim_round_start;

assign d1_m_dim_cnt_last = (d1_m_dim_cnt == (d1_real_m_size_adj-5'd1)) & d1_m_dim_stride_cnt_last;
assign ls_read_last_flag = d1_m_dim_cnt_last & ls_req_queue_ready;

";

print "
//calculate A LS read address 
wire [",$matrix_start_addr_bit_width-1,":0] d1_instr_a_ls_addr = d1_instr_a_ls_desc_bundle[13:0];
wire [",$lbo_bit_width-1,":0] d1_instr_a_lbo = d1_instr_a_ls_desc_bundle[27:14];
wire [",$sbo_bit_width-1,":0] d1_instr_a_sbo = d1_instr_a_ls_desc_bundle[41:28];
wire [",$swizzle_mode_bit_width-1,":0] d1_instr_a_sw = d1_instr_a_ls_desc_bundle[44:42];

wire [4:0] d1_m_dim_cnt_adj = ((!d1_instr_ls_a_trans_en) | (d1_instr_a_sw == 3'd0)) ? d1_m_dim_cnt ://no trans | no swizzle
                               (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd6)) ? (d1_m_dim_cnt>>1) ://32B swizzle will jump 2 normalized matrix
                               (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd4)) ? (d1_m_dim_cnt>>2) ://64B swizzle will jump 4 normalized matrix
                               (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd2)) ? (d1_m_dim_cnt>>3) ://128B swizzle will jump 8 normalized matrix
                               (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd1)) ? (d1_m_dim_cnt>>2) : d1_m_dim_cnt;//128B 32atomic will jump 4 normalized matrix

wire [4:0] d1_swizzle_group_m_dim_cnt = (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd6)) ? d1_m_dim_cnt[0] ://32B swizzle will jump 2 normalized matrix
                                        (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd4)) ? d1_m_dim_cnt[1:0] ://64B swizzle will jump 4 normalized matrix
                                        (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd2)) ? d1_m_dim_cnt[2:0] ://128B swizzle will jump 8 normalized matrix
                                        (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd1)) ? d1_m_dim_cnt[1:0] : 4'd0;//128B 32atomic will jump 4 normalized matrix

//offset 16B align
wire [",$lbo_bit_width-1,":0] d1_k_dim_offset = ((!d1_instr_ls_a_trans_en) & (d1_instr_a_sw == 3'd0)) ? d1_instr_a_lbo ://K-major and no-swizzle, k-dim is lbo
                              ((!d1_instr_ls_a_trans_en) & (d1_instr_a_sw != 3'd0)) ? 14'd1 ://K-major and swizzle_enable, fixed 16B
                              (d1_instr_ls_a_trans_en & (d1_instr_a_sw == 3'd0)) ? d1_instr_a_lbo :
                              (d1_instr_ls_a_trans_en & (d1_instr_a_sw != 3'd0)) ? d1_instr_a_sbo : d1_instr_a_lbo;

wire [",$sbo_bit_width-1,":0] d1_m_dim_offset = ((!d1_instr_ls_a_trans_en) | (d1_instr_a_sw == 3'd0)) ? d1_instr_a_sbo ://K-major or no-swizzle, n-dim is sbo
                              (d1_instr_ls_a_trans_en & (d1_instr_a_sw != 3'd0)) ? d1_instr_a_lbo : d1_instr_a_sbo;//N-major and swizzle_enable, n-dim is lbo

wire [1:0] d1_swizzle_group_m_dim_offset = (d1_instr_ls_a_trans_en & (d1_instr_a_sw != 3'd0)) ? ((d1_instr_a_sw == 3'd1) ? 2'd2 : 2'd1) : 2'd0;
wire [",$ls_vaddr_bit_width-1,":0] d1_a_read_ls_base_address = d1_instr_a_ls_addr + (d1_k_dim_cnt * d1_k_dim_offset) + (d1_m_dim_cnt_adj * d1_m_dim_offset) + (d1_swizzle_group_m_dim_cnt * d1_swizzle_group_m_dim_offset);
";

print "
wire d1_a_rd_req_valid = ls_read_state & ls_req_queue_ready;
wire d1_a_rd_req_last = ls_read_last_flag;
wire [",$ls_vaddr_bit_width-1,":0] d1_a_rd_req_addr = d1_a_read_ls_base_address;
wire [1:0] d1_a_data_type = d1_instr_ls_32bit ? 2'd0 : d1_instr_ls_16bit ? 2'd1 : d1_instr_ls_8bit_adj ? 2'd2 : 2'd3;//32b/16b/8b/4b
wire d1_a_rd_req_trans_en = d1_instr_ls_a_trans_en;
wire d1_a_rd_req_trans_index = (d1_instr_ls_a_trans_en & d1_instr_ls_8bit_adj) ? d1_k_dim_cnt[0] : 1'b0;//transpose index, only 8 bit trans will need 2 req back to back issue
wire [",$swizzle_mode_bit_width-1,":0] d1_a_rd_req_swizzle_mode = d1_instr_a_sw;
wire [1:0] d1_a_rd_req_wr_row_id = (d1_instr_ls_8bit_adj & d1_instr_ls_a_trans_en) ? ({(d1_m_dim_cnt[0] & (!d1_instr_ls_is_half)),d1_k_dim_cnt[0]} + (d1_instr_ls_d_lane_id_is_16<<1)) : (d1_m_dim_round_start[1:0] + (d1_instr_ls_d_lane_id_is_16<<1)) ;//8bit trans half m=0123 all represents half lane, so do not need consider m dim
//0->0, 1->8, 2->16, 3->24, when d only 16lane, row id = 0/1 or 2/3
wire d1_a_rd_req_wr_col_id = (d1_instr_ls_8bit_adj & d1_instr_ls_a_trans_en) ? d1_k_dim_cnt[1] : d1_k_dim_cnt[0] ;//0->0, 1->k/2
wire d1_a_rd_req_is_half = d1_instr_ls_is_half;
wire [3:0] d1_a_rd_req_qppu_mask = d1_instr_ls_4x1 ? (d1_k_dim_last_cnt == 2'd0) ? 4'b0001 : 
                                                     (d1_k_dim_last_cnt == 2'd1) ? 4'b0010 :
                                                     (d1_k_dim_last_cnt == 2'd2) ? 4'b0100 : 4'b1000 :
                                   d1_instr_ls_2x2 ? (d1_k_dim_last_cnt[0]) ? 4'b1010 : 4'b0101 : 4'b1111;//qppu0/2 or qppu1/3
                                                     
wire [4:0] a_ls_read_credit_cnt;
wire a_rd_ls_check_pass = (umma_a_rd_req_trans_en & (!umma_a_rd_req_trans_index)) ? ((a_ls_read_credit_cnt <= 5'd26) & (total_read_credit_cnt <= 6'd30)) : 
                                                                                    ((a_ls_read_credit_cnt <= 5'd27) & (total_read_credit_cnt <= 6'd31));//check cb mfifo credit cnt
wire d1_a_rd_req_fifo_full;
wire d1_a_rd_req_fifo_empty;
wire d1_a_rd_req_fifo_push = d1_a_rd_req_valid & (!d1_a_rd_req_fifo_full);
wire d1_a_rd_req_fifo_valid = a_rd_ls_check_pass & (~d1_a_rd_req_fifo_empty);
assign ls_req_queue_ready = ~d1_a_rd_req_fifo_full;


`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$group_id_bit_width+2+$src_a_ls_req_bundle_bit_width-1:0] d1_a_rd_req_input_info = {d1_instr_ls_PC_plus_one,
               d1_instr_ls_group_id,
               d1_instr_ls_ppu_id,
               d1_instr_ls_simple_age,
               d1_instr_ls_vbase,
`else
wire [$src_a_ls_req_bundle_bit_width-1:0] d1_a_rd_req_input_info = {d1_instr_ls_vbase,
`endif
               d1_instr_ls_wg_cnt,
               d1_instr_ls_a_set_id,
               d1_instr_ls_age,
               d1_a_rd_req_is_half,
               d1_a_rd_req_qppu_mask,
               d1_a_rd_req_wr_col_id,
               d1_a_rd_req_wr_row_id,
               d1_instr_ls_entry_id,
               d1_a_rd_req_last,
               d1_a_rd_req_addr,
               d1_a_data_type,
               d1_a_rd_req_trans_en,
               d1_a_rd_req_trans_index,
               d1_a_rd_req_swizzle_mode,
               d1_a_rd_req_decompress};

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$group_id_bit_width+2+$src_a_ls_req_bundle_bit_width-1:0] d1_a_rd_req_output_info;//$pc_width+$group_id_bit_width+2+78bit
AQ_fifo_flopped #(.DWIDTH($pc_width+1+$group_id_bit_width+2+$src_a_ls_req_bundle_bit_width),.DEPTH(16))
`else
wire [$src_a_ls_req_bundle_bit_width-1:0] d1_a_rd_req_output_info;//78bit
AQ_fifo_flopped #(.DWIDTH($src_a_ls_req_bundle_bit_width),.DEPTH(16))
`endif
d1_a_rd_req_fifo (.clk(clk),.reset_(reset_),
            .push    (d1_a_rd_req_fifo_push),
            .inData  (d1_a_rd_req_input_info),
            .pop     (umma_a_rd_req_fifo_pop),
            .outData (d1_a_rd_req_output_info),
            .full    (d1_a_rd_req_fifo_full),
            .empty   (d1_a_rd_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire [4:0] a_ls_read_credit_cnt_nxt = a_ls_read_credit_cnt + umma_a_rd_req_fifo_pop - cbdata2ppu_a_data_buffer_credit_dec;
wire a_ls_read_credit_cnt_reg_en = umma_a_rd_req_fifo_pop | (|cbdata2ppu_a_data_buffer_credit_dec);
gc_dren_reg #(5, {5'd0})
a_ls_read_credit_cnt_reg(
    .out (a_ls_read_credit_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (a_ls_read_credit_cnt_reg_en), 
    .in  (a_ls_read_credit_cnt_nxt)
);

`ifdef ASSERT_ON
a_ls_cb_ram_credit_cnt_overflow_check : assert property (@(posedge clk) (a_ls_read_credit_cnt == 5'd28) |-> (~umma_a_rd_req_fifo_pop));
a_ls_cb_ram_credit_cnt_underflow_check : assert property (@(posedge clk) (a_ls_read_credit_cnt == 5'd0) |-> (~(|cbdata2ppu_a_data_buffer_credit_dec)));
`endif
";

print "
assign umma_rd_ls_a_req_valid = d1_a_rd_req_fifo_valid;
assign umma_rd_ls_a_req_bundle = d1_a_rd_req_output_info;
";


print "
//read mb stm
wire mb_read_start_flag = d1_mb_valid_rise_edge;
wire mb_req_queue_ready;

wire [1:0] mb_state;
reg  [1:0] mb_state_nxt;

wire mb_idle_state = mb_state == MB_IDLE;
wire mb_read_state = mb_state == MB_READ;
wire mb_wait_state = mb_state == MB_WAIT;
wire mb_done_state = mb_state == MB_DONE;

assign umma_a_read_mb_stm_idle = mb_idle_state;
assign umma_a_read_mb_src_done = mb_done_state;

wire mb_state_en = mb_read_start_flag | mb_read_state | mb_wait_state | mb_done_state;

gc_dren_reg #(2, {2'd0})
mb_state_reg(
    .out (mb_state), 
    .clk (clk), .reset_(reset_),
    .en  (mb_state_en), 
    .in  (mb_state_nxt)
);

wire d1_mb_read_check_pass = (umma_instr_mb_a_set_0_available & (!d1_instr_mb_a_set_id) & (umma_instr_mb_a_set_0_entry_id == d1_instr_mb_entry_id)) | 
                             (umma_instr_mb_a_set_1_available & d1_instr_mb_a_set_id & (umma_instr_mb_a_set_1_entry_id == d1_instr_mb_entry_id));

always@(*) begin
    mb_state_nxt = mb_state;
    case(mb_state) 
        MB_IDLE: 
            mb_state_nxt = mb_read_start_flag ? (d1_instr_mb_a_reuse_hit ? MB_DONE : ((d1_mb_read_check_pass & mb_req_queue_ready) ? MB_READ : MB_WAIT)) : MB_IDLE;
        MB_READ: 
            mb_state_nxt = MB_DONE;
        MB_WAIT: 
            mb_state_nxt = d1_instr_mb_a_reuse_hit ? MB_DONE : ((d1_mb_read_check_pass & mb_req_queue_ready) ? MB_READ : MB_WAIT);
        MB_DONE: 
            mb_state_nxt = MB_IDLE;
        default: 
            mb_state_nxt = MB_IDLE;
    endcase
end
";


print "
wire ppu2qppu_rd_a_mb_valid = mb_read_state & mb_req_queue_ready;
ppu2qppu_req_umma_a_t ppu2qppu_rd_a_mb_info;
assign ppu2qppu_rd_a_mb_info.age = d1_instr_mb_age;
assign ppu2qppu_rd_a_mb_info.entry_id = d1_instr_mb_entry_id;
assign ppu2qppu_rd_a_mb_info.is_half = d1_instr_mb_is_half;
assign ppu2qppu_rd_a_mb_info.set_id = d1_instr_mb_a_set_id;
assign ppu2qppu_rd_a_mb_info.mb_address = d1_instr_a_mb_addr;
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_rd_a_mb_info.PC_plus_one = d1_instr_mb_PC_plus_one;
assign ppu2qppu_rd_a_mb_info.ppu_id = d1_instr_mb_ppu_id;
assign ppu2qppu_rd_a_mb_info.qppu_id = d1_instr_mb_qppu_id;
assign ppu2qppu_rd_a_mb_info.sg_num = d1_instr_mb_sg_num;
`endif
";

foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_rd_a_mb_local_ready;
wire ppu2qppu_${qppu}_rd_a_mb_credit_fifo_idle;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2qppu_${qppu}_req_umma_a_PC_plus_one_temp = d1_instr_mb_PC_plus_one;
`endif

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2qppu_${qppu}_rd_a_mb_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_req_umma_a_valid),
    .ready_local          (ppu2qppu_${qppu}_rd_a_mb_local_ready),
    //input
    .remote_taken         (ppu2qppu_${qppu}_req_umma_a_taken),
    .local_valid          (ppu2qppu_rd_a_mb_valid), 
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_a_t)+$pc_width),
    `else
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_a_t)),
    `endif
    .NUM_CREDITS  (5))
ppu2qppu_${qppu}_rd_a_mb_credit_fifo(
    `ifdef VIVANTE_DV_DEBUG
    .remote_data          ({ppu2qppu_${qppu}_req_umma_a_PC_plus_one,ppu2qppu_${qppu}_req_umma_a_pkt}),
    .local_data           ({ppu2qppu_${qppu}_req_umma_a_PC_plus_one_temp,ppu2qppu_rd_a_mb_info}),
    `else
    .remote_data          (ppu2qppu_${qppu}_req_umma_a_pkt),
    .local_data           (ppu2qppu_rd_a_mb_info),
    `endif
  /*AUTOINST*/);
";
}

print "
assign mb_req_queue_ready = ppu2qppu_0_rd_a_mb_local_ready & ppu2qppu_1_rd_a_mb_local_ready & ppu2qppu_2_rd_a_mb_local_ready & ppu2qppu_3_rd_a_mb_local_ready ;
";

print "
//reuse check
assign umma_a_ls_info_valid = umma_a_read_ls_src_done;
assign umma_a_ls_set_id = d1_instr_ls_a_set_id;
assign umma_a_ls_entry_id = d1_instr_ls_entry_id;
assign umma_a_ls_reuse_hit = d1_instr_ls_a_reuse_hit;

assign umma_a_mb_info_valid = umma_a_read_mb_src_done;
assign umma_a_mb_set_id = d1_instr_mb_a_set_id;
assign umma_a_mb_entry_id = d1_instr_mb_entry_id;
assign umma_a_mb_reuse_hit = d1_instr_mb_a_reuse_hit;

assign umma_a_ls_reuse_ready = umma_a_read_ls_src_done & d1_instr_ls_a_reuse_hit;
assign umma_a_ls_reuse_ready_entry_id = d1_instr_ls_entry_id;

assign umma_a_mb_reuse_ready = umma_a_read_mb_src_done & d1_instr_mb_a_reuse_hit;
assign umma_a_mb_reuse_ready_entry_id = d1_instr_mb_entry_id;

assign a_read_ctrl_idle = ppu2qppu_0_rd_a_mb_credit_fifo_idle & 
                          ppu2qppu_1_rd_a_mb_credit_fifo_idle &
                          ppu2qppu_2_rd_a_mb_credit_fifo_idle &
                          ppu2qppu_3_rd_a_mb_credit_fifo_idle & 
                          mb_idle_state &
                          d1_a_rd_req_fifo_empty & 
                          ls_idle_state;

assign a_ls_req_queue_ready = ls_req_queue_ready;
assign a_mb_req_queue_ready = mb_req_queue_ready;
assign a_ls_state = ls_state;
assign a_mb_state = mb_state;
assign a_ls_reuse_hit = d1_instr_ls_a_reuse_hit;
assign a_mb_reuse_hit = d1_instr_mb_a_reuse_hit;
assign a_ls_read_credit_cnt_is_zero = a_ls_read_credit_cnt==5'd0;

";

print "
`ifdef ASSERT_ON
a_read_mb_check_pass_0: assert property (@(posedge clk) (umma_instr_mb_a_set_0_available & (!d1_instr_mb_a_set_id) & (umma_instr_mb_a_set_0_entry_id == d1_instr_mb_entry_id)) |-> (d1_mb_read_check_pass));
a_read_mb_check_pass_1: assert property (@(posedge clk) (umma_instr_mb_a_set_1_available & d1_instr_mb_a_set_id & (umma_instr_mb_a_set_1_entry_id == d1_instr_mb_entry_id)) |-> (d1_mb_read_check_pass));

a_read_mb_fsm_idle : cover property (@(posedge clk) mb_idle_state);
a_read_mb_fsm_done : cover property (@(posedge clk) mb_done_state);
a_read_mb_fsm_read : cover property (@(posedge clk) mb_read_state);
a_read_mb_fsm_wait : cover property (@(posedge clk) mb_wait_state);

a_read_mb_fsm_idle_to_read : cover property (@(posedge clk) mb_idle_state |=> mb_read_state);
a_read_mb_fsm_idle_to_wait : cover property (@(posedge clk) mb_idle_state |=> mb_wait_state);
a_read_mb_fsm_idle_to_done : cover property (@(posedge clk) mb_idle_state |=> mb_done_state);
a_read_mb_fsm_idle_to_idle : cover property (@(posedge clk) mb_idle_state |=> mb_idle_state);
a_read_mb_fsm_read_to_done : cover property (@(posedge clk) mb_read_state |=> mb_done_state);
a_read_mb_fsm_wait_to_done : cover property (@(posedge clk) mb_wait_state |=> mb_done_state);
a_read_mb_fsm_wait_to_wait : cover property (@(posedge clk) mb_wait_state |=> mb_wait_state);
a_read_mb_fsm_done_to_idle : cover property (@(posedge clk) mb_done_state |=> mb_idle_state);

a_read_mb_valid: assert property (@(posedge clk) (ppu2qppu_rd_a_mb_valid == 1'b1) |=> (ppu2qppu_rd_a_mb_valid == 1'b0));

a_read_ls_s_1x4_f_no_trans_m_32: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_1X4_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd1) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##7
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_s_4x1_h_no_trans_m_64: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_4X1_H) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd2) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state)); 

a_read_ls_s_4x1_f_no_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_4X1_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd4) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##31
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state)); 

a_read_ls_s_2x2_f_no_trans_m_64: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_2X2_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd2) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_4x1_h_no_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_4X1_H) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd4) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_4x1_f_no_trans_m_256: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_4X1_F) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd8) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##31
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_2x2_f_no_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_2X2_F) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd4) & (!d1_instr_ls_a_trans_en) 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

//8bit trans
a_read_ls_s_1x4_f_trans_m_32: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_1X4_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd1) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                             & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                             (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##7
                                                             (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                             (ls_idle_state));

a_read_ls_s_4x1_h_trans_m_64: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_4X1_H) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd2) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                             & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                             (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                             (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                             (ls_idle_state));

a_read_ls_s_4x1_f_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_4X1_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd4) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##31
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state)); 

a_read_ls_s_2x2_f_trans_m_64: cover property (@(posedge clk) ((d1_instr_ls_d_mode == S_2X2_F) & (!d1_instr_ls_wg_cnt) & (d1_instr_ls_m_size == 4'd2) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_4x1_h_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_4X1_H) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd4) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_4x1_f_trans_m_256: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_4X1_F) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd8) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj 
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##31
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

a_read_ls_d_2x2_f_trans_m_128: cover property (@(posedge clk) ((d1_instr_ls_d_mode == D_2X2_F) & d1_instr_ls_wg_cnt & (d1_instr_ls_m_size == 4'd4) & (d1_instr_ls_a_trans_en) & d1_instr_ls_8bit_adj
                                                                & ls_idle_state & ls_read_start_flag & ls_req_queue_ready) ##1 
                                                                (ls_read_state & (!ls_read_last_flag) & ls_req_queue_ready) ##15
                                                                (ls_read_state & ls_read_last_flag & ls_req_queue_ready) ##1
                                                                (ls_idle_state));

`endif
";


print "
endmodule
";

print Standard_Footer();

