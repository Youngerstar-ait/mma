use strict vars;
use v_gen;
use flops;
use structs;
use chip_top_config;
use chip_config;
use port_gen;
use qppu_mma_ctrl_settings;
use global_settings;
use ppu_top_settings;
use gc_csrnode_config;

print Standard_Header();

my $module_name="gc_qppu_mma_ctrl";
my %no_declare_output = ("declare_output"=>0);
my $aqarch = $ENV{AQARCH};
my $ppus_interface_csv_path = "${aqarch}/chip/interface/ppus";
my $qppu_interface_csv_path = "${aqarch}/chip/interface/qppu";
print "
module ${module_name} (/*AUTOARG*/);
";
print"
`include \"qppu_exe_top.svh\"

input clk;
input reset_;
input BlockInterfaces;
input [16-1:0] GC_CONTROL;
input [32-1:0] mcReg_registerTimingControl;
input mmactrl_clk_gating_disabled;

input [2-1:0] qppu_id;
input ECCEN;
input testMode;
output wire E1_4;
output wire E2_4;
output wire E1_5;
output wire E2_5;
output wire E1_6;
output wire E2_6;
output wire E1_7;
output wire E2_7;
output wire ram_init_idle_4;
output wire ram_init_idle_5;
output wire ram_init_idle_6;
output wire ram_init_idle_7;
output gc_qppu_mma_ctrl_idle;
";

#print svh_from_csv("$ppus_interface_csv_path/ppu_top_interface.csv", 1, 3, "PPUSDATA", "TENSORFE");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_READ", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_B_DATA", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_CHKDEP", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_UOP", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_INST_DONE", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_SRC_DONE", "PPUMMA");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE", "GRPSCH");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE", "THREADEU");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE", "TENSORBE_TOP");
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_MB", "TENSORBE_TOP");
#probe signal
print svh_from_csv("$qppu_interface_csv_path/qppu_tensor_top.csv", 0, 3, "TENSORFE_PROBE", "PPUMMA");
#debug register
print svh_from_csv("${aqarch}/chip/interface/csrnode/qppuexe_csr_register_ctrl.csv", 0, 0b0011, "TENSOR_FE");
# flop in
print"
///////////////////////////////////////
// Auto Wire
//////////////////////////////////////
/*AUTOWIRE*/
";
print"
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width              -1:0] mbshift_rd_dbg_PC_plus_one ;
wire [1                      -1:0] mbshift_rd_dbg_ppu_id      ;
wire [2                      -1:0] mbshift_rd_dbg_qppu_id     ;
wire [$group_number_bit_width-1:0] mbshift_rd_dbg_sg_num      ;
wire [$mb_address_width      -1:0] mbshift_rd_dbg_column_id   ;
wire [1                      -1:0] mbshift_rd_dbg_wg_cnt      ;
`endif

";
print Dr_Reg("ppu2qppu_req_uop_valid_flop_in",[["ppu2qppu_req_uop_valid_flopped","ppu2qppu_req_uop_valid",1,"1'd0"]],"clk","reset_");
print "
wire ppu2qppu_req_uop_t ppu2qppu_req_uop_pkt_flopped;
gc_den_reg #(\$bits(ppu2qppu_req_uop_t)\)
ppu2qppu_req_uop_pkt_flop_in(
    .out ({ppu2qppu_req_uop_pkt_flopped}), 
    .clk (clk), .reset_(reset_),
    .en  (ppu2qppu_req_uop_valid), 
    .in  ({ppu2qppu_req_uop_pkt})
);
";
print Dr_Reg("ppu2qppu_b_req_data_valid_flop_in",[["ppu2qppu_b_req_data_valid_flopped","ppu2qppu_b_req_data_valid",1,"1'd0"]],"clk","reset_");
print Dren_Reg("ppu2qppu_b_req_data_flop_in",[["ppu2qppu_b_req_data_pkt_flopped","ppu2qppu_b_req_data_pkt",1025,"1025'd0"]],"clk","reset_","ppu2qppu_b_req_data_valid");
print"
gc_qppu_mma_mb_rd_fe_ctrl mb_rd_fe_ctrl(
                    .ppu2qppu_req_uop_valid(ppu2qppu_req_uop_valid_flopped),
                    .ppu2qppu_req_uop_pkt(ppu2qppu_req_uop_pkt_flopped),
`ifdef VIVANTE_DV_DEBUG
                    .mbshift_rd_dbg_PC_plus_one(mbshift_rd_dbg_PC_plus_one),
                    .mbshift_rd_dbg_ppu_id     (mbshift_rd_dbg_ppu_id     ),
                    .mbshift_rd_dbg_qppu_id    (mbshift_rd_dbg_qppu_id    ),
                    .mbshift_rd_dbg_sg_num     (mbshift_rd_dbg_sg_num     ),
                    .mbshift_rd_dbg_column_id  (mbshift_rd_dbg_column_id  ),
                    .mbshift_rd_dbg_wg_cnt     (mbshift_rd_dbg_wg_cnt     ),
`endif
/*AUTOINST*/);

