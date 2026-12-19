#****************************************************************************
#                                                                          
#      Copyright (c) 2014 by Vivante Corp.  All rights reserved.            
#                                                                              
#      The material in this file is confidential and contains trade secrets
#      of Vivante Corporation. This is proprietary information owned by    
#      Vivante Corporation. No part of this work may be disclosed, reproduced, 
#      copied, transmitted, or used in any way for any purpose, without the    
#      express written permission of Vivante Corporation.                      
#                                                                          
#****************************************************************************

package ppu_mma_ctrl_settings;
require      Exporter;
use strict vars;
use v_gen;
use global_settings;
use chip_config;
use chip_top_config;
use flops;
use aqreg;

our @ISA       = (qw(Exporter));

# Symbols to be exported by default

our @EXPORT    = (qw()); 
our $VERSION   = 1.00;         # Version number

#############################################################################################
## This is a temporary .pm, which may be substituted after tree building
#############################################################################################
# common parameters
push(@EXPORT,qw(
    $opcode_bit_width
    $wg_cnt_bit_width
    $instr_age_bit_width
    $group_number_bit_width
    $qppu_id_bit_width
    $ls_vbase_bit_width
    $ls_vaddr_bit_width
    $group_id_bit_width
    $state_load_data_bit_width
    $state_load_address_bit_width
    $uop_issue_info_fifo_depth
    $a_set_read_ctrl_fifo_depth

));


our $opcode_bit_width = 10;
our $wg_cnt_bit_width = 1;
our $instr_age_bit_width = 12;
our $group_number_bit_width = 4;
our $qppu_id_bit_width = 2;
our $group_id_bit_width = $group_number_bit_width + $qppu_id_bit_width;
our $ls_vbase_bit_width = $ls_vbase_width;#from chip config
our $ls_vaddr_bit_width = 14;
our $state_load_data_bit_width = 32;
our $state_load_address_bit_width = 16;
our $uop_issue_info_fifo_depth = 5;
our $a_set_read_ctrl_fifo_depth = 5;


#umma instr info parameters
push(@EXPORT,qw(
    $ls_desc_bit_width
    $matrix_start_addr_bit_width
    $lbo_bit_width
    $sbo_bit_width
    $swizzle_mode_bit_width
    $aloc_bit_width
    $kind_bit_width
    $a_type_bit_width
    $b_type_bit_width
    $d_type_bit_width
    $acc_bit_width
    $dscale_bit_width
    $sp_bit_width
    $sp_sel_bit_width
    $bs_bit_width
    $bs_type_bit_width
    $mask_en_bit_width
    $ws_bit_width
    $a_keep_bit_width
    $a_reuse_bit_width
    $b_keep_bit_width
    $b_reuse_bit_width
    $b_buf_sel_bit_width
    $int_clamp_bit_width
    $a_trans_bit_width
    $b_trans_bit_width
    $a_neg_bit_width
    $b_neg_bit_width
    $m_size_bit_width
    $n_size_bit_width
    $max_shift_bit_width
    $sfb_id_bit_width
    $sfa_id_bit_width
    $mb_addr_bit_width
    $mb_column_id_bit_width
    $mb_lane_id_bit_width
    $mask_data_bit_width
    $cmask_desc_bit_width
    $cmask_0_data_bit_width
    $cmask_1_data_bit_width
    $cmask_2_data_bit_width
    $cmask_3_data_bit_width
    $cmask_data_bit_width
    $cmask_start_offset_bit_width
    $cmask_start_atom_bit_width
    $cmask_non_zero_mask_bit_width
    $cmask_non_masked_atom_size_bit_width
    $cmask_masked_atom_size_bit_width
    $column_shift_bit_width

));

