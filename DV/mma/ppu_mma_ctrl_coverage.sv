//=============================================================================
// File Name: ppu_mma_ctrl_coverage.sv
//
// Description: UMMA functional coverage for gc_ppu_mma_ctrl (port style).
//   Module has explicit input ports bound from gc_ppu_mma_ctrl RTL signals;
//   covergroups sample from ports / module variables at the bottom block.
//=============================================================================

`ifndef PPU_MMA_CTRL_COVERAGE_SV
`define PPU_MMA_CTRL_COVERAGE_SV


// #############################################################################
// # Section 1: shared types (Field & Event dictionary member names)
// #############################################################################

typedef struct packed {
    logic [9:0]  opcode;
    logic        wg_cnt;
    logic [11:0] age;
} inst_common_t;

typedef struct packed {
    // g_umma decoded fields
    logic [63:0]  a_ls_desc;
    logic [63:0]  b_ls_desc;
    logic         aloc;
    logic [2:0]   kind;
    logic [2:0]   a_type;
    logic [2:0]   b_type;
    logic [1:0]   d_type;
    logic         acc;
    logic [3:0]   dscale;
    logic         sp;
    logic [1:0]   sp_sel;
    logic [1:0]   bs;
    logic         bs_type;
    logic         mask_en;
    logic         ws;
    logic         a_keep;
    logic         a_reuse;
    logic         b_keep;
    logic         b_reuse;
    logic [1:0]   b_buf_sel;
    logic         int_clamp;
    logic         a_trans;
    logic         b_trans;
    logic         a_neg;
    logic         b_neg;
    logic [3:0]   m_size;
    logic [5:0]   n_size;
    logic [1:0]   max_shift;
    logic [1:0]   sfb_id;
    logic [1:0]   sfa_id;
    logic [31:0]  meta_mb_addr;
    logic [31:0]  sfa_mb_addr;
    logic [31:0]  sfb_mb_addr;
    logic [31:0]  d_mb_addr;
    logic [127:0] mask_data;
    // g_ldlstmb decoded fields
    logic [63:0]  ldlstmb_ls_desc;
    logic [31:0]  ldlstmb_mb_addr;
    logic [2:0]   ldlstmb_shape;
    logic [1:0]   ldlstmb_multicast;
    logic [1:0]   ldlstmb_decompress;
    // g_mbshift decoded fields
    logic [31:0]  mbshift_mb_addr;
    // g_tcmbar decoded fields
    logic [8:0]   tmb_bwg_id;
    logic [17:0]  tmb_mbar_addr;
    logic [15:0]  tmb_wg_mask;
    logic         tmb_multicast;
} inst_dec_t;

// dmode encodings (mirror gc_ppu_mma_instr_read_ctrl localparams)
typedef enum logic [2:0] {
    DMODE_S1X4F = 3'd0,
    DMODE_S2X2F = 3'd1,
    DMODE_S4X1H = 3'd2,
    DMODE_S4X1F = 3'd3,
    DMODE_D2X2F = 3'd4,
    DMODE_D4X1H = 3'd5,
    DMODE_D4X1F = 3'd6
} umma_dmode_e;

// uop local/remote arbitration mode (mirror csrreg2ppumma_umma_arbiter_mode)
typedef enum logic [1:0] {
    UARB_LOCAL_FIRST  = 2'd0,
    UARB_REMOTE_FIRST = 2'd1,
    UARB_ROUND_ROBIN  = 2'd2,
    UARB_DATA_FIRST   = 2'd3
} umma_arb_mode_e;

// instruction opcode encodings (kept for reference/debug display)
localparam logic [9:0] OP_LDLSTMB = 10'd141;
localparam logic [9:0] OP_UMMA    = 10'd144;
localparam logic [9:0] OP_MBSHIFT = 10'd145;
localparam logic [9:0] OP_TCMBA   = 10'd146;