gc_qppu_mma_mb_rd_be_ctrl mb_rd_be_ctrl(
/*AUTOINST*/);

gc_qppu_mma_mb_wr_ctrl mb_wr_ctrl(
`ifdef VIVANTE_DV_DEBUG
                    .mbshift_rd_dbg_PC_plus_one(mbshift_rd_dbg_PC_plus_one),
                    .mbshift_rd_dbg_ppu_id     (mbshift_rd_dbg_ppu_id     ),
                    .mbshift_rd_dbg_qppu_id    (mbshift_rd_dbg_qppu_id    ),
                    .mbshift_rd_dbg_sg_num     (mbshift_rd_dbg_sg_num     ),
                    .mbshift_rd_dbg_column_id  (mbshift_rd_dbg_column_id  ),
                    .mbshift_rd_dbg_wg_cnt     (mbshift_rd_dbg_wg_cnt     ),
`endif
/*AUTOINST*/);

gc_qppu_mma_buffer mma_buffer(/*AUTOINST*/);

// idle signal
wire gc_qppu_mma_ctrl_idle_nxt = gc_qppu_mma_mb_rd_fe_ctrl_idle & gc_qppu_mma_mb_rd_be_ctrl_idle & gc_qppu_mma_mb_wr_ctrl_idle;
",
Dr_Reg("gc_qppu_mma_ctrl_idle_register",[["gc_qppu_mma_ctrl_idle","gc_qppu_mma_ctrl_idle_nxt",1,"1'd0"]],"clk","reset_",\%no_declare_output)
,"
";
# debug register
print"
// debug register
wire [7:0] dbg_stmb_inst_input_cnt_nxt;
wire [7:0] dbg_ldmb_inst_input_cnt_nxt;
wire [7:0] dbg_ldlstmb_inst_input_cnt_nxt;
wire [7:0] dbg_mbshift_inst_input_cnt_nxt;
wire [7:0] dbg_umma_inst_input_cnt_nxt;
wire eu2qppu_ldlstmb_req_last;
",
Dren_Reg("dbg_stmb_inst_input_counter",     [["dbg_stmb_inst_input_cnt"     ,"dbg_stmb_inst_input_cnt_nxt"      ,8,"8'd0"]],"clk","reset_","grpsch2qppu_mma_inst_stmb_valid"),
Dren_Reg("dbg_ldmb_inst_input_counter",     [["dbg_ldmb_inst_input_cnt"     ,"dbg_ldmb_inst_input_cnt_nxt"      ,8,"8'd0"]],"clk","reset_","grpsch2qppu_mma_inst_ldmb_valid"),
Dren_Reg("dbg_ldlstmb_inst_input_counter",  [["dbg_ldlstmb_inst_input_cnt"  ,"dbg_ldlstmb_inst_input_cnt_nxt"   ,8,"8'd0"]],"clk","reset_","eu2qppu_ldlstmb_req_last"),
Dren_Reg("dbg_mbshift_inst_input_counter",  [["dbg_mbshift_inst_input_cnt"  ,"dbg_mbshift_inst_input_cnt_nxt"   ,8,"8'd0"]],"clk","reset_","ppu2qppu_req_umma_mbshift_valid"),
Dren_Reg("dbg_umma_inst_input_counter",     [["dbg_umma_inst_input_cnt"     ,"dbg_umma_inst_input_cnt_nxt"      ,8,"8'd0"]],"clk","reset_","ppu2qppu_req_uop_valid"),
"
assign dbg_stmb_inst_input_cnt_nxt = dbg_stmb_inst_input_cnt + 8'd1;
assign dbg_ldmb_inst_input_cnt_nxt = dbg_ldmb_inst_input_cnt + 8'd1;
assign dbg_ldlstmb_inst_input_cnt_nxt = dbg_ldlstmb_inst_input_cnt + 8'd1;
assign dbg_mbshift_inst_input_cnt_nxt = dbg_mbshift_inst_input_cnt + 8'd1;
assign dbg_umma_inst_input_cnt_nxt = dbg_umma_inst_input_cnt + 8'd1;
assign eu2qppu_ldlstmb_req_last = eu2qppu_mma_ls_req_phase0_valid & eu2qppu_mma_ls_req_phase0_client & eu2qppu_mma_ls_req_phase0_pkt.de.ldlstmb.last | 
                                  eu2qppu_mma_ls_req_phase1_valid & eu2qppu_mma_ls_req_phase1_client & eu2qppu_mma_ls_req_phase1_pkt.de.ldlstmb.last ;