our $ls_desc_bit_width = 64;
our $matrix_start_addr_bit_width = 14;
our $lbo_bit_width = 14;
our $sbo_bit_width = 14;
our $swizzle_mode_bit_width = 3;
our $aloc_bit_width = 1;
our $kind_bit_width = 3;
our $a_type_bit_width = 3;
our $b_type_bit_width = 3;
our $d_type_bit_width = 2;
our $acc_bit_width = 1;
our $dscale_bit_width = 4;
our $sp_bit_width = 1;
our $sp_sel_bit_width = 2;
our $bs_bit_width = 2;
our $bs_type_bit_width = 1;
our $mask_en_bit_width = 1;
our $ws_bit_width = 1;
our $a_keep_bit_width = 1;
our $a_reuse_bit_width = 1;
our $b_keep_bit_width = 1;
our $b_reuse_bit_width = 1;
our $b_buf_sel_bit_width = 2;
our $int_clamp_bit_width = 1;
our $a_trans_bit_width = 1;
our $b_trans_bit_width = 1;
our $a_neg_bit_width = 1;
our $b_neg_bit_width = 1;
our $m_size_bit_width = 4;
our $n_size_bit_width = 6;
our $max_shift_bit_width = 2;
our $sfb_id_bit_width = 2;
our $sfa_id_bit_width = 2;
our $mb_addr_bit_width = 32;
our $mb_column_id_bit_width = 16;
our $mb_lane_id_bit_width = 16;
our $mask_data_bit_width = 128;
our $cmask_desc_bit_width = 64;
our $cmask_0_data_bit_width = 256;
our $cmask_1_data_bit_width = 128;
our $cmask_2_data_bit_width = 64;
our $cmask_3_data_bit_width = 64;
our $cmask_data_bit_width = $cmask_0_data_bit_width + $cmask_1_data_bit_width + $cmask_2_data_bit_width + $cmask_3_data_bit_width;
our $cmask_start_offset_bit_width = 8;
our $cmask_start_atom_bit_width = 1;
our $cmask_non_zero_mask_bit_width = 1;
our $cmask_non_masked_atom_size_bit_width = 8;
our $cmask_masked_atom_size_bit_width = 8;
our $column_shift_bit_width = 6;

#ldlstmb inst info parameters
push(@EXPORT,qw(
    $ldlstmb_shape_bit_width
    $ldlstmb_multicast_bit_width
    $decompress_bit_width

));

our $ldlstmb_shape_bit_width = 3;
our $ldlstmb_multicast_bit_width = 2;
our $decompress_bit_width = 2;

#tcmbar inst info parameters
push(@EXPORT,qw(
    $tcmbar_addr_bit_width
    $tcmbar_multicast_bit_width
    $tcmbar_wg_mask_bit_width

));

our $tcmbar_addr_bit_width = 18;
our $tcmbar_multicast_bit_width = 1;
our $tcmbar_wg_mask_bit_width = 16;


#credit fifo depth
push(@EXPORT,qw(
    $cbdata2ppu_mma_credit_number
    $ppu_mma2qppu_credit_number
    $dppu_mma2ppu_mma_credit_number 
    $l1lstx2ppu_mma_credit_number 

));

our $cbdata2ppu_mma_credit_number = 5;
our $ppu_mma2qppu_credit_number = 5;
our $dppu_mma2ppu_mma_credit_number = 5; 
our $l1lstx2ppu_mma_credit_number = 5;


#other parameters
push(@EXPORT,qw(
    $entry_number
    $entry_number_m1
    $entry_id_bit_width
    $done_cnt_bit_width
    $sfb_set_number
    $sfb_set_id_bit_width
    $sfb_n_bit_width
    $ls_data_bit_width
    $ecc_local_data_bit_width
    $ecc_remote_data_bit_width
    $d_mode_bit_width
    $b_sub_buf_num_bit_width
    $local_b_buffer_depth
    $local_b_buffer_depth_m1
    $local_b_buffer_addr_bit_width
    $umma_instr_idesc_bit_width
    $umma_instr_ls_desc_bit_width
    $umma_instr_data_bit_width
    $umma_instr_mask_bit_width
    $umma_instr_info_bit_width
    $src_b_input_info_bit_width
    $b_keep_info_bit_width
    $src_b_rd_req_fifo_bit_width
    $src_a_ls_input_info_bit_width
    $a_keep_info_bit_width
    $src_a_ls_req_bundle_bit_width
    $src_a_mb_input_info_bit_width
    $src_meta_input_info_bit_width
    $src_sfa_input_info_bit_width
    $src_sfb_input_info_bit_width
    $ldlstmb_input_bundle_bit_width
    $ldlstmb_input_bundle_adj_bit_width
    $ldlstmb_bundle_bit_width
    $uop_bundle_bit_width
    $short_term_vector_lenth
    $long_term_vector_lenth
    $short_term_window_bit_width
    $short_term_threshold_bit_width
    $long_term_vector_bit_width
    $long_term_window_bit_width
    $long_term_threshold_bit_width
    $warm_up_cycle_bit_width
    $ramp_down_wait_cycle_bit_width
    $ramp_down_cycle_bit_width
    $uop_index_bit_width
    $stagger_step
    $qppu_1_stagger
    $qppu_2_stagger
    $qppu_3_stagger
    $umma_arbiter_mode_bit_width

));


