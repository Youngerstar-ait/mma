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

my $module_name="gc_ppu_mma_meta_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
umma_instr_PC_plus_one,
umma_instr_ppu_id,
ppu2qppu_0_req_umma_meta_PC_plus_one,
ppu2qppu_1_req_umma_meta_PC_plus_one,
ppu2qppu_2_req_umma_meta_PC_plus_one,
ppu2qppu_3_req_umma_meta_PC_plus_one,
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

localparam IDLE = 2'd0;
localparam READ = 2'd1;
localparam WAIT = 2'd2;
localparam DONE = 2'd3;

localparam S_1X4_F = 3'h0;
localparam S_2X2_F = 3'h1;
localparam S_4X1_H = 3'h2;
localparam S_4X1_F = 3'h3;
localparam D_2X2_F = 3'h4;
localparam D_4X1_H = 3'h5;
localparam D_4X1_F = 3'h6;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_META_READ");

print "
input                               clk;
input                               reset_;

input                               umma_instr_valid;
input [",$kind_bit_width-1,":0]                         umma_instr_kind;
input [",$b_type_bit_width-1,":0]                         umma_instr_b_type;
input [",$entry_id_bit_width-1,":0]                         umma_instr_entry_id;
input [",$sp_sel_bit_width-1,":0]                               umma_instr_sp_sel;
input [1:0]                         umma_instr_age;
input [",$group_id_bit_width-1,":0]                         umma_instr_group_id;
input [",$d_mode_bit_width-1,":0]                         umma_instr_d_mode;
input                               umma_instr_meta_reuse_hit;
input [",$mb_addr_bit_width-1,":0]                        umma_instr_meta_mb_addr;

input                               umma_inst_done;
input                               umma_instr_meta_set_0_available;
input                               umma_instr_meta_set_1_available;

output                              umma_meta_read_stm_idle;
output                              umma_meta_read_src_done;

//store per entry info
output                              umma_meta_info_valid;
output                              umma_meta_set_id;
output [",$entry_id_bit_width-1,":0]                        umma_meta_entry_id;
//reuse check
output                              umma_meta_reuse_ready;
output [",$entry_id_bit_width-1,":0]                        umma_meta_reuse_ready_entry_id;

output                              meta_read_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
input [",$pc_width-1,":0]                        umma_instr_PC_plus_one;
input                                            umma_instr_ppu_id;
`endif

//debug register
output                              meta_req_queue_ready;
output [1:0]                        meta_state;
output                              meta_set_cnt_is_zero;
output                              meta_reuse_hit;
";

print "
/*AUTOWIRE*/
";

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
";


print "
//mb info flop
`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+$src_meta_input_info_bit_width+1,"-1:0] d0_instr_info = {umma_instr_PC_plus_one,
            umma_instr_ppu_id,
            umma_instr_kind,
`else
wire [$src_meta_input_info_bit_width-1:0] d0_instr_info = {umma_instr_kind,
`endif
            umma_instr_b_type,
            umma_instr_entry_id,
            umma_instr_sp_sel,
            umma_instr_age,
            umma_instr_group_id,
            umma_instr_d_mode,
            umma_instr_meta_reuse_hit,
            umma_instr_meta_mb_addr};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+$src_meta_input_info_bit_width+1,"-1:0] d1_instr_info;
gc_den_reg #(",$pc_width+$src_meta_input_info_bit_width+1,")
`else
wire [$src_meta_input_info_bit_width-1:0] d1_instr_info;
gc_den_reg #($src_meta_input_info_bit_width)
`endif
d1_instr_info_reg(
    .out (d1_instr_info), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_instr_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0]  d1_instr_PC_plus_one;