wire dbg_stmb_inst_all_done_flag = dbg_stmb_inst_input_cnt == dbg_stmb_inst_done_cnt;
wire dbg_ldmb_inst_all_done_flag = dbg_ldmb_inst_input_cnt == dbg_ldmb_inst_done_cnt;
wire dbg_ldlstmb_inst_all_done_flag = dbg_ldlstmb_inst_input_cnt == dbg_ldltmb_inst_done_cnt;
wire dbg_mbshift_inst_all_done_flag = dbg_mbshift_inst_input_cnt == dbg_mbshift_inst_done_cnt;
//wire dbg_umma_inst_uop_all_done_flag = dbg_umma_inst_input_cnt == dbg_umma_inst_done_cnt;

assign tensor_fe2dbg_debug_info_0      = {dbg_two_wg_valid                          ,
                                          dbg_two_wg_ldlstmb_pop_cnt_zero           ,
                                          dbg_one_wg_valid                          ,
                                          dbg_one_wg_ldlstmb_pop_cnt_zero           ,
                                          dbg_inst_stmb_bankb_set2_ready_to_read    ,
                                          dbg_inst_stmb_bankb_set1_ready_to_read    ,
                                          dbg_inst_stmb_bankb_set0_ready_to_read    ,
                                          dbg_inst_stmb_banka_set2_ready_to_read    ,
                                          dbg_inst_stmb_banka_set1_ready_to_read    ,
                                          dbg_inst_stmb_banka_set0_ready_to_read    ,
                                          dbg_inst_stmb_common_wr_set_sideband_fifo_empty  ,
                                          dbg_inst_stmb_common_wr_set_sideband_fifo_full   ,
                                          dbg_inst_stmb_bankb_rd_temp_sideband_fifo_empty  ,
                                          dbg_inst_stmb_banka_rd_temp_sideband_fifo_empty  ,
                                          dbg_inst_stmb_bankb_rd_temp_sideband_fifo_full   ,
                                          dbg_inst_stmb_banka_rd_temp_sideband_fifo_full   ,
                                          dbg_stmb_inst_all_done_flag               ,
                                          dbg_ldmb_inst_all_done_flag               ,
                                          dbg_ldlstmb_inst_all_done_flag            ,
                                          dbg_mbshift_inst_all_done_flag            ,
                                          //dbg_umma_inst_uop_all_done_flag           ,
                                          dbg_inst_stmb_pa_credit_ifc_idle          ,
                                          dbg_inst_stmb_credit_ifc_idle             ,
                                          dbg_eu2qppu_ldlstmb_req_credit_ifc_idle ,
                                          dbg_matrix_meta_credit_ifc_idle           ,
                                          dbg_matrix_a_credit_ifc_idle              ,
                                          gc_qppu_mma_mb_wr_ctrl_idle               ,
                                          gc_qppu_mma_mb_rd_be_ctrl_idle            ,
                                          gc_qppu_mma_mb_rd_fe_ctrl_idle            ,
                                          gc_qppu_mma_ctrl_idle                    };