our $entry_number = 3;
our $entry_number_m1 = $entry_number-1;
our $entry_id_bit_width = Bits_To_Encode($entry_number);
our $done_cnt_bit_width = 4;
our $sfb_set_number = 4;
our $sfb_set_id_bit_width = Bits_To_Encode($sfb_set_number-1);
our $sfb_n_bit_width = 2;#one column has 4 uop sfb
our $ls_data_bit_width = 8*128;
our $d_mode_bit_width = 3;
our $b_sub_buf_num_bit_width = 3;
our $local_b_buffer_depth = 128;
our $local_b_buffer_depth_m1 = $local_b_buffer_depth-1;
our $local_b_buffer_addr_bit_width = Bits_To_Encode($local_b_buffer_depth-1);

our $umma_instr_idesc_bit_width   = $max_shift_bit_width +
                                    $sfa_id_bit_width    +
                                    $m_size_bit_width    +
                                    $bs_type_bit_width   +
                                    $n_size_bit_width    +
                                    $b_trans_bit_width   +
                                    $a_trans_bit_width   +
                                    $b_neg_bit_width     +
                                    $a_neg_bit_width     +
                                    $b_type_bit_width    +
                                    $a_type_bit_width    +
                                    $sfb_id_bit_width    +
                                    $d_type_bit_width    +
                                    $int_clamp_bit_width +
                                    $sp_sel_bit_width    ;

our $umma_instr_ls_desc_bit_width = $swizzle_mode_bit_width     +
                                    $sbo_bit_width              +
                                    $lbo_bit_width              +
                                    $matrix_start_addr_bit_width;

our $umma_instr_data_bit_width    = 5*$mb_addr_bit_width     +
                                    $b_reuse_bit_width       +
                                    $b_keep_bit_width        +
                                    $a_reuse_bit_width       +
                                    $a_keep_bit_width        +
                                    $sp_bit_width            +
                                    $bs_bit_width            +
                                    $ws_bit_width            +
                                    $aloc_bit_width          +
                                    $acc_bit_width           +
                                    $dscale_bit_width        +
                                    $b_buf_sel_bit_width     +
                                    $b_buf_sel_bit_width     +
                                    $kind_bit_width          +
                                    $b_sub_buf_num_bit_width +
                                    $d_mode_bit_width        +
                                    $wg_cnt_bit_width        +
                                    $instr_age_bit_width     ;

our $umma_instr_mask_bit_width    = $mask_en_bit_width+$mask_data_bit_width;
our $umma_instr_info_bit_width    = 1+#ppu_id
                                    $group_number_bit_width + 
                                    $qppu_id_bit_width + 
                                    $umma_instr_mask_bit_width + 
                                    2*$umma_instr_ls_desc_bit_width + 
                                    $umma_instr_idesc_bit_width + 
                                    $umma_instr_data_bit_width;

our $src_b_input_info_bit_width = 1+ ##ppu id
                                  $group_id_bit_width +
                                  $entry_id_bit_width +
                                  $wg_cnt_bit_width +
                                  $ws_bit_width +
                                  $b_sub_buf_num_bit_width +
                                  $sp_bit_width +
                                  $kind_bit_width + 
                                  $n_size_bit_width +
                                  $d_mode_bit_width +
                                  $b_type_bit_width +
                                  $b_trans_bit_width +
                                  $b_buf_sel_bit_width +
                                  $b_buf_sel_bit_width +
                                  $max_shift_bit_width +
                                  $b_keep_bit_width +
                                  $b_reuse_bit_width +
                                  $umma_instr_ls_desc_bit_width;

