use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;

print Standard_Header();

my $module_name="gc_ppu_mma_uop_split_ctrl";

print "
module ${module_name} (/*AUTOARG*/);

//`include \"ppu_umma_intf.svh\"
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

localparam IDLE  = 2'd0;
localparam READ  = 2'd1;
localparam WAIT  = 2'd2;
localparam DONE  = 2'd3;
";


print "
input                                clk;
input                                reset_;

input                                d0_instr_valid;
input [",$d_mode_bit_width-1,":0]                          d0_instr_d_mode;
input [",$n_size_bit_width-1,":0]                          d0_instr_n_size;
input [",$column_shift_bit_width-1,":0]                          d0_instr_column_shift;
input [",$max_shift_bit_width-1,":0]                          d0_instr_max_shift;
input                                d0_instr_ws;

input                                uop_instr_fifo_pop;

output                               uop_instr_valid;
output [",$n_size_bit_width+1+$n_size_bit_width+1-1,":0]                        uop_instr_output_info;

output                               uop_instr_split_idle;
output                               uop_instr_fifo_empty;
output [1:0]                        uop_instr_split_state;
";

print "
wire d0_instr_1x4 = (d0_instr_d_mode == S_1X4_F);
wire d0_instr_s_4x1 = (d0_instr_d_mode == S_4X1_H) | (d0_instr_d_mode == S_4X1_F);
wire d0_instr_d_4x1 = (d0_instr_d_mode == D_4X1_F) | (d0_instr_d_mode == D_4X1_H);
wire d0_instr_s_2x2 = (d0_instr_d_mode == S_2X2_F);
wire d0_instr_d_2x2 = (d0_instr_d_mode == D_2X2_F);
";

print "
//uop split stm
wire read_start_flag = d0_instr_valid;
wire read_last_flag;
wire req_queue_ready;

wire [1:0] state;
reg  [1:0] state_nxt;

wire idle_state = state == IDLE;
wire read_state = state == READ;
wire wait_state = state == WAIT;
wire done_state = state == DONE;

assign uop_instr_split_idle = idle_state;

wire state_en = read_start_flag | read_state | wait_state | done_state;

gc_dren_reg #(2, {2'd0})
state_reg(
    .out (state), 
    .clk (clk), .reset_(reset_),
    .en  (state_en), 
    .in  (state_nxt)
);

assign uop_instr_split_state = state;

always@(*) begin
    state_nxt = state;
    case(state) 
        IDLE: 
            state_nxt = read_start_flag ? READ : IDLE;
        READ: 
            state_nxt = read_last_flag ? DONE : req_queue_ready ? READ : WAIT;
        WAIT:
            state_nxt = req_queue_ready ? READ : WAIT;
        DONE: 
            state_nxt = IDLE;
        default: 
            state_nxt = IDLE;
    endcase
end

";


print "
wire [",$n_size_bit_width-1,":0] d0_n_cnt;//quadrant 0 n cnt
wire d0_n_cnt_last;
wire [",$n_size_bit_width-1,":0] d0_n_cnt_nxt = d0_n_cnt_last ? 6'd0 : (d0_n_cnt + 6'd1);
wire d0_n_cnt_reg_en = read_state & req_queue_ready;

gc_dren_reg #($n_size_bit_width, {${n_size_bit_width}'d0})
d0_n_cnt_reg(
    .out (d0_n_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d0_n_cnt_reg_en), 
    .in  (d0_n_cnt_nxt)
);

//d_2x2/d_4x1 d mode 
//local or remote uop number will only be N/2 independently
//local uop num is 0~N/2-1 and remote uop num is N/2~N-1 for ppu 0
//local uop num is N/2~N-1 and remote uop num is 0~N/2-1 for ppu 1
wire [",$n_size_bit_width-1,":0] d0_uop_instr_uop_num = d0_n_cnt;
wire d0_instr_use_b_shift = d0_instr_ws & (d0_instr_max_shift != ${max_shift_bit_width}'d0);
wire [",$n_size_bit_width,":0] d0_uop_instr_local_vaddr_offset = d0_uop_instr_uop_num + ({3{d0_instr_use_b_shift}} & d0_instr_column_shift[5:3]);

wire [",$n_size_bit_width-1,":0] d0_instr_n_size_adj;
assign d0_instr_n_size_adj = d0_instr_1x4 ? (d0_instr_n_size>>2) :
                            (d0_instr_s_2x2|d0_instr_d_2x2|d0_instr_d_4x1) ? (d0_instr_n_size>>1) : d0_instr_n_size;

wire d0_uop_is_last = read_last_flag;
assign d0_n_cnt_last = (d0_n_cnt == (d0_instr_n_size_adj-${n_size_bit_width}'d1));
assign read_last_flag = d0_n_cnt_last & req_queue_ready;
";


print "
wire d0_uop_valid = read_state & req_queue_ready;
wire d0_uop_req_fifo_full;
wire d0_uop_req_fifo_empty;
wire d0_uop_req_fifo_push = d0_uop_valid & (!d0_uop_req_fifo_full);
wire d0_uop_req_fifo_valid = (~d0_uop_req_fifo_empty);
assign req_queue_ready = ~d0_uop_req_fifo_full;

wire [",$n_size_bit_width+1+$n_size_bit_width+1-1,":0] d0_uop_req_input_info = {d0_uop_is_last,d0_uop_instr_local_vaddr_offset,d0_uop_instr_uop_num};
wire [",$n_size_bit_width+1+$n_size_bit_width+1-1,":0] d0_uop_req_output_info;

AQ_fifo_flopped #(.DWIDTH(",$n_size_bit_width+1+$n_size_bit_width+1,"),.DEPTH(8))
d0_uop_req_fifo (.clk(clk),.reset_(reset_),
            .push    (d0_uop_req_fifo_push),
            .inData  (d0_uop_req_input_info),
            .pop     (uop_instr_fifo_pop),
            .outData (d0_uop_req_output_info),
            .full    (d0_uop_req_fifo_full),
            .empty   (d0_uop_req_fifo_empty),
            .halfFull(),
            .idle    ());

assign uop_instr_valid = d0_uop_req_fifo_valid;
assign uop_instr_output_info = d0_uop_req_output_info;

assign uop_instr_fifo_empty = d0_uop_req_fifo_empty & idle_state;
";

print "
`ifdef ASSERT_ON
uop_fifo_pop_check : assert property (@(posedge clk) (uop_instr_fifo_pop |-> (~d0_uop_req_fifo_empty)));
uop_fifo_push_check : assert property (@(posedge clk) (d0_uop_req_fifo_push |-> (~d0_uop_req_fifo_full)));

uop_split_state_check : assert property (@(posedge clk) ((read_state & (!req_queue_ready)) |=> (wait_state)));

`endif
";

print "
endmodule
";

print Standard_Footer();