wire          d1_instr_ppu_id;
`endif
wire [$kind_bit_width-1:0]  d1_instr_kind;
wire [$b_type_bit_width-1:0]  d1_instr_b_type;
wire [$entry_id_bit_width-1:0]  d1_instr_entry_id;
wire [$sp_sel_bit_width-1:0]  d1_instr_sp_sel;
wire [1:0]    d1_instr_age;
wire [",$group_id_bit_width-1,":0]  d1_instr_group_id;
wire [$d_mode_bit_width-1:0]  d1_instr_d_mode; 
wire          d1_instr_meta_reuse_hit;
wire [$mb_addr_bit_width-1:0] d1_instr_meta_mb_addr;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_PC_plus_one,
        d1_instr_ppu_id,
        d1_instr_kind,
`else
assign {d1_instr_kind,
`endif
        d1_instr_b_type,
        d1_instr_entry_id,
        d1_instr_sp_sel,
        d1_instr_age,
        d1_instr_group_id,
        d1_instr_d_mode,
        d1_instr_meta_reuse_hit,
        d1_instr_meta_mb_addr} = d1_instr_info;

wire d1_instr_4bit = ((d1_instr_kind == F8F6F4)|(d1_instr_kind == MXF8F6F4)) ? (d1_instr_b_type == INTER_E2M1) :
                                                   (d1_instr_kind == MXF4)   ? (d1_instr_b_type == INTER_E2M1) : 1'b0;

wire d1_instr_8bit = ((d1_instr_kind == F8F6F4)|(d1_instr_kind == MXF8F6F4)) ? ((d1_instr_b_type == INTER_E4M3)|
                                                                                (d1_instr_b_type == INTER_E5M2)|
                                                                                (d1_instr_b_type == INTER_E2M3)|
                                                                                (d1_instr_b_type == INTER_E3M2)) :
                                                       (d1_instr_kind == I8) ? ((d1_instr_b_type == INTER_U8)|
                                                                                (d1_instr_b_type == INTER_S8)) : 1'b0;

wire d1_instr_16bit = (d1_instr_kind == FP16) ? ((d1_instr_b_type == INTER_FP16)|(d1_instr_b_type == INTER_BF16)) : 1'b0;
wire d1_instr_32bit = (d1_instr_kind == TF32) ? (d1_instr_b_type == INTER_TF32) : 1'b0;
wire d1_instr_meta_type = (d1_instr_32bit | d1_instr_16bit) ? 1'b1 : 1'b0;
wire d1_instr_is_half = (d1_instr_d_mode == S_4X1_H) | (d1_instr_d_mode == S_4X1_H) | (d1_instr_d_mode == D_4X1_H);
";

print "
//set cnt for debug register
wire [1:0] d1_set_cnt;
wire [1:0] d1_set_cnt_nxt = d1_set_cnt + d0_valid_rise_edge - umma_inst_done;
wire d0_set_cnt_reg_en = d0_valid_rise_edge | umma_inst_done ;

gc_dren_reg #(2, {2'b0}) 
d1_set_cnt_reg(.clk(clk), .reset_(reset_),
  .en (d0_set_cnt_reg_en),
  .in (d1_set_cnt_nxt),
  .out(d1_set_cnt)
);
";

print "
//read mb stm
wire read_start_flag = d1_valid_rise_edge;
wire req_queue_ready;

wire [1:0] state;
reg  [1:0] state_nxt;

wire idle_state = state == IDLE;
wire read_state = state == READ;
wire wait_state = state == WAIT;
wire done_state = state == DONE;

assign umma_meta_read_stm_idle = idle_state;
assign umma_meta_read_src_done = done_state;

wire state_en = read_start_flag | read_state | wait_state | done_state;

gc_dren_reg #(2, {2'd0})
state_reg(
    .out (state), 
    .clk (clk), .reset_(reset_),
    .en  (state_en), 
    .in  (state_nxt)
);

wire meta_set_has_empty = umma_instr_meta_set_0_available | umma_instr_meta_set_1_available;

always@(*) begin
    state_nxt = state;
    case(state) 
        IDLE: 
            state_nxt = read_start_flag ? d1_instr_meta_reuse_hit ? DONE : ((meta_set_has_empty & req_queue_ready) ? READ : WAIT) 
                                        : IDLE;
        READ: 
            state_nxt = DONE;
        WAIT:
            state_nxt = (meta_set_has_empty & req_queue_ready) ? READ : WAIT;
        DONE: 
            state_nxt = IDLE;
        default: 
            state_nxt = IDLE;
    endcase
end
";


print "
//meta set id allocate, which is empty use which one
wire d1_set_id_flop;
wire d1_set_id = d1_instr_meta_reuse_hit ? d1_set_id_flop : (umma_instr_meta_set_0_available ? 1'b0 : (umma_instr_meta_set_1_available ? 1'b1 : d1_set_id_flop));
wire d1_set_id_reg_en = read_state & req_queue_ready;

gc_dren_reg #(1, {1'b0}) 
d1_set_id_reg(.clk(clk), .reset_(reset_),
  .en (d1_set_id_reg_en),
  .in (d1_set_id),
  .out(d1_set_id_flop)
);

wire ppu2qppu_rd_meta_valid = read_state & req_queue_ready;
ppu2qppu_req_umma_meta_t ppu2qppu_rd_meta_info;
assign ppu2qppu_rd_meta_info.age = d1_instr_age;
assign ppu2qppu_rd_meta_info.data_type = d1_instr_meta_type;
assign ppu2qppu_rd_meta_info.is_half = d1_instr_is_half;
assign ppu2qppu_rd_meta_info.set_id = d1_set_id;
assign ppu2qppu_rd_meta_info.mb_address = d1_instr_meta_mb_addr;
assign ppu2qppu_rd_meta_info.sp_sel = d1_instr_sp_sel[0];//ISA is 2 bit, now use 1bit
assign ppu2qppu_rd_meta_info.entry_id = d1_instr_entry_id;
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_rd_meta_info.PC_plus_one = d1_instr_PC_plus_one;
assign ppu2qppu_rd_meta_info.ppu_id = d1_instr_ppu_id;
assign ppu2qppu_rd_meta_info.qppu_id = d1_instr_group_id[5:4];
assign ppu2qppu_rd_meta_info.sg_num = d1_instr_group_id[3:0];
`endif
";

foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_rd_meta_local_ready;
wire ppu2qppu_${qppu}_rd_meta_credit_fifo_idle;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2qppu_${qppu}_req_umma_meta_PC_plus_one_temp = d1_instr_PC_plus_one;
`endif

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2qppu_${qppu}_rd_meta_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_req_umma_meta_valid),
    .ready_local          (ppu2qppu_${qppu}_rd_meta_local_ready),
    //input
    .remote_taken         (ppu2qppu_${qppu}_req_umma_meta_taken),
    .local_valid          (ppu2qppu_rd_meta_valid), 
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_meta_t)+$pc_width),
    `else
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_meta_t)),
    `endif
    .NUM_CREDITS  (PPU2QPPU_MMA_REQ_CREDIT_NUM+$ppumma2qppumma_retiming))
ppu2qppu_${qppu}_rd_meta_credit_fifo(
    `ifdef VIVANTE_DV_DEBUG
    .remote_data          ({ppu2qppu_${qppu}_req_umma_meta_PC_plus_one,ppu2qppu_${qppu}_req_umma_meta_pkt}),
    .local_data           ({ppu2qppu_${qppu}_req_umma_meta_PC_plus_one_temp,ppu2qppu_rd_meta_info}),
    `else
    .remote_data          (ppu2qppu_${qppu}_req_umma_meta_pkt),
    .local_data           (ppu2qppu_rd_meta_info),
    `endif