our $b_keep_info_bit_width = 1+#wg_cnt
                             1+#ppu_id
                             $group_id_bit_width+
                             $b_buf_sel_bit_width +
                             $kind_bit_width+
                             $b_type_bit_width+
                             $m_size_bit_width+
                             $n_size_bit_width+
                             1+#trans
                             $swizzle_mode_bit_width+
                             $sp_bit_width+
                             1+#ws
                             $max_shift_bit_width;

our $src_b_rd_req_fifo_bit_width = 1 +
                                   1 +
                                   $d_mode_bit_width +
                                   1 +
                                   $sp_bit_width +
                                   $ls_vbase_bit_width +
                                   1 +
                                   $entry_id_bit_width + 
                                   2 +
                                   2 +
                                   $b_buf_sel_bit_width + 
                                   $b_buf_sel_bit_width + 
                                   2 +
                                   8*$local_b_buffer_addr_bit_width +
                                   1 +
                                   8*$local_b_buffer_addr_bit_width + 
                                   1 +
                                   3*$ls_vaddr_bit_width +
                                   2 +
                                   $decompress_bit_width +
                                   $swizzle_mode_bit_width +
                                   3 +
                                   1;

our $src_a_ls_input_info_bit_width = $entry_id_bit_width +
                                     $instr_age_bit_width +
                                     $wg_cnt_bit_width +
                                     $kind_bit_width +
                                     $m_size_bit_width +
                                     $d_mode_bit_width +
                                     $a_type_bit_width +
                                     $a_trans_bit_width +
                                     1 +
                                     $a_reuse_bit_width +
                                     $mb_addr_bit_width +
                                     $umma_instr_ls_desc_bit_width;

our $a_keep_info_bit_width = 1+#wg_cnt
                             1+#ppu_id
                             $group_id_bit_width+
                             1+#aloc
                             1+#is_half
                             1;#is_16


our $src_a_ls_req_bundle_bit_width = $ls_vbase_bit_width+
                                     $wg_cnt_bit_width+
                                     1+
                                     $instr_age_bit_width+
                                     1+
                                     4+
                                     1+
                                     2+
                                     $entry_id_bit_width+
                                     1+
                                     $ls_vaddr_bit_width+
                                     2+
                                     1+
                                     1+
                                     $swizzle_mode_bit_width+
                                     2;

our $src_a_mb_input_info_bit_width = $entry_id_bit_width+
                                     2+
                                     $d_mode_bit_width+
                                     $m_size_bit_width+
                                     1+
                                     $a_reuse_bit_width+
                                     $mb_addr_bit_width;

our $src_meta_input_info_bit_width = $kind_bit_width+
                                     $b_type_bit_width+
                                     $entry_id_bit_width+
                                     $sp_sel_bit_width+
                                     2+
                                     $group_id_bit_width+
                                     $d_mode_bit_width+
                                     $a_reuse_bit_width+
                                     $mb_addr_bit_width;

our $src_sfa_input_info_bit_width = $entry_id_bit_width+
                                    2+
                                    $wg_cnt_bit_width+
                                    $group_id_bit_width+
                                    $d_mode_bit_width+
                                    $a_reuse_bit_width+
                                    $mb_addr_bit_width;

our $src_sfb_input_info_bit_width = $entry_id_bit_width+
                                    $n_size_bit_width+
                                    $d_mode_bit_width+
                                    $wg_cnt_bit_width+
                                    2+
                                    $mb_addr_bit_width;

our $ldlstmb_input_bundle_bit_width = $ldlstmb_shape_bit_width +
                                      $ldlstmb_multicast_bit_width +
                                      $decompress_bit_width +
                                      $mb_addr_bit_width +
                                      $instr_age_bit_width +
                                      $wg_cnt_bit_width +
                                      $group_id_bit_width +
                                      $matrix_start_addr_bit_width +
                                      $lbo_bit_width +
                                      $sbo_bit_width +
                                      $swizzle_mode_bit_width;

our $ldlstmb_input_bundle_adj_bit_width = $ldlstmb_input_bundle_bit_width + $ls_vbase_bit_width;

our $ldlstmb_bundle_bit_width = $group_id_bit_width+
                                $ls_vbase_bit_width+
                                $swizzle_mode_bit_width+
                                $decompress_bit_width+
                                $wg_cnt_bit_width+
                                $instr_age_bit_width+
                                $mb_addr_bit_width+
                                1+
                                4+
                                1+
                                1+
                                $ls_vaddr_bit_width;