module ppu_mma_ctrl_coverage(
    input clk,
    input reset_,
    input ppu_mma_idle,
    input umma_instr_valid_i,
    input ldlstmb_instr_valid_i,
    input mbshift_instr_valid_i,
    // RTL-side ldlstmb instruction slots (u_ldlstmb_read_ctrl d0_* wires,
    // combinational from ldlstmb_instr_bundle on the accept cycle)
    input [2:0] ldlstmb_d0_shape,
    input [1:0] ldlstmb_d0_multicast,
    input [1:0] ldlstmb_d0_decompress,
    input [63:0] ldlstmb_d0_ls_desc,
    input [31:0] ldlstmb_d0_mb_addr,
    // RTL-side mbshift instruction mb_addr (u_instr_issue_ctrl bundle
    // member, combinational on the mbshift accept cycle)
    input [31:0] mbshift_d0_mb_addr,
    input [1:0] entry_id_nxt,
    input entry_0_clear,
    input entry_1_clear,
    input entry_2_clear,
    input [2:0] dmode_rtl,
    input a_reuse_hit_rtl,
    input [7:0]  b_keep_clear,
    input b0_reuse_hit,
    input b1_reuse_hit,
    input b2_reuse_hit,
    input b3_reuse_hit,
    input b_d0_valid,
    input [1:0] b_d0_entry_id,
    input b_wr_push,
    input [6:0] b_wr_addr,
    // Sub-buffer wrap observation, taken from the RTL's own per-lane physical
    // write addresses (gc_ppu_mma_b_read_ctrl d1 stage):
    //   d1_normal_b_buffer_wr_paddr_0..7 / d1_shift_b_buffer_wr_paddr_0..7
    // Each lane paddr is b_buffer_paddr(base, offset+i) INCLUDING the wrap
    // adjustment the function applies internally, so a lane that crossed the
    // sub-buffer end lands on a LOW paddr (ring restarted). A monotonicity
    // break between adjacent lanes (paddr_i < paddr_{i-1}) is therefore the
    // wrap event itself, robust to 8bit-transposed q0 layouts because the
    // function's internal q0 arithmetic is already done by the RTL.
    // The three state-qualified beat flags come from the RTL too:
    //   d1_b_rd_is_normal           = normal_read_state & ready (no phantom)
    //   d1_b_rd_is_bshift_own_flag   = shift_read_state & ready
    //   d1_b_rd_is_bshift_in_normal_flag = bshift lane inside a normal read
    // The reuse-hit DONE phantom beat keeps all three low, so it is never
    // sampled.
    input        b_d1_is_normal,
    input        b_d1_is_bshift_own,
    input        b_d1_is_bshift_in_normal,
    input [6:0]  b_d1_paddr_normal_0, b_d1_paddr_normal_1,
    input [6:0]  b_d1_paddr_normal_2, b_d1_paddr_normal_3,
    input [6:0]  b_d1_paddr_normal_4, b_d1_paddr_normal_5,
    input [6:0]  b_d1_paddr_normal_6, b_d1_paddr_normal_7,
    input [6:0]  b_d1_paddr_shift_0,  b_d1_paddr_shift_1,
    input [6:0]  b_d1_paddr_shift_2,  b_d1_paddr_shift_3,
    input [6:0]  b_d1_paddr_shift_4,  b_d1_paddr_shift_5,
    input [6:0]  b_d1_paddr_shift_6,  b_d1_paddr_shift_7,
    input [2:0]  b_sub_buf_num,          // d1_instr_b_sub_buffer_num
    input [1:0] b_p_buf_sel,
    // Physical B sub-buffer selected by the instruction being accepted.
    // gc_ppu_mma_instr_read_ctrl umma_instr_p_buf_sel: the logical b_buf_sel
    // folded by ws/n_size/sparsity, and the index the RTL actually uses to
    // select the per-buffer keep registers (d0_bN_keep_set / d1_instr_bN_keep).
    input [1:0] b_instr_p_buf_sel,
    input [1:0] arb_mode,
    input d1_instr_local_probe_valid,
    input d1_instr_remote_probe_valid,
    input [1:0] d1_instr_local_entry_id,
    input [1:0] d1_instr_remote_entry_id,
    input arb_issue_cycle,
    input normal_uop_all_valid,
    input normal_uop_need_arbiter,
    input normal_local_age_is_small,
    input normal_age_is_same,
    input [11:0] d0_instr_local_normal_arb_age,
    input [11:0] d0_instr_remote_normal_arb_age,
    input arb_remote0_pop,
    input arb_remote1_pop,
    input [11:0] ldl_head_age,
    input [11:0] a_head_age,
    input [2:0] wb_vec0,
    input [2:0] wb_vec1,
    input [2:0] one_wg_a_rd_d_vec,
    input [2:0] one_wg_d_wr_d_vec,
    input [2:0] two_wg_a_rd_d_vec,
    input [2:0] two_wg_d_wr_d_vec,
    input mbshift_cnt0_zero,
    input mbshift_cnt1_zero,
    input mbshift_cnt2_zero,
    input mbshift_cnt3_zero,
    input [7:0]  one_wg_ldlstmb_pop_bits,
    input [7:0]  two_wg_ldlstmb_pop_bits,
    input d1_a_rd_req_fifo_empty,
    input a_rd_ls_check_pass,
    input d1_ldlstmb_rd_req_fifo_empty,
    input ldlstmb_rd_check_pass,
    input umma_a_rd_req_fifo_pop,
    input ldlstmb_rd_req_fifo_pop,
    // RTL-side merged instruction bundles (single decode point inside
    // u_instr_issue_ctrl: 1WG cbdata and 2WG dppu paths are already
    // merged and opcode-sorted; all use the dppu union types).
    input dppu_mma2ppu_mma_instr_common_info_t umma_instr_common_info_i,
    input dppu_mma2ppu_mma_instr_info_t umma_instr_bundle_i,
    input dppu_mma2ppu_mma_instr_common_info_t ldlstmb_instr_common_info_i,
    input dppu_mma2ppu_mma_instr_info_t ldlstmb_instr_bundle_i,
    input dppu_mma2ppu_mma_instr_common_info_t mbshift_instr_common_info_i,
    input dppu_mma2ppu_mma_instr_info_t mbshift_instr_bundle_i,
    input cbdata2ppu_a_data_buffer_credit_dec,
    input cbdata2ppu_ldlstmb_data_buffer_credit_dec,
    input peer2ppu_remote_b_data_taken,
    input ppu2l1lstx_rd_a_ldlstmb_req_t ppu2l1lstx_rd_a_ldlstmb_req_pkt,
    input ppu2l1lstx_rd_a_ldlstmb_req_taken,
    input ppu2l1lstx_rd_a_ldlstmb_req_valid,
    // ---- FC-LSA: the two PRE-arbitration requesters on the shared LS path ----
    // Both are the arbiter's actual inputs (gc_ppu_mma_instr_read_ctrl), and
    // both are already gated by local_ready, so the only thing left that
    // decides the winner is the arbiter itself. Seeing them high in the same
    // cycle is exactly "two clients contending".
    input            ldlstmb_rd_ls_req_valid_arb,
    input            umma_rd_ls_a_req_valid_arb,
    input ppu2l1lstx_rd_b_req_t ppu2l1lstx_rd_b_req_pkt,
    input ppu2l1lstx_rd_b_req_taken,
    input ppu2l1lstx_rd_b_req_valid,
    input ppu2l1lstx_rd_b_req_wr_valid,
    input ppu2l1lstx_rd_b_req_is_normal_flag,
    input ppu2l1lstx_rd_b_req_is_shift_flag,
    input [1:0] ppu2l1lstx_rd_b_req_normal_wr_quadrant_id,
    input [1:0] ppu2l1lstx_rd_b_req_shift_wr_quadrant_id,
    input [6:0] ppu2l1lstx_rd_b_req_normal_wr_addr,
    input [6:0] ppu2l1lstx_rd_b_req_shift_wr_addr,
    input ppu2peer_remote_b_data_valid,
    input ppu2qppu_req_umma_a_t ppu2qppu_0_req_umma_a_pkt,
    input ppu2qppu_req_umma_a_t ppu2qppu_1_req_umma_a_pkt,
    input ppu2qppu_req_umma_a_t ppu2qppu_2_req_umma_a_pkt,
    input ppu2qppu_req_umma_a_t ppu2qppu_3_req_umma_a_pkt,
    input ppu2qppu_req_umma_meta_t ppu2qppu_0_req_umma_meta_pkt,
    input ppu2qppu_req_umma_sfa_t ppu2qppu_0_req_umma_sfa_pkt,
    input ppu2qppu_req_umma_sfb_t ppu2qppu_0_req_umma_sfb_pkt,
    input ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_0_req_umma_a_valid,
    input ppu2qppu_0_req_umma_mbshift_valid,
    input ppu2qppu_0_req_umma_meta_valid,
    input ppu2qppu_0_req_umma_sfa_valid,
    input ppu2qppu_0_req_umma_sfb_valid,
    input ppu2qppu_req_uop_t ppu2qppu_0_req_uop_pkt,
    input ppu2qppu_0_req_uop_valid,
    input ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_1_req_umma_a_valid,
    input ppu2qppu_1_req_umma_mbshift_valid,
    input ppu2qppu_1_req_umma_meta_valid,
    input ppu2qppu_1_req_umma_sfa_valid,
    input ppu2qppu_1_req_umma_sfb_valid,
    input ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_2_req_umma_a_valid,
    input ppu2qppu_2_req_umma_mbshift_valid,
    input ppu2qppu_2_req_umma_meta_valid,
    input ppu2qppu_2_req_umma_sfa_valid,
    input ppu2qppu_2_req_umma_sfb_valid,
    input ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_taken,
    input ppu2qppu_3_req_umma_a_valid,
    input ppu2qppu_3_req_umma_mbshift_valid,
    input ppu2qppu_3_req_umma_meta_valid,
    input ppu2qppu_3_req_umma_sfa_valid,
    input ppu2qppu_3_req_umma_sfb_valid,
    input ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_taken,
    input ppu_mma2cbctrl_tembar_req_valid,
    // 1WG TEMBAR arv from depchk. ppu_mma_ctrl only covers the 1WG domain, so
    // this is the authoritative "a 1WG barrier was released this cycle" signal
    // (the 2WG path additionally needs both PPUs' tcmbar_done and lives in
    // dppu_mma_ctrl).
    input            one_wg_tcmbar_arv_valid,
    input ppu2cbctrl_tembar_req_t ppu_mma2cbctrl_tembar_req_pkt_i,
    input qppu2ppu_0_ldlstmb_done,
    input qppu2ppu_0_mbshift_done,
    input qppu2ppu_0_req_umma_a_rd_done,
    input qppu2ppu_0_req_umma_meta_rd_done,
    input qppu2ppu_0_req_umma_sfa_rd_done,
    input qppu2ppu_0_req_umma_sfb_rd_done,
    input qppu2ppu_0_umma_uop_done,
    input qppu2ppu_0_umma_uop_is_last,
    input qppu2ppu_1_ldlstmb_done,
    input qppu2ppu_1_mbshift_done,
    input qppu2ppu_1_req_umma_a_rd_done,
    input qppu2ppu_1_req_umma_meta_rd_done,
    input qppu2ppu_1_req_umma_sfa_rd_done,
    input qppu2ppu_1_req_umma_sfb_rd_done,
    input qppu2ppu_1_umma_uop_done,
    input qppu2ppu_1_umma_uop_is_last,
    input qppu2ppu_2_ldlstmb_done,
    input qppu2ppu_2_mbshift_done,
    input qppu2ppu_2_req_umma_a_rd_done,
    input qppu2ppu_2_req_umma_meta_rd_done,
    input qppu2ppu_2_req_umma_sfa_rd_done,
    input qppu2ppu_2_req_umma_sfb_rd_done,
    input qppu2ppu_2_umma_uop_done,
    input qppu2ppu_2_umma_uop_is_last,
    input qppu2ppu_3_ldlstmb_done,
    input qppu2ppu_3_mbshift_done,
    input qppu2ppu_3_req_umma_a_rd_done,
    input qppu2ppu_3_req_umma_meta_rd_done,
    input qppu2ppu_3_req_umma_sfa_rd_done,
    input qppu2ppu_3_req_umma_sfb_rd_done,
    input qppu2ppu_3_umma_uop_done,
    input qppu2ppu_3_umma_uop_is_last,
    input ref_cnt_dbg_q0_clear_valid,
    input ref_cnt_dbg_q0_dec_valid,
    input ref_cnt_dbg_q1_clear_valid,
    input ref_cnt_dbg_q1_dec_valid,
    input ref_cnt_dbg_q2_clear_valid,
    input ref_cnt_dbg_q2_dec_valid,
    input ref_cnt_dbg_q3_clear_valid,
    input ref_cnt_dbg_q3_dec_valid,
    // depchk tcmbar waiting-FIFO head state (1WG domain) - async completion
    // profile tracking for the TEMBAR covergroup
    input [9:0] twf_1wg_head_opcode,
    input       twf_1wg_empty,
    input       twf_1wg_umma_pop,
    input       twf_1wg_mbshift_pop,
    input       twf_1wg_ldlstmb_pop,
    // 2WG domain: pops go straight to the dppu done regs (no head opcode
    // sideband in RTL); the per-type done pulses identify the released type
    // RTL MB-path A request: true a mb_address (valid when aloc=1). The
    // decoded a_ls_desc belongs to the LS path only and must not be used
    // as the MB-passthrough column proxy.
    input [31:0] a_req_mb_addr_rtl,
    // RTL A set-id toggle: a_reuse_hit keeps the previous set id, any other
    // accept flips it. This is the true set-id domain for cp_a_set_id (the
    // operand_selection coverpoint cycles meta/sfa/sfb/d, an unrelated domain).
    input a_set_id_rtl,
    // B-buffer occupancy at uop arbitration: local stream vs remote stream
    // ready-data counts (the data_first arbiter compares these directly)
    input [9:0] arb_local_b_cnt,
    input [6:0] arb_remote_b_cnt,
    // RTL SFB set occupancy (checkpoint R104/R105): four 4-bit fields indexed
    // by SFB SET id, field s = set s; the nibble is the column (uop) window
    // that set is consuming, and only the set selected this cycle is non-zero.
    // Sampled at ev_sfb_req.
    input [15:0] umma_sfb_buffer_vector_rtl,
    // depchk inflight UMMA entry vectors (dependency overlap math):
    // a_rd = 3 x 16b start column (A reads, 8-col windows);
    // d_wr = 3 x {16b start col, 6b n_size} (D writes, N-col windows);
    // valid masks gate which entries are inflight
    input [2:0] one_wg_a_rd_vld_vec,
    input [3*16-1:0] one_wg_a_rd_vec,
    input [2:0] two_wg_a_rd_vld_vec,
    input [3*16-1:0] two_wg_a_rd_vec,
    input [2:0] one_wg_d_wr_vld_vec,
    input [3*22-1:0] one_wg_d_wr_vec,
    input [2:0] two_wg_d_wr_vld_vec,
    input [3*22-1:0] two_wg_d_wr_vec,
    // candidate MBSHIFT 8-col window start (top-of-FIFO) and LDLSTMB
    // 4x256b write stage address, per wg domain
    input [15:0] mbshift_addr_1wg,
    input [15:0] mbshift_addr_2wg,
    // ---- FC-DEP-UM: UMMA -> MBSHIFT hazard verdicts, straight from depchk ----
    // Each *_chk_pass already includes top_is_mbshift, so a value of 1 means
    // "the MBSHIFT at the head of this wg domain's queue found no conflict"
    // and 0 means "it is being held". That is the authoritative stall signal
    // for both hazard kinds (D-RAW and A-WAR).
    input            mbshift_1wg_raw_chk_pass,
    input            mbshift_1wg_war_chk_pass,
    input            mbshift_2wg_raw_chk_pass,
    input            mbshift_2wg_war_chk_pass,
    input            fifo_top_is_mbshift_1wg,
    input            fifo_top_is_mbshift_2wg,
    input [15:0] ldlstmb_addr_1wg,
    input [15:0] ldlstmb_addr_2wg,
    // uop issue ctrl wb-shift vectors: the per-uop D column stream used for
    // umma->umma RAW hazard classification (3 x 32b d mb addresses + valids)
    input [3*32-1:0] uop_d_addr_vec_0,
    input [3*32-1:0] uop_d_addr_vec_1,
    input [2:0] uop_wb_vld_0,
    input [2:0] uop_wb_vld_1,
    // per-wb-entry is_half, needed for the RTL lane/is_half compare term
    input [2:0] uop_is_half_vec_0,
    input [2:0] uop_is_half_vec_1,
    // uop_id of the stalled candidate and of the last uop of its own
    // instruction, per stream. uop_id runs 0..last, so (uop_id, is_last)
    // tells whether the stall hit the lowest / a middle / the highest uop
    // of that instruction's uop sequence for this QPPU.
    input [5:0]      uop_stall_uop_id_local,
    input            uop_stall_is_last_local,
    input [5:0]      uop_stall_uop_id_remote,
    input            uop_stall_is_last_remote,
    // RTL uop-level writeback-conflict verdict (gc_ppu_mma_uop_issue_check):
    // 0 means the candidate uop's 8-column D window collides with one of the
    // 3 in-flight wb entries, i.e. this cycle the uop IS dependency-stalled.
    // This is the authoritative FC-DEP-UU event; the depchk instruction
    // vectors below are only used for the overlap CLASSIFICATION.
    input            uop_instr_local_wb_check_pass,
    input            uop_instr_remote_wb_check_pass,
    // Which instruction slot the RTL actually SELECTED this cycle
    // (valid & simple_age match). Needed because wb_check_pass is a single
    // shared verdict computed for the selected uop only, so "blocked" must be
    // attributed to a slot using is_top, not a valid-OR.
    input            uop_instr_0_local_is_top,
    input            uop_instr_1_local_is_top,
    input            uop_instr_0_remote_is_top,
    input            uop_instr_1_remote_is_top,
    // Grant of the selected uop = all checks passed (sfb & b & wb & age).
    // Combined with wb_check_pass this isolates "blocked, and wb is one of the
    // blocking reasons", which is what the UMMA->UMMA D-RAW coverage wants.
    input            uop_instr_0_local_grant,
    input            uop_instr_1_local_grant,
    input            uop_instr_0_remote_grant,
    input            uop_instr_1_remote_grant,
    // ---- remote-B (peer) readiness, straight from uop_issue_check ----
    // An M/N-split uop needs B data from the peer PPU. RTL requires the PEER's
    // remote-B FIFO to hold a free group before the sender may push, and the
    // free-group requirement is 2 entries for dense / 4 for sparse, i.e. the
    // amount of B data this uop must be granted.
    input            uop_instr_local_peer_remote_check_pass,
    input            umma_instr_local_sparse,
    input            uop_instr_remote_b_check_pass,
    // how many B groups this uop still needs locally (RTL ack size)
    input [6:0]      umma_instr_remote_b_ack_check_size,
    // outstanding remote-B data count currently buffered locally
    input [6:0]      remote_b_buffer_data_cnt,
    // the uop's own d-mode, to tell whether it needs peer B at all
    input [2:0]      umma_instr_local_d_mode,
    // ---- per-resource check verdicts of the granted uop (RTL truth) ----
    // These replace the monitor-side src-outstanding guess used for the blocker
    // coverpoint. Only the checks that exist in uop_issue_check can be used:
    // B acknowledgement, SFB, wb (already bound), peer-remote (already bound)
    // and cmask. A-readiness is an instruction-level property handled in
    // instr_read_ctrl, so it is not part of the per-uop verdict here.
    input            uop_instr_local_b_ack_check_pass,
    input            uop_instr_local_sfb_check_pass,
    input            uop_instr_local_cmask_ready,
    input            uop_instr_remote_sfb_check_pass,
    // entry_id of the granted uop's owning instruction, so the d-mode dimension
    // can be aligned to the uop actually issued rather than the newest accept
    input [1:0]      ppu2qppu_0_req_uop_entry_id,
    // direct emptiness of the two candidate uop FIFOs (no pop inference)
    input            uop_instr_0_local_fifo_empty,
    input            uop_instr_1_local_fifo_empty,
    input            uop_instr_0_remote_fifo_empty,
    input            uop_instr_1_remote_fifo_empty,
    // candidate uop D address / is_half, taken from the SAME flops the RTL
    // compare uses (uop_instr_*_d_mb_addr_flop / *is_half_flop), so the
    // coverage-side classification sees exactly the values the RTL tested.
    input [31:0]     uop_instr_local_d_mb_addr_flop,
    input            uop_instr_local_is_half_flop,
    input [31:0]     uop_instr_remote_d_mb_addr_flop,
    input            uop_instr_remote_is_half_flop,
    // this PPU's identity. Checkpoint R107: bound directly to the ppu_id
    // signal inside the dut_mma bind scope (see the bind comment); the
    // +ppu_id plusarg (top_env_config.ppu_id source) remains as the
    // X-fallback in the sampling code.
    input ppu_id_rtl
);

    // ------------------------------------------------------------------

    // ==================================================================
    // 1. Decode struct 芒聙?shared types from umma_cov_types.svh
    // ==================================================================

    inst_common_t inst_common;
    inst_dec_t    inst_dec;

    // per-entry shadow tables: umma decode fields indexed by the RTL
    // 3-entry read window (entry_id_nxt at accept, cleared at
    // entry_N_clear). Request-issue sampling looks up the entry id that
    // the request packet itself carries, so observations always describe
    // the instruction that owns the request even when a newer instruction
    // has already overwritten inst_dec.
    typedef struct packed {
        logic         valid;
        inst_common_t common;
        inst_dec_t    instr_info;
        logic [2:0]   dmode;
        // accept-cycle RTL reuse state, latched the same beat as the decode
        logic         a_reuse_hit;
        logic         a_set_id;
        logic [7:0]   b_keep_clear;
        logic         normal_start_valid;
        logic [6:0]   normal_start_addr;
        logic         shift_start_valid;
        logic [6:0]   shift_start_addr;
        // Column IDs observed on this entry before it is released.
        logic [127:0] normal_column_seen, shift_column_seen;
        // Accept-cycle PC (dppu_mma2ppu_mma_instr_common_info_t.PC_plus_one,
        // VIVANTE_DV_DEBUG only). Kept alongside the write record so the
        // entry-clear verdict below can report "this PC wrote nothing".
        logic [47:0]  pc;
        // True when any real L1 read beat was observed for this entry
        // (ppu2l1lstx_rd_b_req_wr_valid with pkt.entry_id == e). A legal
        // B-reuse instruction that never issued a read is a reuse hit.
        logic         b_rd_issued;
        logic         sfb_first_uop_seen;
    } umma_entry_cov_t;
    umma_entry_cov_t umma_entry_cov[3];
    inst_dec_t b_d0_instr_info;
    inst_common_t b_d0_common;
    logic [2:0] b_d0_dmode;
    logic b_d0_a_reuse_hit, b_d0_entry_ok, b_d0_entry_live, b_d0_reuse_hit;
    always_comb begin
        b_d0_instr_info = '0; b_d0_common = '0; b_d0_dmode = '0;
        b_d0_a_reuse_hit = 1'b0; b_d0_entry_ok = 1'b0;
        b_d0_entry_live = 1'b0; b_d0_reuse_hit = 1'bx;
        if ((b_d0_valid === 1'b1) && !$isunknown(b_d0_entry_id) &&
            !$isunknown(b_instr_p_buf_sel) && (b_d0_entry_id < 2'd3) &&
            (umma_entry_cov[b_d0_entry_id].valid === 1'b1)) begin
            b_d0_instr_info = umma_entry_cov[b_d0_entry_id].instr_info;
            b_d0_common = umma_entry_cov[b_d0_entry_id].common;
            b_d0_dmode = umma_entry_cov[b_d0_entry_id].dmode;
            b_d0_a_reuse_hit = umma_entry_cov[b_d0_entry_id].a_reuse_hit;
            b_d0_entry_ok = 1'b1;
            case (b_d0_entry_id)
                2'd0: b_d0_entry_live = !entry_0_clear;
                2'd1: b_d0_entry_live = !entry_1_clear;
                2'd2: b_d0_entry_live = !entry_2_clear;
                default: b_d0_entry_live = 1'b0;
            endcase
            if (!$isunknown({b0_reuse_hit,b1_reuse_hit,b2_reuse_hit,b3_reuse_hit}))
                b_d0_reuse_hit = b_chain_reuse_hits[b_instr_p_buf_sel];
        end
    end

    // R106: D1 probes exclude dummy UOPs. Match each stream to its own entry.
    wire [2:0] local_sfb_first, remote_sfb_first;
    for (genvar e = 0; e < 3; e++) begin : g_sfb_first
        wire eligible;
        assign eligible = umma_entry_cov[e].valid &&
                          umma_entry_cov[e].common.wg_cnt &&
                          (umma_entry_cov[e].instr_info.bs != 2'd0) &&
                          !umma_entry_cov[e].sfb_first_uop_seen;
        assign local_sfb_first[e] = eligible && d1_instr_local_probe_valid &&
                                    (d1_instr_local_entry_id == e[1:0]);
        assign remote_sfb_first[e] = eligible && d1_instr_remote_probe_valid &&
                                     (d1_instr_remote_entry_id == e[1:0]);
    end

    // Consecutive instruction B-reuse chain (independent of B request timing).
    inst_dec_t   b_chain_prev_instr;
    logic        b_chain_prev_valid, b_chain_prev_wg_cnt;
    logic [2:0]  b_chain_prev_dmode;
    // Physical B sub-buffer of the preceding accepted instruction. The RTL
    // keep registers are indexed by p_buf_sel, so a buffer switch must be
    // compared in that space: with ws=1 1WG n_size=8/16 the logical b_buf_sel
    // is folded (e.g. b1 -> physical b0) and a logical change may not be a
    // physical one.
    logic [1:0]  b_chain_prev_p_buf_sel;
    longint unsigned b_instr_chain_len;
    logic [3:0]  b_chain_reuse_hits;
    logic        b_instr_chain_match;
    logic        b_buf_switch_reuse_match;
    logic [3:0]  b_reuse_seen_bufs;
    logic        b_reuse_tracking;
    logic [1:0]  b_buffer_clear_condition;
    logic [7:0]  b_clear_conditions;

    // Per-entry B reuse verdict read out at entry clear (write-record
    // evidence, see cg_b_reuse_addr_evidence). b_reuse_hit_pc_report /
    // b_reuse_miss_pc_report latch the accept-cycle PC for $display when a
    // verdict is surprising; they are observation only, never sampled.
    logic        b_reuse_req_q;
    logic        b_rd_evidence_q;
    logic [47:0] b_reuse_hit_pc_report;
    logic [47:0] b_reuse_miss_pc_report;

    // Compare the preceding and current valid UMMA instructions.
    //
    // The RTL keep-clear is gc_ppu_mma_b_read_ctrl.sv d0_b_buffer_keep_clear:
    //   (d_mode != prev_d_mode) | (b_sub_buffer_num != prev_b_sub_buffer_num) |
    //   (ws & ((n_size != prev_n_size) | (sparse != prev_sparse)))
    // i.e. exactly four terms, and the WS-gated pair only applies when ws==1.
    // Everything the coverage plan used to list as a separate "clear reason"
    // beyond those four (ws change, wg_cnt change, max_shift change, ws==0,
    // wg_cnt==1) does NOT clear keep in the RTL, so it must not be counted as
    // a clear reason. The unused bits 4..7 are tied 0 and their bins are
    // ignored in the covergroups below.
    // Bit order (bins are declared back-to-front in the coverpoints):
    //   bit0 max_shift_change   - not an RTL clear term (tied 0)
    //   bit1 n_size_change      - RTL term, ws-gated
    //   bit2 dmode_change       - RTL term
    //   bit3 current_ws_0       - not an RTL clear term (tied 0)
    //   bit4 ws_change          - not an RTL clear term (tied 0)
    //   bit5 current_wg_cnt_1   - not an RTL clear term (tied 0)
    //   bit6 wg_cnt_change      - not an RTL clear term (tied 0)
    //   bit7 sparse_change      - RTL term, ws-gated
    assign b_clear_conditions = {
        (b_d0_instr_info.ws === 1'b1) &&
            (b_chain_prev_instr.sp != b_d0_instr_info.sp),              // bit7 sparse
        1'b0,                                                          // bit6
        1'b0,                                                          // bit5
        1'b0,                                                          // bit4
        1'b0,                                                          // bit3
        (b_chain_prev_dmode != b_d0_dmode),                             // bit2 dmode
        (b_d0_instr_info.ws === 1'b1) &&
            (b_chain_prev_instr.n_size != b_d0_instr_info.n_size),       // bit1 n_size
        1'b0                                                           // bit0
    };

    assign b_chain_reuse_hits = {b3_reuse_hit, b2_reuse_hit,
                                 b1_reuse_hit, b0_reuse_hit};
    // A same-buffer reuse hit is decided by the RTL, not re-derived here.
    // gc_ppu_mma_b_read_ctrl.sv computes d0_bN_reuse_hit as
    //   !d0_b_buffer_keep_clear & valid & b_reuse &
    //   d1_instr_bN_keep & (umma_instr_reuse_index == d1_instr_bN_reuse_index)
    // where reuse_index is the 33-bit key {wg_cnt,ppu_id,group_id,v_buf_sel,
    // kind,b_type,m_size,n_size,b_trans_en,b_sw,sparse,ws} and the per-buffer
    // keep register is selected by the PHYSICAL p_buf_sel (logical v_buf_sel is
    // folded when ws=1 1WG n_size=8/16). Re-deriving that here with a handful
    // of field compares could not match the RTL on the folded-buffer cases, so
    // the bound d0_bN_reuse_hit ports are the single source of truth.
    // The hit must be read with the same PHYSICAL index the RTL used.
    always_comb begin
        b_instr_chain_match = 1'b0;
        if ((b_d0_entry_ok === 1'b1) && (b_chain_prev_valid === 1'b1) &&
            !$isunknown({b_instr_p_buf_sel,b_d0_instr_info.b_reuse}) &&
            !$isunknown(b_chain_reuse_hits)) begin
            b_instr_chain_match =
                (b_d0_instr_info.b_reuse === 1'b1) &&
                (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b1);
        end
    end

    // Separate switch coverage; do not extend the same-buffer chain.
    // Same rule as b_instr_chain_match: the reuse hit comes from the RTL
    // d0_bN_reuse_hit port, and the only extra condition is that this
    // instruction's PHYSICAL buffer differs from the preceding instruction's,
    // i.e. the reuse actually crossed to another sub-buffer. wg_cnt==0 and
    // ws==1 are already implied by any RTL reuse hit (B reuse only exists for
    // ws=1, 1WG), so they are not re-tested here.
    always_comb begin
        b_buf_switch_reuse_match = 1'b0;
        if ((b_d0_entry_ok === 1'b1) && (b_chain_prev_valid === 1'b1) &&
            !$isunknown({b_chain_prev_p_buf_sel,b_instr_p_buf_sel,b_d0_instr_info.b_reuse}) &&
            !$isunknown(b_chain_reuse_hits)) begin
            b_buf_switch_reuse_match =
                (b_d0_instr_info.b_reuse === 1'b1) &&
                (b_chain_prev_p_buf_sel != b_instr_p_buf_sel) &&
                (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b1);
        end
    end

    // entry id of the most recent UMMA accept, aligned with ev_umma_accept
    logic [1:0]      umma_accept_entry_id_q;
    // async instruction shadow tables: ldlstmb / mbshift have no RTL entry
    // id on their request path (only wg_cnt / group_id), so a small ring
    // per wg domain keyed by accept order is used (depth 4 covers the
    // RTL waiting-fifo occupancy).
    inst_dec_t    ldlstmb_instr_dec[2][4];
    inst_dec_t    mbshift_instr_dec[2][4];
    logic [1:0]   ldlstmb_dec_wr_ptr[2];
    logic [1:0]   mbshift_dec_wr_ptr[2];
    // B-request owner tracking: the B read path emits multiple requests
    // per instruction; each request's pkt.entry_id addresses the owner.
    // ldlstmb B-slot tracking (LS path) uses the ring index of the most
    // recent ldlstmb accept in that wg domain.
    logic [1:0]   ldlstmb_b_owner_idx_q[2];
    // request-owner entry ids locked on the raw request cycle (event
    // pulses fire one cycle later, when the pkt may already have moved)
    logic [1:0]   b_req_entry_id_q, a_req_mb_entry_id_q, a_req_ls_entry_id_q, sfb_req_entry_id_q;
    // RTL ldlstmb / mbshift slot snapshots locked on the raw accept cycle
    logic [2:0]   ldlstmb_slot_q_shape;
    logic [1:0]   ldlstmb_slot_q_multicast, ldlstmb_slot_q_decompress;
    logic [63:0]  ldlstmb_slot_q_ls_desc;
    logic [31:0]  ldlstmb_slot_q_mb_addr, mbshift_slot_q_mb_addr;

    // ==================================================================
    // 2. Derived / tracked values
    // ==================================================================
    // dmode decoded by RTL (mirrored for sampling)
    logic [2:0] derived_dmode;

    // credit mirrors: A / LDLSTMB / total, reproduce RTL check formulas
    int unsigned a_credit_cnt;
    int unsigned ldlstmb_credit_cnt;
    int unsigned total_credit_cnt;

    // peer remote-B occupancy mirror (valid/taken edge counting, per B7)
    int unsigned peer_push_cnt;    // ppu2peer_remote_b_data_valid
    int unsigned peer_pop_cnt;     // peer2ppu_remote_b_data_taken (local consumption)
    int unsigned peer_inflight_max;

    // B-lane release bookkeeping for reuse-hit windows
    logic [6:0] last_b_rel_addr [4];

    // previous-instruction snapshot for keep/reuse attribution
    inst_dec_t    prev_inst;
    logic         prev_valid;
    logic [2:0]   prev_dmode;
    logic         prev_wg_cnt;
    int unsigned  a_reuse_chain_len;
    int unsigned  meta_reuse_chain_len, sfa_reuse_chain_len;
    int unsigned  b_reuse_chain_len [4];

    // ==================================================================
    // 3. Event dictionary (deduped one-cycle pulses per event)
    // ==================================================================
    logic ev_umma_accept, ev_ldlstmb_accept, ev_mbshift_accept, ev_tembar_accept;
    logic ev_a_req_mb, ev_a_req_ls, ev_b_req, ev_meta_req, ev_sfa_req, ev_sfb_req, ev_mbshift_req;
    logic ev_src_rd_done_a, ev_src_rd_done_meta, ev_src_rd_done_sfa, ev_src_rd_done_sfb;
    logic ev_b_alloc, ev_b_release, ev_b_clear_rel;
    logic ev_uop_issue, ev_uop_done, ev_uop_last;
    logic ev_ldlstmb_done, ev_mbshift_done;
    logic ev_dep_gate;
    // FC-DEP-UM: an MBSHIFT at the head of a wg-domain queue is being held by
    // an UMMA hazard. depchk's *_chk_pass already folds in top_is_mbshift, so
    // "top is mbshift AND some chk_pass is 0" is the authoritative stall.
    // Combinational on purpose: the hazard type, blocking entry and overlap
    // profile are all derived from the SAME cycle's chk_pass/vector values, so
    // the sample must happen in that same cycle. A registered event would make
    // the verdict one cycle older than the vectors it is compared against.
    logic um_stall_now_1wg, um_stall_now_2wg;
    assign um_stall_now_1wg = fifo_top_is_mbshift_1wg &
                              (~mbshift_1wg_raw_chk_pass | ~mbshift_1wg_war_chk_pass);
    assign um_stall_now_2wg = fifo_top_is_mbshift_2wg &
                              (~mbshift_2wg_raw_chk_pass | ~mbshift_2wg_war_chk_pass);
    // FC-DEP-ML: a 4x256b LDLSTMB was accepted, i.e. an association with an
    // earlier MBSHIFT is being formed. Sampled here rather than riding an
    // unrelated event: the association pattern is a property of this LDLSTMB.

    // FC-DEP-AX: an async instruction (LDLSTMB/MBSHIFT) is sitting at the top
    // of a 1WG waiting FIFO and has NOT completed, so everything behind it in
    // that class is being held. Rising edge only, so one blocking episode is
    // counted once.
    // FC-DEP-UU-01 real event: a candidate uop is blocked because its D
    // window collides with an in-flight wb entry (RTL wb_check_pass==0).
    wire blk_local, blk_remote, ev_uu_wb_stall;
    logic uu_wb_stalled_q;

    // Sample the selected UOP and WB vectors on the first blocked edge.
    assign blk_local = ((uop_instr_0_local_is_top & ~uop_instr_0_local_grant) |
                        (uop_instr_1_local_is_top & ~uop_instr_1_local_grant)) &
                       ~uop_instr_local_wb_check_pass;
    assign blk_remote = ((uop_instr_0_remote_is_top & ~uop_instr_0_remote_grant) |
                         (uop_instr_1_remote_is_top & ~uop_instr_1_remote_grant)) &
                        ~uop_instr_remote_wb_check_pass;
    assign ev_uu_wb_stall = reset_ & (blk_local | blk_remote) & ~uu_wb_stalled_q;

    // Keep one event per continuous stall across both streams.
    always @(posedge clk) begin
        if (!reset_) uu_wb_stalled_q <= 1'b0;
        else         uu_wb_stalled_q <= blk_local | blk_remote;
    end
    logic ev_credit_block;

    logic ev_peer_push, ev_peer_pop;
    logic ev_entry_alloc, ev_entry_clear;

    // ==================================================================
    // 4. RTL hierarchical taps (all read-only)
    // ==================================================================
    // instruction entry pops: u_instr_issue_ctrl merges the 1WG cbdata
    // path and the 2WG dppu broadcast path and sorts by opcode; the
    // per-opcode pop valids are single-cycle committed-instruction
    // pulses (no valid&taken handshake dedup needed here).



    // decoded dmode + A reuse hit (RTL ground truth)

    // B read ctrl: keep clear reasons, per-virtual-sub-buffer reuse hits,
    // ring restart flag, alloc push

    // uop issue ctrl: arbitration mode + grant winner
    // candidate ages at arbitration time
    // writeback shift vectors (dependency gate)

    // depchk-driven dependency vectors (driven at instr_issue_ctrl level)

    // waiting FIFO: per-group LDLSTMB done bits

    // credit counters (RTL ground truth for cross-check)

    // ==================================================================
    // 5. Decode capture (once per accepted instruction)
    // ==================================================================
    // ==================================================================
    // 6.5 observation variables computed at event time for the section groups
    //     (declared before first use in decode-capture / event-gen blocks)
    // ==================================================================
    int unsigned  operand_selection, operand_column_class;
    logic [15:0]  operand_lane, operand_col;
    umma_dmode_e  dmode_e;
    logic [13:0]  b_ls_descriptor_address;   // raw ls_desc start addr; bins in coverpoint
    int unsigned  b_access_unit;
    int unsigned  b_unit_lanes;
    logic         b_buffer_restart;
    logic [3:0]   b_reuse_hit_bitmap;
    logic         a_reuse_hit, b_reuse_hit, a_resource_set_id;
    int unsigned  b_reuse_chain_class;
    int unsigned  a_resource_combination;
    logic [1:0]   a_missed_resource, a_chain_resource;
    int unsigned  a_resource_chain_length;
    logic         dependency_gate_active;
    logic         ab_prev_entry_live;

    // ev_umma_accept is the registered raw valid from the preceding cycle.
    // umma_accept_entry_id_q holds that instruction's allocation entry ID.
    // Evaluate before NBA updates; a clear on this edge is not counted live.
    always_comb begin
        ab_prev_entry_live = 1'b0;
        if (ev_umma_accept === 1'b1) begin
            case (umma_accept_entry_id_q)
                2'd0: ab_prev_entry_live = umma_entry_cov[0].valid & ~entry_0_clear;
                2'd1: ab_prev_entry_live = umma_entry_cov[1].valid & ~entry_1_clear;
                2'd2: ab_prev_entry_live = umma_entry_cov[2].valid & ~entry_2_clear;
                default: ab_prev_entry_live = 1'bx;
            endcase
        end else if (ev_umma_accept !== 1'b0) begin
            ab_prev_entry_live = 1'bx;
        end
    end
    int unsigned ls_request_arbitration_state;
    wire ls_both_pending = !d1_a_rd_req_fifo_empty && !d1_ldlstmb_rd_req_fifo_empty;
    wire [1:0] ls_credit_asymmetry =
        !ldlstmb_rd_check_pass ? (a_rd_ls_check_pass ? 2'd0 : 2'd3) :
                                 (a_rd_ls_check_pass ? 2'd2 : 2'd1);
    // Match the LS arbiter's 12-bit age wrap comparison.
    wire ldl_older_corner, a_older_corner;
    wire [1:0] ls_age_rel;
    assign ldl_older_corner = (ldl_head_age[11:10] == 2'b11) &&
                              (a_head_age[11:10]   == 2'b00);
    assign a_older_corner   = (a_head_age[11:10]   == 2'b11) &&
                              (ldl_head_age[11:10] == 2'b00);
    assign ls_age_rel = (ldl_head_age == a_head_age) ? 2'd1 :
                        ldl_older_corner             ? 2'd0 :
                        a_older_corner               ? 2'd2 :
                        (ldl_head_age < a_head_age)  ? 2'd0 : 2'd2;
    logic [1:0]   sfb_set_id, sfb_entry_index;
    // SFB request identity latched on the raw request cycle (ev_sfb_req pulse
    // arrives one cycle later, when the wires carry the next request)
    logic [1:0]   sfb_req_set_id_q;
    logic [15:0]  sfb_req_vector_q;
    logic [6:0]   b_wr_addr_q;
    // Sub-buffer wrap, detected on the RTL's own per-lane physical write
    // addresses: a lane whose paddr is LOWER than the previous lane's paddr
    // has crossed the sub-buffer end and restarted at the ring head (the
    // b_buffer_paddr function subtracts sub_buf_max when it overflows).
    //   0 none   - no lane crossed the end
    //   1 partial- leading lanes high, trailing lanes wrapped (mid-unit ring)
    //   2 full   - the first lane already wrapped (beat starts past the end)
    // Per chain (normal / shift are independent pointer chains).
    typedef enum int {
        B_WRAP_NONE = 0,
        B_WRAP_PARTIAL = 1,
        B_WRAP_FULL = 2
    } b_wrap_kind_e;
    b_wrap_kind_e  b_wrap_normal_q, b_wrap_shift_q;
    logic          b_wrap_normal_valid_q, b_wrap_shift_valid_q;
    // Lane paddr arrays driven combinationally from the 16 bound ports.
    logic [6:0]    b_d1_paddr_normal_q [8];
    logic [6:0]    b_d1_paddr_shift_q  [8];
    always_comb begin
        b_d1_paddr_normal_q = '{b_d1_paddr_normal_0, b_d1_paddr_normal_1,
                                 b_d1_paddr_normal_2, b_d1_paddr_normal_3,
                                 b_d1_paddr_normal_4, b_d1_paddr_normal_5,
                                 b_d1_paddr_normal_6, b_d1_paddr_normal_7};
        b_d1_paddr_shift_q  = '{b_d1_paddr_shift_0,  b_d1_paddr_shift_1,
                                 b_d1_paddr_shift_2,  b_d1_paddr_shift_3,
                                 b_d1_paddr_shift_4,  b_d1_paddr_shift_5,
                                 b_d1_paddr_shift_6,  b_d1_paddr_shift_7};
    end
    int unsigned  uop_blocking_source;
    // d-mode of the instruction that owns the uop currently being checked,
    // resolved through that uop's own entry_id (see cp_issued_uop_dmode)
    umma_dmode_e  uop_owner_dmode;
    logic         uop_owner_dmode_valid;
    // ev_uop_issue is a registered pulse: it fires one cycle after the RTL
    // asserted ppu2qppu_0_req_uop_valid, while every signal that describes that
    // uop (entry_id, the per-resource check verdicts, the arbiter pops) is
    // combinational and has already moved on to the NEXT uop by then. These
    // registers latch the issue-cycle values so the sample reads the uop the
    // pulse actually belongs to.
    logic [1:0]   uop_issue_entry_id_q;
    logic         uop_issue_b_ack_pass_q;
    logic         uop_issue_wb_pass_q;
    logic         uop_issue_sfb_pass_q;
    logic         uop_issue_cmask_ready_q;
    logic         uop_issue_peer_remote_pass_q;
    logic [2:0]   uop_issue_dmode_q;
    logic         uop_issue_remote_b_pass_q;
    logic [6:0]   uop_issue_ack_size_q;
    logic [6:0]   uop_issue_remote_b_cnt_q;
    // Remote-side uop position of the issuing uop, latched on the raw issue
    // cycle alongside the other verdict fields.
    logic [5:0]   uop_issue_remote_uop_id_q;
    // R118 observes all issue opportunities, including both queues empty.
    wire arb_sample_valid, local_candidate_empty, remote_candidate_empty;
    wire both_candidates_valid;
    wire [1:0] arb_age_relation, remaining_b_data_relation;
    assign arb_sample_valid = reset_ && arb_issue_cycle;
    assign local_candidate_empty = uop_instr_0_local_fifo_empty && uop_instr_1_local_fifo_empty;
    assign remote_candidate_empty = uop_instr_0_remote_fifo_empty && uop_instr_1_remote_fifo_empty;

    // Compare only the D0 candidates that compete for a single grant.
    assign both_candidates_valid = arb_sample_valid && normal_uop_all_valid &&
                                   normal_uop_need_arbiter;
    assign arb_age_relation = normal_age_is_same ? 2'd1 :
                              normal_local_age_is_small ? 2'd0 : 2'd2;
    assign remaining_b_data_relation =
        (arb_local_b_cnt >  {3'd0, arb_remote_b_cnt}) ? 2'd0 :
        (arb_local_b_cnt == {3'd0, arb_remote_b_cnt}) ? 2'd1 : 2'd2;
    int unsigned  umma_to_umma_column_overlap;
    logic [2:0]   instruction_distance_bitmap;
    int unsigned  async_to_umma_producer_type, consumer_sparse_enable, consumer_block_scaling_enable, consumer_reuse_profile, async_to_umma_wgcnt;
    // FC-DEP-UU-01/05/06/07: -1 = no real overlap this event (not sampled)
    int           umma_to_umma_uop_overlap_class;
    // instruction-level overlap class for the SAME stall event: producer
    // instruction D range vs consumer instruction D range (N columns each),
    // so the two containment profiles become reachable.
    int           umma_to_umma_instruction_overlap_class;
    // uop_id coverage of the stalled uop, per QPPU: which position in the
    // instruction's uop_id sequence (lowest / middle / highest) was blocked.
    int unsigned  stalled_uop_id_position;
    int unsigned  stalled_uop_id_value;
    int unsigned  stalled_qppu_id;
    // NOTE: dmode is NOT carried in the RTL wb vector and the uop-level
    // compare has no dmode term, so the instruction-level overlap and the
    // dmode pair are computed at umma_instr_valid time from the entry shadow
    // table (umma_entry_cov), NOT from a wb-entry mirror.
    logic [2:0]   consumer_dmode;
    logic [2:0]   producer_dmode;
    // producer entry id of the instruction-level overlap (for logging)
    int           blocking_instruction_entry_id;
    // consumer acc of the instruction-level overlap pair. A consumer with
    // acc=0 does not read D, so it forms no matrix-D RAW and is filtered out.
    logic         consumer_accumulate_enable;
    // instruction-level wgcnt pair (FC-DEP-UU-02/05). The RTL wb vector carries
    // no wgcnt field and holds qppu0/1 and qppu2/3 uops in the same vector, so
    // the producer's wgcnt CANNOT be recovered at uop level. Both sides are
    // taken from the entry shadow table / accept-time input instead.
    logic         producer_wgcnt, consumer_wgcnt;
    // uop-level fact the RTL actually exposes: which wb vector(s) blocked the
    // candidate. vector_0 holds qppu0/1 uops, vector_1 holds qppu2/3 uops;
    // 1x4/4x1/s_2x2 check both, D_2x2 checks only one (ppu_id dependent).
    // 0=v0 only 1=v1 only 2=both
    int unsigned  blocking_vector_domain;
    int unsigned  umma_mbshift_hazard_type, umma_mbshift_wgcnt, umma_mbshift_address_class;
    int signed    umma_mbshift_overlap_profile;  // -1 skips unclassified stalls
    // FC-DEP-UM: which tracked UMMA entry actually blocked the MBSHIFT, and the
    // producer's D width. Being blocked is not enough to characterise the
    // dependency - the cross has to say WHICH of the 3 D-write / A-read
    // tracking entries was the one holding it, otherwise two very different
    // RTL paths (fresh entry vs almost-retired entry) look identical.
    int unsigned  umma_mbshift_blocking_entry;   // 0..2 = D-write/A-read vector index
    int unsigned  umma_mbshift_producer_width_class;      // producer window width class
    int unsigned  mbshift_ldlstmb_pattern, mbshift_ldlstmb_wgcnt;
    int unsigned  tembar_wgcnt, tembar_pending_profile, tembar_last_completed_type, tembar_pending_umma_count;
    // FC-P2P (reworked): a uop that needs peer B data is held because the B
    // data has not arrived. Observe how many B groups the uop is still short of
    // (the pending depth) and which d-mode it belongs to, so the coverage says
    // "uops pending on B" rather than a raw peer-request count.
    int unsigned  remote_b_pending_group_count;
    int unsigned  remote_b_dmode_class;
    logic         remote_b_uop_pending;
    // Position of the pending uop inside its instruction. uop_issue_remote_uop_id_q
    // is the absolute id (0..n_size_adj-1, n_size_adj = n_size>>1 for D modes);
    // remote_uop_id_relative folds it against the instruction's last id so the
    // first/second/last positions can be recognised for any N.
    int unsigned  remote_uop_id_relative;
    // cmask derived observations
    int unsigned  cmask_sub_id;
    logic         cmask_non_mask, cmask_start_atom;
    logic [7:0]   cmask_masked_sz, cmask_nonmasked_sz, cmask_start_off;
    int unsigned  cmask_result_class;

    // per-source read outstanding counters for the current instruction
    // (source-request pulse increments, read-done pulse decrements; the
    // uop-issue blocker observation reads them at issue time)
    int unsigned  src_outst_a_q, src_outst_b_q;
    int unsigned  src_outst_meta_q, src_outst_sfa_q, src_outst_sfb_q;

    // Count instructions selecting other logical buffers after each keep.
    logic [3:0] b_other_buf_count_valid;
    longint unsigned b_other_buf_count [4];

    // UMMA accept order queue: one entry_id per umma_instr_valid, oldest
    // first. The position of a producer inside this queue relative to the
    // consumer's own accept tells the instruction distance, which is what
    // FC-DEP-UU-04 needs. A plain counter cannot express this (it never
    // resets, so "adjacent" would only ever fire once).
    int unsigned  umma_accept_order_queue[$];
    // FC-DEP-UU-04/07 predecessor-dependency bitmap for the most recent
    // instruction-level compare: bit i set means this instruction depends on
    // the predecessor (i+1) accepts back. Latched at accept time and consumed
    // by the uop-level stall sample.
    logic [2:0]   instruction_distance_latched;
    // ---- async (LDLSTMB / MBSHIFT) inflight queue ----
    // RTL only exposes per-QPPU done pulses plus the 1WG per-class waiting
    // FIFOs, so the "an async instruction is still running" fact is rebuilt
    // here: every accepted async instruction is pushed with its type, wg_cnt
    // and a remaining-QPPU counter (4), and each done pulse decrements the
    // matching head entry; at zero it is popped. The head is then the oldest
    // unfinished async instruction, i.e. exactly the producer that a later
    // UMMA has to wait for. Works identically for 1WG and 2WG.
    typedef struct packed {
        logic [9:0]  opcode;      // OP_LDLSTMB / OP_MBSHIFT
        logic        wg_cnt;      // 0=1wg, 1=2wg
        logic [3:0]  group_number;// shader group: a producer from another group
                                  // does NOT block (depchk keeps per-class FIFOs)
        logic [2:0]  remain;      // QPPUs still expected to report done
    } async_inflight_t;
    async_inflight_t async_q[$];

    // mbshift->ldlstmb sequence pattern class (monitor classification):
    // 0=direct alternation 1=multiple pair batch 2=other-wg interleaved
    // 3=non-4x256 ldlstmb between two 4x256
    int unsigned  ml_seq_cls_q;
    int unsigned  ml_pair_run_q;   // consecutive 4x256b LDLSTMB count in a batch
    int unsigned  ml_last_wg_q;    // wg domain of the last accepted MBSHIFT
    logic         ml_last_was_mbshift_q;  // an MBSHIFT immediately precedes
    // accept-cycle identity of the LDLSTMB instruction, latched because
    // ev_ldlstmb_accept is registered and the bundle will have advanced by then
    logic [2:0]   ldlstmb_accept_shape_q;
    logic         ldlstmb_accept_wgcnt_q;

    // FC-DEP-ML association class for the instruction being accepted THIS
    // cycle. Pure combinational from the current registers and the current
    // accept inputs, so the value sampled and the value stored are the same
    // one: an instruction-to-instruction relationship must not be reported one
    // cycle late, or a back-to-back accept on the next cycle would be
    // attributed to the wrong instruction.
    function automatic int unsigned mbshift_ldlstmb_class_now(
        input logic        ldlstmb_accept,
        input logic [2:0]  ldlstmb_shape,
        input logic        ldlstmb_wgcnt,
        input logic        pair_run_is_zero,
        input logic        last_was_mbshift,
        input logic        last_wgcnt);
        if (ldlstmb_shape != 3'h1)   return 3;   // non-4x256b never associates
        if (ldlstmb_wgcnt != last_wgcnt) return 2;   // foreign wg domain
        if (last_was_mbshift && pair_run_is_zero) return 0;  // one-to-one
        return 1;                                 // further member of a batch
    endfunction

    // per-instruction peer remote-B request count: peer_push_cnt snapshot
    // at accept vs current value gives the requests this instruction issued
    int unsigned  peer_req_base_q;

    // +ppu_id plusarg mirror (see port comment): value 0 used when the
    // plusarg is absent (dut_mma default). Read once at time 0.
    bit           ppu_id_plusarg;
    initial begin
        if (!$value$plusargs("ppu_id=%b", ppu_id_plusarg))
            ppu_id_plusarg = 1'b0;
    end

    // TEMBAR async-completion tracking (per wg domain):
    //   profile bits accumulate which async types were issued (and are still
    //   tracked) ahead of the barrier in this domain: bit0=umma bit1=mbshift
    //   bit2=ldlstmb; last_async records which type completed most recently
    //   (release-determining); prior_umma_cnt counts completed UMMAs since
    //   the last barrier in this domain; other_pending mirrors whether the
    //   opposite domain still has tracked async instructions.
    logic [2:0]   tmb_profile_q [1:0];
    logic [1:0]   tmb_last_q    [1:0];
    int unsigned  tmb_umma_cnt_q [1:0];
    // [domain] = "the OTHER wgcnt domain still has work pending", snapshotted
    // when this domain's barrier releases

    int unsigned  tmb_async_cnt_q [1:0][2:0]; // [domain][type] outstanding

    always @(posedge clk) begin
        if (!reset_) begin
            prev_valid <= 1'b0;
            a_reuse_chain_len    <= 0;
            meta_reuse_chain_len <= 0;
            sfa_reuse_chain_len  <= 0;
            for (int i = 0; i < 4; i++) b_reuse_chain_len[i] <= 0;
            for (int d = 0; d < 2; d++) begin
                tmb_profile_q[d]     <= 3'b000;
                tmb_last_q[d]        <= 2'd0;
                tmb_umma_cnt_q[d]    <= 0;

                for (int t = 0; t < 3; t++) tmb_async_cnt_q[d][t] <= 0;
            end
            src_outst_a_q <= 0; src_outst_b_q <= 0;
            src_outst_meta_q <= 0; src_outst_sfa_q <= 0; src_outst_sfb_q <= 0;
            umma_accept_order_queue.delete();
            instruction_distance_latched = 3'b000;
            async_q.delete();
            ml_seq_cls_q <= 0; ml_pair_run_q <= 0; ml_last_wg_q <= 0;
            ml_last_was_mbshift_q <= 1'b0;
            umma_to_umma_uop_overlap_class <= -1;
            umma_to_umma_instruction_overlap_class = -1;
            stalled_uop_id_position <= 0;
            stalled_uop_id_value <= 0;
            stalled_qppu_id <= 0;
            consumer_dmode = 3'd0;
            producer_dmode = 3'd0;
            blocking_instruction_entry_id = -1;
            consumer_accumulate_enable   = 1'b0;
            producer_wgcnt = 1'b0;
            consumer_wgcnt = 1'b0;
            blocking_vector_domain = 0;            peer_req_base_q <= 0;
            {b_req_entry_id_q, a_req_mb_entry_id_q,
             a_req_ls_entry_id_q, sfb_req_entry_id_q} <= '0;
            {b_wrap_normal_valid_q, b_wrap_shift_valid_q} <= 1'b0;
            {ldlstmb_slot_q_shape, ldlstmb_slot_q_multicast,
             ldlstmb_slot_q_decompress, ldlstmb_slot_q_ls_desc,
             ldlstmb_slot_q_mb_addr, mbshift_slot_q_mb_addr} <= '0;
            for (int e = 0; e < 3; e++) begin
                umma_entry_cov[e] <= '0;
            end
            umma_accept_entry_id_q <= 2'd0;
            for (int w = 0; w < 2; w++) begin
                for (int r = 0; r < 4; r++) begin
                    ldlstmb_instr_dec[w][r] <= '0;
                    mbshift_instr_dec[w][r] <= '0;
                end
                ldlstmb_dec_wr_ptr[w] <= 2'd0;
                mbshift_dec_wr_ptr[w] <= 2'd0;
                ldlstmb_b_owner_idx_q[w] <= 2'd0;
            end
        end else begin
            // A simultaneous first issue consumes the entry's first event too.
            for (int e = 0; e < 3; e++) begin
                if (local_sfb_first[e] || remote_sfb_first[e])
                    umma_entry_cov[e].sfb_first_uop_seen <= 1'b1;
            end
            // per-opcode committed pops from u_instr_issue_ctrl
            // (single-cycle pulses; bundles carry the decoded fields)
            if (umma_instr_valid_i) begin
                inst_common.opcode <= umma_instr_common_info_i.opcode;
                inst_common.wg_cnt <= umma_instr_common_info_i.wg_cnt;
                inst_common.age    <= umma_instr_common_info_i.instr_age;
                inst_dec.a_ls_desc   <= umma_instr_bundle_i.g_umma.a_ls_desc;
                inst_dec.b_ls_desc   <= umma_instr_bundle_i.g_umma.b_ls_desc;
                inst_dec.aloc        <= umma_instr_bundle_i.g_umma.aloc;
                inst_dec.kind        <= umma_instr_bundle_i.g_umma.kind;
                inst_dec.a_type      <= umma_instr_bundle_i.g_umma.a_type;
                inst_dec.b_type      <= umma_instr_bundle_i.g_umma.b_type;
                inst_dec.d_type      <= umma_instr_bundle_i.g_umma.d_type;
                inst_dec.acc         <= umma_instr_bundle_i.g_umma.acc;
                inst_dec.dscale      <= umma_instr_bundle_i.g_umma.dscale;
                inst_dec.sp          <= umma_instr_bundle_i.g_umma.sp;
                inst_dec.sp_sel      <= umma_instr_bundle_i.g_umma.sp_sel;
                inst_dec.bs          <= umma_instr_bundle_i.g_umma.bs;
                inst_dec.bs_type     <= umma_instr_bundle_i.g_umma.bs_type;
                inst_dec.mask_en     <= umma_instr_bundle_i.g_umma.mask_en;
                inst_dec.ws          <= umma_instr_bundle_i.g_umma.ws;
                inst_dec.a_keep      <= umma_instr_bundle_i.g_umma.a_keep;
                inst_dec.a_reuse     <= umma_instr_bundle_i.g_umma.a_reuse;
                inst_dec.b_keep      <= umma_instr_bundle_i.g_umma.b_keep;
                inst_dec.b_reuse     <= umma_instr_bundle_i.g_umma.b_reuse;
                inst_dec.b_buf_sel   <= umma_instr_bundle_i.g_umma.b_buf_sel;
                inst_dec.int_clamp   <= umma_instr_bundle_i.g_umma.int_clamp;
                inst_dec.a_trans     <= umma_instr_bundle_i.g_umma.a_trans;
                inst_dec.b_trans     <= umma_instr_bundle_i.g_umma.b_trans;
                inst_dec.a_neg       <= umma_instr_bundle_i.g_umma.a_neg;
                inst_dec.b_neg       <= umma_instr_bundle_i.g_umma.b_neg;
                inst_dec.m_size      <= umma_instr_bundle_i.g_umma.m_size;
                inst_dec.n_size      <= umma_instr_bundle_i.g_umma.n_size;
                inst_dec.max_shift   <= umma_instr_bundle_i.g_umma.max_shift;
                inst_dec.sfb_id      <= umma_instr_bundle_i.g_umma.sfb_id;
                inst_dec.sfa_id      <= umma_instr_bundle_i.g_umma.sfa_id;
                inst_dec.meta_mb_addr<= umma_instr_bundle_i.g_umma.meta_mb_addr;
                inst_dec.sfa_mb_addr <= umma_instr_bundle_i.g_umma.sfa_mb_addr;
                inst_dec.sfb_mb_addr <= umma_instr_bundle_i.g_umma.sfb_mb_addr;
                inst_dec.d_mb_addr   <= umma_instr_bundle_i.g_umma.d_mb_addr;
                inst_dec.mask_data   <= umma_instr_bundle_i.g_umma.mask_data[127:0];
                umma_accept_entry_id_q <= entry_id_nxt;

                // B chain state advances on the owner-aligned D0 event.
            end
            // Capture each path's first write address for this instruction.
            if ((ppu2l1lstx_rd_b_req_wr_valid === 1'b1) &&
                !$isunknown(ppu2l1lstx_rd_b_req_pkt.entry_id) &&
                (ppu2l1lstx_rd_b_req_pkt.entry_id < 3)) begin
                if (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].valid === 1'b1) begin
                    umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].b_rd_issued <= 1'b1;
                    if ((ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) &&
                        !$isunknown(ppu2l1lstx_rd_b_req_normal_wr_addr))
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].normal_column_seen[ppu2l1lstx_rd_b_req_normal_wr_addr] <= 1'b1;
                    if ((ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) &&
                        !$isunknown(ppu2l1lstx_rd_b_req_shift_wr_addr))
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].shift_column_seen[ppu2l1lstx_rd_b_req_shift_wr_addr] <= 1'b1;
                    if ((ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) &&
                        (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].normal_start_valid === 1'b0)) begin
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].normal_start_valid <= 1'b1;
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].normal_start_addr <=
                            ppu2l1lstx_rd_b_req_normal_wr_addr;
                    end
                    if ((ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) &&
                        (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].shift_start_valid === 1'b0)) begin
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].shift_start_valid <= 1'b1;
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].shift_start_addr <=
                            ppu2l1lstx_rd_b_req_shift_wr_addr;
                    end
                end
            end
            // Entry release: read out the accumulated write record first,
            // then invalidate. The record holds everything the entry's
            // instruction wrote to the B buffer (per pkt.entry_id beats) plus
            // the accept-cycle b_reuse/PC, so the clear edge is the verdict
            // point for "did this PC's B addresses get re-read".
            for (int e = 0; e < 3; e++) begin
                if ((e == 0 && entry_0_clear) || (e == 1 && entry_1_clear) ||
                    (e == 2 && entry_2_clear)) begin
                    if (umma_entry_cov[e].valid === 1'b1) begin
                        b_reuse_req_q   = umma_entry_cov[e].instr_info.b_reuse;
                        b_rd_evidence_q = umma_entry_cov[e].b_rd_issued;
                        u_cg_b_reuse_addr_evidence.sample();
                        if (b_reuse_req_q === 1'b1)
                            if (b_rd_evidence_q === 1'b0)
                                b_reuse_hit_pc_report  = umma_entry_cov[e].pc;
                            else
                                b_reuse_miss_pc_report = umma_entry_cov[e].pc;
                    end
                    umma_entry_cov[e] <= '0;
                end
            end
            // Allocate last so a same-cycle replacement survives the clear.
            if (umma_instr_valid_i) begin
                umma_entry_cov[entry_id_nxt].common.opcode <= umma_instr_common_info_i.opcode;
                umma_entry_cov[entry_id_nxt].common.wg_cnt <= umma_instr_common_info_i.wg_cnt;
                umma_entry_cov[entry_id_nxt].common.age    <= umma_instr_common_info_i.instr_age;
                umma_entry_cov[entry_id_nxt].dmode         <= dmode_rtl;
                umma_entry_cov[entry_id_nxt].instr_info <= make_umma_instr_info(umma_instr_bundle_i.g_umma);
                umma_entry_cov[entry_id_nxt].valid <= 1'b1;
                umma_entry_cov[entry_id_nxt].sfb_first_uop_seen <= 1'b0;
                umma_entry_cov[entry_id_nxt].a_reuse_hit  <= a_reuse_hit_rtl;
                umma_entry_cov[entry_id_nxt].a_set_id     <= a_set_id_rtl;
                umma_entry_cov[entry_id_nxt].b_keep_clear <= b_keep_clear;
                umma_entry_cov[entry_id_nxt].normal_start_valid <= 1'b0;
                umma_entry_cov[entry_id_nxt].shift_start_valid  <= 1'b0;
                umma_entry_cov[entry_id_nxt].normal_column_seen <= '0;
                umma_entry_cov[entry_id_nxt].shift_column_seen  <= '0;
                umma_entry_cov[entry_id_nxt].pc <= umma_instr_common_info_i.PC_plus_one;
                umma_entry_cov[entry_id_nxt].b_rd_issued <= 1'b0;
            end
            if (ldlstmb_instr_valid_i) begin
                inst_dec.ldlstmb_ls_desc    <= ldlstmb_instr_bundle_i.g_ldlstmb.ls_desc;
                inst_dec.ldlstmb_mb_addr    <= ldlstmb_instr_bundle_i.g_ldlstmb.mb_addr;
                inst_dec.ldlstmb_shape      <= ldlstmb_instr_bundle_i.g_ldlstmb.shape;
                inst_dec.ldlstmb_multicast  <= ldlstmb_instr_bundle_i.g_ldlstmb.multicast;
                inst_dec.ldlstmb_decompress <= ldlstmb_instr_bundle_i.g_ldlstmb.decompress;
                ldlstmb_instr_dec[ldlstmb_instr_common_info_i.wg_cnt][ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt]].ldlstmb_ls_desc    <= ldlstmb_instr_bundle_i.g_ldlstmb.ls_desc;
                ldlstmb_instr_dec[ldlstmb_instr_common_info_i.wg_cnt][ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt]].ldlstmb_mb_addr    <= ldlstmb_instr_bundle_i.g_ldlstmb.mb_addr;
                ldlstmb_instr_dec[ldlstmb_instr_common_info_i.wg_cnt][ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt]].ldlstmb_shape      <= ldlstmb_instr_bundle_i.g_ldlstmb.shape;
                ldlstmb_instr_dec[ldlstmb_instr_common_info_i.wg_cnt][ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt]].ldlstmb_multicast  <= ldlstmb_instr_bundle_i.g_ldlstmb.multicast;
                ldlstmb_instr_dec[ldlstmb_instr_common_info_i.wg_cnt][ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt]].ldlstmb_decompress <= ldlstmb_instr_bundle_i.g_ldlstmb.decompress;
                ldlstmb_b_owner_idx_q[ldlstmb_instr_common_info_i.wg_cnt] <= ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt];
                ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt] <= ldlstmb_dec_wr_ptr[ldlstmb_instr_common_info_i.wg_cnt] + 1'b1;
            end
            if (mbshift_instr_valid_i) begin
                inst_dec.mbshift_mb_addr <= mbshift_instr_bundle_i.g_mbshift.mb_addr;
                mbshift_instr_dec[mbshift_instr_common_info_i.wg_cnt][mbshift_dec_wr_ptr[mbshift_instr_common_info_i.wg_cnt]].mbshift_mb_addr <= mbshift_instr_bundle_i.g_mbshift.mb_addr;
                mbshift_dec_wr_ptr[mbshift_instr_common_info_i.wg_cnt] <= mbshift_dec_wr_ptr[mbshift_instr_common_info_i.wg_cnt] + 1'b1;
            end
            // tcmbar: decode fields straight from the cbctrl request pkt
            if (ev_tembar_accept) begin
                inst_dec.tmb_bwg_id    <= ppu_mma2cbctrl_tembar_req_pkt_i.local_bwg_id;
                inst_dec.tmb_mbar_addr <= ppu_mma2cbctrl_tembar_req_pkt_i.address;
                inst_dec.tmb_wg_mask   <= ppu_mma2cbctrl_tembar_req_pkt_i.wg_mask;
                inst_dec.tmb_multicast <= ppu_mma2cbctrl_tembar_req_pkt_i.multicast;
            end
            // RTL dmode mirror
            if (umma_instr_valid_i) begin
                derived_dmode <= dmode_rtl;
                dmode_e <= umma_dmode_e'(dmode_rtl);
            end

            // Count consecutive instruction-level A reuse hits separately
            // for each participating resource. An inactive resource ends its
            // own chain; a reuse miss or non-reuse ends all three chains.
            // Update on raw valid so delayed sampling sees this instruction's
            // counts, including for consecutive valid cycles.
            if (umma_instr_valid_i) begin
                if (umma_instr_bundle_i.g_umma.a_reuse && a_reuse_hit_rtl) begin
                    a_reuse_chain_len <= a_reuse_chain_len + 1;
                    if (umma_instr_bundle_i.g_umma.sp)
                        meta_reuse_chain_len <= meta_reuse_chain_len + 1;
                    else
                        meta_reuse_chain_len <= 0;
                    if (umma_instr_bundle_i.g_umma.bs != 2'd0)
                        sfa_reuse_chain_len <= sfa_reuse_chain_len + 1;
                    else
                        sfa_reuse_chain_len <= 0;
                end else begin
                    a_reuse_chain_len    <= 0;
                    meta_reuse_chain_len <= 0;
                    sfa_reuse_chain_len  <= 0;
                end
            end
            if (ev_umma_accept) begin
                prev_inst <= inst_dec;
                prev_dmode <= derived_dmode;
                prev_wg_cnt <= inst_common.wg_cnt;
                prev_valid <= 1'b1;
            end

            // TEMBAR async-completion tracking per wg domain (idx 0=1wg,
            // 1=2wg). Accepted async instructions set their profile bit and
            // are counted (UMMA only); the corresponding release (1WG:
            // depchk waiting-FIFO pop keyed by the head opcode; 2WG: the
            // dppu per-type done pulses) clears the bit when it is the last
            // tracked instruction of that type and records the completed
            // type as the most recent one. A TEMBAR arv observed in one
            // domain snapshots the opposite domain's tracked-not-yet-done
            // state as other-domain pending.
            // UMMA accept order queue: keeps only the instruction entries that
            // are still live, in accept order. Push on accept, remove on
            // entry_clear, so each entry_id appears at most once and the
            // position of a producer directly gives its instruction distance.
            // Removal runs first so a clear-and-reallocate in the same cycle
            // re-enters at the tail (its new, youngest position).
            for (int q_i = umma_accept_order_queue.size() - 1; q_i >= 0; q_i--) begin
                if (((umma_accept_order_queue[q_i] == 0) && entry_0_clear) ||
                    ((umma_accept_order_queue[q_i] == 1) && entry_1_clear) ||
                    ((umma_accept_order_queue[q_i] == 2) && entry_2_clear))
                    umma_accept_order_queue.delete(q_i);
            end
            if (umma_instr_valid_i)
                umma_accept_order_queue.push_back(entry_id_nxt);

            // ---- async inflight queue (LDLSTMB / MBSHIFT) ----
            // Push on accept, decrement the head on each matching per-QPPU done
            // pulse, pop at zero. The head is therefore the oldest async
            // instruction that has not finished all four QPPU completions -
            // exactly the producer a later UMMA must wait for. Same code path
            // for 1WG and 2WG, so the same_2wg bin becomes reachable.
            begin : async_q_maint
                int qi;
                // decrement phase: a done pulse belongs to the instruction whose
                // wg_cnt matches, and completions arrive per QPPU
                if (|{qppu2ppu_0_ldlstmb_done, qppu2ppu_1_ldlstmb_done,
                      qppu2ppu_2_ldlstmb_done, qppu2ppu_3_ldlstmb_done}) begin
                    for (qi = 0; qi < async_q.size(); qi++) begin
                        if ((async_q[qi].opcode == OP_LDLSTMB) &&
                            (async_q[qi].remain != 0)) begin
                            async_q[qi].remain = async_q[qi].remain - 1;
                            break;
                        end
                    end
                end
                if (|{qppu2ppu_0_mbshift_done, qppu2ppu_1_mbshift_done,
                      qppu2ppu_2_mbshift_done, qppu2ppu_3_mbshift_done}) begin
                    for (qi = 0; qi < async_q.size(); qi++) begin
                        if ((async_q[qi].opcode == OP_MBSHIFT) &&
                            (async_q[qi].remain != 0)) begin
                            async_q[qi].remain = async_q[qi].remain - 1;
                            break;
                        end
                    end
                end
                // pop phase: drop every fully-completed head entry
                while ((async_q.size() != 0) && (async_q[0].remain == 0))
                    async_q.pop_front();
                // push phase: newest async instruction goes to the tail
                if (ldlstmb_instr_valid_i)
                    async_q.push_back('{opcode: OP_LDLSTMB,
                                        wg_cnt: ldlstmb_instr_common_info_i.wg_cnt,
                                        group_number: ldlstmb_instr_common_info_i.group_number,
                                        remain: 3'd4});
                if (mbshift_instr_valid_i)
                    async_q.push_back('{opcode: OP_MBSHIFT,
                                        wg_cnt: mbshift_instr_common_info_i.wg_cnt,
                                        group_number: mbshift_instr_common_info_i.group_number,
                                        remain: 3'd4});
            end
            // ---- FC-DEP-ML: MBSHIFT -> LDLSTMB.4x256b association pattern ----
            // Mechanism (Design Spec 3.2.1): MBSHIFT and LDLSTMB.4x256b both
            // enter the 4x256b waiting FIFO. An MBSHIFT leaves it only after a
            // QPPU shift completion (shift_done_cnt>0), while LDLSTMB.4x256b
            // pops UNCONDITIONALLY and bumps 4x256b_cnt on the way out; only the
            // MB-WRITE stage is gated by that count. So the association is
            // "this 4x256b LDLSTMB is paired with an earlier MBSHIFT of the same
            // wg domain", and the pattern records how the stream reached it.
            //
            // SHAPE_4X256B is 3'h1 (gc_ppu_mma_ldlstmb_read_ctrl localparam),
            // NOT 0 - 0 is SHAPE_128X256B. Getting this backwards would swap
            // "is 4x256b" with "is not 4x256b".
            if (ev_mbshift_accept) begin
                ml_last_wg_q          <= mbshift_instr_common_info_i.wg_cnt;
                ml_last_was_mbshift_q <= 1'b1;
                ml_pair_run_q         <= 0;
            end
            if (ev_ldlstmb_accept) begin
                // latch the accept-cycle identity so the registered
                // ev_ldlstmb_accept pulse samples this instruction, not the next
                ldlstmb_accept_shape_q <= ldlstmb_instr_bundle_i.g_ldlstmb.shape;
                ldlstmb_accept_wgcnt_q <= ldlstmb_instr_common_info_i.wg_cnt;
                // same function the sampler uses, so the stored history and the
                // sampled value can never disagree
                ml_seq_cls_q <= mbshift_ldlstmb_class_now(
                    1'b1,
                    ldlstmb_instr_bundle_i.g_ldlstmb.shape,
                    ldlstmb_instr_common_info_i.wg_cnt,
                    (ml_pair_run_q == 0),
                    ml_last_was_mbshift_q,
                    ml_last_wg_q[0]);
                ml_last_was_mbshift_q <= 1'b0;
                if (ldlstmb_instr_bundle_i.g_ldlstmb.shape != 3'h1)
                    ml_pair_run_q <= 0;
                else if (ldlstmb_instr_common_info_i.wg_cnt != ml_last_wg_q[0])
                    ml_pair_run_q <= 0;
                else if (ml_last_was_mbshift_q && (ml_pair_run_q == 0))
                    ml_pair_run_q <= 1;
                else
                    ml_pair_run_q <= ml_pair_run_q + 1;
            end

            // Restart source counters on accept.
            if (ev_umma_accept) begin
                src_outst_a_q    <= 0;
                src_outst_b_q    <= 0;
                src_outst_meta_q <= 0;
                src_outst_sfa_q  <= 0;
                src_outst_sfb_q  <= 0;
                peer_req_base_q  <= peer_push_cnt;
            end
            // per-source outstanding accounting (req pulse up, done down)
            if (ev_a_req_mb || ev_a_req_ls) src_outst_a_q <= src_outst_a_q + 1;
            if (ev_src_rd_done_a)           src_outst_a_q <= src_outst_a_q - 1;
            if (ev_b_req)                   src_outst_b_q <= src_outst_b_q + 1;
            if (ev_meta_req)                src_outst_meta_q <= src_outst_meta_q + 1;
            if (ev_src_rd_done_meta)        src_outst_meta_q <= src_outst_meta_q - 1;
            if (ev_sfa_req)                 src_outst_sfa_q <= src_outst_sfa_q + 1;
            if (ev_src_rd_done_sfa)         src_outst_sfa_q <= src_outst_sfa_q - 1;
            if (ev_sfb_req)                 src_outst_sfb_q <= src_outst_sfb_q + 1;
            if (ev_src_rd_done_sfb)         src_outst_sfb_q <= src_outst_sfb_q - 1;

            // async accepts: wg domain from each opcode's own common info
            // (inst_common is the UMMA capture; mbshift/ldlstmb domains
            // come from their own bundles)
            if (ev_umma_accept) begin
                tmb_profile_q[inst_common.wg_cnt][0] <= 1'b1;
                tmb_async_cnt_q[inst_common.wg_cnt][0] <= tmb_async_cnt_q[inst_common.wg_cnt][0] + 1;
                tmb_umma_cnt_q[inst_common.wg_cnt]   <= tmb_umma_cnt_q[inst_common.wg_cnt] + 1;
            end
            if (ev_mbshift_accept) begin
                tmb_profile_q[mbshift_instr_common_info_i.wg_cnt][1] <= 1'b1;
                tmb_async_cnt_q[mbshift_instr_common_info_i.wg_cnt][1] <= tmb_async_cnt_q[mbshift_instr_common_info_i.wg_cnt][1] + 1;
            end
            if (ev_ldlstmb_accept) begin
                tmb_profile_q[ldlstmb_instr_common_info_i.wg_cnt][2] <= 1'b1;
                tmb_async_cnt_q[ldlstmb_instr_common_info_i.wg_cnt][2] <= tmb_async_cnt_q[ldlstmb_instr_common_info_i.wg_cnt][2] + 1;
            end
            // releases decrement per-type outstanding counts; the profile
            // bit clears only when the last tracked instr of that type in
            // the domain completed (tmb_async_cnt_q[domain][type] == 0),
            // and the completed type is recorded as most-recent
            // 1WG releases: keyed by depchk waiting-FIFO head opcode
            if (twf_1wg_umma_pop) begin
                tmb_last_q[0] <= 2'd0;
                tmb_async_cnt_q[0][0] <= tmb_async_cnt_q[0][0] - 1;
                if (tmb_async_cnt_q[0][0] == 1) tmb_profile_q[0][0] <= 1'b0;
            end
            if (twf_1wg_mbshift_pop) begin
                tmb_last_q[0] <= 2'd1;
                tmb_async_cnt_q[0][1] <= tmb_async_cnt_q[0][1] - 1;
                if (tmb_async_cnt_q[0][1] == 1) tmb_profile_q[0][1] <= 1'b0;
            end
            if (twf_1wg_ldlstmb_pop) begin
                tmb_last_q[0] <= 2'd2;
                tmb_async_cnt_q[0][2] <= tmb_async_cnt_q[0][2] - 1;
                if (tmb_async_cnt_q[0][2] == 1) tmb_profile_q[0][2] <= 1'b0;
            end
            // Barrier release for the 1WG domain. Every prior async instruction
            // of this domain has completed, so its tracking set is consumed.
            if (one_wg_tcmbar_arv_valid) begin
                tmb_profile_q[1'b0]    <= 3'b000;
                tmb_async_cnt_q[1'b0]  <= '{3{4'd0}};
                tmb_umma_cnt_q[1'b0]   <= 0;
            end
        end
    end

    // decode capture helpers: one per opcode, fed from the merged
    // dppu-typed bundles (same union member layouts on both paths).
    // NOTE: arg types must be the ppu_* members of
    // dppu_mma2ppu_mma_instr_info_t (436b union); the wider dppu_*
    // types (564b, 256b mask_data) would zero-extend the argument and
    // shift every field left by 128b.

    // Return an independent value for the entry snapshot; NBA occurs at the caller.
    function automatic inst_dec_t make_umma_instr_info(input ppu_umma_info_t info);
        inst_dec_t t;
        t = '0;
        t.a_ls_desc   = info.a_ls_desc;
        t.b_ls_desc   = info.b_ls_desc;
        t.aloc        = info.aloc;
        t.kind        = info.kind;
        t.a_type      = info.a_type;
        t.b_type      = info.b_type;
        t.d_type      = info.d_type;
        t.acc         = info.acc;
        t.dscale      = info.dscale;
        t.sp          = info.sp;
        t.sp_sel      = info.sp_sel;
        t.bs          = info.bs;
        t.bs_type     = info.bs_type;
        t.mask_en     = info.mask_en;
        t.ws          = info.ws;
        t.a_keep      = info.a_keep;
        t.a_reuse     = info.a_reuse;
        t.b_keep      = info.b_keep;
        t.b_reuse     = info.b_reuse;
        t.b_buf_sel   = info.b_buf_sel;
        t.int_clamp   = info.int_clamp;
        t.a_trans     = info.a_trans;
        t.b_trans     = info.b_trans;
        t.a_neg       = info.a_neg;
        t.b_neg       = info.b_neg;
        t.m_size      = info.m_size;
        t.n_size      = info.n_size;
        t.max_shift   = info.max_shift;
        t.sfb_id      = info.sfb_id;
        t.sfa_id      = info.sfa_id;
        t.meta_mb_addr= info.meta_mb_addr;
        t.sfa_mb_addr = info.sfa_mb_addr;
        t.sfb_mb_addr = info.sfb_mb_addr;
        t.d_mb_addr   = info.d_mb_addr;
        t.mask_data   = info.mask_data[127:0];
        return t;
    endfunction



    // dependency overlap classification: producer [ps,ps+pw) vs consumer
    // [cs,cs+cw); 0=exact 1=producer_contains_consumer 2=consumer_contains
    // _producer 3=partial edge overlap
    function automatic int unsigned classify_range_overlap(
        int unsigned ps, int unsigned pw, int unsigned cs, int unsigned cw);
        if (ps == cs && pw == cw)         return 0;
        if (ps <= cs && ps+pw >= cs+cw)   return 1;
        if (cs <= ps && cs+cw >= ps+pw)   return 2;
        return 3;
    endfunction

    // FC-DEP-UU-01: classify the overlap between ONE in-flight RTL wb-vector
    // entry and the candidate uop, mirroring gc_ppu_mma_uop_issue_check's
    // real compare (which is an OR of three conditions, NOT a plain range
    // test):
    //   col_disjoint : cand_high_col < ent_col
    //   col_disjoint : cand_col      > ent_high_col
    //   lane_disjoint: same is_half AND lane_id differs
    // i.e. RTL stalls only when BOTH the 8-col windows overlap AND the
    // lane/half domains are compatible. Returns -1 when RTL would NOT stall
    // on this entry (disjoint => not a target bin, never a classification).
    //   ent_*  : wb entry   {lane_id[4:0], column_id[15:0]} + is_half
    //   cand_* : candidate uop d_mb_address {lane_id[4:0], column_id[15:0]}
    //            + is_half
    // Window width is 8 columns for every UMMA D write (RTL uses +7).
    function automatic int unsigned classify_uop_writeback_entry_overlap(
        logic [31:0] ent_addr, logic ent_half,
        logic [31:0] cand_addr, logic cand_half);
        int unsigned ent_col, ent_hi, cand_col, cand_hi;
        logic [4:0]  ent_lane, cand_lane;
        bit          col_overlap, lane_disjoint;
        ent_col   = ent_addr[15:0];
        ent_hi    = ent_addr[15:0] + 16'd7;
        ent_lane  = ent_addr[20:16];
        cand_col  = cand_addr[15:0];
        cand_hi   = cand_addr[15:0] + 16'd7;
        cand_lane = cand_addr[20:16];
        // RTL: pass when either column side is disjoint
        col_overlap   = !((cand_hi < ent_col) || (cand_col > ent_hi));
        // RTL: pass when same is_half and lane differs
        lane_disjoint = (cand_half == ent_half) && (cand_lane != ent_lane);
        if (!col_overlap || lane_disjoint)
            return -1;            // RTL does not stall on this entry
        return classify_range_overlap(ent_col, 8, cand_col, 8);
    endfunction

    // last 8-column round index for the current instruction:
    // N columns split into 8-column rounds; max_shift extends the final
    // round window. Returns the index the N-dim counter stops at.
    function automatic int unsigned rd_last_round();
        int unsigned n_cols = (inst_dec.n_size + 1) << 3; // n_size is N/8-1
        return (n_cols + 7) / 8 - 1;
    endfunction

    // owner-instruction variant: same math over a looked-up shadow entry
    function automatic int unsigned rd_last_round_for_instr(ref inst_dec_t d);
        int unsigned n_cols = (d.n_size + 1) << 3;
        return (n_cols + 7) / 8 - 1;
    endfunction

    // Blocker classification from the RTL check verdicts of the granted uop.
    // Each verdict is a real combinational output of uop_issue_check, so the
    // failing one IS the blocker - no priority guess and no relying on monitor
    // outstanding counters. Priority follows the RTL AND term order in
    // uop_instr_local_check_pass: b-ack, sfb, wb, peer-remote, cmask.
    // The verdicts are passed in, because they must be the values latched on
    // the issue cycle (see uop_issue_*_q), not whatever is on the wires now.
    //   0 = nothing failed (uop went straight through)
    //   1 = B acknowledgement (local B data not ready)
    //   2 = remote-B / peer data not ready
    //   3 = SFB not ready
    //   4 = wb (matrix-D write-back conflict)
    //   5 = cmask not ready
    function automatic int unsigned uop_blocker_calc(
        input logic b_ack_pass,
        input logic peer_remote_pass,
        input logic sfb_pass,
        input logic wb_pass,
        input logic cmask_ready);
        if (!b_ack_pass)       return 1;
        if (!peer_remote_pass) return 2;
        if (!sfb_pass)         return 3;
        if (!wb_pass)          return 4;
        if (!cmask_ready)      return 5;
        return 0;
    endfunction

    // ==================================================================
    // 6. Event generation (all deduped in this block)
    // ==================================================================
    logic a_req_ls_d, b_req_d, mbshift_req_d, sfb_req_d, sfa_req_d, meta_req_d, a_req_mb_d;
    logic b_rel_d, b_clear_d, uop_done_d, ldlstmb_done_d, mbshift_done_d;
    logic peer_push_d, peer_pop_d, dep_gate_d, credit_blk_d;
    logic entry_alloc_d, entry_clear_d, uop_issue_d;

    // previous-cycle snapshots of the depchk dependency vectors: the gate
    // release event is a falling edge of any vector bit (entry allocated
    // -> cleared), so the prior value must be registered to compare against
    logic [2:0] one_wg_a_rd_d_vec_q, one_wg_d_wr_d_vec_q;
    logic [2:0] two_wg_a_rd_d_vec_q, two_wg_d_wr_d_vec_q;

    always @(posedge clk) begin
        if (!reset_) begin
            {ev_umma_accept, ev_ldlstmb_accept, ev_mbshift_accept, ev_tembar_accept,
             ev_a_req_mb, ev_a_req_ls, ev_b_req, ev_meta_req, ev_sfa_req, ev_sfb_req, ev_mbshift_req,
             ev_src_rd_done_a, ev_src_rd_done_meta, ev_src_rd_done_sfa, ev_src_rd_done_sfb,
             ev_b_alloc, ev_b_release, ev_b_clear_rel,
             ev_uop_issue, ev_uop_done, ev_uop_last,
             ev_ldlstmb_done, ev_mbshift_done,
             ev_credit_block,
             ev_peer_push, ev_peer_pop,
             ev_entry_alloc, ev_entry_clear} <= '0;
            {a_req_ls_d, b_req_d, mbshift_req_d, sfb_req_d, sfa_req_d, meta_req_d, a_req_mb_d,
             b_rel_d, b_clear_d, uop_done_d, ldlstmb_done_d, mbshift_done_d,
             peer_push_d, peer_pop_d, dep_gate_d, credit_blk_d,
             entry_alloc_d, entry_clear_d, uop_issue_d} <= '0;
            a_credit_cnt <= 0; ldlstmb_credit_cnt <= 0; total_credit_cnt <= 0;
            peer_push_cnt <= 0; peer_pop_cnt <= 0; peer_inflight_max <= 0;
        end else begin
            // defaults: single-cycle pulses
            {ev_umma_accept, ev_ldlstmb_accept, ev_mbshift_accept, ev_tembar_accept,
             ev_a_req_mb, ev_a_req_ls, ev_b_req, ev_meta_req, ev_sfa_req, ev_sfb_req, ev_mbshift_req,
             ev_src_rd_done_a, ev_src_rd_done_meta, ev_src_rd_done_sfa, ev_src_rd_done_sfb,
             ev_b_alloc, ev_b_release, ev_b_clear_rel,
             ev_uop_issue, ev_uop_done, ev_uop_last,
             ev_ldlstmb_done, ev_mbshift_done,
             ev_credit_block,
             ev_peer_push, ev_peer_pop,
             ev_entry_alloc, ev_entry_clear} <= '0;

            // ---- instruction accept (per-opcode pop pulses from
            // u_instr_issue_ctrl; already opcode-sorted, no gate needed) ----
            ev_umma_accept    <= umma_instr_valid_i;
            ev_ldlstmb_accept <= ldlstmb_instr_valid_i;
            ev_mbshift_accept <= mbshift_instr_valid_i;
            ev_tembar_accept  <= ppu_mma2cbctrl_tembar_req_valid;
            // RTL slot snapshots aligned with the one-cycle-delayed accept
            // events: the d0_* wires are combinational on the raw accept
            // cycle, so lock them here for the delayed sampling
            ldlstmb_slot_q_shape      <= ldlstmb_d0_shape;
            ldlstmb_slot_q_multicast <= ldlstmb_d0_multicast;
            ldlstmb_slot_q_decompress<= ldlstmb_d0_decompress;
            ldlstmb_slot_q_ls_desc   <= ldlstmb_d0_ls_desc;
            ldlstmb_slot_q_mb_addr   <= ldlstmb_d0_mb_addr;
            mbshift_slot_q_mb_addr   <= mbshift_d0_mb_addr;

            // ---- entry lifecycle ----
            ev_entry_alloc <= umma_instr_valid_i & ~entry_alloc_d;
            ev_entry_clear <= (entry_0_clear | entry_1_clear | entry_2_clear) & ~entry_clear_d;
            entry_alloc_d  <= umma_instr_valid_i;
            entry_clear_d  <= entry_0_clear | entry_1_clear | entry_2_clear;

            // ---- source read requests (handshake dedup) ----
            ev_a_req_ls  <= ppu2l1lstx_rd_a_ldlstmb_req_valid
                          & ~ppu2l1lstx_rd_a_ldlstmb_req_pkt.client;
            a_req_ls_d   <= ppu2l1lstx_rd_a_ldlstmb_req_valid
                          & ~ppu2l1lstx_rd_a_ldlstmb_req_pkt.client;

            ev_b_req     <= ppu2l1lstx_rd_b_req_valid;
            b_req_d      <= ppu2l1lstx_rd_b_req_valid;

            // per-QPPU requests: OR of 4 instances, pulse dedup by req cycle
            ev_a_req_mb    <= (ppu2qppu_0_req_umma_a_valid
                             | ppu2qppu_1_req_umma_a_valid
                             | ppu2qppu_2_req_umma_a_valid
                             | ppu2qppu_3_req_umma_a_valid) & ~a_req_mb_d;
            a_req_mb_d     <= (ppu2qppu_0_req_umma_a_valid
                             | ppu2qppu_1_req_umma_a_valid
                             | ppu2qppu_2_req_umma_a_valid
                             | ppu2qppu_3_req_umma_a_valid);

            ev_meta_req   <= (ppu2qppu_0_req_umma_meta_valid
                             | ppu2qppu_1_req_umma_meta_valid
                             | ppu2qppu_2_req_umma_meta_valid
                             | ppu2qppu_3_req_umma_meta_valid) & ~meta_req_d;
            meta_req_d    <= (ppu2qppu_0_req_umma_meta_valid
                             | ppu2qppu_1_req_umma_meta_valid
                             | ppu2qppu_2_req_umma_meta_valid
                             | ppu2qppu_3_req_umma_meta_valid);

            ev_sfa_req    <= (ppu2qppu_0_req_umma_sfa_valid
                             | ppu2qppu_1_req_umma_sfa_valid
                             | ppu2qppu_2_req_umma_sfa_valid
                             | ppu2qppu_3_req_umma_sfa_valid) & ~sfa_req_d;
            sfa_req_d     <= (ppu2qppu_0_req_umma_sfa_valid
                             | ppu2qppu_1_req_umma_sfa_valid
                             | ppu2qppu_2_req_umma_sfa_valid
                             | ppu2qppu_3_req_umma_sfa_valid);

            ev_sfb_req    <= (ppu2qppu_0_req_umma_sfb_valid
                             | ppu2qppu_1_req_umma_sfb_valid
                             | ppu2qppu_2_req_umma_sfb_valid
                             | ppu2qppu_3_req_umma_sfb_valid) & ~sfb_req_d;
            sfb_req_d     <= (ppu2qppu_0_req_umma_sfb_valid
                             | ppu2qppu_1_req_umma_sfb_valid
                             | ppu2qppu_2_req_umma_sfb_valid
                             | ppu2qppu_3_req_umma_sfb_valid);
            // Latch the request that raised ev_sfb_req, so the registered pulse
            // samples its own packet rather than the following request.
            if (ppu2qppu_0_req_umma_sfb_valid
                | ppu2qppu_1_req_umma_sfb_valid
                | ppu2qppu_2_req_umma_sfb_valid
                | ppu2qppu_3_req_umma_sfb_valid) begin
                sfb_req_set_id_q   <= ppu2qppu_0_req_umma_sfb_pkt.set_id;
                sfb_req_entry_id_q <= ppu2qppu_0_req_umma_sfb_pkt.entry_id;
                sfb_req_vector_q   <= umma_sfb_buffer_vector_rtl;
            end

            ev_mbshift_req<= (ppu2qppu_0_req_umma_mbshift_valid
                             | ppu2qppu_1_req_umma_mbshift_valid
                             | ppu2qppu_2_req_umma_mbshift_valid
                             | ppu2qppu_3_req_umma_mbshift_valid) & ~mbshift_req_d;
            mbshift_req_d <= (ppu2qppu_0_req_umma_mbshift_valid
                             | ppu2qppu_1_req_umma_mbshift_valid
                             | ppu2qppu_2_req_umma_mbshift_valid
                             | ppu2qppu_3_req_umma_mbshift_valid);

            // ---- source read done (per QPPU OR, dedup per pulse) ----
            ev_src_rd_done_a    <= (qppu2ppu_0_req_umma_a_rd_done
                                  | qppu2ppu_1_req_umma_a_rd_done
                                  | qppu2ppu_2_req_umma_a_rd_done
                                  | qppu2ppu_3_req_umma_a_rd_done);
            ev_src_rd_done_meta <= (qppu2ppu_0_req_umma_meta_rd_done
                                  | qppu2ppu_1_req_umma_meta_rd_done
                                  | qppu2ppu_2_req_umma_meta_rd_done
                                  | qppu2ppu_3_req_umma_meta_rd_done);
            ev_src_rd_done_sfa  <= (qppu2ppu_0_req_umma_sfa_rd_done
                                  | qppu2ppu_1_req_umma_sfa_rd_done
                                  | qppu2ppu_2_req_umma_sfa_rd_done
                                  | qppu2ppu_3_req_umma_sfa_rd_done);
            ev_src_rd_done_sfb  <= (qppu2ppu_0_req_umma_sfb_rd_done
                                  | qppu2ppu_1_req_umma_sfb_rd_done
                                  | qppu2ppu_2_req_umma_sfb_rd_done
                                  | qppu2ppu_3_req_umma_sfb_rd_done);

            // ---- B buffer alloc / release (wr push + refCnt dbg dec/clear) ----
            ev_b_alloc   <= b_wr_push;
            // b_wr_addr describes the push that raised ev_b_alloc, so latch it
            // on that cycle; the pulse samples one cycle later.
            if (b_wr_push) b_wr_addr_q <= b_wr_addr;
            // ---- sub-buffer wrap, detected on the RTL's per-lane paddr ----
            // Each beat's lane paddrs are the RTL's own b_buffer_paddr()
            // outputs (wrap already applied inside). A lane paddr lower than
            // the PREVIOUS lane's paddr means the sub-buffer end was crossed
            // between them: the ring restarted. The state-qualified flags
            // (d1_b_rd_is_*_flag in the RTL) gate each chain, so the
            // reuse-hit DONE phantom beat (all flags low) is never sampled.
            if (b_d1_is_normal === 1'b1) begin
                // lanes that are lower than their predecessor wrapped
                logic [7:0] n_dec;
                n_dec = '0;
                for (int i = 1; i < 8; i++)
                    n_dec[i] = (b_d1_paddr_normal_q[i] < b_d1_paddr_normal_q[i-1]);
                if (n_dec[1])                       b_wrap_normal_q = B_WRAP_FULL;
                else if (|n_dec[7:2])               b_wrap_normal_q = B_WRAP_PARTIAL;
                else                                b_wrap_normal_q = B_WRAP_NONE;
                b_wrap_normal_valid_q = 1'b1;
            end else begin
                b_wrap_normal_valid_q <= 1'b0;
            end
            if ((b_d1_is_bshift_own === 1'b1) || (b_d1_is_bshift_in_normal === 1'b1)) begin
                logic [7:0] s_dec;
                s_dec = '0;
                for (int i = 1; i < 8; i++)
                    s_dec[i] = (b_d1_paddr_shift_q[i] < b_d1_paddr_shift_q[i-1]);
                if (s_dec[1])                       b_wrap_shift_q = B_WRAP_FULL;
                else if (|s_dec[7:2])               b_wrap_shift_q = B_WRAP_PARTIAL;
                else                                b_wrap_shift_q = B_WRAP_NONE;
                b_wrap_shift_valid_q = 1'b1;
            end else begin
                b_wrap_shift_valid_q <= 1'b0;
            end
            // Sample the wrap verdicts on the beat itself (blocking assigns
            // above make the CURRENT beat's verdict visible to sample()).
            if ((b_wrap_normal_valid_q === 1'b1) || (b_wrap_shift_valid_q === 1'b1))
                u_cg_b_subbuf_wrap.sample();
            // owner-entry registers aligned with the one-cycle-delayed
            // event pulses: lock the request pkt entry ids on the raw
            // request cycle so the delayed sampling reads a stable id
            b_req_entry_id_q  <= ppu2l1lstx_rd_b_req_pkt.entry_id;
            a_req_mb_entry_id_q <= ppu2qppu_0_req_umma_a_pkt.entry_id;
            a_req_ls_entry_id_q <= ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id;
            sfb_req_entry_id_q  <= ppu2qppu_0_req_umma_sfb_pkt.entry_id;
            ev_b_release <= (ref_cnt_dbg_q0_dec_valid
                           | ref_cnt_dbg_q1_dec_valid
                           | ref_cnt_dbg_q2_dec_valid
                           | ref_cnt_dbg_q3_dec_valid) & ~b_rel_d;
            b_rel_d      <= ref_cnt_dbg_q0_dec_valid
                          | ref_cnt_dbg_q1_dec_valid
                          | ref_cnt_dbg_q2_dec_valid
                          | ref_cnt_dbg_q3_dec_valid;
            ev_b_clear_rel <= (ref_cnt_dbg_q0_clear_valid
                             | ref_cnt_dbg_q1_clear_valid
                             | ref_cnt_dbg_q2_clear_valid
                             | ref_cnt_dbg_q3_clear_valid) & ~b_clear_d;
            b_clear_d    <= ref_cnt_dbg_q0_clear_valid
                          | ref_cnt_dbg_q1_clear_valid
                          | ref_cnt_dbg_q2_clear_valid
                          | ref_cnt_dbg_q3_clear_valid;

            // ---- uop issue / done ----
            ev_uop_issue <= ppu2qppu_0_req_uop_valid
                          & ~ppu2qppu_0_req_uop_pkt.is_dummy;
            // Latch what describes THIS uop on the raw issue cycle, so the
            // registered ev_uop_issue pulse below still sees its own uop.
            if (ppu2qppu_0_req_uop_valid & ~ppu2qppu_0_req_uop_pkt.is_dummy) begin
                uop_issue_entry_id_q         <= ppu2qppu_0_req_uop_entry_id;
                uop_issue_b_ack_pass_q       <= uop_instr_local_b_ack_check_pass;
                uop_issue_wb_pass_q          <= uop_instr_local_wb_check_pass;
                uop_issue_sfb_pass_q         <= uop_instr_local_sfb_check_pass;
                uop_issue_cmask_ready_q      <= uop_instr_local_cmask_ready;
                uop_issue_peer_remote_pass_q <= uop_instr_local_peer_remote_check_pass;
                uop_issue_dmode_q            <= umma_instr_local_d_mode;
                uop_issue_remote_b_pass_q    <= uop_instr_remote_b_check_pass;
                uop_issue_ack_size_q         <= umma_instr_remote_b_ack_check_size;
                uop_issue_remote_b_cnt_q     <= remote_b_buffer_data_cnt;
                uop_issue_remote_uop_id_q    <= uop_stall_uop_id_remote;
            end
            ev_uop_done  <= (qppu2ppu_0_umma_uop_done
                           | qppu2ppu_1_umma_uop_done
                           | qppu2ppu_2_umma_uop_done
                           | qppu2ppu_3_umma_uop_done) & ~uop_done_d;
            uop_done_d   <= qppu2ppu_0_umma_uop_done
                          | qppu2ppu_1_umma_uop_done
                          | qppu2ppu_2_umma_uop_done
                          | qppu2ppu_3_umma_uop_done;
            ev_uop_last  <= qppu2ppu_0_umma_uop_is_last
                          | qppu2ppu_1_umma_uop_is_last
                          | qppu2ppu_2_umma_uop_is_last
                          | qppu2ppu_3_umma_uop_is_last;

            // ---- group-level done ----
            ev_ldlstmb_done <= (qppu2ppu_0_ldlstmb_done
                              | qppu2ppu_1_ldlstmb_done
                              | qppu2ppu_2_ldlstmb_done
                              | qppu2ppu_3_ldlstmb_done) & ~ldlstmb_done_d;
            ldlstmb_done_d  <= qppu2ppu_0_ldlstmb_done
                             | qppu2ppu_1_ldlstmb_done
                             | qppu2ppu_2_ldlstmb_done
                             | qppu2ppu_3_ldlstmb_done;
            ev_mbshift_done <= (qppu2ppu_0_mbshift_done
                              | qppu2ppu_1_mbshift_done
                              | qppu2ppu_2_mbshift_done
                              | qppu2ppu_3_mbshift_done) & ~mbshift_done_d;
            mbshift_done_d  <= qppu2ppu_0_mbshift_done
                             | qppu2ppu_1_mbshift_done
                             | qppu2ppu_2_mbshift_done
                             | qppu2ppu_3_mbshift_done;

            // ---- dependency gate release (vector entry cleared / group pop / chkdep taken) ----
            // A vector entry's falling edge (1->0) is the gate RELEASE:
            // the previous expression compared a vector to itself
            // ((|v) & ~(|v) == 0) and never fired. Compare against the
            // registered previous cycle value instead: any 1->0 bit of any
            // of the four depchk vectors means an inflight UMMA entry was
            // released (A-read-done / D-write-done), plus the explicit
            // ldlstmb waiting-FIFO group pop and per-QPPU chkdep taken.
            ev_dep_gate <= ((one_wg_a_rd_d_vec_q & ~one_wg_a_rd_d_vec) != 3'b000)
                        | ((one_wg_d_wr_d_vec_q & ~one_wg_d_wr_d_vec) != 3'b000)
                        | ((two_wg_a_rd_d_vec_q & ~two_wg_a_rd_d_vec) != 3'b000)
                        | ((two_wg_d_wr_d_vec_q & ~two_wg_d_wr_d_vec) != 3'b000)
                        | (|one_wg_ldlstmb_pop_bits)
                        | (|two_wg_ldlstmb_pop_bits)
                        | ((ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_taken
                          | ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_taken));
            dep_gate_d <= ev_dep_gate;

            // FC-DEP-UM hazard stall is judged combinationally (um_stall_now_*,
            // declared with the covergroup observables) so that the hazard type,
            // blocking entry and overlap profile are all taken from the SAME
            // cycle as the chk_pass verdict they describe.
            one_wg_a_rd_d_vec_q <= one_wg_a_rd_d_vec;
            one_wg_d_wr_d_vec_q <= one_wg_d_wr_d_vec;
            two_wg_a_rd_d_vec_q <= two_wg_a_rd_d_vec;
            two_wg_d_wr_d_vec_q <= two_wg_d_wr_d_vec;

            // ---- instruction-level D overlap + dmode pair ----
            // Computed at umma_instr_valid (decode-accept) time from the entry
            // shadow table, which already holds each accepted instruction's
            // opcode / d_mb_addr / n_size / dmode / wg_cnt and is invalidated
            // by entry_clear. Consumer is the instruction being accepted this
            // cycle; producers are all resident UMMA entries whose uops are not
            // all done yet. Everything is read on the same edge.
            //
            // Two same-cycle hazards are excluded explicitly:
            //  * entry_id_nxt: the entry being ALLOCATED to this consumer, so
            //    its current contents are about to be overwritten and can never
            //    be this consumer's producer;
            //  * entry_N_clear: the producer was released this cycle, i.e. its
            //    uops are all done - not a dependency.
            if (umma_instr_valid_i) begin
                begin : uu_instr_lvl
                    int          e_i, overlap_class, best_overlap_class, best_overlap_entry;
                    int unsigned pc_addr, pc_w, cc_addr, cc_w;
                    logic [2:0]  cdmode_i;
                    logic        entry_is_live, cons_acc;
                    logic [2:0]  predecessor_dependency_bitmap;
                    cc_addr  = umma_instr_bundle_i.g_umma.d_mb_addr[15:0];
                    cc_w     = (int'(umma_instr_bundle_i.g_umma.n_size) + 1) << 3;
                    cdmode_i = dmode_rtl;
                    // acc gates matrix-D entirely: a consumer with acc=0 does
                    // not read D at all, so no producer can be a RAW source for
                    // it and the whole pair is skipped. Producer acc needs no
                    // separate test on this path.
                    cons_acc = umma_instr_bundle_i.g_umma.acc;
                    best_overlap_class   = -1;
                    best_overlap_entry = -1;
                    predecessor_dependency_bitmap  = 3'b000;
                    // Walk the accept-order queue and compare THIS instruction
                    // against every still-live predecessor, newest first, so
                    // predecessor_dependency_bitmap[i] is the dependency verdict against the
                    // predecessor i positions back:
                    //   predecessor_dependency_bitmap[0] = 1 -> depends on the immediately previous
                    //   predecessor_dependency_bitmap[1] = 1 -> depends on the one before that
                    //   predecessor_dependency_bitmap[2] = 1 -> depends on the oldest resident one
                    // The queue was already updated above (entry_clear removals
                    // plus this consumer's own push at the tail), so the
                    // consumer is umma_accept_order_queue[$] and its predecessors are the
                    // preceding elements in reverse order.
                    for (int q_i = umma_accept_order_queue.size() - 2; q_i >= 0; q_i--) begin
                        int unsigned back;
                        back = (umma_accept_order_queue.size() - 2) - q_i;
                        if (back > 2) break;
                        e_i = umma_accept_order_queue[q_i];
                        // the entry may have been reallocated to another
                        // instruction already, or be releasing this cycle
                        entry_is_live = umma_entry_cov[e_i].valid &&
                                 (umma_entry_cov[e_i].common.opcode == OP_UMMA) &&
                                 !((e_i == 0 && entry_0_clear) ||
                                   (e_i == 1 && entry_1_clear) ||
                                   (e_i == 2 && entry_2_clear));
                        if (!entry_is_live) continue;
                        pc_addr = umma_entry_cov[e_i].instr_info.d_mb_addr[15:0];
                        pc_w    = (int'(umma_entry_cov[e_i].instr_info.n_size) + 1) << 3;
                        // real intersection only; classify_range_overlap always
                        // returns a class, it does not report "no overlap"
                        if ((pc_addr <= (cc_addr + cc_w)) &&
                            (cc_addr <= (pc_addr + pc_w))) begin
                            overlap_class = classify_range_overlap(pc_addr, pc_w, cc_addr, cc_w);
                            predecessor_dependency_bitmap[back] = 1'b1;
                            // keep the nearest (largest back index path) and
                            // strongest profile as the reported pair
                            if ((best_overlap_class < 0) || (overlap_class < best_overlap_class)) begin
                                best_overlap_class   = overlap_class;
                                best_overlap_entry = e_i;
                            end
                        end
                    end
                    // Blocking on purpose: the covergroup is sampled in this
                    // same time step, so a non-blocking update would be seen
                    // as the previous value.
                    umma_to_umma_instruction_overlap_class = best_overlap_class;
                    blocking_instruction_entry_id    = best_overlap_entry;
                    consumer_accumulate_enable      = cons_acc;
                    // ---- the compared PAIR's attributes, assigned here so all
                    // of them describe the SAME (producer, consumer) pair on the
                    // SAME cycle: producer = the resident UMMA entry that
                    // overlapped, consumer = the instruction accepted now. ----
                    if (best_overlap_class >= 0) begin
                        producer_wgcnt = umma_entry_cov[best_overlap_entry].common.wg_cnt;
                        consumer_wgcnt = umma_instr_common_info_i.wg_cnt;
                        producer_dmode     = umma_entry_cov[best_overlap_entry].dmode;
                        consumer_dmode     = cdmode_i;
                    end
                    // FC-DEP-UU-04/07 instruction distance, directly from the
                    // predecessor bitmap:
                    //   3'b001        -> only the immediately previous one
                    //   3'b010        -> only the one before that
                    //   anything else -> other combinations (see the bins)
                    instruction_distance_latched = predecessor_dependency_bitmap;
                    // acc=0 on the consumer means it does not touch D, so the
                    // pair is not a matrix-D RAW and nothing is sampled. That
                    // is the only acc test needed: the producer side is moot.
                    if ((best_overlap_class >= 0) && cons_acc) begin
                        u_cg_dep_umma_to_umma_instr.sample();
                    end
                end
                // ---- FC-DEP-AX: async (LDLSTMB/MBSHIFT) -> UMMA dependency ----
                // Checked on the UMMA accept edge: at this instant the incoming
                // UMMA is the consumer, and the oldest unfinished async
                // instruction in the queue is the producer it must wait for.
                // The dependency only exists when the two share wg_cnt AND
                // shader group (depchk keeps separate queues per wg_cnt and per
                // class), so both are compared here instead of assuming them.
                begin : async_dependency_observation
                    int qi;
                    qi = -1;
                    // oldest inflight async whose wg_cnt and group match this
                    // UMMA, i.e. the one that would actually block it
                    for (int k = 0; k < async_q.size(); k++) begin
                        if ((async_q[k].wg_cnt == umma_instr_common_info_i.wg_cnt) &&
                            (async_q[k].group_number == umma_instr_common_info_i.group_number)) begin
                            qi = k;
                            break;
                        end
                    end
                    if (qi >= 0) begin
                        async_to_umma_producer_type = (async_q[qi].opcode == OP_MBSHIFT) ? 1 : 0;
                        async_to_umma_wgcnt   = async_q[qi].wg_cnt;
                        consumer_sparse_enable    = inst_dec.sp;
                        consumer_block_scaling_enable    = (inst_dec.bs != 2'd0);
                        consumer_reuse_profile = {inst_dec.a_reuse, inst_dec.b_reuse};
                        dependency_gate_active = 1'b1;
                        u_cg_dep_async_to_umma.sample();
                    end
                end
            end



            // ---- credit block (mirror formulas) ----
            // A side: transposed unit needs 2 credits (threshold 26/30), else 27/31;
            // LDLSTMB side: 27/31. Fire once per blocked-pending period while a
            // client has a queued request whose credit check would fail.
            credit_blk_d <= ((ppu2l1lstx_rd_a_ldlstmb_req_valid
                             & ~ppu2l1lstx_rd_a_ldlstmb_req_pkt.client
                             & ((a_credit_cnt >= 27) | (total_credit_cnt >= 31)))
                           | (ppu2l1lstx_rd_a_ldlstmb_req_valid
                             & ppu2l1lstx_rd_a_ldlstmb_req_pkt.client
                             & ((ldlstmb_credit_cnt >= 27) | (total_credit_cnt >= 31))));
            ev_credit_block <= credit_blk_d;

            // credit mirror update: +1 per granted LS req (by client), -1 per CB return
            if (ppu2l1lstx_rd_a_ldlstmb_req_valid) begin
                total_credit_cnt <= total_credit_cnt + 1;
                if (ppu2l1lstx_rd_a_ldlstmb_req_pkt.client)
                    ldlstmb_credit_cnt <= ldlstmb_credit_cnt + 1;
                else
                    a_credit_cnt <= a_credit_cnt + 1;
            end
            if (cbdata2ppu_a_data_buffer_credit_dec) begin
                if (a_credit_cnt > 0) a_credit_cnt <= a_credit_cnt - 1;
                if (total_credit_cnt > 0) total_credit_cnt <= total_credit_cnt - 1;
            end
            if (cbdata2ppu_ldlstmb_data_buffer_credit_dec) begin
                if (ldlstmb_credit_cnt > 0) ldlstmb_credit_cnt <= ldlstmb_credit_cnt - 1;
                if (total_credit_cnt > 0) total_credit_cnt <= total_credit_cnt - 1;
            end

            // ---- tembar arv ----

            // ---- peer remote B push/pop ----
            ev_peer_push <= ppu2peer_remote_b_data_valid & ~peer_push_d;
            peer_push_d  <= ppu2peer_remote_b_data_valid;
            ev_peer_pop  <= peer2ppu_remote_b_data_taken & ~peer_pop_d;
            peer_pop_d   <= peer2ppu_remote_b_data_taken;
            if (ppu2peer_remote_b_data_valid) peer_push_cnt <= peer_push_cnt + 1;
            if (peer2ppu_remote_b_data_taken) begin
                peer_pop_cnt <= peer_pop_cnt + 1;
                if (peer_push_cnt - peer_pop_cnt + 1 > peer_inflight_max)
                    peer_inflight_max <= peer_push_cnt - peer_pop_cnt + 1;
            end
        end
    end


    // ==================================================================
    // 7. Covergroup instances + event-call-site sampling dispatch
    // ==================================================================




// #############################################################################
// # Section 2.1: covergroups - instruction decode (cov_decode)
// #############################################################################

covergroup cg_ldlstmb_decode;
    option.per_instance = 1;

    // destination MB address lane: generator emits lane 0 / 16
    cp_mb_addr_lane : coverpoint ldlstmb_slot_q_mb_addr[31:16] {
        bins lane_0  = {16'h0000};
        bins lane_16 = {16'h0010};
    }
    // destination MB address column: head / middle / last legal
    cp_mb_addr_column : coverpoint ldlstmb_slot_q_mb_addr[15:0] {
        bins col_min = {16'd0};
        bins col_mid = {[16'd1:16'd510]};
        bins col_max = {16'd511};
    }
    // data movement shape encoding (ISA Table 8.1)
    cp_shape : coverpoint ldlstmb_slot_q_shape {
        bins shape_128x256b = {3'd0};
        bins shape_4x256b   = {3'd1};
        bins shape_128x128b = {3'd2};
        bins shape_64x128b  = {3'd3};
        bins shape_32x128b  = {3'd4};
        ignore_bins reserved = {[3'd5:3'd7]};
    }
    // multicast profile
    cp_multicast : coverpoint ldlstmb_slot_q_multicast {
        bins mc_none      = {2'd0};
        bins mc_2x2_02_13 = {2'd1};
        bins mc_2x2_01_23 = {2'd2};
        bins mc_1x4       = {2'd3};
    }
    // decompress mode; 3 is reserved (decode-only bin)
    cp_decompress : coverpoint ldlstmb_slot_q_decompress {
        bins none      = {2'd0};
        bins six_to_8  = {2'd1};
        bins four_to_8 = {2'd2};
        bins reserved3 = {2'd3};
    }
    // merged ls_desc subfields: start / LBO / SBO boundary values + swizzle
    cp_ls_desc_start : coverpoint ldlstmb_slot_q_ls_desc[13:0] {
        bins start_min = {14'h0000};
        bins start_mid = {[14'h0001:14'h3FFE]};
        bins start_max = {14'h3FFF};
    }
    cp_ls_desc_lbo : coverpoint ldlstmb_slot_q_ls_desc[29:16] {
        bins lbo_min = {14'h0000};
        bins lbo_mid = {[14'h0001:14'h3FFE]};
        bins lbo_max = {14'h3FFF};
    }
    cp_ls_desc_sbo : coverpoint ldlstmb_slot_q_ls_desc[45:32] {
        bins sbo_min = {14'h0000};
        bins sbo_mid = {[14'h0001:14'h3FFE]};
        bins sbo_max = {14'h3FFF};
    }
    cp_ls_desc_swizzle : coverpoint ldlstmb_slot_q_ls_desc[63:61] {
        bins swz_none     = {3'd0};
        bins swz_128B_32B = {3'd1};
        bins swz_128B     = {3'd2};
        bins swz_64B      = {3'd3};
        bins swz_32B      = {3'd4};
        ignore_bins reserved = {[3'd5:3'd7]};
    }
    // legal shape x multicast pairs only (ISA 8.1 legality)
    cx_shape_multicast : cross cp_shape, cp_multicast {
        ignore_bins illegal_pairs =
            (binsof(cp_shape.shape_128x256b) && binsof(cp_multicast.mc_2x2_02_13)) ||
            (binsof(cp_shape.shape_128x256b) && binsof(cp_multicast.mc_2x2_01_23)) ||
            (binsof(cp_shape.shape_128x256b) && binsof(cp_multicast.mc_1x4)) ||
            (binsof(cp_shape.shape_4x256b)   && binsof(cp_multicast.mc_2x2_02_13)) ||
            (binsof(cp_shape.shape_4x256b)   && binsof(cp_multicast.mc_2x2_01_23)) ||
            (binsof(cp_shape.shape_4x256b)   && binsof(cp_multicast.mc_1x4)) ||
            (binsof(cp_shape.shape_128x128b) && binsof(cp_multicast.mc_2x2_02_13)) ||
            (binsof(cp_shape.shape_128x128b) && binsof(cp_multicast.mc_2x2_01_23)) ||
            (binsof(cp_shape.shape_128x128b) && binsof(cp_multicast.mc_1x4)) ||
            (binsof(cp_shape.shape_64x128b)  && binsof(cp_multicast.mc_1x4)) ||
            (binsof(cp_shape.shape_32x128b)  && binsof(cp_multicast.mc_2x2_02_13)) ||
            (binsof(cp_shape.shape_32x128b)  && binsof(cp_multicast.mc_2x2_01_23));
    }
endgroup : cg_ldlstmb_decode

covergroup cg_mbshift_decode;
    option.per_instance = 1;

    // source lane selects the QPPU partition (lane/32)
    cp_mb_addr_lane : coverpoint mbshift_slot_q_mb_addr[31:16] {
        bins lane_0  = {16'd0};
        bins lane_32 = {16'd32};
        bins lane_64 = {16'd64};
        bins lane_96 = {16'd96};
    }
    // 8-column window start; 504 is the max legal start
    cp_mb_addr_column : coverpoint mbshift_slot_q_mb_addr[15:0] {
        bins col_min = {16'd0};
        bins col_low_mid = {[16'd1:16'd255]};
        bins col_mid = {[16'd1:16'd503]};
        bins col_high_mid = {[16'd257:16'd503]};
        bins col_max_legal = {16'd504};
        ignore_bins out_of_range = {[16'd505:16'hFFFF]};
    }
endgroup : cg_mbshift_decode

covergroup cg_tembar_decode;
    option.per_instance = 1;

    // local BWG id inside the buddy work group
    cp_local_bwg_id : coverpoint inst_dec.tmb_bwg_id {
        bins bwg_min = {9'd0};
        bins bwg_mid = {[16'd0:16'd511]};
        bins bwg_max = {9'd511};
    }
    // mBarrier address payload
    cp_mbar_addr : coverpoint inst_dec.tmb_mbar_addr {
        bins addr_min = {18'h00000};
        bins addr_mid = {[18'h00001:18'h3FFFE]};
        bins addr_max = {18'h3FFFF};
    }
    // 16b WG mask for multicast
    cp_wg_mask : coverpoint inst_dec.tmb_wg_mask {
        bins mask_none = {16'h0000};
        bins mask_one  = {16'h0001};
        bins mask_mid  = {16'h00FF};
        bins mask_all  = {16'hFFFF};
    }
    cp_multicast : coverpoint inst_dec.tmb_multicast {
        bins multicast_off = {1'b0};
        bins multicast_on  = {1'b1};
    }
endgroup : cg_tembar_decode

covergroup cg_umma_field_decode;
    option.per_instance = 1;

    // A source location: local memory or MMA buffer
    cp_aloc : coverpoint inst_dec.aloc {
        bins amem = {1'b0};
        bins amb  = {1'b1};
    }
    // kind fixes the idesc layout and legal type sets
    cp_kind : coverpoint inst_dec.kind {
        bins f16      = {3'd0};
        bins tf32     = {3'd1};
        bins i8       = {3'd2};
        bins f8f6f4   = {3'd3};
        bins mxf8f6f4 = {3'd4};
        bins mxf4     = {3'd5};
        ignore_bins reserved = {[3'd6:3'd7]};
    }
    // per-kind legal A data types: packed {kind, a_type} (kind*8 + a_type)
    cp_a_type : coverpoint {inst_dec.kind, inst_dec.a_type} {
        bins f16_F16   = {6'd0};   // kind 0, F16
        bins f16_BF16  = {6'd1};   // kind 0, BF16
        bins tf32      = {6'd10};  // kind 1, TF32
        bins i8_U8     = {6'd16};  // kind 2, U8
        bins i8_S8     = {6'd17};  // kind 2, S8
        bins f8_E4M3   = {6'd24};  // kind 3
        bins f8_E5M2   = {6'd25};
        bins f8_E2M3   = {6'd27};
        bins f8_E3M2   = {6'd28};
        bins f8_E2M1   = {6'd29};
        bins mxf_E4M3  = {6'd32};  // kind 4
        bins mxf_E5M2  = {6'd33};
        bins mxf_E2M3  = {6'd35};
        bins mxf_E3M2  = {6'd36};
        bins mxf_E2M1  = {6'd37};
        bins mxf4_E2M1 = {6'd41};  // kind 5
        ignore_bins a_type_illegal = {[6'd2:6'd9], [6'd11:6'd15], [6'd18:6'd23],
                                      6'd26, [6'd30:6'd31], 6'd34,
                                      [6'd38:6'd40], [6'd42:6'd63]};
    }
    // per-kind legal B data types (same table as A)
    cp_b_type : coverpoint {inst_dec.kind, inst_dec.b_type} {
        bins f16_F16   = {6'd0};
        bins f16_BF16  = {6'd1};
        bins tf32      = {6'd10};
        bins i8_U8     = {6'd16};
        bins i8_S8     = {6'd17};
        bins f8_E4M3   = {6'd24};
        bins f8_E5M2   = {6'd25};
        bins f8_E2M3   = {6'd27};
        bins f8_E3M2   = {6'd28};
        bins f8_E2M1   = {6'd29};
        bins mxf_E4M3  = {6'd32};
        bins mxf_E5M2  = {6'd33};
        bins mxf_E2M3  = {6'd35};
        bins mxf_E3M2  = {6'd36};
        bins mxf_E2M1  = {6'd37};
        bins mxf4_E2M1 = {6'd41};
        ignore_bins b_type_illegal = {[6'd2:6'd9], [6'd11:6'd15], [6'd18:6'd23],
                                      6'd26, [6'd30:6'd31], 6'd34,
                                      [6'd38:6'd40], [6'd42:6'd63]};
    }
    // per-kind legal D data types: packed {kind, d_type} (kind*4 + d_type)
    cp_d_type : coverpoint {inst_dec.kind, inst_dec.d_type} {
        bins f16_FP16  = {5'd0};   // kind 0, FP16
        bins f16_FP32  = {5'd1};
        bins tf32_FP32 = {5'd5};   // kind 1
        bins i8_S32    = {5'd10};  // kind 2
        bins f8_FP32   = {5'd13};  // kind 3
        bins mxf_FP32  = {5'd17};  // kind 4
        bins mxf4_FP32 = {5'd21};  // kind 5
        ignore_bins d_type_illegal = {[5'd2:5'd4], [5'd6:5'd9], [5'd11:5'd12],
                                      [5'd14:5'd16], [5'd18:5'd20], [5'd22:5'd31]};
    }
    // accumulator input control (srcP0 predicate)
    cp_acc : coverpoint inst_dec.acc {
        bins acc_off = {1'b0};
        bins acc_on  = {1'b1};
    }
    // D scaling exponent, raw values 0..15
    cp_dscale : coverpoint inst_dec.dscale {
        bins dscale_vals[16] = {[4'd0:4'd15]};
    }
    cp_sp : coverpoint inst_dec.sp {
        bins dense  = {1'b0};
        bins sparse = {1'b1};
    }
    // meta-matrix column selector; 2/3 reserved for most kinds
    cp_sp_sel : coverpoint inst_dec.sp_sel {
        bins sel_0 = {2'd0};
        bins sel_1 = {2'd1};
        bins sel_2 = {2'd2};
        bins sel_3 = {2'd3};
    }
    // block scale mode
    cp_bs : coverpoint inst_dec.bs {
        bins no_bs  = {2'd0};
        bins bs_1x  = {2'd1};
        bins bs_2x  = {2'd2};
        bins bs_4x  = {2'd3};
    }
    // scale factor data type (mxf4 both, mxf8f6f4 fixed UE8M0)
    cp_bs_type : coverpoint inst_dec.bs_type {
        bins ue4m3 = {1'b0};
        bins ue8m0 = {1'b1};
    }
    cp_mask_en : coverpoint inst_dec.mask_en {
        bins mask_off = {1'b0};
        bins mask_on  = {1'b1};
    }
    cp_ws : coverpoint inst_dec.ws {
        bins ws_0 = {1'b0};
        bins ws_1 = {1'b1};
    }
    cp_a_keep : coverpoint inst_dec.a_keep {
        bins a_keep_0 = {1'b0};
        bins a_keep_1 = {1'b1};
    }
    cp_a_reuse : coverpoint inst_dec.a_reuse {
        bins a_reuse_0 = {1'b0};
        bins a_reuse_1 = {1'b1};
    }
    cp_b_keep : coverpoint inst_dec.b_keep {
        bins b_keep_0 = {1'b0};
        bins b_keep_1 = {1'b1};
    }
    cp_b_reuse : coverpoint inst_dec.b_reuse {
        bins b_reuse_0 = {1'b0};
        bins b_reuse_1 = {1'b1};
    }
    // ws=1 sub-buffer selection
    cp_b_buf_sel : coverpoint inst_dec.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cp_int_clamp : coverpoint inst_dec.int_clamp {
        bins wrap  = {1'b0};
        bins clamp = {1'b1};
    }
    cp_a_trans : coverpoint inst_dec.a_trans {
        bins k_major  = {1'b0};
        bins mn_major = {1'b1};
    }
    cp_b_trans : coverpoint inst_dec.b_trans {
        bins k_major = {1'b0};
        bins n_major = {1'b1};
    }
    cp_a_neg : coverpoint inst_dec.a_neg {
        bins no_neg = {1'b0};
        bins neg    = {1'b1};
    }
    cp_b_neg : coverpoint inst_dec.b_neg {
        bins no_neg = {1'b0};
        bins neg    = {1'b1};
    }
    // M size raw: packed {is_mx, m_size} (is_mx*16 + m_size)
    cp_m_size : coverpoint {(inst_dec.kind inside {3'd4, 3'd5}), inst_dec.m_size} {
        bins m_nonmx_1 = {5'd1};   // M=32
        bins m_nonmx_2 = {5'd2};   // M=64
        bins m_nonmx_4 = {5'd4};   // M=128
        bins m_nonmx_8 = {5'd8};   // M=256
        bins m_mx_1    = {5'd17};  // MX M=128
        bins m_mx_2    = {5'd18};  // MX M=256
        ignore_bins m_nonmx_illegal = {5'd3, 5'd5, 5'd6, 5'd7};
        ignore_bins m_mx_illegal    = {5'd16, 5'd19};
    }
    // N size raw = N>>3 (N=8..256)
    cp_n_size : coverpoint inst_dec.n_size {
        bins n_min = {6'd1};
        bins n_pow2[5] = {6'd2, 6'd4, 6'd8, 6'd16, 6'd32};
        bins n_other[26] = {[6'd3:6'd31]};
        ignore_bins n_below_8 = {6'd0};
    }
    // extra B columns beyond N (ws=1)
    cp_max_shift : coverpoint inst_dec.max_shift {
        bins ms_0  = {2'd0};
        bins ms_8  = {2'd1};
        bins ms_16 = {2'd2};
        bins ms_32 = {2'd3};
    }
    // SFB byte-lane selector (MX kinds)
    cp_sfb_id : coverpoint inst_dec.sfb_id {
        bins sfb_0 = {2'd0};
        bins sfb_1 = {2'd1};
        bins sfb_2 = {2'd2};
        bins sfb_3 = {2'd3};
    }
    // SFA byte selector (MX kinds)
    cp_sfa_id : coverpoint inst_dec.sfa_id {
        bins sfa_0 = {2'd0};
        bins sfa_1 = {2'd1};
        bins sfa_2 = {2'd2};
        bins sfa_3 = {2'd3};
    }
    // merged A ls_desc subfields
    cp_a_ls_start : coverpoint inst_dec.a_ls_desc[13:0] {
        bins start_min = {14'h0000};
        bins start_mid = {[14'h0001:14'h3FFE]};
        bins start_max = {14'h3FFF};
    }
    cp_a_ls_lbo : coverpoint inst_dec.a_ls_desc[29:16] {
        bins lbo_min = {14'h0000};
        bins lbo_mid = {[14'h0001:14'h3FFE]};
        bins lbo_max = {14'h3FFF};
    }
    cp_a_ls_sbo : coverpoint inst_dec.a_ls_desc[45:32] {
        bins sbo_min = {14'h0000};
        bins sbo_mid = {[14'h0001:14'h3FFE]};
        bins sbo_max = {14'h3FFF};
    }
    cp_a_ls_swizzle : coverpoint inst_dec.a_ls_desc[63:61] {
        bins swz_none     = {3'd0};
        bins swz_128B_32B = {3'd1};
        bins swz_128B     = {3'd2};
        bins swz_64B      = {3'd3};
        bins swz_32B      = {3'd4};
        ignore_bins reserved = {[3'd5:3'd7]};
    }
    // merged B ls_desc subfields
    cp_b_ls_start : coverpoint inst_dec.b_ls_desc[13:0] {
        bins start_min = {14'h0000};
        bins start_mid = {[14'h0001:14'h3FFE]};
        bins start_max = {14'h3FFF};
    }
    cp_b_ls_lbo : coverpoint inst_dec.b_ls_desc[29:16] {
        bins lbo_min = {14'h0000};
        bins lbo_mid = {[14'h0001:14'h3FFE]};
        bins lbo_max = {14'h3FFF};
    }
    cp_b_ls_sbo : coverpoint inst_dec.b_ls_desc[45:32] {
        bins sbo_min = {14'h0000};
        bins sbo_mid = {[14'h0001:14'h3FFE]};
        bins sbo_max = {14'h3FFF};
    }
    cp_b_ls_swizzle : coverpoint inst_dec.b_ls_desc[63:61] {
        bins swz_none     = {3'd0};
        bins swz_128B_32B = {3'd1};
        bins swz_128B     = {3'd2};
        bins swz_64B      = {3'd3};
        bins swz_32B      = {3'd4};
        ignore_bins reserved = {[3'd5:3'd7]};
    }
endgroup : cg_umma_field_decode

// merged MB-address operand covergroup (meta / sfa / sfb / d).
// The monitor cycles operand_selection 0..3 per instruction (meta sp=1,
// sfa/sfb bs!=0, d always) and supplies the matching lane/col fields.
covergroup cg_umma_operand_mb_addr;
    option.per_instance = 1;

    cp_operand : coverpoint operand_selection {
        bins meta = {0};
        bins sfa  = {1};
        bins sfb  = {2};
        bins d    = {3};
    }
    // lane field encoding: 0 = lane 0, 1 = lane 16 (confirmed)
    cp_lane : coverpoint operand_lane {
        bins lane_0  = {16'd0};
        bins lane_16 = {16'd1};
    }
    cp_column : coverpoint operand_col {
        bins col_min = {16'd0};
        bins col_mid = {[16'd1:16'd510]};
        bins col_max = {16'd511};
    }
    // lane_16 only for H-mode-consistent operands (A/D/meta share it)
    cx_operand_addr : cross cp_operand, cp_lane, cp_column {
        ignore_bins meta_lane16 = binsof(cp_operand.meta) && binsof(cp_lane.lane_16);
        ignore_bins sfa_lane16  = binsof(cp_operand.sfa)  && binsof(cp_lane.lane_16);
        ignore_bins sfb_lane16  = binsof(cp_operand.sfb)  && binsof(cp_lane.lane_16);
    }
endgroup : cg_umma_operand_mb_addr

// ISA G_UMMA mask operand decode: ws=0 lmask, ws=1 cmask-desc.
// This group covers instruction inputs, not generated masks or writeback.
covergroup cg_umma_mask_raw;
    option.per_instance = 1;

    // WS=0: local PPU lane bitmap, bit 1 suppresses the corresponding lane.
    cp_mask_all_zero : coverpoint (inst_dec.mask_data == '0)
                       iff (inst_dec.mask_en && !inst_dec.ws) {
        bins all_zero = {1'b1};
    }
    cp_mask_all_one : coverpoint (inst_dec.mask_data == '1)
                      iff (inst_dec.mask_en && !inst_dec.ws) {
        bins all_one = {1'b1};
    }
    cp_mask_representative : coverpoint ((inst_dec.mask_data != '0) && (inst_dec.mask_data != '1))
                             iff (inst_dec.mask_en && !inst_dec.ws) {
        bins representative = {1'b1};
    }

    // WS=1: descriptor is mask_data[63:0]. Reserved bits are not coverage goals.
    cp_cmask_non_zero : coverpoint inst_dec.mask_data[39]
                        iff (inst_dec.mask_en && inst_dec.ws) {
        bins short_circuit_zero = {1'b0};
        bins generate_mask      = {1'b1};
    }
    cp_cmask_masked_atom_size : coverpoint inst_dec.mask_data[47:40]
                               iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39]) {
        bins min_1   = {8'd0};
        bins mid     = {[8'd1:8'd254]};
        bins max_256 = {8'd255};
    }
    cp_cmask_nonmasked_atom_size : coverpoint inst_dec.mask_data[55:48]
                                  iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39]) {
        bins min_1   = {8'd0};
        bins mid     = {[8'd1:8'd254]};
        bins max_256 = {8'd255};
    }
    // Shift is independent of non_zero_mask; its legal maximum also
    // depends on M and idesc.maxShift (not a legality check here).
    cp_cmask_column_shift : coverpoint inst_dec.mask_data[61:56]
                            iff (inst_dec.mask_en && inst_dec.ws) {
        bins zero = {6'd0};
        bins low  = {[6'd1:6'd8]};
        bins mid  = {[6'd9:6'd16]};
        bins high = {[6'd17:6'd32]};
    }

    // M=128 uses submask 0; M=64 uses 0..1; M=32 uses 0..3.
    // Offset bins cover the raw encoding, before effective-offset clamping.
    cp_cmask_start_offset0 : coverpoint inst_dec.mask_data[7:0]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] &&
             (inst_dec.m_size inside {4'd1, 4'd2, 4'd4})) {
        bins zero = {8'd0};
        bins nonzero = {[8'd1:8'd255]};
    }
    cp_cmask_start_offset1 : coverpoint inst_dec.mask_data[15:8]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] &&
             (inst_dec.m_size inside {4'd1, 4'd2})) {
        bins zero = {8'd0};
        bins nonzero = {[8'd1:8'd255]};
    }
    cp_cmask_start_offset2 : coverpoint inst_dec.mask_data[23:16]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] && inst_dec.m_size == 4'd1) {
        bins zero = {8'd0};
        bins nonzero = {[8'd1:8'd255]};
    }
    cp_cmask_start_offset3 : coverpoint inst_dec.mask_data[31:24]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] && inst_dec.m_size == 4'd1) {
        bins zero = {8'd0};
        bins nonzero = {[8'd1:8'd255]};
    }
    cp_cmask_start_atom0 : coverpoint inst_dec.mask_data[32]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] &&
             (inst_dec.m_size inside {4'd1, 4'd2, 4'd4})) {
        bins nonmasked = {1'b0};
        bins masked    = {1'b1};
    }
    cp_cmask_start_atom1 : coverpoint inst_dec.mask_data[33]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] &&
             (inst_dec.m_size inside {4'd1, 4'd2})) {
        bins nonmasked = {1'b0};
        bins masked    = {1'b1};
    }
    cp_cmask_start_atom2 : coverpoint inst_dec.mask_data[34]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] && inst_dec.m_size == 4'd1) {
        bins nonmasked = {1'b0};
        bins masked    = {1'b1};
    }
    cp_cmask_start_atom3 : coverpoint inst_dec.mask_data[35]
        iff (inst_dec.mask_en && inst_dec.ws && inst_dec.mask_data[39] && inst_dec.m_size == 4'd1) {
        bins nonmasked = {1'b0};
        bins masked    = {1'b1};
    }
endgroup : cg_umma_mask_raw

// cmask calculation machinery (ws=1 & mask_en=1). The monitor computes the
// reference cmask from the descriptor via the cmask_gen formulas and
// supplies the derived classification variables.
covergroup cg_umma_cmask_calc;
    option.per_instance = 1;

    // WS=1 cmask modes per the coverage plan (S4X1H is WS=0 only).
    cp_cmask_dmode : coverpoint dmode_e iff (inst_dec.ws & inst_dec.mask_en) {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1f = {DMODE_S4X1F};
        // BLOCKED_RULE: ISA Table 9-4 forbids ws=1 with wgcnt=2; the three
        // 2WG d-mode bins stay for state-space closure but are unreachable
        // in legal stimulus (kept per plan; do not force illegal configs)
        ignore_bins d2x2f = {DMODE_D2X2F};
        ignore_bins d4x1h = {DMODE_D4X1H};
        ignore_bins d4x1f = {DMODE_D4X1F};
    }
    // active sub-mask identity (M=128 -> {0}; M=64 -> {0,1}; M=32 -> {0..3})
    cp_submask_id : coverpoint cmask_sub_id iff (inst_dec.ws & inst_dec.mask_en) {
        bins sub_0 = {2'd0};
        bins sub_1 = {2'd1};
        bins sub_2 = {2'd2};
        bins sub_3 = {2'd3};
    }
    // non-zero-mask short circuit bit desc[39]
    cp_non_mask : coverpoint cmask_non_mask iff (inst_dec.ws & inst_dec.mask_en) {
        bins short_circuit_zero = {1'b0};
        bins calculated_one     = {1'b1};
    }
    // Both descriptor paths for each legal WS=1 dmode (3 x 2 bins).
    cx_cmask_dmode_path : cross cp_cmask_dmode, cp_non_mask;

    // per-sub-mask start atom (first period atom type)
    cp_initial_state : coverpoint cmask_start_atom iff (inst_dec.ws & inst_dec.mask_en) {
        bins initial_nonmasked = {1'b0};
        bins initial_masked    = {1'b1};
    }
    // masked atom run length raw (minus-one; semantic = raw+1)
    cp_masked_atom_size : coverpoint cmask_masked_sz iff (inst_dec.ws & inst_dec.mask_en) {
        bins size_min_1   = {8'd0};
        bins size_mid_128 = {8'd127};
        bins size_max_256 = {8'd255};
    }
    // non-masked atom run length raw
    cp_nonmasked_atom_size : coverpoint cmask_nonmasked_sz iff (inst_dec.ws & inst_dec.mask_en) {
        bins size_min_1   = {8'd0};
        bins size_mid_128 = {8'd127};
        bins size_max_256 = {8'd255};
    }
    // per-sub-mask start offset (columns skipped before first full period)
    cp_start_offset : coverpoint cmask_start_off iff (inst_dec.ws & inst_dec.mask_en) {
        bins offset_min = {8'd0};
        bins offset_mid = {8'd1};
        bins offset_max_legal = {8'd63};
    }
    // calculated-result envelope class over the legal N columns
    cp_result_class : coverpoint cmask_result_class iff (inst_dec.ws & inst_dec.mask_en) {
        bins calculated_all_zero = {0};
        bins calculated_all_one  = {1};
        bins mixed_single_transition = {2};
        bins mixed_multiple_transitions = {3};
    }
endgroup : cg_umma_cmask_calc

// #############################################################################
// # Section 2.2: covergroup - d-mode mapping (cov_mode_mapping)
// #############################################################################

covergroup cg_umma_mode_mapping;
    option.per_instance = 1;

    // decoded datapath mode (RTL ground truth mirrored by monitor)
    cp_dmode : coverpoint dmode_e {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    // raw decode-input tuple for the legality cross
    cp_wg_cnt : coverpoint inst_common.wg_cnt {
        bins wg_1 = {1'b0};
        bins wg_2 = {1'b1};
    }
    cp_kind_family : coverpoint (inst_dec.kind inside {3'd4, 3'd5}) {
        bins non_mx = {1'b0};
        bins mx     = {1'b1};
    }
    cp_m_size : coverpoint inst_dec.m_size {
        bins m_1 = {4'd1};
        bins m_2 = {4'd2};
        bins m_4 = {4'd4};
        bins m_8 = {4'd8};
    }
    cp_ws : coverpoint inst_dec.ws {
        bins ws_0 = {1'b0};
        bins ws_1 = {1'b1};
    }
    cp_sp : coverpoint inst_dec.sp {
        bins dense  = {1'b0};
        bins sparse = {1'b1};
    }
    // the 66 legal {wg, m, ws, sp} -> dmode_e combinations; everything
    // else (2wg+ws1, m raw illegal, MX ws1...) is illegal
    cx_dmode_legal : cross cp_wg_cnt, cp_kind_family, cp_m_size, cp_ws, cp_sp, cp_dmode {
        // 2wg + ws=1 is ISA-illegal in every family
        ignore_bins wg2_ws1 = binsof(cp_wg_cnt.wg_2) && binsof(cp_ws.ws_1);
        // MX kinds are ws=0 only
        ignore_bins mx_ws1 = binsof(cp_kind_family.mx) && binsof(cp_ws.ws_1);
        // MX only supports m raw 1/2 (M=128/256)
        ignore_bins mx_m4 = binsof(cp_kind_family.mx) && binsof(cp_m_size.m_4);
        ignore_bins mx_m8 = binsof(cp_kind_family.mx) && binsof(cp_m_size.m_8);
    }
endgroup : cg_umma_mode_mapping

// #############################################################################
// # Section 2.3: covergroups - source read (cov_source_read)
// #############################################################################

// A-side observation record supplied by the monitor per A request event
covergroup cg_umma_a_read with function sample(
    input umma_entry_cov_t owner,
    input logic is_ls,
    input logic [3:0] qppu_mask,
    input logic req_is_half,
    input logic [31:0] mb_address,
    input logic [13:0] ls_address,
    input logic [2:0] swizzle_mode,
    input logic trans_index
);
    option.per_instance = 1;

    // LS request owner dmode, sampled on the same valid cycle.
    dmode_cp : coverpoint owner.dmode iff (is_ls) {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    // QPPU participation per dmode_e: 1x4 -> all four (1111), 2x2 -> halves
    // (0101/1010), 4x1 -> single (0001..1000)
    cp_a_qppu_mask : coverpoint qppu_mask iff (is_ls) {
        bins mask_0001 = {4'b0001};
        bins mask_0010 = {4'b0010};
        bins mask_0100 = {4'b0100};
        bins mask_1000 = {4'b1000};
        bins mask_0101 = {4'b0101};
        bins mask_1010 = {4'b1010};
        bins mask_1111 = {4'b1111};
    }
    cx_dmode_qppu_mask : cross dmode_cp, cp_a_qppu_mask {
        // 2x2 modes use only the half masks; 4x1 only single; 1x4 only 1111
        ignore_bins s1x4f_other = binsof(dmode_cp.s1x4f) && !binsof(cp_a_qppu_mask.mask_1111);
        ignore_bins s2x2f_other = binsof(dmode_cp.s2x2f) && !binsof(cp_a_qppu_mask.mask_0101) && !binsof(cp_a_qppu_mask.mask_1010);
        ignore_bins s4x1h_other = binsof(dmode_cp.s4x1h) && !binsof(cp_a_qppu_mask.mask_0001) && !binsof(cp_a_qppu_mask.mask_0010) && !binsof(cp_a_qppu_mask.mask_0100) && !binsof(cp_a_qppu_mask.mask_1000);
        ignore_bins s4x1f_other = binsof(dmode_cp.s4x1f) && !binsof(cp_a_qppu_mask.mask_0001) && !binsof(cp_a_qppu_mask.mask_0010) && !binsof(cp_a_qppu_mask.mask_0100) && !binsof(cp_a_qppu_mask.mask_1000);
        ignore_bins d2x2f_other = binsof(dmode_cp.d2x2f) && !binsof(cp_a_qppu_mask.mask_0101) && !binsof(cp_a_qppu_mask.mask_1010);
        ignore_bins d4x1h_other = binsof(dmode_cp.d4x1h) && !binsof(cp_a_qppu_mask.mask_0001) && !binsof(cp_a_qppu_mask.mask_0010) && !binsof(cp_a_qppu_mask.mask_0100) && !binsof(cp_a_qppu_mask.mask_1000);
        ignore_bins d4x1f_other = binsof(dmode_cp.d4x1f) && !binsof(cp_a_qppu_mask.mask_0001) && !binsof(cp_a_qppu_mask.mask_0010) && !binsof(cp_a_qppu_mask.mask_0100) && !binsof(cp_a_qppu_mask.mask_1000);
    }
    // R55: explicit source path bin (LS vs MB; call sites gate by owner aloc)
    cp_a_source_path : coverpoint is_ls {
        bins ls_path = {1'b1};
        bins mb_path = {1'b0};
    }
    // half-utilization flag (H d-modes only)
    cp_a_is_half : coverpoint req_is_half {
        bins full = {1'b0};
        bins half = {1'b1};
    }
    // aloc=.amb passthrough: observed request column classes
    cp_a_mb_col_id : coverpoint mb_address[15:0] iff (!is_ls) {
        bins col_min = {16'd0};
        bins col_mid = {[16'd1:16'd510]};
        bins col_max = {16'd511};
    }

    // lane field encoding: 0 = lane 0, 1 = lane 16 (confirmed)
    cp_a_mb_lane_id : coverpoint mb_address[31:16] iff (!is_ls) {
        bins lane_0  = {16'd0};
        bins lane_16 = {16'd1};
    }

    cp_a_mb_addr: cross cp_a_mb_col_id, cp_a_mb_lane_id;

    
    // A LS request address: legal min, random middle range, legal max
    cp_a_ls_req_addr : coverpoint ls_address iff (is_ls) {
        bins addr_min = {14'h0000};
        bins addr_mid = {[14'h0001:14'h3FFE]};
        bins addr_max = {14'h3FFF};
    }
    // A data type x transpose, using the request owner's instruction fields
    cp_a_data_type : coverpoint {owner.instr_info.kind, owner.instr_info.a_type} iff (is_ls) {
        bins f16_F16   = {6'd0};
        bins f16_BF16  = {6'd1};
        bins tf32      = {6'd10};
        bins i8_U8     = {6'd16};
        bins i8_S8     = {6'd17};
        bins f8_E4M3   = {6'd24};
        bins f8_E5M2   = {6'd25};
        bins f8_E2M3   = {6'd27};
        bins f8_E3M2   = {6'd28};
        bins f8_E2M1   = {6'd29};
        bins mxf_E4M3  = {6'd32};
        bins mxf_E5M2  = {6'd33};
        bins mxf_E2M3  = {6'd35};
        bins mxf_E3M2  = {6'd36};
        bins mxf_E2M1  = {6'd37};
        bins mxf4_E2M1 = {6'd41};
    }
    cp_a_trans : coverpoint owner.instr_info.a_trans iff (is_ls) {
        bins k_major  = {1'b0};
        bins mn_major = {1'b1};
    }
    cx_a_type_trans : cross cp_a_data_type, cp_a_trans;
    // Actual LS request trans_index is one bit (0/1 only, confirmed)
    cp_a_transpose_index : coverpoint trans_index iff (is_ls) {
        bins idx_0 = {1'b0};
        bins idx_1 = {1'b1};
    }
    // swizzle mode forwarded on every A LS request (monitor captures req field)
    cp_a_swizzle_mode : coverpoint swizzle_mode iff (is_ls) {
        bins swz_none     = {3'd0};
        bins swz_128B_32B = {3'd1};
        bins swz_128B     = {3'd2};
        bins swz_64B      = {3'd3};
        bins swz_32B      = {3'd4};
        ignore_bins reserved = {[3'd5:3'd7]};
    }
endgroup : cg_umma_a_read

// B instruction data type x transpose, sampled with the request owner's
// instruction info on each valid B LS request.
covergroup cg_umma_b_type_trans with function sample(inst_dec_t instr_info);
    option.per_instance = 1;

    cp_b_data_type : coverpoint {instr_info.kind, instr_info.b_type} {
        bins f16_F16   = {6'd0};
        bins f16_BF16  = {6'd1};
        bins tf32      = {6'd10};
        bins i8_U8     = {6'd16};
        bins i8_S8     = {6'd17};
        bins f8_E4M3   = {6'd24};
        bins f8_E5M2   = {6'd25};
        bins f8_E2M3   = {6'd27};
        bins f8_E3M2   = {6'd28};
        bins f8_E2M1   = {6'd29};
        bins mxf_E4M3  = {6'd32};
        bins mxf_E5M2  = {6'd33};
        bins mxf_E2M3  = {6'd35};
        bins mxf_E3M2  = {6'd36};
        bins mxf_E2M1  = {6'd37};
        bins mxf4_E2M1 = {6'd41};
    }
    cp_b_trans : coverpoint instr_info.b_trans {
        bins k_major = {1'b0};
        bins n_major = {1'b1};
    }
    cx_b_type_trans : cross cp_b_data_type, cp_b_trans;
endgroup : cg_umma_b_type_trans

// Raw swizzle encoding from the B request owner's instruction descriptor.
covergroup cg_umma_b_swizzle with function sample(logic [2:0] swizzle_mode);
    option.per_instance = 1;

    cp_b_swizzle_mode : coverpoint swizzle_mode {
        bins swz_none     = {3'd0};
        bins swz_128B_32B = {3'd1};
        bins swz_128B     = {3'd2};
        bins swz_64B      = {3'd4};
        bins swz_32B      = {3'd6};
        ignore_bins reserved = {3'd3, 3'd5, 3'd7};
    }
endgroup : cg_umma_b_swizzle

// Cross the owner instruction's kind/type with the actual B request field.
covergroup cg_umma_b_decompress with function sample(inst_dec_t instr_info,
                                                     logic [1:0] decompress);
    option.per_instance = 1;

    cp_b_data_type : coverpoint {instr_info.kind, instr_info.b_type} {
        bins f16_F16   = {6'd0};
        bins f16_BF16  = {6'd1};
        bins tf32      = {6'd10};
        bins i8_U8     = {6'd16};
        bins i8_S8     = {6'd17};
        bins f8_E4M3   = {6'd24};
        bins f8_E5M2   = {6'd25};
        bins f8_E2M3   = {6'd27};
        bins f8_E3M2   = {6'd28};
        bins f8_E2M1   = {6'd29};
        bins mxf_E4M3  = {6'd32};
        bins mxf_E5M2  = {6'd33};
        bins mxf_E2M3  = {6'd35};
        bins mxf_E3M2  = {6'd36};
        bins mxf_E2M1  = {6'd37};
        bins mxf4_E2M1 = {6'd41};
    }
    cp_b_decompress : coverpoint decompress {
        bins none      = {2'd0};
        bins six_to_8  = {2'd1};
        bins four_to_8 = {2'd2};
        ignore_bins reserved = {2'd3};
    }
    cx_b_type_decompress : cross cp_b_data_type, cp_b_decompress {
        // Legal mapping follows c_umma_b_decompress / checker decode.
        ignore_bins none_only_mismatch =
            binsof(cp_b_data_type) intersect {6'd0, 6'd1, 6'd10, 6'd16, 6'd17,
                                             6'd24, 6'd25, 6'd32, 6'd33, 6'd41} &&
            !binsof(cp_b_decompress.none);
        ignore_bins six_to_8_mismatch =
            binsof(cp_b_data_type) intersect {6'd27, 6'd28, 6'd35, 6'd36} &&
            !binsof(cp_b_decompress.six_to_8);
        ignore_bins four_to_8_mismatch =
            binsof(cp_b_data_type) intersect {6'd29, 6'd37} &&
            !binsof(cp_b_decompress.four_to_8);
    }
endgroup : cg_umma_b_decompress

// Instruction maxShift x columnShift; sample RTL instruction fields directly.
covergroup cg_umma_b_shift;
    option.per_instance = 1;

    cp_max_shift : coverpoint umma_instr_bundle_i.g_umma.max_shift {
        bins ms_0  = {2'd0};
        bins ms_8  = {2'd1};
        bins ms_16 = {2'd2};
        bins ms_32 = {2'd3};
    }
    cp_column_shift : coverpoint umma_instr_bundle_i.g_umma.mask_data[61:56] {
        bins shift[33] = {[6'd0:6'd32]};
    }
    cx_max_column_shift : cross cp_max_shift, cp_column_shift {
        ignore_bins ms0_out_of_range = binsof(cp_max_shift.ms_0) &&
            binsof(cp_column_shift) intersect {[6'd1:6'd32]};
        ignore_bins ms8_out_of_range = binsof(cp_max_shift.ms_8) &&
            binsof(cp_column_shift) intersect {[6'd9:6'd32]};
        ignore_bins ms16_out_of_range = binsof(cp_max_shift.ms_16) &&
            binsof(cp_column_shift) intersect {[6'd17:6'd32]};
    }
endgroup : cg_umma_b_shift

// B-side: LS request address classes, type x transpose request unit,
// swizzle, decompress mapping, maxShift x columnShift window, quadrant,
// consumed column progression
// B request write quadrant: sample each active path with its owner's dmode.
covergroup cg_umma_b_quadrant;
    option.per_instance = 1;
    dmode_cp : coverpoint umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].dmode {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    cp_normal_quadrant : coverpoint ppu2l1lstx_rd_b_req_normal_wr_quadrant_id
        iff (ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) {
        bins q0 = {2'd0};
        bins q1 = {2'd1};
        bins q2 = {2'd2};
        bins q3 = {2'd3};
    }
    cp_shift_quadrant : coverpoint ppu2l1lstx_rd_b_req_shift_wr_quadrant_id
        iff (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) {
        bins q0 = {2'd0};
        bins q1 = {2'd1};
        bins q2 = {2'd2};
        bins q3 = {2'd3};
    }
    cx_dmode_normal_quadrant : cross dmode_cp, cp_normal_quadrant
        iff (ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) {
        ignore_bins two_by_two_unused =
            (binsof(dmode_cp.s2x2f) || binsof(dmode_cp.d2x2f)) &&
            binsof(cp_normal_quadrant) intersect {2'd2, 2'd3};
        ignore_bins four_by_one_unused =
            (binsof(dmode_cp.s4x1h) || binsof(dmode_cp.s4x1f) ||
             binsof(dmode_cp.d4x1h) || binsof(dmode_cp.d4x1f)) &&
            binsof(cp_normal_quadrant) intersect {2'd1, 2'd2, 2'd3};
    }
    cx_dmode_shift_quadrant : cross dmode_cp, cp_shift_quadrant
        iff (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) {
        ignore_bins two_by_two_unused =
            (binsof(dmode_cp.s2x2f) || binsof(dmode_cp.d2x2f)) &&
            binsof(cp_shift_quadrant) intersect {2'd2, 2'd3};
        ignore_bins four_by_one_unused =
            (binsof(dmode_cp.s4x1h) || binsof(dmode_cp.s4x1f) ||
             binsof(dmode_cp.d4x1h) || binsof(dmode_cp.d4x1f)) &&
            binsof(cp_shift_quadrant) intersect {2'd1, 2'd2, 2'd3};
    }
endgroup : cg_umma_b_quadrant

covergroup cg_umma_b_read;
    option.per_instance = 1;

    // B LS request address classes
    cp_b_ls_req_addr : coverpoint b_ls_descriptor_address {
        bins addr_low  = {[14'h0000:14'h0FFF]};
        bins addr_mid  = {[14'h1000:14'h1FFF]};
        bins addr_high = {[14'h2000:14'h3FFF]};
    }
    // B type family x transpose -> request unit {1,2,4,8} core matrices
    cp_b_type_family : coverpoint inst_dec.kind {
        bins f16  = {3'd0};
        bins tf32 = {3'd1};
        bins i8   = {3'd2};
        bins f8   = {3'd3};
        ignore_bins mx = {3'd4, 3'd5};
    }
    cp_b_trans : coverpoint inst_dec.b_trans {
        bins k_major = {1'b0};
        bins n_major = {1'b1};
    }
    // request unit lane count derived from {dtype, b_trans, sp} (uArch T4-5)
    cp_b_req_unit : coverpoint b_access_unit {
        bins unit_1 = {1};
        bins unit_2 = {2};
        bins unit_4 = {4};
        bins unit_8 = {8};
    }
    cx_b_type_trans_unit : cross cp_b_type_family, cp_b_trans, cp_b_req_unit;
endgroup : cg_umma_b_read

// B request data type crossed with the owning instruction's B configuration.
covergroup cg_umma_b_alloc_config;
    option.per_instance = 1;

    cp_b_data_type : coverpoint ppu2l1lstx_rd_b_req_pkt.data_type {
        bins raw_type[4] = {[2'd0:2'd3]};
    }
    cp_b_trans : coverpoint
        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].instr_info.b_trans {
        bins not_transposed = {1'b0};
        bins transposed     = {1'b1};
    }
    cp_sp : coverpoint
        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].instr_info.sp {
        bins dense  = {1'b0};
        bins sparse = {1'b1};
    }
    cx_b_type_trans_sp : cross cp_b_data_type, cp_b_trans, cp_sp;
endgroup : cg_umma_b_alloc_config

// First write per instruction and path. Sample before the NBA updates the
// corresponding start_valid bit, so the live address and first event align.
covergroup cg_umma_b_first_write;
    option.per_instance = 1;

    // First-write columns are even-only by construction: the normal column
    // index is {n_dim_round_start, k_dim_cnt[0]} (gc_ppu_mma_b_read_ctrl.sv)
    // and the shift column is {bshift_k_dim_last_cnt, k_dim_cnt[0]} plus the
    // always-even per-quadrant lane count, so bit0 can never be set. Only the
    // even bins exist; the full 128-column range is covered by
    // cg_umma_b_column, which samples every write address, not just the first.
    // The odd addresses are excluded explicitly so they no longer count as
    // uncovered holes in this group.
    cp_normal_start_addr : coverpoint ppu2l1lstx_rd_b_req_normal_wr_addr
        iff ((ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) &&
             (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].normal_start_valid === 1'b0)) {
        // Write addresses are 16B-lane aligned: only even column IDs occur.
        bins addr[64] = {[7'd0:7'd126]} with (item % 2 == 0);
        ignore_bins odd = {[7'd1:7'd127]} with (item % 2 == 1);
    }
    cp_shift_start_addr : coverpoint ppu2l1lstx_rd_b_req_shift_wr_addr
        iff ((ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) &&
             (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].shift_start_valid === 1'b0)) {
        bins addr[64] = {[7'd0:7'd126]} with (item % 2 == 0);
        ignore_bins odd = {[7'd1:7'd127]} with (item % 2 == 1);
    }
endgroup : cg_umma_b_first_write

// Raw B-buffer column IDs on the normal and shift write paths.
covergroup cg_umma_b_column;
    option.per_instance = 1;

    cp_normal_column_id : coverpoint ppu2l1lstx_rd_b_req_normal_wr_addr
        iff (ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) {
        bins column_id[128] = {[7'd0:7'd127]};
    }
    cp_shift_column_id : coverpoint ppu2l1lstx_rd_b_req_shift_wr_addr
        iff (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) {
        bins column_id[128] = {[7'd0:7'd127]};
    }
    cp_normal_quadrant_id : coverpoint ppu2l1lstx_rd_b_req_normal_wr_quadrant_id
        iff (ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) {
        bins quadrant_id[4] = {[2'd0:2'd3]};
    }
    cp_shift_quadrant_id : coverpoint ppu2l1lstx_rd_b_req_shift_wr_quadrant_id
        iff (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1) {
        bins quadrant_id[4] = {[2'd0:2'd3]};
    }
    cx_normal_quadrant_column : cross cp_normal_quadrant_id, cp_normal_column_id
        iff (ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1);
    cx_shift_quadrant_column : cross cp_shift_quadrant_id, cp_shift_column_id
        iff (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1);
endgroup : cg_umma_b_column

// #############################################################################
// # Section 2.4: covergroup - B resource management (cov_b_rsrc)
// #############################################################################

covergroup cg_umma_b_rsrc;
    option.per_instance = 1;

    dmode_cp : coverpoint dmode_e {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    // allocation request unit lane count from {dtype, b_trans, sp}
    cp_b_unit_lanes : coverpoint b_unit_lanes {
        bins unit_1 = {1};   // 16bit / 32bit / 8bit non-transposed
        bins unit_2 = {2};   // 32bit transposed
        bins unit_4 = {4};   // 8bit transposed dense
        bins unit_8 = {8};   // 8bit transposed sparse
    }
    // First normal/shift write addresses are covered in cg_umma_b_first_write;
    // all visited column IDs remain covered in cg_umma_b_column.
    // Sub-buffer ID is sampled with b_wr_push in cg_umma_b_subbuf.
    // Sub-buffer wrap moved to its own per-beat group cg_b_subbuf_wrap below.
    // dmode_e/sub-buffer switch restart (base returns to sub-buffer head)
    cp_b_ring_restart : coverpoint b_buffer_restart {
        bins continue_chain = {1'b0};   // same dmode_e+subbuf: base = last+1
        bins restart        = {1'b1};   // switch: restart at head
    }
    // restart closure across dmode_e transitions
    cx_dmode_restart : cross dmode_cp, cp_b_ring_restart;
    // dmode x sub-buffer will be restored with owner-aligned sampling.
endgroup : cg_umma_b_rsrc

// Per-beat sub-buffer wrap verdicts (sampled on d1_b_rd_req_valid beats).
covergroup cg_b_subbuf_wrap;
    option.per_instance = 1;
    cp_b_sub_buf_num : coverpoint b_sub_buf_num {
        bins single = {3'd1};   // one 128-line sub-buffer
        bins dual   = {3'd2};   // two 64-line sub-buffers
        bins quad   = {3'd4};   // four 32-line sub-buffers
    }
    cp_b_ring_wrap_normal : coverpoint b_wrap_normal_q iff (b_wrap_normal_valid_q === 1'b1) {
        bins no_wrap  = {B_WRAP_NONE};
        bins partial  = {B_WRAP_PARTIAL};
        bins full     = {B_WRAP_FULL};
    }
    cp_b_ring_wrap_shift : coverpoint b_wrap_shift_q iff (b_wrap_shift_valid_q === 1'b1) {
        bins no_wrap  = {B_WRAP_NONE};
        bins partial  = {B_WRAP_PARTIAL};
        bins full     = {B_WRAP_FULL};
    }
    cx_normal_wrap_by_subbuf : cross cp_b_sub_buf_num, cp_b_ring_wrap_normal;
    cx_shift_wrap_by_subbuf  : cross cp_b_sub_buf_num, cp_b_ring_wrap_shift;
endgroup : cg_b_subbuf_wrap

// Sample before b_instr_chain_len is updated by the current instruction.
covergroup cg_umma_b_instr_reuse_chain;
    option.per_instance = 1;
    cp_dmode : coverpoint b_d0_dmode {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        // B keep/reuse chains require ws=1; 2WG with ws=1 is illegal.
        ignore_bins d_modes = {DMODE_D2X2F, DMODE_D4X1H, DMODE_D4X1F};
    }
    // This is the instruction's logical b_buf_sel, not physical mapping.
    cp_b_buf_sel : coverpoint b_d0_instr_info.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cp_b_chain_len : coverpoint (b_instr_chain_len + 64'd1) {
        bins chain_2     = {64'd2};
        bins chain_3     = {64'd3};
        bins chain_4plus = {[64'd4:$]};
    }
    cx_dmode_buf_chain : cross cp_dmode, cp_b_buf_sel, cp_b_chain_len;
endgroup : cg_umma_b_instr_reuse_chain

// Successful consecutive B reuses, excluding the initial keep.
// On a matching reuse the previous instruction-chain length equals the
// current number of successful reuses because the chain starts with keep=1.
covergroup cg_b_reuse_hit_chain;
    option.per_instance = 1;
    // Current instruction's logical buffer ID; chain matching requires
    // this ID to remain unchanged between adjacent instructions.
    cp_b_buf_sel : coverpoint b_d0_instr_info.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cp_b_reuse_chain_len : coverpoint b_instr_chain_len {
        bins single_hit = {64'd1};
        bins short_2_3  = {[64'd2:64'd3]};
        bins long_4plus = {[64'd4:$]};
    }
    // 1WG only: a reuse hit requires B reuse, which requires ws=1 (DESIGN-B0819),
    // and ws=1 is 1WG-only in every d-mode (ISA-T019).
    cp_wg_cnt : coverpoint b_d0_common.wg_cnt {
        bins wg_1 = {1'b0};
        ignore_bins wg_2 = {1'b1};
    }
    cx_buf_reuse_chain : cross cp_b_buf_sel, cp_b_reuse_chain_len, cp_wg_cnt {
        ignore_bins wg2_other_buf = binsof(cp_wg_cnt.wg_2) &&
            (binsof(cp_b_buf_sel.b1) || binsof(cp_b_buf_sel.b2) ||
             binsof(cp_b_buf_sel.b3));
    }
endgroup : cg_b_reuse_hit_chain

// Instruction maxShift x consecutive successful B reuses. The existing
// chain includes the initial keep, so its previous value is the current
// number of reuses when this instruction extends the chain.
covergroup cg_b_maxshift_reuse;
    option.per_instance = 1;
    cp_max_shift : coverpoint b_d0_instr_info.max_shift {
        bins ms_0  = {2'd0};
        bins ms_8  = {2'd1};
        bins ms_16 = {2'd2};
        bins ms_32 = {2'd3};
    }
    cp_reuse_count : coverpoint (b_instr_chain_match ? b_instr_chain_len : 64'd0) {
        bins reuse_0 = {64'd0};
        bins reuse_1 = {64'd1};
        bins reuse_2plus = {[64'd2:$]};
    }
    cx_maxshift_reuse : cross cp_max_shift, cp_reuse_count;
endgroup : cg_b_maxshift_reuse

// Candidate physical sub-buffer selection; verify alignment with allocation push.
covergroup cg_umma_b_subbuf;
    option.per_instance = 1;
    cp_b_sub_buf : coverpoint b_p_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
endgroup : cg_umma_b_subbuf

// #############################################################################
// # Section 2.5: covergroups - keep / reuse (cov_keep_reuse)
// #############################################################################

// Track A keep-only activity between idle periods.
logic seen_a_keep, seen_a_reuse;

covergroup cg_umma_a_keep_only;
    option.per_instance = 1;
    cp_a_keep_only : coverpoint seen_a_keep {
        bins keep_only = {1'b1};
    }
endgroup : cg_umma_a_keep_only

covergroup cg_umma_a_keep_reuse;
    option.per_instance = 1;

    // {a_keep, a_reuse} mode combinations
    cp_a_keep_reuse_mode : coverpoint {inst_dec.a_keep, inst_dec.a_reuse} {
        bins normal     = {2'b00};   // discard + reload
        bins keep       = {2'b10};   // retain, next does not reuse
        bins keep_rsu   = {2'b11};   // retain + reuse attempt
        bins reuse_only = {2'b01};   // no valid keep -> defined miss path
    }
    // active A-side resource combo: A always; Meta iff sp; SFA iff bs!=0
    // 0=A_only 1=A_Meta 2=A_SFA 3=A_Meta_SFA
    cp_a_rsrc_combo : coverpoint a_resource_combination {
        bins a_only     = {0};
        bins a_meta     = {1};
        bins a_sfa      = {2};
        bins a_meta_sfa = {3};
    }
    cx_a_mode_rsrc : cross cp_a_keep_reuse_mode, cp_a_rsrc_combo;
    // reuse outcome (RTL ground truth; sampled only when a_reuse=1)
    cp_a_reuse_result : coverpoint a_reuse_hit iff (inst_dec.a_reuse) {
        bins reuse_hit  = {1'b1};
        bins reuse_miss = {1'b0};
    }
    // allocated set identity (ping-pong round robin on miss), from the
    // accept-cycle snapshot
    cp_a_set_id : coverpoint a_resource_set_id {
        bins set0 = {1'b0};
        bins set1 = {1'b1};
    }
    cx_a_result_set : cross cp_a_reuse_result, cp_a_set_id;
    cx_a_rsrc_result : cross cp_a_rsrc_combo, cp_a_reuse_result;
    // One bit per miss condition, relative to the preceding UMMA instruction.
    // Wildcard bins overlap so simultaneous conditions are recorded separately.
    cp_a_miss_reason : coverpoint {
        (prev_valid && (prev_dmode != derived_dmode)),
        (prev_valid && (prev_wg_cnt != inst_common.wg_cnt)),
        (!prev_valid || !prev_inst.a_keep)
    } iff (inst_dec.a_reuse && !a_reuse_hit) {
        wildcard bins keep_invalid    = {3'b??1};
        wildcard bins wg_cnt_mismatch = {3'b?1?};
        wildcard bins dmode_mismatch  = {3'b1??};
    }
    cx_a_rsrc_miss : cross cp_a_rsrc_combo, cp_a_miss_reason;
    // consecutive reuse chain length from one keep state
    cp_a_chain_len : coverpoint a_reuse_chain_len
        iff (inst_dec.a_reuse && a_reuse_hit) {
        bins single_hit = {1};
        bins short_2_3  = {[2:3]};
        bins long_4plus = {[4:$]};
    }
    cx_a_rsrc_chain : cross cp_a_rsrc_combo, cp_a_chain_len;
endgroup : cg_umma_a_keep_reuse

// Each participating resource is sampled separately for the instruction's
// A reuse miss. This does not imply an independent miss result per resource.
covergroup cg_umma_a_resource_miss;
    option.per_instance = 1;
    cp_resource : coverpoint a_missed_resource {
        bins a    = {2'd0};
        bins meta = {2'd1};
        bins sfa  = {2'd2};
    }
    cp_miss_reason : coverpoint {
        (prev_valid && (prev_dmode != derived_dmode)),
        (prev_valid && (prev_wg_cnt != inst_common.wg_cnt)),
        (!prev_valid || !prev_inst.a_keep)
    } {
        wildcard bins keep_invalid    = {3'b??1};
        wildcard bins wg_cnt_mismatch = {3'b?1?};
        wildcard bins dmode_mismatch  = {3'b1??};
    }
    cx_resource_miss : cross cp_resource, cp_miss_reason;
endgroup : cg_umma_a_resource_miss

// The counters use the instruction-level A reuse hit; participation is
// tracked independently for A, Meta and SFA on consecutive instructions.
covergroup cg_umma_a_resource_chain;
    option.per_instance = 1;
    cp_resource : coverpoint a_chain_resource {
        bins a    = {2'd0};
        bins meta = {2'd1};
        bins sfa  = {2'd2};
    }
    cp_chain_len : coverpoint a_resource_chain_length {
        bins single_hit = {1};
        bins short_2_3 = {[2:3]};
        bins long_4plus = {[4:$]};
    }
    cx_resource_chain : cross cp_resource, cp_chain_len;
endgroup : cg_umma_a_resource_chain

// Comparison conditions observed on a B reuse miss, not decoded from
// d0_b_buffer_keep_clear. Multiple bits may match in one instruction.
covergroup cg_b_keep_clear_conditions;
    option.per_instance = 1;
    cp_b_keep_clear_reason : coverpoint b_clear_conditions {
        // RTL clear terms (gc_ppu_mma_b_read_ctrl d0_b_buffer_keep_clear).
        wildcard bins n_size_change    = {8'b??????1?};
        wildcard bins dmode_change     = {8'b?????1??};
        wildcard bins sparse_change    = {8'b1???????};
        // Not RTL clear terms: kept only so the encoding stays readable, and
        // ignored so they never appear as coverage holes.
        ignore_bins max_shift_change   = {8'b???????1};
        ignore_bins current_ws_0       = {8'b????1???};
        ignore_bins ws_change          = {8'b???1????};
        ignore_bins current_wg_cnt_1   = {8'b??1?????};
        ignore_bins wg_cnt_change      = {8'b?1??????};
    }
endgroup : cg_b_keep_clear_conditions

// Cross with the logical IDs configured between first reuse hit and miss.
// These IDs are an instruction-history proxy, not RTL-confirmed clear IDs.
covergroup cg_b_clear_conditions_by_seen_buf;
    option.per_instance = 1;
    cp_seen_buf : coverpoint b_buffer_clear_condition {
        bins b0 = {2'd0}; bins b1 = {2'd1};
        bins b2 = {2'd2}; bins b3 = {2'd3};
    }
    cp_b_keep_clear_reason : coverpoint b_clear_conditions {
        // RTL clear terms only (see cg_b_keep_clear_conditions).
        wildcard bins n_size_change    = {8'b??????1?};
        wildcard bins dmode_change     = {8'b?????1??};
        wildcard bins sparse_change    = {8'b1???????};
        ignore_bins max_shift_change   = {8'b???????1};
        ignore_bins current_ws_0       = {8'b????1???};
        ignore_bins ws_change          = {8'b???1????};
        ignore_bins current_wg_cnt_1   = {8'b??1?????};
        ignore_bins wg_cnt_change      = {8'b?1??????};
    }
    cx_b_clear_bufsel : cross cp_seen_buf, cp_b_keep_clear_reason;
endgroup : cg_b_clear_conditions_by_seen_buf

// B reuse outcome proven from the per-entry write record, not from a decoded
// keep-clear term. The record accumulates every real L1 read beat that the
// request packet itself attributes to the entry (pkt.entry_id); at
// entry_X_clear the verdict is read out of the record:
//   b_reuse=1 & no  read beat  -> reuse HIT  (reload suppressed)
//   b_reuse=1 & some read beat -> reuse MISS (columns actually re-read)
//   b_reuse=0                   -> no reuse requested (control population)
// This replaces the d0_b_buffer_addr_keep_clear observation: the address
// reload question is answered directly by whether addresses were written.
covergroup cg_b_reuse_addr_evidence;
    option.per_instance = 1;
    cp_b_reuse_req : coverpoint b_reuse_req_q {
        bins no_reuse   = {1'b0};
        bins reuse_req  = {1'b1};
    }
    cp_b_rd_evidence : coverpoint b_rd_evidence_q {
        bins zero_reads  = {1'b0};
        bins some_reads  = {1'b1};
    }
    cx_reuse_vs_reads : cross cp_b_reuse_req, cp_b_rd_evidence {
        // no_reuse & zero_reads cannot happen: every non-reuse B read issues
        ignore_bins no_reuse_zero = binsof(cp_b_reuse_req.no_reuse) &&
                                    binsof(cp_b_rd_evidence.zero_reads);
    }
endgroup : cg_b_reuse_addr_evidence

// Current instruction dmode x logical B-buffer ID, independent of reuse.
// Use RTL dmode directly, including its classification of MX instructions.
//
// Buffer switch with a real target-buffer reuse hit, compared in PHYSICAL
// sub-buffer space: the RTL keep registers (d1_instr_bN_keep, d0_bN_keep_set)
// are indexed by p_buf_sel, and the logical b_buf_sel is folded by
// ws/n_size/sparsity in gc_ppu_mma_instr_read_ctrl umma_instr_p_buf_sel. Using
// the logical ID here would report a "switch" for b0->b1 while the RTL is
// still inside physical b0, which is not a buffer switch at all.
covergroup cg_b_buf_switch_reuse;
    option.per_instance = 1;
    cp_prev_buf : coverpoint b_chain_prev_p_buf_sel {
        bins b0 = {2'd0}; bins b1 = {2'd1};
        bins b2 = {2'd2}; bins b3 = {2'd3};
    }
    cp_curr_buf : coverpoint b_instr_p_buf_sel {
        bins b0 = {2'd0}; bins b1 = {2'd1};
        bins b2 = {2'd2}; bins b3 = {2'd3};
    }
    cx_buf_switch_reuse : cross cp_prev_buf, cp_curr_buf {
        ignore_bins same_b0 = binsof(cp_prev_buf.b0) && binsof(cp_curr_buf.b0);
        ignore_bins same_b1 = binsof(cp_prev_buf.b1) && binsof(cp_curr_buf.b1);
        ignore_bins same_b2 = binsof(cp_prev_buf.b2) && binsof(cp_curr_buf.b2);
        ignore_bins same_b3 = binsof(cp_prev_buf.b3) && binsof(cp_curr_buf.b3);
    }
endgroup : cg_b_buf_switch_reuse

covergroup cg_b_dmode_buf_sel;
    option.per_instance = 1;
    cp_dmode : coverpoint dmode_rtl {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    cp_b_buf_sel : coverpoint umma_instr_bundle_i.g_umma.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cx_dmode_buf_sel : cross cp_dmode, cp_b_buf_sel {
        ignore_bins dmode_other_buf =
            (binsof(cp_dmode.d2x2f) || binsof(cp_dmode.d4x1h) ||
             binsof(cp_dmode.d4x1f)) &&
            (binsof(cp_b_buf_sel.b1) || binsof(cp_b_buf_sel.b2) ||
             binsof(cp_b_buf_sel.b3));
    }
endgroup : cg_b_dmode_buf_sel

// Instruction dmode transitions only; this does not check address restart.
covergroup cg_b_dmode_transition;
    option.per_instance = 1;
    cp_prev_dmode : coverpoint b_chain_prev_dmode {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    cp_curr_dmode : coverpoint b_d0_dmode {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    cp_buf_sel : coverpoint b_d0_instr_info.b_buf_sel {
        bins b0 = {2'd0}; bins b1 = {2'd1};
        bins b2 = {2'd2}; bins b3 = {2'd3};
    }
    cx_dmode_transition : cross cp_prev_dmode, cp_curr_dmode, cp_buf_sel {
        ignore_bins same_s1x4f = binsof(cp_prev_dmode.s1x4f) && binsof(cp_curr_dmode.s1x4f);
        ignore_bins same_s2x2f = binsof(cp_prev_dmode.s2x2f) && binsof(cp_curr_dmode.s2x2f);
        ignore_bins same_s4x1h = binsof(cp_prev_dmode.s4x1h) && binsof(cp_curr_dmode.s4x1h);
        ignore_bins same_s4x1f = binsof(cp_prev_dmode.s4x1f) && binsof(cp_curr_dmode.s4x1f);
        ignore_bins same_d2x2f = binsof(cp_prev_dmode.d2x2f) && binsof(cp_curr_dmode.d2x2f);
        ignore_bins same_d4x1h = binsof(cp_prev_dmode.d4x1h) && binsof(cp_curr_dmode.d4x1h);
        ignore_bins same_d4x1f = binsof(cp_prev_dmode.d4x1f) && binsof(cp_curr_dmode.d4x1f);
        ignore_bins curr_2wg_other_buf =
            (binsof(cp_curr_dmode.d2x2f) || binsof(cp_curr_dmode.d4x1h) ||
             binsof(cp_curr_dmode.d4x1f)) &&
            (binsof(cp_buf_sel.b1) || binsof(cp_buf_sel.b2) || binsof(cp_buf_sel.b3));
    }
endgroup : cg_b_dmode_transition

// Count only intervening UMMA instructions using another logical buffer.
// Sample only when at least one such instruction preceded the reuse hit.
covergroup cg_b_reuse_distance;
    option.per_instance = 1;
    cp_b_buf_sel : coverpoint b_d0_instr_info.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cp_b_other_buf_count : coverpoint b_other_buf_count[b_instr_p_buf_sel] {
        bins one_between = {64'd1};
        bins two_three   = {[64'd2:64'd3]};
        bins four_plus   = {[64'd4:$]};
    }
    // wg_cnt is fixed at 1WG here: this group only samples on a real B reuse
    // hit, and B reuse exists only for ws=1 (DESIGN-B0819), while ws=1 is
    // 1WG-only in every d-mode (ISA-T019). A 2WG reuse hit is therefore
    // unreachable, so wg_2 is ignored rather than left as a hole. The other
    // 2WG logical-buffer bins are unreachable for the same reason.
    cp_wg_cnt : coverpoint b_d0_common.wg_cnt {
        bins wg_1 = {1'b0};
        ignore_bins wg_2 = {1'b1};
    }
    cx_buf_other_count : cross cp_b_buf_sel, cp_b_other_buf_count, cp_wg_cnt {
        ignore_bins wg2_other_buf = binsof(cp_wg_cnt.wg_2) &&
            (binsof(cp_b_buf_sel.b1) || binsof(cp_b_buf_sel.b2) ||
             binsof(cp_b_buf_sel.b3));
    }
endgroup : cg_b_reuse_distance

covergroup cg_umma_b_keep_reuse;
    option.per_instance = 1;

    // {b_keep, b_reuse} x b_buf_sel (01 excluded: reuse without keep not
    // a meaningful request per plan)
    cp_b_keep_reuse_mode : coverpoint {b_d0_instr_info.b_keep, b_d0_instr_info.b_reuse} {
        bins normal   = {2'b00};
        bins keep     = {2'b10};
        bins keep_rsu = {2'b11};
        ignore_bins reuse_only = {2'b01};
    }
    cp_b_buf_sel : coverpoint b_d0_instr_info.b_buf_sel {
        bins b0 = {2'd0};
        bins b1 = {2'd1};
        bins b2 = {2'd2};
        bins b3 = {2'd3};
    }
    cp_b_wg_cnt : coverpoint b_d0_common.wg_cnt {
        bins wg_1 = {1'b0};
        bins wg_2 = {1'b1};
    }
    cx_b_mode_bufsel : cross cp_b_keep_reuse_mode, cp_b_buf_sel, cp_b_wg_cnt {
        // In the 2WG domain only the instruction's b_buf_sel=0 is covered.
        ignore_bins wg2_other_buf = binsof(cp_b_wg_cnt.wg_2) &&
            (binsof(cp_b_buf_sel.b1) || binsof(cp_b_buf_sel.b2) ||
             binsof(cp_b_buf_sel.b3));
    }
    // B reuse outcome per sub-buffer (RTL d0_bN_reuse_hit ground truth;
    // sampled only when b_reuse=1 and the selected buffer's hit matters)
    cp_b_reuse_result : coverpoint b_d0_reuse_hit iff (b_d0_instr_info.b_reuse) {
        bins reuse_hit  = {1'b1};
        bins reuse_miss = {1'b0};
    }
    cx_b_result_bufsel : cross cp_b_reuse_result, cp_b_buf_sel, cp_b_wg_cnt {
        ignore_bins wg2_other_buf = binsof(cp_b_wg_cnt.wg_2) &&
            (binsof(cp_b_buf_sel.b1) || binsof(cp_b_buf_sel.b2) ||
             binsof(cp_b_buf_sel.b3));
    }
    // Other-buffer instruction count is sampled on raw instruction valid.
    // The old b_buffer_restart-based switch cross was not owner-aligned.
    // The old allocation-push-based chain crosses were not aligned with
    // the instruction reuse chain. MaxShift x reuse is sampled separately.
endgroup : cg_umma_b_keep_reuse

// Simultaneous A/B reuse crossed with previous-cycle instruction occupancy.
// This observes instruction flow; it does not check request suppression.
covergroup cg_umma_ab_reuse;
    option.per_instance = 1;
    cp_ab_reuse_result : coverpoint {
        b_d0_a_reuse_hit,
        b_d0_reuse_hit
    } {
        bins both_hit     = {2'b11};
        bins both_miss    = {2'b00};
        bins a_hit_b_miss = {2'b10};
        bins a_miss_b_hit = {2'b01};
    }
    cp_prev_entry_live : coverpoint b_d0_entry_live {
        bins no_live_prev = {1'b0};
        bins live_prev    = {1'b1};
    }
    cx_ab_result_prev_live : cross cp_ab_reuse_result, cp_prev_entry_live;
endgroup : cg_umma_ab_reuse

// #############################################################################
// # Section 2.6: covergroup - LS request arbitration (cov_ls_arb)
// #############################################################################

covergroup cg_ls_req_arbitration;
    option.per_instance = 1;

    // Which client(s) are requesting in this arbitration cycle, taken from the
    // arbiter's own two inputs. "both_valid" is genuine contention: the two
    // requests are visible in the same cycle and the arbiter must choose.
    // 0=ldlstmb_only 1=umma_a_only 2=both_valid
    cp_ls_req_source : coverpoint ls_request_arbitration_state {
        bins ldlstmb_only = {0};
        bins umma_a_only  = {1};
        bins both_valid   = {2};
    }
    // Compare the two requests presented to the LS arbiter in this cycle.
    cp_age_rel : coverpoint ls_age_rel
                 iff (ls_request_arbitration_state == 2) {
        bins ldlstmb_older = {0};
        bins equal_age     = {1};
        bins a_older       = {2};
    }
    // R102: both FIFO heads pending, exactly one eligible and popped this cycle.
    cp_credit_block_arb : coverpoint ldlstmb_rd_req_fifo_pop iff (
        ls_both_pending && (umma_a_rd_req_fifo_pop ^ ldlstmb_rd_req_fifo_pop) &&
        ((ls_credit_asymmetry == 2'd0 && umma_a_rd_req_fifo_pop) ||
         (ls_credit_asymmetry == 2'd1 && ldlstmb_rd_req_fifo_pop))) {
        bins ldlstmb_credit_full_a_grant = {0};
        bins a_credit_full_ldlstmb_grant = {1};
    }
    // Include both blocked heads even when neither reaches the arbiter.
    cp_credit_asymmetry : coverpoint ls_credit_asymmetry iff (ls_both_pending) {
        bins ldlstmb_full_a_has_credit = {0};
        bins a_full_ldlstmb_has_credit = {1};
        bins both_have_credit          = {2};
        bins both_full                 = {3};
    }
endgroup : cg_ls_req_arbitration

// #############################################################################
// # Section 2.7: covergroup - SFB resource (cov_sfb)
// #############################################################################

// Sample the QPPU 0 SFB request packet directly on its valid cycle.
covergroup cg_sfb_set_id with function sample(logic [1:0] set_id);
    option.per_instance = 1;
    cp_sfb_set_id : coverpoint set_id {
        bins set_0 = {2'd0};
        bins set_1 = {2'd1};
        bins set_2 = {2'd2};
        bins set_3 = {2'd3};
    }
endgroup : cg_sfb_set_id

covergroup cg_umma_sfb_rsrc;
    option.per_instance = 1;

    // SFB set / entry of the allocator request. Both come straight from the
    // observed ppu2qppu_req_umma_sfb_t packet (set_id / entry_id), so these are
    // real SFB observations rather than a guess decoded from the B write
    // address, and the set x entry closure below is trustworthy.
    cp_sfb_set_id_legacy : coverpoint sfb_set_id {
        bins set_0 = {2'd0};
        bins set_1 = {2'd1};
        bins set_2 = {2'd2};
        bins set_3 = {2'd3};
    }
    // column identity within the set (4 entries)
    cp_sfb_entry_id : coverpoint sfb_entry_index {
        bins entry_0 = {2'd0};
        bins entry_1 = {2'd1};
        bins entry_2 = {2'd2};
        bins entry_3 = {2'd3};
    }
    cx_sfb_set_entry : cross cp_sfb_set_id_legacy, cp_sfb_entry_id;
endgroup : cg_umma_sfb_rsrc

// R106-R108: sample direction and PPU together on the first D1 issue.
covergroup cg_sfb_issue_order with function sample(input logic is_remote, input logic issue_ppu);
    option.per_instance = 1;
    cp_sfb_issue_order : coverpoint is_remote {
        bins local_first  = {0};
        bins remote_first = {1};
    }
    cp_sfb_ppu_id : coverpoint issue_ppu {
        bins ppu0 = {0};
        bins ppu1 = {1};
    }
    cx_sfb_order_ppu : cross cp_sfb_issue_order, cp_sfb_ppu_id;
endgroup : cg_sfb_issue_order

// Checkpoint R105 (sfb_set_uop_count_cross): SFB set occupancy pattern from
// u_instr_read_ctrl.umma_sfb_buffer_vector[15:0], sampled at ev_sfb_req.
//
// RTL meaning (gc_ppu_mma_sfb_read_ctrl.sv cur_set_buffer_vector): the 16 bits
// are four nibbles indexed by SFB SET id, NOT by QPPU:
//   sfb_vec[4*set+3 : 4*set] = the column (uop) window that set is consuming,
//   produced only for the one set that `check_{local,remote}_set_id` selects
//   (local selects set 0/1, remote selects set 2/3), so at most one nibble is
//   non-zero per sample.
// The nibble is a column window, so only the window shapes the RTL encodes are
// legal per set:
//   first column of the window : 1110/1100/1000/1111  (from the MSB side)
//   last  column of the window : 0111/0011/0001/1111
//   middle column              : 1111
// Non-adjacent masks (0x5, 0x9, 0xa, 0xb, 0xd) and the empty window 0x0 are
// not producible; they are ignored rather than reported as holes.
covergroup cg_umma_sfb_uop_use with function sample(input logic [15:0] sfb_vec);
    option.per_instance = 1;

    cp_set0_window : coverpoint sfb_vec[3:0] {
        bins win_upper_half[3] = {4'b1110, 4'b1100, 4'b1000};  // first column
        bins win_lower_half[3] = {4'b0111, 4'b0011, 4'b0001};  // last column
        bins win_full          = {4'b1111};                    // middle / whole
        ignore_bins not_a_window = {4'b0000, 4'b0010, 4'b0100, 4'b0101,
                                    4'b0110, 4'b1001, 4'b1010, 4'b1011,
                                    4'b1101};
    }
    cp_set1_window : coverpoint sfb_vec[7:4] {
        bins win_upper_half[3] = {4'b1110, 4'b1100, 4'b1000};
        bins win_lower_half[3] = {4'b0111, 4'b0011, 4'b0001};
        bins win_full          = {4'b1111};
        ignore_bins not_a_window = {4'b0000, 4'b0010, 4'b0100, 4'b0101,
                                    4'b0110, 4'b1001, 4'b1010, 4'b1011,
                                    4'b1101};
    }
    cp_set2_window : coverpoint sfb_vec[11:8] {
        bins win_upper_half[3] = {4'b1110, 4'b1100, 4'b1000};
        bins win_lower_half[3] = {4'b0111, 4'b0011, 4'b0001};
        bins win_full          = {4'b1111};
        ignore_bins not_a_window = {4'b0000, 4'b0010, 4'b0100, 4'b0101,
                                    4'b0110, 4'b1001, 4'b1010, 4'b1011,
                                    4'b1101};
    }
    cp_set3_window : coverpoint sfb_vec[15:12] {
        bins win_upper_half[3] = {4'b1110, 4'b1100, 4'b1000};
        bins win_lower_half[3] = {4'b0111, 4'b0011, 4'b0001};
        bins win_full          = {4'b1111};
        ignore_bins not_a_window = {4'b0000, 4'b0010, 4'b0100, 4'b0101,
                                    4'b0110, 4'b1001, 4'b1010, 4'b1011,
                                    4'b1101};
    }
    // Which set is actually busy: exactly one set per sample (0 when the
    // vector is empty because the read did not select a set this cycle).
    cp_busy_set_id : coverpoint sfb_vec {
        bins set0_busy = {[16'h0001:16'h000f]};
        bins set1_busy = {[16'h0010:16'h00f0]};
        bins set2_busy = {[16'h0100:16'h0f00]};
        bins set3_busy = {[16'h1000:16'hf000]};
        bins no_set_busy = {16'h0000};
    }
endgroup : cg_umma_sfb_uop_use

// Checkpoint R104 (sfb_uop_use_count_cp): how many columns (uops) the busy SFB
// set is consuming, crossed with which set it is. Sampled at ev_sfb_req.
//
// The popcount is taken over the nibble of the set that is actually busy, not
// over a "QPPU set mask": per the RTL (see cg_umma_sfb_uop_use) each nibble is
// a column window of one set id, so the popcount is the number of columns that
// set covers (1..4), and exactly one set carries a non-zero window.
covergroup cg_umma_sfb_set_use with function sample(input logic [15:0] sfb_vec);
    option.per_instance = 1;

    // Same nibble indexing as cg_umma_sfb_uop_use: 4*set+3 : 4*set.
    cp_busy_set_id : coverpoint sfb_vec {
        bins set0_busy = {[16'h0001:16'h000f]};
        bins set1_busy = {[16'h0010:16'h00f0]};
        bins set2_busy = {[16'h0100:16'h0f00]};
        bins set3_busy = {[16'h1000:16'hf000]};
        ignore_bins no_set_busy = {16'h0000};
    }
    // Columns covered by the busy set: popcount of whichever nibble is set.
    cp_set_column_count : coverpoint $countones(sfb_vec) {
        bins cols_1 = {1};
        bins cols_2 = {2};
        bins cols_3 = {3};
        bins cols_4 = {4};
    }
    cx_set_columns : cross cp_busy_set_id, cp_set_column_count;
endgroup : cg_umma_sfb_set_use

// #############################################################################
// # Section 2.8: covergroup - uop issue gating (cov_uop_issue)
// #############################################################################

covergroup cg_umma_uop_issue;
    option.per_instance = 1;

    dmode_cp : coverpoint dmode_e {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    // Which RTL check actually held the granted uop. Values come from the
    // combinational verdicts of uop_issue_check, so this is the real blocker,
    // not a monitor-side inference. 0 means the uop passed cleanly.
    cp_uop_blocker : coverpoint uop_blocking_source {
        bins not_blocked          = {0};
        bins b_ack_not_ready      = {1};
        bins remote_b_not_ready   = {2};
        bins sfb_not_ready        = {3};
        bins wb_conflict          = {4};
        bins cmask_not_ready      = {5};
    }
    // d-mode of the instruction that OWNS the uop being checked. dmode_rtl is
    // refreshed at every instruction accept, so with up to three instructions in
    // flight it can already belong to a newer instruction by the time an older
    // one's uop issues. Reading it through the uop's own entry_id keeps the
    // d-mode aligned with the uop.
    cp_issued_uop_dmode : coverpoint uop_owner_dmode iff (uop_owner_dmode_valid) {
        bins s1x4f = {DMODE_S1X4F};
        bins s2x2f = {DMODE_S2X2F};
        bins s4x1h = {DMODE_S4X1H};
        bins s4x1f = {DMODE_S4X1F};
        bins d2x2f = {DMODE_D2X2F};
        bins d4x1h = {DMODE_D4X1H};
        bins d4x1f = {DMODE_D4X1F};
    }
    cx_dmode_blocker : cross cp_issued_uop_dmode, cp_uop_blocker;
endgroup : cg_umma_uop_issue

    // R111: both D1 probes exclude dummy UOPs. Legal entry IDs are 0..2.
    covergroup cg_dual_issue_diff_entry @(posedge clk);
        option.per_instance = 1;
        cp_ppu_id : coverpoint ppu_id_rtl iff (
            reset_ && d1_instr_local_probe_valid && d1_instr_remote_probe_valid &&
            d1_instr_local_entry_id < 2'd3 && d1_instr_remote_entry_id < 2'd3 &&
            d1_instr_local_entry_id != d1_instr_remote_entry_id
        ) {
            bins ppu0 = {1'b0};
            bins ppu1 = {1'b1};
        }
    endgroup
    cg_dual_issue_diff_entry u_cg_dual_issue_diff_entry = new();

// #############################################################################
// # Section 2.9: covergroup - uop local/remote arbitration (cov_uop_arb)
// #############################################################################

covergroup cg_umma_uop_arbitration @(posedge clk);
    option.per_instance = 1;

    // arbitration mode (RTL 4 encodings; no standalone age-first CSR
    // encoding 芒聙?age is the always-on tie-break rule, owner decision B1)
    cp_arb_mode : coverpoint arb_mode iff (arb_sample_valid) {
        bins local_first  = {UARB_LOCAL_FIRST};
        bins remote_first = {UARB_REMOTE_FIRST};
        bins round_robin  = {UARB_ROUND_ROBIN};
        bins data_first   = {UARB_DATA_FIRST};
        // BLOCKED_RULE(Q4): handoff lists a 5th "age-first" state-load
        // mode; RTL encodes only 4 (age is always-on, not a mode). Bin
        // kept out of the enum per RTL; re-open if RTL gains the encoding.
    }
    cp_local_fifo_state : coverpoint local_candidate_empty iff (arb_sample_valid) {
        bins local_empty    = {1'b1};
        bins local_nonempty = {1'b0};
    }
    cp_remote_fifo_state : coverpoint remote_candidate_empty iff (arb_sample_valid) {
        bins remote_empty    = {1'b1};
        bins remote_nonempty = {1'b0};
    }
    cx_arb_mode_fifo : cross cp_arb_mode, cp_local_fifo_state, cp_remote_fifo_state
        iff (arb_sample_valid);
    cp_arb_age_relation : coverpoint arb_age_relation iff (both_candidates_valid) {
        bins local_older  = {0};
        bins equal_age    = {1};
        bins remote_older = {2};
    }
    // representative EQUAL age values (mode-selection condition)
    // age_mid: any value strictly between min and max (checkpoint R116
    // clarification: middle does not have to be exactly 12'h800)
    cp_arb_equal_age : coverpoint d0_instr_local_normal_arb_age iff (both_candidates_valid && normal_age_is_same) {
        bins age_min = {12'h000};
        bins age_mid = {[12'h001:12'hFFE]};
        bins age_max = {12'hFFF};
    }
    // age wrap comparison: high2 bits (sampled when one side high2==00,
    // i.e. straddling the wrap; the high2=00 candidate is newer-epoch)
    cp_arb_age_wrap : coverpoint {d0_instr_local_normal_arb_age[11:10] == 2'b00, d0_instr_remote_normal_arb_age[11:10] == 2'b00}
                      iff (both_candidates_valid &&
                           ((d0_instr_local_normal_arb_age[11:10] == 2'b00) ^ (d0_instr_remote_normal_arb_age[11:10] == 2'b00))) {
        bins local_high2_00  = {2'b10};
        bins remote_high2_00 = {2'b01};
    }
    // remaining-B relation (data_first input; valid/taken derived)
    // 0=local_more 1=equal 2=remote_more
    cp_b_remaining_relation : coverpoint remaining_b_data_relation iff (both_candidates_valid) {
        bins local_more  = {0};
        bins equal       = {1};
        bins remote_more = {2};
    }
    cx_arb_mode_equal_age : cross cp_arb_mode, cp_arb_equal_age;
    cx_arb_mode_age_b_remaining : cross cp_arb_mode, cp_arb_equal_age, cp_b_remaining_relation;
endgroup : cg_umma_uop_arbitration

// #############################################################################
// # Section 2.10: covergroups - dependency (cov_dependency)
// #############################################################################

// UMMA -> UMMA matrix-D RAW (wb shift vector)
covergroup cg_dep_umma_to_umma;
    option.per_instance = 1;

    // D column overlap profile between the in-flight wb entry and the
    // stalled uop. Both windows are 8 columns wide in the RTL compare
    // (gc_ppu_mma_uop_issue_check uses +7 on both sides), so the two
    // containment profiles of the checkpoint (producer-in-consumer,
    // consumer-in-producer) are NOT reachable with equal-width windows:
    // equal widths can only be exact-same (same start) or partial-edge.
    // They are kept as explicit bins but marked unreachable, and the
    // sampling-side class -1 (no overlap) never reaches this coverpoint.
    // 0=exact_same 1=producer_in_consumer 2=consumer_in_producer 3=partial
    cp_uop_column_overlap_profile : coverpoint umma_to_umma_column_overlap iff (umma_to_umma_column_overlap >= 0) {
        bins exact_same_range   = {0};
        bins producer_contained = {1};   // unreachable: equal 8-col windows
        bins consumer_contained = {2};   // unreachable: equal 8-col windows
        bins partial_overlap    = {3};
    }
    // Instruction-level counterpart lives in cg_dep_umma_to_umma_instr: it is
    // driven by the umma_instr_valid edge (entry shadow table), not by this
    // uop-level stall event, so the two views never share a sample point.
    // Which uop_id position of the stalled instruction got blocked:
    //   0 = lowest (uop_id 0), 1 = middle, 2 = highest (is_last).
    // The point of this coverpoint is to prove the D-RAW stall is exercised
    // across the WHOLE uop_id range, not only on the first uop.
    cp_stalled_uop_id_position : coverpoint stalled_uop_id_position {
        bins lowest  = {0};
        bins middle  = {1};
        bins highest = {2};
    }
    // per-QPPU sweep of the blocked uop_id position: every QPPU must see the
    // stall at the lowest, a middle and the highest uop_id.
    //   0=qppu0 1=qppu1 2=qppu2 3=qppu3
    cp_stalled_qppu_id : coverpoint stalled_qppu_id {
        bins qppu0 = {0};
        bins qppu1 = {1};
        bins qppu2 = {2};
        bins qppu3 = {3};
    }
    cx_qppu_id_with_uop_id_position : cross cp_stalled_qppu_id, cp_stalled_uop_id_position;
    // exact uop_id values seen for a blocked uop (demonstrates the sweep
    // reaches high indices; auto bins keep the bin count bounded)
    cp_stalled_uop_id_value : coverpoint stalled_uop_id_value {
        bins id[] = {[0:31]};
    }
    // Which wb vector blocked the candidate (the only producer-side identity
    // the RTL exposes at this level). vector_0 = qppu0/1 domain, vector_1 =
    // qppu2/3 domain; 1x4/4x1/s_2x2 check both, D_2x2 checks one.
    //   0=vector_0 only 1=vector_1 only 2=both
    cp_blocking_vector_domain : coverpoint blocking_vector_domain {
        bins vec0_only = {0};
        bins vec1_only = {1};
        bins both      = {2};
    }
    cx_overlap_with_vector_domain : cross cp_uop_column_overlap_profile, cp_blocking_vector_domain;
    // producer/consumer stream distance, expressed as the predecessor
    // dependency bitmap of the current instruction:
    //   bit0 = depends on the immediately previous instruction
    //   bit1 = depends on the one two accepts back (one instruction between)
    //   bit2 = depends on the oldest resident instruction
    // 3'b001 -> adjacent only, 3'b010 -> one between only, and the combined
    // patterns show a single instruction depending on several predecessors at
    // once. Covers FC-DEP-UU-04 and, together with cp_uop_column_overlap_profile, UU-07.
    cp_instruction_distance : coverpoint instruction_distance_bitmap {
        bins adjacent_only   = {3'b001};
        bins one_between_only= {3'b010};
        bins oldest_only     = {3'b100};
        bins prev_and_mid    = {3'b011};
        bins prev_and_oldest = {3'b101};
        bins mid_and_oldest  = {3'b110};
        bins all_three       = {3'b111};
    }
    cx_overlap_with_instruction_distance : cross cp_uop_column_overlap_profile, cp_instruction_distance;
endgroup : cg_dep_umma_to_umma

// Instruction-level UMMA -> UMMA matrix-D RAW view.
// Sampled on the umma_instr_valid edge from the entry shadow table
// (umma_entry_cov), which holds each accepted instruction's d_mb_addr /
// n_size / dmode and is invalidated by entry_clear. Consequences:
//   - producer and consumer are TWO INSTRUCTIONS, both read on the same edge,
//     so the overlap class and the dmode pair are inherently same-cycle;
//   - "producer still inflight" is expressed by the entry not being cleared,
//     i.e. its uops are not all done yet - no wb-vector window needed;
//   - dmode is only visible here (the RTL wb vector carries no dmode and the
//     uop-level compare has no dmode term).
// This is the view the checkpoint table describes as
// "producer D write range vs consumer D read range"; unlike the uop-level
// 8-vs-8 compare it CAN produce the two containment profiles.
covergroup cg_dep_umma_to_umma_instr;
    option.per_instance = 1;

    // instruction D-range overlap profile
    // 0=exact 1=producer_in_consumer 2=consumer_in_producer 3=partial
    // The acc filter is enforced at the sample site (both producer and
    // consumer must accumulate); it is repeated here as a guard so the
    // coverpoint can never bin an acc-free pair if it is sampled elsewhere.
    cp_instruction_column_overlap_profile : coverpoint umma_to_umma_instruction_overlap_class
                         iff (umma_to_umma_instruction_overlap_class >= 0 && consumer_accumulate_enable) {
        bins exact_same_range   = {0};
        bins producer_contained = {1};
        bins consumer_contained = {2};
        bins partial_overlap    = {3};
    }
    // producer / consumer dmode, 0=S1X4F 1=S2X2F 2=S4X1H 3=S4X1F
    //                            4=D2X2F 5=D4X1H 6=D4X1F
    cp_producer_dmode : coverpoint producer_dmode
                    iff (umma_to_umma_instruction_overlap_class >= 0 && consumer_accumulate_enable) {
        bins s1x4f = {3'd0};  bins s2x2f = {3'd1};
        bins s4x1h = {3'd2};  bins s4x1f = {3'd3};
        bins d2x2f = {3'd4};  bins d4x1h = {3'd5};
        bins d4x1f = {3'd6};
    }
    cp_consumer_dmode : coverpoint consumer_dmode
                    iff (umma_to_umma_instruction_overlap_class >= 0 && consumer_accumulate_enable) {
        bins s1x4f = {3'd0};  bins s2x2f = {3'd1};
        bins s4x1h = {3'd2};  bins s4x1f = {3'd3};
        bins d2x2f = {3'd4};  bins d4x1h = {3'd5};
        bins d4x1f = {3'd6};
    }
    // Full 7x7 producer x consumer dmode grid. Two dependent instructions are
    // not required to share a dmode: the wb compare is address-based, so the
    // cross-dmode off-diagonal is legal and is exactly where a naive
    // "same shape" assumption would break.
    cx_producer_with_consumer_dmode : cross cp_producer_dmode, cp_consumer_dmode;
    // Summary split: same-dmode vs cross-dmode dependency.
    cp_dmode_relation : coverpoint
        (producer_dmode == consumer_dmode) ? 0 : 1
        iff (umma_to_umma_instruction_overlap_class >= 0 && consumer_accumulate_enable) {
        bins same_dmode  = {0};
        bins cross_dmode = {1};
    }
    // overlap x dmode-relation: proves each overlap shape is exercised both
    // within one dmode and across different dmodes
    cx_overlap_with_dmode_relation : cross cp_instruction_column_overlap_profile, cp_dmode_relation;

    // ---- FC-DEP-UU-02: producer/consumer wgcnt pair ----
    // The RTL wb compare is address-based and never looks at wgcnt, so a real
    // D overlap must stall even across domains. This dimension lives here
    // because the wb vector carries no wgcnt field: both sides come from RTL
    // truth (producer from the entry shadow table, consumer from the accept
    // input), which is only available at instruction level.
    // 0=1wg->1wg 1=1wg->2wg 2=2wg->1wg 3=2wg->2wg
    cp_instruction_wgcnt_pair : coverpoint {producer_wgcnt, consumer_wgcnt} {
        // MBADDR_OVERLAP_IGNORES_WGCNT: the wb compare is address-based, so a
        // real D overlap must stall for every {producer,consumer} wgcnt pair,
        // including the cross-domain ones (p1_c2 / p2_c1). Those are ISA-legal
        // (cross-domain D aliasing is permitted), so all 4 bins are targets.
        bins p1_c1 = {2'b00};
        bins p1_c2 = {2'b01};
        bins p2_c1 = {2'b10};
        bins p2_c2 = {2'b11};
    }
    // ---- FC-DEP-UU-05: every overlap profile for every wgcnt pair ----
    cx_overlap_with_wgcnt_pair : cross cp_instruction_column_overlap_profile, cp_instruction_wgcnt_pair;
endgroup : cg_dep_umma_to_umma_instr

// LDLSTMB / MBSHIFT -> UMMA (parameterized producer)
covergroup cg_dep_async_to_umma;
    option.per_instance = 1;

    cp_async_producer_type : coverpoint async_to_umma_producer_type {
        bins ldlstmb = {0};
        bins mbshift = {1};
    }
    cp_consumer_wgcnt : coverpoint async_to_umma_wgcnt {
        bins same_1wg = {0};
        bins same_2wg = {1};
    }
    // consumer needs Meta (sp=1): its MB read must wait like A-from-MB
    cp_consumer_sparse_enable : coverpoint consumer_sparse_enable {
        bins sp_disabled = {0};
        bins sp_enabled  = {1};
    }
    cp_consumer_block_scaling_enable : coverpoint consumer_block_scaling_enable {
        bins bs_disabled = {0};
        bins bs_enabled  = {1};
    }
    // reuse profile must NOT bypass the dependency gate
    // 0=no_reuse 1=a_reuse_only 2=b_reuse_only 3=a_and_b_reuse
    cp_consumer_reuse_profile : coverpoint consumer_reuse_profile {
        bins no_reuse     = {0};
        bins a_reuse_only = {1};
        bins b_reuse_only = {2};
        bins a_and_b      = {3};
    }
    // gated observation: at the async-block event the dependency IS in force,
    // so this is 1 by construction. It is kept as an explicit bin so a future
    // refactor that starts sampling on a non-blocking cycle shows up as the
    // not_gated bin filling instead of silently passing.
    cp_dependency_gated : coverpoint dependency_gate_active {
        bins gated     = {1'b1};
        bins not_gated = {1'b0};
    }
    // ---- FC-DEP-AX-01: producer x wgcnt ----
    cx_async_producer_with_wgcnt : cross cp_async_producer_type, cp_consumer_wgcnt;
    // ---- FC-DEP-AX-05: producer x wgcnt x sp x bs ----
    // Optional-resource presence combinations under both dependency domains.
    // All 16 are legal: 2WG supports sparse (sp=1) and block scaling (bs!=0).
    cx_async_producer_with_wgcnt_sparse_block_scale :
        cross cp_async_producer_type, cp_consumer_wgcnt,
              cp_consumer_sparse_enable, cp_consumer_block_scaling_enable;
    // ---- FC-DEP-AX-06: producer x wgcnt x reuse ----
    // Reuse must not bypass the dependency in either domain.
    // ILLEGAL: B-reuse only exists for ws=1, and ws=1 implies 1WG
    // (c_ws_wg: wg_cnt==1 -> ws==0; c_b_keep_reuse: wg_cnt==1 -> b_reuse==0).
    // So any 2WG consumer with b_reuse_only / a_and_b cannot occur.
    cx_async_producer_with_reuse : cross cp_async_producer_type, cp_consumer_wgcnt, cp_consumer_reuse_profile {
        ignore_bins two_wg_with_b_reuse =
            binsof(cp_consumer_wgcnt.same_2wg) &&
            (binsof(cp_consumer_reuse_profile.b_reuse_only) ||
             binsof(cp_consumer_reuse_profile.a_and_b));
    }
    // ---- FC-DEP-AX-07: full resource-present x reuse closure ----
    // Superset cross of AX-05 and AX-06; same 2WG/B-reuse illegality applies.
    cx_async_full_closure : cross cp_async_producer_type, cp_consumer_wgcnt,
                            cp_consumer_sparse_enable,
                            cp_consumer_block_scaling_enable, cp_consumer_reuse_profile {
        ignore_bins two_wg_with_b_reuse =
            binsof(cp_consumer_wgcnt.same_2wg) &&
            (binsof(cp_consumer_reuse_profile.b_reuse_only) ||
             binsof(cp_consumer_reuse_profile.a_and_b));
    }
endgroup : cg_dep_async_to_umma

// UMMA -> MBSHIFT hazards (matrixA WAR / matrixD RAW vectors)
covergroup cg_dep_umma_to_mbshift;
    option.per_instance = 1;

    cp_umma_mbshift_hazard_type : coverpoint umma_mbshift_hazard_type {
        bins matrix_d_raw = {0};
        bins matrix_a_war = {1};
    }
    // overlap profile between the MBSHIFT 8-col window and the UMMA window
    // holding it. classify_range_overlap() yields four profiles and the two windows
    // have different widths (UMMA = N columns, MBSHIFT = 8), so containment is
    // genuinely reachable on either side. -1 = no overlap (not sampled).
    // 0=exact 1=producer(UMMA)_contained 2=consumer(MBSHIFT)_contained 3=partial
    cp_umma_mbshift_overlap_profile : coverpoint umma_mbshift_overlap_profile iff (umma_mbshift_overlap_profile >= 0) {
        bins exact_same_range     = {0};
        bins umma_contained       = {1};   // UMMA window inside the MBSHIFT one
        bins mbshift_contained    = {2};   // MBSHIFT window inside the UMMA one
        bins partial_edge_overlap = {3};
    }
    cp_umma_mbshift_wgcnt_pair : coverpoint umma_mbshift_wgcnt {
        bins same_1wg = {0};
        bins same_2wg = {1};
    }
    // representative legal MBSHIFT start columns (FC-DEP-UM-04): column 0 is a
    // legal start, 256 is the middle, 504 is the max legal start that still
    // fits an 8-column window. 3 collects every other column.
    cp_umma_mbshift_address_class : coverpoint umma_mbshift_address_class {
        bins column_0_start   = {0};   // column 0
        bins column_256_start = {1};   // column 256
        bins column_504_start = {2};   // column 504 (max legal 8-col start)
        bins other_column      = {3};   // other columns
    }
    // WHICH tracking entry is holding the MBSHIFT. The D-write and A-read
    // vectors are 3-deep shift registers, so being blocked by entry 0 (a fresh
    // UMMA) and by entry 2 (a nearly retired one) exercise different retire
    // timing of the same compare. Crossed with the hazard kind below.
    cp_blocking_entry : coverpoint umma_mbshift_blocking_entry {
        bins tracking_entry_0 = {0};
        bins tracking_entry_1 = {1};
        bins tracking_entry_2 = {2};
    }
    // D width of the blocking UMMA (drives the compared window size)
    cp_producer_window_width : coverpoint umma_mbshift_producer_width_class {
        bins width_8_columns    = {0};   // 8 columns
        bins width_16_to_63_columns = {1};
        bins width_64_to_255_columns = {2};
        bins width_256_columns  = {3};
    }
    cx_hazard_type_with_overlap : cross cp_umma_mbshift_hazard_type, cp_umma_mbshift_overlap_profile;
    cx_hazard_type_with_wgcnt : cross cp_umma_mbshift_hazard_type, cp_umma_mbshift_wgcnt_pair;
    cx_hazard_type_overlap_address : cross cp_umma_mbshift_hazard_type, cp_umma_mbshift_overlap_profile, cp_umma_mbshift_address_class;
    // blocking source closure: which entry held it, for which hazard, with what
    // overlap profile and what producer width
    cx_hazard_blocking_entry : cross cp_umma_mbshift_hazard_type, cp_blocking_entry;
    cx_blocking_entry_overlap : cross cp_blocking_entry, cp_umma_mbshift_overlap_profile;
    cx_hazard_blocking_entry_overlap : cross cp_umma_mbshift_hazard_type, cp_blocking_entry, cp_umma_mbshift_overlap_profile;
    cx_hazard_producer_width : cross cp_umma_mbshift_hazard_type, cp_producer_window_width;
endgroup : cg_dep_umma_to_mbshift

// MBSHIFT -> LDLSTMB.4x256b write-stage association
covergroup cg_dep_mbshift_to_ldlstmb;
    option.per_instance = 1;

    // Sequence shape of the MBSHIFT -> LDLSTMB.4x256b association, classified on
    // the accepting 4x256b LDLSTMB. Each bin is one concrete instruction stream:
    //   direct_alternation      : S -> L4 -> S -> L4            (one-to-one)
    //   multiple_pair_batch     : S -> L4 -> L4 -> L4           (one-to-many batch)
    //   diff_wg_interleaved     : S(wgA) -> L4(wgB)             (foreign domain)
    //   non_4x256_between       : S -> L4 -> Lx -> L4           (Lx never consumes)
    // where S = MBSHIFT, L4 = LDLSTMB with shape==SHAPE_4X256B, Lx = any other
    // LDLSTMB shape.
    cp_mbshift_ldlstmb_pattern : coverpoint mbshift_ldlstmb_pattern {
        bins direct_alternation        = {0};
        bins multiple_pair_batch       = {1};
        bins different_wgcnt_interleaved = {2};
        bins non_4x256b_between        = {3};
    }
    // wgcnt domain of the association. diff_wgcnt is a real target here: it
    // proves the per-domain 4x256b counters stay independent, so a foreign-domain
    // LDLSTMB neither consumes nor disturbs this domain's association.
    cp_mbshift_ldlstmb_wgcnt : coverpoint mbshift_ldlstmb_wgcnt {
        bins same_1wg      = {0};
        bins same_2wg      = {1};
        bins different_wgcnt = {2};
    }
    // FC-DEP-ML-03: every pattern in every wgcnt domain
    cx_mbshift_ldlstmb_pattern_with_wgcnt :
        cross cp_mbshift_ldlstmb_pattern, cp_mbshift_ldlstmb_wgcnt {
        // "one-to-one alternation" and "foreign domain" are contradictory: an
        // alternating pair is by definition built from the same domain
        ignore_bins alternating_from_foreign_domain =
            binsof(cp_mbshift_ldlstmb_wgcnt.different_wgcnt) &&
            binsof(cp_mbshift_ldlstmb_pattern.direct_alternation);
    }
endgroup : cg_dep_mbshift_to_ldlstmb

// #############################################################################
// # Section 2.11: covergroup - TEMBAR barrier (cov_tembar)
// #############################################################################

covergroup cg_tembar_behavior;
    option.per_instance = 1;

    // Barrier domain. ppu_mma_ctrl only covers the 1WG TEMBAR: the 2WG barrier
    // additionally requires both PPUs' tcmbar_done and is arbitrated in
    // dppu_mma_ctrl, so it is out of scope here. The bin is kept as ignore so
    // the intent is explicit rather than silently missing.
    cp_tembar_wgcnt : coverpoint tembar_wgcnt {
        bins tembar_1wg = {0};
        ignore_bins tembar_2wg_out_of_scope = {1};
    }
    // profile of earlier async instructions in the same domain
    // bit0=umma bit1=mbshift bit2=ldlstmb (monitor accumulates)
    cp_prior_profile : coverpoint tembar_pending_profile {
        bins umma_only       = {3'b001};
        bins mbshift_only    = {3'b010};
        bins ldlstmb_only    = {3'b100};
        bins umma_mbshift    = {3'b011};
        bins umma_ldlstmb    = {3'b101};
        bins mbshift_ldlstmb = {3'b110};
        bins all_three       = {3'b111};
    }
    // FC-TMB-06: every prior profile in the (only) 1WG domain.
    cx_tembar_wgcnt_profile : cross cp_tembar_wgcnt, cp_prior_profile;
    // which type completed LAST (release-determining completion)
    // 0=umma 1=mbshift 2=ldlstmb
    cp_last_completed : coverpoint tembar_last_completed_type {
        bins umma_completes_last    = {0};
        bins mbshift_completes_last = {1};
        bins ldlstmb_completes_last = {2};
    }
    cx_profile_last_completed : cross cp_prior_profile, cp_last_completed {
        // last-completed type must be present in the profile
        ignore_bins umma_absent = (binsof(cp_last_completed.umma_completes_last) && binsof(cp_prior_profile.mbshift_only)) || (binsof(cp_last_completed.umma_completes_last) && binsof(cp_prior_profile.ldlstmb_only)) || (binsof(cp_last_completed.umma_completes_last) && binsof(cp_prior_profile.mbshift_ldlstmb));
        ignore_bins mbshift_absent = (binsof(cp_last_completed.mbshift_completes_last) && binsof(cp_prior_profile.umma_only)) || (binsof(cp_last_completed.mbshift_completes_last) && binsof(cp_prior_profile.ldlstmb_only)) || (binsof(cp_last_completed.mbshift_completes_last) && binsof(cp_prior_profile.umma_ldlstmb));
        ignore_bins ldlstmb_absent = (binsof(cp_last_completed.ldlstmb_completes_last) && binsof(cp_prior_profile.umma_only)) || (binsof(cp_last_completed.ldlstmb_completes_last) && binsof(cp_prior_profile.mbshift_only)) || (binsof(cp_last_completed.ldlstmb_completes_last) && binsof(cp_prior_profile.umma_mbshift));
    }
    // prior UMMA count (FC-TMB-05/09/10), sampled only for profiles containing
    // UMMA. The checkpoints name 1 and 3; a count of 2 also happens in practice,
    // so it gets its own bin instead of being dropped.
    cp_prior_umma_count : coverpoint tembar_pending_umma_count iff (tembar_pending_profile[0]) {
        bins one_prior_umma   = {1};
        bins two_prior_ummas  = {2};
        bins three_prior_ummas = {3};
    }
    // FC-TMB-09: UMMA count for every UMMA-containing profile
    cx_profile_umma_count : cross cp_prior_profile, cp_prior_umma_count {
        // profiles without UMMA cannot carry a UMMA count
        ignore_bins no_umma_in_profile =
            binsof(cp_prior_profile.mbshift_only) ||
            binsof(cp_prior_profile.ldlstmb_only) ||
            binsof(cp_prior_profile.mbshift_ldlstmb);
    }
endgroup : cg_tembar_behavior

// #############################################################################
// # Section 2.12: covergroup - PPU2Peer requests (cov_ppu2peer)
// #############################################################################

// PPU2Peer / remote-B dependency.
// Reworked: the checkpoint's original "peer request count" is not what the RTL
// exposes in a usable way. What it does expose is the actual stall: an M/N-split
// uop cannot issue until the B data it needs has arrived from the peer PPU.
//
// Two things are covered here, because they answer different questions:
//   (a) how starved a pending uop is  -> cp_remote_b_pending_groups, gated on
//       remote_b_uop_pending so the distribution is over *pending* uops only;
//   (b) whether every remote uop position of an instruction was observed
//       pending at least once -> cp_remote_uop_id. The remote uop id is the
//       uop's position inside the instruction (gc_ppu_mma_uop_split_ctrl:
//       d0_n_cnt runs 0..n_size_adj-1, n_size_adj = n_size>>1 for D modes), so
//       the reachable range is 0..N/2-1 and depends on N; the bins group it
//       into the low/middle/high thirds plus an exact-value bucket so a sweep
//       of N shows that later positions are reached too, not only uop 0.
covergroup cg_umma_ppu2peer_req;
    option.per_instance = 1;

    // d-mode of the pending uop. Only D2x2F / D4x1H / D4x1F split M or N across
    // the two PPUs, so only they can need peer B; the S modes never do.
    dmode_cp : coverpoint remote_b_dmode_class {
        bins d2x2f = {0};
        bins d4x1h = {1};
        bins d4x1f = {2};
    }
    // How many B groups short this uop is: dense needs 2 entries, sparse 4.
    // Only meaningful while the uop is pending, hence the iff. The value is
    // ack_size - remote_b_buffer_data_cnt with ack_size in {2,4} and the
    // compare that defines "pending" being cnt < ack_size, so 1..4 are the
    // reachable shortfalls; >=5 cannot occur and is ignored rather than
    // reported as a hole.
    cp_remote_b_pending_groups : coverpoint remote_b_pending_group_count
                                 iff (remote_b_uop_pending) {
        bins one_group_short  = {1};
        bins dense_two_short  = {2};
        bins three_groups_short = {3};
        bins sparse_four_short  = {4};
        ignore_bins more_than_four = {[5:$]};
    }
    // Only uops that are actually pending on B are of interest.
    cp_remote_b_pending : coverpoint remote_b_uop_pending {
        bins pending     = {1'b1};
        bins not_pending = {1'b0};
    }
    // Position of the pending uop inside its instruction: one bin per id.
    // gc_ppu_mma_uop_split_ctrl counts d0_n_cnt 0..n_size_adj-1, and for the
    // M/N-split D modes n_size_adj = n_size>>1, so the remote uop id covers
    // 0..N/2-1 (N = 16/32/64/128/256 -> 0..7/15/31/63/127). Every one of those
    // positions has to be seen pending at least once, so this is an explicit
    // bin per value rather than a coarse bucket. n_size is the encoded field
    // (1..32 = N/8), which is why the small-N tests populate the low bins and
    // the large-N tests reach the high ones.
    cp_remote_uop_id : coverpoint uop_issue_remote_uop_id_q
                       iff (remote_b_uop_pending) {
        bins id[] = {[0:63]};
        bins id_high[] = {[64:127]};
    }
    // Same position, relative to the instruction's last uop, so a given N can
    // be checked without every N contributing to the absolute bins above.
    // 0 = first uop, 1 = second, 2 = last-but-one, 3 = last.
    cp_remote_uop_id_relative : coverpoint remote_uop_id_relative
                                iff (remote_b_uop_pending) {
        bins first        = {0};
        bins second       = {1};
        bins last_but_one = {2};
        bins last         = {3};
        bins middle       = {4};   // everything strictly between
    }
    // A uop pending on B, in a given d-mode, short by a given number of groups.
    cx_dmode_pending_groups : cross dmode_cp, cp_remote_b_pending_groups;
    // Every remote uop position of a pending instruction, per d-mode.
    cx_dmode_uop_id : cross dmode_cp, cp_remote_uop_id;
endgroup : cg_umma_ppu2peer_req

    cg_ldlstmb_decode u_cg_ldlstmb_decode = new();
    cg_mbshift_decode u_cg_mbshift_decode = new();
    cg_tembar_decode u_cg_tembar_decode = new();
    cg_umma_field_decode u_cg_umma_field_decode = new();
    cg_umma_operand_mb_addr u_cg_umma_operand_mb_addr = new();
    cg_umma_mask_raw u_cg_umma_mask_raw = new();
    cg_umma_cmask_calc u_cg_umma_cmask_calc = new();
    cg_umma_mode_mapping u_cg_umma_mode_mapping = new();
    // source read
    cg_umma_a_read u_cg_umma_a_read = new();
    cg_umma_b_type_trans u_cg_umma_b_type_trans = new();
    cg_umma_b_swizzle u_cg_umma_b_swizzle = new();
    cg_umma_b_decompress u_cg_umma_b_decompress = new();
    cg_umma_b_shift u_cg_umma_b_shift = new();
    cg_umma_b_read u_cg_umma_b_read = new();
    cg_umma_b_quadrant u_cg_umma_b_quadrant = new();
    cg_umma_b_alloc_config u_cg_umma_b_alloc_config = new();
    cg_umma_b_first_write u_cg_umma_b_first_write = new();
    cg_umma_b_column u_cg_umma_b_column = new();
    // b rsrc / keep reuse
    cg_umma_b_rsrc u_cg_umma_b_rsrc = new();
    cg_umma_b_subbuf u_cg_umma_b_subbuf = new();
    cg_umma_b_instr_reuse_chain u_cg_umma_b_instr_reuse_chain = new();
    cg_b_reuse_hit_chain u_cg_b_reuse_hit_chain = new();
    cg_b_maxshift_reuse u_cg_b_maxshift_reuse = new();
    cg_umma_a_keep_reuse u_cg_umma_a_keep_reuse = new();
    cg_umma_a_resource_miss u_cg_umma_a_resource_miss = new();
    cg_umma_a_resource_chain u_cg_umma_a_resource_chain = new();
    cg_umma_a_keep_only u_cg_a_keep_only = new();
    cg_b_keep_clear_conditions u_cg_b_keep_clear_conditions = new();
    cg_b_clear_conditions_by_seen_buf u_cg_b_clear_conditions_by_seen_buf = new();
    cg_b_reuse_addr_evidence u_cg_b_reuse_addr_evidence = new();
    cg_b_subbuf_wrap u_cg_b_subbuf_wrap = new();
    cg_b_buf_switch_reuse u_cg_b_buf_switch_reuse = new();
    cg_b_dmode_buf_sel u_cg_b_dmode_buf_sel = new();
    cg_b_dmode_transition u_cg_b_dmode_transition = new();
    cg_b_reuse_distance u_cg_b_reuse_distance = new();
    cg_umma_b_keep_reuse u_cg_umma_b_keep_reuse = new();
    cg_umma_ab_reuse u_cg_umma_ab_reuse = new();
    // ls arb / sfb / uop
    cg_ls_req_arbitration u_cg_ls_req_arbitration = new();
    cg_sfb_set_id u_cg_sfb_set_id = new();
    cg_umma_sfb_rsrc u_cg_umma_sfb_rsrc = new();
    cg_sfb_issue_order u_cg_sfb_issue_order = new();
    cg_umma_sfb_uop_use u_cg_umma_sfb_uop_use = new();
    cg_umma_sfb_set_use u_cg_umma_sfb_set_use = new();
    cg_umma_uop_issue u_cg_umma_uop_issue = new();
    cg_umma_uop_arbitration u_cg_umma_uop_arbitration = new();
    // dependency / tembar / p2p
    cg_dep_umma_to_umma u_cg_dep_umma_to_umma = new();
    // instruction-level D-RAW view (overlap profile + dmode pair), sampled on
    // the umma_instr_valid edge from the entry shadow table
    cg_dep_umma_to_umma_instr u_cg_dep_umma_to_umma_instr = new();
    cg_dep_async_to_umma u_cg_dep_async_to_umma = new();
    cg_dep_umma_to_mbshift u_cg_dep_umma_to_mbshift = new();
    cg_dep_mbshift_to_ldlstmb u_cg_dep_mbshift_to_ldlstmb = new();
    cg_tembar_behavior u_cg_tembar_behavior = new();
    cg_umma_ppu2peer_req u_cg_umma_ppu2peer_req = new();


    // Validate ownership at the request edge, before indexing the table.
    // Same-entry realloc is not skipped: an entry clears only at its last
    // uop issue, after all of its resource requests are done (RTL fact).
    function automatic bit a_read_entry_ok(input logic [1:0] entry_id);
        if ($isunknown(entry_id) || (entry_id >= 2'd3)) return 1'b0;
        if (umma_entry_cov[entry_id].valid !== 1'b1) return 1'b0;
        return 1'b1;
    endfunction

    // Each valid QPPU MB request carries its own entry and observed fields.
    function automatic void sample_a_mb_req(input ppu2qppu_req_umma_a_t pkt);
        if (a_read_entry_ok(pkt.entry_id)) begin
            if (umma_entry_cov[pkt.entry_id].instr_info.aloc === 1'b1)
                u_cg_umma_a_read.sample(umma_entry_cov[pkt.entry_id], 1'b0,
                                        '0, pkt.is_half, pkt.mb_address,
                                        '0, '0, '0);
        end
    endfunction

    // Sample once when the activity interval ends at idle. Clearing the
    // flags also prevents repeated samples while idle remains asserted.
    // Assumption: umma_instr_valid_i is not asserted while idle is high.
    always @(posedge clk) begin
        if (!reset_) begin
            seen_a_keep  <= 1'b0;
            seen_a_reuse <= 1'b0;
        end else if (ppu_mma_idle) begin
            if (seen_a_keep && !seen_a_reuse)
                u_cg_a_keep_only.sample();
            seen_a_keep  <= 1'b0;
            seen_a_reuse <= 1'b0;
        end else if (umma_instr_valid_i) begin
            seen_a_keep  <= seen_a_keep  | umma_instr_bundle_i.g_umma.a_keep;
            seen_a_reuse <= seen_a_reuse | umma_instr_bundle_i.g_umma.a_reuse;
        end
    end

    // B chain predecessor follows actual B-controller D0 decision order.
    always @(posedge clk) begin
        if (!reset_) begin
            b_chain_prev_instr <= '0;
            b_chain_prev_valid <= 1'b0;
            b_chain_prev_wg_cnt <= 1'b0;
            b_chain_prev_dmode <= '0;
            b_chain_prev_p_buf_sel <= '0;
            b_instr_chain_len <= '0;
        end else if (b_d0_entry_ok) begin
            if (b_instr_chain_match)
                b_instr_chain_len <= b_instr_chain_len + 1'b1;
            else if (b_d0_instr_info.b_keep === 1'b1)
                b_instr_chain_len <= 64'd1;
            else
                b_instr_chain_len <= 64'd0;
            b_chain_prev_instr <= b_d0_instr_info;
            b_chain_prev_wg_cnt <= b_d0_common.wg_cnt;
            b_chain_prev_dmode <= b_d0_dmode;
            b_chain_prev_p_buf_sel <= b_instr_p_buf_sel;
            b_chain_prev_valid <= 1'b1;
        end
    end

    always @(posedge clk) begin
        if (!reset_) begin
            b_reuse_tracking <= 1'b0;
            b_reuse_seen_bufs <= '0;
        end else if (b_d0_entry_ok) begin
            if ($isunknown({b_d0_instr_info.b_buf_sel,b_d0_instr_info.b_reuse,b_instr_p_buf_sel})) begin
                b_reuse_tracking <= 1'b0;
                b_reuse_seen_bufs <= '0;
            end else if ((b_d0_instr_info.b_reuse === 1'b1) &&
                         $isunknown(b_chain_reuse_hits[b_instr_p_buf_sel])) begin
                b_reuse_tracking <= 1'b0;
                b_reuse_seen_bufs <= '0;
            end else if ((b_d0_instr_info.b_reuse === 1'b1) &&
                         (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b0)) begin
                b_reuse_tracking <= 1'b0;
                b_reuse_seen_bufs <= '0;
            end else if (b_reuse_tracking ||
                         ((b_d0_instr_info.b_reuse === 1'b1) &&
                          (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b1))) begin
                b_reuse_tracking <= 1'b1;
                b_reuse_seen_bufs[b_instr_p_buf_sel] <= 1'b1;
            end
        end
    end

    // Clear-reason sampling, independent of the reuse-hit/miss chain.
    // The bins describe d0_b_buffer_keep_clear, which the RTL asserts on a
    // d_mode / sub-buffer / ws+n_size / ws+sparse change whether or not the
    // instruction also carries b_reuse. Sampling only inside the reuse-miss
    // branch both under-covered the reasons and never reached logical b1,
    // because a miss requires b_reuse=1 on the buffer being switched to.
    always @(posedge clk) begin
        if (!reset_) begin
            // nothing to reset beyond the shared history above
        end else if ((b_d0_entry_ok === 1'b1) &&
                     (b_chain_prev_valid === 1'b1) &&
                     (b_keep_clear !== 8'b0)) begin
            u_cg_b_keep_clear_conditions.sample();
            for (int b = 0; b < 4; b++) begin
                if (b_reuse_seen_bufs[b] === 1'b1) begin
                    b_buffer_clear_condition = b;
                    u_cg_b_clear_conditions_by_seen_buf.sample();
                end
            end
        end
    end

    // Sample the count before processing the current reuse-hit instruction.
    // Nonzero keep_clear invalidates tracked keeps. A new keep restarts the
    // selected buffer's interval; only other-buffer instructions increment it.
    always @(posedge clk) begin
        if (!reset_) begin
            b_other_buf_count_valid <= '0;
            for (int b = 0; b < 4; b++) b_other_buf_count[b] <= '0;
        end else if (b_d0_entry_ok) begin
            if (!$isunknown(b_instr_p_buf_sel) &&
                (b_d0_instr_info.b_reuse === 1'b1) &&
                (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b1) &&
                (b_other_buf_count_valid[b_instr_p_buf_sel] === 1'b1) &&
                (b_other_buf_count[b_instr_p_buf_sel] != 0))
                u_cg_b_reuse_distance.sample();

            if ($isunknown({b_instr_p_buf_sel,
                            b_d0_instr_info.b_keep, b_keep_clear})) begin
                b_other_buf_count_valid <= '0;
                for (int b = 0; b < 4; b++) b_other_buf_count[b] <= '0;
            end else begin
                for (int b = 0; b < 4; b++) begin
                    if ((b_d0_instr_info.b_keep === 1'b1) &&
                        (b_instr_p_buf_sel == b)) begin
                        b_other_buf_count_valid[b] <= 1'b1;
                        b_other_buf_count[b] <= 0;
                    end else if (b_keep_clear != 8'b0) begin
                        b_other_buf_count_valid[b] <= 1'b0;
                        b_other_buf_count[b] <= 0;
                    end else if (b_other_buf_count_valid[b] &&
                                 (b_instr_p_buf_sel != b)) begin
                        b_other_buf_count[b] <= b_other_buf_count[b] + 1'b1;
                    end
                end
            end
        end
    end

    // ---- sampling dispatch at the event dictionary call sites ----
    // (events are one-cycle pulses; groups sample on the cycle they fire)
    always @(posedge clk) begin
        if (reset_) begin
            if (b_d0_entry_ok === 1'b1)
                u_cg_umma_b_keep_reuse.sample();
            if ((b_d0_entry_ok === 1'b1) && b_instr_chain_match) begin
                u_cg_umma_b_instr_reuse_chain.sample();
                u_cg_b_reuse_hit_chain.sample();
            end
            // Count instruction reuse on raw valid; do not treat an RTL hit
            // that fails the monitor's chain comparison as zero reuses.
            if ((b_d0_entry_ok === 1'b1) &&
                (b_d0_common.wg_cnt === 1'b0) &&
                (b_d0_instr_info.ws === 1'b1) &&
                !$isunknown({b_d0_instr_info.max_shift,b_d0_instr_info.b_buf_sel,b_d0_instr_info.b_reuse}) &&
                ((b_d0_instr_info.b_reuse === 1'b0) ||
                 b_instr_chain_match ||
                 (b_chain_reuse_hits[b_instr_p_buf_sel] === 1'b0)))
                u_cg_b_maxshift_reuse.sample();
            // Sample every valid UMMA instruction, not valid & taken.
            // No reuse-hit, keep, or dmode-transition qualification.
            if (umma_instr_valid_i === 1'b1)
                u_cg_b_dmode_buf_sel.sample();
            if ((b_d0_entry_ok === 1'b1) && b_buf_switch_reuse_match)
                u_cg_b_buf_switch_reuse.sample();
            // Every valid dual-reuse instruction, using same-cycle RTL hits.
            if ((b_d0_entry_ok === 1'b1) &&
                (b_d0_instr_info.a_reuse === 1'b1) &&
                (b_d0_instr_info.b_reuse === 1'b1) &&
                !$isunknown(b_d0_instr_info.b_buf_sel))
                u_cg_umma_ab_reuse.sample();
            // Covers dmode transitions only, not last-column/head restart.
            if ((b_d0_entry_ok === 1'b1) &&
                (b_chain_prev_valid === 1'b1) &&
                !$isunknown({b_chain_prev_dmode,b_d0_dmode,b_d0_instr_info.b_buf_sel}) &&
                (b_chain_prev_dmode != b_d0_dmode))
                u_cg_b_dmode_transition.sample();
            // maxShift / columnShift are instruction fields; sample on
            // instruction valid even when reuse suppresses a B LS request.
            // This cross does not depend on mask_en.
            if ((umma_instr_valid_i === 1'b1) &&
                (umma_instr_common_info_i.wg_cnt === 1'b0) &&
                (umma_instr_bundle_i.g_umma.ws === 1'b1)) begin
                u_cg_umma_b_shift.sample();
            end
            if (ev_umma_accept || ev_ldlstmb_accept || ev_mbshift_accept || ev_tembar_accept) begin
                // classify opcode for the matching decode group
                if (ev_ldlstmb_accept) u_cg_ldlstmb_decode.sample();
                if (ev_mbshift_accept) u_cg_mbshift_decode.sample();
                if (ev_tembar_accept)  u_cg_tembar_decode.sample();
                if (ev_umma_accept) begin
                    u_cg_umma_field_decode.sample();
                    u_cg_umma_mode_mapping.sample();
                    u_cg_umma_mask_raw.sample();
                // cmask derived observations (descriptor decode proxy)
                cmask_sub_id      = (inst_dec.m_size == 4'd8) ? 0 :
                                    (inst_dec.m_size == 4'd4) ? ((inst_dec.sfa_id > 0) ? inst_dec.sfa_id : 0) :
                                    (inst_dec.m_size == 4'd2) ? inst_dec.sfa_id : 0;
                cmask_non_mask    = inst_dec.mask_data[39];
                cmask_start_atom  = inst_dec.mask_data[40];
                cmask_masked_sz   = inst_dec.mask_data[7:0];
                cmask_nonmasked_sz= inst_dec.mask_data[15:8];
                cmask_start_off   = inst_dec.mask_data[23:16];
                cmask_result_class  = (inst_dec.mask_data == '0) ? 0 :
                                    (inst_dec.mask_data == '1) ? 1 :
                                    ($countones(inst_dec.mask_data ^ {inst_dec.mask_data[126:0], 1'b0}) <= 2) ? 2 : 3;
                    u_cg_umma_cmask_calc.sample();
                    // operand MB address: cycle meta/sfa/sfb/d with their
                    // legal presence (meta sp=1, sfa/sfb bs!=0, d always)
                    for (int op = 0; op < 4; op++) begin
                        case (op)
                            0: begin
                                if (inst_dec.sp) begin
                                    operand_selection = 0;
                                    operand_lane = inst_dec.meta_mb_addr[31:16];
                                    operand_col  = inst_dec.meta_mb_addr[15:0];
                                    u_cg_umma_operand_mb_addr.sample();
                                end
                            end
                            1: begin
                                if (inst_dec.bs != 0) begin
                                    operand_selection = 1;
                                    operand_lane = inst_dec.sfa_mb_addr[31:16];
                                    operand_col  = inst_dec.sfa_mb_addr[15:0];
                                    u_cg_umma_operand_mb_addr.sample();
                                end
                            end
                            2: begin
                                if (inst_dec.bs != 0) begin
                                    operand_selection = 2;
                                    operand_lane = inst_dec.sfb_mb_addr[31:16];
                                    operand_col  = inst_dec.sfb_mb_addr[15:0];
                                    u_cg_umma_operand_mb_addr.sample();
                                end
                            end
                            3: begin
                                operand_selection = 3;
                                operand_lane = inst_dec.d_mb_addr[31:16];
                                operand_col  = inst_dec.d_mb_addr[15:0];
                                u_cg_umma_operand_mb_addr.sample();
                            end
                        endcase
                    end
                // keep/reuse observations at accept: RTL reuse state from
                // the entryId-indexed snapshot latched on the accept cycle
                // B reuse verdict is sampled on its owner-aligned D0 event.
                a_resource_combination   = {1'b0, (inst_dec.bs != 2'd0), inst_dec.sp};
                dependency_gate_active     = (|one_wg_a_rd_d_vec) || (|one_wg_d_wr_d_vec) ||
                                     (|two_wg_a_rd_d_vec) || (|two_wg_d_wr_d_vec);
                    // A/B keep-reuse groups sample the decode pair + RTL hits
                    a_reuse_hit = umma_entry_cov[umma_accept_entry_id_q].a_reuse_hit;
                    a_resource_set_id    = umma_entry_cov[umma_accept_entry_id_q].a_set_id;
                    // B reuse hit is not an accept-cycle observation.
                    u_cg_umma_a_keep_reuse.sample();
                    if ((inst_dec.a_reuse === 1'b1) && (a_reuse_hit === 1'b1)) begin
                        a_chain_resource = 2'd0;
                        a_resource_chain_length = a_reuse_chain_len;
                        u_cg_umma_a_resource_chain.sample();
                        if (inst_dec.sp === 1'b1) begin
                            a_chain_resource = 2'd1;
                            a_resource_chain_length = meta_reuse_chain_len;
                            u_cg_umma_a_resource_chain.sample();
                        end
                        if (inst_dec.bs != 2'd0) begin
                            a_chain_resource = 2'd2;
                            a_resource_chain_length = sfa_reuse_chain_len;
                            u_cg_umma_a_resource_chain.sample();
                        end
                    end
                    if ((inst_dec.a_reuse === 1'b1) && (a_reuse_hit === 1'b0)) begin
                        a_missed_resource = 2'd0;
                        u_cg_umma_a_resource_miss.sample();
                        if (inst_dec.sp === 1'b1) begin
                            a_missed_resource = 2'd1;
                            u_cg_umma_a_resource_miss.sample();
                        end
                        if (inst_dec.bs != 2'd0) begin
                            a_missed_resource = 2'd2;
                            u_cg_umma_a_resource_miss.sample();
                        end
                    end
                    // B keep/reuse is sampled on the owner-aligned D0 event.
                end
            end

            // LS and MB requests can belong to different entries in the
            // same cycle. Sample each path directly on its own valid.
            if ((ppu2l1lstx_rd_a_ldlstmb_req_valid === 1'b1) &&
                (ppu2l1lstx_rd_a_ldlstmb_req_pkt.client === 1'b0) &&
                a_read_entry_ok(ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id)) begin
                if (umma_entry_cov[ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id].instr_info.aloc === 1'b0) begin
                    u_cg_umma_a_read.sample(
                        umma_entry_cov[ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id],
                        1'b1,
                        ppu2l1lstx_rd_a_ldlstmb_req_pkt.qppu_mask,
                        ((umma_entry_cov[ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id].dmode == DMODE_S4X1H) ||
                         (umma_entry_cov[ppu2l1lstx_rd_a_ldlstmb_req_pkt.entry_id].dmode == DMODE_D4X1H)),
                        '0,
                        ppu2l1lstx_rd_a_ldlstmb_req_pkt.base_address,
                        ppu2l1lstx_rd_a_ldlstmb_req_pkt.swizzle_mode,
                        ppu2l1lstx_rd_a_ldlstmb_req_pkt.trans_index);
                end
            end
            if (ppu2qppu_0_req_umma_a_valid === 1'b1)
                sample_a_mb_req(ppu2qppu_0_req_umma_a_pkt);
            if (ppu2qppu_1_req_umma_a_valid === 1'b1)
                sample_a_mb_req(ppu2qppu_1_req_umma_a_pkt);
            if (ppu2qppu_2_req_umma_a_valid === 1'b1)
                sample_a_mb_req(ppu2qppu_2_req_umma_a_pkt);
            if (ppu2qppu_3_req_umma_a_valid === 1'b1)
                sample_a_mb_req(ppu2qppu_3_req_umma_a_pkt);

            // Sample B instruction fields on the raw request valid cycle;
            // taken is not a handshake for this interface.
            if ((ppu2l1lstx_rd_b_req_valid === 1'b1) &&
                !$isunknown(ppu2l1lstx_rd_b_req_pkt.entry_id) &&
                (ppu2l1lstx_rd_b_req_pkt.entry_id < 3)) begin
                if (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].valid === 1'b1) begin
                    u_cg_umma_b_type_trans.sample(
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].instr_info);
                    u_cg_umma_b_swizzle.sample(
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].instr_info.b_ls_desc[63:61]);
                    u_cg_umma_b_decompress.sample(
                        umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].instr_info,
                        ppu2l1lstx_rd_b_req_pkt.decompress);
                end
            end
            // Column IDs are direct write addresses; no owner lookup needed.
            if ((ppu2l1lstx_rd_b_req_wr_valid === 1'b1) &&
                ((ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) ||
                 (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1)))
                u_cg_umma_b_column.sample();

            // The debug write signals and B request entry_id are aligned.
            // valid alone defines the event; no taken handshake or edge dedup.
            if ((ppu2l1lstx_rd_b_req_wr_valid === 1'b1) &&
                !$isunknown(ppu2l1lstx_rd_b_req_pkt.entry_id) &&
                (ppu2l1lstx_rd_b_req_pkt.entry_id < 3) &&
                ((ppu2l1lstx_rd_b_req_is_normal_flag === 1'b1) ||
                 (ppu2l1lstx_rd_b_req_is_shift_flag === 1'b1))) begin
                if (umma_entry_cov[ppu2l1lstx_rd_b_req_pkt.entry_id].valid === 1'b1) begin
                    u_cg_umma_b_quadrant.sample();
                    u_cg_umma_b_alloc_config.sample();
                    u_cg_umma_b_first_write.sample();
                end
            end
            if (ev_b_req) begin
                // B-read observations: owner = the entry id locked on the
                // raw B request cycle (== RTL d2_instr_entry_id at the pop).
                inst_dec_t b_d;
                b_d = umma_entry_cov[b_req_entry_id_q].instr_info;
                b_ls_descriptor_address   = b_d.b_ls_desc[13:0];
                b_access_unit      = (b_d.kind == 3'd2) ? (b_d.b_trans ? 4 : 1) :
                                  (b_d.kind == 3'd1) ? (b_d.b_trans ? 2 : 1) : 1;
                u_cg_umma_b_read.sample();
            end
            // Sample b_p_buf_sel on the allocation push cycle.
            if (b_wr_push === 1'b1)
                u_cg_umma_b_subbuf.sample();
            if (ev_b_alloc) begin
                // B-alloc observations: owner = the entry id locked on
                // the raw b_wr_push cycle (the alloc push is issued from
                // the B-read pop that drives b_wr_push).
                inst_dec_t ba_d;
                ba_d = umma_entry_cov[b_req_entry_id_q].instr_info;
                b_unit_lanes      = (ba_d.kind == 3'd2) ? (ba_d.b_trans ? (ba_d.sp ? 8 : 4) : 1) :
                                    (ba_d.kind == 3'd1) ? (ba_d.b_trans ? 2 : 1) : 1;
                b_buffer_restart     = (prev_valid && ((prev_inst.ws != ba_d.ws) ||
                                     (prev_inst.b_buf_sel != ba_d.b_buf_sel) ||
                                     (prev_dmode != derived_dmode)));
                // inside ev_b_alloc the push of interest is the one that raised
                // this pulse, so no further gating is needed here
                if (1'b1) begin
                    if (prev_valid && prev_inst.ws == ba_d.ws &&
                        prev_inst.b_buf_sel == ba_d.b_buf_sel)
                        b_reuse_chain_class <= b_reuse_chain_class + 1;
                    else
                        b_reuse_chain_class <= 0;
                end
                u_cg_umma_b_rsrc.sample();
            end
            if ((ppu2qppu_0_req_umma_sfb_valid === 1'b1) &&
                !$isunknown(ppu2qppu_0_req_umma_sfb_pkt.set_id))
                u_cg_sfb_set_id.sample(ppu2qppu_0_req_umma_sfb_pkt.set_id);

            // Separate entries may both sample. A tie within one entry has no winner.
            for (int e = 0; e < 3; e++) begin
                if (local_sfb_first[e] ^ remote_sfb_first[e])
                    u_cg_sfb_issue_order.sample(remote_sfb_first[e], ppu_id_rtl);
            end

            if (ev_sfb_req) begin
                // SFB set/entry come from the actual SFB request packet, not
                // from the B write address: the packet carries the real set_id
                // and entry_id the allocator used, so these observations can be
                // trusted for set/entry closure. The packet is latched on the
                // raw request cycle, because ev_sfb_req is registered and the
                // wires already show the next request by the time it fires.
                sfb_set_id      = sfb_req_set_id_q;
                sfb_entry_index = sfb_req_entry_id_q;
                u_cg_umma_sfb_rsrc.sample();
                // Checkpoint R104/R105: SFB set column-window shape per set id,
                // and the column count of the busy set crossed with its set id.
                u_cg_umma_sfb_uop_use.sample(sfb_req_vector_q);
                u_cg_umma_sfb_set_use.sample(sfb_req_vector_q);
            end
            if (ev_uop_issue) begin
                // uop-issue observations (was hardcoded 0/0/0)
                // blocker: which operand source this uop last waited on.
                // Sampled from the source-read completion history of this
                // instruction: the blocker is the source whose read done
                // has NOT yet fired while its request is outstanding, in
                // priority a > b > meta > sfa > sfb; if all reads are done
                // or none outstanding the uop was not source-blocked (0).
                uop_blocking_source  = uop_blocker_calc(uop_issue_b_ack_pass_q,
                                                        uop_issue_peer_remote_pass_q,
                                                        uop_issue_sfb_pass_q,
                                                        uop_issue_wb_pass_q,
                                                        uop_issue_cmask_ready_q);
                // owner-aligned d-mode: the issued uop's own entry_id selects
                // the instruction that owns it, so a stale dmode_rtl from a
                // newer accept cannot be attributed to this uop.
                uop_owner_dmode_valid = umma_entry_cov[uop_issue_entry_id_q].valid;
                uop_owner_dmode = umma_dmode_e'(umma_entry_cov[uop_issue_entry_id_q].dmode);
                u_cg_umma_uop_issue.sample();
            end
            // cg_umma_uop_arbitration samples D0 directly on posedge clk.
            // ---- FC-DEP-UM: UMMA -> MBSHIFT hazard stall ----
            // Ground truth is depchk's own verdict: the MBSHIFT at the head of a
            // wg queue is blocked when one of its chk_pass signals is 0. Which
            // verdict failed selects the hazard kind, so no re-derivation of the
            // RTL compare is needed (and no phantom "no overlap" case can occur).
            if (um_stall_now_1wg | um_stall_now_2wg) begin
                begin : umma_mbshift_observation
                    logic [15:0] mbshift_start_column;
                    logic        matrix_d_write_blocked, matrix_a_read_blocked;
                    // Reset the entry and width for this stall.
                    umma_mbshift_blocking_entry = 0;
                    umma_mbshift_producer_width_class    = 0;
                    // the blocking domain decides which wg_cnt and which address
                    // is the real one; 0 is a LEGAL column, so never use it as a
                    // "no candidate" sentinel
                    if (um_stall_now_1wg) begin
                        mbshift_start_column  = mbshift_addr_1wg;
                        matrix_d_write_blocked = ~mbshift_1wg_raw_chk_pass;
                        matrix_a_read_blocked = ~mbshift_1wg_war_chk_pass;
                        umma_mbshift_wgcnt = 1'b0;
                    end
                    else begin
                        mbshift_start_column  = mbshift_addr_2wg;
                        matrix_d_write_blocked = ~mbshift_2wg_raw_chk_pass;
                        matrix_a_read_blocked = ~mbshift_2wg_war_chk_pass;
                        umma_mbshift_wgcnt = 1'b1;
                    end
                    // D-RAW takes priority when both verdicts failed (the RTL
                    // requires both checks to pass, so both failing is possible)
                    umma_mbshift_hazard_type = matrix_d_write_blocked ? 0 : 1;
                    // overlap profile of the MBSHIFT 8-col window against the
                    // UMMA window of the SAME wg domain that is holding it.
                    // The winning entry index and the producer's D width are
                    // recorded too: WHICH tracking entry holds the MBSHIFT is a
                    // distinct RTL path (fresh entry vs nearly-retired entry),
                    // so it must be crossed with the hazard kind.
                    begin : um_overlap_calc
                        int signed best, base;
                        int unsigned entry_window_width, best_entry_index;
                        best   = -1;
                        best_entry_index = 0;
                        for (int e = 0; e < 3; e++) begin
                            logic        entry_valid;
                            logic [15:0] entry_start_column;
                            logic [5:0]  entry_n_size;
                            if (um_stall_now_1wg) begin
                                entry_valid = one_wg_d_wr_vld_vec[e];
                                entry_start_column = one_wg_d_wr_vec[22*e +: 16];
                                entry_n_size = one_wg_d_wr_vec[22*e+16 +: 6];
                            end
                            else begin
                                entry_valid = two_wg_d_wr_vld_vec[e];
                                entry_start_column = two_wg_d_wr_vec[22*e +: 16];
                                entry_n_size = two_wg_d_wr_vec[22*e+16 +: 6];
                            end
                            if (matrix_d_write_blocked && entry_valid) begin
                                // depchk uses D high column = start + (n_size << 3) - 1.
                                entry_window_width = int'(entry_n_size) << 3;
                                if ((entry_window_width != 0) &&
                                    (entry_start_column <= (mbshift_start_column + 16'd7)) &&
                                    (mbshift_start_column < (entry_start_column + entry_window_width))) begin
                                    base = classify_range_overlap(entry_start_column, entry_window_width, mbshift_start_column, 8);
                                    if ((best < 0) || (base < best)) begin
                                        best   = base;
                                        best_entry_index = e;
                                        umma_mbshift_producer_width_class = (entry_n_size < 6'd2)  ? 0 :   // 8 cols
                                                          (entry_n_size < 6'd8)  ? 1 :   // 16..63
                                                          (entry_n_size < 6'd32) ? 2 :   // 64..255
                                                                              3;    // 256+
                                    end
                                end
                            end
                        end
                        // Only a matching A window can populate the matrix_a_war bin.
                        if (!matrix_d_write_blocked && matrix_a_read_blocked) begin
                            for (int e = 0; e < 3; e++) begin
                                logic        entry_valid;
                                logic [15:0] entry_start_column;
                                if (um_stall_now_1wg) begin
                                    entry_valid = one_wg_a_rd_vld_vec[e];
                                    entry_start_column = one_wg_a_rd_vec[16*e +: 16];
                                end
                                else begin
                                    entry_valid = two_wg_a_rd_vld_vec[e];
                                    entry_start_column = two_wg_a_rd_vec[16*e +: 16];
                                end
                                if (entry_valid &&
                                    (entry_start_column <= (mbshift_start_column + 16'd7)) &&
                                    (mbshift_start_column <= (entry_start_column + 16'd7))) begin
                                    base = classify_range_overlap(entry_start_column, 8, mbshift_start_column, 8);
                                    if ((best < 0) || (base < best)) begin
                                        best   = base;
                                        best_entry_index = e;
                                        umma_mbshift_producer_width_class = 0;   // A-read window is 8 cols
                                    end
                                end
                            end
                        end
                        umma_mbshift_overlap_profile     = best;
                        umma_mbshift_blocking_entry = best_entry_index;
                    end
                    // representative legal MBSHIFT start columns (FC-DEP-UM-04).
                    // The legal max start is 504 so the 8-column window fits.
                    umma_mbshift_address_class = (mbshift_start_column == 16'd0)   ? 0 :
                                      (mbshift_start_column == 16'd256) ? 1 :
                                      (mbshift_start_column == 16'd504) ? 2 : 3;
                end
                if (umma_mbshift_overlap_profile >= 0)
                    u_cg_dep_umma_to_mbshift.sample();
            end
            // ---- FC-DEP-ML: MBSHIFT -> LDLSTMB.4x256b association ----
            // Sampled in the SAME cycle the 4x256b LDLSTMB is accepted, and the
            // class comes from the same function that drives the history
            // register, so the reported pattern belongs to exactly this
            // instruction. Registering the event first would let a back-to-back
            // accept steal the previous instruction's classification.
            if (ev_ldlstmb_accept &&
                (ldlstmb_accept_shape_q == 3'h1)) begin
                mbshift_ldlstmb_pattern = mbshift_ldlstmb_class_now(
                    1'b1,
                    ldlstmb_accept_shape_q,
                    ldlstmb_accept_wgcnt_q,
                    (ml_pair_run_q == 0),
                    ml_last_was_mbshift_q,
                    ml_last_wg_q[0]);
                mbshift_ldlstmb_wgcnt   = ldlstmb_accept_wgcnt_q;
                u_cg_dep_mbshift_to_ldlstmb.sample();
            end
            // ---- FC-DEP-UU-01/05/06/07: UMMA->UMMA D-RAW stall ----
            // Real event: the RTL wb-conflict check blocked the candidate uop.
            // Classification: per in-flight wb entry, mirror the RTL compare
            // (8-column window + lane/is_half) and keep the strongest class
            // among overlapping entries. Skip unclassified stalls.
            if (ev_uu_wb_stall) begin
                begin : uop_stall_observation
                    int           cls, best;
                    logic [31:0]  cand_addr;
                    logic         cand_half;
                    logic         hit_v0, hit_v1;
                    best = -1;
                    hit_v0 = 1'b0;
                    hit_v1 = 1'b0;
                    // which stream (local/remote) stalled: local takes priority
                    // (a local stall is always a real D-RAW on this PPU)
                    if (blk_local) begin
                        cand_addr = uop_instr_local_d_mb_addr_flop;
                        cand_half = uop_instr_local_is_half_flop;
                    end
                    else begin
                        cand_addr = uop_instr_remote_d_mb_addr_flop;
                        cand_half = uop_instr_remote_is_half_flop;
                    end
                    for (int e = 0; e < 3; e++) begin
                        if (uop_wb_vld_0[e]) begin
                            cls = classify_uop_writeback_entry_overlap(
                                      uop_d_addr_vec_0[32*e +: 32],
                                      uop_is_half_vec_0[e],
                                      cand_addr, cand_half);
                            if (cls >= 0) begin
                                hit_v0 = 1'b1;
                                if ((best < 0) || (cls < best))
                                    best = cls;
                            end
                        end
                        if (uop_wb_vld_1[e]) begin
                            cls = classify_uop_writeback_entry_overlap(
                                      uop_d_addr_vec_1[32*e +: 32],
                                      uop_is_half_vec_1[e],
                                      cand_addr, cand_half);
                            if (cls >= 0) begin
                                hit_v1 = 1'b1;
                                if ((best < 0) || (cls < best))
                                    best = cls;
                            end
                        end
                    end
                    // Which wb vector(s) blocked the candidate. This is ALL the
                    // RTL exposes at uop level: the vector holds d_mb_address /
                    // is_half / valid only - no wgcnt and no dmode field.
                    // vector_0 collects qppu0/1 uops, vector_1 collects qppu2/3
                    // uops (gc_ppu_mma_uop_issue_ctrl.sv:4379-4381), and since
                    // qppu0 runs 1wg while qppu1 runs 2wg (or vice versa), both
                    // wgcnt domains share one vector. A hit on vector_1 therefore
                    // does NOT imply a 2wg producer: the producer wgcnt is simply
                    // not recoverable at this level. wgcnt pairing is a pure
                    // INSTRUCTION-level dimension (cg_dep_umma_to_umma_instr);
                    // this block only records the vector-domain fact.
                    blocking_vector_domain = (hit_v0 && hit_v1) ? 2 :
                                        hit_v1            ? 1 : 0;
                    umma_to_umma_uop_overlap_class = best;
                    // FC-DEP-UU-04/07: instruction distance of the most recent
                    // instruction-level overlap pair, latched at accept time
                    // (the uop stall happens many cycles later and cannot read
                    // the accept-order queue state any more).
                    instruction_distance_bitmap = instruction_distance_latched;
                    // The instruction-level overlap (umma_to_umma_instruction_overlap_class) and
                    // the dmode pair are computed on the umma_instr_valid edge
                    // from the entry shadow table (see uu_instr_lvl above), so
                    // they are NOT derived from this uop stall event. That
                    // keeps them same-cycle with the entry lifecycle and
                    // decouples them from the RTL wb-vector timing.
                    if (umma_to_umma_uop_overlap_class >= 0) begin
                        umma_to_umma_column_overlap = umma_to_umma_uop_overlap_class;
                        // ---- uop_id position within the stalled instruction ----
                        // The stalled uop is the fifo TOP of its stream, so its
                        // uop_id and is_last are the top-of-fifo values. uop_id
                        // runs 0..last per stream; classify the position so the
                        // sweep "lowest .. highest uop_id all get blocked" is
                        // measurable per QPPU.
                        //   0 = lowest (uop_id == 0)
                        //   1 = middle (0 < uop_id, not last)
                        //   2 = highest (is_last)
                        begin : uop_id_observation
                            logic [5:0] sid;
                            logic       slast;
                            if (blk_local) begin
                                sid   = uop_stall_uop_id_local;
                                slast = uop_stall_is_last_local;
                            end
                            else begin
                                sid   = uop_stall_uop_id_remote;
                                slast = uop_stall_is_last_remote;
                            end
                            stalled_uop_id_value = sid;
                            stalled_uop_id_position   = slast       ? 2 :
                                                  (sid == 6'd0) ? 0 : 1;
                            // QPPU id: local stream serves the qppu 0/1 pair,
                            // remote stream the qppu 2/3 pair; ppu_id picks
                            // inside the pair (each PPU has its own 4 QPPUs).
                            stalled_qppu_id = blk_local ?
                                             (ppu_id_rtl ? 0 : 1) :
                                             (ppu_id_rtl ? 2 : 3);
                        end
                        // wgcnt pairing and dmode pairing are instruction-level
                        // dimensions (see cg_dep_umma_to_umma_instr): the uop
                        // wb vector carries neither field. Only the vector-domain
                        // fact is sampled here (blocking_vector_domain).
                        u_cg_dep_umma_to_umma.sample();
                    end
                end
            end
            // ---- FC-LSA: shared LS arbitration between UMMA-A and LDLSTMB ----
            // State 3 excludes credit-only samples from source and age bins.
            if (ldlstmb_rd_ls_req_valid_arb || umma_rd_ls_a_req_valid_arb || ls_both_pending) begin
                case ({ldlstmb_rd_ls_req_valid_arb, umma_rd_ls_a_req_valid_arb})
                    2'b10: ls_request_arbitration_state = 0;
                    2'b01: ls_request_arbitration_state = 1;
                    2'b11: ls_request_arbitration_state = 2;
                    default: ls_request_arbitration_state = 3;
                endcase
                u_cg_ls_req_arbitration.sample();
            end
            // ---- FC-TMB: 1WG TEMBAR release ----
            // ppu_mma_ctrl only covers the 1WG barrier domain. The sample point
            // is depchk's own 1WG arv-valid, i.e. the cycle the barrier is
            // actually released, and every crossed observable is read from the
            // per-domain tracking state in that same cycle. The tracking state
            // is cleared by the same event, but those are non-blocking updates,
            // so the values read here are still the pre-release snapshot - which
            // is exactly the "what was pending ahead of this barrier" the
            // checkpoints ask for.
            if (one_wg_tcmbar_arv_valid) begin
                tembar_wgcnt              = 1'b0;      // 1WG domain only
                tembar_pending_profile    = tmb_profile_q[1'b0];
                tembar_last_completed_type = tmb_last_q[1'b0];
                tembar_pending_umma_count   = tmb_umma_cnt_q[1'b0];
                u_cg_tembar_behavior.sample();
            end
            // ---- FC-P2P: uop pending on remote-B (peer) data ----
            // Ground truth from uop_issue_check, all in this cycle:
            //   local_peer_remote_check_pass : the PEER's remote-B FIFO has a
            //     free group for this sender's push (dense needs 2 entries,
            //     sparse 4) - 0 means the push is blocked
            //   remote_b_check_pass          : the LOCAL remote-B buffer holds
            //     enough data for this uop - 0 means the consumer is starved
            // An M/N-split uop (D2x2F / D4x1H / D4x1F) is the only kind that can
            // need peer B at all, so the S modes are excluded from the cross.
            begin : remote_b_pending_observation
                logic [6:0] shortfall;
                // FC-P2P: uop pending on remote-B (peer) data. Every verdict is
                // read from the issue-cycle latches, because ev_uop_issue is a
                // registered pulse and the wires below have already advanced to
                // the next uop.
                //
                // Only the three M/N-split d-modes can need peer B.
                // "Pending" is the CONSUMER side condition: gc_ppu_mma_uop_issue_check
                //   uop_instr_remote_b_check_pass = (remote_b_buffer_data_cnt >=
                //                                    umma_instr_remote_b_ack_check_size)
                // so a uop with a D mode that could not satisfy that compare is
                // short of peer data. The producer-side peer FIFO readiness
                // (uop_instr_local_peer_remote_check_pass, the peer's own FIFO
                // having room for this sender's push) is a different direction
                // and must not be folded in here: using it made an ordinary peer
                // FIFO congestion look like "this uop is starved", and it also
                // kept the bin reachable only in the opposite scenario.
                remote_b_uop_pending = ((uop_issue_dmode_q == 3'd4) ||   // D2X2F
                                        (uop_issue_dmode_q == 3'd5) ||   // D4X1H
                                        (uop_issue_dmode_q == 3'd6)) &&  // D4X1F
                                       ~uop_issue_remote_b_pass_q;
                // d-mode class for the cross (only the three D modes)
                remote_b_dmode_class = (uop_issue_dmode_q == 3'd4) ? 0 :
                                       (uop_issue_dmode_q == 3'd5) ? 1 : 2;
                // Groups still short: the ack size this uop needs (2 dense /
                // 4 sparse) minus what the local remote-B buffer already holds,
                // saturating at 0. Only meaningful while the uop is pending.
                if (remote_b_uop_pending) begin
                    shortfall = uop_issue_ack_size_q - uop_issue_remote_b_cnt_q;
                    remote_b_pending_group_count = shortfall[6] ? 0 : shortfall;
                end
                else
                    remote_b_pending_group_count = 0;
                // Position of this pending uop inside its instruction.
                // Fold the absolute remote uop id against the instruction's
                // last id. gc_ppu_mma_uop_split_ctrl runs d0_n_cnt over
                // 0..n_size_adj-1 with n_size_adj = n_size>>1 for the D modes,
                // and n_size is the encoded N/8-1 field, so
                //   last_id = (((n_size + 1) << 3) >> 1) - 1
                begin
                    int unsigned last_id;
                    last_id = (((int'(inst_dec.n_size) + 1) << 3) >> 1) - 1;
                    if (uop_issue_remote_uop_id_q == 0)
                        remote_uop_id_relative = 0;
                    else if (uop_issue_remote_uop_id_q == 1)
                        remote_uop_id_relative = 1;
                    else if (uop_issue_remote_uop_id_q == last_id)
                        remote_uop_id_relative = 3;
                    else if ((last_id > 1) &&
                             (uop_issue_remote_uop_id_q == (last_id - 1)))
                        remote_uop_id_relative = 2;
                    else
                        remote_uop_id_relative = 4;
                end
            end
            if (ev_uop_issue) u_cg_umma_ppu2peer_req.sample();
        end
    end



endmodule : ppu_mma_ctrl_coverage

// Bind only to the legacy single gc_ppu_mma_ctrl instance (dut_mma in psc_th).
// Instance-path bind (not module bind) keeps the coverage module out of the
// dut_dppu_2ppu_mma wrapper's u_ppu0/u_ppu1 instances: this file measures
// single ppu mma ctrl coverage only.
bind psc_tb.th.dut_mma ppu_mma_ctrl_coverage u_ppu_mma_ctrl_coverage (
    .clk(clk),
    .reset_(reset_),
    .ppu_mma_idle(ppu_mma_idle),
    .umma_instr_valid_i(umma_instr_valid),
    .ldlstmb_instr_valid_i(ldlstmb_instr_valid),
    .mbshift_instr_valid_i(mbshift_instr_valid),
    // 0066_1 names the LDLSTMB slot fields without the d0_ prefix
    .ldlstmb_d0_shape(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_instr_shape),
    .ldlstmb_d0_multicast(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_instr_multicast),
    .ldlstmb_d0_decompress(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_instr_decompress),
    .ldlstmb_d0_ls_desc(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_instr_ls_desc),
    .ldlstmb_d0_mb_addr(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_instr_mb_addr),
    .mbshift_d0_mb_addr(u_instr_issue_ctrl.mbshift_instr_bundle.g_mbshift.mb_addr),
    .entry_id_nxt(u_instr_read_ctrl.umma_instr_entry_id_nxt),
    .entry_0_clear(u_instr_read_ctrl.umma_instr_entry_0_clear),
    .entry_1_clear(u_instr_read_ctrl.umma_instr_entry_1_clear),
    .entry_2_clear(u_instr_read_ctrl.umma_instr_entry_2_clear),
    .dmode_rtl(u_instr_read_ctrl.umma_instr_d_mode),
    .a_reuse_hit_rtl(u_instr_read_ctrl.umma_instr_a_reuse_hit),
    // 0066_1 exposes one keep_clear bit per B read ctrl, not one per buffer;
    // the coverage only asks "did any buffer get cleared", so the single bit is
    // replicated into the 8-bit observation field.
    .b_keep_clear({8{u_instr_read_ctrl.u_b_read_ctrl.d0_b_buffer_keep_clear}}),
    .b0_reuse_hit(u_instr_read_ctrl.u_b_read_ctrl.d0_b0_reuse_hit),
    .b1_reuse_hit(u_instr_read_ctrl.u_b_read_ctrl.d0_b1_reuse_hit),
    .b2_reuse_hit(u_instr_read_ctrl.u_b_read_ctrl.d0_b2_reuse_hit),
    .b3_reuse_hit(u_instr_read_ctrl.u_b_read_ctrl.d0_b3_reuse_hit),
    .b_d0_valid(u_instr_read_ctrl.u_b_read_ctrl.d0_valid_rise_edge),
    .b_d0_entry_id(u_instr_read_ctrl.oldest_instr_b_entry_id),
    .b_wr_push(u_instr_read_ctrl.umma_b_buffer_wr_addr_fifo_push),
    .b_wr_addr(u_instr_read_ctrl.umma_b_buffer_normal_wr_addr),
    // Per-lane physical write addresses (RTL b_buffer_paddr outputs, wrap
    // already applied inside the function) and the state-qualified beat
    // flags. A monotonicity break between adjacent lanes IS the wrap event.
    .b_d1_is_normal(u_instr_read_ctrl.u_b_read_ctrl.d1_b_rd_is_normal),
    .b_d1_is_bshift_own(u_instr_read_ctrl.u_b_read_ctrl.d1_b_rd_is_bshift_own_flag),
    .b_d1_is_bshift_in_normal(u_instr_read_ctrl.u_b_read_ctrl.d1_b_rd_is_bshift_in_normal_flag),
    .b_d1_paddr_normal_0(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_0),
    .b_d1_paddr_normal_1(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_1),
    .b_d1_paddr_normal_2(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_2),
    .b_d1_paddr_normal_3(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_3),
    .b_d1_paddr_normal_4(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_4),
    .b_d1_paddr_normal_5(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_5),
    .b_d1_paddr_normal_6(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_6),
    .b_d1_paddr_normal_7(u_instr_read_ctrl.u_b_read_ctrl.d1_normal_b_buffer_wr_paddr_7),
    .b_d1_paddr_shift_0(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_0),
    .b_d1_paddr_shift_1(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_1),
    .b_d1_paddr_shift_2(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_2),
    .b_d1_paddr_shift_3(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_3),
    .b_d1_paddr_shift_4(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_4),
    .b_d1_paddr_shift_5(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_5),
    .b_d1_paddr_shift_6(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_6),
    .b_d1_paddr_shift_7(u_instr_read_ctrl.u_b_read_ctrl.d1_shift_b_buffer_wr_paddr_7),
    .b_sub_buf_num(u_instr_read_ctrl.u_b_read_ctrl.d1_instr_b_sub_buffer_num),
    .b_p_buf_sel(u_instr_read_ctrl.umma_b_buffer_p_buf_sel),
    .b_instr_p_buf_sel(u_instr_read_ctrl.oldest_instr_p_buf_sel),
    .arb_mode(csrreg2ppumma_umma_arbiter_mode),
    .d1_instr_local_probe_valid(u_uop_issue_ctrl.d1_instr_local_probe_valid),
    .d1_instr_remote_probe_valid(u_uop_issue_ctrl.d1_instr_remote_probe_valid),
    .d1_instr_local_entry_id(u_uop_issue_ctrl.d1_instr_local_entry_id),
    .d1_instr_remote_entry_id(u_uop_issue_ctrl.d1_instr_remote_entry_id),
    .arb_issue_cycle(u_uop_issue_ctrl.uop_arbiter_issue_cycle),
    .normal_uop_all_valid(u_uop_issue_ctrl.normal_uop_all_valid),
    .normal_uop_need_arbiter(u_uop_issue_ctrl.normal_uop_need_arbiter),
    .normal_local_age_is_small(u_uop_issue_ctrl.normal_local_age_is_small),
    .normal_age_is_same(u_uop_issue_ctrl.normal_age_is_same),
    .d0_instr_local_normal_arb_age(u_uop_issue_ctrl.d0_instr_local_normal_arb_age),
    .d0_instr_remote_normal_arb_age(u_uop_issue_ctrl.d0_instr_remote_normal_arb_age),
    .arb_remote0_pop(u_uop_issue_ctrl.d0_normal_uop_instr_0_remote_fifo_pop),
    .arb_remote1_pop(u_uop_issue_ctrl.d0_normal_uop_instr_1_remote_fifo_pop),
    .ldl_head_age(u_instr_read_ctrl.ldlstmb_rd_ls_req_age),
    .a_head_age(u_instr_read_ctrl.umma_rd_ls_a_req_age),
    .wb_vec0(u_uop_issue_ctrl.uop_instr_wb_vector_valid_0),
    .wb_vec1(u_uop_issue_ctrl.uop_instr_wb_vector_valid_1),
    .one_wg_a_rd_d_vec(u_instr_issue_ctrl.one_wg_umma_matrix_a_rd_valid_vector),
    .one_wg_d_wr_d_vec(u_instr_issue_ctrl.one_wg_umma_matrix_d_wr_valid_vector),
    .two_wg_a_rd_d_vec(u_instr_issue_ctrl.two_wg_umma_matrix_a_rd_valid_vector),
    .two_wg_d_wr_d_vec(u_instr_issue_ctrl.two_wg_umma_matrix_d_wr_valid_vector),
    .mbshift_cnt0_zero(u_instr_issue_ctrl.one_wg_mbshift_qppu0_done_cnt_is_zero),
    .mbshift_cnt1_zero(u_instr_issue_ctrl.one_wg_mbshift_qppu1_done_cnt_is_zero),
    .mbshift_cnt2_zero(u_instr_issue_ctrl.one_wg_mbshift_qppu2_done_cnt_is_zero),
    .mbshift_cnt3_zero(u_instr_issue_ctrl.one_wg_mbshift_qppu3_done_cnt_is_zero),
    .one_wg_ldlstmb_pop_bits(u_instr_read_ctrl.u_umma_waiting_fifo.one_wg_waiting_fifo_ldlstmb_pop),
    .two_wg_ldlstmb_pop_bits(u_instr_read_ctrl.u_umma_waiting_fifo.two_wg_waiting_fifo_ldlstmb_pop),
    .d1_a_rd_req_fifo_empty(u_instr_read_ctrl.u_a_read_ctrl.d1_a_rd_req_fifo_empty),
    .a_rd_ls_check_pass(u_instr_read_ctrl.u_a_read_ctrl.a_rd_ls_check_pass),
    .d1_ldlstmb_rd_req_fifo_empty(u_instr_read_ctrl.u_ldlstmb_read_ctrl.d1_ldlstmb_rd_req_fifo_empty),
    .ldlstmb_rd_check_pass(u_instr_read_ctrl.u_ldlstmb_read_ctrl.ldlstmb_rd_check_pass),
    .umma_a_rd_req_fifo_pop(u_instr_read_ctrl.umma_a_rd_req_fifo_pop),
    .ldlstmb_rd_req_fifo_pop(u_instr_read_ctrl.ldlstmb_rd_req_fifo_pop),
    .umma_instr_common_info_i(umma_instr_common_info),
    .umma_instr_bundle_i(umma_instr_bundle),
    .ldlstmb_instr_common_info_i(ldlstmb_instr_common_info),
    .ldlstmb_instr_bundle_i(ldlstmb_instr_bundle),
    .mbshift_instr_common_info_i(mbshift_instr_common_info),
    .mbshift_instr_bundle_i(mbshift_instr_bundle),
    .cbdata2ppu_a_data_buffer_credit_dec(|cbdata2ppu_a_data_buffer_credit_dec),
    .cbdata2ppu_ldlstmb_data_buffer_credit_dec(cbdata2ppu_ldlstmb_data_buffer_credit_dec),
    .peer2ppu_remote_b_data_taken(peer2ppu_remote_b_data_taken),
    .ppu2l1lstx_rd_a_ldlstmb_req_pkt(ppu2l1lstx_rd_a_ldlstmb_req_pkt),
    .ppu2l1lstx_rd_a_ldlstmb_req_taken(ppu2l1lstx_rd_a_ldlstmb_req_taken),
    .ppu2l1lstx_rd_a_ldlstmb_req_valid(ppu2l1lstx_rd_a_ldlstmb_req_valid),
    .ldlstmb_rd_ls_req_valid_arb(u_instr_read_ctrl.ldlstmb_rd_ls_req_valid_arb),
    .umma_rd_ls_a_req_valid_arb(u_instr_read_ctrl.umma_rd_ls_a_req_valid_arb),
    .ppu2l1lstx_rd_b_req_pkt(ppu2l1lstx_rd_b_req_pkt),
    .ppu2l1lstx_rd_b_req_taken(ppu2l1lstx_rd_b_req_taken),
    .ppu2l1lstx_rd_b_req_valid(ppu2l1lstx_rd_b_req_valid),
    .ppu2l1lstx_rd_b_req_wr_valid(ppu2l1lstx_rd_b_req_wr_valid),
    .ppu2l1lstx_rd_b_req_is_normal_flag(ppu2l1lstx_rd_b_req_is_normal_flag),
    .ppu2l1lstx_rd_b_req_is_shift_flag(ppu2l1lstx_rd_b_req_is_shift_flag),
    .ppu2l1lstx_rd_b_req_normal_wr_quadrant_id(ppu2l1lstx_rd_b_req_normal_wr_quadrant_id),
    .ppu2l1lstx_rd_b_req_shift_wr_quadrant_id(ppu2l1lstx_rd_b_req_shift_wr_quadrant_id),
    .ppu2l1lstx_rd_b_req_normal_wr_addr(ppu2l1lstx_rd_b_req_normal_wr_addr),
    .ppu2l1lstx_rd_b_req_shift_wr_addr(ppu2l1lstx_rd_b_req_shift_wr_addr),
    .ppu2qppu_0_req_umma_a_pkt(ppu2qppu_0_req_umma_a_pkt),
    .ppu2qppu_1_req_umma_a_pkt(ppu2qppu_1_req_umma_a_pkt),
    .ppu2qppu_2_req_umma_a_pkt(ppu2qppu_2_req_umma_a_pkt),
    .ppu2qppu_3_req_umma_a_pkt(ppu2qppu_3_req_umma_a_pkt),
    .ppu2qppu_0_req_umma_meta_pkt(ppu2qppu_0_req_umma_meta_pkt),
    .ppu2qppu_0_req_umma_sfa_pkt(ppu2qppu_0_req_umma_sfa_pkt),
    .ppu2qppu_0_req_umma_sfb_pkt(ppu2qppu_0_req_umma_sfb_pkt),
    .ppu2peer_remote_b_data_valid(ppu2peer_remote_b_data_valid),
    .ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_0_one_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_0_req_umma_a_valid(ppu2qppu_0_req_umma_a_valid),
    .ppu2qppu_0_req_umma_mbshift_valid(ppu2qppu_0_req_umma_mbshift_valid),
    .ppu2qppu_0_req_umma_meta_valid(ppu2qppu_0_req_umma_meta_valid),
    .ppu2qppu_0_req_umma_sfa_valid(ppu2qppu_0_req_umma_sfa_valid),
    .ppu2qppu_0_req_umma_sfb_valid(ppu2qppu_0_req_umma_sfb_valid),
    .ppu2qppu_0_req_uop_pkt(ppu2qppu_0_req_uop_pkt),
    .ppu2qppu_0_req_uop_valid(ppu2qppu_0_req_uop_valid),
    .ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_0_two_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_1_one_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_1_req_umma_a_valid(ppu2qppu_1_req_umma_a_valid),
    .ppu2qppu_1_req_umma_mbshift_valid(ppu2qppu_1_req_umma_mbshift_valid),
    .ppu2qppu_1_req_umma_meta_valid(ppu2qppu_1_req_umma_meta_valid),
    .ppu2qppu_1_req_umma_sfa_valid(ppu2qppu_1_req_umma_sfa_valid),
    .ppu2qppu_1_req_umma_sfb_valid(ppu2qppu_1_req_umma_sfb_valid),
    .ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_1_two_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_2_one_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_2_req_umma_a_valid(ppu2qppu_2_req_umma_a_valid),
    .ppu2qppu_2_req_umma_mbshift_valid(ppu2qppu_2_req_umma_mbshift_valid),
    .ppu2qppu_2_req_umma_meta_valid(ppu2qppu_2_req_umma_meta_valid),
    .ppu2qppu_2_req_umma_sfa_valid(ppu2qppu_2_req_umma_sfa_valid),
    .ppu2qppu_2_req_umma_sfb_valid(ppu2qppu_2_req_umma_sfb_valid),
    .ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_2_two_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_3_one_wg_ldlstmb_chkdep_instr_taken),
    .ppu2qppu_3_req_umma_a_valid(ppu2qppu_3_req_umma_a_valid),
    .ppu2qppu_3_req_umma_mbshift_valid(ppu2qppu_3_req_umma_mbshift_valid),
    .ppu2qppu_3_req_umma_meta_valid(ppu2qppu_3_req_umma_meta_valid),
    .ppu2qppu_3_req_umma_sfa_valid(ppu2qppu_3_req_umma_sfa_valid),
    .ppu2qppu_3_req_umma_sfb_valid(ppu2qppu_3_req_umma_sfb_valid),
    .ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_taken(ppu2qppu_3_two_wg_ldlstmb_chkdep_instr_taken),
    .ppu_mma2cbctrl_tembar_req_valid(ppu_mma2cbctrl_tembar_req_valid),
    .one_wg_tcmbar_arv_valid(u_instr_issue_ctrl.u_umma_depchk.one_wg_tcmbar_arv_valid),
    .ppu_mma2cbctrl_tembar_req_pkt_i(ppu_mma2cbctrl_tembar_req_pkt),
    .qppu2ppu_0_ldlstmb_done(qppu2ppu_0_ldlstmb_done),
    .qppu2ppu_0_mbshift_done(qppu2ppu_0_mbshift_done),
    .qppu2ppu_0_req_umma_a_rd_done(qppu2ppu_0_req_umma_a_rd_done),
    .qppu2ppu_0_req_umma_meta_rd_done(qppu2ppu_0_req_umma_meta_rd_done),
    .qppu2ppu_0_req_umma_sfa_rd_done(qppu2ppu_0_req_umma_sfa_rd_done),
    .qppu2ppu_0_req_umma_sfb_rd_done(qppu2ppu_0_req_umma_sfb_rd_done),
    .qppu2ppu_0_umma_uop_done(qppu2ppu_0_umma_uop_done),
    .qppu2ppu_0_umma_uop_is_last(qppu2ppu_0_umma_uop_is_last),
    .qppu2ppu_1_ldlstmb_done(qppu2ppu_1_ldlstmb_done),
    .qppu2ppu_1_mbshift_done(qppu2ppu_1_mbshift_done),
    .qppu2ppu_1_req_umma_a_rd_done(qppu2ppu_1_req_umma_a_rd_done),
    .qppu2ppu_1_req_umma_meta_rd_done(qppu2ppu_1_req_umma_meta_rd_done),
    .qppu2ppu_1_req_umma_sfa_rd_done(qppu2ppu_1_req_umma_sfa_rd_done),
    .qppu2ppu_1_req_umma_sfb_rd_done(qppu2ppu_1_req_umma_sfb_rd_done),
    .qppu2ppu_1_umma_uop_done(qppu2ppu_1_umma_uop_done),
    .qppu2ppu_1_umma_uop_is_last(qppu2ppu_1_umma_uop_is_last),
    .qppu2ppu_2_ldlstmb_done(qppu2ppu_2_ldlstmb_done),
    .qppu2ppu_2_mbshift_done(qppu2ppu_2_mbshift_done),
    .qppu2ppu_2_req_umma_a_rd_done(qppu2ppu_2_req_umma_a_rd_done),
    .qppu2ppu_2_req_umma_meta_rd_done(qppu2ppu_2_req_umma_meta_rd_done),
    .qppu2ppu_2_req_umma_sfa_rd_done(qppu2ppu_2_req_umma_sfa_rd_done),
    .qppu2ppu_2_req_umma_sfb_rd_done(qppu2ppu_2_req_umma_sfb_rd_done),
    .qppu2ppu_2_umma_uop_done(qppu2ppu_2_umma_uop_done),
    .qppu2ppu_2_umma_uop_is_last(qppu2ppu_2_umma_uop_is_last),
    .qppu2ppu_3_ldlstmb_done(qppu2ppu_3_ldlstmb_done),
    .qppu2ppu_3_mbshift_done(qppu2ppu_3_mbshift_done),
    .qppu2ppu_3_req_umma_a_rd_done(qppu2ppu_3_req_umma_a_rd_done),
    .qppu2ppu_3_req_umma_meta_rd_done(qppu2ppu_3_req_umma_meta_rd_done),
    .qppu2ppu_3_req_umma_sfa_rd_done(qppu2ppu_3_req_umma_sfa_rd_done),
    .qppu2ppu_3_req_umma_sfb_rd_done(qppu2ppu_3_req_umma_sfb_rd_done),
    .qppu2ppu_3_umma_uop_done(qppu2ppu_3_umma_uop_done),
    .qppu2ppu_3_umma_uop_is_last(qppu2ppu_3_umma_uop_is_last),
    .ref_cnt_dbg_q0_clear_valid(ref_cnt_dbg_q0_clear_valid),
    .ref_cnt_dbg_q0_dec_valid(ref_cnt_dbg_q0_dec_valid),
    .ref_cnt_dbg_q1_clear_valid(ref_cnt_dbg_q1_clear_valid),
    .ref_cnt_dbg_q1_dec_valid(ref_cnt_dbg_q1_dec_valid),
    .ref_cnt_dbg_q2_clear_valid(ref_cnt_dbg_q2_clear_valid),
    .ref_cnt_dbg_q2_dec_valid(ref_cnt_dbg_q2_dec_valid),
    .ref_cnt_dbg_q3_clear_valid(ref_cnt_dbg_q3_clear_valid),
    .ref_cnt_dbg_q3_dec_valid(ref_cnt_dbg_q3_dec_valid),
    .umma_sfb_buffer_vector_rtl(u_instr_read_ctrl.umma_sfb_buffer_vector),
    // 0066_1 exposes the waiting fifo as one fifo per class; the completion
    // that pops them is already muxed into one_wg_done_valid plus
    // one_wg_done_instr_opcode (the opcode of whichever class popped). That is
    // exactly the per-type pop the coverage needs, so it is rebuilt here from
    // those two signals instead of asking the RTL for new outputs.
    .twf_1wg_head_opcode(u_instr_issue_ctrl.u_umma_depchk.one_wg_done_instr_opcode),
    .twf_1wg_empty(u_instr_issue_ctrl.u_umma_depchk.one_wg_tcmbar_waiting_fifo_empty),
    .twf_1wg_umma_pop(u_instr_issue_ctrl.u_umma_depchk.one_wg_done_valid &
                      (u_instr_issue_ctrl.u_umma_depchk.one_wg_done_instr_opcode == 10'd144)),
    .twf_1wg_mbshift_pop(u_instr_issue_ctrl.u_umma_depchk.one_wg_done_valid &
                         (u_instr_issue_ctrl.u_umma_depchk.one_wg_done_instr_opcode == 10'd145)),
    .twf_1wg_ldlstmb_pop(u_instr_issue_ctrl.u_umma_depchk.one_wg_done_valid &
                         (u_instr_issue_ctrl.u_umma_depchk.one_wg_done_instr_opcode == 10'd141)),
    .a_req_mb_addr_rtl(u_instr_read_ctrl.u_a_read_ctrl.ppu2qppu_rd_a_mb_info.mb_address),
    .a_set_id_rtl(u_instr_read_ctrl.umma_instr_a_set_id),
    .arb_local_b_cnt(u_uop_issue_ctrl.local_b_buffer_data_cnt),
    .arb_remote_b_cnt(u_uop_issue_ctrl.remote_b_buffer_data_cnt),
    .one_wg_a_rd_vld_vec(u_instr_issue_ctrl.one_wg_umma_matrix_a_rd_valid_vector),
    .one_wg_a_rd_vec(u_instr_issue_ctrl.one_wg_umma_matrix_a_rd_vector),
    .two_wg_a_rd_vld_vec(u_instr_issue_ctrl.two_wg_umma_matrix_a_rd_valid_vector),
    .two_wg_a_rd_vec(u_instr_issue_ctrl.two_wg_umma_matrix_a_rd_vector),
    .one_wg_d_wr_vld_vec(u_instr_issue_ctrl.one_wg_umma_matrix_d_wr_valid_vector),
    .one_wg_d_wr_vec(u_instr_issue_ctrl.one_wg_umma_matrix_d_wr_vector),
    .two_wg_d_wr_vld_vec(u_instr_issue_ctrl.two_wg_umma_matrix_d_wr_valid_vector),
    .two_wg_d_wr_vec(u_instr_issue_ctrl.two_wg_umma_matrix_d_wr_vector),
    .mbshift_addr_1wg(u_instr_issue_ctrl.one_wg_all_instr_mbshift_mb_addr[15:0]),
    .mbshift_addr_2wg(u_instr_issue_ctrl.two_wg_all_instr_mbshift_mb_addr[15:0]),
    .mbshift_1wg_raw_chk_pass(u_instr_issue_ctrl.u_umma_depchk.one_wg_mbshift_raw_chk_pass),
    .mbshift_1wg_war_chk_pass(u_instr_issue_ctrl.u_umma_depchk.one_wg_mbshift_war_chk_pass),
    .mbshift_2wg_raw_chk_pass(u_instr_issue_ctrl.u_umma_depchk.two_wg_mbshift_raw_chk_pass),
    .mbshift_2wg_war_chk_pass(u_instr_issue_ctrl.u_umma_depchk.two_wg_mbshift_war_chk_pass),
    .fifo_top_is_mbshift_1wg(u_instr_issue_ctrl.u_umma_depchk.one_wg_fifo_top_is_mbshift),
    .fifo_top_is_mbshift_2wg(u_instr_issue_ctrl.u_umma_depchk.two_wg_fifo_top_is_mbshift),
    .ldlstmb_addr_1wg(ldlstmb_instr_bundle.g_ldlstmb.mb_addr[15:0]),
    .ldlstmb_addr_2wg(ldlstmb_instr_bundle.g_ldlstmb.mb_addr[15:0]),
    .uop_d_addr_vec_0(u_uop_issue_ctrl.uop_instr_d_mb_addr_vector_0),
    .uop_d_addr_vec_1(u_uop_issue_ctrl.uop_instr_d_mb_addr_vector_1),
    .uop_wb_vld_0(u_uop_issue_ctrl.uop_instr_wb_vector_valid_0),
    .uop_wb_vld_1(u_uop_issue_ctrl.uop_instr_wb_vector_valid_1),
    .uop_is_half_vec_0(u_uop_issue_ctrl.uop_instr_wb_is_half_vector_0),
    .uop_is_half_vec_1(u_uop_issue_ctrl.uop_instr_wb_is_half_vector_1),
    .uop_stall_uop_id_local(u_uop_issue_ctrl.d0_uop_instr_local_uop_id),
    .uop_stall_is_last_local(u_uop_issue_ctrl.d0_instr_0_local_is_top ?
                             u_uop_issue_ctrl.uop_instr_0_local_is_last :
                             u_uop_issue_ctrl.uop_instr_1_local_is_last),
    .uop_stall_uop_id_remote(u_uop_issue_ctrl.d0_uop_instr_remote_uop_id),
    .uop_stall_is_last_remote(u_uop_issue_ctrl.d0_instr_0_remote_is_top ?
                              u_uop_issue_ctrl.uop_instr_0_remote_is_last :
                              u_uop_issue_ctrl.uop_instr_1_remote_is_last),
    .uop_instr_remote_wb_check_pass(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_remote_wb_check_pass),
    .uop_instr_0_local_is_top(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_0_local_is_top),
    .uop_instr_1_local_is_top(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_1_local_is_top),
    .uop_instr_0_remote_is_top(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_0_remote_is_top),
    .uop_instr_1_remote_is_top(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_1_remote_is_top),
    .uop_instr_0_local_grant(u_uop_issue_ctrl.normal_uop_instr_0_local_grant),
    .uop_instr_1_local_grant(u_uop_issue_ctrl.normal_uop_instr_1_local_grant),
    .uop_instr_0_remote_grant(u_uop_issue_ctrl.normal_uop_instr_0_remote_grant),
    .uop_instr_1_remote_grant(u_uop_issue_ctrl.normal_uop_instr_1_remote_grant),
    .uop_instr_local_peer_remote_check_pass(
        u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_peer_remote_check_pass),
    .umma_instr_local_sparse(u_uop_issue_ctrl.u_uop_issue_check.umma_instr_local_sparse),
    .uop_instr_remote_b_check_pass(
        u_uop_issue_ctrl.u_uop_issue_check.uop_instr_remote_b_check_pass),
    .umma_instr_remote_b_ack_check_size(
        u_uop_issue_ctrl.u_uop_issue_check.umma_instr_remote_b_ack_check_size),
    .remote_b_buffer_data_cnt(u_uop_issue_ctrl.remote_b_buffer_data_cnt),
    .umma_instr_local_d_mode(u_uop_issue_ctrl.u_uop_issue_check.umma_instr_local_d_mode),
    .uop_instr_local_b_ack_check_pass(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_b_ack_check_pass),
    .uop_instr_local_wb_check_pass(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_wb_check_pass),
    .uop_instr_local_sfb_check_pass(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_sfb_check_pass),
    .uop_instr_local_cmask_ready(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_cmask_ready),
    .uop_instr_remote_sfb_check_pass(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_remote_sfb_check_pass),
    .ppu2qppu_0_req_uop_entry_id(u_uop_issue_ctrl.ppu2qppu_0_req_uop_entry_id),
    .uop_instr_0_local_fifo_empty(u_uop_issue_ctrl.uop_instr_0_local_fifo_empty),
    .uop_instr_1_local_fifo_empty(u_uop_issue_ctrl.uop_instr_1_local_fifo_empty),
    .uop_instr_0_remote_fifo_empty(u_uop_issue_ctrl.uop_instr_0_remote_fifo_empty),
    .uop_instr_1_remote_fifo_empty(u_uop_issue_ctrl.uop_instr_1_remote_fifo_empty),
    .uop_instr_local_d_mb_addr_flop(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_d_mb_addr_flop),
    .uop_instr_local_is_half_flop(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_local_is_half_flop),
    .uop_instr_remote_d_mb_addr_flop(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_remote_d_mb_addr_flop),
    .uop_instr_remote_is_half_flop(u_uop_issue_ctrl.u_uop_issue_check.uop_instr_remote_is_half_flop),
    // Checkpoint R107 (sfb_ppu_id_cp): ppu_id is directly readable inside
    // the dut_mma scope (confirmed: a ppu_id signal/interface member exists
    // at this hierarchy), so bind it straight through instead of tying low.
    // The +ppu_id plusarg is kept only as an X-fallback in the sampling
    // code, in case the upstream driver is inactive in some bench modes.
    .ppu_id_rtl(ppu_id)
);


`endif // PPU_MMA_CTRL_COVERAGE_SV
