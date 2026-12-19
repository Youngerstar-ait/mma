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

my $module_name="gc_ppu_mma_sfa_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
umma_instr_PC_plus_one,
umma_instr_ppu_id,
ppu2qppu_0_req_umma_sfa_PC_plus_one,
ppu2qppu_1_req_umma_sfa_PC_plus_one,
ppu2qppu_2_req_umma_sfa_PC_plus_one,
ppu2qppu_3_req_umma_sfa_PC_plus_one,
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

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFA_READ");

print "
input                               clk;
input                               reset_;

input                               umma_instr_valid;
input [",$entry_id_bit_width-1,":0]                         umma_instr_entry_id;
input [1:0]                         umma_instr_age;
input                               umma_instr_wg_cnt;
input [",$group_id_bit_width-1,":0]                         umma_instr_group_id;
input [",$d_mode_bit_width-1,":0]                         umma_instr_d_mode;
input                               umma_instr_sfa_reuse_hit;
input [",$mb_addr_bit_width-1,":0]                        umma_instr_sfa_mb_addr;

input                               umma_inst_done;
input                               umma_instr_sfa_set_0_available;
input                               umma_instr_sfa_set_1_available;

//read MB
output                              umma_sfa_read_stm_idle;
output                              umma_sfa_read_src_done;
";

print "
//reuse check
output                              umma_sfa_info_valid;
output                              umma_sfa_set_id;
output [",$entry_id_bit_width-1,":0]                        umma_sfa_entry_id;

output                              umma_sfa_reuse_ready;
output [",$entry_id_bit_width-1,":0]                        umma_sfa_reuse_ready_entry_id;

output                              sfa_read_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
input [",$pc_width-1,":0]                        umma_instr_PC_plus_one;
input                               umma_instr_ppu_id;
`endif

//debug register
output                              sfa_req_queue_ready;
output [1:0]                        sfa_state;
output                              sfa_set_cnt_is_zero;
output                              sfa_reuse_hit;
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
wire [",$pc_width+$src_sfa_input_info_bit_width+1,"-1:0] d0_instr_info = {umma_instr_PC_plus_one,
                               umma_instr_ppu_id,
                               umma_instr_entry_id,
`else
wire [$src_sfa_input_info_bit_width-1:0] d0_instr_info = {umma_instr_entry_id,
`endif
                               umma_instr_age,
                               umma_instr_wg_cnt,
                               umma_instr_group_id,
                               umma_instr_d_mode,
                               umma_instr_sfa_reuse_hit,
                               umma_instr_sfa_mb_addr};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+$src_sfa_input_info_bit_width+1,"-1:0] d1_instr_info;
gc_den_reg #(",$pc_width+$src_sfa_input_info_bit_width+1,")
`else
wire [$src_sfa_input_info_bit_width-1:0] d1_instr_info;
gc_den_reg #($src_sfa_input_info_bit_width)
`endif
d1_instr_info_reg(
    .out (d1_instr_info), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_instr_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0]  d1_instr_PC_plus_one;
wire d1_instr_ppu_id;
`endif
wire [",$entry_id_bit_width-1,":0]  d1_instr_entry_id;
wire [1:0]  d1_instr_age;
wire        d1_instr_wg_cnt;
wire [",$group_id_bit_width-1,":0]  d1_instr_group_id;
wire [",$d_mode_bit_width-1,":0]  d1_instr_d_mode; 
wire        d1_instr_sfa_reuse_hit;
wire [",$mb_addr_bit_width-1,":0] d1_instr_sfa_mb_addr;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_PC_plus_one,
        d1_instr_ppu_id,
        d1_instr_entry_id,
`else
assign {d1_instr_entry_id,
`endif
        d1_instr_age,
        d1_instr_wg_cnt,
        d1_instr_group_id,
        d1_instr_d_mode,
        d1_instr_sfa_reuse_hit,
        d1_instr_sfa_mb_addr} = d1_instr_info;

wire d1_instr_1x4 = (d1_instr_d_mode == S_1X4_F);
wire d1_instr_s_4x1 = (d1_instr_d_mode == S_4X1_H) | (d1_instr_d_mode == S_4X1_F);
wire d1_instr_d_4x1 = (d1_instr_d_mode == D_4X1_F) | (d1_instr_d_mode == D_4X1_H);
wire d1_instr_s_2x2 = (d1_instr_d_mode == S_2X2_F);
wire d1_instr_d_2x2 = (d1_instr_d_mode == D_2X2_F);

wire d1_instr_4x1 = d1_instr_s_4x1 | d1_instr_d_4x1;
wire d1_instr_2x2 = d1_instr_s_2x2 | d1_instr_d_2x2;

wire d1_instr_is_half = (d1_instr_d_mode == S_4X1_H) | (d1_instr_d_mode == D_4X1_H);
";

print "
//set cnt
wire [1:0] d1_set_cnt;
wire [1:0] d1_set_cnt_nxt = d1_set_cnt + d0_valid_rise_edge - umma_inst_done;
wire d0_set_cnt_reg_en = d0_valid_rise_edge | umma_inst_done;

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