our $uop_bundle_bit_width = $wg_cnt_bit_width+
                            1+
                            1+
                            $sp_bit_width+
                            $bs_bit_width+
                            $mb_addr_bit_width+
                            1+
                            1+
                            1+
                            1+
                            $sfb_set_id_bit_width+
                            $sfb_n_bit_width+
                            $sfa_id_bit_width+
                            $sfb_id_bit_width+
                            $dscale_bit_width+
                            $acc_bit_width+
                            $a_neg_bit_width+
                            $b_neg_bit_width+
                            32+
                            8+
                            $bs_type_bit_width+
                            $a_type_bit_width+
                            $b_type_bit_width+
                            $d_type_bit_width+
                            $kind_bit_width+
                            $int_clamp_bit_width;

our $short_term_vector_lenth = 64;
our $long_term_vector_lenth = 16;
our $short_term_window_bit_width = Bits_To_Encode($short_term_vector_lenth);
our $short_term_threshold_bit_width = Bits_To_Encode($short_term_vector_lenth);
our $long_term_vector_bit_width = Bits_To_Encode($short_term_vector_lenth);
our $long_term_window_bit_width = Bits_To_Encode($long_term_vector_lenth);
our $long_term_threshold_bit_width = Bits_To_Encode($long_term_vector_lenth*$short_term_vector_lenth);
our $warm_up_cycle_bit_width = 9;#only 16,32,64,128,256
our $ramp_down_wait_cycle_bit_width = 10;
our $ramp_down_cycle_bit_width = 7;
our $uop_index_bit_width = 4;#only 0~15

our $stagger_step = 1;
our $qppu_1_stagger = $stagger_step;
our $qppu_2_stagger = $qppu_1_stagger + $stagger_step;
our $qppu_3_stagger = $qppu_2_stagger + $stagger_step;

our $umma_arbiter_mode_bit_width = 2;

our $ecc_local_data_bit_width = getECCbitsWidth(128);
our $ecc_remote_data_bit_width = getECCbitsWidth(256);

push(@EXPORT,qw(
    $instr_age_msb
    $wg_cnt_msb
    $d_mode_msb
    $b_sub_buf_num_msb
    $kind_msb
    $p_buf_sel_msb
    $v_buf_sel_msb
    $dscale_msb
    $acc_msb
    $aloc_msb
    $ws_msb
    $bs_msb
    $sp_msb
    $a_keep_msb
    $a_reuse_msb
    $b_keep_msb
    $b_reuse_msb
    $a_mb_addr_msb
    $meta_mb_addr_msb
    $sfa_mb_addr_msb
    $sfb_mb_addr_msb
    $d_mb_addr_msb
    $sp_sel_msb
    $int_clamp_msb
    $d_type_msb
    $sfb_id_msb
    $a_type_msb
    $b_type_msb
    $a_neg_msb
    $b_neg_msb
    $a_trans_msb
    $b_trans_msb
    $n_size_msb
    $bs_type_msb
    $m_size_msb
    $sfa_id_msb
    $max_shift_msb

    $cmask_desc_msb
    $rmask_msb
    $mask_en_msb
    $qppu_id_msb
    $group_number_msb
    $ppu_id_msb

    $instr_age_lsb
    $wg_cnt_lsb
    $d_mode_lsb
    $b_sub_buf_num_lsb
    $kind_lsb
    $p_buf_sel_lsb
    $v_buf_sel_lsb
    $dscale_lsb
    $acc_lsb
    $aloc_lsb
    $ws_lsb
    $bs_lsb
    $sp_lsb
    $a_keep_lsb
    $a_reuse_lsb
    $b_keep_lsb
    $b_reuse_lsb
    $a_mb_addr_lsb
    $meta_mb_addr_lsb
    $sfa_mb_addr_lsb
    $sfb_mb_addr_lsb
    $d_mb_addr_lsb
    $sp_sel_lsb
    $int_clamp_lsb
    $d_type_lsb
    $sfb_id_lsb
    $a_type_lsb
    $b_type_lsb
    $a_neg_lsb
    $b_neg_lsb
    $a_trans_lsb
    $b_trans_lsb
    $n_size_lsb
    $bs_type_lsb
    $m_size_lsb
    $sfa_id_lsb
    $max_shift_lsb

    $cmask_desc_lsb
    $rmask_lsb
    $mask_en_lsb
    $qppu_id_lsb
    $group_number_lsb
    $ppu_id_lsb

));

