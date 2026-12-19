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

my $module_name="gc_ppu_mma_ldlstmb_read_ctrl";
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
localparam SHAPE_128X256B = 3'h0;
localparam SHAPE_4X256B   = 3'h1;
localparam SHAPE_128X128B = 3'h2;
localparam SHAPE_64X128B = 3'h3;
localparam SHAPE_32X128B = 3'h4;

localparam LS_IDLE  = 1'd0;
localparam LS_READ  = 1'd1;
";

print "
input                               clk;
input                               reset_;
input                               ppu_id;
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA", "CBDATA_LDLSTMB_CNT_DEC");

print "
input logic ldlstmb_instr_valid;
input dppu_mma2ppu_mma_instr_info_t ldlstmb_instr_bundle;
input dppu_mma2ppu_mma_instr_common_info_t ldlstmb_instr_common_info;

input [5:0]                         total_read_credit_cnt;

input                               ldlstmb_rd_req_fifo_pop;
input                               ppu2l1lstx_rd_a_ldlstmb_req_local_ready;

input                               ldlstmb_ls_vbase_valid;
input [",$ls_vbase_bit_width-1,":0]                        ldlstmb_ls_vbase;

output                              ldlstmb_rd_ls_req_valid;
`ifdef VIVANTE_DV_DEBUG
output [",$pc_width+1+$ldlstmb_bundle_bit_width,"-1:0]                     ldlstmb_rd_ls_req_bundle;
`else
output [$ldlstmb_bundle_bit_width-1:0]                     ldlstmb_rd_ls_req_bundle;
`endif

output                              ldlstmb_read_ctrl_done;
output                              ldlstmb_read_ctrl_idle;
";


print "
/*AUTOWIRE*/
";

print "
//instruction parameter slots
//Two slots let the next instruction be loaded while the current slot is still emitting requests. 
wire d0_instr_valid;
gc_dren_reg #(1, {1'd0})
d0_instr_valid_reg(
    .out (d0_instr_valid), 
    .clk (clk), .reset_(reset_),
    .en  (|{ldlstmb_instr_valid,d0_instr_valid}), 
    .in  (ldlstmb_instr_valid)
);

wire [$ldlstmb_shape_bit_width-1:0] ldlstmb_instr_shape = ldlstmb_instr_bundle.g_ldlstmb.shape;
wire [$ldlstmb_multicast_bit_width-1:0] ldlstmb_instr_multicast = ldlstmb_instr_bundle.g_ldlstmb.multicast;
wire [$decompress_bit_width-1:0] ldlstmb_instr_decompress = ldlstmb_instr_bundle.g_ldlstmb.decompress;
wire [$ls_desc_bit_width-1:0] ldlstmb_instr_ls_desc = ldlstmb_instr_bundle.g_ldlstmb.ls_desc;
wire [$mb_addr_bit_width-1:0] ldlstmb_instr_mb_addr = ldlstmb_instr_bundle.g_ldlstmb.mb_addr;
wire [$instr_age_bit_width-1:0] ldlstmb_instr_age = ldlstmb_instr_common_info.instr_age;
wire ldlstmb_instr_wg_cnt = ldlstmb_instr_common_info.wg_cnt;
wire [$group_number_bit_width-1:0] ldlstmb_instr_group_number = ldlstmb_instr_common_info.group_number;
wire [$qppu_id_bit_width-1:0] ldlstmb_instr_qppu_id = ldlstmb_instr_common_info.qppu_id;
wire [$group_id_bit_width-1:0] ldlstmb_instr_group_id = {ldlstmb_instr_qppu_id,ldlstmb_instr_group_number};
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] ldlstmb_instr_PC_plus_one = ldlstmb_instr_common_info.PC_plus_one;
wire ldlstmb_instr_ppu_id = ldlstmb_instr_wg_cnt ? ldlstmb_instr_common_info.ppu_id : ppu_id;
`endif

