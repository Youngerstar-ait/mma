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

my $module_name="gc_ppu_mma_sfb_read_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (
`ifdef VIVANTE_DV_DEBUG
umma_instr_PC_plus_one,
umma_instr_group_id,
umma_instr_ppu_id,
ppu2qppu_0_req_umma_sfb_PC_plus_one,
ppu2qppu_1_req_umma_sfb_PC_plus_one,
ppu2qppu_2_req_umma_sfb_PC_plus_one,
ppu2qppu_3_req_umma_sfb_PC_plus_one,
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

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "TENSORFE_SFB_READ");

print "
input                               clk;
input                               reset_;
input                               ppu_id;

input                               umma_instr_valid;
input                               umma_instr_wg_cnt;
input [",$n_size_bit_width-1,":0]                         umma_instr_n_size;//N>>3
input [",$entry_id_bit_width-1,":0]                         umma_instr_entry_id;
input [",$d_mode_bit_width-1,":0]                         umma_instr_d_mode;
input [1:0]                         umma_instr_age;
input [",$mb_addr_bit_width-1,":0]                        umma_instr_sfb_mb_addr;

input [",$sfb_set_number-1,":0]                         umma_instr_sfb_buffer_vector;

//read MB
output                              umma_sfb_read_stm_idle;
output                              umma_sfb_read_src_done;
";

print "
output                              umma_sfb_info_valid;
output [$sfb_set_id_bit_width-1-1:0]                             umma_sfb_local_start_column_id;
output [$sfb_set_id_bit_width-1-1:0]                             umma_sfb_remote_start_column_id;
output [",$entry_id_bit_width-1,":0]                        umma_sfb_entry_id;
output                              umma_sfb_selected_valid;

output                              umma_sfb_per_set_valid;
output [",4*$sfb_set_number-1,":0]                        umma_sfb_per_set_buffer_vector;
output [",$entry_id_bit_width-1,":0]                        umma_sfb_per_set_entry_id;

input                               qppu2ppu_0_req_umma_sfb_rd_done;
input                               qppu2ppu_0_req_umma_sfb_rd_done_wg_cnt;
input                               qppu2ppu_1_req_umma_sfb_rd_done;
input                               qppu2ppu_1_req_umma_sfb_rd_done_wg_cnt;
input                               qppu2ppu_2_req_umma_sfb_rd_done;
input                               qppu2ppu_2_req_umma_sfb_rd_done_wg_cnt;
input                               qppu2ppu_3_req_umma_sfb_rd_done;
input                               qppu2ppu_3_req_umma_sfb_rd_done_wg_cnt;
output                              one_wg_umma_inst_sfb_rd_mb_done;
output                              two_wg_umma_inst_sfb_rd_mb_done;

output                              sfb_read_ctrl_idle;

`ifdef VIVANTE_DV_DEBUG
input [",$pc_width-1,":0]                        umma_instr_PC_plus_one;
input [$group_id_bit_width-1:0]                  umma_instr_group_id;
input                               umma_instr_ppu_id;
`endif

//debug register
output                              sfb_req_queue_ready;
output [1:0]                        sfb_state;
output                              sfb_set_cnt_is_zero;
output                              sfb_req_fifo_empty;
output                              sfb_credit_fifo_local_ready;
output [",$sfb_set_number-1,":0]                        sfb_can_sel_set_vector;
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
wire [",$pc_width+$src_sfb_input_info_bit_width-1+1+$group_id_bit_width,":0] d0_instr_info = {umma_instr_PC_plus_one,
                        umma_instr_group_id,
                        umma_instr_ppu_id,
                        umma_instr_entry_id,
`else
wire [",$src_sfb_input_info_bit_width-1,":0] d0_instr_info = {umma_instr_entry_id,
`endif
                        umma_instr_d_mode,
                        umma_instr_n_size,
                        umma_instr_wg_cnt,
                        umma_instr_age,
                        umma_instr_sfb_mb_addr};

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width+$src_sfb_input_info_bit_width-1+1+$group_id_bit_width,":0] d1_instr_info;
gc_den_reg #(",$pc_width+$src_sfb_input_info_bit_width+1+$group_id_bit_width,")
`else
wire [",$src_sfb_input_info_bit_width-1,":0] d1_instr_info;
gc_den_reg #($src_sfb_input_info_bit_width)
`endif
d1_instr_info_reg(
    .out (d1_instr_info), 
    .clk (clk), .reset_(reset_),
    .en  (d0_valid_rise_edge),
    .in  (d0_instr_info)
);

`ifdef VIVANTE_DV_DEBUG
wire [",$pc_width-1,":0] d1_instr_PC_plus_one;
wire [$group_id_bit_width-1:0]                  d1_instr_group_id;
wire                     d1_instr_ppu_id;
`endif
wire [",$entry_id_bit_width-1,":0] d1_instr_entry_id;
wire [",$d_mode_bit_width-1,":0] d1_instr_d_mode;
wire [",$n_size_bit_width-1,":0] d1_instr_n_size;
wire  d1_instr_wg_cnt;
wire [1:0] d1_instr_age;
wire [",$mb_addr_bit_width-1,":0] d1_instr_sfb_mb_addr;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_PC_plus_one,
        d1_instr_group_id,
        d1_instr_ppu_id,
        d1_instr_entry_id,
`else
assign {d1_instr_entry_id,
`endif
        d1_instr_d_mode,
        d1_instr_n_size,
        d1_instr_wg_cnt,
        d1_instr_age,
        d1_instr_sfb_mb_addr} = d1_instr_info;

wire d1_instr_is_d_2x2 = d1_instr_d_mode == D_2X2_F;
";


print "
//read mb stm
wire req_queue_ready;
wire sfb_set_cnt_last;
wire sfb_set_find_oldest_all_zero_0;
wire sfb_set_find_oldest_all_zero_1;
wire sfb_set_find_oldest_all_zero = d1_instr_is_d_2x2 ? (sfb_set_find_oldest_all_zero_0 & sfb_set_find_oldest_all_zero_1) : sfb_set_find_oldest_all_zero_0;
wire [",$sfb_set_id_bit_width-1,":0] sfb_cur_set_id_0;
wire [",$sfb_set_id_bit_width-1,":0] sfb_cur_set_id_1;
wire sfb_set_can_read_flag = (req_queue_ready & (!sfb_set_find_oldest_all_zero));

wire read_start_flag = d1_valid_rise_edge;

wire [1:0] state;
reg  [1:0] state_nxt;

wire idle_state = state == IDLE;
wire read_state = state == READ;
wire wait_state = state == WAIT;
wire done_state = state == DONE;

assign umma_sfb_read_stm_idle = idle_state;
assign umma_sfb_read_src_done = sfb_set_cnt_last;

wire state_en = read_start_flag | read_state | wait_state | sfb_set_cnt_last;

gc_dren_reg #(2, {2'd0})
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
            state_nxt = read_start_flag ? READ : IDLE;
        READ: 
            state_nxt = sfb_set_cnt_last ? IDLE : sfb_set_can_read_flag ? READ : WAIT;
        WAIT:
            state_nxt = sfb_set_can_read_flag ? READ : WAIT;
        default: 
            state_nxt = IDLE;
    endcase
end
";


print "
wire cur_instr_n_le_2 = (d1_instr_n_size <= ${n_size_bit_width}'d2);
wire cur_instr_n_le_3 = (d1_instr_n_size <= ${n_size_bit_width}'d3);
wire cur_instr_n_le_4 = (d1_instr_n_size <= ${n_size_bit_width}'d4);
wire cur_instr_n_le_6 = (d1_instr_n_size <= ${n_size_bit_width}'d6);

wire [",$n_size_bit_width-1,":0] d1_instr_n_size_adj = d1_instr_n_size >> d1_instr_wg_cnt;//2wg Local and Remote use half part
wire [",$n_size_bit_width-1,":0] d1_instr_cur_ppu_column_size = ((|d1_instr_n_size_adj[1:0]) ? ((d1_instr_n_size_adj>>2)+1) : (d1_instr_n_size_adj>>2));
wire [",$n_size_bit_width-1,":0] d1_instr_d_2x2_column_size = d1_instr_cur_ppu_column_size;
wire [",$n_size_bit_width-1,":0] d1_instr_peer_ppu_n_size = cur_instr_n_le_4 ? d1_instr_n_size_adj : (d1_instr_n_size_adj - ((|d1_instr_n_size_adj[1:0]) ? (3'd4 - d1_instr_n_size_adj[1:0]) : 1'b0));
wire [",$n_size_bit_width-1,":0] d1_instr_peer_ppu_column_size = ((|d1_instr_peer_ppu_n_size[1:0]) ? ((d1_instr_peer_ppu_n_size>>2) + 1'b1) : (d1_instr_peer_ppu_n_size>>2)) + ((|d1_instr_n_size_adj[1:0]) & (!cur_instr_n_le_4));
wire [",$n_size_bit_width-1,":0] d1_instr_local_column_size = d1_instr_is_d_2x2 ? d1_instr_d_2x2_column_size : (ppu_id & d1_instr_wg_cnt) ? d1_instr_peer_ppu_column_size : d1_instr_cur_ppu_column_size;
wire [",$n_size_bit_width-1,":0] d1_instr_remote_column_size = d1_instr_is_d_2x2 ? d1_instr_d_2x2_column_size : (d1_instr_wg_cnt ? (ppu_id ? d1_instr_cur_ppu_column_size : d1_instr_peer_ppu_column_size) : ${n_size_bit_width}'d0);

wire d1_sfb_local_start_set_id;
wire d1_sfb_local_start_set_id_nxt = d1_sfb_local_start_set_id + d1_instr_local_column_size[0];

gc_dren_reg #(1, {1'b0})
d1_sfb_local_start_set_id_reg(
    .out (d1_sfb_local_start_set_id), 
    .clk (clk), .reset_(reset_),
    .en  (umma_sfb_read_src_done),
    .in  (d1_sfb_local_start_set_id_nxt)
);

wire d1_sfb_remote_start_set_id;
wire d1_sfb_remote_start_set_id_nxt = d1_sfb_remote_start_set_id + d1_instr_remote_column_size[0];

gc_dren_reg #(1, {1'b0})
d1_sfb_remote_start_set_id_reg(
    .out (d1_sfb_remote_start_set_id), 
    .clk (clk), .reset_(reset_),
    .en  (umma_sfb_read_src_done),
    .in  (d1_sfb_remote_start_set_id_nxt)
);

wire cur_set_is_local = sfb_cur_set_id_0[1] == 1'b0;
wire cur_set_is_remote = d1_instr_is_d_2x2 ? (sfb_cur_set_id_1[1] == 1'b1) : (sfb_cur_set_id_0[1] == 1'b1);

wire [7:0] cur_sfb_local_use_vector_orig = (d1_instr_local_column_size == 4'd1) ? 8'b0000_0001 :
                                           (d1_instr_local_column_size == 4'd2) ? 8'b0000_0011 :
                                           (d1_instr_local_column_size == 4'd3) ? 8'b0000_0111 :
                                           (d1_instr_local_column_size == 4'd4) ? 8'b0000_1111 :
                                           (d1_instr_local_column_size == 4'd5) ? 8'b0001_1111 :
                                           (d1_instr_local_column_size == 4'd6) ? 8'b0011_1111 :
                                           (d1_instr_local_column_size == 4'd7) ? 8'b0111_1111 :
                                           (d1_instr_local_column_size == 4'd8) ? 8'b1111_1111 : 8'b0;

wire [7:0] cur_sfb_local_use_vector_temp;
wire cur_sfb_local_use_vector_temp_shift_en = (read_state & req_queue_ready & (!sfb_set_find_oldest_all_zero_0) & (|cur_sfb_local_use_vector_temp) & cur_set_is_local);
wire [7:0] cur_sfb_local_use_vector_temp_nxt = read_start_flag ? cur_sfb_local_use_vector_orig : cur_sfb_local_use_vector_temp_shift_en ? (cur_sfb_local_use_vector_temp >> 1) : cur_sfb_local_use_vector_temp;
wire cur_sfb_local_use_vector_temp_reg_en = read_start_flag | cur_sfb_local_use_vector_temp_shift_en;

gc_den_reg #(8)
cur_sfb_local_use_vector_temp_reg(
    .out (cur_sfb_local_use_vector_temp), 
    .clk (clk), .reset_(reset_),
    .en  (cur_sfb_local_use_vector_temp_reg_en),
    .in  (cur_sfb_local_use_vector_temp_nxt)
);

wire [",$n_size_bit_width-2-1,":0] sfb_local_read_cnt;
wire sfb_local_read_cnt_last = (sfb_local_read_cnt == d1_instr_local_column_size - 1'd1) & cur_sfb_local_use_vector_temp_shift_en;
wire sfb_local_read_cnt_first = (sfb_local_read_cnt == 'd0) & cur_sfb_local_use_vector_temp_shift_en;
wire [",$n_size_bit_width-2-1,":0] sfb_local_read_cnt_nxt = sfb_local_read_cnt_last ? ",$n_size_bit_width-2-1,"'d0 : cur_sfb_local_use_vector_temp_shift_en ? (sfb_local_read_cnt + 1'b1) : sfb_local_read_cnt;
wire sfb_local_read_cnt_reg_en = sfb_local_read_cnt_last | cur_sfb_local_use_vector_temp_shift_en;
gc_dren_reg #($n_size_bit_width-2, {$n_size_bit_width-2{1'd0}})
sfb_local_read_cnt_reg(
    .out (sfb_local_read_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (sfb_local_read_cnt_reg_en),
    .in  (sfb_local_read_cnt_nxt)
);

wire [4:0] cur_sfb_remote_use_vector_orig = (!d1_instr_wg_cnt) ? 5'b0 :
                                            (d1_instr_remote_column_size == 4'd1) ? 5'b00001 :
                                            (d1_instr_remote_column_size == 4'd2) ? 5'b00011 :
                                            (d1_instr_remote_column_size == 4'd3) ? 5'b00111 :
                                            (d1_instr_remote_column_size == 4'd4) ? 5'b01111 : 
                                            (d1_instr_remote_column_size == 4'd5) ? 5'b11111 : 5'b0;

wire [4:0] cur_sfb_remote_use_vector_temp;
wire cur_sfb_remote_use_vector_temp_shift_en = (read_state & req_queue_ready & (!(d1_instr_is_d_2x2 ? sfb_set_find_oldest_all_zero_1 : sfb_set_find_oldest_all_zero_0)) & 
                                               (|cur_sfb_remote_use_vector_temp) & cur_set_is_remote & d1_instr_wg_cnt);
wire [4:0] cur_sfb_remote_use_vector_temp_nxt = read_start_flag ? cur_sfb_remote_use_vector_orig : cur_sfb_remote_use_vector_temp_shift_en ? (cur_sfb_remote_use_vector_temp >> 1) : cur_sfb_remote_use_vector_temp;
wire cur_sfb_remote_use_vector_temp_reg_en = read_start_flag | cur_sfb_remote_use_vector_temp_shift_en;

gc_den_reg #(5)
cur_sfb_remote_use_vector_reg(
    .out (cur_sfb_remote_use_vector_temp), 
    .clk (clk), .reset_(reset_),
    .en  (cur_sfb_remote_use_vector_temp_reg_en),
    .in  (cur_sfb_remote_use_vector_temp_nxt)
);

wire [",$n_size_bit_width-3-1,":0] sfb_remote_read_cnt;
wire sfb_remote_read_cnt_last = (sfb_remote_read_cnt == d1_instr_remote_column_size - 1'd1) & cur_sfb_remote_use_vector_temp_shift_en;
wire sfb_remote_read_cnt_first = (sfb_remote_read_cnt == 'd0) & cur_sfb_remote_use_vector_temp_shift_en;
wire [",$n_size_bit_width-3-1,":0] sfb_remote_read_cnt_nxt = sfb_remote_read_cnt_last ? ",$n_size_bit_width-3-1,"'d0 : cur_sfb_remote_use_vector_temp_shift_en ? (sfb_remote_read_cnt + 1'b1) : sfb_remote_read_cnt;
wire sfb_remote_read_cnt_reg_en = sfb_remote_read_cnt_last | cur_sfb_remote_use_vector_temp_shift_en;
gc_dren_reg #($n_size_bit_width-3, {$n_size_bit_width-3{1'd0}})
sfb_remote_read_cnt_reg(
    .out (sfb_remote_read_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (sfb_remote_read_cnt_reg_en),
    .in  (sfb_remote_read_cnt_nxt)
);

assign sfb_set_cnt_is_zero = (sfb_remote_read_cnt == 'b0) & (sfb_local_read_cnt == 'b0);

//all column read last
wire [1:0] sfb_read_last_cnt;
wire sfb_local_read_last_cnt_inc = sfb_local_read_cnt_last;
wire sfb_remote_read_last_cnt_inc = sfb_remote_read_cnt_last;
wire [1:0] sfb_read_last_cnt_nxt = sfb_set_cnt_last ? 2'd0 : (sfb_read_last_cnt + sfb_local_read_last_cnt_inc + sfb_remote_read_last_cnt_inc);

wire sfb_read_last_cnt_reg_en = sfb_local_read_last_cnt_inc | sfb_remote_read_last_cnt_inc | sfb_set_cnt_last;

gc_dren_reg #(2, {2'd0})
sfb_read_last_cnt_reg(
    .out (sfb_read_last_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (sfb_read_last_cnt_reg_en), 
    .in  (sfb_read_last_cnt_nxt)
);

assign sfb_set_cnt_last = d1_instr_wg_cnt ? (sfb_read_last_cnt == 2'd2) : sfb_local_read_cnt_last;

wire d1_sfb_local_sel_set_id = d1_sfb_local_start_set_id + sfb_local_read_cnt[0];
wire [",$sfb_set_number/2-1,":0] cur_sfb_local_use_vector;
assign cur_sfb_local_use_vector[0] = (d1_sfb_local_sel_set_id == 1'd0) & cur_sfb_local_use_vector_temp[0];
assign cur_sfb_local_use_vector[1] = (d1_sfb_local_sel_set_id == 1'd1) & cur_sfb_local_use_vector_temp[0];

wire d1_sfb_remote_sel_set_id = d1_sfb_remote_start_set_id + sfb_remote_read_cnt[0];
wire [",$sfb_set_number/2-1,":0] cur_sfb_remote_use_vector;
assign cur_sfb_remote_use_vector[0] = (d1_sfb_remote_sel_set_id == 1'd0) & cur_sfb_remote_use_vector_temp[0];
assign cur_sfb_remote_use_vector[1] = (d1_sfb_remote_sel_set_id == 1'd1) & cur_sfb_remote_use_vector_temp[0];

wire [",$sfb_set_number-1,":0] cur_sfb_use_vector_0 = d1_instr_is_d_2x2 ? {",$sfb_set_number/2,"'d0,cur_sfb_local_use_vector} : {cur_sfb_remote_use_vector,cur_sfb_local_use_vector};
wire [",$sfb_set_number-1,":0] cur_cycle_sfb_can_sel_set_vector_0 = cur_sfb_use_vector_0 & (~umma_instr_sfb_buffer_vector);

AQ_FINDLSB_4 sfb_set_find_oldest_0(
    .in(cur_cycle_sfb_can_sel_set_vector_0),
    .out(sfb_cur_set_id_0),
    .allzero(sfb_set_find_oldest_all_zero_0)
);

wire [",$sfb_set_number-1,":0] cur_sfb_use_vector_1 = {cur_sfb_remote_use_vector,",$sfb_set_number/2,"'d0};//only for d_2x2_f
wire [",$sfb_set_number-1,":0] cur_cycle_sfb_can_sel_set_vector_1 = cur_sfb_use_vector_1 & (~umma_instr_sfb_buffer_vector);

AQ_FINDLSB_4 sfb_set_find_oldest_1(
    .in(cur_cycle_sfb_can_sel_set_vector_1),
    .out(sfb_cur_set_id_1),
    .allzero(sfb_set_find_oldest_all_zero_1)
);

assign sfb_can_sel_set_vector = {cur_sfb_remote_use_vector,cur_sfb_local_use_vector};
";


print "
wire [",$n_size_bit_width-2-1,":0] d1_instr_column_orig_size = (d1_instr_n_size>>2);//floor[n_size/4]
//ppu0, remote after with last local mb address
wire [",$n_size_bit_width-2-1,":0] d1_instr_sfb_ppu0_remote_mb_addr_offset = d1_instr_is_d_2x2 ? sfb_remote_read_cnt : (sfb_remote_read_cnt + (d1_instr_column_orig_size >> 1));
//ppu1, local after with last remote mb address
wire [",$n_size_bit_width-2-1,":0] d1_instr_sfb_ppu1_local_mb_addr_offset = d1_instr_is_d_2x2 ? sfb_local_read_cnt : (sfb_local_read_cnt + (d1_instr_wg_cnt ? (d1_instr_column_orig_size >> 1) : 1'b0));
wire [",$n_size_bit_width-2-1,":0] d1_instr_sfb_local_mb_addr_offset = ppu_id ? d1_instr_sfb_ppu1_local_mb_addr_offset : sfb_local_read_cnt;
wire [",$n_size_bit_width-2-1,":0] d1_instr_sfb_remote_mb_addr_offset = ppu_id ? sfb_remote_read_cnt : d1_instr_sfb_ppu0_remote_mb_addr_offset;
wire [",$mb_column_id_bit_width-1,":0] d1_instr_sfb_local_mb_column_id = d1_instr_sfb_mb_addr[",$mb_column_id_bit_width-1,":0] + d1_instr_sfb_local_mb_addr_offset;
wire [",$mb_column_id_bit_width-1,":0] d1_instr_sfb_remote_mb_column_id = d1_instr_sfb_mb_addr[",$mb_column_id_bit_width-1,":0] + d1_instr_sfb_remote_mb_addr_offset;
wire [",$mb_addr_bit_width-1,":0] d1_instr_sfb_local_mb_addr_adj = {d1_instr_sfb_mb_addr[",$mb_addr_bit_width-1,":",$mb_column_id_bit_width,"],d1_instr_sfb_local_mb_column_id};//per column mb address
wire [",$mb_addr_bit_width-1,":0] d1_instr_sfb_remote_mb_addr_adj = {d1_instr_sfb_mb_addr[",$mb_addr_bit_width-1,":",$mb_column_id_bit_width,"],d1_instr_sfb_remote_mb_column_id};//per column mb address
";

print "
//qppu mask
wire [3:0] d1_instr_qppu_mask;
assign d1_instr_qppu_mask[0] = d1_instr_is_d_2x2 ? (ppu_id ? (!sfb_set_find_oldest_all_zero_1) : (!sfb_set_find_oldest_all_zero_0)) : (!sfb_set_find_oldest_all_zero_0);
assign d1_instr_qppu_mask[1] = d1_instr_is_d_2x2 ? (ppu_id ? (!sfb_set_find_oldest_all_zero_1) : (!sfb_set_find_oldest_all_zero_0)) : (!sfb_set_find_oldest_all_zero_0);
assign d1_instr_qppu_mask[2] = d1_instr_is_d_2x2 ? (ppu_id ? (!sfb_set_find_oldest_all_zero_0) : (!sfb_set_find_oldest_all_zero_1)) : (!sfb_set_find_oldest_all_zero_0);
assign d1_instr_qppu_mask[3] = d1_instr_is_d_2x2 ? (ppu_id ? (!sfb_set_find_oldest_all_zero_0) : (!sfb_set_find_oldest_all_zero_1)) : (!sfb_set_find_oldest_all_zero_0);
";

print "
wire d1_cur_instr_2wg_n_le_4 = d1_instr_wg_cnt & (d1_instr_n_size <= ${n_size_bit_width}'d4);
wire [1:0] d1_cur_instr_ppu_first_column_uop_num = d1_instr_wg_cnt ? (cur_instr_n_le_6 ? d1_instr_n_size_adj[1:0] : 2'd0) : (cur_instr_n_le_3 ? d1_instr_n_size_adj[1:0] : 2'd0);
wire [1:0] d1_cur_instr_peer_first_column_uop_num = d1_instr_is_d_2x2 ? (cur_instr_n_le_6 ? d1_instr_n_size_adj[1:0] : 2'd0) : (cur_instr_n_le_2 ? 2'd1 : (3'd4 - d1_instr_n_size_adj[1:0]));

wire [1:0] d1_cur_instr_ppu_last_column_uop_num = d1_instr_n_size_adj[1:0];
wire [1:0] d1_cur_instr_peer_last_column_uop_num = d1_instr_is_d_2x2 ? d1_instr_n_size_adj[1:0] : d1_instr_peer_ppu_n_size[1:0];

wire [1:0] d1_cur_instr_local_last_column_uop_num = (d1_instr_wg_cnt & ppu_id) ? d1_cur_instr_peer_last_column_uop_num : d1_cur_instr_ppu_last_column_uop_num;
wire [1:0] d1_cur_instr_local_first_column_uop_num = (d1_instr_wg_cnt & ppu_id) ? d1_cur_instr_peer_first_column_uop_num : d1_cur_instr_ppu_first_column_uop_num;

wire [1:0] d1_cur_instr_remote_last_column_uop_num = ppu_id ? d1_cur_instr_ppu_last_column_uop_num : d1_cur_instr_peer_last_column_uop_num;
wire [1:0] d1_cur_instr_remote_first_column_uop_num = ppu_id ? d1_cur_instr_ppu_first_column_uop_num : d1_cur_instr_peer_first_column_uop_num;

wire [3:0] d1_cur_instr_local_last_column_vector = (d1_cur_instr_local_last_column_uop_num == 2'd3) ? 4'b0111 :
                                                   (d1_cur_instr_local_last_column_uop_num == 2'd2) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0011 : (ppu_id ? 4'b1100 : 4'b0011)) : 4'b0011) :
                                                   (d1_cur_instr_local_last_column_uop_num == 2'd1) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0001 : (ppu_id ? 4'b0010 : 4'b0001)) : 4'b0001) : 4'b1111;

wire [3:0] d1_cur_instr_local_first_column_vector = (d1_cur_instr_local_first_column_uop_num == 2'd3) ? 4'b1110 :
                                                    (d1_cur_instr_local_first_column_uop_num == 2'd2) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0011 : (ppu_id ? 4'b1100 : 4'b0011)) : 4'b1100) :
                                                    (d1_cur_instr_local_first_column_uop_num == 2'd1) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0001 : (ppu_id ? 4'b0010 : 4'b0001)) : 4'b1000) : 4'b1111;

wire [3:0] d1_cur_instr_remote_last_column_vector = (d1_cur_instr_remote_last_column_uop_num == 2'd3) ? 4'b0111 :
                                                    (d1_cur_instr_remote_last_column_uop_num == 2'd2) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0011 : (ppu_id ? 4'b0011 : 4'b1100)) : 4'b0011) :
                                                    (d1_cur_instr_remote_last_column_uop_num == 2'd1) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0001 : (ppu_id ? 4'b0001 : 4'b0010)) : 4'b0001) : 4'b1111;

wire [3:0] d1_cur_instr_remote_first_column_vector = (d1_cur_instr_remote_first_column_uop_num == 2'd3) ? 4'b1110 :
                                                     (d1_cur_instr_remote_first_column_uop_num == 2'd2) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0011 : (ppu_id ? 4'b0011 : 4'b1100)) : 4'b1100) :
                                                     (d1_cur_instr_remote_first_column_uop_num == 2'd1) ? (d1_cur_instr_2wg_n_le_4 ? (d1_instr_is_d_2x2 ? 4'b0001 : (ppu_id ? 4'b0001 : 4'b0010)) : 4'b1000) : 4'b1111;

wire [",$sfb_set_id_bit_width-1,":0] check_local_set_id = sfb_cur_set_id_0;
wire [",$sfb_set_id_bit_width-1,":0] check_remote_set_id = d1_instr_is_d_2x2 ? sfb_cur_set_id_1 : sfb_cur_set_id_0;
wire check_local_valid = (!sfb_set_find_oldest_all_zero_0);
wire check_remote_valid = d1_instr_is_d_2x2 ? (!sfb_set_find_oldest_all_zero_1) : (!sfb_set_find_oldest_all_zero_0);
wire [",4*$sfb_set_number-1,":0] cur_set_buffer_vector;
assign cur_set_buffer_vector[4*1-1:0*4] = {4{(check_local_set_id == ${sfb_set_id_bit_width}'d0) & check_local_valid}} & (sfb_local_read_cnt_last ? d1_cur_instr_local_last_column_vector : 
                                                                         sfb_local_read_cnt_first ? d1_cur_instr_local_first_column_vector : 4'b1111);
assign cur_set_buffer_vector[4*2-1:1*4] = {4{(check_local_set_id == ${sfb_set_id_bit_width}'d1) & check_local_valid}} & (sfb_local_read_cnt_last ? d1_cur_instr_local_last_column_vector :  
                                                                         sfb_local_read_cnt_first ? d1_cur_instr_local_first_column_vector : 4'b1111);
assign cur_set_buffer_vector[4*3-1:2*4] = {4{(check_remote_set_id == ${sfb_set_id_bit_width}'d2) & check_remote_valid}} & (sfb_remote_read_cnt_last ? d1_cur_instr_remote_last_column_vector :  
                                                                         sfb_remote_read_cnt_first ? d1_cur_instr_remote_first_column_vector : 4'b1111);
assign cur_set_buffer_vector[4*4-1:3*4] = {4{(check_remote_set_id == ${sfb_set_id_bit_width}'d3) & check_remote_valid}} & (sfb_remote_read_cnt_last ? d1_cur_instr_remote_last_column_vector :  
                                                                         sfb_remote_read_cnt_first ? d1_cur_instr_remote_first_column_vector : 4'b1111);

wire qppu_0_set_read_last = d1_instr_wg_cnt ? (ppu_id ? sfb_remote_read_cnt_last : sfb_local_read_cnt_last) : sfb_local_read_cnt_last;
wire qppu_1_set_read_last = d1_instr_wg_cnt ? (ppu_id ? sfb_remote_read_cnt_last : sfb_local_read_cnt_last) : sfb_local_read_cnt_last;
wire qppu_2_set_read_last = d1_instr_wg_cnt ? (ppu_id ? sfb_local_read_cnt_last : sfb_remote_read_cnt_last) : sfb_local_read_cnt_last;
wire qppu_3_set_read_last = d1_instr_wg_cnt ? (ppu_id ? sfb_local_read_cnt_last : sfb_remote_read_cnt_last) : sfb_local_read_cnt_last;

wire d1_sfb_req_valid = read_state & req_queue_ready & (!sfb_set_find_oldest_all_zero);

wire credit_fifo_local_ready;
wire qppu_set_read_req_fifo_full;
wire d1_sfb_req_fifo_full;
wire d1_sfb_req_fifo_empty;
wire d1_sfb_req_fifo_push = d1_sfb_req_valid & (!d1_sfb_req_fifo_full);
wire d1_sfb_req_fifo_pop = (~d1_sfb_req_fifo_empty) & credit_fifo_local_ready;
assign req_queue_ready = (!d1_sfb_req_fifo_full) & (!qppu_set_read_req_fifo_full);

wire [1:0] d2_instr_age;
wire [1:0] d2_sfb_cur_set_id_0;
wire [1:0] d2_sfb_cur_set_id_1;
wire [",$mb_addr_bit_width-1,":0] d2_instr_sfb_local_mb_addr_adj;
wire [",$mb_addr_bit_width-1,":0] d2_instr_sfb_remote_mb_addr_adj;
wire [",$entry_id_bit_width-1,":0] d2_instr_entry_id;
wire d2_instr_is_d_2x2;
wire [3:0] d2_instr_qppu_mask;
wire d2_instr_wg_cnt;
`ifdef VIVANTE_DV_DEBUG
wire d1_sfb_req_input_ppu_id = d1_instr_ppu_id;
wire [1:0] d1_sfb_req_input_qppu_id = d1_instr_group_id[5:4];
wire [$group_number_bit_width-1:0] d1_sfb_req_input_sg_num = d1_instr_group_id[3:0];
`endif

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d2_sfb_req_output_PC_plus_one;
wire d2_sfb_req_input_ppu_id;
wire [1:0] d2_sfb_req_input_qppu_id;
wire [$group_number_bit_width-1:0] d2_sfb_req_input_sg_num;
wire [",$pc_width+2+2+2+3*$mb_addr_bit_width+$entry_id_bit_width+1+4+1+1+$group_id_bit_width,"-1:0] sfb_rd_req_fifo_input_info;
wire [",$pc_width+2+2+2+3*$mb_addr_bit_width+$entry_id_bit_width+1+4+1+1+$group_id_bit_width,"-1:0] sfb_rd_req_fifo_output_info;
`else
wire [",2+2+2+2*$mb_addr_bit_width+$entry_id_bit_width+1+4+1,"-1:0] sfb_rd_req_fifo_input_info;
wire [",2+2+2+2*$mb_addr_bit_width+$entry_id_bit_width+1+4+1,"-1:0] sfb_rd_req_fifo_output_info;
`endif

`ifdef VIVANTE_DV_DEBUG
assign sfb_rd_req_fifo_input_info = {d1_instr_PC_plus_one,
                                     d1_instr_age,
                                     d1_sfb_req_input_ppu_id,
                                     d1_sfb_req_input_qppu_id,
                                     d1_sfb_req_input_sg_num,
                                     d1_instr_sfb_mb_addr,
`else
assign sfb_rd_req_fifo_input_info = {d1_instr_age,
`endif
                                     sfb_cur_set_id_0,
                                     sfb_cur_set_id_1,
                                     d1_instr_sfb_local_mb_addr_adj,
                                     d1_instr_sfb_remote_mb_addr_adj,
                                     d1_instr_entry_id,
                                     d1_instr_is_d_2x2,
                                     d1_instr_qppu_mask,
                                     d1_instr_wg_cnt};

`ifdef VIVANTE_DV_DEBUG
wire [$mb_addr_bit_width-1:0] d2_instr_sfb_mb_addr;
assign {d2_sfb_req_output_PC_plus_one,
        d2_instr_age,
        d2_sfb_req_input_ppu_id,
        d2_sfb_req_input_qppu_id,
        d2_sfb_req_input_sg_num,
        d2_instr_sfb_mb_addr,
`else
assign {d2_instr_age,
`endif
        d2_sfb_cur_set_id_0,
        d2_sfb_cur_set_id_1,
        d2_instr_sfb_local_mb_addr_adj,
        d2_instr_sfb_remote_mb_addr_adj,
        d2_instr_entry_id,
        d2_instr_is_d_2x2,
        d2_instr_qppu_mask,
        d2_instr_wg_cnt} = sfb_rd_req_fifo_output_info;

`ifdef VIVANTE_DV_DEBUG
AQ_fifo_flopped #(.DWIDTH($pc_width+2+2+2+3*$mb_addr_bit_width+$entry_id_bit_width+1+4+1+1+$group_id_bit_width),.DEPTH(4))
`else
AQ_fifo_flopped #(.DWIDTH(2+2+2+2*$mb_addr_bit_width+$entry_id_bit_width+1+4+1),.DEPTH(4))
`endif
d1_sfb_rd_req_fifo (.clk(clk),.reset_(reset_),
            .push    (d1_sfb_req_fifo_push),
            .inData  (sfb_rd_req_fifo_input_info),
            .pop     (d1_sfb_req_fifo_pop),
            .outData (sfb_rd_req_fifo_output_info),
            .full    (d1_sfb_req_fifo_full),
            .empty   (d1_sfb_req_fifo_empty),
            .halfFull(),
            .idle    ());
";

foreach my $wg (qw(one two)) {
foreach my $qppu (0..3) {
print "
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_full;
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_empty;
";
if (${wg} eq 'one') {
print "
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_push = d1_sfb_req_valid & (!d1_instr_wg_cnt) & d1_instr_qppu_mask[${qppu}] & (!${wg}_wg_qppu_${qppu}_set_read_req_fifo_full);
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_pop = qppu2ppu_${qppu}_req_umma_sfb_rd_done & (!qppu2ppu_${qppu}_req_umma_sfb_rd_done_wg_cnt) & (!${wg}_wg_qppu_${qppu}_set_read_req_fifo_empty);";
}else {
print "
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_push = d1_sfb_req_valid & d1_instr_wg_cnt & d1_instr_qppu_mask[${qppu}] & (!${wg}_wg_qppu_${qppu}_set_read_req_fifo_full);
wire ${wg}_wg_qppu_${qppu}_set_read_req_fifo_pop = qppu2ppu_${qppu}_req_umma_sfb_rd_done & qppu2ppu_${qppu}_req_umma_sfb_rd_done_wg_cnt & (!${wg}_wg_qppu_${qppu}_set_read_req_fifo_empty);";
}
print "
wire ${wg}_wg_qppu_${qppu}_set_read_done_last;

AQ_fifo_flopped #(.DWIDTH(1),.DEPTH(8))
${wg}_wg_qppu_${qppu}_set_read_req_fifo (.clk(clk),.reset_(reset_),
            .push    (${wg}_wg_qppu_${qppu}_set_read_req_fifo_push),
            .inData  (qppu_${qppu}_set_read_last),
            .pop     (${wg}_wg_qppu_${qppu}_set_read_req_fifo_pop),
            .outData (${wg}_wg_qppu_${qppu}_set_read_done_last),
            .full    (${wg}_wg_qppu_${qppu}_set_read_req_fifo_full),
            .empty   (${wg}_wg_qppu_${qppu}_set_read_req_fifo_empty),
            .halfFull(),
            .idle    ());

wire [${done_cnt_bit_width}-1:0] ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu};
wire ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_inc = ${wg}_wg_qppu_${qppu}_set_read_req_fifo_pop & ${wg}_wg_qppu_${qppu}_set_read_done_last;
wire [${done_cnt_bit_width}-1:0] ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_nxt = ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu} + ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_inc - ${wg}_wg_umma_inst_sfb_rd_mb_done;
wire ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_reg_en = ${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_inc | ${wg}_wg_umma_inst_sfb_rd_mb_done;

gc_dren_reg #(${done_cnt_bit_width}, {${done_cnt_bit_width}'b0})
${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_reg(
    .out (${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}), 
    .clk (clk), .reset_(reset_),
    .en  (${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_reg_en),
    .in  (${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_nxt)
);

`ifdef ASSERT_ON
${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_overflow : assert property (@(posedge clk) disable iff (!reset_) ((&${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}) |-> (!${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_inc)));
${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu}_underflow : assert property (@(posedge clk) disable iff (!reset_) ((~(|${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_${qppu})) |-> (!${wg}_wg_umma_inst_sfb_rd_mb_done)));
`endif
";
}
print "
assign ${wg}_wg_umma_inst_sfb_rd_mb_done = (|${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_0) & 
                                        (|${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_1) & 
                                        (|${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_2) & 
                                        (|${wg}_wg_umma_inst_sfb_rd_mb_last_cnt_3) ;
";
}

print "
assign qppu_set_read_req_fifo_full = one_wg_qppu_0_set_read_req_fifo_full | one_wg_qppu_1_set_read_req_fifo_full | one_wg_qppu_2_set_read_req_fifo_full | one_wg_qppu_3_set_read_req_fifo_full |
                                     two_wg_qppu_0_set_read_req_fifo_full | two_wg_qppu_1_set_read_req_fifo_full | two_wg_qppu_2_set_read_req_fifo_full | two_wg_qppu_3_set_read_req_fifo_full ;
";

foreach my $qppu (0..3){
print "
wire ppu2qppu_${qppu}_rd_sfb_valid = d1_sfb_req_fifo_pop & d2_instr_qppu_mask[${qppu}];
ppu2qppu_req_umma_sfb_t ppu2qppu_${qppu}_rd_sfb_info;
assign ppu2qppu_${qppu}_rd_sfb_info.age = d2_instr_age;
assign ppu2qppu_${qppu}_rd_sfb_info.entry_id = d2_instr_entry_id;
`ifdef VIVANTE_DV_DEBUG
assign ppu2qppu_${qppu}_rd_sfb_info.PC_plus_one = d2_sfb_req_output_PC_plus_one;
`endif
";
}

print "
assign ppu2qppu_0_rd_sfb_info.set_id = d2_instr_is_d_2x2 ? (ppu_id ? d2_sfb_cur_set_id_1 : d2_sfb_cur_set_id_0) : d2_sfb_cur_set_id_0;
assign ppu2qppu_1_rd_sfb_info.set_id = d2_instr_is_d_2x2 ? (ppu_id ? d2_sfb_cur_set_id_1 : d2_sfb_cur_set_id_0) : d2_sfb_cur_set_id_0;
assign ppu2qppu_2_rd_sfb_info.set_id = d2_instr_is_d_2x2 ? (ppu_id ? d2_sfb_cur_set_id_0 : d2_sfb_cur_set_id_1) : d2_sfb_cur_set_id_0;
assign ppu2qppu_3_rd_sfb_info.set_id = d2_instr_is_d_2x2 ? (ppu_id ? d2_sfb_cur_set_id_0 : d2_sfb_cur_set_id_1) : d2_sfb_cur_set_id_0;

wire [$mb_addr_bit_width-1:0] d2_instr_sfb_mb_addr_adj = d2_sfb_cur_set_id_0[1] ? d2_instr_sfb_remote_mb_addr_adj : d2_instr_sfb_local_mb_addr_adj;

assign ppu2qppu_0_rd_sfb_info.mb_address = d2_instr_is_d_2x2 ? (ppu_id ? d2_instr_sfb_remote_mb_addr_adj : d2_instr_sfb_local_mb_addr_adj) : d2_instr_sfb_mb_addr_adj;
assign ppu2qppu_1_rd_sfb_info.mb_address = d2_instr_is_d_2x2 ? (ppu_id ? d2_instr_sfb_remote_mb_addr_adj : d2_instr_sfb_local_mb_addr_adj) : d2_instr_sfb_mb_addr_adj;
assign ppu2qppu_2_rd_sfb_info.mb_address = d2_instr_is_d_2x2 ? (ppu_id ? d2_instr_sfb_local_mb_addr_adj : d2_instr_sfb_remote_mb_addr_adj) : d2_instr_sfb_mb_addr_adj;
assign ppu2qppu_3_rd_sfb_info.mb_address = d2_instr_is_d_2x2 ? (ppu_id ? d2_instr_sfb_local_mb_addr_adj : d2_instr_sfb_remote_mb_addr_adj) : d2_instr_sfb_mb_addr_adj;
";


foreach my $qppu (0..3) {
print "
wire ppu2qppu_${qppu}_rd_sfb_local_ready;
wire ppu2qppu_${qppu}_rd_sfb_credit_fifo_idle;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ppu2qppu_${qppu}_req_umma_sfb_PC_plus_one_temp = d2_sfb_req_output_PC_plus_one;
assign ppu2qppu_${qppu}_rd_sfb_info.ppu_id = d2_sfb_req_input_ppu_id;
assign ppu2qppu_${qppu}_rd_sfb_info.qppu_id = d2_sfb_req_input_qppu_id;
assign ppu2qppu_${qppu}_rd_sfb_info.sg_num = d2_sfb_req_input_sg_num;
assign ppu2qppu_${qppu}_rd_sfb_info.mb_address_orig = d2_instr_sfb_mb_addr;
`endif

/*gc_credit_tx_ifc AUTO_TEMPLATE(
    //output
    .idle                 (ppu2qppu_${qppu}_rd_sfb_credit_fifo_idle),
    .outputRdy            (),
    .remote_valid         (ppu2qppu_${qppu}_req_umma_sfb_valid),
    .ready_local          (ppu2qppu_${qppu}_rd_sfb_local_ready),
    //input
    .remote_taken         (ppu2qppu_${qppu}_req_umma_sfb_taken),
    .local_valid          (ppu2qppu_${qppu}_rd_sfb_valid), 
    .BlockInterfaces      (1'b0),
    );
*/
gc_credit_tx_ifc #(
    `ifdef VIVANTE_DV_DEBUG
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_sfb_t)+$pc_width), 
    `else
    .DATAWIDTH    (\$bits\(ppu2qppu_req_umma_sfb_t)), 
    `endif
    .NUM_CREDITS  (PPU2QPPU_MMA_REQ_CREDIT_NUM+$ppumma2qppumma_retiming))
ppu2qppu_${qppu}_rd_sfb_credit_fifo(
    `ifdef VIVANTE_DV_DEBUG
    .remote_data          ({ppu2qppu_${qppu}_req_umma_sfb_PC_plus_one,ppu2qppu_${qppu}_req_umma_sfb_pkt}),
    .local_data           ({ppu2qppu_${qppu}_req_umma_sfb_PC_plus_one_temp,ppu2qppu_${qppu}_rd_sfb_info}),
    `else
    .remote_data          (ppu2qppu_${qppu}_req_umma_sfb_pkt),
    .local_data           (ppu2qppu_${qppu}_rd_sfb_info),
    `endif
/*AUTOINST*/);
";
}

print "
assign credit_fifo_local_ready = ppu2qppu_0_rd_sfb_local_ready & ppu2qppu_1_rd_sfb_local_ready & ppu2qppu_2_rd_sfb_local_ready & ppu2qppu_3_rd_sfb_local_ready ;
";



print "
assign umma_sfb_info_valid = d1_valid_rise_edge;
assign umma_sfb_local_start_column_id = d1_sfb_local_start_set_id;
assign umma_sfb_remote_start_column_id = d1_sfb_remote_start_set_id;
assign umma_sfb_entry_id = d1_instr_entry_id;

assign umma_sfb_selected_valid = d1_valid_rise_edge;

assign umma_sfb_per_set_valid = d1_sfb_req_fifo_push;//each req update once
assign umma_sfb_per_set_buffer_vector = cur_set_buffer_vector;
assign umma_sfb_per_set_entry_id = d1_instr_entry_id;

assign sfb_read_ctrl_idle = ppu2qppu_0_rd_sfb_credit_fifo_idle & 
                            ppu2qppu_1_rd_sfb_credit_fifo_idle &
                            ppu2qppu_2_rd_sfb_credit_fifo_idle &
                            ppu2qppu_3_rd_sfb_credit_fifo_idle & 
                            d1_sfb_req_fifo_empty & 
                            (~(|umma_instr_sfb_buffer_vector)) &
                            idle_state;

assign sfb_req_queue_ready = req_queue_ready;
assign sfb_state = state;
assign sfb_req_fifo_empty = d1_sfb_req_fifo_empty;
assign sfb_credit_fifo_local_ready = credit_fifo_local_ready;
";


print "
`ifdef ASSERT_ON
sfb_read_mb_fsm_idle : cover property (@(posedge clk) idle_state);
sfb_read_mb_fsm_done : cover property (@(posedge clk) done_state);
sfb_read_mb_fsm_read : cover property (@(posedge clk) read_state);
sfb_read_mb_fsm_wait : cover property (@(posedge clk) wait_state);

sfb_read_mb_fsm_idle_to_read : cover property (@(posedge clk) idle_state |=> read_state);
sfb_read_mb_fsm_idle_to_wait : cover property (@(posedge clk) idle_state |=> wait_state);
sfb_read_mb_fsm_idle_to_idle : cover property (@(posedge clk) idle_state |=> idle_state);
sfb_read_mb_fsm_read_to_wait : cover property (@(posedge clk) read_state |=> wait_state);
sfb_read_mb_fsm_read_to_done : cover property (@(posedge clk) read_state |=> done_state);
sfb_read_mb_fsm_read_to_read : cover property (@(posedge clk) read_state |=> read_state);
sfb_read_mb_fsm_wait_to_wait : cover property (@(posedge clk) wait_state |=> wait_state);
sfb_read_mb_fsm_done_to_idle : cover property (@(posedge clk) done_state |=> idle_state);


`endif
";


print "
endmodule
";

print Standard_Footer();