assign umma_sfa_read_stm_idle = idle_state;
assign umma_sfa_read_src_done = done_state;

wire state_en = read_start_flag | read_state | wait_state | done_state;

gc_dren_reg #(2, {2'd0})
state_reg(
    .out (state), 
    .clk (clk), .reset_(reset_),
    .en  (state_en), 
    .in  (state_nxt)
);

wire sfa_set_has_empty = umma_instr_sfa_set_0_available | umma_instr_sfa_set_1_available;

always@(*) begin
    state_nxt = state;
    case(state) 
        IDLE: 
            state_nxt = read_start_flag ? d1_instr_sfa_reuse_hit ? DONE : ((sfa_set_has_empty & req_queue_ready) ? READ : WAIT) 
                                        : IDLE;
        READ: 
            state_nxt = DONE;
        WAIT:
            state_nxt = (sfa_set_has_empty & req_queue_ready) ? READ : WAIT;
        DONE: 
            state_nxt = IDLE;
        default: 
            state_nxt = IDLE;
    endcase
end



//4x1 d-mode:
//QPPU0 read columnX
//QPPU1 read columnX+1
//QPPU2 read columnX+2
//QPPU3 read columnX+3

//2x2 d-mode:
//QPPU0/2 read columnX
//QPPU1/3 read columnX+1

//1x4 d-mode:
//QPPU0/1/2/3 read columnX

wire [$mb_column_id_bit_width-1:0] d1_instr_sfa_mb_column_id = d1_instr_sfa_mb_addr[$mb_column_id_bit_width-1:0];
wire [$mb_column_id_bit_width-1:0] d1_instr_sfa_q0_mb_column_id_adj = d1_instr_sfa_mb_column_id;
wire [$mb_column_id_bit_width-1:0] d1_instr_sfa_q1_mb_column_id_adj = (d1_instr_4x1|d1_instr_2x2) ? (d1_instr_sfa_mb_column_id + ${mb_column_id_bit_width}'d1) : d1_instr_sfa_mb_column_id;
wire [$mb_column_id_bit_width-1:0] d1_instr_sfa_q2_mb_column_id_adj = d1_instr_4x1 ? (d1_instr_sfa_mb_column_id + ${mb_column_id_bit_width}'d2) : d1_instr_sfa_mb_column_id;
wire [$mb_column_id_bit_width-1:0] d1_instr_sfa_q3_mb_column_id_adj = d1_instr_4x1 ? (d1_instr_sfa_mb_column_id + ${mb_column_id_bit_width}'d3) : 
                                              d1_instr_2x2 ? (d1_instr_sfa_mb_column_id + ${mb_column_id_bit_width}'d1) : d1_instr_sfa_mb_column_id;

wire [$mb_addr_bit_width-1:0] d1_instr_sfa_q0_mb_addr_adj = {d1_instr_sfa_mb_addr[$mb_addr_bit_width-1:$mb_column_id_bit_width],d1_instr_sfa_q0_mb_column_id_adj};
wire [$mb_addr_bit_width-1:0] d1_instr_sfa_q1_mb_addr_adj = {d1_instr_sfa_mb_addr[$mb_addr_bit_width-1:$mb_column_id_bit_width],d1_instr_sfa_q1_mb_column_id_adj};
wire [$mb_addr_bit_width-1:0] d1_instr_sfa_q2_mb_addr_adj = {d1_instr_sfa_mb_addr[$mb_addr_bit_width-1:$mb_column_id_bit_width],d1_instr_sfa_q2_mb_column_id_adj};
wire [$mb_addr_bit_width-1:0] d1_instr_sfa_q3_mb_addr_adj = {d1_instr_sfa_mb_addr[$mb_addr_bit_width-1:$mb_column_id_bit_width],d1_instr_sfa_q3_mb_column_id_adj};
";


print "
//sfa set id allocate
wire d1_set_id_flop;
wire d1_set_id = umma_instr_sfa_reuse_hit ? d1_set_id_flop : (umma_instr_sfa_set_0_available ? 1'b0 : (umma_instr_sfa_set_1_available ? 1'b1 : d1_set_id_flop));
wire d1_set_id_reg_en = read_state & req_queue_ready;

gc_dren_reg #(1, {1'b0}) 
d1_set_id_reg(.clk(clk), .reset_(reset_),
  .en (d1_set_id_reg_en),
  .in (d1_set_id),
  .out(d1_set_id_flop)
);
";

foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_rd_sfa_valid_temp = read_state & req_queue_ready;
ppu2qppu_req_umma_sfa_t ppu2qppu_${qppu}_rd_sfa_info;
assign ppu2qppu_${qppu}_rd_sfa_info.age = d1_instr_age;
assign ppu2qppu_${qppu}_rd_sfa_info.is_half = d1_instr_is_half;
assign ppu2qppu_${qppu}_rd_sfa_info.set_id = d1_set_id;
assign ppu2qppu_${qppu}_rd_sfa_info.mb_address = d1_instr_sfa_q${qppu}_mb_addr_adj;
assign ppu2qppu_${qppu}_rd_sfa_info.entry_id = d1_instr_entry_id;

wire ppu2qppu_${qppu}_rd_sfa_local_ready;
wire ppu2qppu_${qppu}_rd_sfa_credit_fifo_idle;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2qppu_${qppu}_req_umma_sfa_PC_plus_one_temp = d1_instr_PC_plus_one;
assign ppu2qppu_${qppu}_rd_sfa_info.PC_plus_one = d1_instr_PC_plus_one;
assign ppu2qppu_${qppu}_rd_sfa_info.ppu_id = d1_instr_ppu_id;
assign ppu2qppu_${qppu}_rd_sfa_info.qppu_id = d1_instr_group_id[5:4];
assign ppu2qppu_${qppu}_rd_sfa_info.sg_num = d1_instr_group_id[3:0];
`endif

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2qppu_${qppu}_rd_sfa_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_req_umma_sfa_valid),
    .ready_local          (ppu2qppu_${qppu}_rd_sfa_local_ready),
    //input
    .remote_taken         (ppu2qppu_${qppu}_req_umma_sfa_taken),
    .local_valid          (ppu2qppu_${qppu}_rd_sfa_valid_temp), 
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_sfa_t)+$pc_width), 
    `else
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_sfa_t)), 
    `endif
    .NUM_CREDITS  (PPU2QPPU_MMA_REQ_CREDIT_NUM))
ppu2qppu_${qppu}_rd_sfa_credit_fifo(
    `ifdef VIVANTE_DV_DEBUG
    .remote_data          ({ppu2qppu_${qppu}_req_umma_sfa_PC_plus_one,ppu2qppu_${qppu}_req_umma_sfa_pkt}),
    .local_data           ({ppu2qppu_${qppu}_req_umma_sfa_PC_plus_one_temp,ppu2qppu_${qppu}_rd_sfa_info}),
    `else
    .remote_data          (ppu2qppu_${qppu}_req_umma_sfa_pkt),
    .local_data           (ppu2qppu_${qppu}_rd_sfa_info),
    `endif
/*AUTOINST*/);
";
}

