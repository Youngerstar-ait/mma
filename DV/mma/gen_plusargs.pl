
#!/usr/bin/perl
use strict;
use warnings;

my $outfile = shift @ARGV // "psc_plusargs.sv";
my @fields = (
    # name,                             type,                       kind,           plusarg_name,                   default_value
    ['req_opcode',                      'ppuseOpcode',              'enum',         'opcode',                       'OPCODE_LOAD'],
    ['req_group_number',                'psctSgId',                 'int',          'group_number',                 '0'],
    ['req_srcp',                        'psctSrcP',                 'int',          'srcp',                         '0'],
    ['req_only_ebb_flag',               'bit',                      'int',          'only_ebb_flag',                '0'],
    ['req_src0_ext',                    'bit',                      'int',          'src0_ext',                     '0'],
    ['req_src1_ext',                    'bit',                      'int',          'src1_ext',                     '0'],
    ['req_mem_format',                  'ldst_data_format_enum_t',  'enum',         'mem_format',                   'LDST_DATA_FORMAT_U8'],
    ['req_match_bitwidth',              'bit',                      'int',          'match_bitwidth',               '0'],
    ['req_reduce_format',               'reduce_format_enum_t',     'enum',         'reduce_format',                'REDUCE_FORMAT_FP32'],
    ['req_atom_op',                     'atom_op_enum_t',           'enum',         'atom_op',                      'ATOM_ADD'],
    ['req_atom_format',                 'psctAtomFormat',           'int',          'atom_format',                  '0'],
    ['req_loadred_format',              'psctLoadredFormat',        'int',          'loadred_format',               '0'],
    ['req_reduce_operand',              'loadred_op_enum_t',        'enum',         'reduce_operand',               'LOADRED_ADD'],
    ['req_prefetch_size',               'pf_size_enum_t',           'enum',         'prefetch_size',                'PF_128B'],
    ['req_cctrl_op',                    'cctrl_op_enum_t',          'enum',         'cctrl_op',                     'FLUSH_INV'],
    ['req_cache_ext',                   'bit',                      'int',          'cache_ext',                    '0'],
    ['req_mshape',                      'mshape_enum_t',            'enum',         'mshape',                       'M8N8'],
    ['req_mnum',                        'psceMnum',                 'enum',         'mnum',                         'x1'],
    ['req_mfmt',                        'mfmt_enum_t',              'enum',         'mfmt',                         'MFMT_B16'],
    ['req_ldgstl_cp_size',              'ldgstl_cp_size_enum_t',    'enum',         'ldgstl_cp_size',               'CP_4B'],
    ['req_g_rcnt_imm',                  'int',                      'int',          'g_rcnt_imm',                   '4'],
    ['req_g_rcnt_reg_type',             'bit',                      'int',          'g_rcnt_reg_type',              '0'],
    ['req_tac_dir',                     'bit',                      'int',          'tac_dir',                      '0'],
    ['req_tac_onecomp',                 'bit',                      'int',          'tac_onecomp',                  '0'],
    ['req_tac_mbaren',                  'bit',                      'int',          'tac_mbaren',                   '0'],
    ['req_tac_desc_pf',                 'bit',                      'int',          'tac_desc_pf',                  '0'],
    ['req_tac_dim',                     'psceTacDim',               'enum',         'tac_dim',                      'tac_dim_1D'],
    ['req_tac_info',                    'bit',                      'int',          'tac_info',                     '0'],
    ['req_last_instr_of_sg',            'bit',                      'int',          'last_instr_of_sg',             '0'],
    ['req_qppu_id',                     'psctQppuId',               'int',          'qppu_id',                      '0'],
    # CB source PPU: which PPU-side cbdata2dppu input (_0 from PPU0 CB,
    # _1 from PPU1 CB) a 2WG instruction enters gc_dppu_mma_ctrl through.
    # Only meaningful in dut_dppu_2ppu mode; -1 = randomized, default 0.
    ['req_ppu_id',                      'bit',                      'int',          'ppu_id',                       '0'],
    ['req_pcplus1_mode',                'pscePcPlusOneMode',        'enum',         'pcplus1_mode' ,                'pscvZero'],
    ['req_bar_id',                      'psctBarrierID',            'int',          'bar_id',                       '0'],
    ['req_bar_mode',                    'psceBarrierMode',          'enum',         'bar_mode',                     'sync'],
    ['req_bar_expect_cnt',              'psctBarExpectCnt',         'int',          'bar_expect_cnt',               '32'],
    ['req_bar_wait_fence_flag',         'bit',                      'int',          'bar_wait_fence_flag',          '0'],
    ['req_bar_reduce_result',           'psctBarRedResult',         'int',          'bar_reduce_result',            '0'],
    ['req_bar_dep_id',                  'psctBarDepId',             'int',          'bar_dep_id',                   '0'],
    ['req_bar_group_number',            'psctBarGroupNum',          'int',          'bar_group_number',             '0'],
    ['req_bar_sg_id_in_wg',             'psctBarSgIdInWg',          'int',          'bar_sg_id_in_wg',              '0'],
    ['req_bar_work_group_number',       'psctBarWgNum',             'int',          'bar_work_group_number',        '0'],
    ['req_barrier_lifetime',            'int',                      'int',          'barrier_lifetime',             '0'],
    ['req_bwg_barrier_mode',            'psceBwgBarrierMode',       'enum',         'bwg_barrier_mode',             'bwg_bar_arv_wait'],
    ['req_bus_id',                      'psceBusId',                'enum',         'bus_id'        ,               'pscvInstr'],
    ['req_stateload_cfi_op',            'stateload_cfi_op_enum_t',  'enum',         'stateload_cfi_op',             'STATELOAD_INV'],
    ['req_stateload_cfi_type',          'stateload_cfi_type_enum_t','enum',         'stateload_cfi_type',           'STATELOAD_UVMID'],
    ['req_cfi_datacache',               'bit',                      'int',          'cfi_datacache',                 '1'],
    ['req_cfi_mbarcache',               'bit',                      'int',          'cfi_mbarcache',                 '0'],
    ['req_cfi_inject',                  'bit',                      'int',          'cfi_inject',                    '0'],
    ['req_conv_src_data_type_float',    'conv_data_type_enum_t',    'enum',         'conv_src_data_type_float',     'CONV_DATA_TYPE_FP32'],
    ['req_conv_src_data_type_int',      'conv_data_type_enum_t',    'enum',         'conv_src_data_type_int',       'CONV_DATA_TYPE_U32'],
    ['req_conv_dst_data_type_float',    'conv_data_type_enum_t',    'enum',         'conv_dst_data_type_float',     'CONV_DATA_TYPE_FP32'],
    ['req_conv_dst_data_type_int',      'conv_data_type_enum_t',    'enum',         'conv_dst_data_type_int',       'CONV_DATA_TYPE_U32'],
    ['req_enable_ebb',                  'bit',                      'int',          'enable_ebb',                   '0'],
    ['req_sgsync_mode',                 'sg_sync_mode_enum_t',      'enum',         'sgsync_mode',                  'SG_SYNC_MODE_ALL'],
    ['req_movs2g_mode',                 'psceMovs2gMode',           'enum',         'movs2g_mode',                  'WGBarCnt'],
    ['req_movs2g_size',                 'psctMovs2gSize',           'int',          'movs2g_size',                  '31'],
    ['req_movs2g_offset',               'psctMovs2gOffset',         'int',          'movs2g_offset',                '0'],
    ['req_movb2g_id',                   'psctMovb2gId',             'int',          'movb2g_id',                    '0'],
    # CB source PPU: which PPU-side cbdata2dppu input (_0 from PPU0 CB,
    # _1 from PPU1 CB) a 2WG instruction enters gc_dppu_mma_ctrl through.
    # Only meaningful in dut_dppu_2ppu mode; -1 = randomized, default 0.
    ['req_ppu_id',                      'bit',                      'int',          'ppu_id',                       '0'],
    #--------------------------------------------------------------------------
    # MMA instruction info fields (cbdata2ppu_mma_instr_info_t / dppu_mma2ppu_mma_instr_info_t)
    # Source: cbdata2ppumma_base_args.svh, dppu2ppumma_base_args.svh
    #--------------------------------------------------------------------------
    # UMMA group (g_umma)
    ['req_a_ls_desc',                   'bit[63:0]',          'longint',          'a_ls_desc',                   '-1'],
    ['req_b_ls_desc',                   'bit[63:0]',          'longint',          'b_ls_desc',                   '-1'],
    ['req_aloc',                        'bit',                      'int',          'aloc',                        '0'],
    ['req_kind',                        'int',             'int',          'kind',                        '0'],
    ['req_a_type',                      'int',            'int',          'a_type',                      '0'],
    ['req_b_type',                      'int',            'int',          'b_type',                      '0'],
    ['req_d_type',                      'int',            'int',          'd_type',                      '0'],
    ['req_acc',                         'bit',                      'int',          'acc',                         '0'],
    ['req_dscale',                      'int',           'int',          'dscale',                      '0'],
    ['req_sp',                          'bit',                      'int',          'sp',                          '0'],
    ['req_sp_sel',                      'int',            'int',          'sp_sel',                      '0'],
    ['req_bs',                          'int',               'int',          'bs',                          '0'],
    ['req_bs_type',                     'bit',                      'int',          'bs_type',                     '0'],
    ['req_mask_en',                     'bit',                      'int',          'mask_en',                     '0'],
    ['req_ws',                          'bit',                      'int',          'ws',                          '0'],
    ['req_a_keep',                      'bit',                      'int',          'a_keep',                      '0'],
    ['req_a_reuse',                     'bit',                      'int',          'a_reuse',                     '0'],
    ['req_b_keep',                      'bit',                      'int',          'b_keep',                      '0'],
    ['req_b_reuse',                     'bit',                      'int',          'b_reuse',                     '0'],
    ['req_b_buf_sel',                   'int',          'int',          'b_buf_sel',                   '0'],
    ['req_int_clamp',                   'bit',                      'int',          'int_clamp',                   '0'],
    ['req_a_trans',                     'bit',                      'int',          'a_trans',                     '0'],
    ['req_b_trans',                     'bit',                      'int',          'b_trans',                     '0'],
    ['req_a_neg',                       'bit',                      'int',          'a_neg',                       '0'],
    ['req_b_neg',                       'bit',                      'int',          'b_neg',                       '0'],
    ['req_m_size',                      'int',            'int',          'm_size',                      '-1'],
    ['req_n_size',                      'int',            'int',          'n_size',                      '4'],
    ['req_max_shift',                   'int',         'int',          'max_shift',                   '0'],
    ['req_sfb_id',                      'int',            'int',          'sfb_id',                      '0'],
    ['req_sfa_id',                      'int',            'int',          'sfa_id',                      '0'],
    ['req_meta_mb_addr',                'int',       'int',          'meta_mb_addr',                '-1'],
    ['req_sfa_mb_addr',                 'int',        'int',          'sfa_mb_addr',                 '-1'],
    ['req_sfb_mb_addr',                 'int',        'int',          'sfb_mb_addr',                 '-1'],
    ['req_d_mb_addr',                   'int',          'int',          'd_mb_addr',                   '-1'],
    ['req_mask_data',                   'bit [255:0]',         'longint',          'mask_data',                   '0'],

    # LDLSTMB group (g_ldlstmb)
    ['req_ls_desc',                     'int',        'int',          'ls_desc',                     '0'],
    ['req_mb_addr',                     'int',        'int',          'mb_addr',                     '-1'],      # shared: g_ldlstmb, g_mbshift
    ['req_shape',                       'int',                      'int',          'shape',                       '0'],
    ['req_multicast',                   'int',                      'int',          'multicast',                   '0'],
    ['req_decompress',                  'int',                      'int',          'decompress',                  '0'],

    # TCBAR group (g_tcmbar)
    ['req_local_bwg_id',                'int',     'int',          'local_bwg_id',                '0'],
    ['req_mbar_addr',                   'int',       'int',          'mbar_addr',                   '0'],
    ['req_wg_mask',                     'int',         'int',          'wg_mask',                     '0'],
    # COMMON INFO
    ['req_wg_cnt',                      'bit',                      'int',          'wg_cnt',                      '0'],
    ['req_age',                         'int',         'int',          'age',                         '-1'],

    # MBALLOC group (g_mballoc, cbctrl2dppu_mma_mb_alloc port); dealloc derived by bench
    ['req_alloc_size',         'bit',         'int',          'alloc_size',        '1'],
    ['req_mode',               'bit',          'int',          'mode',              '-1'],
    ['req_align',              'bit',         'int',          'align',             '0'],
    ['req_bwg_id',             'bit',         'int',          'bwg_id',            '-1'],
    ['req_dest_gr_en',         'bit',         'int',          'dest_gr_en',        '1'],
    ['req_dest_gr_paddr',      'bit',         'int',          'dest_gr_paddr',     '-1'],
    ['req_dest_gp_addr',       'bit',         'int',          'dest_gp_addr',      '-1'],
    ['req_wr_dec_id',          'bit',         'int',          'wr_dec_id',         '-1'],
    # MBDEALLOC payload (g_mbdealloc): directed mask only (no randomize)
    ['req_dealloc_mask',       'bit',        'int',          'dealloc_mask',      '0'],
    # per-instr UMMA issue gap (cycles): the instruction picks its own PPU's
    # variant by ppu_id (2WG/MBALLOC broadcast clones take their side's value).
    ['req_ppu0_mma_issue_gap_cycle', 'int', 'int', 'ppu0_mma_issue_gap_cycle', '0'],
    ['req_ppu1_mma_issue_gap_cycle', 'int', 'int', 'ppu1_mma_issue_gap_cycle', '0'],
);