assign tensor_fe2dbg_debug_info_1      = {dbg_phase1_b_stmb_req_lt_ack              ,
                                          dbg_phase1_b_stmb_req_eq_ack              ,
                                          dbg_phase1_b_stmb_req_gt_ack              ,
                                          dbg_phase0_b_stmb_req_lt_ack              ,
                                          dbg_phase0_b_stmb_req_eq_ack              ,
                                          dbg_phase0_b_stmb_req_gt_ack              ,
                                          dbg_phase1_a_stmb_req_lt_ack              ,
                                          dbg_phase1_a_stmb_req_eq_ack              ,
                                          dbg_phase1_a_stmb_req_gt_ack              ,
                                          dbg_phase0_a_stmb_req_lt_ack              ,
                                          dbg_phase0_a_stmb_req_eq_ack              ,
                                          dbg_phase0_a_stmb_req_gt_ack              ,
                                          dbg_phase1_b_ldmb_req_lt_ack              ,
                                          dbg_phase1_b_ldmb_req_eq_ack              ,
                                          dbg_phase1_b_ldmb_req_gt_ack              ,
                                          dbg_phase0_b_ldmb_req_lt_ack              ,
                                          dbg_phase0_b_ldmb_req_eq_ack              ,
                                          dbg_phase0_b_ldmb_req_gt_ack              ,
                                          dbg_phase1_a_ldmb_req_lt_ack              ,
                                          dbg_phase1_a_ldmb_req_eq_ack              ,
                                          dbg_phase1_a_ldmb_req_gt_ack              ,
                                          dbg_phase0_a_ldmb_req_lt_ack              ,
                                          dbg_phase0_a_ldmb_req_eq_ack              ,
                                          dbg_phase0_a_ldmb_req_gt_ack              };

assign tensor_fe2dbg_debug_info_2      = {dbg_d1_sfb_rd_valid                       ,
                                          dbg_d0_sfb_rd_valid                       ,
                                          dbg_d1_sfa_rd_valid                       ,
                                          dbg_d0_sfa_rd_valid                       ,
                                          dbg_d1_meta_rd_valid                      ,
                                          dbg_d0_meta_rd_valid                      ,
                                          dbg_d1_a_rd_valid                         ,
                                          dbg_d0_a_rd_valid                         ,
                                          dbg_d0_inst_stmb_valid                    ,
                                          dbg_ldmb_wr_buffer_set1_valid             ,
                                          dbg_ldmb_wr_buffer_set0_valid             ,
                                          dbg_d1_inst_ldmb_valid                    ,
                                          dbg_d0_ldmb_set_buffer_set_id             ,
                                          dbg_ldmb_has_empty_set                    ,
                                          dbg_inst_ldmb_pa_valid                    ,
                                          dbg_inst_ldmb_valid                       ,
                                          dbg_d0_inst_stmb_shape                    ,
                                          dbg_d0_inst_stmb_st_cnt                   ,
                                          dbg_d0_inst_ldmb_shape                    ,
                                          dbg_d0_inst_ldmb_ld_cnt                   };