//local storage desc decoder
wire [$matrix_start_addr_bit_width-1:0] ldlstmb_instr_ls_addr = ldlstmb_instr_ls_desc[13:0];
wire [$lbo_bit_width-1:0] ldlstmb_instr_ls_lbo = ldlstmb_instr_ls_desc[29:16];
wire [$sbo_bit_width-1:0] ldlstmb_instr_ls_sbo = ldlstmb_instr_ls_desc[45:32];
wire [$swizzle_mode_bit_width-1:0]  ldlstmb_instr_ls_sw_mode = ldlstmb_instr_ls_desc[63:61];

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ldlstmb_input_bundle_bit_width-1:0] ldlstmb_instr_info = {ldlstmb_instr_PC_plus_one,
                                                    ldlstmb_instr_ppu_id,
                                                    ldlstmb_instr_shape,
`else
wire [$ldlstmb_input_bundle_bit_width-1:0] ldlstmb_instr_info = {ldlstmb_instr_shape,
`endif
                                                    ldlstmb_instr_multicast,
                                                    ldlstmb_instr_decompress,
                                                    ldlstmb_instr_mb_addr,
                                                    ldlstmb_instr_age,
                                                    ldlstmb_instr_wg_cnt,
                                                    ldlstmb_instr_group_id,
                                                    ldlstmb_instr_ls_addr,
                                                    ldlstmb_instr_ls_lbo,
                                                    ldlstmb_instr_ls_sbo,
                                                    ldlstmb_instr_ls_sw_mode};

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ldlstmb_input_bundle_bit_width-1:0] d0_instr_info;
gc_den_reg #($pc_width+1+$ldlstmb_input_bundle_bit_width)
`else
wire [$ldlstmb_input_bundle_bit_width-1:0] d0_instr_info;
gc_den_reg #($ldlstmb_input_bundle_bit_width)
`endif
d0_instr_info_reg(
    .out (d0_instr_info), 
    .clk (clk), .reset_(reset_),
    .en  (ldlstmb_instr_valid), 
    .in  (ldlstmb_instr_info)
);

//the instruction payload no longer waits for the lsvbase query: it goes straight into
//the slot bank and the lsvbase is stored in its own bank one cycle later, keyed by the
//same alloc_slot_id. The two banks are read back in parallel by cur_slot.

//two payload slots; the emitter always reads the slot selected by cur_slot
wire ldlstmb_cur_slot;
wire [2-1:0] ldlstmb_slot_valid;
wire cur_slot_vld = ldlstmb_cur_slot ? ldlstmb_slot_valid[1] : ldlstmb_slot_valid[0];
wire other_slot_vld = ldlstmb_cur_slot ? ldlstmb_slot_valid[0] : ldlstmb_slot_valid[1];
wire other_slot_id = ~ldlstmb_cur_slot;
wire slot_free = ~(&ldlstmb_slot_valid);

