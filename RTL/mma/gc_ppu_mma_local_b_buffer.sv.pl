use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use ppu_top_settings;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_local_b_buffer";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";


print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
uop_read_b_buffer_PC_plus_one,
ppu2peer_remote_PC_plus_one,
ppu2qppu_0_b_req_local_PC_plus_one,
ppu2qppu_1_b_req_local_PC_plus_one,
ppu2qppu_2_b_req_local_PC_plus_one,
ppu2qppu_3_b_req_local_PC_plus_one,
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
localparam S_1X4_F = 3'h0;
localparam S_2X2_F = 3'h1;
localparam S_4X1_H = 3'h2;
localparam S_4X1_F = 3'h3;
localparam D_2X2_F = 3'h4;
localparam D_4X1_H = 3'h5;
localparam D_4X1_F = 3'h6;
";

print "
input                               clk;
input                               reset_;
input                               testMode;
input                               ECCEN;
input                               ppu_id;
input [15:0]                        GC_CONTROL;
input [31:0]                        mcReg_registerTimingControl;
input                               pmReg_DisableModuleClockGating_center_buffer;
";

print "
input l1lstx2ppu_b_req_data_valid;
input l1lstx2ppu_b_req_data_t l1lstx2ppu_b_req_data_pkt;

//local b data wr b buffer address
input                              umma_b_buffer_wr_addr_fifo_push;
input [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_normal_wr_addr;
input [1:0]                        umma_b_buffer_normal_wr_quadrant_id;
input [",$local_b_buffer_addr_bit_width-1,":0]                        umma_b_buffer_shift_wr_addr;
input [1:0]                        umma_b_buffer_shift_wr_quadrant_id;
input                              umma_b_buffer_is_shift;
input                              umma_b_buffer_is_normal;
input [",$b_buf_sel_bit_width-1,":0]                         umma_b_buffer_p_buf_sel;

//uop read B buffer
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q0_paddr_0;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q1_paddr_0;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q2_paddr_0;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q3_paddr_0;

input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q0_paddr_1;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q1_paddr_1;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q2_paddr_1;
input [",$local_b_buffer_addr_bit_width-1,":0]                        uop_read_b_buffer_q3_paddr_1;

input                              uop_read_b_buffer_valid;
input                              uop_read_b_buffer_last;//one uop read last b
input [",$d_mode_bit_width-1,":0]                        uop_read_b_buffer_d_mode;
input                              uop_read_b_buffer_is_dummy;
input [3:0]                        uop_read_b_buffer_qppu_mask;
input [2:0]                        uop_read_b_buffer_mask_shift_bit;
`ifdef VIVANTE_DV_DEBUG
input [",$pc_width-1,":0]                        uop_read_b_buffer_PC_plus_one;
`endif

//local b buffer data ack
output                             umma_b_data_normal_ack_valid;
output [",$local_b_buffer_addr_bit_width-1,":0]                       umma_b_data_normal_ack_paddr;
output [",$entry_id_bit_width-1,":0]                       umma_b_data_normal_ack_entry_id;
output                             umma_b_data_shift_ack_valid;
output [",$local_b_buffer_addr_bit_width-1,":0]                       umma_b_data_shift_ack_paddr;
output [",$entry_id_bit_width-1,":0]                       umma_b_data_shift_ack_entry_id;

output                             l1lstx_data_valid;
output [",$entry_id_bit_width-1,":0]                       l1lstx_data_entry_id;
output                             l1lstx_data_last;
output [",$b_buf_sel_bit_width-1,":0]                       l1lstx_data_p_buf_sel;

//ppu2peer remote b data
output                             ppu2peer_remote_b_data_valid;
output [",$ls_data_bit_width-1,":0]                    ppu2peer_remote_b_data;
`ifdef VIVANTE_DV_DEBUG
output [",$pc_width-1,":0]                    ppu2peer_remote_PC_plus_one;
`endif

//b data to qppu
output                             ppu2qppu_0_b_req_local_data_valid;
output                             ppu2qppu_0_b_req_local_data_last;
output [",$ls_data_bit_width-1,":0]                    ppu2qppu_0_b_req_local_data;

output                             ppu2qppu_1_b_req_local_data_valid;
output                             ppu2qppu_1_b_req_local_data_last;
output [",$ls_data_bit_width-1,":0]                    ppu2qppu_1_b_req_local_data;

output                             ppu2qppu_2_b_req_local_data_valid;
output                             ppu2qppu_2_b_req_local_data_last;
output [",$ls_data_bit_width-1,":0]                    ppu2qppu_2_b_req_local_data;

output                             ppu2qppu_3_b_req_local_data_valid;
output                             ppu2qppu_3_b_req_local_data_last;
output [",$ls_data_bit_width-1,":0]                    ppu2qppu_3_b_req_local_data;

`ifdef VIVANTE_DV_DEBUG
output [",$pc_width-1,":0]                    ppu2qppu_0_b_req_local_PC_plus_one;
output [",$pc_width-1,":0]                    ppu2qppu_1_b_req_local_PC_plus_one;
output [",$pc_width-1,":0]                    ppu2qppu_2_b_req_local_PC_plus_one;
output [",$pc_width-1,":0]                    ppu2qppu_3_b_req_local_PC_plus_one;
`endif

output                             local_b_buffer_idle;

//debug register
output                             l1lstx2ppu_b_req_data_local_ready;
output                             umma_normal_wr_addr_fifo_full;
output                             umma_normal_wr_addr_fifo_empty;
output                             umma_shift_wr_addr_fifo_full;
output                             umma_shift_wr_addr_fifo_empty;
";

foreach my $quadrant (0..3) {
foreach my $bank (0..7) {
print "
output                             E1_",$bank+8*$quadrant,";
output                             E2_",$bank+8*$quadrant,";
";
}
}

print "
wire clk_gated;
wire wakeup = l1lstx2ppu_b_req_data_valid | umma_b_buffer_wr_addr_fifo_push | uop_read_b_buffer_valid;
wire submodule_active_n = (!local_b_buffer_idle);
gc_clock_gating_fastwakeup u_instr_local_b_buffer_clk_gating(
   // Outputs
   .clk_gated (clk_gated),
   // Inputs
   .clk (clk), 
   .reset_ (reset_), 
   .testMode (testMode), 
   .wakeup (wakeup), 
   .submodule_active_n (submodule_active_n),
   .pmReg_DisableModuleClockGatingThisModule (pmReg_DisableModuleClockGating_center_buffer)
   );
";

print "
/*AUTOWIRE*/
wire                               d2_local_b_data_valid;
wire [",$ls_data_bit_width-1,":0]                      d2_transposed_b_data;
wire [",$entry_id_bit_width-1,":0]                         d2_local_b_data_entry_id;
wire                               d2_local_b_data_is_normal;
wire                               d2_local_b_data_is_shift;
wire                               d2_local_b_data_last;
";

print "
wire umma_normal_wr_addr_fifo_full,umma_shift_wr_addr_fifo_full;
wire umma_normal_wr_addr_fifo_empty,umma_shift_wr_addr_fifo_empty;
wire l1lstx2ppu_b_req_data_local_ready = (~umma_normal_wr_addr_fifo_full) & (~umma_shift_wr_addr_fifo_full);

wire d0_local_b_data_valid = l1lstx2ppu_b_req_data_valid & l1lstx2ppu_b_req_data_local_ready;
wire [",$ls_data_bit_width-1,":0] d0_local_b_data = l1lstx2ppu_b_req_data_pkt.data;
wire [1:0]    d0_local_b_data_data_type = l1lstx2ppu_b_req_data_pkt.data_type;
wire          d0_local_b_data_trans_en = l1lstx2ppu_b_req_data_pkt.trans_en;
wire          d0_local_b_data_trans_index = l1lstx2ppu_b_req_data_pkt.trans_index;
wire [",$swizzle_mode_bit_width-1,":0]    d0_local_b_data_swizzle_mode = l1lstx2ppu_b_req_data_pkt.swizzle_mode;
wire [",$entry_id_bit_width-1,":0]    d0_local_b_data_entry_id = l1lstx2ppu_b_req_data_pkt.entry_id;
wire          d0_local_b_data_is_normal = l1lstx2ppu_b_req_data_pkt.is_normal;
wire          d0_local_b_data_is_shift = l1lstx2ppu_b_req_data_pkt.is_shift;
wire          d0_local_b_data_last = l1lstx2ppu_b_req_data_pkt.last;
";

print "
//transposed
/*gc_ppu_mma_b_data_trans AUTO_TEMPLATE(
    .d2_local_b_data (d2_transposed_b_data),
    .clk (clk_gated),
);*/
gc_ppu_mma_b_data_trans u_b_data_trans(/*AUTOINST*/
);
";


print "
//b wr buffer addr
wire umma_normal_wr_addr_fifo_push = umma_b_buffer_wr_addr_fifo_push & umma_b_buffer_is_normal;
wire [",$local_b_buffer_addr_bit_width-1,":0] b_normal_wr_buffer_addr;
wire [",$b_buf_sel_bit_width-1,":0] b_normal_p_buf_sel;
wire umma_normal_wr_addr_fifo_pop = d2_local_b_data_valid & d2_local_b_data_is_normal;

AQ_fifo_flopped #(.DWIDTH($local_b_buffer_addr_bit_width+$b_buf_sel_bit_width),.DEPTH(128))
umma_normal_wr_addr_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_normal_wr_addr_fifo_push),
            .inData  ({umma_b_buffer_normal_wr_addr,umma_b_buffer_p_buf_sel}),
            .pop     (umma_normal_wr_addr_fifo_pop),
            .outData ({b_normal_wr_buffer_addr,b_normal_p_buf_sel}),
            .full    (umma_normal_wr_addr_fifo_full),
            .empty   (umma_normal_wr_addr_fifo_empty),
            .halfFull(),
            .idle    ());