# The only fields that use an explicit rand_en bit. These are exactly the
# 37 fields whose defaults were previously set to -1 in random_test_mode.
my %randomizable_fields = map { $_ => 1 } qw(
    opcode
    qppu_id
    group_number
    only_ebb_flag
    src0_ext
    src1_ext
    mem_format
    match_bitwidth
    reduce_format
    atom_op
    atom_format
    loadred_format
    reduce_operand
    prefetch_size
    cctrl_op
    cache_ext
    mshape
    mnum
    mfmt
    ldgstl_cp_size
    g_rcnt_imm
    g_rcnt_reg_type
    tac_dir
    tac_onecomp
    tac_mbaren
    tac_desc_pf
    tac_dim
    tac_info
    last_instr_of_sg
    pcplus1_mode
    bar_id
    bar_mode
    bar_expect_cnt
    bar_wait_fence_flag
    bar_reduce_result
    bar_dep_id
    bar_group_number
    bwg_barrier_mode
    conv_src_data_type_float
    conv_src_data_type_int
    conv_dst_data_type_float
    conv_dst_data_type_int
    enable_ebb
    sgsync_mode
);

open(my $fh, '>', $outfile) or die "Cannot open $outfile: $!";
print $fh <<'EOF';
//=============================================================================
// Project  : ppus_ctrl
//
// File Name: psc_plusargs.sv
//
// Version:   Version 2.0

// Code created by Perl script
//=============================================================================
// Description: Plusargs for psc
//=============================================================================

`ifndef PSC_PLUSARGS__SV
`define PSC_PLUSARGS__SV

`define get_args_int(ARG_NAME, DEFAULT_VAL) \
    if (clp.get_arg_value($sformatf("+``ARG_NAME``="), arg)) begin \
        if (arg == "-1") begin \
            ARG_NAME = -1; \
        end \
        else begin \
            ARG_NAME = arg.atoi(); \
        end \
        `uvm_info("", $sformatf("GET ``ARG_NAME`` from plusarg: %0s", arg), UVM_HIGH) \
    end \
    else begin \
        ARG_NAME = DEFAULT_VAL; \
        `uvm_info("", $sformatf("DIDNOT GET ``ARG_NAME`` from plusarg, default: %0d", ARG_NAME), UVM_HIGH) \
    end

// 64-bit variant of get_args_int: string.atoi() truncates above 2^31-1 and
// SystemVerilog has no 64-bit string->int method, so wide defaults
// (a_ls_desc/b_ls_desc bit[63:0], mask_data bit[255:0]) must be parsed by
// $value$plusargs into a longint temp.
`define get_args_longint(ARG_NAME, DEFAULT_VAL) \
    begin \
        longint ``ARG_NAME``_tmp; \
        if ($value$plusargs("``ARG_NAME``=%d", ``ARG_NAME``_tmp)) begin \
            ARG_NAME = ``ARG_NAME``_tmp; \
            `uvm_info("", $sformatf("GET ``ARG_NAME`` from plusarg: %0d", ARG_NAME), UVM_HIGH) \
        end \
        else begin \
            ARG_NAME = DEFAULT_VAL; \
            `uvm_info("", $sformatf("DIDNOT GET ``ARG_NAME`` from plusarg, default: %0d", ARG_NAME), UVM_HIGH) \
        end \
    end

`define get_args_enum(ARG_NAME, ENUM_TYPE, DEFAULT_VAL) \
    if (clp.get_arg_value($sformatf("+``ARG_NAME``="), arg)) begin \
        ENUM_TYPE ``ARG_NAME``_tmp; \
        if (arg == "-1") begin \
            ARG_NAME = -1; \
        end \
        else begin \
            assert(uvm_enum_wrapper#(ENUM_TYPE)::from_name(arg, ``ARG_NAME``_tmp)) \
                else `uvm_fatal("ENUM_MIS", $sformatf("%0s is not ENUM_TYPE member", arg)) \
            ARG_NAME = ``ARG_NAME``_tmp; \
        end \
        //`uvm_info("", $sformatf("GET ``ARG_NAME`` from plusarg: %0s", arg), UVM_HIGH) \
    end \
    else begin \
        ARG_NAME = DEFAULT_VAL; \
        //`uvm_info("", $sformatf("DIDNOT GET ``ARG_NAME`` from plusarg, default: %0p", ARG_NAME), UVM_HIGH) \
    end