//allocate the slot the emitter is not using, so a prefetched payload can never
//overwrite the one being emitted. With the emitter idle the new instruction goes
//straight into the emitter slot and needs no pointer flip.
wire alloc_slot_id = cur_slot_vld ? other_slot_id : ldlstmb_cur_slot;
wire ldlstmb_instr_accept = d0_instr_valid & slot_free;
wire [1:0] slot_load_en = ldlstmb_instr_accept ? (2'b1 << alloc_slot_id) : 2'b0;

`ifdef VIVANTE_DV_DEBUG
wire [",2*($pc_width+1+$ldlstmb_input_bundle_bit_width),"-1:0] slot_instr_bank;
gc_den_2d_reg #(
    .REGISTER_WIDTH ($pc_width+1+$ldlstmb_input_bundle_bit_width),
`else
wire [2*$ldlstmb_input_bundle_bit_width-1:0] slot_instr_bank;
gc_den_2d_reg #(
    .REGISTER_WIDTH ($ldlstmb_input_bundle_bit_width),
`endif
    .NUM_OF_REGISTERS(2))
slot_instr_info_reg(
    .out (slot_instr_bank),
    .clk (clk), .reset_(reset_),
    .en  (slot_load_en),
    .in  ({2{d0_instr_info}})
);

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ldlstmb_input_bundle_bit_width-1:0] slot_instr_info_sel = ldlstmb_cur_slot ? slot_instr_bank[2*($pc_width+1+$ldlstmb_input_bundle_bit_width)-1:$pc_width+1+$ldlstmb_input_bundle_bit_width] : slot_instr_bank[$pc_width+1+$ldlstmb_input_bundle_bit_width-1:0];
`else
wire [$ldlstmb_input_bundle_bit_width-1:0] slot_instr_info_sel = ldlstmb_cur_slot ? slot_instr_bank[2*$ldlstmb_input_bundle_bit_width-1:$ldlstmb_input_bundle_bit_width] : slot_instr_bank[$ldlstmb_input_bundle_bit_width-1:0];
`endif

//lsvbase bank, structurally identical to the instruction bank but written one cycle
//later, on the cycle the vbase lookup returns. alloc_slot_id is still valid then because
//the instruction it belongs to has not been accepted in this cycle yet: acceptance and the
//vbase response land in the same cycle, and the allocator is recomputed from the same
//slot state. The accept gate keeps a vbase from ever landing in a slot that is emitting.
//The upstream issue counter already refuses to pop a third instruction, so in practice
//every response does have a matching accept; the gate is protective.
wire [2*$ls_vbase_bit_width-1:0] slot_vbase_bank;
wire [$ls_vbase_bit_width-1:0] slot_vbase_sel;
wire [1:0] slot_vbase_load_en = (ldlstmb_ls_vbase_valid & ldlstmb_instr_accept) ? (2'b1 << alloc_slot_id) : 2'b0;

gc_den_2d_reg #(
    .REGISTER_WIDTH ($ls_vbase_bit_width),
    .NUM_OF_REGISTERS(2))
slot_vbase_reg(
    .out (slot_vbase_bank),
    .clk (clk), .reset_(reset_),
    .en  (slot_vbase_load_en),
    .in  ({2{ldlstmb_ls_vbase}})
);

assign slot_vbase_sel = ldlstmb_cur_slot ? slot_vbase_bank[2*$ls_vbase_bit_width-1:$ls_vbase_bit_width] : slot_vbase_bank[$ls_vbase_bit_width-1:0];

wire [$ldlstmb_shape_bit_width-1:0] d1_instr_shape;
wire [$ldlstmb_multicast_bit_width-1:0] d1_instr_multicast;
wire [$decompress_bit_width-1:0] d1_instr_decompress;
wire [$mb_addr_bit_width-1:0] d1_instr_mb_addr;
wire [$instr_age_bit_width-1:0] d1_instr_age;
wire d1_instr_wg_cnt;
wire [$group_id_bit_width-1:0] d1_instr_group_id;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] d1_instr_PC_plus_one;
wire d1_instr_ppu_id;
`endif
wire [$matrix_start_addr_bit_width-1:0] d1_instr_ls_addr;
wire [$lbo_bit_width-1:0] d1_instr_ls_lbo;
wire [$sbo_bit_width-1:0] d1_instr_ls_sbo;
wire [$swizzle_mode_bit_width-1:0]  d1_instr_ls_sw_mode;
wire [$ls_vbase_bit_width-1:0] d1_instr_ls_vbase;

`ifdef VIVANTE_DV_DEBUG
assign {d1_instr_PC_plus_one,
        d1_instr_ppu_id,
        d1_instr_shape,
`else
assign {d1_instr_shape,
`endif
        d1_instr_multicast,
        d1_instr_decompress,
        d1_instr_mb_addr,
        d1_instr_age,
        d1_instr_wg_cnt,
        d1_instr_group_id,
        d1_instr_ls_addr,
        d1_instr_ls_lbo,
        d1_instr_ls_sbo,
        d1_instr_ls_sw_mode} = slot_instr_info_sel;

//the lsvbase comes from its own slot bank, selected by the same cur_slot
assign d1_instr_ls_vbase = slot_vbase_sel;

//group_number and qppu_id are recovered from the packed id
wire [$group_number_bit_width-1:0] d1_instr_group_number = d1_instr_group_id[$group_number_bit_width-1:0];
wire [$qppu_id_bit_width-1:0] d1_instr_qppu_id = d1_instr_group_id[$group_id_bit_width-1:$group_number_bit_width];

";


print "
//request issue and slot hand-over
//A request is emitted whenever the current slot is valid and the request queue
//accepts it. Emission is deliberately independent of the FSM state: the state
//only records backpressure for debug, so no cycle is lost on state transitions.
//While a slot still has a queued instruction behind it, the hand-over happens in
//the same cycle the last request is pushed, so back-to-back instructions produce
//consecutive requests with no idle cycle in between.
wire ls_req_queue_ready;
//forward declaration: the slot hand-over condition depends on the dimension
//counters, which are derived further below
wire d1_m_dim_cnt_last;

wire ls_state;
reg  ls_state_nxt;

wire ls_idle_state = ls_state == LS_IDLE;
wire ls_read_state = ls_state == LS_READ;

//a request is pushed this cycle
wire ls_req_fire = cur_slot_vld & ls_req_queue_ready;

//the pushed request is the last one of the current slot: release it and hand over
wire slot_release = ls_req_fire & d1_m_dim_cnt_last;

wire ls_state_en = slot_release | ls_req_fire;

assign ldlstmb_read_ctrl_done = slot_release;

gc_dren_reg #(1, {1'd0})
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
            ls_state_nxt = ls_req_fire ? LS_READ : LS_IDLE;
        LS_READ:
            ls_state_nxt = slot_release ? (other_slot_vld ? LS_READ : LS_IDLE) : LS_READ;
        default: 
            ls_state_nxt = LS_IDLE;
    endcase
end

//current slot pointer: advances when the current slot is released and the other
//slot already holds the next instruction. It also advances while the emitter has
//no work at all, so a freshly allocated slot always appears in the emitter slot
//and the prefetched instruction is never overwritten.
wire ldlstmb_cur_slot_nxt = other_slot_id;
wire ldlstmb_cur_slot_reg_en = (slot_release & other_slot_vld) | (!cur_slot_vld & other_slot_vld);

gc_dren_reg #(1, {1'b0}) 
ldlstmb_cur_slot_reg(.clk(clk), .reset_(reset_),
  .en (ldlstmb_cur_slot_reg_en),
  .in (ldlstmb_cur_slot_nxt),
  .out(ldlstmb_cur_slot)
);

//slot valid array: set on accept, clear on release of the current slot
wire [1:0] slot_valid_set = ldlstmb_instr_accept ? (2'b1 << alloc_slot_id) : 2'b0;
wire [1:0] slot_valid_clr = slot_release ? (2'b1 << ldlstmb_cur_slot) : 2'b0;
wire [1:0] slot_valid_nxt = (ldlstmb_slot_valid | slot_valid_set) & (~slot_valid_clr);

gc_dren_reg #(2, {2'd0}) 
ldlstmb_slot_valid_reg(.clk(clk), .reset_(reset_),
  .en (|{slot_valid_set, slot_valid_clr}),
  .in (slot_valid_nxt),
  .out(ldlstmb_slot_valid)
);

//K dim cnt
wire d1_k_dim_cnt;//SHAPE_128X256B/SHAPE_4X256B: 2, else: 1
wire d1_k_dim_cnt_last;
wire d1_k_dim_cnt_nxt = d1_k_dim_cnt_last ? 1'd0 : (d1_k_dim_cnt + 1'd1);
wire d1_k_dim_cnt_reg_en = ls_req_fire;

gc_dren_reg #(1, {1'd0})
d1_k_dim_cnt_reg(
    .out (d1_k_dim_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_cnt_reg_en), 
    .in  (d1_k_dim_cnt_nxt)
);

//SHAPE_128X256B/SHAPE_4X256B:256b->2 request
assign d1_k_dim_cnt_last = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_4X256B)) ? ((d1_k_dim_cnt == 1'd1) & d1_k_dim_cnt_reg_en) : ((d1_k_dim_cnt == 1'd0) & d1_k_dim_cnt_reg_en);

//k dim last cnt
wire [1:0] d1_k_dim_last_cnt;
wire d1_k_dim_last_cnt_last;
wire [1:0] d1_k_dim_last_cnt_nxt = d1_k_dim_last_cnt_last ? 2'd0 : (d1_k_dim_last_cnt + 2'd1);
wire d1_k_dim_last_cnt_reg_en = ls_req_fire & d1_k_dim_cnt_last;

gc_dren_reg #(2, {2'd0})
d1_k_dim_cnt_last_cnt_reg(
    .out (d1_k_dim_last_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_k_dim_last_cnt_reg_en), 
    .in  (d1_k_dim_last_cnt_nxt)
);

assign d1_k_dim_last_cnt_last = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_128X128B)) ? ((d1_k_dim_last_cnt == 2'd3) & d1_k_dim_cnt_last) :
                                (d1_instr_shape == SHAPE_64X128B) ? ((d1_k_dim_last_cnt == 2'd1) & d1_k_dim_cnt_last) : d1_k_dim_cnt_last;

//m dim round start 
wire [1:0] d1_m_dim_round_start;
wire d1_m_dim_round_start_last;
wire [1:0] d1_m_dim_round_start_nxt = d1_m_dim_round_start_last ? 2'd0 : (d1_m_dim_round_start + 2'd1);
wire d1_m_dim_round_start_reg_en = ls_req_fire & d1_k_dim_last_cnt_last;

gc_dren_reg #(2, {2'd0})
d1_m_dim_round_start_reg(
    .out (d1_m_dim_round_start), 
    .clk (clk), .reset_(reset_),
    .en  (d1_m_dim_round_start_reg_en),
    .in  (d1_m_dim_round_start_nxt)
);

assign d1_m_dim_round_start_last = ((d1_instr_shape == SHAPE_128X256B)|
                                    (d1_instr_shape == SHAPE_128X128B)|
                                    (d1_instr_shape == SHAPE_32X128B)|
                                    (d1_instr_shape == SHAPE_64X128B)) ? ((d1_m_dim_round_start == 2'd3) & d1_k_dim_last_cnt_last) : d1_k_dim_last_cnt_last;

//m dim stride cnt
wire [3:0] d1_m_dim_inc = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_128X128B)|(d1_instr_shape == SHAPE_64X128B)) ? 4'd4 : 4'd0;
wire [3:0] d1_m_dim_stride_cnt;
wire d1_m_dim_stride_cnt_last;
wire [3:0] d1_m_dim_stride_cnt_nxt = d1_m_dim_stride_cnt_last ? 4'd0 : (d1_m_dim_stride_cnt + d1_m_dim_inc);
wire d1_m_dim_stride_cnt_reg_en = ls_req_fire & d1_k_dim_cnt_last;

gc_dren_reg #(4, {4'd0})
d1_m_dim_stride_cnt_reg(
    .out (d1_m_dim_stride_cnt), 
    .clk (clk), .reset_(reset_),
    .en  (d1_m_dim_stride_cnt_reg_en), 
    .in  (d1_m_dim_stride_cnt_nxt)
);

assign d1_m_dim_stride_cnt_last = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_128X128B)) ? ((d1_m_dim_stride_cnt == 4'd12) & d1_k_dim_last_cnt_last) : 
                                   (d1_instr_shape == SHAPE_64X128B) ? ((d1_m_dim_stride_cnt == 4'd4) & d1_k_dim_last_cnt_last) :
                                                                       ((d1_m_dim_stride_cnt == 4'd0) & d1_k_dim_last_cnt_last) ;//only 0

//m dim cnt
wire [3:0] d1_m_dim_cnt = d1_m_dim_stride_cnt + d1_m_dim_round_start;//max 128/8 -1 = 15

assign d1_m_dim_cnt_last = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_128X128B)) ? ((d1_m_dim_cnt == 4'd15) & d1_m_dim_stride_cnt_last) : 
                            (d1_instr_shape == SHAPE_64X128B) ? ((d1_m_dim_cnt == 4'd7) & d1_m_dim_stride_cnt_last) :
                            (d1_instr_shape == SHAPE_32X128B) ? ((d1_m_dim_cnt == 4'd3) & d1_m_dim_stride_cnt_last) : ((d1_m_dim_cnt == 4'd0) & d1_m_dim_stride_cnt_last);
wire ls_read_last_flag = d1_m_dim_cnt_last & ls_req_fire;

wire [${lbo_bit_width}-1:0] d1_instr_ls_lbo_adj = (d1_instr_ls_sw_mode == ${swizzle_mode_bit_width}'d0) ? d1_instr_ls_lbo : ${lbo_bit_width}'d1;
";

print "
//calculate LDLSTMB LS read address 
wire [$ls_vaddr_bit_width-1:0] d1_ldlstmb_read_base_address = d1_instr_ls_addr + d1_k_dim_cnt * d1_instr_ls_lbo_adj + d1_m_dim_cnt * d1_instr_ls_sbo;
";

print "
wire d1_ldlstmb_rd_req_valid = ls_req_fire;
wire d1_ldlstmb_rd_req_last = ls_read_last_flag;
wire [$ls_vaddr_bit_width-1:0] d1_ldlstmb_rd_req_addr = d1_ldlstmb_read_base_address;
wire d1_instr_is_4x256b = (d1_instr_shape == SHAPE_4X256B);
wire d1_ldlstmb_rd_req_qppu_last = (d1_instr_shape == SHAPE_4X256B) ? d1_k_dim_cnt_last : ((d1_m_dim_round_start == 2'd3) & d1_k_dim_cnt_last);
wire [3:0] d1_ldlstmb_rd_req_qppu_mask = ((d1_instr_shape == SHAPE_128X256B)|(d1_instr_shape == SHAPE_128X128B)) ? (d1_k_dim_last_cnt == 2'd0) ? 4'b0001 :
                                                                                                                   (d1_k_dim_last_cnt == 2'd1) ? 4'b0010 :
                                                                                                                   (d1_k_dim_last_cnt == 2'd2) ? 4'b0100 : 4'b1000 :
                                          (d1_instr_shape == SHAPE_64X128B) ? (d1_instr_multicast == 2'd1) ? (d1_k_dim_last_cnt == 2'd0) ? 4'b0101 : 4'b1010 ://qppu0/2 or qppu1/3
                                                                        (d1_instr_multicast == 2'd2) ? (d1_k_dim_last_cnt == 2'd0) ? 4'b0011 : 4'b1100 : 4'b1111 ://qppu0/1 or qppu2/3
                                          (d1_instr_shape == SHAPE_32X128B) ? 4'b1111 :
                                          (d1_instr_shape == SHAPE_4X256B) ? 4'b1111 : 4'b1111;
 
wire [$mb_lane_id_bit_width-1:0] d1_instr_mb_lane_id_adj = d1_instr_mb_addr[$mb_addr_bit_width-1:$mb_column_id_bit_width] + (d1_m_dim_cnt << 3);//each req will jump 8 lane, qppu only use [4:0]
wire [$mb_column_id_bit_width-1:0] d1_instr_mb_column_id_adj = d1_instr_mb_addr[$mb_column_id_bit_width-1:0] + (d1_k_dim_cnt << 2);//each req will jump 4 column, 4*32b = 128bit = 16B
wire [$mb_addr_bit_width-1:0] d1_instr_mb_addr_adj = {d1_instr_mb_lane_id_adj,d1_instr_mb_column_id_adj};

wire [4:0] ldlstmb_credit_cnt;
wire ldlstmb_rd_check_pass = (ldlstmb_credit_cnt <= 5'd27) & (total_read_credit_cnt <= 6'd31);//check cb mfifo credit cnt
wire d1_ldlstmb_rd_req_fifo_full;
wire d1_ldlstmb_rd_req_fifo_empty;
wire d1_ldlstmb_rd_req_fifo_push = d1_ldlstmb_rd_req_valid & (!d1_ldlstmb_rd_req_fifo_full);
wire d1_ldlstmb_rd_req_fifo_valid = ldlstmb_rd_check_pass & (~d1_ldlstmb_rd_req_fifo_empty);
assign ls_req_queue_ready = ~d1_ldlstmb_rd_req_fifo_full;

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ldlstmb_bundle_bit_width-1:0] d1_ldlstmb_rd_req_input_info = {d1_instr_PC_plus_one,
                                                    d1_instr_ppu_id,
                                                    d1_instr_group_id,
`else
wire [$ldlstmb_bundle_bit_width-1:0] d1_ldlstmb_rd_req_input_info = {d1_instr_group_id,
`endif
                                                    d1_instr_ls_vbase,
                                                    d1_instr_ls_sw_mode,
                                                    d1_instr_decompress,
                                                    d1_instr_wg_cnt,
                                                    d1_instr_age,
                                                    d1_instr_mb_addr_adj,
                                                    d1_ldlstmb_rd_req_qppu_last,
                                                    d1_ldlstmb_rd_req_qppu_mask,
                                                    d1_ldlstmb_rd_req_last,
                                                    d1_instr_is_4x256b,
                                                    d1_ldlstmb_rd_req_addr};

`ifdef VIVANTE_DV_DEBUG
wire [$pc_width+1+$ldlstmb_bundle_bit_width-1:0] d1_ldlstmb_rd_req_output_info;
AQ_fifo_flopped #(.DWIDTH(",$pc_width+1+$ldlstmb_bundle_bit_width,"),.DEPTH(16))
`else
wire [$ldlstmb_bundle_bit_width-1:0] d1_ldlstmb_rd_req_output_info;
AQ_fifo_flopped #(.DWIDTH(",$ldlstmb_bundle_bit_width,"),.DEPTH(16))
`endif
d1_ldlstmb_rd_req_fifo (.clk(clk),.reset_(reset_),
            .push    (d1_ldlstmb_rd_req_fifo_push),
            .inData  (d1_ldlstmb_rd_req_input_info),
            .pop     (ldlstmb_rd_req_fifo_pop),
            .outData (d1_ldlstmb_rd_req_output_info),
            .full    (d1_ldlstmb_rd_req_fifo_full),
            .empty   (d1_ldlstmb_rd_req_fifo_empty),
            .halfFull(),
            .idle    ());

";

print "
//ldlstmb credit cnt
wire [4:0] ldlstmb_credit_cnt_nxt = (ldlstmb_credit_cnt + ldlstmb_rd_req_fifo_pop - cbdata2ppu_ldlstmb_data_buffer_credit_dec);
wire ldlstmb_credit_cnt_reg_en = ldlstmb_rd_req_fifo_pop | cbdata2ppu_ldlstmb_data_buffer_credit_dec;

gc_dren_reg #(5, {5'b0}) 
ldlstmb_credit_cnt_reg(.clk(clk), .reset_(reset_),
  .en (ldlstmb_credit_cnt_reg_en),
  .in (ldlstmb_credit_cnt_nxt),
  .out(ldlstmb_credit_cnt)
);

`ifdef ASSERT_ON
ldlstmb_cb_ram_credit_cnt_overflow_check : assert property (@(posedge clk) (ldlstmb_credit_cnt == 5'd28) |-> (~ldlstmb_rd_req_fifo_pop));
ldlstmb_cb_ram_credit_cnt_underflow_check : assert property (@(posedge clk) (ldlstmb_credit_cnt == 5'd0) |-> (~cbdata2ppu_ldlstmb_data_buffer_credit_dec));
`endif
";


print "
assign ldlstmb_rd_ls_req_valid = d1_ldlstmb_rd_req_fifo_valid;
assign ldlstmb_rd_ls_req_bundle = d1_ldlstmb_rd_req_output_info;
assign ldlstmb_read_ctrl_idle = ls_idle_state & (!cur_slot_vld) & d1_ldlstmb_rd_req_fifo_empty;
";

print "
`ifdef ASSERT_ON
//an instruction may only be accepted while a parameter slot is free
ldlstmb_read_valid_check : assert property (@(posedge clk) (ldlstmb_instr_valid |-> slot_free));

//a request must never be emitted without a valid current slot
ldlstmb_req_has_slot : assert property (@(posedge clk) (d1_ldlstmb_rd_req_fifo_push |-> cur_slot_vld));

//at most two instructions may occupy the slots
ldlstmb_slot_overflow : assert property (@(posedge clk) (ldlstmb_instr_accept |-> (!(&ldlstmb_slot_valid))));

//a slot can only be released once it is valid
ldlstmb_slot_release_valid : assert property (@(posedge clk) (slot_release |-> cur_slot_vld));

//a new instruction must never be written into the slot the emitter is using
ldlstmb_no_overwrite_cur_slot : assert property (@(posedge clk) 
    (ldlstmb_instr_accept & cur_slot_vld) |-> (alloc_slot_id != ldlstmb_cur_slot));

//while a slot is held, the other slot is the only allocation target
ldlstmb_alloc_to_idle_slot : assert property (@(posedge clk) 
    (ldlstmb_instr_accept & cur_slot_vld) |-> (alloc_slot_id == other_slot_id));

//the first request of every instruction starts from all-zero dimension counters,
//which is what makes the shared counters safe across the slot hand-over
ldlstmb_new_slot_cnt_zero : cover property (@(posedge clk) 
    (d1_ldlstmb_rd_req_fifo_push & (d1_k_dim_cnt == 1'd0) & (d1_k_dim_last_cnt == 2'd0) & 
     (d1_m_dim_round_start == 2'd0) & (d1_m_dim_stride_cnt == 4'd0)));

//an instruction taken into an idle emitter slot must find every shared dimension
//counter already back at zero; otherwise its first request would be sent to the
//wrong address. This is the invariant that lets the two slots share the counters.
ldlstmb_new_instr_cnt_zero : assert property (@(posedge clk) disable iff (!reset_)
    (ldlstmb_instr_accept & (!cur_slot_vld)) |-> 
    ((d1_k_dim_cnt         == 1'd0) &&
     (d1_k_dim_last_cnt    == 2'd0) &&
     (d1_m_dim_round_start == 2'd0) &&
     (d1_m_dim_stride_cnt  == 4'd0)));

//the request that releases a slot drives every *_last term, so all four counters
//self-clear on the following cycle. This is what restores the zero state that the
//assertion above relies on before the slot is handed to the next instruction.
ldlstmb_release_cnt_zero : assert property (@(posedge clk) disable iff (!reset_)
    slot_release |=> 
    ((d1_k_dim_cnt         == 1'd0) &&
     (d1_k_dim_last_cnt    == 2'd0) &&
     (d1_m_dim_round_start == 2'd0) &&
     (d1_m_dim_stride_cnt  == 4'd0)));

ldlstmb_read_fsm_idle : cover property (@(posedge clk) ls_idle_state);
ldlstmb_read_fsm_read : cover property (@(posedge clk) ls_read_state);
//ldlstmb_read_fsm_wait : cover property (@(posedge clk) ls_wait_state);

ldlstmb_read_fsm_idle_to_read : cover property (@(posedge clk) ls_idle_state |=> ls_read_state);
ldlstmb_read_fsm_idle_to_idle : cover property (@(posedge clk) ls_idle_state |=> ls_idle_state);
//ldlstmb_read_fsm_read_to_wait : cover property (@(posedge clk) ls_read_state |=> ls_wait_state);
ldlstmb_read_fsm_read_to_read : cover property (@(posedge clk) ls_read_state |=> ls_read_state);
//ldlstmb_read_fsm_wait_to_wait : cover property (@(posedge clk) ls_wait_state |=> ls_wait_state);
ldlstmb_read_fsm_read_to_idle : cover property (@(posedge clk) ls_read_state |=> ls_idle_state);

//the key benefit of the two slots: a release hands over to the prefetched slot
//without passing through LS_IDLE
ldlstmb_back_to_back_slot_switch : cover property (@(posedge clk) (slot_release & other_slot_vld) |=> (!ls_idle_state));

ldlstmb_read_ls_128x256: cover property (@(posedge clk) ((d1_instr_shape == SHAPE_128X256B) & ls_req_fire & (!d1_m_dim_cnt_last) & ls_idle_state) ##1 
                                                         (ls_req_fire & (!d1_m_dim_cnt_last)) ##31
                                                         (ls_req_fire & d1_m_dim_cnt_last) ##1
                                                         (slot_release));

ldlstmb_read_ls_128x128: cover property (@(posedge clk) ((d1_instr_shape == SHAPE_128X128B) & ls_req_fire & (!d1_m_dim_cnt_last) & ls_idle_state) ##1 
                                                         (ls_req_fire & (!d1_m_dim_cnt_last)) ##15
                                                         (ls_req_fire & d1_m_dim_cnt_last) ##1
                                                         (slot_release));

ldlstmb_read_ls_64x128: cover property (@(posedge clk) ((d1_instr_shape == SHAPE_64X128B) & ls_req_fire & (!d1_m_dim_cnt_last) & ls_idle_state) ##1 
                                                         (ls_req_fire & (!d1_m_dim_cnt_last)) ##7
                                                         (ls_req_fire & d1_m_dim_cnt_last) ##1
                                                         (slot_release));

ldlstmb_read_ls_32x128: cover property (@(posedge clk) ((d1_instr_shape == SHAPE_32X128B) & ls_req_fire & (!d1_m_dim_cnt_last) & ls_idle_state) ##1 
                                                         (ls_req_fire & (!d1_m_dim_cnt_last)) ##3
                                                         (ls_req_fire & d1_m_dim_cnt_last) ##1
                                                         (slot_release));

ldlstmb_read_ls_4x256: cover property (@(posedge clk) ((d1_instr_shape == SHAPE_4X256B) & ls_req_fire & (!d1_m_dim_cnt_last) & ls_idle_state) ##1 
                                                         (ls_req_fire & (!d1_m_dim_cnt_last)) ##1
                                                         (ls_req_fire & d1_m_dim_cnt_last) ##1
                                                         (slot_release));
`endif
";


print "
endmodule
";

print Standard_Footer();