wire umma_shift_wr_addr_fifo_push = umma_b_buffer_wr_addr_fifo_push & umma_b_buffer_is_shift;
wire [",$local_b_buffer_addr_bit_width-1,":0] b_shift_wr_buffer_addr;
wire [1:0] b_shift_wr_quadrant_id;
wire [",$b_buf_sel_bit_width-1,":0] b_shift_p_buf_sel;
wire umma_shift_wr_addr_fifo_pop = d2_local_b_data_valid & d2_local_b_data_is_shift;

AQ_fifo_flopped #(.DWIDTH($local_b_buffer_addr_bit_width+$b_buf_sel_bit_width),.DEPTH(128))
umma_shift_wr_addr_fifo (.clk(clk_gated),.reset_(reset_),
            .push    (umma_shift_wr_addr_fifo_push),
            .inData  ({umma_b_buffer_shift_wr_addr,umma_b_buffer_p_buf_sel}),
            .pop     (umma_shift_wr_addr_fifo_pop),
            .outData ({b_shift_wr_buffer_addr,b_shift_p_buf_sel}),
            .full    (umma_shift_wr_addr_fifo_full),
            .empty   (umma_shift_wr_addr_fifo_empty),
            .halfFull(),
            .idle    ());

assign l1lstx_data_valid = d2_local_b_data_valid;
assign l1lstx_data_last = d2_local_b_data_last;
assign l1lstx_data_entry_id = d2_local_b_data_entry_id;
assign l1lstx_data_p_buf_sel = ({${b_buf_sel_bit_width}{umma_normal_wr_addr_fifo_pop}} & b_normal_p_buf_sel) |
                               ({${b_buf_sel_bit_width}{umma_shift_wr_addr_fifo_pop}} & b_shift_p_buf_sel);