assign tensor_fe2dbg_debug_info_3      = {dbg_d1_inst_ldlstmb_grant_cnt             ,
                                          dbg_d3_inst_stmb_grant_cnt                ,
                                          dbg_d1_ldmb_rd_req_grant_cnt              ,
                                          dbg_d1_mbshift_rd_req_grant_cnt           ,
                                          dbg_d1_sfb_rd_req_grant_cnt               ,
                                          dbg_d1_sfa_rd_req_grant_cnt               ,
                                          dbg_d1_meta_rd_req_grant_cnt              ,
                                          dbg_d1_a_rd_req_grant_cnt                 
                                          };

assign tensor_fe2dbg_debug_info_4      = {dbg_inst_arb_wr_column_3_client,
                                          dbg_inst_arb_wr_column_2_client,
                                          dbg_inst_arb_wr_column_1_client,
                                          dbg_inst_arb_wr_column_0_client,
                                          dbg_inst_arb_rd_column_3_client,
                                          dbg_inst_arb_rd_column_2_client,
                                          dbg_inst_arb_rd_column_1_client,
                                          dbg_inst_arb_rd_column_0_client};

assign tensor_fe2dbg_debug_info_5      = {dbg_d1_mbshift_rd_valid       ,
                                          dbg_d0_mbshift_rd_valid       ,
                                          dbg_d0_inst_ldlstmb_valid     ,
                                          dbg_inst_arb_wr_column_3_valid,
                                          dbg_inst_arb_wr_column_2_valid,
                                          dbg_inst_arb_wr_column_1_valid,
                                          dbg_inst_arb_wr_column_0_valid,
                                          dbg_inst_arb_rd_column_3_valid,
                                          dbg_inst_arb_rd_column_2_valid,
                                          dbg_inst_arb_rd_column_1_valid,
                                          dbg_inst_arb_rd_column_0_valid};

`ifdef VIVANTE_DV_DEBUG
wire d0_req_uop_dbg_valid = ppu2qppu_req_uop_valid_flopped;
wire d0_req_uop_dbg_aloc = ppu2qppu_req_uop_pkt_flopped.aloc;
wire d0_req_uop_dbg_a_reuse_hit = ppu2qppu_req_uop_pkt_flopped.a_reuse_hit;
";
foreach my ${i} (0..13){
   my ${i_p1} = $i + 1;
   print"
wire d${i_p1}_req_uop_dbg_valid;
wire d${i_p1}_req_uop_dbg_aloc;
wire d${i_p1}_req_uop_dbg_a_reuse_hit;
gc_dr_reg #(1+1+1, {1'd0,1'd0,1'd0})
d${i_p1}_uop_req_dbg_reg(
    .out ({d${i_p1}_req_uop_dbg_valid,d${i_p1}_req_uop_dbg_a_reuse_hit,d${i_p1}_req_uop_dbg_aloc}), 
    .clk (clk), .reset_(reset_), 
    .in  ({d${i}_req_uop_dbg_valid,d${i}_req_uop_dbg_a_reuse_hit,d${i}_req_uop_dbg_aloc})
);
   ";
}
print"
wire req_uop_dbg_aloc = d11_req_uop_dbg_valid ? d11_req_uop_dbg_aloc : 
                        d12_req_uop_dbg_valid ? d12_req_uop_dbg_aloc :
                        d13_req_uop_dbg_valid ? d13_req_uop_dbg_aloc :
                                                d14_req_uop_dbg_aloc ;
wire req_uop_dbg_a_reuse_hit = d11_req_uop_dbg_valid ? d11_req_uop_dbg_a_reuse_hit : 
                               d12_req_uop_dbg_valid ? d12_req_uop_dbg_a_reuse_hit :
                               d13_req_uop_dbg_valid ? d13_req_uop_dbg_a_reuse_hit :
                                                       d14_req_uop_dbg_a_reuse_hit ;
`endif
";
#probe
print"
assign qppu_mem_tensor_cycles_active_inc = qppu_mem_tensor_writes_cycles_active_inc | qppu_mem_tensor_read_cycles_active_inc;
";
print"
endmodule
";

print Standard_Footer();

