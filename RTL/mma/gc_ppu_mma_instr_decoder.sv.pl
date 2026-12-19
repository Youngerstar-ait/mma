use strict vars;
use v_gen;
use flops;
use global_settings;
use cb_data_settings;
use chip_top_config;
use chip_config;
use ppu_top_settings;
use dppu_interface_settings;
use port_gen;

print Standard_Header();

my $module_name="gc_ppu_mma_instr_decoder";
my $aqarch = $ENV{AQARCH};
my $interface_csv_path = "${aqarch}/chip/interface/ppus";

print "
module ${module_name} (/*AUTOARG*/);

`include \"ppus_data.svh\"
//`ifdef ASSERT_ON
//`include \"std_ovl_defines.h\"
//`endif
";

print "
input grpsch2cbdata_mma_instr_info_t instr_info;
input [",$gr_storage_mma_gr_data_reg_width-1,":0] gr_data_reg;
input [1:0] qppu_id;

output cbdata2ppu_mma_instr_common_info_t cbdata2ppu_mma_instr_common_info_pkt;
output cbdata2ppu_mma_instr_info_t cbdata2ppu_mma_instr_info_pkt;

output cbdata2dppu_mma_instr_common_info_t cbdata2dppu_mma_instr_common_info_pkt;
output cbdata2dppu_mma_instr_info_t cbdata2dppu_mma_instr_info_pkt;
";



print "
//from instr word
instr_layout_gumma_t umma_instr_word;
assign umma_instr_word = instr_info.instr_word.gumma_layout;
instr_layout_gldlstmb_t ldlstmb_instr_word;
assign ldlstmb_instr_word = instr_info.instr_word.gldlstmb_layout;
instr_layout_gmbshift_t mbshift_instr_word;
assign mbshift_instr_word = instr_info.instr_word.gmbshift_layout;
instr_layout_gtembar_t tembar_instr_word;
assign tembar_instr_word = instr_info.instr_word.gtembar_layout;

wire [11:0] instr_age = instr_info.age;
wire [",$group_number_width-1,":0] group_number = instr_info.group_number;
wire [$bwg_id_bit_width-1:0] local_bwg_id = instr_info.local_bwg_id;
`ifdef VIVANTE_DV_DEBUG
wire [$pc_width-1:0] PC_plus_one = instr_info.pcplus1;
`endif

//gumma
wire [9:0]                        umma_opcode = umma_instr_word.opcode;
wire                              umma_aloc = umma_instr_word.aloc;
wire [2:0]                        umma_kind = umma_instr_word.kind;
wire [3:0]                        umma_dscale = umma_instr_word.dscale;
wire                              umma_wg_cnt = umma_instr_word.wgcnt;
wire                              umma_sp = umma_instr_word.sp;
wire [1:0]                        umma_bs = umma_instr_word.bs;
wire                              umma_mask_en = umma_instr_word.mask_en;
wire                              umma_ws = umma_instr_word.ws;
wire                              umma_a_keep = umma_instr_word.a_keep;
wire                              umma_a_reuse = umma_instr_word.a_reuse;
wire                              umma_b_keep = umma_instr_word.b_keep;
wire                              umma_b_reuse = umma_instr_word.b_reuse;
wire [1:0]                        umma_b_buf_sel = umma_instr_word.b_bufsel;
wire                              umma_acc = instr_info.gp_src0;

wire                              umma_a_is_gz = umma_instr_word.matrix_a == 7'h7e;
wire                              umma_b_is_gz = umma_instr_word.matrix_b == 7'h7e;
wire                              umma_d_is_gz = umma_instr_word.matrix_d == 7'h7e;
wire                              umma_meta_is_gz = umma_instr_word.sp_meta == 7'h7e;
wire                              umma_sfa_is_gz = umma_instr_word.sfa == 7'h7e;
wire                              umma_sfb_is_gz = umma_instr_word.sfb == 7'h7e;
wire                              umma_mask_is_gz = umma_instr_word.mask == 7'h7e;