our $instr_age_msb = $instr_age_bit_width-1;
our $wg_cnt_msb = $wg_cnt_bit_width + $instr_age_msb;
our $d_mode_msb = $d_mode_bit_width + $wg_cnt_msb;
our $b_sub_buf_num_msb = $b_sub_buf_num_bit_width + $d_mode_msb;
our $kind_msb = $kind_bit_width + $b_sub_buf_num_msb;
our $p_buf_sel_msb = $b_buf_sel_bit_width + $kind_msb;
our $v_buf_sel_msb = $b_buf_sel_bit_width + $p_buf_sel_msb;
our $dscale_msb = $dscale_bit_width + $v_buf_sel_msb;
our $acc_msb = $acc_bit_width + $dscale_msb;
our $aloc_msb = $aloc_bit_width + $acc_msb;
our $ws_msb = $ws_bit_width + $aloc_msb;
our $bs_msb = $bs_bit_width + $ws_msb;
our $sp_msb = $sp_bit_width + $bs_msb;
our $a_keep_msb = $a_keep_bit_width + $sp_msb;
our $a_reuse_msb = $a_reuse_bit_width + $a_keep_msb;
our $b_keep_msb = $b_keep_bit_width + $a_reuse_msb;
our $b_reuse_msb = $b_reuse_bit_width + $b_keep_msb;
our $a_mb_addr_msb = $mb_addr_bit_width + $b_reuse_msb;
our $meta_mb_addr_msb = $mb_addr_bit_width + $a_mb_addr_msb;
our $sfa_mb_addr_msb = $mb_addr_bit_width + $meta_mb_addr_msb;
our $sfb_mb_addr_msb = $mb_addr_bit_width + $sfa_mb_addr_msb;
our $d_mb_addr_msb = $mb_addr_bit_width + $sfb_mb_addr_msb;
our $sp_sel_msb = $sp_sel_bit_width + $d_mb_addr_msb;
our $int_clamp_msb = $int_clamp_bit_width + $sp_sel_msb;
our $d_type_msb = $d_type_bit_width + $int_clamp_msb;
our $sfb_id_msb = $sfb_id_bit_width + $d_type_msb;
our $a_type_msb = $a_type_bit_width + $sfb_id_msb;
our $b_type_msb = $b_type_bit_width + $a_type_msb;
our $a_neg_msb = $a_neg_bit_width + $b_type_msb;
our $b_neg_msb = $b_neg_bit_width + $a_neg_msb;
our $a_trans_msb = $a_trans_bit_width + $b_neg_msb;
our $b_trans_msb = $b_trans_bit_width + $a_trans_msb;
our $n_size_msb = $n_size_bit_width + $b_trans_msb;
our $bs_type_msb = $bs_type_bit_width + $n_size_msb;
our $m_size_msb = $m_size_bit_width + $bs_type_msb;
our $sfa_id_msb = $sfa_id_bit_width + $m_size_msb;
our $max_shift_msb = $max_shift_bit_width + $sfa_id_msb;

our $cmask_desc_msb = $cmask_desc_bit_width + 2*$umma_instr_ls_desc_bit_width + $max_shift_msb;
our $rmask_msb = $mask_data_bit_width + 2*$umma_instr_ls_desc_bit_width + $max_shift_msb;
our $mask_en_msb = $mask_en_bit_width + $rmask_msb;
our $qppu_id_msb = $qppu_id_bit_width + $mask_en_msb;
our $group_number_msb = $group_number_bit_width + $qppu_id_msb;
our $ppu_id_msb = 1+$group_number_msb;