`define get_randomizable_args_int(ARG_NAME, DEFAULT_VAL, DEFAULT_RAND_EN) \
    if (clp.get_arg_value($sformatf("+``ARG_NAME``="), arg)) begin \
        if (arg == "-1") begin \
            ARG_NAME = -1; \
            ARG_NAME``_rand_en = 1'b1; \
        end \
        else begin \
            ARG_NAME = arg.atoi(); \
            ARG_NAME``_rand_en = 1'b0; \
        end \
    end \
    else begin \
        ARG_NAME = DEFAULT_VAL; \
        ARG_NAME``_rand_en = DEFAULT_RAND_EN; \
    end

`define get_randomizable_args_enum(ARG_NAME, ENUM_TYPE, DEFAULT_VAL, DEFAULT_RAND_EN) \
    if (clp.get_arg_value($sformatf("+``ARG_NAME``="), arg)) begin \
        ENUM_TYPE ``ARG_NAME``_tmp; \
        if (arg == "-1") begin \
            ARG_NAME = -1; \
            ARG_NAME``_rand_en = 1'b1; \
        end \
        else begin \
            assert(uvm_enum_wrapper#(ENUM_TYPE)::from_name(arg, ``ARG_NAME``_tmp)) \
                else `uvm_fatal("ENUM_MIS", $sformatf("%0s is not ENUM_TYPE member", arg)) \
            ARG_NAME = ``ARG_NAME``_tmp; \
            ARG_NAME``_rand_en = 1'b0; \
        end \
    end \
    else begin \
        ARG_NAME = DEFAULT_VAL; \
        ARG_NAME``_rand_en = DEFAULT_RAND_EN; \
    end

`define get_instruction_enum_stream(ARG_NAME, ENUM_TYPE, DEFAULT_VAL, STREAM_NAME) \
    for (int ii = 0; ii < req_num; ii++) begin \
        string    ``ARG_NAME``_str; \
        ENUM_TYPE ``ARG_NAME``_tmp; \
        if ($value$plusargs({$sformatf("req%0d_``ARG_NAME``", ii), "=%s"}, ``ARG_NAME``_str)) begin \
            if (!uvm_enum_wrapper#(ENUM_TYPE)::from_name(``ARG_NAME``_str, ``ARG_NAME``_tmp)) begin \
                `uvm_fatal("PLUSARG", $sformatf("req%0d_``ARG_NAME``=%0s is not a valid ENUM_TYPE", ii, ``ARG_NAME``_str)) \
            end \
            ``STREAM_NAME``[ii] = ``ARG_NAME``_tmp; \
        end \
        else begin \
            ``STREAM_NAME``[ii] = default_``ARG_NAME``; \
        end \
    end

`define get_instruction_int_stream(ARG_NAME, DEFAULT_VAL, STREAM_NAME) \
    for (int ii = 0; ii < req_num; ii++) begin \
        int ``ARG_NAME``_tmp; \
        if ($value$plusargs({$sformatf("req%0d_``ARG_NAME``", ii), "=%d"}, ``ARG_NAME``_tmp)) begin \
            ``STREAM_NAME``[ii] = ``ARG_NAME``_tmp; \
            //`uvm_info(get_type_name(), $sformatf("GET req%0d_``ARG_NAME`` = %0d", ii, ``ARG_NAME``_tmp), UVM_LOW) \
        end \
        else begin \
            ``STREAM_NAME``[ii] = default_``ARG_NAME``; \
            //`uvm_info(get_type_name(), $sformatf("DIDNOT GET req%0d_``ARG_NAME``, default = %0d", ii, default_``ARG_NAME``), UVM_LOW) \
        end \
    end

// Wide-field variant: a 32-bit int temp truncates plusarg values above
// 2^31-1 (e.g. the 64-bit cmask descriptor carried in req_mask_data),
// silently corrupting the field seen by the transaction.
`define get_instruction_longint_stream(ARG_NAME, DEFAULT_VAL, STREAM_NAME) \
    for (int ii = 0; ii < req_num; ii++) begin \
        longint unsigned ``ARG_NAME``_tmp; \
        if ($value$plusargs({$sformatf("req%0d_``ARG_NAME``", ii), "=%d"}, ``ARG_NAME``_tmp)) begin \
            ``STREAM_NAME``[ii] = ``ARG_NAME``_tmp; \
        end \
        else begin \
            ``STREAM_NAME``[ii] = default_``ARG_NAME``; \
        end \
    end

`define get_randomizable_instruction_enum_stream(ARG_NAME, ENUM_TYPE, DEFAULT_VAL, STREAM_NAME, RAND_EN_STREAM) \
    for (int ii = 0; ii < req_num; ii++) begin \
        string    ``ARG_NAME``_str; \
        ENUM_TYPE ``ARG_NAME``_tmp; \
        if ($value$plusargs({$sformatf("req%0d_``ARG_NAME``", ii), "=%s"}, ``ARG_NAME``_str)) begin \
            if (``ARG_NAME``_str == "-1") begin \
                ``STREAM_NAME``[ii] = -1; \
                ``RAND_EN_STREAM``[ii] = 1'b1; \
            end \
            else begin \
                if (!uvm_enum_wrapper#(ENUM_TYPE)::from_name(``ARG_NAME``_str, ``ARG_NAME``_tmp)) begin \
                    `uvm_fatal("PLUSARG", $sformatf("req%0d_``ARG_NAME``=%0s is not a valid ENUM_TYPE", ii, ``ARG_NAME``_str)) \
                end \
                ``STREAM_NAME``[ii] = ``ARG_NAME``_tmp; \
                ``RAND_EN_STREAM``[ii] = 1'b0; \
            end \
        end \
        else begin \
            ``STREAM_NAME``[ii] = default_``ARG_NAME``; \
            ``RAND_EN_STREAM``[ii] = default_``ARG_NAME``_rand_en; \
        end \
    end

`define get_randomizable_instruction_int_stream(ARG_NAME, DEFAULT_VAL, STREAM_NAME, RAND_EN_STREAM) \
    for (int ii = 0; ii < req_num; ii++) begin \
        int ``ARG_NAME``_tmp; \
        if ($value$plusargs({$sformatf("req%0d_``ARG_NAME``", ii), "=%d"}, ``ARG_NAME``_tmp)) begin \
            if (``ARG_NAME``_tmp == -1) begin \
                ``STREAM_NAME``[ii] = -1; \
                ``RAND_EN_STREAM``[ii] = 1'b1; \
            end \
            else begin \
                ``STREAM_NAME``[ii] = ``ARG_NAME``_tmp; \
                ``RAND_EN_STREAM``[ii] = 1'b0; \
            end \
        end \
        else begin \
            ``STREAM_NAME``[ii] = default_``ARG_NAME``; \
            ``RAND_EN_STREAM``[ii] = default_``ARG_NAME``_rand_en; \
        end \
    end

`define get_seq_int_stream(SEQNAME, QUEUE) \
    begin \
        string tdef_str; \
        if ($value$plusargs("SEQNAME=%s", tdef_str)) begin \
            if (!parse_num_list(tdef_str, QUEUE)) begin \
                `uvm_error(get_type_name(), $sformatf("ERROR: bad +tdef=%s", tdef_str)) \
            end \
        end \
        else begin \
            //`uvm_info(get_type_name(), $sformatf("[PSC PLUSARG] get QUEUE Queue =%s", tdef_str), UVM_LOW) \
            QUEUE.push_back(0);\
        end \
        foreach (QUEUE[i]) begin \
            //`uvm_info(get_type_name(), $sformatf("[PSC PLUSARG] QUEUE Queue para =%d", QUEUE[i]), UVM_LOW) \
        end \
    end

`define define_array_args(ARG_NAME, ARRAY_TYPE) \
    ARRAY_TYPE ARG_NAME[`PSC_REQ_TOTAL_NUM] = '{`PSC_REQ_TOTAL_NUM{-1}};

`define define_array_rand_en(ARG_NAME) \
    bit ARG_NAME``_rand_en[`PSC_REQ_TOTAL_NUM] = '{default:1'b0};


`define get_cbdata_throttle(ARG_NAME, DEFAULT_VAL) \
    begin\
        int ``ARG_NAME``_cycle; \
        if ($value$plusargs("``ARG_NAME``_throttle_cycle=%d", ``ARG_NAME``_cycle)) begin \
            cbdata_throttle_cycle[pscv``ARG_NAME``] = ``ARG_NAME``_cycle; \
        end \
        else begin \
            cbdata_throttle_cycle[pscv``ARG_NAME``] = DEFAULT_VAL; \
        end \
    end

`define get_perf_check_on(ARG_NAME, DEFAULT_VAL) \
    begin\
        int ``ARG_NAME``_perf_check_on; \
        if ($value$plusargs("``ARG_NAME``_perf_check_on=%d", ``ARG_NAME``_perf_check_on)) begin \
            perf_check_on[pscv``ARG_NAME``] = ``ARG_NAME``_perf_check_on; \
        end \
        else begin \
            perf_check_on[pscv``ARG_NAME``] = DEFAULT_VAL; \
        end \
    end