//umma from instr desc
wire                              umma_idesc_is_gz = umma_instr_word.idesc == 7'h7e;
wire [31:0]                       umma_idesc = umma_idesc_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32-1,":",64+32+64,"];
wire [1:0]                        umma_sp_sel    = umma_idesc[1:0];
wire                              umma_int_clamp = umma_idesc[3];
wire [2:0]                        umma_a_type    = umma_idesc[9:7];
wire [2:0]                        umma_b_type    = (umma_kind == 3'd5) ? {1'b0,umma_idesc[11:10]} : umma_idesc[12:10];
wire [1:0]                        umma_d_type    = umma_idesc[5:4];
wire                              umma_a_neg     = umma_idesc[13];
wire                              umma_b_neg     = umma_idesc[14];
wire                              umma_a_trans   = umma_idesc[15];
wire                              umma_b_trans   = umma_idesc[16];
wire [5:0]                        umma_n_size    = umma_idesc[22:17];
wire [3:0]                        umma_m_size    = ((umma_kind == 3'h0)|(umma_kind == 3'h1)|(umma_kind == 3'h2)|(umma_kind == 3'h3)) ? umma_idesc[28:25] : {2'h0,umma_idesc[28:27]};
wire [1:0]                        umma_max_shift = umma_idesc[31:30];
wire [1:0]                        umma_sfb_id    = umma_idesc[5:4];
wire [1:0]                        umma_sfa_id    = umma_idesc[30:29];
wire                              umma_bs_type   = umma_idesc[23];//Scale factor data type

//gldlstmb
wire [9:0]                        ldlstmb_opcode = ldlstmb_instr_word.opcode;
wire [1:0]                        ldlstmb_multicast = ldlstmb_instr_word.multicast;
wire [1:0]                        ldlstmb_decompress = ldlstmb_instr_word.decompress;
wire                              ldlstmb_wg_cnt = ldlstmb_instr_word.wgcnt;
wire [2:0]                        ldlstmb_shape = ldlstmb_instr_word.shape;
wire [6:0]                        ldlstmb_src0_addr = ldlstmb_instr_word.src0;
wire                              ldlstmb_src0_is_gz = ldlstmb_src0_addr == 7'h7e;
wire [6:0]                        ldlstmb_src1_addr = ldlstmb_instr_word.src1;
wire                              ldlstmb_src1_is_gz = ldlstmb_src1_addr == 7'h7e;

//gmbshift
wire [9:0]                        mbshift_opcode = mbshift_instr_word.opcode;
wire                              mbshift_wg_cnt = mbshift_instr_word.wgcnt;
wire [6:0]                        mbshift_src0_addr = mbshift_instr_word.src0;
wire                              mbshift_src0_is_gz = mbshift_src0_addr == 7'h7e;

//gtembar
wire [9:0]                        tembar_opcode = tembar_instr_word.opcode;
wire                              tembar_multicast = tembar_instr_word.multicast;
wire                              tembar_wg_cnt = tembar_instr_word.wgcnt;

wire [6:0]                        tembar_src0_addr = tembar_instr_word.src0;
wire                              tembar_src0_is_gz = tembar_src0_addr == 7'h7e;
wire [6:0]                        tembar_src1_addr = tembar_instr_word.src1;
wire                              tembar_src1_is_imm = tembar_src1_addr == 7'd127;
wire                              tembar_src1_is_gz = tembar_src1_addr == 7'h7e;
wire [15:0]                       tembar_imm = tembar_instr_word.imm16;

wire [", $sgm_wg_rank_bit_width-1, ":0]                        tembar_wg_rank = tembar_src0_is_gz ? ${sgm_wg_rank_bit_width}'b0 : gr_data_reg[24+:$sgm_wg_rank_bit_width];
";


print "
wire [9:0] opcode = umma_opcode | ldlstmb_opcode | mbshift_opcode | tembar_opcode;
//ppu
assign cbdata2ppu_mma_instr_common_info_pkt.opcode = (opcode == OPCODE_G_UMMA)    ? umma_opcode :
                                                     (opcode == OPCODE_G_LDLSTMB) ? ldlstmb_opcode :
                                                     (opcode == OPCODE_G_MBSHIFT) ? mbshift_opcode : tembar_opcode;
assign cbdata2ppu_mma_instr_common_info_pkt.wg_cnt = (opcode == OPCODE_G_UMMA)    ? umma_wg_cnt :
                                                     (opcode == OPCODE_G_LDLSTMB) ? ldlstmb_wg_cnt :
                                                     (opcode == OPCODE_G_MBSHIFT) ? mbshift_wg_cnt : tembar_wg_cnt;
assign cbdata2ppu_mma_instr_common_info_pkt.instr_age = instr_age;
assign cbdata2ppu_mma_instr_common_info_pkt.group_number = group_number;
assign cbdata2ppu_mma_instr_common_info_pkt.qppu_id = qppu_id;
assign cbdata2ppu_mma_instr_common_info_pkt.local_bwg_id = local_bwg_id;
`ifdef VIVANTE_DV_DEBUG
assign cbdata2ppu_mma_instr_common_info_pkt.PC_plus_one = PC_plus_one;
`endif

//dppu
assign cbdata2dppu_mma_instr_common_info_pkt.opcode = (opcode == OPCODE_G_UMMA)    ? umma_opcode :
                                                      (opcode == OPCODE_G_LDLSTMB) ? ldlstmb_opcode :
                                                      (opcode == OPCODE_G_MBSHIFT) ? mbshift_opcode : tembar_opcode;
assign cbdata2dppu_mma_instr_common_info_pkt.wg_cnt = (opcode == OPCODE_G_UMMA) ? umma_wg_cnt :
                                                      (opcode == OPCODE_G_LDLSTMB) ? ldlstmb_wg_cnt :
                                                      (opcode == OPCODE_G_MBSHIFT) ? mbshift_wg_cnt : tembar_wg_cnt;
assign cbdata2dppu_mma_instr_common_info_pkt.instr_age = instr_age;
assign cbdata2dppu_mma_instr_common_info_pkt.group_number = group_number;
assign cbdata2dppu_mma_instr_common_info_pkt.qppu_id = qppu_id;
assign cbdata2dppu_mma_instr_common_info_pkt.local_bwg_id = local_bwg_id;
`ifdef VIVANTE_DV_DEBUG
assign cbdata2dppu_mma_instr_common_info_pkt.PC_plus_one = PC_plus_one;
`endif
";

print "
//ppu umma
ppu_umma_info_t g_1wg_umma_info;
ppu_ldlstmb_info_t g_1wg_ldlstmb_info;
ppu_mbshift_info_t g_1wg_mbshift_info;
ppu_tembar_info_t g_1wg_tembar_info;

assign g_1wg_umma_info.aloc      = umma_aloc     ;
assign g_1wg_umma_info.kind      = umma_kind     ;
assign g_1wg_umma_info.acc       = umma_acc      ;
assign g_1wg_umma_info.dscale    = umma_dscale   ;
assign g_1wg_umma_info.sp        = umma_sp       ;
assign g_1wg_umma_info.bs        = umma_bs       ;
assign g_1wg_umma_info.bs_type   = umma_bs_type  ;
assign g_1wg_umma_info.mask_en   = umma_mask_en  ;
assign g_1wg_umma_info.ws        = umma_ws       ;
assign g_1wg_umma_info.a_keep    = umma_a_keep   ;
assign g_1wg_umma_info.a_reuse   = umma_a_reuse  ;
assign g_1wg_umma_info.b_keep    = umma_b_keep   ;
assign g_1wg_umma_info.b_reuse   = umma_b_reuse  ;
assign g_1wg_umma_info.b_buf_sel = umma_b_buf_sel;
assign g_1wg_umma_info.sp_sel    = umma_sp_sel   ;
assign g_1wg_umma_info.int_clamp = umma_int_clamp;
assign g_1wg_umma_info.a_type    = umma_a_type   ;
assign g_1wg_umma_info.b_type    = umma_b_type   ;
assign g_1wg_umma_info.d_type    = umma_d_type   ;
assign g_1wg_umma_info.a_neg     = umma_a_neg    ;
assign g_1wg_umma_info.b_neg     = umma_b_neg    ;
assign g_1wg_umma_info.a_trans   = umma_a_trans  ;
assign g_1wg_umma_info.b_trans   = umma_b_trans  ;
assign g_1wg_umma_info.n_size    = umma_n_size   ;
assign g_1wg_umma_info.m_size    = umma_m_size   ;
assign g_1wg_umma_info.max_shift = umma_max_shift;
assign g_1wg_umma_info.sfa_id    = umma_sfa_id   ;
assign g_1wg_umma_info.sfb_id    = umma_sfb_id   ;
assign g_1wg_umma_info.a_ls_desc = umma_a_is_gz ? 64'd0 : gr_data_reg[63:0];
assign g_1wg_umma_info.b_ls_desc = umma_b_is_gz ? 64'd0 : gr_data_reg[",64+32+64-1,":",64+32,"];
assign g_1wg_umma_info.meta_mb_addr = umma_meta_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32+32+256+32-1,":",64+32+64+32+32+32+256,"];
assign g_1wg_umma_info.sfa_mb_addr  = umma_sfa_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32-1,":",64+32+64+32,"];
assign g_1wg_umma_info.sfb_mb_addr  = umma_sfb_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32+32-1,":",64+32+64+32+32,"];
assign g_1wg_umma_info.d_mb_addr    = umma_d_is_gz ? 32'd0 : gr_data_reg[",64+32-1,":64];
assign g_1wg_umma_info.mask_data    = umma_ws ? {64'd0,(umma_mask_is_gz ? 64'd0 : gr_data_reg[",64+32+64+32+64-1,":",64+32+64+32,"])} 
                                              : (umma_mask_is_gz ? 128'd0 : gr_data_reg[",64+32+64+32+32+32+128-1,":",64+32+64+32+32+32,"]);


//ldlstmb
assign g_1wg_ldlstmb_info.reserved   = '0;
assign g_1wg_ldlstmb_info.ls_desc    = ldlstmb_src0_is_gz ? 64'd0 : gr_data_reg[63:0];
assign g_1wg_ldlstmb_info.mb_addr    = ldlstmb_src1_is_gz ? 32'd0 : gr_data_reg[95:64];
assign g_1wg_ldlstmb_info.shape      = ldlstmb_shape;
assign g_1wg_ldlstmb_info.multicast  = ldlstmb_multicast;
assign g_1wg_ldlstmb_info.decompress = ldlstmb_decompress;

//tembar
assign g_1wg_tembar_info.reserved   = '0;
assign g_1wg_tembar_info.mbar_addr  = tembar_src0_is_gz ? 18'd0 : gr_data_reg[17:0];
assign g_1wg_tembar_info.wg_mask    = tembar_multicast ? (tembar_src1_is_gz ? 16'd0 : tembar_src1_is_imm ? tembar_imm : gr_data_reg[",64+16-1,":64]) : (16'b1 << tembar_wg_rank);
assign g_1wg_tembar_info.multicast  = tembar_multicast;

//mbshift
assign g_1wg_mbshift_info.reserved  = '0;
assign g_1wg_mbshift_info.mb_addr   = mbshift_src0_is_gz ? 32'd0 : gr_data_reg[31:0];

assign cbdata2ppu_mma_instr_info_pkt = (opcode == OPCODE_G_UMMA)    ? g_1wg_umma_info :
                                       (opcode == OPCODE_G_LDLSTMB) ? g_1wg_ldlstmb_info :
                                       (opcode == OPCODE_G_MBSHIFT) ? g_1wg_mbshift_info : g_1wg_tembar_info;

";

print "
//dppu umma
dppu_umma_info_t g_2wg_umma_info;
dppu_ldlstmb_info_t g_2wg_ldlstmb_info;
dppu_mbshift_info_t g_2wg_mbshift_info;
dppu_tembar_info_t g_2wg_tembar_info;

assign g_2wg_umma_info.aloc      = umma_aloc     ;
assign g_2wg_umma_info.kind      = umma_kind     ;
assign g_2wg_umma_info.acc       = umma_acc      ;
assign g_2wg_umma_info.dscale    = umma_dscale   ;
assign g_2wg_umma_info.sp        = umma_sp       ;
assign g_2wg_umma_info.bs        = umma_bs       ;
assign g_2wg_umma_info.bs_type   = umma_bs_type  ;
assign g_2wg_umma_info.mask_en   = umma_mask_en  ;
assign g_2wg_umma_info.ws        = umma_ws       ;
assign g_2wg_umma_info.a_keep    = umma_a_keep   ;
assign g_2wg_umma_info.a_reuse   = umma_a_reuse  ;
assign g_2wg_umma_info.b_keep    = umma_b_keep   ;
assign g_2wg_umma_info.b_reuse   = umma_b_reuse  ;
assign g_2wg_umma_info.b_buf_sel = umma_b_buf_sel;
assign g_2wg_umma_info.sp_sel    = umma_sp_sel   ;
assign g_2wg_umma_info.int_clamp = umma_int_clamp;
assign g_2wg_umma_info.a_type    = umma_a_type   ;
assign g_2wg_umma_info.b_type    = umma_b_type   ;
assign g_2wg_umma_info.d_type    = umma_d_type   ;
assign g_2wg_umma_info.a_neg     = umma_a_neg    ;
assign g_2wg_umma_info.b_neg     = umma_b_neg    ;
assign g_2wg_umma_info.a_trans   = umma_a_trans  ;
assign g_2wg_umma_info.b_trans   = umma_b_trans  ;
assign g_2wg_umma_info.n_size    = umma_n_size   ;
assign g_2wg_umma_info.m_size    = umma_m_size   ;
assign g_2wg_umma_info.max_shift = umma_max_shift;
assign g_2wg_umma_info.sfa_id    = umma_sfa_id   ;
assign g_2wg_umma_info.sfb_id    = umma_sfb_id   ;
assign g_2wg_umma_info.a_ls_desc = umma_a_is_gz ? 64'd0 : gr_data_reg[63:0];
assign g_2wg_umma_info.b_ls_desc = umma_b_is_gz ? 64'd0 : gr_data_reg[",64+32+64-1,":",64+32,"];
assign g_2wg_umma_info.meta_mb_addr = umma_meta_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32+32+256+32-1,":",64+32+64+32+32+32+256,"];
assign g_2wg_umma_info.sfa_mb_addr  = umma_sfa_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32-1,":",64+32+64+32,"];
assign g_2wg_umma_info.sfb_mb_addr  = umma_sfb_is_gz ? 32'd0 : gr_data_reg[",64+32+64+32+32+32-1,":",64+32+64+32+32,"];
assign g_2wg_umma_info.d_mb_addr    = umma_d_is_gz ? 32'd0 : gr_data_reg[",64+32-1,":64];
assign g_2wg_umma_info.mask_data    = umma_ws ? {192'd0,(umma_mask_is_gz ? 64'd0 : gr_data_reg[",64+32+64+32+64-1,":",64+32+64+32,"])} 
                                              : (umma_mask_is_gz ? 256'd0 : gr_data_reg[",64+32+64+32+32+32+256-1,":",64+32+64+32+32+32,"]);

//ldlstmb
assign g_2wg_ldlstmb_info.reserved   = '0;
assign g_2wg_ldlstmb_info.ls_desc    = ldlstmb_src0_is_gz ? 64'd0 : gr_data_reg[63:0];
assign g_2wg_ldlstmb_info.mb_addr    = ldlstmb_src1_is_gz ? 32'd0 : gr_data_reg[95:64];
assign g_2wg_ldlstmb_info.shape      = ldlstmb_shape;
assign g_2wg_ldlstmb_info.multicast  = ldlstmb_multicast;
assign g_2wg_ldlstmb_info.decompress = ldlstmb_decompress;

//tembar
assign g_2wg_tembar_info.reserved   = '0;
assign g_2wg_tembar_info.mbar_addr  = tembar_src0_is_gz ? 18'd0 : gr_data_reg[17:0];
assign g_2wg_tembar_info.wg_mask    = tembar_multicast ? (tembar_src1_is_gz ? 16'd0 : tembar_src1_is_imm ? tembar_imm : gr_data_reg[",64+16-1,":64]) : (16'b1 << tembar_wg_rank);
assign g_2wg_tembar_info.multicast  = tembar_multicast;

//mbshift
assign g_2wg_mbshift_info.reserved  = '0;
assign g_2wg_mbshift_info.mb_addr   = mbshift_src0_is_gz ? 32'd0 : gr_data_reg[31:0];

assign cbdata2dppu_mma_instr_info_pkt = (opcode == OPCODE_G_UMMA)    ? g_2wg_umma_info :
                                        (opcode == OPCODE_G_LDLSTMB) ? g_2wg_ldlstmb_info :
                                        (opcode == OPCODE_G_MBSHIFT) ? g_2wg_mbshift_info : g_2wg_tembar_info;

";


print "
endmodule
";

print Standard_Footer();