print "
assign req_queue_ready = ppu2qppu_0_rd_sfa_local_ready & ppu2qppu_1_rd_sfa_local_ready & ppu2qppu_2_rd_sfa_local_ready & ppu2qppu_3_rd_sfa_local_ready ;
";


print "
//reuse check
assign umma_sfa_info_valid = umma_sfa_read_src_done;
assign umma_sfa_set_id = d1_set_id_flop;
assign umma_sfa_entry_id = d1_instr_entry_id;

assign umma_sfa_reuse_ready = umma_sfa_read_src_done & d1_instr_sfa_reuse_hit;
assign umma_sfa_reuse_ready_entry_id = d1_instr_entry_id ;

assign sfa_read_ctrl_idle = ppu2qppu_0_rd_sfa_credit_fifo_idle & 
                            ppu2qppu_1_rd_sfa_credit_fifo_idle &
                            ppu2qppu_2_rd_sfa_credit_fifo_idle &
                            ppu2qppu_3_rd_sfa_credit_fifo_idle & 
                            idle_state;

assign sfa_req_queue_ready = req_queue_ready;
assign sfa_state = state;
assign sfa_set_cnt_is_zero = d1_set_cnt == 2'd0;
assign sfa_reuse_hit = d1_instr_sfa_reuse_hit;
";

print "
`ifdef ASSERT_ON
//sfa_set_cnt_property: assert property (@(posedge clk) ((!umma_instr_sfa_set_0_available) & (!umma_instr_sfa_set_1_available) & (!d1_instr_sfa_reuse_hit)) |-> (~read_start_flag));
sfa_read_mb_fsm_idle : cover property (@(posedge clk) idle_state);
sfa_read_mb_fsm_done : cover property (@(posedge clk) done_state);
sfa_read_mb_fsm_read : cover property (@(posedge clk) read_state);
sfa_read_mb_fsm_wait : cover property (@(posedge clk) wait_state);

sfa_read_mb_fsm_idle_to_read : cover property (@(posedge clk) idle_state |=> read_state);
sfa_read_mb_fsm_idle_to_wait : cover property (@(posedge clk) idle_state |=> wait_state);
sfa_read_mb_fsm_idle_to_done : cover property (@(posedge clk) idle_state |=> done_state);
sfa_read_mb_fsm_idle_to_idle : cover property (@(posedge clk) idle_state |=> idle_state);
sfa_read_mb_fsm_read_to_done : cover property (@(posedge clk) read_state |=> done_state);
sfa_read_mb_fsm_wait_to_done : cover property (@(posedge clk) wait_state |=> done_state);
sfa_read_mb_fsm_wait_to_wait : cover property (@(posedge clk) wait_state |=> wait_state);
sfa_read_mb_fsm_done_to_idle : cover property (@(posedge clk) done_state |=> idle_state);

//sfa_read_mb_valid: assert property (@(posedge clk) (ppu2qppu_rd_sfa_valid_temp == 1'b1) |=> (ppu2qppu_rd_sfa_valid_temp == 1'b0));
`endif
";


print "
endmodule
";

print Standard_Footer();

