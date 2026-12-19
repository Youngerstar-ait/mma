use strict vars;
use v_gen;
use flops;
use global_settings;
use ppu_mma_ctrl_settings;
use chip_top_config;
use chip_config;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_pi_ctrl";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (/*AUTOARG*/);

`include \"ppu_mma_intf.svh\"
";

print svh_from_csv("${interface_csv_path}/ppu_mma_ctrl.csv", 0, 3, "PPUMMA_PI", "CSRREG");

print "
input                               clk;
input                               reset_;

input                               local_uop_issue_en;
input                               remote_uop_issue_en;

input [4:0]                         umma_inflight_cnt;//inst fifo has how many umma inst
input                               umma_read_entry_empty;//inst read three entry all empty
input                               uop_fifo_empty;//fifo split uop fifo empty
input                               real_uop_issue_ready;
input                               pi_cycle_update_en;

input                               ppu_ramp_up_grant;
input                               ppu_ramp_down_grant;

output                              ppu_ramp_up_apply;
output                              ppu_ramp_down_apply;

output                              warm_up_state;
output                              fill_dummy_state;
output                              active_state;
output                              ramp_down_wait_state;
output                              ramp_down_state;
output                              idle_state;
output                              ramp_up_state;
output                              pi_ctrl_idle;

output [",$warm_up_cycle_bit_width-1,":0]                              warm_up_cycle;
output [",$ramp_down_cycle_bit_width-1,":0]                            ramp_down_cycle;
";

print "
//MMA STM
localparam IDLE            = 3'd0;
localparam RAMP_UP         = 3'd1;
localparam WARM_UP         = 3'd2;
localparam FILL_DUMMY      = 3'd3;
localparam ACTIVE          = 3'd4;
localparam RAMP_DOWN_WAIT  = 3'd5;
localparam RAMP_DOWN       = 3'd6;

wire [2:0] state;
reg  [2:0] state_nxt;

wire short_term_ramp_up;
wire long_term_ramp_up;

wire idle_state = state == IDLE;
wire ramp_up_state = state == RAMP_UP;
wire warm_up_state = state == WARM_UP;
wire fill_dummy_state = state == FILL_DUMMY;
wire active_state = state == ACTIVE;
wire ramp_down_wait_state = state == RAMP_DOWN_WAIT;
wire ramp_down_state = state == RAMP_DOWN;

wire umma_path_busy = ~(uop_fifo_empty & (umma_inflight_cnt == 5'd0) & umma_read_entry_empty);

wire idle_to_ramp_up_trigger;
wire idle_to_warm_up_trigger;
wire ramp_up_to_warm_up_trigger = ramp_up_state & ppu_ramp_up_grant;
wire warm_up_to_fill_dummy_trigger;
wire warm_up_to_active_trigger;
wire fill_dummy_to_active_trigger = fill_dummy_state & real_uop_issue_ready;
wire active_to_ramp_down_wait_trigger = active_state & (!umma_path_busy);
wire ramp_down_wait_to_active_trigger = ramp_down_wait_state & umma_path_busy;
wire ramp_down_wait_to_ramp_down_trigger = ramp_down_wait_state & ppu_ramp_down_grant;
wire ramp_down_to_active_trigger = ramp_down_state & umma_path_busy;
wire ramp_down_to_idle_trigger;

//warm up cycle
wire [$warm_up_cycle_bit_width-1:0] warm_up_cycle;
wire warm_up_cycle_last = (warm_up_cycle == (csrreg2ppumma_warm_up_cycle - 1'b1)) & warm_up_state & pi_cycle_update_en;
wire [$warm_up_cycle_bit_width-1:0] warm_up_cycle_nxt = warm_up_cycle_last ? ${warm_up_cycle_bit_width}'d0 : (warm_up_state & pi_cycle_update_en) ? (warm_up_cycle + 1'b1) : warm_up_cycle;
wire warm_up_cycle_reg_en = warm_up_cycle_last | pi_cycle_update_en;

gc_dren_reg #($warm_up_cycle_bit_width, {${warm_up_cycle_bit_width}'d0})
warm_up_cycle_reg(
    .out (warm_up_cycle), 
    .clk (clk), .reset_(reset_),
    .en  (warm_up_cycle_reg_en),
    .in  (warm_up_cycle_nxt)
);

assign warm_up_to_active_trigger = warm_up_state & warm_up_cycle_last & real_uop_issue_ready;
assign warm_up_to_fill_dummy_trigger = warm_up_state & warm_up_cycle_last & (~real_uop_issue_ready);

//ramp down wait cycle
wire ramp_down_apply_wait_flag;
wire [$ramp_down_wait_cycle_bit_width-1:0] ramp_down_apply_wait_cycle;
wire ramp_down_apply_wait_cycle_last = ((ramp_down_apply_wait_cycle == (csrreg2ppumma_ramp_down_wait_cycle - 1'b1)) | 
                                        (csrreg2ppumma_ramp_down_wait_cycle == ${ramp_down_wait_cycle_bit_width}'d0)) & ramp_down_wait_state & pi_cycle_update_en & ramp_down_apply_wait_flag;

wire ramp_down_apply_wait_flag_clr = ramp_down_wait_to_active_trigger | ramp_down_apply_wait_cycle_last;
wire ramp_down_apply_wait_flag_set = active_to_ramp_down_wait_trigger;
wire ramp_down_apply_wait_flag_nxt = ramp_down_apply_wait_flag_set ? 1'b1 : ramp_down_apply_wait_flag_clr ? 1'b0 : ramp_down_apply_wait_flag;
wire ramp_down_apply_wait_flag_reg_en = ramp_down_apply_wait_flag_set | ramp_down_apply_wait_flag_clr;

gc_dren_reg #(1, {1'd0})
ramp_down_apply_wait_flag_reg(
    .out (ramp_down_apply_wait_flag), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_down_apply_wait_flag_reg_en),
    .in  (ramp_down_apply_wait_flag_nxt)
);

wire [$ramp_down_wait_cycle_bit_width-1:0] ramp_down_apply_wait_cycle_nxt = (ramp_down_wait_to_active_trigger | ramp_down_apply_wait_cycle_last) ? ${ramp_down_wait_cycle_bit_width}'d0 : 
                                              (ramp_down_wait_state & pi_cycle_update_en & ramp_down_apply_wait_flag) ? (ramp_down_apply_wait_cycle + 1'b1) : ramp_down_apply_wait_cycle;
wire ramp_down_apply_wait_cycle_reg_en = (ramp_down_wait_state & pi_cycle_update_en & ramp_down_apply_wait_flag) | ramp_down_wait_to_active_trigger | ramp_down_apply_wait_cycle_last;

gc_dren_reg #($ramp_down_wait_cycle_bit_width, {${ramp_down_wait_cycle_bit_width}'d0})
ramp_down_apply_wait_cycle_reg(
    .out (ramp_down_apply_wait_cycle), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_down_apply_wait_cycle_reg_en),
    .in  (ramp_down_apply_wait_cycle_nxt)
);

//ensure only one ot to apply ramp down
wire ppu_ramp_down_apply_ot_flag;
wire ppu_ramp_down_apply_ot_flag_nxt = ppu_ramp_down_apply ? 1'b1 : ppu_ramp_down_grant ? 1'b0 : ppu_ramp_down_apply_ot_flag;
wire ppu_ramp_down_apply_ot_flag_reg_en = ppu_ramp_down_apply | ppu_ramp_down_grant;

gc_dren_reg #(1, {1'd0})
ppu_ramp_down_apply_ot_flag_reg(
    .out (ppu_ramp_down_apply_ot_flag), 
    .clk (clk), .reset_(reset_),
    .en  (ppu_ramp_down_apply_ot_flag_reg_en),
    .in  (ppu_ramp_down_apply_ot_flag_nxt)
);

assign ppu_ramp_down_apply = ramp_down_wait_state & ramp_down_apply_wait_cycle_last & (!ppu_ramp_down_apply_ot_flag);

//ramp done cycle to split qppu
wire ramp_down_flag;
wire [$ramp_down_cycle_bit_width-1:0] ramp_down_cycle;
wire ramp_down_cycle_last = (ramp_down_cycle == (csrreg2ppumma_ramp_down_cycle - 1'b1)) & ramp_down_state & pi_cycle_update_en & ramp_down_flag;

wire ramp_down_flag_clr = ramp_down_to_active_trigger | ramp_down_cycle_last;
wire ramp_down_flag_set = ramp_down_wait_to_ramp_down_trigger;
wire ramp_down_flag_nxt = ramp_down_flag_set ? 1'b1 : ramp_down_flag_clr ? 1'b0 : ramp_down_flag;
wire ramp_down_flag_reg_en = ramp_down_flag_clr | ramp_down_flag_set;

gc_dren_reg #(1, {1'd0})
ramp_down_flag_reg(
    .out (ramp_down_flag), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_down_flag_reg_en),
    .in  (ramp_down_flag_nxt)
);

wire [$ramp_down_cycle_bit_width-1:0] ramp_down_cycle_nxt = (ramp_down_to_active_trigger | ramp_down_cycle_last) ? ${ramp_down_cycle_bit_width}'d0 : 
                                                            (ramp_down_state & pi_cycle_update_en & ramp_down_flag) ? (ramp_down_cycle + 1'b1) : ramp_down_cycle;
wire ramp_down_cycle_reg_en = ramp_down_to_active_trigger | (ramp_down_state & pi_cycle_update_en & ramp_down_flag) | ramp_down_cycle_last;

gc_dren_reg #($ramp_down_cycle_bit_width, {${ramp_down_cycle_bit_width}'d0})
ramp_down_cycle_reg(
    .out (ramp_down_cycle), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_down_cycle_reg_en),
    .in  (ramp_down_cycle_nxt)
);

assign ramp_down_to_idle_trigger = ramp_down_state & ramp_down_cycle_last;

wire state_en = idle_to_ramp_up_trigger | idle_to_warm_up_trigger | ramp_up_to_warm_up_trigger | warm_up_to_active_trigger | warm_up_to_fill_dummy_trigger |
                fill_dummy_to_active_trigger | active_to_ramp_down_wait_trigger | ramp_down_wait_to_active_trigger | ramp_down_wait_to_ramp_down_trigger | 
                ramp_down_to_active_trigger | ramp_down_to_idle_trigger | ramp_up_state | active_state | ramp_down_state;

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
        IDLE : 
            state_nxt = idle_to_ramp_up_trigger ? RAMP_UP : idle_to_warm_up_trigger ? WARM_UP : IDLE;
        RAMP_UP : 
            state_nxt = ramp_up_to_warm_up_trigger ? WARM_UP : RAMP_UP;
        WARM_UP : 
            state_nxt = warm_up_to_active_trigger ? ACTIVE : warm_up_to_fill_dummy_trigger ? FILL_DUMMY : WARM_UP;
        FILL_DUMMY : 
            state_nxt = fill_dummy_to_active_trigger ? ACTIVE : FILL_DUMMY;
        ACTIVE :
            state_nxt = active_to_ramp_down_wait_trigger ? RAMP_DOWN_WAIT : ACTIVE;
        RAMP_DOWN_WAIT :
            state_nxt = ramp_down_wait_to_active_trigger ? ACTIVE : ramp_down_wait_to_ramp_down_trigger ? RAMP_DOWN : RAMP_DOWN_WAIT;
        RAMP_DOWN :
            state_nxt = ramp_down_to_active_trigger ? ACTIVE : ramp_down_to_idle_trigger ? IDLE : RAMP_DOWN;
        default : 
            state_nxt = IDLE;
    endcase
end
";

print "
wire short_term_detect_en = (csrreg2ppumma_short_term_window > ${short_term_window_bit_width}'d0);
wire long_term_detect_en = (csrreg2ppumma_long_term_window > ${long_term_window_bit_width}'d0);

wire [5:0] ramp_up_cycle;
wire [5:0] ramp_up_cycle_nxt = (ramp_up_cycle + 1'b1);
wire ramp_up_cycle_reg_en = short_term_detect_en | long_term_detect_en;

gc_dren_reg #(6, {6'd0})
ramp_up_cycle_reg(
    .out (ramp_up_cycle), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_up_cycle_reg_en),
    .in  (ramp_up_cycle_nxt)
);

//short term ramp up detect
wire [$short_term_vector_lenth-1:0] short_term_vector;
wire [$short_term_vector_lenth-1:0] short_term_vector_nxt = {short_term_vector[$short_term_vector_lenth-2:0],pi_cycle_update_en};

gc_dren_reg #($short_term_vector_lenth, {${short_term_vector_lenth}'d0})
short_term_vector_reg(
    .out (short_term_vector), 
    .clk (clk), .reset_(reset_),
    .en  (ramp_up_cycle_reg_en),
    .in  (short_term_vector_nxt)
);


wire [$short_term_vector_lenth-1:0] short_term_vector_trunc = long_term_detect_en ? short_term_vector : 
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d0) ? ${short_term_vector_lenth}'b0 :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d2) ? {",${short_term_vector_lenth}-2,"'b0,short_term_vector[1:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d4) ? {",${short_term_vector_lenth}-4,"'b0,short_term_vector[3:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d6) ? {",${short_term_vector_lenth}-6,"'b0,short_term_vector[5:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d8) ? {",${short_term_vector_lenth}-8,"'b0,short_term_vector[7:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d10) ? {",${short_term_vector_lenth}-10,"'b0,short_term_vector[9:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d12) ? {",${short_term_vector_lenth}-12,"'b0,short_term_vector[11:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d14) ? {",${short_term_vector_lenth}-14,"'b0,short_term_vector[13:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d16) ? {",${short_term_vector_lenth}-16,"'b0,short_term_vector[15:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d20) ? {",${short_term_vector_lenth}-20,"'b0,short_term_vector[19:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d24) ? {",${short_term_vector_lenth}-24,"'b0,short_term_vector[23:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d28) ? {",${short_term_vector_lenth}-28,"'b0,short_term_vector[27:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d32) ? {",${short_term_vector_lenth}-32,"'b0,short_term_vector[31:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d40) ? {",${short_term_vector_lenth}-40,"'b0,short_term_vector[39:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d48) ? {",${short_term_vector_lenth}-48,"'b0,short_term_vector[47:0]} :
                                        (csrreg2ppumma_short_term_window == ${short_term_window_bit_width}'d64) ? short_term_vector : ${short_term_vector_lenth}'b0 ;

wire [$long_term_vector_bit_width-1:0] short_term_vector_sum_temp;
wire [32-$long_term_vector_bit_width-1:0] nc_signal;

AQ_COUNT_64_P0 short_term_vector_pop_count(
	.in (short_term_vector_trunc),
    .opcode (2'd3),
    .out ({nc_signal,short_term_vector_sum_temp})
);

wire [$long_term_vector_bit_width-1:0] short_term_vector_sum;
wire short_term_vector_sum_reg_en = short_term_detect_en;

gc_dren_reg #($long_term_vector_bit_width, {${long_term_vector_bit_width}'d0})
short_term_vector_sum_reg(
    .out (short_term_vector_sum), 
    .clk (clk), .reset_(reset_),
    .en  (short_term_vector_sum_reg_en),
    .in  (short_term_vector_sum_temp)
);

wire short_term_ramp_up_temp = short_term_detect_en & (short_term_vector_sum < csrreg2ppumma_short_term_threshold);
";

print "
wire long_term_update_en = (ramp_up_cycle == 6'd63) & long_term_detect_en; //64 cycle update once

wire [$long_term_vector_bit_width-1:0] long_term_vector_0;
wire [$long_term_vector_bit_width-1:0] long_term_vector_0_nxt = short_term_vector_sum_temp;
wire long_term_vector_0_reg_en = long_term_update_en;

gc_dren_reg #($long_term_vector_bit_width, {${long_term_vector_bit_width}'d0})
long_term_vector_0_reg(
    .out (long_term_vector_0), 
    .clk (clk), .reset_(reset_),
    .en  (long_term_vector_0_reg_en),
    .in  (long_term_vector_0_nxt)
);
";

foreach my $vector (1..15) {
print "
wire [$long_term_vector_bit_width-1:0] long_term_vector_${vector};
wire [$long_term_vector_bit_width-1:0] long_term_vector_${vector}_nxt = long_term_vector_",${vector}-1,";
wire long_term_vector_${vector}_reg_en = long_term_update_en;

gc_dren_reg #($long_term_vector_bit_width, {${long_term_vector_bit_width}'d0})
long_term_vector_${vector}_reg(
    .out (long_term_vector_${vector}), 
    .clk (clk), .reset_(reset_),
    .en  (long_term_vector_${vector}_reg_en),
    .in  (long_term_vector_${vector}_nxt)
); 

";
}

print "
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_1_temp = long_term_vector_0;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_2_temp = long_term_vector_sum_win_1_temp + long_term_vector_1;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_3_temp = long_term_vector_sum_win_2_temp + long_term_vector_2;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_4_temp = long_term_vector_sum_win_3_temp + long_term_vector_3;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_5_temp = long_term_vector_sum_win_4_temp + long_term_vector_4;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_6_temp = long_term_vector_sum_win_5_temp + long_term_vector_5;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_7_temp = long_term_vector_sum_win_6_temp + long_term_vector_6;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_8_temp = long_term_vector_sum_win_7_temp + long_term_vector_7;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_9_temp = long_term_vector_sum_win_8_temp + long_term_vector_8;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_10_temp = long_term_vector_sum_win_9_temp + long_term_vector_9;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_11_temp = long_term_vector_sum_win_10_temp + long_term_vector_10;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_12_temp = long_term_vector_sum_win_11_temp + long_term_vector_11;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_13_temp = long_term_vector_sum_win_12_temp + long_term_vector_12;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_14_temp = long_term_vector_sum_win_13_temp + long_term_vector_13;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_15_temp = long_term_vector_sum_win_14_temp + long_term_vector_14;
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_16_temp = long_term_vector_sum_win_15_temp + long_term_vector_15;
";


foreach my $window (1..16) {
print "
wire [$long_term_threshold_bit_width-1:0] long_term_vector_sum_win_${window};
wire long_term_vector_sum_win_${window}_reg_en = long_term_update_en;
gc_dren_reg #($long_term_threshold_bit_width, {${long_term_threshold_bit_width}'d0})
long_term_vector_sum_win_${window}_reg(
    .out (long_term_vector_sum_win_${window}), 
    .clk (clk), .reset_(reset_),
    .en  (long_term_vector_sum_win_${window}_reg_en),
    .in  (long_term_vector_sum_win_${window}_temp)
);
";
}

print "
wire [",$long_term_threshold_bit_width-1,":0] long_term_vector_sum = (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d0) ? ${long_term_threshold_bit_width}'d0 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d1) ? long_term_vector_sum_win_1 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d2) ? long_term_vector_sum_win_2 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d3) ? long_term_vector_sum_win_3 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d4) ? long_term_vector_sum_win_4 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d5) ? long_term_vector_sum_win_5 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d6) ? long_term_vector_sum_win_6 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d7) ? long_term_vector_sum_win_7 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d8) ? long_term_vector_sum_win_8 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d9) ? long_term_vector_sum_win_9 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d10) ? long_term_vector_sum_win_10 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d11) ? long_term_vector_sum_win_11 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d12) ? long_term_vector_sum_win_12 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d13) ? long_term_vector_sum_win_13 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d14) ? long_term_vector_sum_win_14 :
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d15) ? long_term_vector_sum_win_15 : 
                                  (csrreg2ppumma_long_term_window == ${long_term_window_bit_width}'d16) ? long_term_vector_sum_win_16 : ${long_term_threshold_bit_width}'d0;

wire long_term_ramp_up_temp = long_term_detect_en & (long_term_vector_sum < csrreg2ppumma_long_term_threshold);
";

print "
//for timing
gc_dr_reg #(2, {2'd0})
idle_to_ramp_up_trigger_reg(
    .out ({short_term_ramp_up,long_term_ramp_up}), 
    .clk (clk), .reset_(reset_),
    .in  ({short_term_ramp_up_temp,long_term_ramp_up_temp})
); 

assign idle_to_warm_up_trigger = idle_state & umma_path_busy & (((!short_term_detect_en) | (csrreg2ppumma_short_term_threshold == ${short_term_vector_lenth}'b0)) & 
                                                                ((!long_term_detect_en) | (csrreg2ppumma_long_term_threshold == ${long_term_threshold_bit_width}'d0)));
assign idle_to_ramp_up_trigger = idle_state & umma_path_busy & (short_term_ramp_up | long_term_ramp_up);
assign ppu_ramp_up_apply = idle_to_ramp_up_trigger;

assign pi_ctrl_idle = (~(|short_term_vector)) &
                      (long_term_vector_0 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_1 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_2 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_3 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_4 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_5 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_6 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_7 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_8 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_9 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_10 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_11 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_12 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_13 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_14 == ${long_term_vector_bit_width}'d0) &
                      (long_term_vector_15 == ${long_term_vector_bit_width}'d0) &
                      idle_state &
                      (!ramp_down_apply_wait_flag) &
                      (ramp_down_apply_wait_cycle == ${ramp_down_wait_cycle_bit_width}'d0) &
                      (!ramp_down_flag) &
                      (ramp_down_cycle == ${ramp_down_cycle_bit_width}'d0) &
                      (warm_up_cycle == ${warm_up_cycle_bit_width}'d0) &
                      (!ppu_ramp_down_apply_ot_flag);

";

print "
endmodule
";

print Standard_Footer();