";

print "
assign umma_b_data_normal_ack_valid = umma_normal_wr_addr_fifo_pop;
assign umma_b_data_shift_ack_valid = umma_shift_wr_addr_fifo_pop;

assign umma_b_data_normal_ack_paddr = b_normal_wr_buffer_addr;
assign umma_b_data_shift_ack_paddr = b_shift_wr_buffer_addr;

assign umma_b_data_normal_ack_entry_id = d2_local_b_data_entry_id;
assign umma_b_data_shift_ack_entry_id = d2_local_b_data_entry_id;
";


print "
//ram flop in";
foreach my $vbank (0..3) {
foreach my $set (0..7) {
print "
wire local_b_buffer_vbank${vbank}_set${set}_wr_en;
wire [4:0] local_b_buffer_vbank${vbank}_set${set}_wr_addr;
wire [127:0] local_b_buffer_vbank${vbank}_set${set}_wr_data;

wire local_b_buffer_vbank${vbank}_set${set}_wr_en_temp = (umma_normal_wr_addr_fifo_pop & (b_normal_wr_buffer_addr[6:5] == 2'd${vbank})) | 
                                                       (umma_shift_wr_addr_fifo_pop & (b_shift_wr_buffer_addr[6:5] == 2'd${vbank})) ;
wire [4:0] local_b_buffer_vbank${vbank}_set${set}_wr_addr_temp = ({5{d2_local_b_data_is_normal & (b_normal_wr_buffer_addr[6:5] == 2'd${vbank})}} & (b_normal_wr_buffer_addr[4:0]))|
                                                            ({5{d2_local_b_data_is_shift & (b_shift_wr_buffer_addr[6:5] == 2'd${vbank})}} & (b_shift_wr_buffer_addr[4:0]));
wire [127:0] local_b_buffer_vbank${vbank}_set${set}_wr_data_temp = d2_transposed_b_data[",${set}+1,"*128-1:${set}*128];

gc_dren_reg #(1, {1'b0}) local_b_buffer_vbank${vbank}_set${set}_wr_en_reg(
  .clk(clk_gated), 
  .reset_(reset_),
  .en(|{local_b_buffer_vbank${vbank}_set${set}_wr_en_temp,local_b_buffer_vbank${vbank}_set${set}_wr_en}),
  .in (local_b_buffer_vbank${vbank}_set${set}_wr_en_temp),
  .out(local_b_buffer_vbank${vbank}_set${set}_wr_en)
);

gc_den_reg #(5) local_b_buffer_vbank${vbank}_set${set}_wr_addr_reg(
  .clk(clk_gated), 
  .reset_(reset_),
  .en(local_b_buffer_vbank${vbank}_set${set}_wr_en_temp),
  .in (local_b_buffer_vbank${vbank}_set${set}_wr_addr_temp),
  .out(local_b_buffer_vbank${vbank}_set${set}_wr_addr)
);

gc_den_reg #(128) local_b_buffer_vbank${vbank}_set${set}_wr_data_reg(
  .clk(clk_gated), 
  .reset_(reset_),
  .en(local_b_buffer_vbank${vbank}_set${set}_wr_en_temp),
  .in (local_b_buffer_vbank${vbank}_set${set}_wr_data_temp),
  .out(local_b_buffer_vbank${vbank}_set${set}_wr_data)
);
";
}
}

print "
wire [15:0] uop_read_b_buffer_mask = (16'h00ff << uop_read_b_buffer_mask_shift_bit);
wire [7:0] uop_read_b_buffer_mask_0 = (uop_read_b_buffer_mask_shift_bit == 3'd0) ? 8'hff : uop_read_b_buffer_mask[7:0];
wire [7:0] uop_read_b_buffer_mask_1 = (uop_read_b_buffer_mask_shift_bit == 3'd0) ? 8'h00 : uop_read_b_buffer_mask[15:8];

wire d1_uop_read_b_buffer_valid;
wire d2_uop_read_b_buffer_valid;
wire d3_uop_read_b_buffer_valid;
gc_dren_reg #(3, {3'b0}) dx_uop_info_valid_reg(.clk(clk_gated), .reset_(reset_),
  .en(|{uop_read_b_buffer_valid,d1_uop_read_b_buffer_valid,d2_uop_read_b_buffer_valid,d3_uop_read_b_buffer_valid}),
  .in ({uop_read_b_buffer_valid,d1_uop_read_b_buffer_valid,d2_uop_read_b_buffer_valid}),
  .out({d1_uop_read_b_buffer_valid,d2_uop_read_b_buffer_valid,d3_uop_read_b_buffer_valid})
);

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+1+4+$d_mode_bit_width+1+3,"-1:0] d0_uop_read_b_buffer_info = {uop_read_b_buffer_PC_plus_one,
                                       uop_read_b_buffer_last,
                                       uop_read_b_buffer_qppu_mask,
                                       uop_read_b_buffer_d_mode,
                                       uop_read_b_buffer_mask_shift_bit,
                                       uop_read_b_buffer_is_dummy};

wire [",$pc_width+1+4+$d_mode_bit_width+1+3,"-1:0] d1_uop_read_b_buffer_info;
gc_den_reg #($pc_width+1+4+$d_mode_bit_width+1+3)
`else
wire [",1+4+$d_mode_bit_width+1+3,"-1:0] d0_uop_read_b_buffer_info = {uop_read_b_buffer_last,
                                       uop_read_b_buffer_qppu_mask,
                                       uop_read_b_buffer_d_mode,
                                       uop_read_b_buffer_mask_shift_bit,
                                       uop_read_b_buffer_is_dummy};

wire [",1+4+$d_mode_bit_width+1+3,"-1:0] d1_uop_read_b_buffer_info;
gc_den_reg #(1+4+$d_mode_bit_width+1+3)
`endif
d1_uop_info_data_reg(
    .out (d1_uop_read_b_buffer_info), 
    .clk (clk_gated), .reset_(reset_),
    .en  (uop_read_b_buffer_valid),
    .in  (d0_uop_read_b_buffer_info)
);

wire d1_uop_read_b_buffer_is_dummy = d1_uop_read_b_buffer_info[0];

wire       d2_uop_read_b_buffer_last;//one uop read last b
wire [",$d_mode_bit_width-1,":0] d2_uop_read_b_buffer_d_mode;
wire [3:0] d2_uop_read_b_buffer_qppu_mask;
wire       d2_uop_read_b_buffer_is_dummy;
wire [2:0] d2_uop_read_b_buffer_mask_shift_bit;

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] d2_uop_read_b_buffer_PC_plus_one;
wire [",$pc_width+1+4+$d_mode_bit_width+1+3,"-1:0] d2_uop_read_b_buffer_info;
assign {d2_uop_read_b_buffer_PC_plus_one,
        d2_uop_read_b_buffer_last,
        d2_uop_read_b_buffer_qppu_mask,
        d2_uop_read_b_buffer_d_mode,
        d2_uop_read_b_buffer_mask_shift_bit,
        d2_uop_read_b_buffer_is_dummy} = d2_uop_read_b_buffer_info;

gc_den_reg #($pc_width+1+4+$d_mode_bit_width+1+3)
`else
wire [",1+4+$d_mode_bit_width+1+3,"-1:0] d2_uop_read_b_buffer_info;
assign {d2_uop_read_b_buffer_last,
        d2_uop_read_b_buffer_qppu_mask,
        d2_uop_read_b_buffer_d_mode,
        d2_uop_read_b_buffer_mask_shift_bit,
        d2_uop_read_b_buffer_is_dummy} = d2_uop_read_b_buffer_info;

gc_den_reg #(1+4+$d_mode_bit_width+1+3)
`endif
d2_uop_info_data_reg(
    .out (d2_uop_read_b_buffer_info), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d1_uop_read_b_buffer_valid),
    .in  (d1_uop_read_b_buffer_info)
);

wire d2_uop_1x4   = (d2_uop_read_b_buffer_d_mode == S_1X4_F);
wire d2_uop_s_4x1 = (d2_uop_read_b_buffer_d_mode == S_4X1_H) | (d2_uop_read_b_buffer_d_mode == S_4X1_F); 
wire d2_uop_d_4x1 = (d2_uop_read_b_buffer_d_mode == D_4X1_F) | (d2_uop_read_b_buffer_d_mode == D_4X1_H);
wire d2_uop_s_2x2 = (d2_uop_read_b_buffer_d_mode == S_2X2_F);
wire d2_uop_d_2x2 = (d2_uop_read_b_buffer_d_mode == D_2X2_F);

wire [",$d_mode_bit_width-1,":0] d3_uop_read_b_buffer_d_mode;
wire d3_uop_read_b_buffer_last;
wire d3_uop_read_b_buffer_is_dummy;
wire [2:0] d3_uop_read_b_buffer_mask_shift_bit;

gc_den_reg #($d_mode_bit_width+1+1+3)
d3_uop_info_data_reg(
    .out ({d3_uop_read_b_buffer_last,
           d3_uop_read_b_buffer_is_dummy,
           d3_uop_read_b_buffer_d_mode,
           d3_uop_read_b_buffer_mask_shift_bit}), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d2_uop_read_b_buffer_valid),
    .in  ({d2_uop_read_b_buffer_last,
           d2_uop_read_b_buffer_is_dummy,
           d2_uop_read_b_buffer_d_mode,
           d2_uop_read_b_buffer_mask_shift_bit})
);

wire d3_uop_d_4x1 = (d3_uop_read_b_buffer_d_mode == D_4X1_F) | (d3_uop_read_b_buffer_d_mode == D_4X1_H);
wire d3_uop_d_2x2 = (d3_uop_read_b_buffer_d_mode == D_2X2_F);
";

print "
//change quadrant rd address to vbank rd address
wire d0_uop_1x4   = (uop_read_b_buffer_d_mode == S_1X4_F);
wire d0_uop_s_4x1 = (uop_read_b_buffer_d_mode == S_4X1_H) | (uop_read_b_buffer_d_mode == S_4X1_F); 
wire d0_uop_d_4x1 = (uop_read_b_buffer_d_mode == D_4X1_F) | (uop_read_b_buffer_d_mode == D_4X1_H);
wire d0_uop_s_2x2 = (uop_read_b_buffer_d_mode == S_2X2_F);
wire d0_uop_d_2x2 = (uop_read_b_buffer_d_mode == D_2X2_F);

wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank0_rd_addr_0 = uop_read_b_buffer_q0_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank0_rd_addr_1 = uop_read_b_buffer_q0_paddr_1;

wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank1_rd_addr_0 = d0_uop_1x4 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank1_rd_addr_1 = d0_uop_1x4 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;

wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank2_rd_addr_0 = d0_uop_1x4 ? uop_read_b_buffer_q2_paddr_0 : d0_uop_s_2x2 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank2_rd_addr_1 = d0_uop_1x4 ? uop_read_b_buffer_q2_paddr_1 : d0_uop_s_2x2 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;

wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank3_rd_addr_0 = d0_uop_1x4 ? uop_read_b_buffer_q3_paddr_0 : d0_uop_s_2x2 ? uop_read_b_buffer_q1_paddr_0 : uop_read_b_buffer_q0_paddr_0;
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank3_rd_addr_1 = d0_uop_1x4 ? uop_read_b_buffer_q3_paddr_1 : d0_uop_s_2x2 ? uop_read_b_buffer_q1_paddr_1 : uop_read_b_buffer_q0_paddr_1;
";

foreach my $vbank (0..3) {
foreach my $set (0..7) {
print "
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank${vbank}_set${set}_rd_addr_sel = ({${local_b_buffer_addr_bit_width}{uop_read_b_buffer_mask_0[${set}]}} & local_b_buffer_vbank${vbank}_rd_addr_0) |
                                                    ({${local_b_buffer_addr_bit_width}{uop_read_b_buffer_mask_1[${set}]}} & local_b_buffer_vbank${vbank}_rd_addr_1) ;
wire [",$local_b_buffer_addr_bit_width-1,":0] local_b_buffer_vbank${vbank}_set${set}_rd_addr_temp = local_b_buffer_vbank${vbank}_set${set}_rd_addr_sel;
wire local_b_buffer_vbank${vbank}_set${set}_rd_en = uop_read_b_buffer_valid & (local_b_buffer_vbank${vbank}_set${set}_rd_addr_temp[6:5]==2'd${vbank}) & (!uop_read_b_buffer_is_dummy);
wire [4:0] local_b_buffer_vbank${vbank}_set${set}_rd_addr = local_b_buffer_vbank${vbank}_set${set}_rd_addr_temp[4:0];
`ifdef VIVANTE_ECC_ENABLE
wire [$ecc_local_data_bit_width-1:0] d1_local_b_buffer_vbank${vbank}_set${set}_rd_data;
wire [$ecc_local_data_bit_width-1:0] d2_local_b_buffer_vbank${vbank}_set${set}_rd_data;
`else
wire [127:0] d1_local_b_buffer_vbank${vbank}_set${set}_rd_data;
wire [127:0] d2_local_b_buffer_vbank${vbank}_set${set}_rd_data;
`endif
wire [127:0] d2_local_b_buffer_vbank${vbank}_set${set}_rd_ecc_data;
";
}
}

foreach my $vbank (0..3) {
foreach my $set (0..7) {
print "
/*gc_32x128_ecc_in_ram_wrapper AUTO_TEMPLATE(
    // Outputs
	.rData0		(d1_local_b_buffer_vbank${vbank}_set${set}_rd_data),
	// Inputs
	.GC_CONTROL		(GC_CONTROL),
	.mcReg_registerTimingControl(mcReg_registerTimingControl),
	.rAddr0		(local_b_buffer_vbank${vbank}_set${set}_rd_addr),
	.rEn0_		(~local_b_buffer_vbank${vbank}_set${set}_rd_en),
	.rclk0		(clk_gated),
	.reset_		(reset_),
	.wAddr0		(local_b_buffer_vbank${vbank}_set${set}_wr_addr),
	.wData0		(local_b_buffer_vbank${vbank}_set${set}_wr_data),
	.wEn0_		(~local_b_buffer_vbank${vbank}_set${set}_wr_en),
	.wclk0		(clk_gated),
);*/
gc_32x128_ecc_in_ram_wrapper u_local_b_buffer_vbank${vbank}_set${set}(
/*AUTOINST*/
   );

wire d1_local_b_buffer_vbank${vbank}_set${set}_rd_en;
wire d2_local_b_buffer_vbank${vbank}_set${set}_rd_en;
gc_dren_reg #(2, {2'b0}) local_b_buffer_vbank${vbank}_set${set}_rd_en_reg(.clk(clk_gated), .reset_(reset_),
  .en (|{local_b_buffer_vbank${vbank}_set${set}_rd_en,d1_local_b_buffer_vbank${vbank}_set${set}_rd_en,d2_local_b_buffer_vbank${vbank}_set${set}_rd_en}),
  .in ({local_b_buffer_vbank${vbank}_set${set}_rd_en,d1_local_b_buffer_vbank${vbank}_set${set}_rd_en}),
  .out({d1_local_b_buffer_vbank${vbank}_set${set}_rd_en,d2_local_b_buffer_vbank${vbank}_set${set}_rd_en})
);

wire d2_local_b_buffer_vbank${vbank}_set${set}_rd_data_valid = d2_local_b_buffer_vbank${vbank}_set${set}_rd_en;

`ifdef VIVANTE_ECC_ENABLE
gc_den_reg #($ecc_local_data_bit_width) d2_local_b_buffer_vbank${vbank}_set${set}_rd_data_reg(.clk(clk_gated), .reset_(reset_),
`else
gc_den_reg #(128) d2_local_b_buffer_vbank${vbank}_set${set}_rd_data_reg(.clk(clk_gated), .reset_(reset_),
`endif
  .en (d1_local_b_buffer_vbank${vbank}_set${set}_rd_en),
  .in (d1_local_b_buffer_vbank${vbank}_set${set}_rd_data),
  .out(d2_local_b_buffer_vbank${vbank}_set${set}_rd_data)
);

`ifdef VIVANTE_ECC_ENABLE
gc_ram_ecc_128_out ecc_local_vbank${vbank}_set${set}(
    .ECCEN (ECCEN), 
    .E1 (E1_",$set+8*$vbank,"), 
    .E2 (E2_",$set+8*$vbank,"), 
    .clk (clk_gated), 
    .reset_ (reset_), 
    .rEn0_pre_ (~d2_local_b_buffer_vbank${vbank}_set${set}_rd_en), 
    .rData0_ram (d2_local_b_buffer_vbank${vbank}_set${set}_rd_data), 
    .rData0 (d2_local_b_buffer_vbank${vbank}_set${set}_rd_ecc_data)
);
`else
assign d2_local_b_buffer_vbank${vbank}_set${set}_rd_ecc_data = d2_local_b_buffer_vbank${vbank}_set${set}_rd_data;
assign E1_",$set+8*$vbank," = 1'b0;
assign E2_",$set+8*$vbank," = 1'b0;
`endif
";
}
}

foreach my $vbank (0..3) {
print "
wire d2_local_b_buffer_vbank${vbank}_rd_data_valid = d2_local_b_buffer_vbank${vbank}_set0_rd_data_valid | d2_local_b_buffer_vbank${vbank}_set1_rd_data_valid | 
                                                d2_local_b_buffer_vbank${vbank}_set2_rd_data_valid | d2_local_b_buffer_vbank${vbank}_set3_rd_data_valid |
                                                d2_local_b_buffer_vbank${vbank}_set4_rd_data_valid | d2_local_b_buffer_vbank${vbank}_set5_rd_data_valid | 
                                                d2_local_b_buffer_vbank${vbank}_set6_rd_data_valid | d2_local_b_buffer_vbank${vbank}_set7_rd_data_valid ; 
";
}

print "
wire d2_ppu2qppu_0_b_req_local_is_dummy = d2_uop_read_b_buffer_is_dummy ? (d2_uop_d_2x2 ? (!ppu_id) : 1'b1) : 1'b0; 
wire d2_ppu2qppu_1_b_req_local_is_dummy = d2_uop_read_b_buffer_is_dummy ? (d2_uop_d_2x2 ? (!ppu_id) : 1'b1) : 1'b0;
wire d2_ppu2qppu_2_b_req_local_is_dummy = d2_uop_read_b_buffer_is_dummy ? (d2_uop_d_2x2 ? ppu_id : 1'b1) : 1'b0; 
wire d2_ppu2qppu_3_b_req_local_is_dummy = d2_uop_read_b_buffer_is_dummy ? (d2_uop_d_2x2 ? ppu_id : 1'b1) : 1'b0;

wire d2_ppu2qppu_0_b_req_local_data_last = d2_uop_read_b_buffer_last;
wire d2_ppu2qppu_1_b_req_local_data_last = d2_uop_read_b_buffer_last;
wire d2_ppu2qppu_2_b_req_local_data_last = d2_uop_read_b_buffer_last;
wire d2_ppu2qppu_3_b_req_local_data_last = d2_uop_read_b_buffer_last;

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] d2_ppu2qppu_0_b_req_local_PC_plus_one = d2_uop_read_b_buffer_PC_plus_one;
wire [",$pc_width-1,":0] d2_ppu2qppu_1_b_req_local_PC_plus_one = d2_uop_read_b_buffer_PC_plus_one;
wire [",$pc_width-1,":0] d2_ppu2qppu_2_b_req_local_PC_plus_one = d2_uop_read_b_buffer_PC_plus_one;
wire [",$pc_width-1,":0] d2_ppu2qppu_3_b_req_local_PC_plus_one = d2_uop_read_b_buffer_PC_plus_one;
`endif

wire d2_ppu2qppu_0_b_req_local_data_valid = d2_ppu2qppu_0_b_req_local_is_dummy ? (d2_uop_read_b_buffer_valid & d2_uop_read_b_buffer_qppu_mask[0]) :
                                            d2_uop_1x4 ? d2_local_b_buffer_vbank0_rd_data_valid : 
                                            d2_uop_s_2x2 ? (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid) 
                                                         : (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid | d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid);//4x1, d_2x2 only has quadrant 0

wire d2_ppu2qppu_1_b_req_local_data_valid = d2_ppu2qppu_1_b_req_local_is_dummy ? (d2_uop_read_b_buffer_valid & d2_uop_read_b_buffer_qppu_mask[1]) :
                                            d2_uop_1x4 ? d2_local_b_buffer_vbank1_rd_data_valid : 
                                            d2_uop_s_2x2 ? (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid) 
                                                         : (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid | d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid);//4x1, d_2x2 only has quadrant 0

wire d2_ppu2qppu_2_b_req_local_data_valid = d2_ppu2qppu_2_b_req_local_is_dummy ? (d2_uop_read_b_buffer_valid & d2_uop_read_b_buffer_qppu_mask[2]) :
                                            d2_uop_1x4 ? d2_local_b_buffer_vbank2_rd_data_valid : 
                                            d2_uop_s_2x2 ? (d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid) 
                                                         : (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid | d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid);//4x1, d_2x2 only has quadrant 0

wire d2_ppu2qppu_3_b_req_local_data_valid = d2_ppu2qppu_3_b_req_local_is_dummy ? (d2_uop_read_b_buffer_valid & d2_uop_read_b_buffer_qppu_mask[3]) :
                                            d2_uop_1x4 ? d2_local_b_buffer_vbank3_rd_data_valid : 
                                            d2_uop_s_2x2 ? (d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid) 
                                                         : (d2_local_b_buffer_vbank0_rd_data_valid | d2_local_b_buffer_vbank1_rd_data_valid | d2_local_b_buffer_vbank2_rd_data_valid | d2_local_b_buffer_vbank3_rd_data_valid);//4x1, d_2x2 only has quadrant 0
";

foreach my $qppu (0..3) {
print "
wire d3_ppu2qppu_${qppu}_b_req_local_data_valid;
gc_dren_reg #(1, {1'b0}) d3_ppu2qppu_${qppu}_b_req_local_data_valid_reg(.clk(clk_gated), .reset_(reset_),
  .en(|{d2_ppu2qppu_${qppu}_b_req_local_data_valid,d3_ppu2qppu_${qppu}_b_req_local_data_valid}),
  .in (d2_ppu2qppu_${qppu}_b_req_local_data_valid),
  .out(d3_ppu2qppu_${qppu}_b_req_local_data_valid)
);
";
}

foreach my $set (0..7) {
print "
wire [127:0] d2_ppu2qppu_0_set_${set}_b_req_local_data = d2_uop_1x4 ? d2_local_b_buffer_vbank0_set${set}_rd_ecc_data : //1x4
                                                d2_uop_s_2x2 ? (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data))//2x2
                                                             : (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data)|
                                                                ({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data));//4x1, d_2x2

wire [127:0] d2_ppu2qppu_1_set_${set}_b_req_local_data = d2_uop_1x4 ? d2_local_b_buffer_vbank1_set${set}_rd_ecc_data : //1x4
                                                d2_uop_s_2x2 ? (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data))
                                                             : (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data)|
                                                                ({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data));//4x1, d_2x2

wire [127:0] d2_ppu2qppu_2_set_${set}_b_req_local_data = d2_uop_1x4 ? d2_local_b_buffer_vbank2_set${set}_rd_ecc_data : //1x4
                                                d2_uop_s_2x2 ? (({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data)) //s_2x2
                                                             : (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data)|
                                                                ({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data));//4x1, d_2x2

wire [127:0] d2_ppu2qppu_3_set_${set}_b_req_local_data = d2_uop_1x4 ? d2_local_b_buffer_vbank3_set${set}_rd_ecc_data : //1x4
                                                d2_uop_s_2x2 ? (({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data)) //s_2x2
                                                             : (({128{d2_local_b_buffer_vbank0_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank0_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank1_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank1_set${set}_rd_ecc_data)|
                                                                ({128{d2_local_b_buffer_vbank2_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank2_set${set}_rd_ecc_data)| 
                                                                ({128{d2_local_b_buffer_vbank3_set${set}_rd_data_valid}} & d2_local_b_buffer_vbank3_set${set}_rd_ecc_data));//4x1, d_2x2
";
}


foreach my $qppu (0..3) {
print "
wire [",$ls_data_bit_width-1,":0] d2_ppu2qppu_${qppu}_b_req_local_data = {d2_ppu2qppu_${qppu}_set_7_b_req_local_data,d2_ppu2qppu_${qppu}_set_6_b_req_local_data,
                                                  d2_ppu2qppu_${qppu}_set_5_b_req_local_data,d2_ppu2qppu_${qppu}_set_4_b_req_local_data,
                                                  d2_ppu2qppu_${qppu}_set_3_b_req_local_data,d2_ppu2qppu_${qppu}_set_2_b_req_local_data,
                                                  d2_ppu2qppu_${qppu}_set_1_b_req_local_data,d2_ppu2qppu_${qppu}_set_0_b_req_local_data};

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ls_data_bit_width+1-1:0] d2_ppu2qppu_${qppu}_b_req_local_info = {d2_ppu2qppu_${qppu}_b_req_local_PC_plus_one,
                                                               d2_ppu2qppu_${qppu}_b_req_local_data_last,
                                                               d2_ppu2qppu_${qppu}_b_req_local_is_dummy,
                                                               d2_ppu2qppu_${qppu}_b_req_local_data};
wire [$pc_width+1+$ls_data_bit_width+1-1:0] d3_ppu2qppu_${qppu}_b_req_local_info;
gc_den_reg #($pc_width+$ls_data_bit_width+1+1)
`else
wire [1+$ls_data_bit_width+1-1:0] d2_ppu2qppu_${qppu}_b_req_local_info = {d2_ppu2qppu_${qppu}_b_req_local_data_last,
                                                           d2_ppu2qppu_${qppu}_b_req_local_is_dummy,
                                                           d2_ppu2qppu_${qppu}_b_req_local_data};
wire [1+$ls_data_bit_width+1-1:0] d3_ppu2qppu_${qppu}_b_req_local_info;
gc_den_reg #($ls_data_bit_width+1+1)
`endif
d3_ppu2qppu_${qppu}_b_req_local_info_reg(
    .out (d3_ppu2qppu_${qppu}_b_req_local_info), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d2_ppu2qppu_${qppu}_b_req_local_data_valid),
    .in  (d2_ppu2qppu_${qppu}_b_req_local_info)
);

wire d3_ppu2qppu_${qppu}_b_req_local_data_last;
wire [",$ls_data_bit_width-1,":0] d3_ppu2qppu_${qppu}_b_req_local_data;
wire d3_ppu2qppu_${qppu}_b_req_local_is_dummy;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d3_ppu2qppu_${qppu}_b_req_local_PC_plus_one;

assign {d3_ppu2qppu_${qppu}_b_req_local_PC_plus_one,
        d3_ppu2qppu_${qppu}_b_req_local_data_last,
        d3_ppu2qppu_${qppu}_b_req_local_is_dummy,
        d3_ppu2qppu_${qppu}_b_req_local_data} = d3_ppu2qppu_${qppu}_b_req_local_info;
`else
assign {d3_ppu2qppu_${qppu}_b_req_local_data_last,
        d3_ppu2qppu_${qppu}_b_req_local_is_dummy,
        d3_ppu2qppu_${qppu}_b_req_local_data} = d3_ppu2qppu_${qppu}_b_req_local_info;
`endif
";
}

print "
wire d3_ppu2qppu_b_req_local_dummy_sel;
wire d3_ppu2qppu_b_req_local_dummy_sel_nxt = d3_ppu2qppu_b_req_local_dummy_sel + 1'b1;
wire d3_ppu2qppu_b_req_local_dummy_sel_reg_en = (d3_uop_read_b_buffer_valid & d3_uop_read_b_buffer_is_dummy & d3_uop_read_b_buffer_last);

gc_dren_reg #(1, {1'd0})
d3_ppu2qppu_b_req_local_dummy_sel_reg(
    .out (d3_ppu2qppu_b_req_local_dummy_sel), 
    .clk (clk_gated), .reset_(reset_),
    .en  (d3_ppu2qppu_b_req_local_dummy_sel_reg_en), 
    .in  (d3_ppu2qppu_b_req_local_dummy_sel_nxt)
);

wire [",$ls_data_bit_width-1,":0] ppu2qppu_b_req_local_dummy_data = d3_ppu2qppu_b_req_local_dummy_sel ? ${ls_data_bit_width}'he95562b6b5bb231cb4a3301a2e12bab766e9fb90387fcad87afa0efbdece633bbc3b651fcff241044293d12aaa596652360152fec8681878b2454ed9947ae30850e18e93544ea3d5f90b00509585373114410bbf5392dc089bf93c399bc7e9114155cba661d5f789c648d9b49ab3c5572bd1d8c17d74ef6c8dd8b1f09f114175 : ${ls_data_bit_width}'h70f4b8314b189ac5ae9b40b51678596701e4b1dcfc30e10643abc1e5604fc6be3dbbf02323fc9d25cd1583192b1addf5caa053a03b5691c5294ed47cb1f8e8330a3d2714171f6d0b8c311cf2b3495758c35772d4a7c03e3acf545b415e0f39fa3e9275b3fffab77636a92d753e9946e496ddf7abc60bb484e6c7baa88ba7b844;

wire [10:0] d3_local_b_buffer_data_shift_bit = d3_uop_read_b_buffer_mask_shift_bit << 7;//*128, per bank data is 128bit
";

foreach my $qppu (0..3) {
print "
assign ppu2qppu_${qppu}_b_req_local_data_valid = d3_ppu2qppu_${qppu}_b_req_local_data_valid;
assign ppu2qppu_${qppu}_b_req_local_data_last = d3_ppu2qppu_${qppu}_b_req_local_data_last;
wire [",2*$ls_data_bit_width-1,":0] ppu2qppu_${qppu}_b_req_local_data_shift = {d3_ppu2qppu_${qppu}_b_req_local_data,d3_ppu2qppu_${qppu}_b_req_local_data} >> d3_local_b_buffer_data_shift_bit;
assign ppu2qppu_${qppu}_b_req_local_data = d3_ppu2qppu_${qppu}_b_req_local_is_dummy ? ppu2qppu_b_req_local_dummy_data : ppu2qppu_${qppu}_b_req_local_data_shift[",$ls_data_bit_width-1,":0];
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_${qppu}_b_req_local_PC_plus_one = d3_ppu2qppu_${qppu}_b_req_local_PC_plus_one;
`endif
";
}


print "
wire ppu2peer_remote_b_data_valid = (!(d3_uop_d_2x2 | d3_uop_d_4x1)) ? 1'b0 : 
                                    (ppu_id & d3_uop_d_2x2) ? (ppu2qppu_2_b_req_local_data_valid & (!d3_ppu2qppu_2_b_req_local_is_dummy)) : (ppu2qppu_0_b_req_local_data_valid & (!d3_ppu2qppu_0_b_req_local_is_dummy));

//(!ppu_id & d3_uop_d_2x2): qppu0 and qppu1 data must be same, d3_uop_d_4x1: qppu0 qppu1 qppu2 and qppu3 data must be same, ppu_id & d3_uop_d_2x2: qppu2 and qppu3 data must be same
wire [",$ls_data_bit_width-1,":0] ppu2peer_remote_b_data = (ppu_id & d3_uop_d_2x2) ? ppu2qppu_2_b_req_local_data : ppu2qppu_0_b_req_local_data;

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] ppu2peer_remote_PC_plus_one = (ppu_id & d3_uop_d_2x2) ? d3_ppu2qppu_2_b_req_local_PC_plus_one : d3_ppu2qppu_0_b_req_local_PC_plus_one;
`endif
";


print "
assign local_b_buffer_idle = umma_normal_wr_addr_fifo_empty & umma_shift_wr_addr_fifo_empty &
                             (!uop_read_b_buffer_valid) & (!d1_uop_read_b_buffer_valid) & (!d2_uop_read_b_buffer_valid) & (!d3_uop_read_b_buffer_valid) &
                             (!d2_local_b_data_valid) & (!ppu2peer_remote_b_data_valid);
";

print "`ifdef ASSERT_ON";
foreach my $vbank (0..3) {
foreach my $set (0..7) {
print "
read_and_write_conflict_vbank${vbank}_set${set} : assert property (@(posedge clk) ((local_b_buffer_vbank${vbank}_set${set}_rd_en & local_b_buffer_vbank${vbank}_set${set}_wr_en) |-> (local_b_buffer_vbank${vbank}_set${set}_rd_addr != local_b_buffer_vbank${vbank}_set${set}_wr_addr)));
";
}
}

print "
local_b_normal_req_fifo_full_check : assert property (@(posedge clk) (umma_normal_wr_addr_fifo_full) |-> (!umma_normal_wr_addr_fifo_push));
local_b_normal_req_fifo_empty_check : assert property (@(posedge clk) (umma_normal_wr_addr_fifo_empty) |-> (!umma_normal_wr_addr_fifo_pop));
local_b_shift_req_fifo_full_check : assert property (@(posedge clk) (umma_shift_wr_addr_fifo_full) |-> (!umma_shift_wr_addr_fifo_push));
local_b_shift_req_fifo_empty_check : assert property (@(posedge clk) (umma_shift_wr_addr_fifo_empty) |-> (!umma_shift_wr_addr_fifo_pop));

ppu_0_d_2x2_remote_data_check : assert property (@(posedge clk) (ppu2peer_remote_b_data_valid & (!ppu_id) & d3_uop_d_2x2) |-> (ppu2qppu_0_b_req_local_data == ppu2qppu_1_b_req_local_data));
ppu_1_d_2x2_remote_data_check : assert property (@(posedge clk) (ppu2peer_remote_b_data_valid & ppu_id & d3_uop_d_2x2) |-> (ppu2qppu_2_b_req_local_data == ppu2qppu_3_b_req_local_data));
d_4x1_remote_data_check : assert property (@(posedge clk) (ppu2peer_remote_b_data_valid & ppu_id & d3_uop_d_4x1) |-> ((ppu2qppu_0_b_req_local_data == ppu2qppu_1_b_req_local_data) & 
                                                                                                                      (ppu2qppu_2_b_req_local_data == ppu2qppu_3_b_req_local_data) &
                                                                                                                      (ppu2qppu_0_b_req_local_data == ppu2qppu_2_b_req_local_data)));
";
print "`endif";

print "
endmodule
";

print Standard_Footer();