class pscPlusargs extends uvm_object;
EOF

print $fh "    `uvm_object_utils_begin(pscPlusargs)\n";
for my $f (@fields) {
    my ($name, $type, $kind, $plusarg_name, $default) = @$f;
    printf $fh "        `uvm_field_sarray_int(%-24s, UVM_DEFAULT)\n", $name;
    if (exists $randomizable_fields{$plusarg_name}) {
        printf $fh "        `uvm_field_sarray_int(%-24s, UVM_DEFAULT)\n", "${name}_rand_en";
    }
    if ($default eq '-1' || exists $randomizable_fields{$plusarg_name}){
    printf $fh "        `uvm_field_int(default_%s, UVM_DEFAULT)\n", $plusarg_name;
    }
    elsif ($kind eq 'int'){
    printf $fh "        `uvm_field_int(default_%s, UVM_DEFAULT)\n", $plusarg_name;
    }
    elsif($kind eq 'enum'){
    printf $fh "        `uvm_field_enum($type, default_$plusarg_name, UVM_DEFAULT)\n"
    }
    if (exists $randomizable_fields{$plusarg_name}) {
        printf $fh "        `uvm_field_int(default_%s_rand_en, UVM_DEFAULT)\n", $plusarg_name;
    }
}
print $fh "        `uvm_field_int(req_num                        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(group_number_per_wg            , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppusctrl_drv_en               , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppumma_drv_en                 , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppu_id                        , UVM_DEFAULT)
        `uvm_field_int(umma_arbiter_mode             , UVM_DEFAULT)
        `uvm_field_int(L1_128B                        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppusctrl_seq_en               , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_seq_en                    , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(pc_toggle_en                  , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(pc_hi_toggle_en               , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(pc_hi_base                    , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(local_bwg_hold_en             , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(src_req_done_latency_cycles   , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(src_req_stall_resource        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppu0_src_req_stall_resource   , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppu1_src_req_stall_resource   , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppu0_src_req_done_latency_cycles, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ppu1_src_req_done_latency_cycles, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mbshift_rd_done_latency       , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mbshift_rd_done_latency_ppu0       , UVM_DEFAULT)\n";     # for dppu mma
print $fh "        `uvm_field_int(mbshift_rd_done_latency_ppu1       , UVM_DEFAULT)\n";     # for dppu mma
print $fh "        `uvm_field_int(ldlstmb_rd_done_latency       , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(ldlstmb_rd_done_latency_ppu0       , UVM_DEFAULT)\n";     # for dppu mma
print $fh "        `uvm_field_int(ldlstmb_rd_done_latency_ppu1       , UVM_DEFAULT)\n";     # for dppu mma
print $fh "        `uvm_field_int(mb_a_rd_done_latency          , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(sfa_rd_done_latency           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(sfb_rd_done_latency           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(meta_rd_done_latency          , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(b_rd_done_latency             , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu0_ldlstmb_chkdep_taken_delay, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu1_ldlstmb_chkdep_taken_delay, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu2_ldlstmb_chkdep_taken_delay, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu3_ldlstmb_chkdep_taken_delay, UVM_DEFAULT)\n";
# Per-QPPU done-return latency overrides for the broadcast LDLSTMB/MBSHIFT
# done paths: the waiting-fifo pop gates on all four per-QPPU done counters
# being non-zero, so one slow QPPU must hold the instruction in the FIFO
# while the other three counters accumulate.
print $fh "        `uvm_field_int(qppu0_ldlstmb_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu1_ldlstmb_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu2_ldlstmb_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu3_ldlstmb_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu0_mbshift_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu1_mbshift_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu2_mbshift_rd_done_latency , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu3_mbshift_rd_done_latency , UVM_DEFAULT)\n";
# Per-QPPU taken-return latency override for the MBSHIFT src request taken
# (credit release): a slow taken stalls that QPPU's request handshake.
print $fh "        `uvm_field_int(qppu0_mbshift_taken_delay      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu1_mbshift_taken_delay      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu2_mbshift_taken_delay      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(qppu3_mbshift_taken_delay      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(random_test_mode              , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mb_alloc_reissue_en           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_eccen                     , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_csr_profiling_enable      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_warm_up_cycle             , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_ramp_down_wait_cycle      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_ramp_down_cycle           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_short_term_window         , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_short_term_threshold      , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_long_term_window          , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_long_term_threshold       , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_mem_tensor_active_inc_mode, UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_a_credit_dec_num          , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_idle_toggle_num           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_idle_toggle_start_cycles  , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_csr_toggle_num            , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_csr_toggle_start_cycles   , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_reset_pulse_num           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_reset_pulse_cycles        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_reset_pulse_idle_cycles   , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(remote_b_data_pattern         , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_reg_timing_control        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(pc_base                       , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_stagger_delay        , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_qppu0_extra_delay    , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_group_size                , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_group_gap_cycle           , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_en             , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_0              , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_1              , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_2              , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_3              , UVM_DEFAULT)\n";
print $fh "        `uvm_field_int(mma_done_quota_qppu0_gap      , UVM_DEFAULT)\n";
print $fh "    `uvm_object_utils_end\n\n";
print $fh <<'EOF';
    uvm_cmdline_processor clp;
    string                arg;
    string                arg_q[$];
    int                   group_number_per_wg;
    int work_group_number_q[$];//This work group number + group_number_per_wg defines the sg_number
    int name_barrier_q[$];
    int group_number_per_wg_q[$];
    int name_barrier_base_q[$];
    int state_set_q[$];
    int uvm_id_q[$];
    // GAC local BWG streaming allocation (work_group_number_q style):
    // +local_bwg_id_seq=     : successive local_bwg_id values to assign
    // A single -1 selects random blocks in UMMA-only random tests.
    // With random IDs, local_bwg_instr_num=-1 randomizes lengths; a positive
    // value fixes the length except for the final partial block.
    // +local_bwg_instr_num=  : per local_bwg_id, how many instructions
    // +ppu0_ls_vbase_seq=    : per local_bwg_id, ls_vbase on PPU0
    // +ppu1_ls_vbase_seq=    : per local_bwg_id, ls_vbase on PPU1
    // The stream is always on (no enable knob): when +local_bwg_id_seq is not
    // given the queues stay empty, instruction_generate falls through with
    // cur_local_bwg_id = -1, so local_bwg_id/ls_vbase stay unconstrained
    // (legacy behavior) while instruction beats still carry bus_id=2'b10.
    // Sequences are padded to the same length (bwg_id continues ++,
    // instr_num pads 0, vbase pads 0).
    int local_bwg_id_q[$];
    int local_bwg_instr_num_q[$];
    int ppu0_ls_vbase_q[$];
    int ppu1_ls_vbase_q[$];
    int qppu0_tr_read_gap_cycle; //TODO Add this into autogen
    int qppu1_tr_read_gap_cycle;
    int qppu2_tr_read_gap_cycle;
    int qppu3_tr_read_gap_cycle;
    int cbdata_throttle_cycle[psceRscType];
    bit perf_check_on[pscePerfCheckType];
    int fence_done_cycle;
    int cbdata2barrier_credit_a_cycle;
    int cbdata2barrier_credit_b_cycle;
    int cbctrl2sgm_dtf_throttle_cycle;
    int cbctrl2gac_setmaxtemp_delay_cycle;
    int enable_sanity_constraint;
    int enable_perf_issue_constraint;
    int fcu_early_deallocate;
    // Failed-MBALLOC re-issue by the PSD driver: 1 (default) = re-issue
    // after 10 cycles; 0 = never re-issue (directed reschk-fail tests).
    int mb_alloc_reissue_en;
    int instr_gap_cycle;
    // mb_dealloc random-generation mode consumed by pscDppuMmaChecker.
    psceMbDeallocGenMode mb_dealloc_gen_mode;
    // mbdealloc/mballoc issue gate per PPU: delay cycles before that side's
    // transactions are dispatched (0 = no gate)
    int mb_dealloc_start_cycle_ppu0;
    int mb_dealloc_start_cycle_ppu1;

    bit ppumma_drv_en;
    bit ppusctrl_drv_en;
    bit ppu_id;
    // umma_arbiter_mode: UMMA uop arbiter CSR mode driven to
    //   csrreg2ppumma_umma_arbiter_mode. 0=LOCAL_FIRST, 1=REMOTE_FIRST,
    //   2=ROUND_ROBIN, 3=DATA_MORE_FIRST.
    int umma_arbiter_mode;
    // L1 return-data organization (global config, +L1_128B=1/0):
    //   1 (L1_128B, default) = L1 returns data on the shared 128B port;
    //     the L1lstx driver round-robins A/B done returns (after an A done
    //     a ready B done wins the next slot and vice versa),
    //   0 (non-128B) = no round robin, A and B done returns may fire the
    //     same cycle.
    int L1_128B;
    int ramp_up_grant_delay_cycle;
    int ramp_down_grant_delay_cycle;
    int b_req_taken_delay_cycle;
    int b_req_data_delay_cycle;
    int qppu_rd_done_latency;
    // Per-return-path done latencies. -1 = randomize per event (random
    // tests); any other value = fixed delay in cycles.
    int mbshift_rd_done_latency, mbshift_rd_done_latency_ppu0, mbshift_rd_done_latency_ppu1;
    int ldlstmb_rd_done_latency, ldlstmb_rd_done_latency_ppu0, ldlstmb_rd_done_latency_ppu1;
    int mb_a_rd_done_latency;
    int sfa_rd_done_latency;
    int sfb_rd_done_latency;
    int meta_rd_done_latency;
    int b_rd_done_latency;
    // LDLSTMB chkdep taken handshake delay, per qppu (credit release delay).
    // -1 = randomize per event (random tests); any other value = fixed delay.
    int qppu0_ldlstmb_chkdep_taken_delay;
    int qppu1_ldlstmb_chkdep_taken_delay;
    int qppu2_ldlstmb_chkdep_taken_delay;
    int qppu3_ldlstmb_chkdep_taken_delay;
    // Per-QPPU done/taken latency overrides (directed slow-QPPU tests).
    // -1 (default) leaves the global knob in charge; any other value pins
    // this QPPU's return latency so one QPPU can be held slow while the
    // others return immediately.
    int qppu0_ldlstmb_rd_done_latency = -1;
    int qppu1_ldlstmb_rd_done_latency = -1;
    int qppu2_ldlstmb_rd_done_latency = -1;
    int qppu3_ldlstmb_rd_done_latency = -1;
    int qppu0_mbshift_rd_done_latency = -1;
    int qppu1_mbshift_rd_done_latency = -1;
    int qppu2_mbshift_rd_done_latency = -1;
    int qppu3_mbshift_rd_done_latency = -1;
    int qppu0_mbshift_taken_delay = -1;
    int qppu1_mbshift_taken_delay = -1;
    int qppu2_mbshift_taken_delay = -1;
    int qppu3_mbshift_taken_delay = -1;
    bit UmmaUopIssue_perf_check_on;
    int umma_instr_credit;
    // ppusctrl_seq_en: when 0, disables ppusctrl sequences (wg_barrier_update,
    //   instruction_generate, instruction_dispatch in pscBaseSeq::body().
    
    //   ppusctrl sequences. Currently declared and parsed but not consumed.
    bit ppusctrl_seq_en;
    // mma_seq_en: when 0, disables umma_dispatch() in pscBaseSeq::body().
    
    //   umma_dispatch. Currently declared and parsed but not consumed.
    bit mma_seq_en;
    // pc_toggle_en: when 1, psc_seq_lib toggles the instruction PC through the
    //   fixed sequence {0, 0b111111, 0b01010101, 0b10101010} (0, 63, 85, 170)
    //   instead of the normal sequential increment. Used by the UMMA PC-toggle
    //   directed test to exercise PC patterns feeding the MMA ctrl.
    
    //   psc_seq_lib.instruction_generate() PC selection.
    bit pc_toggle_en;
    // pc_hi_toggle_en / pc_hi_base: alternate each instruction PC between the
    //   low region (0..3) and pc_hi_base..pc_hi_base+3 so the upper
    //   PC_plus_one bits both rise and fall inside one simulation. A fixed
    //   +pc_base only holds them at one value and scores no toggle.
    bit pc_hi_toggle_en;
    longint unsigned pc_hi_base = 48'h1_0000_0000;
    // local_bwg_hold_en: when 1, umma_local_bwg_schedule() defers every
    //   bus_id=2'b01 release to the end of the whole instruction stream, so
    //   every streamed local_bwg_id stays allocated (live) simultaneously and
    //   the 64-entry GAC ls_vbase table holds many live tags at once. Hold
    //   mode requires each streamed local_bwg_id to open exactly ONE block:
    //   a second block for the same id is a fatal error (no realloc while
    //   held).
    //   psc_seq_lib.umma_local_bwg_schedule() release placement.
    bit local_bwg_hold_en;
    // src_req_done_latency_cycles: controls the delay between source request
    //   done and resource release in the driver. Used in tdef but not yet
    //   declared/parsed in plusargs.
    
    //   psc_qppu_ctrl_driver source-request done path to control release latency.
    int src_req_done_latency_cycles;
    // src_req_stall_resource: selects which resource (A/B/Meta/SFA/SFB/LDLSTMB/
    //   RemoteB) to stall in the source-request path. Encoding: 0=none,1=A,2=B,
    //   3=Meta,4=SFA,5=SFB,6=LDLSTMB,7=RemoteB. Used in tdef but not yet
    //   declared/parsed in plusargs.
    
    //   psc_qppu_ctrl_driver to inject per-resource stalls on source requests.
    int src_req_stall_resource;
    // Per-PPU variants of src_req_stall_resource / src_req_done_latency_cycles
    //   (dut_dppu_2ppu mode): -1 falls back to the global value. The PPU-side
    //   l1lstx drivers resolve them so one side's source return can be
    //   withheld while the other side returns normally.
    int ppu0_src_req_stall_resource;
    int ppu1_src_req_stall_resource;
    int ppu0_src_req_done_latency_cycles;
    int ppu1_src_req_done_latency_cycles;
    // Data members
    `define_array_args(req_instr_word,     instr_word_t)
EOF

for my $f (@fields) {
    my ($name, $type, $kind, $plusarg_name, $default) = @$f;
    my $decl_type = ($kind eq 'longint') ? 'longint unsigned'
                  : (($default eq '-1') || ($type eq 'bit') || exists $randomizable_fields{$plusarg_name}) ? 'int'
                  : $type;
    printf $fh "    `define_array_args(%-24s, %s)\n", $name, $decl_type;
    if (exists $randomizable_fields{$plusarg_name}) {
        printf $fh "    `define_array_rand_en(%s)\n", $name;
    }
}

print $fh <<'EOF';

EOF

for my $f (@fields){
    my ($name, $type, $kind, $plusarg_name, $default) = @$f;
    my $decl_type = ($kind eq 'longint') ? 'longint unsigned'
                  : (($default eq '-1') || ($type eq 'bit') || exists $randomizable_fields{$plusarg_name}) ? 'int'
                  : $type;
    printf $fh "    %-24s  default_%s;\n", $decl_type, $plusarg_name;
    if (exists $randomizable_fields{$plusarg_name}) {
        printf $fh "    bit                       default_%s_rand_en;\n", $plusarg_name;
    }
}

print $fh <<'EOF';
    int req_num = -1;           // instruction number in one test
    bit random_test_mode = 0;
    // gc_ppu_mma_ctrl static pins / idle toggles / PC base (see pscConfig).
    int              mma_eccen = -1;
    longint unsigned mma_reg_timing_control = 0;
    int              mma_csr_profiling_enable = -1;
    int              mma_warm_up_cycle = -1;
    int              mma_ramp_down_wait_cycle = -1;
    int              mma_ramp_down_cycle = -1;
    int              mma_short_term_window = -1;
    int              mma_short_term_threshold = -1;
    int              mma_long_term_window = -1;
    int              mma_long_term_threshold = -1;
    int              mma_mem_tensor_active_inc_mode = 0;
    int              mma_a_credit_dec_num = 1;
    int              mma_idle_toggle_num = 0;
    int              mma_idle_toggle_start_cycles = 100;
    // Idle-gated CSR sweep for the power-ramp CSRs + umma_arbiter_mode
    // (driven by the ppus_rm agent, which owns csrreg2ppumma_*).
    int              mma_csr_toggle_num = 0;
    int              mma_csr_toggle_start_cycles = 100;
    int              mma_reset_pulse_num = 0;
    int              mma_reset_pulse_cycles = 5;
    int              mma_reset_pulse_idle_cycles = 100;
    int              remote_b_data_pattern = 0;
    longint unsigned pc_base = 0;
    // Per-QPPU done-return stagger (see pscQppuCtrlConfig).
    int              mma_done_stagger_delay = 0;
    int              mma_done_qppu0_extra_delay = 0;
    int              mma_group_size = 0;
    int              mma_group_gap_cycle = 0;
    int              mma_done_quota_en = 0;
    int              mma_done_quota_0 = 0;
    int              mma_done_quota_1 = 0;
    int              mma_done_quota_2 = 0;
    int              mma_done_quota_3 = 0;
    int              mma_done_quota_qppu0_gap = 200;
    string random_fields_str = "";
    string opcode_filter_str = "";

    extern function new(string name = "pscPlusargs");
    extern function void get_plusargs();
    extern function void get_instruction();
    // A -1 opcode must not route generic PPUSCTRL random traffic to MMA.
    function bit is_umma_random_slot(int idx);
        return mma_seq_en && (req_bus_id[idx] == pscvInstr) &&
               (!ppusctrl_seq_en || opcode_filter_str == "umma");
    endfunction

    // Build both the transaction and GAC scheduler inputs once per test.
    // Preserve explicit BWG streams, hold tests and mixed PPUSCTRL traffic.
    function void randomize_umma_bwg_blocks();
        int remaining, length, id, block_len, ppu0_vbase, ppu1_vbase;
        bit [511:0] used;
        if (!mma_seq_en || ppusctrl_seq_en || !random_test_mode ||
            local_bwg_hold_en || req_num <= 0 ||
            local_bwg_instr_num_q.size() != 1 ||
            ppu0_ls_vbase_q.size() != 1 || ppu1_ls_vbase_q.size() != 1)
            return;

        // Only ordinary MMA instructions consume a block slot.
        remaining = 0;
        for (int i = 0; i < req_num; i++) begin
            if (req_bus_id[i] != pscvInstr) return;
            if (req_opcode[i] inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC}) continue;
            if (!(req_opcode[i] inside {-1, OPCODE_G_UMMA, OPCODE_G_TEMBAR,
                                        OPCODE_G_MBSHIFT, OPCODE_G_LDLSTMB})) return;
            remaining++;
        end
        if (remaining == 0) return;

        block_len = local_bwg_instr_num_q[0];
        if (block_len != -1 && block_len <= 0)
            $fatal(1, "Random BWG IDs require local_bwg_instr_num=-1 or a positive length");
        if (block_len > 0 && (remaining - 1) / block_len >= 512)
            $fatal(1, "Fixed BWG length would require more than 512 distinct IDs");

        // The scheduler groups by ID. Use distinct 9-bit IDs to preserve order.
        local_bwg_id_q.delete();
        local_bwg_instr_num_q.delete();
        used = '0;
        while (remaining > 0) begin
            id = $urandom_range(511, 0);
            while (used[id]) id = (id + 1) % 512;
            used[id] = 1'b1;
            if (block_len == -1) begin
                // Keep short request groups together and absorb the final tail.
                length = (remaining <= 32 || local_bwg_id_q.size() == 511)
                         ? remaining : 8 * $urandom_range(4, 2);
                if (length < remaining && remaining - length < 16) length -= 8;
            end else begin
                length = (remaining < block_len) ? remaining : block_len;
            end
            local_bwg_id_q.push_back(id);
            local_bwg_instr_num_q.push_back(length);
            remaining -= length;
        end
        // A singleton -1 requests one independent 12-bit VBase per
        // BWG and PPU. Keep the generated queues shared by GAC and sequencer.
        ppu0_vbase = ppu0_ls_vbase_q[0];
        ppu1_vbase = ppu1_ls_vbase_q[0];
        ppu0_ls_vbase_q.delete();
        ppu1_ls_vbase_q.delete();
        foreach (local_bwg_id_q[i]) begin
            ppu0_ls_vbase_q.push_back(ppu0_vbase == -1 ? $urandom_range(4095, 0) : ppu0_vbase);
            ppu1_ls_vbase_q.push_back(ppu1_vbase == -1 ? $urandom_range(4095, 0) : ppu1_vbase);
        end
    endfunction

    extern function void apply_random_fields();
    extern function bit parse_num_list(string s, ref int q[$]);
    extern task pad2maxlen(ref int work_group_number_q[$],
                            ref int name_barrier_q[$],
                            ref int group_number_per_wg_q[$],
                            ref int name_barrier_base_q[$],
                            ref int state_set_q[$],
                            ref int uvm_id_q[$]);
    extern task pad_local_bwg_queues(ref int local_bwg_id_q[$],
                                     ref int local_bwg_instr_num_q[$],
                                     ref int ppu0_ls_vbase_q[$],
                                     ref int ppu1_ls_vbase_q[$]);
endclass : pscPlusargs

function pscPlusargs::new(string name = "pscPlusargs");
    super.new(name);
    clp = uvm_cmdline_processor::get_inst();
    get_plusargs();
    get_instruction();
endfunction : new

function void pscPlusargs::get_plusargs();
    int group_cnter;
    `get_args_int(req_num, 1)
    `get_args_int(group_number_per_wg, 1)
    `get_args_int(qppu0_tr_read_gap_cycle, 1000)
    `get_args_int(qppu1_tr_read_gap_cycle, 1000)
    `get_args_int(qppu2_tr_read_gap_cycle, 1000)
    `get_args_int(qppu3_tr_read_gap_cycle, 1000)
    `get_args_int(fence_done_cycle, 5)
    `get_args_int(cbdata2barrier_credit_a_cycle, 3)
    `get_args_int(cbdata2barrier_credit_b_cycle, 3)
    `get_args_int(cbctrl2sgm_dtf_throttle_cycle, 0)
    `get_args_int(cbctrl2gac_setmaxtemp_delay_cycle, 1)
    `get_args_int(enable_sanity_constraint, 0)
    `get_args_int(enable_perf_issue_constraint, 0)
    `get_args_int(fcu_early_deallocate, 0)
    `get_args_int(mb_alloc_reissue_en, 1)
    `get_args_int(instr_gap_cycle, 20)
    `get_args_enum(mb_dealloc_gen_mode, psceMbDeallocGenMode, MB_DEALLOC_GEN_AUTO)
    `get_args_int(mb_dealloc_start_cycle_ppu0, 0)
    `get_args_int(mb_dealloc_start_cycle_ppu1, 0)
    `get_args_int(ppusctrl_drv_en, 1)
    `get_args_int(ppumma_drv_en, 1)
    `get_args_int(ppu_id, 0)
    `get_args_int(umma_arbiter_mode, 0)
    `get_args_int(L1_128B, 1)
    `get_args_int(ppusctrl_seq_en, 1)
    `get_args_int(ramp_up_grant_delay_cycle, 1)
    `get_args_int(ramp_down_grant_delay_cycle, 1)
    `get_args_int(b_req_taken_delay_cycle, 1)
    `get_args_int(b_req_data_delay_cycle, 1)
    `get_args_int(qppu_rd_done_latency, 1)
    `get_args_int(mbshift_rd_done_latency, -1)
    `get_args_int(mbshift_rd_done_latency_ppu0, -1)
    `get_args_int(mbshift_rd_done_latency_ppu1, -1)
    `get_args_int(ldlstmb_rd_done_latency, -1)
    `get_args_int(ldlstmb_rd_done_latency_ppu0, -1)
    `get_args_int(ldlstmb_rd_done_latency_ppu1, -1)
    `get_args_int(mb_a_rd_done_latency, -1)
    `get_args_int(sfa_rd_done_latency, -1)
    `get_args_int(sfb_rd_done_latency, -1)
    `get_args_int(meta_rd_done_latency, -1)
    `get_args_int(b_rd_done_latency, -1)
    `get_args_int(qppu0_ldlstmb_chkdep_taken_delay, -1)
    `get_args_int(qppu1_ldlstmb_chkdep_taken_delay, -1)
    `get_args_int(qppu2_ldlstmb_chkdep_taken_delay, -1)
    `get_args_int(qppu3_ldlstmb_chkdep_taken_delay, -1)
    `get_args_int(qppu0_ldlstmb_rd_done_latency, -1)
    `get_args_int(qppu1_ldlstmb_rd_done_latency, -1)
    `get_args_int(qppu2_ldlstmb_rd_done_latency, -1)
    `get_args_int(qppu3_ldlstmb_rd_done_latency, -1)
    `get_args_int(qppu0_mbshift_rd_done_latency, -1)
    `get_args_int(qppu1_mbshift_rd_done_latency, -1)
    `get_args_int(qppu2_mbshift_rd_done_latency, -1)
    `get_args_int(qppu3_mbshift_rd_done_latency, -1)
    `get_args_int(qppu0_mbshift_taken_delay, -1)
    `get_args_int(qppu1_mbshift_taken_delay, -1)
    `get_args_int(qppu2_mbshift_taken_delay, -1)
    `get_args_int(qppu3_mbshift_taken_delay, -1)
    `get_args_int(umma_instr_credit, 1)
    `get_args_int(mma_seq_en, 1)
    `get_args_int(pc_toggle_en, 0)
    `get_args_int(pc_hi_toggle_en, 0)
    `get_args_longint(pc_hi_base, 48'h1_0000_0000)
    `get_args_int(local_bwg_hold_en, 0)
    `get_args_int(src_req_done_latency_cycles, 0)
    `get_args_int(src_req_stall_resource, 0)
    // Per-PPU overrides for the source-request stall control in
    // dut_dppu_2ppu mode: -1 (default) falls back to the global
    // src_req_* values, so every existing test keeps its behavior.
    `get_args_int(ppu0_src_req_stall_resource, -1)
    `get_args_int(ppu1_src_req_stall_resource, -1)
    `get_args_int(ppu0_src_req_done_latency_cycles, -1)
    `get_args_int(ppu1_src_req_done_latency_cycles, -1)
    `get_args_int(random_test_mode, 0)
    if (clp.get_arg_value("+random_fields=", arg))
        random_fields_str = arg;
    else
        random_fields_str = "";
    if (clp.get_arg_value("+opcode_filter=", arg))
        opcode_filter_str = arg;
    else
        opcode_filter_str = "";
    `get_seq_int_stream(wg_id_seq, work_group_number_q)
    `get_seq_int_stream(name_barrier_seq, name_barrier_q)
    `get_seq_int_stream(sg_size_per_wg_seq, group_number_per_wg_q)
    `get_seq_int_stream(name_barrier_base_seq,name_barrier_base_q)
    `get_seq_int_stream(state_set_seq, state_set_q)
    `get_seq_int_stream(uvm_id_seq, uvm_id_q)
    // GAC local BWG streaming allocation (always on, queues may stay empty).
    if ($value$plusargs("local_bwg_id_seq=%s", arg)) begin
        if (!parse_num_list(arg, local_bwg_id_q))
            `uvm_error(get_type_name(), $sformatf("ERROR: bad +local_bwg_id_seq=%s", arg))
    end
    if ($value$plusargs("local_bwg_instr_num=%s", arg)) begin
        if (!parse_num_list(arg, local_bwg_instr_num_q))
            `uvm_error(get_type_name(), $sformatf("ERROR: bad +local_bwg_instr_num=%s", arg))
    end
    if ($value$plusargs("ppu0_ls_vbase_seq=%s", arg)) begin
        if (!parse_num_list(arg, ppu0_ls_vbase_q))
            `uvm_error(get_type_name(), $sformatf("ERROR: bad +ppu0_ls_vbase_seq=%s", arg))
    end
    if ($value$plusargs("ppu1_ls_vbase_seq=%s", arg)) begin
        if (!parse_num_list(arg, ppu1_ls_vbase_q))
            `uvm_error(get_type_name(), $sformatf("ERROR: bad +ppu1_ls_vbase_seq=%s", arg))
    end
    if (local_bwg_id_q.size() > 0)
        pad_local_bwg_queues(local_bwg_id_q,
                             local_bwg_instr_num_q,
                             ppu0_ls_vbase_q,
                             ppu1_ls_vbase_q);
    `get_cbdata_throttle(TrRam, 0)
    `get_cbdata_throttle(ScalarFifo, 0)
    `get_cbdata_throttle(MemSkid, 0)
    `get_cbdata_throttle(FcuSkid, 0)
    `get_cbdata_throttle(InstrQ, 0)
    `get_cbdata_throttle(Ldst, 0)
    `get_cbdata_throttle(WaitingFifo, 0)
    `get_perf_check_on(PerfEuUop, 0)
    `get_perf_check_on(PerfInstrInfo, 0)
    `get_perf_check_on(PerfMemPipe, 0)
    `get_perf_check_on(PerfCreditReturn, 0)
    `get_args_int(UmmaUopIssue_perf_check_on, 0)
    `get_args_int(mma_eccen, -1)
    `get_args_int(mma_csr_profiling_enable, -1)
    `get_args_int(mma_warm_up_cycle, -1)
    `get_args_int(mma_ramp_down_wait_cycle, -1)
    `get_args_int(mma_ramp_down_cycle, -1)
    `get_args_int(mma_short_term_window, -1)
    `get_args_int(mma_short_term_threshold, -1)
    `get_args_int(mma_long_term_window, -1)
    `get_args_int(mma_long_term_threshold, -1)
    `get_args_int(mma_mem_tensor_active_inc_mode, 0)
    `get_args_int(mma_a_credit_dec_num, 1)
    `get_args_int(mma_idle_toggle_num, 0)
    `get_args_int(mma_idle_toggle_start_cycles, 100)
    `get_args_int(mma_csr_toggle_num, 0)
    `get_args_int(mma_csr_toggle_start_cycles, 100)
    `get_args_int(mma_reset_pulse_num, 0)
    `get_args_int(mma_reset_pulse_cycles, 5)
    `get_args_int(mma_reset_pulse_idle_cycles, 100)
    `get_args_int(remote_b_data_pattern, 0)
    `get_args_longint(mma_reg_timing_control, 0)
    `get_args_longint(pc_base, 0)
    `get_args_int(mma_done_stagger_delay, 0)
    `get_args_int(mma_done_qppu0_extra_delay, 0)
    `get_args_int(mma_group_size, 0)
    `get_args_int(mma_group_gap_cycle, 0)
    `get_args_int(mma_done_quota_en, 0)
    `get_args_int(mma_done_quota_0, 0)
    `get_args_int(mma_done_quota_1, 0)
    `get_args_int(mma_done_quota_2, 0)
    `get_args_int(mma_done_quota_3, 0)
    `get_args_int(mma_done_quota_qppu0_gap, 200)
    pad2maxlen(work_group_number_q,
                name_barrier_q,
                group_number_per_wg_q,
                name_barrier_base_q,
                state_set_q,
                uvm_id_q);
EOF
    for my $f (@fields) {
        my ($name, $type, $kind, $plusarg, $default) = @$f;
        if (exists $randomizable_fields{$plusarg}) {
            if ($kind eq 'int') {
                printf $fh "    `get_randomizable_args_int(default_%s, %s, random_test_mode)\n",
                    $plusarg, $default;
            }
            elsif ($kind eq 'enum') {
                printf $fh "    `get_randomizable_args_enum(default_%s, %s, %s, random_test_mode)\n",
                    $plusarg, $type, $default;
            }
        }
        elsif ($kind eq 'int') {
            printf $fh "    `get_args_int(default_%s, %s)\n",
                $plusarg, $default;
        }
        elsif ($kind eq 'longint') {
            printf $fh "    `get_args_longint(default_%s, %s)\n",
                $plusarg, $default;
        }
        elsif ($kind eq 'enum') {
            printf $fh "    `get_args_enum(default_%s, %s, %s)\n",
                $plusarg, $type, $default;
        }
    }
print $fh <<'EOF';
EOF

for my $f (@fields) {
    my ($name, $type, $kind, $plusarg, $default) = @$f;

    if (exists $randomizable_fields{$plusarg} && $kind eq 'int') {
        printf $fh "    `get_randomizable_instruction_int_stream(%s, %s, %s, %s_rand_en)\n",
            $plusarg, $default, $name, $name;
    }
    elsif (exists $randomizable_fields{$plusarg} && $kind eq 'enum') {
        printf $fh "    `get_randomizable_instruction_enum_stream(%s, %s, %s, %s, %s_rand_en)\n",
            $plusarg, $type, $default, $name, $name;
    }
    elsif ($kind eq 'int') {
        printf $fh "    `get_instruction_int_stream(%s, %s, %s)\n",
            $plusarg, $default, $name;
    }
    elsif ($kind eq 'longint') {
        printf $fh "    `get_instruction_longint_stream(%s, %s, %s)\n",
            $plusarg, $default, $name;
    }
    elsif ($kind eq 'enum') {
        printf $fh "    `get_instruction_enum_stream(%s, %s, %s, %s)\n",
            $plusarg, $type, $default, $name;
    }
}

print $fh <<'EOF';
    if (random_test_mode && random_fields_str != "")
        apply_random_fields();
    if (local_bwg_id_q.size() == 1 && local_bwg_id_q[0] == -1)
        randomize_umma_bwg_blocks();
    foreach (ppu0_ls_vbase_q[i])
        if (ppu0_ls_vbase_q[i] == -1)
            $fatal(1, "Random PPU0 LS VBase requires a random BWG stream");
    foreach (ppu1_ls_vbase_q[i])
        if (ppu1_ls_vbase_q[i] == -1)
            $fatal(1, "Random PPU1 LS VBase requires a random BWG stream");
endfunction : get_plusargs

function void pscPlusargs::get_instruction();
endfunction

function void pscPlusargs::apply_random_fields();
    string tokens[$];
    string token;
    byte c;
    token = "";
    for (int i = 0; i < random_fields_str.len(); i++) begin
        c = random_fields_str.getc(i);
        if ((c == ",") || (c == " ") || (c == "\t")) begin
            if (token != "") begin
                tokens.push_back(token);
                token = "";
            end
        end
        else begin
            token = {token, c};
        end
    end
    if (token != "")
        tokens.push_back(token);

    foreach (tokens[i]) begin
        for (int ii = 0; ii < req_num; ii++) begin
            case (tokens[i])
                "wgcnt":       req_wg_cnt[ii]    = -1;
                "dmode":       begin req_m_size[ii] = -1; req_ws[ii] = -1; req_sp[ii] = -1; end
                "M":           req_m_size[ii]    = -1;
                "N":           req_n_size[ii]    = -1;
                "dtype":       begin req_kind[ii] = -1; req_a_type[ii] = -1; req_b_type[ii] = -1; req_d_type[ii] = -1; end
                "bufferSel":   req_b_buf_sel[ii] = -1;
                "a_keep":      req_a_keep[ii]    = -1;
                "a_reuse":     req_a_reuse[ii]   = -1;
                "b_keep":      req_b_keep[ii]    = -1;
                "b_reuse":     req_b_reuse[ii]   = -1;
                "maxShift":    req_max_shift[ii] = -1;
                "columnShift": req_mask_data[ii] = -1;
                "ws":          req_ws[ii]        = -1;
                "sp":          req_sp[ii]        = -1;
                "bs":          req_bs[ii]        = -1;
                "m_size":      req_m_size[ii]    = -1;
                "kind":        req_kind[ii]      = -1;
                "aloc":        req_aloc[ii]      = -1;
                "a_trans":     req_a_trans[ii]   = -1;
                "b_trans":     req_b_trans[ii]   = -1;
                "shape":       req_shape[ii]     = -1;
                "multicast":   req_multicast[ii] = -1;
                "opcode": begin
                    req_opcode_rand_en[ii] = 1'b1;
                    if (is_umma_random_slot(ii))
                        req_opcode[ii] = -1;
                end
                "mode":        req_aloc[ii]      = -1;
                "qppu_id": begin
                    req_qppu_id_rand_en[ii] = 1'b1;
                    if (is_umma_random_slot(ii))
                        req_qppu_id[ii] = -1;
                end
                "group_number": begin
                    req_group_number_rand_en[ii] = 1'b1;
                    if (is_umma_random_slot(ii))
                        req_group_number[ii] = -1;
                end
                "only_ebb_flag":req_only_ebb_flag_rand_en[ii] = 1'b1;
                "src0_ext":    req_src0_ext_rand_en[ii] = 1'b1;
                "src1_ext":    req_src1_ext_rand_en[ii] = 1'b1;
                "mem_format":  req_mem_format_rand_en[ii] = 1'b1;
                "match_bitwidth": req_match_bitwidth_rand_en[ii] = 1'b1;
                "reduce_format": req_reduce_format_rand_en[ii] = 1'b1;
                "atom_op":     req_atom_op_rand_en[ii] = 1'b1;
                "atom_format": req_atom_format_rand_en[ii] = 1'b1;
                "loadred_format": req_loadred_format_rand_en[ii] = 1'b1;
                "reduce_operand":  req_reduce_operand_rand_en[ii] = 1'b1;
                "prefetch_size":     req_prefetch_size_rand_en[ii] = 1'b1;
                "cctrl_op":    req_cctrl_op_rand_en[ii] = 1'b1;
                "cache_ext":   req_cache_ext_rand_en[ii] = 1'b1;
                "mshape":      req_mshape_rand_en[ii] = 1'b1;
                "mnum":        req_mnum_rand_en[ii] = 1'b1;
                "mfmt":        req_mfmt_rand_en[ii] = 1'b1;
                "ldgstl_cp_size": req_ldgstl_cp_size_rand_en[ii] = 1'b1;
                "g_rcnt_imm":  req_g_rcnt_imm_rand_en[ii] = 1'b1;
                "g_rcnt_reg_type": req_g_rcnt_reg_type_rand_en[ii] = 1'b1;
                "tac_dir":     req_tac_dir_rand_en[ii] = 1'b1;
                "tac_onecomp": req_tac_onecomp_rand_en[ii] = 1'b1;
                "tac_mbaren":  req_tac_mbaren_rand_en[ii] = 1'b1;
                "tac_desc_pf": req_tac_desc_pf_rand_en[ii] = 1'b1;
                "tac_dim":     req_tac_dim_rand_en[ii] = 1'b1;
                "tac_info":    req_tac_info_rand_en[ii] = 1'b1;
                "last_instr_of_sg": req_last_instr_of_sg_rand_en[ii] = 1'b1;
                "pcplus1_mode":req_pcplus1_mode_rand_en[ii] = 1'b1;
                "bar_id":      req_bar_id_rand_en[ii] = 1'b1;
                "bar_mode":    req_bar_mode_rand_en[ii] = 1'b1;
                "bar_expect_cnt": req_bar_expect_cnt_rand_en[ii] = 1'b1;
                "bar_wait_fence_flag": req_bar_wait_fence_flag_rand_en[ii] = 1'b1;
                "bar_reduce_result": req_bar_reduce_result_rand_en[ii] = 1'b1;
                "bar_dep_id":  req_bar_dep_id_rand_en[ii] = 1'b1;
                "bar_group_number": req_bar_group_number_rand_en[ii] = 1'b1;
                "bwg_barrier_mode": req_bwg_barrier_mode_rand_en[ii] = 1'b1;
                "conv_src_data_type_float": req_conv_src_data_type_float_rand_en[ii] = 1'b1;
                "conv_src_data_type_int": req_conv_src_data_type_int_rand_en[ii] = 1'b1;
                "conv_dst_data_type_float": req_conv_dst_data_type_float_rand_en[ii] = 1'b1;
                "conv_dst_data_type_int": req_conv_dst_data_type_int_rand_en[ii] = 1'b1;
                "enable_ebb":  req_enable_ebb_rand_en[ii] = 1'b1;
                "sgsync_mode": req_sgsync_mode_rand_en[ii] = 1'b1;
                default: begin
                    `uvm_warning(get_type_name(),
                        $sformatf("Unknown random field '%s', skipping", tokens[i]))
                end
            endcase
        end
    end
    `uvm_info(get_type_name(),
        $sformatf("apply_random_fields: enabled %0d random fields for %0d instructions", tokens.size(), req_num), UVM_LOW)
endfunction : apply_random_fields

function automatic bit pscPlusargs::parse_num_list(string s, ref int q[$]);
    string token;
    int    value;
    byte   c;

    q.delete();
    token = "";

    for (int i = 0; i < s.len(); i++) begin
        c = s.getc(i);
        if ((c == ".") || (c == " ") || (c == "\t")) begin
            if (token != "") begin
                if ($sscanf(token, "%d", value) != 1)
                    return 0;
                q.push_back(value);
                token = "";
            end
        end
        else begin
            token = {token, c};
        end
    end

    if (token != "") begin
        if ($sscanf(token, "%d", value) != 1)
            return 0;
        q.push_back(value);
    end

    return 1;
endfunction

task pscPlusargs::pad2maxlen(ref int work_group_number_q[$],
                ref int name_barrier_q[$],
                ref int group_number_per_wg_q[$],
                ref int name_barrier_base_q[$],
                ref int state_set_q[$],
                ref int uvm_id_q[$]);
    int max_len;
    max_len = work_group_number_q.size();
    if (name_barrier_q.size() > max_len) max_len = name_barrier_q.size();
    if (group_number_per_wg_q.size() > max_len) max_len = group_number_per_wg_q.size();
    if (name_barrier_base_q.size() > max_len)  max_len = name_barrier_base_q.size();
    if (state_set_q.size > max_len) max_len = state_set_q.size();
    if (uvm_id_q.size > max_len) max_len = uvm_id_q.size();
    while (work_group_number_q.size() < max_len) work_group_number_q.push_back(1);
    while (name_barrier_q.size() < max_len) name_barrier_q.push_back(0);
    while (group_number_per_wg_q.size() < max_len) group_number_per_wg_q.push_back(1);
    while (name_barrier_base_q.size() < max_len) name_barrier_base_q.push_back(0);
    while (state_set_q.size() < max_len) state_set_q.push_back(0);
    while (uvm_id_q.size() < max_len) uvm_id_q.push_back(0);
endtask

task pscPlusargs::pad_local_bwg_queues(ref int local_bwg_id_q[$],
                                       ref int local_bwg_instr_num_q[$],
                                       ref int ppu0_ls_vbase_q[$],
                                       ref int ppu1_ls_vbase_q[$]);
    int max_len;
    int last_bwg_id;
    max_len = local_bwg_id_q.size();
    if (local_bwg_instr_num_q.size() > max_len) max_len = local_bwg_instr_num_q.size();
    if (ppu0_ls_vbase_q.size() > max_len) max_len = ppu0_ls_vbase_q.size();
    if (ppu1_ls_vbase_q.size() > max_len) max_len = ppu1_ls_vbase_q.size();
    if (local_bwg_id_q.size() > 0)
        last_bwg_id = local_bwg_id_q[local_bwg_id_q.size() - 1];
    while (local_bwg_id_q.size() < max_len) begin
        last_bwg_id++;
        local_bwg_id_q.push_back(last_bwg_id);
    end
    while (local_bwg_instr_num_q.size() < max_len) local_bwg_instr_num_q.push_back(0);
    while (ppu0_ls_vbase_q.size() < max_len) ppu0_ls_vbase_q.push_back(0);
    while (ppu1_ls_vbase_q.size() < max_len) ppu1_ls_vbase_q.push_back(0);
endtask

`endif // PSC_PLUSARGS__SV
EOF

close $fh;