/*AUTOINST*/);
";
}

print "
assign req_queue_ready = ppu2qppu_0_rd_meta_local_ready & ppu2qppu_1_rd_meta_local_ready & ppu2qppu_2_rd_meta_local_ready & ppu2qppu_3_rd_meta_local_ready ;
";

print "
//reuse check
assign umma_meta_info_valid = umma_meta_read_src_done;
assign umma_meta_set_id = d1_set_id_flop;
assign umma_meta_entry_id = d1_instr_entry_id;

assign umma_meta_reuse_ready = umma_meta_read_src_done & d1_instr_meta_reuse_hit;
assign umma_meta_reuse_ready_entry_id = d1_instr_entry_id ;

assign meta_read_ctrl_idle = ppu2qppu_0_rd_meta_credit_fifo_idle &
                             ppu2qppu_1_rd_meta_credit_fifo_idle &
                             ppu2qppu_2_rd_meta_credit_fifo_idle &
                             ppu2qppu_3_rd_meta_credit_fifo_idle & 
                             idle_state;

assign meta_req_queue_ready = req_queue_ready;
assign meta_state = state;
assign meta_set_cnt_is_zero = d1_set_cnt == 2'd0;
assign meta_reuse_hit = d1_instr_meta_reuse_hit;
";

print "
`ifdef ASSERT_ON
//meta_set_cnt_check: assert property (@(posedge clk) (((!umma_instr_meta_set_0_available) & (!umma_instr_meta_set_1_available) & (!d1_instr_meta_reuse_hit)) |-> (~read_start_flag)));
meta_read_mb_fsm_idle : cover property (@(posedge clk) idle_state);
meta_read_mb_fsm_done : cover property (@(posedge clk) done_state);
meta_read_mb_fsm_read : cover property (@(posedge clk) read_state);
meta_read_mb_fsm_wait : cover property (@(posedge clk) wait_state);
meta_read_mb_fsm_idle_to_read : cover property (@(posedge clk) idle_state |=> read_state);
meta_read_mb_fsm_idle_to_wait : cover property (@(posedge clk) idle_state |=> wait_state);
meta_read_mb_fsm_idle_to_done : cover property (@(posedge clk) idle_state |=> done_state);
meta_read_mb_fsm_idle_to_idle : cover property (@(posedge clk) idle_state |=> idle_state);
meta_read_mb_fsm_read_to_done : cover property (@(posedge clk) read_state |=> done_state);
meta_read_mb_fsm_wait_to_done : cover property (@(posedge clk) wait_state |=> done_state);
meta_read_mb_fsm_wait_to_wait : cover property (@(posedge clk) wait_state |=> wait_state);
meta_read_mb_fsm_done_to_idle : cover property (@(posedge clk) done_state |=> idle_state);
meta_read_mb_valid: assert property (@(posedge clk) (ppu2qppu_rd_meta_valid == 1'b1) |=> (ppu2qppu_rd_meta_valid == 1'b0));
`endif
";


print "
endmodule
";

print Standard_Footer();