our $instr_age_lsb     = 0;
our $wg_cnt_lsb        = 1+$instr_age_msb;
our $d_mode_lsb        = 1+$wg_cnt_msb;
our $b_sub_buf_num_lsb = 1+$d_mode_msb;
our $kind_lsb          = 1+$b_sub_buf_num_msb;
our $p_buf_sel_lsb     = 1+$kind_msb;
our $v_buf_sel_lsb     = 1+$p_buf_sel_msb;
our $dscale_lsb        = 1+$v_buf_sel_msb;
our $acc_lsb           = 1+$dscale_msb;
our $aloc_lsb          = 1+$acc_msb;
our $ws_lsb            = 1+$aloc_msb;
our $bs_lsb            = 1+$ws_msb;
our $sp_lsb            = 1+$bs_msb;
our $a_keep_lsb        = 1+$sp_msb;
our $a_reuse_lsb       = 1+$a_keep_msb;
our $b_keep_lsb        = 1+$a_reuse_msb;
our $b_reuse_lsb       = 1+$b_keep_msb;
our $a_mb_addr_lsb     = 1+$b_reuse_msb;
our $meta_mb_addr_lsb  = 1+$a_mb_addr_msb;
our $sfa_mb_addr_lsb   = 1+$meta_mb_addr_msb;
our $sfb_mb_addr_lsb   = 1+$sfa_mb_addr_msb;
our $d_mb_addr_lsb     = 1+$sfb_mb_addr_msb;
our $sp_sel_lsb        = 1+$d_mb_addr_msb;
our $int_clamp_lsb     = 1+$sp_sel_msb;
our $d_type_lsb        = 1+$int_clamp_msb;
our $sfb_id_lsb        = 1+$d_type_msb;
our $a_type_lsb        = 1+$sfb_id_msb;
our $b_type_lsb        = 1+$a_type_msb;
our $a_neg_lsb         = 1+$b_type_msb;
our $b_neg_lsb         = 1+$a_neg_msb;
our $a_trans_lsb       = 1+$b_neg_msb;
our $b_trans_lsb       = 1+$a_trans_msb;
our $n_size_lsb        = 1+$b_trans_msb;
our $bs_type_lsb       = 1+$n_size_msb;
our $m_size_lsb        = 1+$bs_type_msb;
our $sfa_id_lsb        = 1+$m_size_msb;
our $max_shift_lsb     = 1+$sfa_id_msb;

our $cmask_desc_lsb    = 1+$max_shift_msb + 2*$umma_instr_ls_desc_bit_width;
our $rmask_lsb         = 1+$max_shift_msb + 2*$umma_instr_ls_desc_bit_width;
our $mask_en_lsb       = 1+$rmask_msb;
our $qppu_id_lsb       = 1+$mask_en_msb;
our $group_number_lsb  = 1+$qppu_id_msb;
our $ppu_id_lsb        = 1+$group_number_msb;


push(@EXPORT,qw(
    $uwf_class_id_bit_width
    $uwf_class_number
    $uwf_class_number_m1
    $uwf_class_msb
    $uwf_class_lsb
    $twf_class_id_bit_width
    $twf_class_number
    $twf_class_number_m1
    $twf_class_msb
    $twf_class_lsb
   ));

# Waiting FIFO grouping.
# One FIFO is kept per {qppu_id, group_number[0]} class instead of per
# {qppu_id, group_number} group, so the odd and even shader groups of the same QPPU
# keep their issue order while the two parities stay fully independent.
our $uwf_class_id_bit_width   = $qppu_id_bit_width + 1;
our $uwf_class_number         = 1 << $uwf_class_id_bit_width;
our $uwf_class_number_m1      = $uwf_class_number - 1;

# class_id = {group_id[group_id_bit_width-1:group_number_bit_width], group_id[0]}
our $uwf_class_msb = $group_id_bit_width - 1;
our $uwf_class_lsb = $group_number_bit_width;

# 1WG TCMBAR waiting FIFO is split into one FIFO per class.
# class_id = {qppu_id, group_number[0]} => 2*2 = 4 QPPU x 2 parities = 8 classes.
# Instructions of the same class keep issue order; different classes are independent.
our $twf_class_id_bit_width = $qppu_id_bit_width + 1;
our $twf_class_number       = 1 << $twf_class_id_bit_width;
our $twf_class_number_m1    = $twf_class_number - 1;
our $twf_class_msb          = $group_id_bit_width - 1;
our $twf_class_lsb          = $group_number_bit_width;

