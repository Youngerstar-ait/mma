`ifndef PSC_SEQ_LIB_SV
`define PSC_SEQ_LIB_SV

`define PSC_DISPATCH_INSTR \
    m_instr_info.m_opcode                       == instr_info_c.opcode;\
    id                                          == instr_info_c.pc;\
    group_info_s.group_number                   == instr_info_c.group_number;\
    group_info_s.wg_number                      == instr_info_c.wg_number;\
    group_info_s.qppu_id                        == instr_info_c.qppu_id;\
    m_instr_info.only_ebb_flag                  == instr_info_c.instr_info_s.only_ebb_flag;\
    m_instr_info.src0_ext                       == instr_info_c.instr_info_s.src0_ext; \
    m_instr_info.src1_ext                       == instr_info_c.instr_info_s.src1_ext; \
    m_instr_info.mem_format                     == instr_info_c.instr_info_s.mem_format; \
    m_instr_info.match_bitwidth                 == instr_info_c.instr_info_s.match_bitwidth; \
    m_instr_info.reduce_format                  == instr_info_c.instr_info_s.reduce_format; \
    m_instr_info.atom_op                        == instr_info_c.instr_info_s.atom_op; \
    m_instr_info.atom_format                    == instr_info_c.instr_info_s.atom_format; \
    m_instr_info.loadred_format                 == instr_info_c.instr_info_s.loadred_format; \
    m_instr_info.reduce_operand                     == instr_info_c.instr_info_s.reduce_operand; \
    m_instr_info.prefetch_size                        == instr_info_c.instr_info_s.prefetch_size; \
    m_instr_info.cctrl_op                       == instr_info_c.instr_info_s.cctrl_op; \
    m_instr_info.cache_ext                      == instr_info_c.instr_info_s.cache_ext; \
    m_instr_info.mshape                         == instr_info_c.instr_info_s.mshape; \
    m_instr_info.mnum                           == instr_info_c.instr_info_s.mnum; \
    m_instr_info.mfmt                           == instr_info_c.instr_info_s.mfmt; \
    m_instr_info.ldgstl_cp_size                 == instr_info_c.instr_info_s.ldgstl_cp_size; \
    m_instr_info.g_rcnt_imm                     == instr_info_c.instr_info_s.g_rcnt_imm; \
    m_instr_info.g_rcnt_reg_type                == instr_info_c.instr_info_s.g_rcnt_reg_type; \
    m_instr_info.tac_dir                        == instr_info_c.instr_info_s.tac_dir; \
    m_instr_info.tac_onecomp                    == instr_info_c.instr_info_s.tac_onecomp; \
    m_instr_info.tac_mbaren                     == instr_info_c.instr_info_s.tac_mbaren; \
    m_instr_info.tac_desc_pf                    == instr_info_c.instr_info_s.tac_desc_pf; \
    m_instr_info.tac_dim                        == instr_info_c.instr_info_s.tac_dim; \
    m_instr_info.tac_info                       == instr_info_c.instr_info_s.tac_info; \
    m_instr_info.bar_id                         == instr_info_c.instr_info_s.bar_id; \
    m_instr_info.barrier_lifetime               == instr_info_c.instr_info_s.barrier_lifetime; \
    m_instr_info.bar_mode                       == instr_info_c.instr_info_s.bar_mode; \
    m_instr_info.bar_expect_cnt                 == instr_info_c.instr_info_s.bar_expect_cnt; \
    m_instr_info.bar_wait_fence_flag            == instr_info_c.instr_info_s.bar_wait_fence_flag; \
    m_instr_info.bar_reduce_result              == instr_info_c.instr_info_s.bar_reduce_result; \
    m_instr_info.bar_dep_id                     == instr_info_c.instr_info_s.bar_dep_id; \
    m_instr_info.bar_group_number               == instr_info_c.instr_info_s.bar_group_number; \
    m_instr_info.bar_sg_id_in_wg                == instr_info_c.instr_info_s.bar_sg_id_in_wg; \
    m_instr_info.bar_work_group_number          == instr_info_c.instr_info_s.bar_work_group_number; \
    m_instr_info.bwg_barrier_mode               == instr_info_c.instr_info_s.bwg_barrier_mode; \
    m_last_instr_of_sg                          == instr_info_c.last_instr_of_sg;\
    m_wg_barrier_initial_done                   == current_wg_barrier_initial_done;\
    m_instr_info.src_type                       == instr_info_c.instr_info_s.src_type;\
    m_instr_info.fp64_dst_type                  == instr_info_c.instr_info_s.fp64_dst_type;\
    m_instr_info.sgsync_mode                    == instr_info_c.instr_info_s.sgsync_mode;\
    m_instr_info.movs2g_mode                    == instr_info_c.instr_info_s.movs2g_mode;\
    m_instr_info.movs2g_size                    == instr_info_c.instr_info_s.movs2g_size;\
    m_instr_info.movs2g_offset                  == instr_info_c.instr_info_s.movs2g_offset;\
    m_instr_info.movb2g_id                      == instr_info_c.instr_info_s.movb2g_id;\
    m_instr_info.barrier_base                   == current_barrier_base;\
    m_instr_info.barrier_order_seq              == instr_info_c.barrier_order_seq;\
    m_instr_info.enable_ebb                     == instr_info_c.instr_info_s.enable_ebb;\
    m_instr_info.state_set                      == current_state_set;\

`define UMMA_DISPATCH_INSTR(NAME)\
    m_plusargs.req_``NAME``[ii] != -1 -> dppu2ppumma.NAME == m_plusargs.req_``NAME``[ii]; \
    m_plusargs.req_``NAME``[ii] != -1 -> cb2ppumma.NAME == m_plusargs.req_``NAME``[ii]; \
    m_plusargs.req_``NAME``[ii] != -1 -> cb2dppumma.NAME == m_plusargs.req_``NAME``[ii];

`define UMMA_DISPATCH_COMMON(NAME)\
    m_plusargs.req_``NAME``[ii] != -1 -> umma_tran.NAME == m_plusargs.req_``NAME``[ii];


class pscDefaultSeq extends uvm_sequence #(uvm_sequence_item);
    `uvm_declare_p_sequencer(pscVsequencer)
    `uvm_object_utils(pscDefaultSeq)
    pscConfig   m_config;
    pscPlusargs m_plusargs;
    int m_seq_count = 1;
    extern function new(string name = "");
    extern task body();
    extern task pre_start();
    extern task post_start();
endclass : pscDefaultSeq

function pscDefaultSeq::new(string name = "");
    super.new(name);
    set_automatic_phase_objection(1);
endfunction : new

task pscDefaultSeq::body();
    `uvm_info(get_type_name(), "Default sequence starting", UVM_HIGH)
    repeat (m_seq_count)
    begin
        fork
            if (m_config.is_active_pscL1lstx == UVM_ACTIVE) begin
                pscL1lstxDefaultSeq seq;
                seq = pscL1lstxDefaultSeq::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscL1lstx_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscL1lstx_sequencer, this);
            end
            if (m_config.is_active_pscPpusData == UVM_ACTIVE) begin
                pscPpusDataDefaultSeq seq;
                seq = pscPpusDataDefaultSeq::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscPpusData_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscPpusData_sequencer, this);
            end
            if (m_config.is_active_pscPpusRm == UVM_ACTIVE) begin
                pscPpusRmDefaultSeq seq;
                seq = pscPpusRmDefaultSeq::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscPpusRm_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscPpusRm_sequencer, this);
            end
            if (m_config.is_active_pscQppuCtrl_0 == UVM_ACTIVE) begin
                pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 0) seq;
                seq = pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 0)::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscQppuCtrl_0_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscQppuCtrl_0_sequencer, this);
            end
            if (m_config.is_active_pscQppuCtrl_1 == UVM_ACTIVE) begin
                pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 1) seq;
                seq = pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 1)::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscQppuCtrl_1_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscQppuCtrl_1_sequencer, this);
            end
            if (m_config.is_active_pscQppuCtrl_2 == UVM_ACTIVE) begin
                pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 2) seq;
                seq = pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 2)::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscQppuCtrl_2_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscQppuCtrl_2_sequencer, this);
            end
            if (m_config.is_active_pscQppuCtrl_3 == UVM_ACTIVE) begin
                pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 3) seq;
                seq = pscQppuCtrlDefaultSeq#(pscQppuCtrlTran, 3)::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscQppuCtrl_3_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscQppuCtrl_3_sequencer, this);
            end
            if (m_config.is_active_pscQppuEu == UVM_ACTIVE) begin
                pscQppuEuDefaultSeq seq;
                seq = pscQppuEuDefaultSeq::type_id::create("seq");
                seq.set_item_context(this, p_sequencer.m_pscQppuEu_sequencer);
                if ( !seq.randomize() )
                    `uvm_error(get_type_name(), "Failed to randomize sequence")
                seq.start(p_sequencer.m_pscQppuEu_sequencer, this);
            end
        join
    end
    `uvm_info(get_type_name(), "Default sequence completed", UVM_HIGH)
endtask : body

task pscDefaultSeq::pre_start();
endtask: pre_start

task pscDefaultSeq::post_start();
endtask: post_start

class pscSeqBarrierWgGate extends pscQppuCtrlBarrierGate;
    pscConfig seq_config;
    virtual pscPpusRmIf rm_vif;
    bit initial_seen_high;
    int unsigned clear_target[64];
    int unsigned clear_count[64];
    bit clear_armed[64];
    time clear_sample_time[64];
    bit clear_sample_time_valid[64];

    function new(string name = "pscSeqBarrierWgGate");
        super.new(name);
        reset_clear_tracking();
    endfunction

    function void reset_clear_tracking();
        initial_seen_high = 0;
        foreach (clear_target[wg_id]) begin
            clear_target[wg_id] = 0;
            clear_count[wg_id] = 0;
            clear_armed[wg_id] = 0;
            clear_sample_time[wg_id] = 0;
            clear_sample_time_valid[wg_id] = 0;
        end
    endfunction

    function bit record_clear(psctWgId wg_id);
        if (!clear_armed[wg_id] || (clear_target[wg_id] == 0))
            return 0;
        clear_count[wg_id]++;
        clear_sample_time[wg_id] = $time;
        clear_sample_time_valid[wg_id] = 1;
        if (clear_count[wg_id] == clear_target[wg_id]) begin
            clear_armed[wg_id] = 0;
            close_wg(wg_id);
            return 1;
        end
        return 0;
    endfunction

    virtual function void sample_inputs();
        logic clear_valid;
        logic [5:0] clear_wg;
        psctWgId initial_wg;
        bit clear_not_recorded;
        if ((seq_config == null) || (rm_vif == null))
            return;
        if (rm_vif.reset_ !== 1'b1) begin
            foreach (wg_ready[wg_id])
                wg_ready[wg_id] = 0;
            reset_clear_tracking();
            return;
        end

        if (rm_vif.mon_ck.gac2barrier_initial_valid !== 1'b1)
            initial_seen_high = 0;
        else if (!initial_seen_high) begin
            initial_seen_high = 1;
            initial_wg = rm_vif.mon_ck.gac2barrier_initial_pkt.wg_num;
            clear_target[initial_wg] = rm_vif.mon_ck.gac2barrier_initial_pkt.size;
            clear_count[initial_wg] = 0;
            clear_armed[initial_wg] = (clear_target[initial_wg] != 0);
            clear_sample_time_valid[initial_wg] = 0;
            wg_ready[initial_wg] = 1;
        end

        clear_valid = seq_config.top_psc_vif.get_barrier_clear(clear_wg);
        if ((clear_valid === 1'b1) && !$isunknown(clear_wg) &&
            clear_armed[clear_wg]) begin
            clear_not_recorded = !clear_sample_time_valid[clear_wg] ||
                                 (clear_sample_time[clear_wg] != $time);
            if (clear_not_recorded &&
                ((clear_count[clear_wg] + 1) == clear_target[clear_wg]))
                close_wg(psctWgId'(clear_wg));
        end
    endfunction
endclass : pscSeqBarrierWgGate

// One entry in the original request stream; state requests keep their position
// relative to instructions belonging to the same WG instance.
typedef class pscSeqWgBatch;
class pscSeqWgRequest;
    bit is_state;
    pscSeqWgBatch wait_for_batch;
    pscInstrInfo instr_info;
    gac2cbctrl_us_flush_inv_t state_cfi;
endclass

// A repeated WG number creates another instance, not another active WG slot.
class pscSeqWgBatch;
    int batch_index;
    pscsWorkGroupInfo group_info;
    pscSeqWgRequest requests[$];
    bit generated_sg_seen[4][16];
    bit generated_sg_active[4][16];
    bit generated_lifetime_valid;
    int unsigned generated_lifetime;
    bit [31:0] generated_round_ids;
    bit initial_done;
    bit initial_started;
    bit skip_initialization;
    bit state_pending;
    bit admission_done;
    bit completed;
    bit retired;
    int admitted_instr_num;
    int dispatched_instr_num;
    int planned_instr_num;
    bit sg_slots_claimed;
    int sg_requests_remaining[4][16];
    pscSeqWgBatch completion_wait_targets[$];
    int admission_sg_remaining;
    int generated_sg_remaining;
endclass

class pscBaseSeq extends pscDefaultSeq;
    `uvm_declare_p_sequencer(pscVsequencer)
    `uvm_object_utils(pscBaseSeq)
    // Lowest pc used by the pc_hi_toggle_en LOW region. It sits far above every
    // pc any other test reaches (those count 0..req_num-1, plus the small
    // pc_toggle patterns 0x3f/0x55/0xaa), so a LOW instruction of this test can
    // never collide with a HIGH instruction's truncated 32-bit key, nor with the
    // pc of any other test in the same merged coverage run.
    localparam psctPc PC_HI_TOGGLE_LOW_BASE = 48'h0000_0000_0001_0000;
    pscSeqBarrierWgGate barrier_send_gate;
    ppuseOpcode opcode_q[$];
    pscInstrInfo instr_info_q[psctQppuId][$];
    pscSeqWgBatch wg_batch_q[psctWgId][$];
    pscSeqWgBatch wg_generation_order[$];
    psctWgId wg_worker_order[$];
    pscSeqWgBatch active_wg_batch[psctWgId];
    // Logical ownership survives hardware clear/reinitial between lifetimes.
    pscSeqWgBatch barrier_owner[32];
    pscSeqWgBatch sg_slot_owner[4][16];
    bit wg_barrier_clear_complete[64];
    longint unsigned wg_scheduler_activity;
    int unsigned wg_scheduler_timeout = 20000;
    int wg_interleave_en;
    semaphore wg_initial_lock;
    bit instruction_admit_done;
    bit work_group_initial_startup_done;
    bit group_id_status[4][16][64];
    pscsWorkGroupInfo wg_status_table[psctWgId];
    bit wg_barrier_initial_done[64];
    pscsWorkGroupInfo wg_barrier_initial_info[64];
    bit wg_barrier_resource_allocated[64];
    bit wg_barrier_initial_pending[64];
    bit wg_barrier_reinitial_pending[64];
    bit wg_barrier_needs_initial[64];
    bit wg_barrier_lifetime_valid[64];
    int unsigned wg_barrier_current_lifetime[64];
    bit [31:0] wg_barrier_round_ids[64];
    bit wg_barrier_next_lifetime_pending[64];
    int unsigned wg_barrier_next_lifetime[64];
    int unsigned wg_barrier_req_generated[64];
    int unsigned wg_barrier_req_driven[64];
    longint unsigned barrier_reduce_count_clear_seq[32];
    longint unsigned barrier_reduce_count_clear_start[32];
    bit [31:0] barrier_count_mode_ids;
    bit [31:0] barrier_noncount_mode_ids;
    pscsShaderGroupInfo sgStatusTable[psctQppuId][psctSgId];
    pscUmmaTran umma_info_q[$];
    // GAC local BWG scheduling: per-bwg queue of GAC/instr transactions in
    // issue order [assign, instr*, release], plus the bwg first-seen order.
    // Filled by umma_local_bwg_schedule() from the instruction stream built
    // by instruction_generate(); consumed by umma_local_bwg_consume().
    pscUmmaTran local_bwg_tran_q[int][$];
    int         local_bwg_order_q[$];
    // Inflight UMMA instructions per local_bwg_id (issue order): one entry
    // pushed when a bus_id=2'b10 instruction is dispatched to the PpusData
    // path, popped when the dppu done-id sideband monitor sees BOTH PPUs
    // finished it (dut_dppu_2ppu mode). A bus_id=2'b01 release may only be
    // sent once the bwg_id's queue here is empty.
    pscUmmaTran inflight_umma_q[int][$];
    bit [31:0] name_barrier_reschk_vec;
    psctNBBase start_ptr, end_ptr;
    pscSingleton psc_singleton;
    bit sgIssueLastInstr[psctQppuId][psctSgId];
    bit sg_exit_pending[psctQppuId][psctSgId];
    bit sg_exit_uses_rm[psctQppuId][psctSgId];
    int unsigned generated_req_num;
    int unsigned dispatched_req_num;
    bit instruction_generate_done;
    typedef struct {
        psctBarrierID     bar_id;
        int unsigned      barrier_lifetime;
        psceBarrierMode   bar_mode;
        psctBarExpectCnt  bar_expect_cnt;
        bit               bar_wait_fence_flag;
        psctBarRedResult  bar_reduce_result;
        psctBarDepId      bar_dep_id;
        psctBarGroupNum   bar_group_number;
        psctBarSgIdInWg   bar_sg_id_in_wg;
        psctBarWgNum      bar_work_group_number;
        psctQppuId        qppu_id;
        psctSgId          group_number;
        bit               enable_ebb;
        bit               last_instr_of_sg;
    } pscsRandomBarrierReq;

    pscsRandomBarrierReq random_barrier_req_by_idx[int];

    function automatic bit random_barrier_slot_available(int req_idx);
        if (req_idx >= m_plusargs.req_num)
            return 1'b0;
        if (m_plusargs.req_bus_id[req_idx] != pscvInstr)
            return 1'b0;
        if (!m_plusargs.req_opcode_rand_en[req_idx])
            return 1'b0;
        if (m_plusargs.opcode_filter_str inside {"fcu", ""})
            return 1'b1;
        if (m_plusargs.opcode_filter_str == "fcu_utilization")
            return ((req_idx % 2) == 0);
        return 1'b0;
    endfunction

    function automatic int random_barrier_available_slot_num(int req_idx);
        int slot_num;

        slot_num = 0;
        for (int idx = req_idx; idx < m_plusargs.req_num; idx++) begin
            if ((m_plusargs.req_bus_id[idx] != pscvInstr) ||
                !m_plusargs.req_opcode_rand_en[idx])
                break;

            if (m_plusargs.opcode_filter_str == "fcu_utilization") begin
                if ((idx % 2) == 0)
                    slot_num++;
            end
            else begin
                if (!random_barrier_slot_available(idx))
                    break;
                slot_num++;
            end
        end
        return slot_num;
    endfunction

    function automatic bit random_barrier_can_start(
        int req_idx,
        pscsWorkGroupInfo group_info
    );
        int capacity;
        int required_slot_num;

        if (!m_plusargs.random_test_mode ||
            !random_barrier_slot_available(req_idx) ||
            (group_info.name_barrier_size <= 0) ||
            (group_info.sg_size <= 0))
            return 1'b0;

        capacity = m_plusargs.req_qppu_id_rand_en[req_idx] ? 32 : 16;
        if (group_info.sg_size < capacity)
            capacity = group_info.sg_size;

        required_slot_num = (capacity > 1) ? 2 : 1;
        return (random_barrier_available_slot_num(req_idx) >= required_slot_num);
    endfunction

    function automatic int random_barrier_expect_cnt(int max_expect_cnt);
        int legal_expect_cnt[$] = '{1, 2, 4, 8, 16, 32};
        int candidate_q[$];

        foreach (legal_expect_cnt[i]) begin
            if ((legal_expect_cnt[i] <= max_expect_cnt) &&
                ((max_expect_cnt == 1) || (legal_expect_cnt[i] > 1)))
                candidate_q.push_back(legal_expect_cnt[i]);
        end
        if (candidate_q.size() == 0)
            return 1;
        return candidate_q[$urandom_range(candidate_q.size() - 1, 0)];
    endfunction

    function automatic psctBarRedResult random_barrier_reduce_result(
        psceBarrierMode bar_mode
    );
        case (bar_mode)
            red_and,
            red_or:   return $urandom_range(1, 0);
            red_popc,
            count:    return $urandom_range(32, 0);
            default:  return '0;
        endcase
    endfunction

    function automatic bit random_barrier_all_sg_valid(
        pscSeqWgBatch batch,
        bit fixed_qppu,
        psctQppuId fixed_qppu_id
    );
        pscsWorkGroupInfo group_info = batch.group_info;
        int qppu_id;
        int group_number;
        int valid_sg_num;

        if ((group_info.sg_size <= 0) || (group_info.sg_size > 32))
            return 1'b0;
        if (fixed_qppu && (group_info.sg_size > 16))
            return 1'b0;

        valid_sg_num = 0;
        for (int qid = 0; qid < 4; qid++) begin
            for (int gid = 0; gid < 16; gid++) begin
                if (batch.generated_sg_active[qid][gid])
                    valid_sg_num++;
            end
        end
        if (valid_sg_num != group_info.sg_size)
            return 1'b0;

        for (int logical_sg_id = 0;
             logical_sg_id < group_info.sg_size;
             logical_sg_id++) begin
            if (fixed_qppu) begin
                qppu_id = fixed_qppu_id;
                group_number = logical_sg_id;
            end
            else begin
                qppu_id = logical_sg_id % 4;
                group_number = logical_sg_id / 4;
            end

            if (!batch.generated_sg_active[qppu_id][group_number])
                return 1'b0;
        end
        return 1'b1;
    endfunction

    function automatic void build_random_barrier_lifetime(
        int req_idx,
        pscSeqWgBatch batch
    );
        pscsWorkGroupInfo group_info = batch.group_info;
        int candidate_idx_q[$];
        int candidate_bar_id_q[$];
        int capacity;
        int request_num;
        int expect_cnt;
        int lifetime_kind;
        bit use_expect_cnt_zero;
        bit fixed_qppu;
        psctQppuId fixed_qppu_id;
        psctBarrierID bar_id;
        int unsigned barrier_lifetime;

        for (int idx = req_idx; idx < m_plusargs.req_num; idx++) begin
            if ((m_plusargs.req_bus_id[idx] != pscvInstr) ||
                !m_plusargs.req_opcode_rand_en[idx])
                break;

            if (m_plusargs.opcode_filter_str == "fcu_utilization") begin
                if ((idx % 2) == 0)
                    candidate_idx_q.push_back(idx);
            end
            else begin
                if (!random_barrier_slot_available(idx))
                    break;
                candidate_idx_q.push_back(idx);
            end
        end

        fixed_qppu = !m_plusargs.req_qppu_id_rand_en[req_idx];
        fixed_qppu_id = fixed_qppu ? m_plusargs.req_qppu_id[req_idx] : 0;
        capacity = fixed_qppu ? 16 : 32;
        if (group_info.sg_size < capacity)
            capacity = group_info.sg_size;
        if (candidate_idx_q.size() < capacity)
            capacity = candidate_idx_q.size();

        if ((capacity <= 0) || (group_info.name_barrier_size <= 0)) begin
            `uvm_fatal(
                "PSC_RANDOM_BARRIER_NO_RESOURCE",
                $sformatf(
                    {"Cannot build random barrier lifetime: req_idx=%0d ",
                     "wg=%0d sg_size=%0d nb_size=%0d available_slots=%0d"},
                    req_idx,
                    group_info.wg_number,
                    group_info.sg_size,
                    group_info.name_barrier_size,
                    candidate_idx_q.size()
                )
            )
        end

        use_expect_cnt_zero =
            (group_info.sg_size <= 32) &&
            (capacity == group_info.sg_size) &&
            random_barrier_all_sg_valid(
                batch,
                fixed_qppu,
                fixed_qppu_id
            ) &&
            ($urandom_range(7, 0) == 0);

        if (use_expect_cnt_zero) begin
            expect_cnt = 0;
            request_num = group_info.sg_size;
            lifetime_kind = 6;
        end
        else begin
            expect_cnt = random_barrier_expect_cnt(capacity);
            request_num = expect_cnt;
            lifetime_kind = $urandom_range(5, 0);
        end

        for (int offset = 0; offset < group_info.name_barrier_size; offset++) begin
            int candidate_id;
            candidate_id = (group_info.base + offset) % 32;
            if (!batch.generated_round_ids[candidate_id])
                candidate_bar_id_q.push_back(candidate_id);
        end
        barrier_lifetime = batch.generated_lifetime_valid ?
            batch.generated_lifetime : 0;
        if (candidate_bar_id_q.size() == 0) begin
            barrier_lifetime++;
            for (int offset = 0; offset < group_info.name_barrier_size; offset++)
                candidate_bar_id_q.push_back((group_info.base + offset) % 32);
        end
        bar_id = psctBarrierID'(candidate_bar_id_q[
            $urandom_range(candidate_bar_id_q.size() - 1, 0)]);

        for (int logical_sg_id = 0;
             logical_sg_id < request_num;
             logical_sg_id++) begin
            pscsRandomBarrierReq barrier_req;
            int request_idx;

            barrier_req = '{default:'0};
            request_idx = candidate_idx_q[logical_sg_id];
            barrier_req.bar_id = bar_id;
            barrier_req.barrier_lifetime = barrier_lifetime;
            barrier_req.bar_expect_cnt = expect_cnt;
            barrier_req.bar_wait_fence_flag = $urandom_range(1, 0);
            barrier_req.enable_ebb = !barrier_req.bar_wait_fence_flag;
            barrier_req.bar_dep_id = $urandom_range(7, 0);
            barrier_req.bar_sg_id_in_wg = logical_sg_id;
            barrier_req.bar_work_group_number = group_info.wg_number;

            if (fixed_qppu) begin
                barrier_req.qppu_id = fixed_qppu_id;
                barrier_req.group_number = logical_sg_id;
            end
            else begin
                barrier_req.qppu_id = logical_sg_id % 4;
                barrier_req.group_number = logical_sg_id / 4;
            end
            barrier_req.bar_group_number = barrier_req.group_number;

            if (use_expect_cnt_zero) begin
                if (request_num == 1)
                    barrier_req.bar_mode = sync;
                else if (logical_sg_id == request_num - 1)
                    barrier_req.bar_mode = exit;
                else if (logical_sg_id == 0)
                    barrier_req.bar_mode = sync;
                else if ((request_num > 2) && (logical_sg_id == 1))
                    barrier_req.bar_mode = arv;
                else
                    barrier_req.bar_mode = psceBarrierMode'($urandom_range(1, 0));
            end
            else begin
                case (lifetime_kind)
                    0: barrier_req.bar_mode = sync;
                    1: begin
                        if ((request_num == 1) ||
                            (logical_sg_id == request_num - 1))
                            barrier_req.bar_mode = sync;
                        else
                            barrier_req.bar_mode =
                                $urandom_range(1, 0) ? arv : sync;
                    end
                    2: barrier_req.bar_mode = red_and;
                    3: barrier_req.bar_mode = red_or;
                    4: barrier_req.bar_mode = red_popc;
                    5: barrier_req.bar_mode = count;
                    default: barrier_req.bar_mode = sync;
                endcase
            end

            barrier_req.bar_reduce_result =
                random_barrier_reduce_result(barrier_req.bar_mode);
            barrier_req.last_instr_of_sg = (barrier_req.bar_mode == exit);
            random_barrier_req_by_idx[request_idx] = barrier_req;
        end

        `uvm_info(
            get_type_name(),
            $sformatf(
                {"[PSC RANDOM BARRIER] Build complete lifetime: req_idx=%0d ",
                 "wg=%0d id=%0d lifetime=%0d kind=%0d expect_cnt=%0d ",
                 "request_num=%0d fixed_qppu=%0d qppu=%0d"},
                req_idx,
                group_info.wg_number,
                bar_id,
                barrier_lifetime,
                lifetime_kind,
                expect_cnt,
                request_num,
                fixed_qppu,
                fixed_qppu_id
            ),
            UVM_LOW
        )
    endfunction

    function automatic void apply_random_barrier_req(
        ref pscInstrInfo instr_info,
        pscsRandomBarrierReq barrier_req,
        psctPc pc
    );
        instr_info.opcode = OPCODE_BARRIER;
        instr_info.instr_type = pscvFCU;
        instr_info.pc = pc;
        instr_info.qppu_id = barrier_req.qppu_id;
        instr_info.group_number = barrier_req.group_number;
        instr_info.wg_number = barrier_req.bar_work_group_number;
        instr_info.last_instr_of_sg = barrier_req.last_instr_of_sg;
        instr_info.instr_info_s.bar_id = barrier_req.bar_id;
        instr_info.instr_info_s.barrier_lifetime =
            barrier_req.barrier_lifetime;
        instr_info.instr_info_s.bar_mode = barrier_req.bar_mode;
        instr_info.instr_info_s.bar_expect_cnt = barrier_req.bar_expect_cnt;
        instr_info.instr_info_s.bar_wait_fence_flag =
            barrier_req.bar_wait_fence_flag;
        instr_info.instr_info_s.bar_reduce_result =
            barrier_req.bar_reduce_result;
        instr_info.instr_info_s.bar_dep_id = barrier_req.bar_dep_id;
        instr_info.instr_info_s.bar_group_number =
            barrier_req.bar_group_number;
        instr_info.instr_info_s.bar_sg_id_in_wg =
            barrier_req.bar_sg_id_in_wg;
        instr_info.instr_info_s.bar_work_group_number =
            barrier_req.bar_work_group_number;
        instr_info.instr_info_s.enable_ebb = barrier_req.enable_ebb;
    endfunction

    function new(string name = "");
        super.new(name);
        m_plusargs = new("m_plusargs");
        psc_singleton = pscSingleton::get_instance();
        for(int qid = 0 ; qid < 4; qid ++)begin
            for(int sgId = 0; sgId < 16; sgId ++)begin
                sgIssueLastInstr[qid][sgId] = 1;
                sg_exit_pending[qid][sgId] = 0;
                sg_exit_uses_rm[qid][sgId] = 0;
            end
        end
    endfunction
    virtual task body();
        `uvm_info(get_type_name(),"Enter vseq body...",UVM_LOW)
        generated_req_num = 0;
        dispatched_req_num = 0;
        instruction_generate_done = 0;
        instruction_admit_done = !m_plusargs.ppusctrl_seq_en;
        work_group_initial_startup_done = !m_plusargs.ppusctrl_seq_en;
        wg_interleave_en = 0;
        void'($value$plusargs("wg_interleave_en=%d", wg_interleave_en));
        active_wg_batch.delete();
        wg_batch_q.delete();
        wg_generation_order.delete();
        wg_worker_order.delete();
        wg_initial_lock = new(1);
        wg_scheduler_activity = 0;
        wg_scheduler_timeout = 20000;
        void'($value$plusargs("wg_scheduler_timeout=%d", wg_scheduler_timeout));
        foreach (barrier_owner[bar_id])
            barrier_owner[bar_id] = null;
        foreach (sg_slot_owner[qppu_id, sg_id])
            sg_slot_owner[qppu_id][sg_id] = null;
        if (m_plusargs.ppusctrl_seq_en) begin
            barrier_send_gate = new("barrier_send_gate");
            barrier_send_gate.seq_config = m_config;
            barrier_send_gate.rm_vif = p_sequencer.m_pscPpusRm_sequencer.m_config.vif;
            uvm_config_db#(pscQppuCtrlBarrierGate)::set(
                null, "", "ppusctrl_barrier_send_gate", barrier_send_gate);
        end
        foreach (wg_barrier_initial_done[wg_id]) begin
            wg_barrier_clear_complete[wg_id] = 0;
            wg_barrier_initial_done[wg_id] = 0;
            wg_barrier_resource_allocated[wg_id] = 0;
            wg_barrier_initial_pending[wg_id] = 0;
            wg_barrier_reinitial_pending[wg_id] = 0;
            wg_barrier_needs_initial[wg_id] = 0;
            wg_barrier_lifetime_valid[wg_id] = 0;
            wg_barrier_current_lifetime[wg_id] = 0;
            wg_barrier_round_ids[wg_id] = '0;
            wg_barrier_next_lifetime_pending[wg_id] = 0;
            wg_barrier_next_lifetime[wg_id] = 0;
            wg_barrier_req_generated[wg_id] = 0;
            wg_barrier_req_driven[wg_id] = 0;
        end
        foreach (barrier_reduce_count_clear_seq[bar_id]) begin
            barrier_reduce_count_clear_seq[bar_id] = 0;
            barrier_reduce_count_clear_start[bar_id] = 0;
        end
        barrier_count_mode_ids = '0;
        barrier_noncount_mode_ids = '0;
        random_barrier_req_by_idx.delete();
        if (m_plusargs.ppusctrl_seq_en)
            prepare_work_group_batches();
        begin
            fork
                instruction_generate();
                if(m_plusargs.ppusctrl_seq_en)begin
                    fork
                        work_group_scheduler();
                        wg_barrier_update();
                        wg_barrier_clear_monitor();
                        barrier_reduce_count_clear_monitor();
                        barrier_request_drive_monitor(0);
                        barrier_request_drive_monitor(1);
                        barrier_request_drive_monitor(2);
                        barrier_request_drive_monitor(3);
                        instruction_dispatch(0);
                        instruction_dispatch(1);
                        instruction_dispatch(2);
                        instruction_dispatch(3);
                        last_instr_of_sg_update(0);
                        last_instr_of_sg_update(1);
                        last_instr_of_sg_update(2);
                        last_instr_of_sg_update(3);
                    join_none
                end
                if(m_plusargs.mma_seq_en)begin
                    if (m_plusargs.local_bwg_id_q.size() > 0) begin
                        // GAC local BWG flow: run the done monitor and the
                        // queue consumer in PARALLEL 鈥?the consume loop
                        // blocks in the release drain wait until the done
                        // monitor pops the inflight instructions, so the
                        // monitor must already be running when consume
                        // reaches its first release.
                        umma_local_bwg_schedule();
                        fork
                            umma_local_bwg_consume();
                            umma_local_bwg_done_monitor();
                            // MBALLOC/MBDEALLOC are transparent to the local
                            // BWG queues (schedule() skipped them), so they
                            // still need the ordinary dispatcher. It skips
                            // every non-mb instruction, so nothing is sent
                            // twice.
                            umma_mb_instr_dispatch();
                        join_none
                    end
                    else
                        umma_dispatch();
                end
            join_none;
            fork
                begin //time out
                    #40000000;
                    if(m_plusargs.ppusctrl_seq_en)begin
                        if(!instruction_generate_done || (generated_req_num != m_plusargs.req_num))begin
                            `uvm_error("PSC_REQ_GENERATE_NOT_COMPLETE",
                                $sformatf(
                                    {"Instruction generation is not complete: ",
                                     "expected_req_num=%0d generated_req_num=%0d remaining_req_num=%0d"},
                                    m_plusargs.req_num,
                                    generated_req_num,
                                    m_plusargs.req_num - generated_req_num
                                ))
                        end
                        if(dispatched_req_num != m_plusargs.req_num)begin
                            `uvm_error("PSC_REQ_DISPATCH_NOT_COMPLETE",
                                $sformatf(
                                    {"Instruction dispatch is not complete: ",
                                     "expected_req_num=%0d generated_req_num=%0d dispatched_req_num=%0d remaining_req_num=%0d ",
                                     "instr_info_q_size={%0d,%0d,%0d,%0d}"},
                                    m_plusargs.req_num,
                                    generated_req_num,
                                    dispatched_req_num,
                                    m_plusargs.req_num - dispatched_req_num,
                                    instr_info_q[0].size(),
                                    instr_info_q[1].size(),
                                    instr_info_q[2].size(),
                                    instr_info_q[3].size()
                                ))
                        end
                    end
                end
                begin
                    int idle_cnter;
                    int not_idle_cnter;
                    int mma_idle_cnter;
                    int dppu_idle_cnter;
                    // dut_dppu_2ppu mode: also watch u_ppu1's ppu_mma_idle
                    // (pscPsd2Mma_1_vif); pscPsd2Mma_vif is u_ppu0's if in
                    // that mode and dut_mma's otherwise.
                    bit ppu1_watch;
                    bit dppu_watch;
                    ppu1_watch = m_config.is_dut_dppu_2ppu_mode
                                 && (m_config.pscPsd2Mma_1_vif != null);
                    // In dut_dppu_2ppu mode the real gc_dppu_mma_ctrl exists and
                    // the simulation must not end while it is still busy. The
                    // live handle is the only source of truth here; the pinned
                    // config pin is a legacy-mode placeholder that psc_tb drives
                    // to 1, so it must not short-circuit the real sample.
                    dppu_watch = m_config.is_dut_dppu_2ppu_mode
                                 && (m_config.pscDppuMmaIdle_vif != null);
                    #30000
                    forever begin
                        bit all_idle;
                        bit dppu_idle_now;
                        @(m_config.pscPsd2Mma_vif.mon_ck);
                        // dppu idle: live sample through the done-if in
                        // dut_dppu_2ppu mode, else the pinned legacy pin.
                        dppu_idle_now = dppu_watch
                            ? (m_config.pscDppuMmaIdle_vif.dppu_mma_idle == 1)
                            : (m_config.dppu_mma_idle == 1);
                        // all_idle only when every watched side is idle;
                        // any busy side keeps not_idle_cnter counting so
                        // alternating activity can never reset it.
                        all_idle = (m_config.pscPpusData_vif.ppusctrl_idle == 1)
                                && (m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle == 1)
                                && dppu_idle_now
                                && (!ppu1_watch || (m_config.pscPsd2Mma_1_vif.mon_ck.ppu_mma_idle == 1));
                        if(m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle == 1)
                            mma_idle_cnter += 1;
                        else
                            mma_idle_cnter = 0;
                        // per-cycle dppu idle streak, same sampling rate as the
                        // other counters (one sample per clock edge)
                        if(dppu_idle_now)
                            dppu_idle_cnter += 1;
                        else
                            dppu_idle_cnter = 0;
                        if(all_idle) begin
                            idle_cnter += 1;
                            not_idle_cnter = 0;
                        end
                        else begin
                            not_idle_cnter += 1;
                            idle_cnter = 0;
                        end
                        if ((idle_cnter == 100) || ((idle_cnter == 0) && (not_idle_cnter % 50000 == 0)))
                            `uvm_info(get_type_name(),
                                $sformatf("[PSC SEQ] idle_cnter reached 29: all_idle=%0d ppusctrl_idle=%0d ppu0=%0d dppu=%0d ppu1w=%0d ppu1=%0d mma_idle_cnter=%0d dppu_idle_cnter=%0d @%0t",
                                    all_idle,
                                    m_config.pscPpusData_vif.ppusctrl_idle,
                                    m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle,
                                    dppu_idle_now,
                                    ppu1_watch,
                                    ppu1_watch ? m_config.pscPsd2Mma_1_vif.mon_ck.ppu_mma_idle : 1'bx,
                                    mma_idle_cnter, dppu_idle_cnter, $time), UVM_LOW)
                        if(idle_cnter >= 30 && mma_idle_cnter >= 30
                           // dut_dppu_2ppu: dppu must stay idle for 200 cycles
                           // before the simulation is allowed to end
                           && (!m_config.is_dut_dppu_2ppu_mode || (dppu_idle_cnter >= 200))
                           && (mb_instr_pending() == 0) &&
                           (!m_plusargs.ppusctrl_seq_en ||
                            (instruction_generate_done && instruction_admit_done &&
                             work_group_initials_idle() &&
                             (dispatched_req_num == m_plusargs.req_num))))
                            break;
                        if(not_idle_cnter >= 1000000)
                            break;
                    end
                    if(not_idle_cnter >= 1000000)
                        `uvm_error(get_type_name(),
                            $sformatf("watchdog timeout: DUT not idle for %0d samples (ppusctrl_idle=%0d dppu_mma_idle = %0d ppu0_mma_idle=%0d ppu1_mma_idle=%0d ppu1_watch=%0d), aborting vseq",
                                not_idle_cnter,
                                m_config.pscPpusData_vif.ppusctrl_idle,
                                (m_config.pscDppuMmaIdle_vif == null) ? m_config.dppu_mma_idle : m_config.pscDppuMmaIdle_vif.dppu_mma_idle,
                                m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle,
                                ppu1_watch ? m_config.pscPsd2Mma_1_vif.mon_ck.ppu_mma_idle : 1'bx,
                                ppu1_watch))
                end
            join_any
        end
        if(m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle != 1) begin
            `uvm_error(get_type_name(),
                $sformatf("ppu_mma_idle is not 1 at simulation end, actual=%0d", m_config.pscPsd2Mma_vif.mon_ck.ppu_mma_idle))
        end
        if(m_config.is_dut_dppu_2ppu_mode && (m_config.pscPsd2Mma_1_vif != null)
            && (m_config.pscPsd2Mma_1_vif.mon_ck.ppu_mma_idle != 1)) begin
            `uvm_error(get_type_name(),
                $sformatf("ppu1 ppu_mma_idle is not 1 at simulation end, actual=%0d", m_config.pscPsd2Mma_1_vif.mon_ck.ppu_mma_idle))
        end
        if(m_config.is_dut_dppu_2ppu_mode && (m_config.pscDppuMmaIdle_vif != null)
            && (m_config.pscDppuMmaIdle_vif.dppu_mma_idle != 1)) begin
            `uvm_error(get_type_name(),
                $sformatf("dppu_mma_idle is not 1 at simulation end, actual=%0d", m_config.pscDppuMmaIdle_vif.dppu_mma_idle))
        end
        `uvm_info(get_type_name(),"Quie vseq bdy...",UVM_LOW)
    endtask

    virtual function void prepare_work_group_batches();
        int wg_count;
        pscSeqWgBatch batch;
        wg_count = m_plusargs.work_group_number_q.size();
        if ((m_plusargs.name_barrier_q.size() < wg_count) ||
            (m_plusargs.group_number_per_wg_q.size() < wg_count) ||
            (m_plusargs.name_barrier_base_q.size() < wg_count) ||
            (m_plusargs.state_set_q.size() < wg_count) ||
            (m_plusargs.uvm_id_q.size() < wg_count)) begin
            `uvm_fatal("PSC_WG_CONFIG_MISSING", $sformatf(
                "Incomplete configuration for %0d WG instance(s)", wg_count))
        end
        // Preserve initialization-only entries. After generation, unused
        // conflicting entries are excluded from runtime resource handoffs.
        for (int idx = 0; idx < wg_count; idx++) begin
            batch = new;
            batch.batch_index = idx;
            batch.group_info.wg_number = m_plusargs.work_group_number_q.pop_front();
            batch.group_info.name_barrier_size = m_plusargs.name_barrier_q.pop_front();
            batch.group_info.sg_size = m_plusargs.group_number_per_wg_q.pop_front();
            batch.group_info.base = m_plusargs.name_barrier_base_q.pop_front();
            batch.group_info.state_set = m_plusargs.state_set_q.pop_front();
            batch.group_info.uvm_id = m_plusargs.uvm_id_q.pop_front();
            if (batch.group_info.sg_size == 0)
                `uvm_fatal("PSC_WG_SG_SIZE_ZERO", "sg_size can not be 0, check your test")
            batch.generated_sg_remaining = batch.group_info.sg_size;
            wg_generation_order.push_back(batch);
            if (!wg_batch_q.exists(batch.group_info.wg_number))
                wg_worker_order.push_back(batch.group_info.wg_number);
            wg_batch_q[batch.group_info.wg_number].push_back(batch);
        end
    endfunction

    virtual task instruction_generate();
        int sg_cnter = 0;
        int wg_batch_index = 0;
        int wg_generate_cursor[psctWgId];
        uvm_cmdline_processor wg_clp = uvm_cmdline_processor::get_inst();
        bit have_current_group_info = 0;
        int wg_id;
        psctNBBase start_ptr, end_ptr;
        int m_pc;
        int ldgstl_b2b_pair_qppu_id;
        pscsWorkGroupInfo group_info;
        pscSeqWgBatch current_batch;
        bit pc_toggle = m_plusargs.pc_toggle_en || m_plusargs.pc_hi_toggle_en;
        longint unsigned pc_hi_base = m_plusargs.pc_hi_base;
        psctPc pc_seq[8];
        // GAC local BWG streaming state (index-advanced, queues kept intact
        // for umma_local_bwg_schedule): cur_local_bwg_id = bwg_id assigned to
        // the current instruction, local_bwg_instr_left = instructions
        // remaining for that bwg_id, cur_ppu0/1_ls_vbase = per-PPU ls_vbase.
        // Sentinel: -2 = no bwg assigned (empty stream / before the first
        // entry); -1 = stream entry explicitly asks for a RANDOM bwg_id
        // (local_bwg_id stays unconstrained, no GAC assign/release messages);
        // >= 0 = fixed streamed bwg_id.
        int cur_local_bwg_id = -2;
        int local_bwg_instr_left = 0;
        int cur_ppu0_ls_vbase = 0;
        int cur_ppu1_ls_vbase = 0;
        int local_bwg_stream_idx = 0;
        pc_seq[0] = 0;
        pc_seq[1] = 6'b111111;
        pc_seq[2] = 8'b01010101;
        pc_seq[3] = 8'b10101010;
        // pc_hi_toggle_en: alternate each instruction between a LOW region and
        // a HIGH region so the upper PC_plus_one bits both rise and fall inside
        // one simulation. A fixed +pc_base holds the high bits at 1 for the
        // whole run and would score no toggle at all, so the high value has to
        // be re-selected per instruction.
        //
        // IMPORTANT: the two regions must not collide once the PC is used as a
        // 32-bit key. The bench keeps many PC-keyed tables typed `int`
        // (pc_instrinfo_table, instr_info_table, opcode_index, uvm_id_by_pc,
        // umma_trace, ...), so a HIGH pc is truncated to its low 32 bits when it
        // is used as a key. If both regions used the same small indices, a HIGH
        // instruction and a LOW instruction would land on the same key and the
        // checkers would report duplicate/false-mismatch errors. Keeping the LOW
        // region in its own disjoint band makes every truncated key unique. The
        // toggle is scored on the PC_plus_one PORT, not on the key width, so no
        // table has to be widened for this.
        if (m_plusargs.pc_hi_toggle_en) begin : pc_hi_seq
            longint unsigned hi = pc_hi_base;
            for (int p = 0; p < 8; p++) begin
                if ((p % 2) == 0)
                    pc_seq[p] = psctPc'(PC_HI_TOGGLE_LOW_BASE + longint'(p / 2));
                else
                    pc_seq[p] = psctPc'(hi + longint'(p / 2));
            end
        end
        if ((m_plusargs.opcode_filter_str == "ldgstl_b2b") && ((m_plusargs.req_num % 2) != 0)) begin
            `uvm_error("LDGSTL_B2B random test",$sformatf("req_num must be even, current req_num=%0d",m_plusargs.req_num))
        end
        for(int ii = 0; ii < m_plusargs.req_num; ii++)begin
            pscInstrInfo instr_info;
            pscUmmaTran umma_tran;
            bit use_planned_random_barrier;
            bit allow_random_barrier_start;
            pscSeqWgRequest request_entry;
            pscsRandomBarrierReq planned_random_barrier;
            psctPc cur_pc;
            int explicit_wg;
            int explicit_batch_index;
            psctWgId explicit_wg_id;
            string explicit_wg_arg;
            instr_info = new("instr_info");
            use_planned_random_barrier = 1'b0;
            allow_random_barrier_start = 1'b0;
            // PC is the DV correlation key packed into every PC_plus_one
            // field. A non-zero +pc_base shifts it so the upper bits toggle,
            // which the plain 0..req_num-1 counter never reaches.
            cur_pc = pc_toggle ? pc_seq[ii % (m_plusargs.pc_hi_toggle_en ? 8 : 4)]
                               : (m_pc + longint'(m_plusargs.pc_base));
            if ((m_plusargs.opcode_filter_str inside {
                    "ldgstl_b2b",
                    "64bit_load_b2b",
                    "32bit_load_b2b",
                    "rand_load_b2b",
                    "64bit_store_b2b",
                    "32bit_store_b2b",
                    "rand_store_b2b",
                    "fcu_utilization"
                }) && ((ii % 2) == 0)) begin
                ldgstl_b2b_pair_qppu_id = $urandom_range(0, 3);
            end
            if(m_plusargs.mma_seq_en)begin
                if ((m_plusargs.req_opcode[ii] inside {umma_opcodes}) ||
                    (m_plusargs.req_opcode[ii] == -1 && m_plusargs.is_umma_random_slot(ii))) begin
                    // GAC local BWG streaming advance (always on): when the
                    // current bwg_id has run out of instructions, advance the
                    // stream index (skipping zero-instruction ids) until one
                    // with instructions is found or the stream is exhausted.
                    // The plusarg queues stay intact (no pop): the scheduler
                    // reads them again. Empty queues (no +local_bwg_id_seq)
                    // leave cur_local_bwg_id=-2 so local_bwg_id/ls_vbase stay
                    // unconstrained; a -1 entry asks for a RANDOM bwg_id
                    // (no pinning, no GAC assign/release for it); after
                    // exhaustion the last bwg_id applies.
                    while ((local_bwg_instr_left == 0) &&
                           (local_bwg_stream_idx < m_plusargs.local_bwg_id_q.size())) begin
                        cur_local_bwg_id = m_plusargs.local_bwg_id_q[local_bwg_stream_idx];
                        local_bwg_instr_left = m_plusargs.local_bwg_instr_num_q[local_bwg_stream_idx];
                        cur_ppu0_ls_vbase = m_plusargs.ppu0_ls_vbase_q[local_bwg_stream_idx];
                        cur_ppu1_ls_vbase = m_plusargs.ppu1_ls_vbase_q[local_bwg_stream_idx];
                        local_bwg_stream_idx++;
                        `uvm_info(get_type_name(), $sformatf("[PSC SEQ] local bwg stream: assign bwg_id=%0d instr_num=%0d ppu0_ls_vbase=0x%0h ppu1_ls_vbase=0x%0h",
                                cur_local_bwg_id, local_bwg_instr_left, cur_ppu0_ls_vbase, cur_ppu1_ls_vbase), UVM_LOW)
                    end
                    if (local_bwg_instr_left > 0 &&
                        !(m_plusargs.req_opcode[ii] inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC}))
                        local_bwg_instr_left--;
                    umma_tran = new("umma_tran");
                    assert(umma_tran.randomize() with {
                        pc == cur_pc;
                        `UMMA_DISPATCH_INSTR(a_keep)
                        `UMMA_DISPATCH_INSTR(a_ls_desc)
                        `UMMA_DISPATCH_INSTR(a_neg)
                        `UMMA_DISPATCH_INSTR(a_reuse)
                        `UMMA_DISPATCH_INSTR(a_trans)
                        `UMMA_DISPATCH_INSTR(a_type)
                        `UMMA_DISPATCH_INSTR(acc)
                        `UMMA_DISPATCH_INSTR(aloc)
                        `UMMA_DISPATCH_INSTR(b_buf_sel)
                        `UMMA_DISPATCH_INSTR(b_keep)
                        `UMMA_DISPATCH_INSTR(b_ls_desc)
                        `UMMA_DISPATCH_INSTR(b_neg)
                        `UMMA_DISPATCH_INSTR(b_reuse)
                        `UMMA_DISPATCH_INSTR(b_trans)
                        `UMMA_DISPATCH_INSTR(b_type)
                        `UMMA_DISPATCH_INSTR(bs)
                        `UMMA_DISPATCH_INSTR(bs_type)
                        `UMMA_DISPATCH_INSTR(d_mb_addr)
                        `UMMA_DISPATCH_INSTR(d_type)
                        `UMMA_DISPATCH_INSTR(decompress)
                        `UMMA_DISPATCH_INSTR(dscale)
                        `UMMA_DISPATCH_INSTR(int_clamp)
                        `UMMA_DISPATCH_INSTR(kind)
                        // local_bwg_id: pinned per-instruction only when the
                        // stream has no bwg assigned yet (empty queue). It
                        // rides the COMMON info beat 鈥?comInfo_pack() copies
                        // this tran member into it 鈥?not the payload pkt.
                        m_plusargs.local_bwg_id_q.size() == 0 && m_plusargs.req_local_bwg_id[ii] != -1 -> umma_tran.local_bwg_id == m_plusargs.req_local_bwg_id[ii];
                        `UMMA_DISPATCH_INSTR(ls_desc)
                        `UMMA_DISPATCH_INSTR(m_size)
                        `UMMA_DISPATCH_INSTR(mask_data)
                        `UMMA_DISPATCH_INSTR(mask_en)
                        `UMMA_DISPATCH_INSTR(max_shift)
                        `UMMA_DISPATCH_INSTR(mb_addr)
                        `UMMA_DISPATCH_INSTR(mbar_addr)
                        `UMMA_DISPATCH_INSTR(meta_mb_addr)
                        `UMMA_DISPATCH_INSTR(multicast)
                        `UMMA_DISPATCH_INSTR(n_size)
                        `UMMA_DISPATCH_INSTR(sfa_id)
                        `UMMA_DISPATCH_INSTR(sfa_mb_addr)
                        `UMMA_DISPATCH_INSTR(sfb_id)
                        `UMMA_DISPATCH_INSTR(sfb_mb_addr)
                        `UMMA_DISPATCH_INSTR(shape)
                        `UMMA_DISPATCH_INSTR(sp)
                        `UMMA_DISPATCH_INSTR(sp_sel)
                        `UMMA_DISPATCH_INSTR(wg_mask)
                        `UMMA_DISPATCH_INSTR(ws)
                        
                        if(m_plusargs.req_opcode[ii] != -1){
                            umma_tran.opcode == m_plusargs.req_opcode[ii];
                        }
                        else if(!m_config.is_dut_dppu_2ppu_mode){
                            umma_tran.opcode inside{OPCODE_G_TEMBAR, OPCODE_G_UMMA, OPCODE_G_MBSHIFT, OPCODE_G_LDLSTMB}; 
                        }
                        else {
                            umma_tran.opcode inside {OPCODE_G_TEMBAR, OPCODE_G_UMMA, OPCODE_G_MBSHIFT, OPCODE_G_LDLSTMB};
                        }
                        `UMMA_DISPATCH_COMMON(wg_cnt)
                        //`UMMA_DISPATCH_COMMON(ppu_id)
                        `UMMA_DISPATCH_COMMON(qppu_id)
                        `UMMA_DISPATCH_COMMON(group_number)
                        `UMMA_DISPATCH_COMMON(age)
                        // GAC local BWG streaming (always on): instruction
                        // transactions carry bus_id=2'b10; when the stream has
                        // a bwg assigned (cur_local_bwg_id >= 0) also pin the
                        // local_bwg_id 鈥?which rides the COMMON info beat, not
                        // the per-opcode payload pkt 鈥?plus the entering PPU's
                        // ls_vbase.
                        umma_tran.bus_id == 2'b10;
                        if (cur_local_bwg_id >= 0 &&
                            !(umma_tran.opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC})) {
                            // The tran's top-level local_bwg_id is the one
                            // source: comInfo_pack() copies it into the
                            // common-pkt member of whichever direction is
                            // packed (the per-opcode payload pkt no longer
                            // carries it).
                            umma_tran.local_bwg_id == cur_local_bwg_id[8:0];
                            // ls_vbase is selected by the entering PPU side
                            // (ppu_id randomized above): PPU1 takes
                            // cur_ppu1_ls_vbase, PPU0 takes cur_ppu0_ls_vbase.
                            umma_tran.ppu_id == 1'b1 -> umma_tran.ls_vbase == cur_ppu1_ls_vbase;
                            umma_tran.ppu_id == 1'b0 -> umma_tran.ls_vbase == cur_ppu0_ls_vbase;
                        }
                        // G_MBALLOC payload dispatch; dealloc is derived by bench
                        `UMMA_DISPATCH_COMMON(alloc_size)
                        `UMMA_DISPATCH_COMMON(mode)
                        `UMMA_DISPATCH_COMMON(align)
                        `UMMA_DISPATCH_COMMON(bwg_id)
                        `UMMA_DISPATCH_COMMON(dest_gr_en)
                        `UMMA_DISPATCH_COMMON(dest_gr_paddr)
                        `UMMA_DISPATCH_COMMON(dest_gp_addr)
                        `UMMA_DISPATCH_COMMON(wr_dec_id)
                        `UMMA_DISPATCH_COMMON(dealloc_mask)

                        if(umma_tran.wg_cnt == 0 && (!m_config.is_dut_dppu_2ppu_mode)){
                            umma_tran.ppu_id == m_plusargs.ppu_id;
                        }else {
                            `UMMA_DISPATCH_COMMON(ppu_id)
                        }

                        if(umma_tran.opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC} && m_config.is_dut_dppu_2ppu_mode){
                            umma_tran.trans_type == umavMbAlloc;
                        }
                        else if(m_config.is_dut_dppu_2ppu_mode && umma_tran.wg_cnt == 1){
                            umma_tran.trans_type == umavPsd2dppumma;
        
                        }
                        else if(umma_tran.wg_cnt == 1'b1){
                            umma_tran.trans_type == umavDppu2ppumma;
                        }
                        else{
                            umma_tran.trans_type == umavPsd2ppumma;
                        }
                    })
                    begin
                        int issue_gap;
                        issue_gap = umma_tran.ppu_id ? m_plusargs.req_ppu1_mma_issue_gap_cycle[ii] : m_plusargs.req_ppu0_mma_issue_gap_cycle[ii];
                        if (m_plusargs.random_test_mode && issue_gap == -1 &&
                            umma_tran.opcode inside {OPCODE_G_UMMA, OPCODE_G_TEMBAR, OPCODE_G_MBSHIFT, OPCODE_G_LDLSTMB})
                            issue_gap = $urandom_range(3, 0);
                        umma_tran.issue_gap_cycle = issue_gap;
                    end
                    umma_tran.mma_pack();
                    `uvm_info(get_type_name(), $sformatf("Get umma tran %s", umma_tran.sprint()), UVM_LOW)
                    umma_info_q.push_back(umma_tran);

                    if(umma_tran.opcode == OPCODE_G_MBALLOC && umma_tran.wg_cnt == 1'b1 && umma_tran.mode inside {MBALLOC_PAIRSYNC, MBALLOC_PAIRASYNC}) begin
                        pscUmmaTran umma_tran_cp;

                        $cast(umma_tran_cp, umma_tran.clone());
                        umma_tran_cp.ppu_id = ~umma_tran.ppu_id;
                        // Streaming: the mirrored PPU carries its own side's
                        // ls_vbase for the same local_bwg_id (fixed entries
                        // only; -1 random / -2 none leave it as randomized).
                        if (cur_local_bwg_id >= 0)
                            umma_tran_cp.ls_vbase = umma_tran_cp.ppu_id ? cur_ppu1_ls_vbase : cur_ppu0_ls_vbase;
                        umma_tran_cp.issue_gap_cycle = umma_tran_cp.ppu_id ? m_plusargs.req_ppu1_mma_issue_gap_cycle[ii] : m_plusargs.req_ppu0_mma_issue_gap_cycle[ii];
                        umma_tran_cp.mma_pack();
                        umma_info_q.push_back(umma_tran_cp);
                    end
                end
            end

            if(m_plusargs.ppusctrl_seq_en)begin
                // In explicit mode each request selects its own WG. Generation
                // never waits for hardware EXIT and may return to an active WG.
                if (wg_interleave_en) begin
                    if (!wg_clp.get_arg_value($sformatf("+req%0d_work_group_number=", ii), explicit_wg_arg))
                        `uvm_fatal("PSC_REQ_WG_MISSING", $sformatf("req%0d needs work_group_number in interleaved mode", ii))
                    if (($sscanf(explicit_wg_arg, "%d", explicit_wg) != 1) ||
                        (explicit_wg < 0) || (explicit_wg > 63))
                        `uvm_fatal("PSC_REQ_WG_INVALID", $sformatf("Invalid WG for req%0d: %s", ii, explicit_wg_arg))
                    explicit_wg_id = psctWgId'(explicit_wg);
                    if (!wg_batch_q.exists(explicit_wg_id))
                        `uvm_fatal("PSC_REQ_WG_NOT_CONFIGURED", $sformatf("req%0d references unconfigured WG%0d", ii, explicit_wg))
                    if (!wg_generate_cursor.exists(explicit_wg_id))
                        wg_generate_cursor[explicit_wg_id] = 0;
                    explicit_batch_index = wg_generate_cursor[explicit_wg_id];
                    if ((explicit_batch_index < wg_batch_q[explicit_wg_id].size()) &&
                        (wg_batch_q[explicit_wg_id][explicit_batch_index].generated_sg_remaining == 0)) begin
                        explicit_batch_index++;
                        wg_generate_cursor[explicit_wg_id] = explicit_batch_index;
                    end
                    if (explicit_batch_index >= wg_batch_q[explicit_wg_id].size())
                        `uvm_fatal("PSC_REQ_WG_INSTANCE_MISSING", $sformatf("No next instance of WG%0d for req%0d", explicit_wg, ii))
                    current_batch = wg_batch_q[explicit_wg_id][explicit_batch_index];
                    group_info = current_batch.group_info;
                    sg_cnter = current_batch.generated_sg_remaining;
                    have_current_group_info = 1;
                end
                if(m_plusargs.req_bus_id[ii] == pscvState)begin
                    gac2cbctrl_us_flush_inv_t state;
                    state.stateload_cfi_op = m_plusargs.req_stateload_cfi_op[ii];
                    state.stateload_cfi_type = m_plusargs.req_stateload_cfi_type[ii];
                    state.cfi_datacache = m_plusargs.req_cfi_datacache[ii];
                    state.cfi_mbarcache = m_plusargs.req_cfi_mbarcache[ii];
                    state.cfi_inject = m_plusargs.req_cfi_inject[ii];
                    if (have_current_group_info) begin
                        state.wg_num = group_info.wg_number;
                        state.uvm_id = group_info.uvm_id;
                    end
                    else begin
                        if (wg_generation_order.size() == 0)
                            `uvm_fatal("PSC_WG_CONFIG_MISSING", "No WG configuration for state request")
                        state.wg_num = wg_generation_order[0].group_info.wg_number;
                        state.uvm_id = wg_generation_order[0].group_info.uvm_id;
                    end
                    generated_req_num++;
                    if (have_current_group_info) begin
                        request_entry = new;
                        request_entry.is_state = 1;
                        request_entry.state_cfi = state;
                        configure_request_wait(request_entry, ii, current_batch);
                        current_batch.requests.push_back(request_entry);
                    end
                    else begin
                        // Preserve state requests preceding the first WG initial.
                        stateload_cfi(state);
                        dispatched_req_num++;
                    end
                    continue;
                end
                if(!wg_interleave_en && (sg_cnter == 0))begin
                    if (wg_batch_index >= wg_generation_order.size()) begin
                        `uvm_fatal("PSC_WG_CONFIG_MISSING", $sformatf(
                            "No WG configuration for req_idx=%0d batch_index=%0d",
                            ii, wg_batch_index))
                    end
                    current_batch = wg_generation_order[wg_batch_index];
                    wg_batch_index++;
                    group_info = current_batch.group_info;
                    have_current_group_info = 1;
                    sg_cnter = group_info.sg_size;
                end
                if (random_barrier_req_by_idx.exists(ii)) begin
                    planned_random_barrier = random_barrier_req_by_idx[ii];
                    random_barrier_req_by_idx.delete(ii);
                    use_planned_random_barrier = 1'b1;
                end
                else begin
                    allow_random_barrier_start =
                        !wg_interleave_en && random_barrier_can_start(ii, group_info);
                end
                `uvm_info(get_type_name(), $sformatf("[PSC SEQ] Instr Gen %0d", m_plusargs.req_opcode[ii]),UVM_LOW)
                assert(instr_info.randomize() with{
                    if (use_planned_random_barrier) {
                        opcode == OPCODE_BARRIER;
                    }
                    if (m_plusargs.random_test_mode &&
                        m_plusargs.req_opcode_rand_en[ii] &&
                        !use_planned_random_barrier &&
                        !allow_random_barrier_start) {
                        opcode != OPCODE_BARRIER;
                    }
                    !m_plusargs.req_opcode_rand_en[ii] -> opcode == m_plusargs.req_opcode[ii];
                    // "umma": keep the random opcode inside the UMMA family
                    // (G_UMMA/G_TEMBAR/G_MBSHIFT/G_LDLSTMB/G_MBALLOC) so the
                    // dut_dppu_2ppu random tests stay on the mma path.
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "umma") {opcode inside {umma_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "all") {opcode inside {all_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "mem") {opcode inside {mem_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "fcu") {opcode inside {fcu_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "fp64") {opcode inside {fp64_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "other") {opcode inside {all_opcodes}; !(opcode inside {mem_opcodes, fcu_opcodes, fp64_opcodes});}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "tr_read_slot") {opcode inside {tr_read_slot_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "tr_ram") {opcode inside {cb_tr_ram_random_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "instr_fifo") {opcode inside {instr_fifo_random_opcodes};}
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "ldgstl_b2b") {
                        if ((ii % 2) == 0) {
                            opcode == OPCODE_LDGSTL;
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "64bit_load_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_LOAD, OPCODE_LOADP, OPCODE_LOADG};
                            src0_ext == 1;
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "32bit_load_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_LOAD, OPCODE_LOADP, OPCODE_LOADG};
                            src0_ext == 0;
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "rand_load_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_LOAD, OPCODE_LOADP, OPCODE_LOADG};
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "64bit_store_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_STORE, OPCODE_STOREP, OPCODE_STOREG};
                            src0_ext == 1;
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "32bit_store_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_STORE, OPCODE_STOREP, OPCODE_STOREG};
                            src0_ext == 0;
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "rand_store_b2b") {
                        if ((ii %2) == 0) {
                            opcode inside {OPCODE_STORE, OPCODE_STOREP, OPCODE_STOREG};
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.req_opcode_rand_en[ii] && m_plusargs.opcode_filter_str == "fcu_utilization") {
                        if ((ii %2) == 0) {
                            opcode inside {fcu_opcodes};
                        }
                        else {
                            (opcode inside {ldgstl_b2b_target_opcodes});
                        }
                    }
                    if (m_plusargs.opcode_filter_str inside {"ldgstl_b2b", "64bit_load_b2b", "32bit_load_b2b", "rand_load_b2b", "64bit_store_b2b",
                        "32bit_store_b2b", "rand_store_b2b", "fcu_utilization"}) {
                        qppu_id == ldgstl_b2b_pair_qppu_id;
                    }
                    else {
                        !m_plusargs.req_qppu_id_rand_en[ii] -> qppu_id == m_plusargs.req_qppu_id[ii];
                    }
                    wg_number == group_info.wg_number;
                    pc == cur_pc;
                    last_instr_of_sg ==
                        ((opcode == OPCODE_EXIT) ||
                         ((opcode == OPCODE_BARRIER) &&
                          (instr_info_s.bar_mode == exit)));
                    !m_plusargs.req_group_number_rand_en[ii] -> group_number == m_plusargs.req_group_number[ii];
                    !m_plusargs.req_only_ebb_flag_rand_en[ii] -> instr_info_s.only_ebb_flag == m_plusargs.req_only_ebb_flag[ii];
                    !m_plusargs.req_src0_ext_rand_en[ii] -> instr_info_s.src0_ext == m_plusargs.req_src0_ext[ii];
                    !m_plusargs.req_src1_ext_rand_en[ii] -> instr_info_s.src1_ext == m_plusargs.req_src1_ext[ii];
                    !m_plusargs.req_mem_format_rand_en[ii] -> instr_info_s.mem_format == m_plusargs.req_mem_format[ii];
                    !m_plusargs.req_match_bitwidth_rand_en[ii] -> instr_info_s.match_bitwidth == m_plusargs.req_match_bitwidth[ii];
                    !m_plusargs.req_reduce_format_rand_en[ii] -> instr_info_s.reduce_format == m_plusargs.req_reduce_format[ii];
                    !m_plusargs.req_atom_op_rand_en[ii] -> instr_info_s.atom_op == m_plusargs.req_atom_op[ii];
                    !m_plusargs.req_atom_format_rand_en[ii] -> instr_info_s.atom_format == m_plusargs.req_atom_format[ii];
                    !m_plusargs.req_loadred_format_rand_en[ii] -> instr_info_s.loadred_format == m_plusargs.req_loadred_format[ii];
                    !m_plusargs.req_reduce_operand_rand_en[ii] -> instr_info_s.reduce_operand == m_plusargs.req_reduce_operand[ii];
                    !m_plusargs.req_prefetch_size_rand_en[ii] -> instr_info_s.prefetch_size == m_plusargs.req_prefetch_size[ii];
                    !m_plusargs.req_cctrl_op_rand_en[ii] -> instr_info_s.cctrl_op == m_plusargs.req_cctrl_op[ii];
                    !m_plusargs.req_cache_ext_rand_en[ii] -> instr_info_s.cache_ext == m_plusargs.req_cache_ext[ii];
                    !m_plusargs.req_mshape_rand_en[ii] -> instr_info_s.mshape == m_plusargs.req_mshape[ii];
                    !m_plusargs.req_mnum_rand_en[ii] -> instr_info_s.mnum == m_plusargs.req_mnum[ii];
                    !m_plusargs.req_mfmt_rand_en[ii] -> instr_info_s.mfmt == m_plusargs.req_mfmt[ii];
                    !m_plusargs.req_ldgstl_cp_size_rand_en[ii] -> instr_info_s.ldgstl_cp_size == m_plusargs.req_ldgstl_cp_size[ii];
                    !m_plusargs.req_g_rcnt_imm_rand_en[ii] -> instr_info_s.g_rcnt_imm == m_plusargs.req_g_rcnt_imm[ii];
                    !m_plusargs.req_g_rcnt_reg_type_rand_en[ii] -> instr_info_s.g_rcnt_reg_type == m_plusargs.req_g_rcnt_reg_type[ii];
                    !m_plusargs.req_tac_dir_rand_en[ii] -> instr_info_s.tac_dir == m_plusargs.req_tac_dir[ii];
                    !m_plusargs.req_tac_onecomp_rand_en[ii] -> instr_info_s.tac_onecomp == m_plusargs.req_tac_onecomp[ii];
                    !m_plusargs.req_tac_mbaren_rand_en[ii] -> instr_info_s.tac_mbaren == m_plusargs.req_tac_mbaren[ii];
                    !m_plusargs.req_tac_desc_pf_rand_en[ii] -> instr_info_s.tac_desc_pf == m_plusargs.req_tac_desc_pf[ii];
                    !m_plusargs.req_tac_dim_rand_en[ii] -> instr_info_s.tac_dim == m_plusargs.req_tac_dim[ii];
                    !m_plusargs.req_tac_info_rand_en[ii] -> instr_info_s.tac_info == m_plusargs.req_tac_info[ii];
                    !m_plusargs.req_bar_id_rand_en[ii] -> instr_info_s.bar_id == m_plusargs.req_bar_id[ii];
                    m_plusargs.req_barrier_lifetime[ii] != -1 -> instr_info_s.barrier_lifetime == m_plusargs.req_barrier_lifetime[ii];
                    m_plusargs.req_barrier_lifetime[ii] == -1 ->
                        instr_info_s.barrier_lifetime == current_batch.generated_lifetime;
                    !m_plusargs.req_bar_mode_rand_en[ii] -> instr_info_s.bar_mode == m_plusargs.req_bar_mode[ii];
                    !m_plusargs.req_bar_expect_cnt_rand_en[ii] -> instr_info_s.bar_expect_cnt == m_plusargs.req_bar_expect_cnt[ii];
                    !m_plusargs.req_bar_wait_fence_flag_rand_en[ii] -> instr_info_s.bar_wait_fence_flag == m_plusargs.req_bar_wait_fence_flag[ii];
                    !m_plusargs.req_bar_reduce_result_rand_en[ii] -> instr_info_s.bar_reduce_result == m_plusargs.req_bar_reduce_result[ii];
                    !m_plusargs.req_bar_dep_id_rand_en[ii] -> instr_info_s.bar_dep_id == m_plusargs.req_bar_dep_id[ii];
                    !m_plusargs.req_bar_group_number_rand_en[ii] -> instr_info_s.bar_group_number == m_plusargs.req_bar_group_number[ii];
                    m_plusargs.req_bar_sg_id_in_wg[ii] != -1 -> instr_info_s.bar_sg_id_in_wg == m_plusargs.req_bar_sg_id_in_wg[ii];
                    m_plusargs.req_bar_work_group_number[ii] != -1 -> instr_info_s.bar_work_group_number == m_plusargs.req_bar_work_group_number[ii];
                    !m_plusargs.req_bwg_barrier_mode_rand_en[ii] -> instr_info_s.bwg_barrier_mode == m_plusargs.req_bwg_barrier_mode[ii];
                    !m_plusargs.req_sgsync_mode_rand_en[ii] -> instr_info_s.sgsync_mode == m_plusargs.req_sgsync_mode[ii];
                    m_plusargs.req_movs2g_mode[ii] != -1 -> instr_info_s.movs2g_mode == m_plusargs.req_movs2g_mode[ii];
                    m_plusargs.req_movs2g_offset[ii] != -1 -> instr_info_s.movs2g_offset == m_plusargs.req_movs2g_offset[ii];
                    m_plusargs.req_movs2g_size[ii]   != -1 -> instr_info_s.movs2g_size   == m_plusargs.req_movs2g_size[ii];
                    m_plusargs.req_movb2g_id[ii] != -1 -> instr_info_s.movb2g_id == m_plusargs.req_movb2g_id[ii];
                    !m_plusargs.req_enable_ebb_rand_en[ii] -> instr_info_s.enable_ebb == m_plusargs.req_enable_ebb[ii];
                    if (opcode == OPCODE_F2I) {
                        !m_plusargs.req_conv_src_data_type_float_rand_en[ii] -> instr_info_s.src_type == m_plusargs.req_conv_src_data_type_float[ii];
                        !m_plusargs.req_conv_dst_data_type_int_rand_en[ii] -> instr_info_s.fp64_dst_type == m_plusargs.req_conv_dst_data_type_int[ii];
                    }
                    if (opcode == OPCODE_F2F) {
                        !m_plusargs.req_conv_src_data_type_float_rand_en[ii] -> instr_info_s.src_type == m_plusargs.req_conv_src_data_type_float[ii];
                        !m_plusargs.req_conv_dst_data_type_float_rand_en[ii] -> instr_info_s.fp64_dst_type == m_plusargs.req_conv_dst_data_type_float[ii];
                    }
                    else if (opcode == OPCODE_I2F) {
                        !m_plusargs.req_conv_src_data_type_int_rand_en[ii] -> instr_info_s.src_type == m_plusargs.req_conv_src_data_type_int[ii];
                        !m_plusargs.req_conv_dst_data_type_float_rand_en[ii] -> instr_info_s.fp64_dst_type == m_plusargs.req_conv_dst_data_type_float[ii];
                    }
                    }
                )
                if (!use_planned_random_barrier &&
                    (instr_info.opcode == OPCODE_BARRIER) &&
                    m_plusargs.random_test_mode &&
                    m_plusargs.req_opcode_rand_en[ii]) begin
                    build_random_barrier_lifetime(ii, current_batch);
                    if (!random_barrier_req_by_idx.exists(ii)) begin
                        `uvm_fatal(
                            "PSC_RANDOM_BARRIER_PLAN_MISSING",
                            $sformatf(
                                "Random barrier plan has no request for req_idx=%0d",
                                ii
                            )
                        )
                    end
                    planned_random_barrier = random_barrier_req_by_idx[ii];
                    random_barrier_req_by_idx.delete(ii);
                    use_planned_random_barrier = 1'b1;
                end

                if (use_planned_random_barrier)
                    apply_random_barrier_req(
                        instr_info,
                        planned_random_barrier,
                        cur_pc
                    );
                // Generation only records logical SG/lifetime state. Hardware
                // allocation and all waits belong to the per-WG admission task.
                if (instr_info.opcode == OPCODE_BARRIER) begin
                    if (!current_batch.generated_lifetime_valid ||
                        (instr_info.instr_info_s.barrier_lifetime >
                         current_batch.generated_lifetime)) begin
                        current_batch.generated_lifetime_valid = 1;
                        current_batch.generated_lifetime =
                            instr_info.instr_info_s.barrier_lifetime;
                        current_batch.generated_round_ids = '0;
                    end
                    current_batch.generated_round_ids[instr_info.instr_info_s.bar_id] = 1;
                end
                if (!current_batch.generated_sg_active[instr_info.qppu_id][instr_info.group_number]) begin
                    if (current_batch.generated_sg_seen[instr_info.qppu_id][instr_info.group_number])
                        sg_cnter++;
                    current_batch.generated_sg_seen[instr_info.qppu_id][instr_info.group_number] = 1;
                    current_batch.generated_sg_active[instr_info.qppu_id][instr_info.group_number] = 1;
                end
                if (instr_info.last_instr_of_sg) begin
                    current_batch.generated_sg_active[instr_info.qppu_id][instr_info.group_number] = 0;
                    sg_cnter--;
                end
                current_batch.generated_sg_remaining = sg_cnter;
                psc_singleton.store_uvm_id_by_pc(cur_pc, group_info.uvm_id);
                request_entry = new;
                request_entry.instr_info = instr_info;
                configure_request_wait(request_entry, ii, current_batch);
                current_batch.requests.push_back(request_entry);
                generated_req_num++;
                `uvm_info(get_type_name(), $sformatf("[PSC_SEQ] Instr Gen %s", instr_info.sprint()),UVM_LOW)
            end
            m_pc ++;
        end
        if (random_barrier_req_by_idx.num() != 0) begin
            `uvm_error(
                "PSC_RANDOM_BARRIER_PLAN_NOT_COMPLETE",
                $sformatf(
                    {"Instruction generation ended with %0d reserved, random barrier request(s)"},
                    random_barrier_req_by_idx.num()
                )
            )
        end
        instruction_generate_done = 1;
    endtask

    // Optional request-level ordering, independent of WG identity or count.
    // Instance is zero-based among occurrences of the selected WG in wg_id_seq.
    // Completion is latched per instance, so later reinitialization cannot erase it.
    virtual function void configure_request_wait(
        pscSeqWgRequest request_entry, int req_idx, pscSeqWgBatch owner_batch);
        uvm_cmdline_processor clp = uvm_cmdline_processor::get_inst();
        string arg;
        int target_wg;
        int target_instance = 0;
        int owner_instance = -1;
        psctWgId target_id;
        if (!clp.get_arg_value($sformatf("+req%0d_wait_for_wg_exit=", req_idx), arg))
            return;
        if (($sscanf(arg, "%d", target_wg) != 1) || (target_wg < 0) || (target_wg > 63))
            `uvm_fatal("PSC_REQ_WAIT_WG_INVALID", "wait_for_wg_exit must name a WG ID in 0..63")
        target_id = psctWgId'(target_wg);
        if (clp.get_arg_value($sformatf("+req%0d_wait_for_wg_instance=", req_idx), arg)) begin
            if ($sscanf(arg, "%d", target_instance) != 1)
                `uvm_fatal("PSC_REQ_WAIT_INSTANCE_INVALID", "Invalid wait_for_wg_instance")
        end
        if (!wg_batch_q.exists(target_id))
            `uvm_fatal("PSC_REQ_WAIT_WG_MISSING", "Wait target WG is not configured")
        if ((target_instance < 0) || (target_instance >= wg_batch_q[target_id].size()))
            `uvm_fatal("PSC_REQ_WAIT_INSTANCE_MISSING", "Wait target WG instance is not configured")
        if (target_id == owner_batch.group_info.wg_number) begin
            for (int idx = 0; idx < wg_batch_q[target_id].size(); idx++) begin
                if (wg_batch_q[target_id][idx] == owner_batch)
                    owner_instance = idx;
            end
            if (target_instance >= owner_instance)
                `uvm_fatal("PSC_REQ_WAIT_SELF", "A WG may only wait for an earlier instance of its own ID")
        end
        request_entry.wait_for_batch = wg_batch_q[target_id][target_instance];
    endfunction

    function automatic bit work_group_slot_available(psctWgId wg_id);
        return ((wg_status_table[wg_id].sg_size == 0) &&
                !wg_status_table[wg_id].valid &&
                !wg_barrier_resource_allocated[wg_id] &&
                !wg_barrier_reinitial_pending[wg_id] &&
                !wg_barrier_initial_pending[wg_id] &&
                (wg_barrier_req_generated[wg_id] == wg_barrier_req_driven[wg_id]));
    endfunction

    function automatic bit [31:0] work_group_barrier_mask(pscsWorkGroupInfo group_info);
        bit [31:0] ids;
        ids = '0;
        for (int offset = 0; offset < group_info.name_barrier_size; offset++)
            ids[(group_info.base + offset) % 32] = 1;
        return ids;
    endfunction

    // Earlier conflicting instances have priority. Disjoint ranges can be
    // initialized concurrently; repeated WG IDs still denote separate instances.
    function automatic bit work_group_predecessors_retired(pscSeqWgBatch batch);
        bit [31:0] requested_ids;
        requested_ids = work_group_barrier_mask(batch.group_info);
        foreach (wg_generation_order[idx]) begin
            if (wg_generation_order[idx] == batch)
                return 1;
            if (!wg_generation_order[idx].retired &&
                ((wg_generation_order[idx].group_info.wg_number ==
                  batch.group_info.wg_number) ||
                 ((work_group_barrier_mask(wg_generation_order[idx].group_info) &
                   requested_ids) != '0)))
                return 0;
        end
        return 0;
    endfunction

    function automatic bit work_group_initials_idle();
        foreach (wg_generation_order[idx]) begin
            if (wg_generation_order[idx].initial_started &&
                !wg_generation_order[idx].initial_done)
                return 0;
        end
        foreach (wg_barrier_initial_pending[wg_id]) begin
            if (wg_barrier_initial_pending[wg_id] ||
                wg_barrier_reinitial_pending[wg_id])
                return 0;
        end
        return 1;
    endfunction

    // MBALLOC/MBDEALLOC instructions still owed to the PpusData path. In
    // local-bwg mode they bypass the GAC queues and ride
    // umma_mb_instr_dispatch(); a plain idle sample of the DUT says nothing
    // about them (an mb instruction leaves no long-lived state, so the DUT
    // can look idle while a whole mb burst is still queued), so the vseq idle
    // exit must wait until none is left in umma_info_q.
    function automatic bit mb_instr_pending();
        if (!m_plusargs.mma_seq_en)
            return 0;
        foreach (umma_info_q[i]) begin
            if (umma_info_q[i].opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC})
                return 1;
        end
        return 0;
    endfunction

    function automatic bit work_group_batches_conflict(
        pscSeqWgBatch lhs, pscSeqWgBatch rhs
    );
        return (lhs.group_info.wg_number == rhs.group_info.wg_number) ||
               ((work_group_barrier_mask(lhs.group_info) &
                 work_group_barrier_mask(rhs.group_info)) != '0);
    endfunction

    // Inherited WG lists can contain unused entries after a finite sanity
    // stream. An unused entry does not require the traffic instance to EXIT.
    // Keep independent initialization-only entries, but do not let an empty
    // entry reserve resources needed by traffic or repeat a live empty initial.
    virtual function void classify_empty_work_group_batches();
        pscSeqWgBatch batch;
        foreach (wg_generation_order[idx]) begin
            batch = wg_generation_order[idx];
            if (batch.requests.size() != 0)
                continue;
            foreach (wg_generation_order[other]) begin
                if ((idx != other) &&
                    (wg_generation_order[other].requests.size() != 0) &&
                    work_group_batches_conflict(batch, wg_generation_order[other]))
                    batch.skip_initialization = 1;
            end
            for (int prior = 0; prior < idx; prior++) begin
                if (!wg_generation_order[prior].skip_initialization &&
                    (wg_generation_order[prior].requests.size() == 0) &&
                    work_group_batches_conflict(batch, wg_generation_order[prior]))
                    batch.skip_initialization = 1;
            end
            if (batch.skip_initialization) begin
                batch.admission_done = 1;
                batch.retired = 1;
            end
        end
    endfunction

    // Validate handoffs before changing DUT state. A terminal finite stream
    // need not EXIT; an instance that must hand resources to a successor does.
    virtual function void validate_work_group_schedule();
        bit dependencies[][];
        int indegree[];
        bit removed[];
        int count;
        int batch_count;
        int final_exit_req;
        int removed_count;
        bit progress;
        pscSeqWgBatch batch;
        pscSeqWgBatch predecessor;
        batch_count = wg_generation_order.size();
        // Two nodes per instance: SG completion and resource retirement.
        // A state request after the final EXIT can delay retirement without
        // preventing another instance from observing that EXIT.
        count = 2 * batch_count;
        dependencies = new[count];
        indegree = new[count];
        removed = new[count];
        foreach (dependencies[idx])
            dependencies[idx] = new[count];
        foreach (wg_generation_order[idx]) begin
            batch = wg_generation_order[idx];
            if (batch.skip_initialization)
                continue;
            final_exit_req = -1;
            batch.planned_instr_num = 0;
            dependencies[2 * idx + 1][2 * idx] = 1;
            foreach (batch.requests[req_idx]) begin
                if (!batch.requests[req_idx].is_state) begin
                    batch.planned_instr_num++;
                    batch.sg_requests_remaining
                        [batch.requests[req_idx].instr_info.qppu_id]
                        [batch.requests[req_idx].instr_info.group_number]++;
                    if (batch.requests[req_idx].instr_info.last_instr_of_sg)
                        final_exit_req = req_idx;
                end
            end
            for (int prior = 0; prior < idx; prior++) begin
                predecessor = wg_generation_order[prior];
                if (predecessor.skip_initialization)
                    continue;
                if ((predecessor.group_info.wg_number == batch.group_info.wg_number) ||
                    ((work_group_barrier_mask(predecessor.group_info) &
                      work_group_barrier_mask(batch.group_info)) != '0)) begin
                    dependencies[2 * idx][2 * prior + 1] = 1;
                    if (predecessor.generated_sg_remaining != 0)
                        `uvm_fatal("PSC_WG_HANDOFF_NO_EXIT", $sformatf(
                            {"batch=%0d wg=%0d must hand off to batch=%0d wg=%0d ",
                             "(requests=%0d), but %0d configured SG(s) have no planned EXIT"},
                            prior, predecessor.group_info.wg_number,
                            idx, batch.group_info.wg_number,
                            batch.requests.size(),
                            predecessor.generated_sg_remaining))
                end
            end
            foreach (batch.requests[req_idx]) begin
                predecessor = batch.requests[req_idx].wait_for_batch;
                if (predecessor != null) begin
                    dependencies[2 * idx + 1][2 * predecessor.batch_index] = 1;
                    if (req_idx <= final_exit_req) begin
                        dependencies[2 * idx][2 * predecessor.batch_index] = 1;
                        batch.completion_wait_targets.push_back(predecessor);
                    end
                    if (predecessor.generated_sg_remaining != 0)
                        `uvm_fatal("PSC_WG_WAIT_NO_EXIT", $sformatf(
                            "batch=%0d waits for batch=%0d wg=%0d, which has %0d SG(s) without EXIT",
                            idx, predecessor.batch_index,
                            predecessor.group_info.wg_number,
                            predecessor.generated_sg_remaining))
                end
            end
        end
        foreach (dependencies[idx]) begin
            for (int prior = 0; prior < count; prior++) begin
                if (dependencies[idx][prior])
                    indegree[idx]++;
            end
        end
        removed_count = 0;
        do begin
            progress = 0;
            foreach (removed[idx]) begin
                if (!removed[idx] && (indegree[idx] == 0)) begin
                    removed[idx] = 1;
                    removed_count++;
                    progress = 1;
                    foreach (dependencies[other]) begin
                        if (dependencies[other][idx])
                            indegree[other]--;
                    end
                end
            end
        end while (progress);
        if (removed_count != count) begin
            foreach (removed[idx]) begin
                if (!removed[idx])
                    `uvm_info("PSC_WG_DEPENDENCY", $sformatf(
                        "blocked batch=%0d wg=%0d retirement_node=%0b unresolved_dependencies=%0d",
                        idx / 2, wg_generation_order[idx / 2].group_info.wg_number,
                        (idx % 2) != 0,
                        indegree[idx]), UVM_LOW)
            end
            `uvm_fatal("PSC_WG_DEPENDENCY_CYCLE",
                "WG-exit waits conflict with instance/resource ordering; no legal handoff exists")
        end
    endfunction

    function automatic bit work_group_can_retire(pscSeqWgBatch batch);
        psctWgId wg_id;
        wg_id = batch.group_info.wg_number;
        return batch.initial_done && batch.admission_done && batch.completed &&
               !batch.state_pending &&
               (batch.admitted_instr_num == batch.dispatched_instr_num) &&
               (wg_barrier_req_generated[wg_id] == wg_barrier_req_driven[wg_id]) &&
               !wg_barrier_resource_allocated[wg_id] &&
               !wg_barrier_initial_pending[wg_id] &&
               !wg_barrier_reinitial_pending[wg_id] &&
               !wg_barrier_next_lifetime_pending[wg_id] &&
               !wg_barrier_clear_complete[wg_id];
    endfunction

    function automatic bit work_group_can_claim_sg_slots(pscSeqWgBatch batch);
        // Reserve the needed slot set atomically, so two instances cannot
        // each take one SG and then wait for the other's SG. Initialization
        // itself never reserves SG slots. Each slot is released at its last EXIT.
        foreach (batch.completion_wait_targets[idx]) begin
            if (!batch.completion_wait_targets[idx].completed)
                return 0;
        end
        foreach (sg_slot_owner[qppu_id, sg_id]) begin
            if ((batch.sg_requests_remaining[qppu_id][sg_id] != 0) &&
                (sg_slot_owner[qppu_id][sg_id] != null) &&
                (sg_slot_owner[qppu_id][sg_id] != batch))
                return 0;
        end
        return 1;
    endfunction

    virtual function void report_work_group_waits();
        pscSeqWgBatch batch;
        pscInstrInfo instr_info;
        psctWgId wg_id;
        foreach (wg_generation_order[idx]) begin
            batch = wg_generation_order[idx];
            if (batch.retired)
                continue;
            wg_id = batch.group_info.wg_number;
            `uvm_info("PSC_WG_SCHEDULER_WAIT", $sformatf(
                {"batch=%0d wg=%0d initial=%0b/%0b admission_done=%0b completed=%0b ",
                 "remaining=%0d dispatched=%0d/%0d sg_remaining=%0d ",
                 "barrier_generated/driven=%0d/%0d clear=%0d/%0d ",
                 "initial_pending=%0b reinitial_pending=%0b next_lifetime_pending=%0b"},
                idx, wg_id, batch.initial_started, batch.initial_done,
                batch.admission_done, batch.completed, batch.requests.size(),
                batch.dispatched_instr_num, batch.admitted_instr_num,
                wg_status_table[wg_id].sg_size,
                wg_barrier_req_generated[wg_id], wg_barrier_req_driven[wg_id],
                barrier_send_gate.clear_count[wg_id], barrier_send_gate.clear_target[wg_id],
                wg_barrier_initial_pending[wg_id], wg_barrier_reinitial_pending[wg_id],
                wg_barrier_next_lifetime_pending[wg_id]), UVM_LOW)
            if ((batch.requests.size() != 0) &&
                (batch.requests[0].wait_for_batch != null))
                `uvm_info("PSC_WG_SCHEDULER_WAIT", $sformatf(
                    "batch=%0d head waits for exit of batch=%0d",
                    idx, batch.requests[0].wait_for_batch.batch_index), UVM_LOW)
            if ((batch.requests.size() != 0) && !batch.requests[0].is_state) begin
                instr_info = batch.requests[0].instr_info;
                `uvm_info("PSC_WG_SCHEDULER_WAIT", $sformatf(
                    "batch=%0d head pc=%0d qppu=%0d sg=%0d slot_valid=%0b slot_wg=%0d",
                    idx, instr_info.pc, instr_info.qppu_id, instr_info.group_number,
                    sgStatusTable[instr_info.qppu_id][instr_info.group_number].valid,
                    sgStatusTable[instr_info.qppu_id][instr_info.group_number].wg_number), UVM_LOW)
            end
        end
        foreach (barrier_owner[bar_id]) begin
            if (barrier_owner[bar_id] != null)
                `uvm_info("PSC_WG_SCHEDULER_OWNER", $sformatf(
                    "barrier_id=%0d owner_batch=%0d wg=%0d",
                    bar_id, barrier_owner[bar_id].batch_index,
                    barrier_owner[bar_id].group_info.wg_number), UVM_LOW)
        end
        foreach (sg_slot_owner[qppu_id, sg_id]) begin
            if (sg_slot_owner[qppu_id][sg_id] != null)
                `uvm_info("PSC_WG_SCHEDULER_SG_OWNER", $sformatf(
                    "qppu=%0d sg=%0d owner_batch=%0d remaining_requests=%0d",
                    qppu_id, sg_id, sg_slot_owner[qppu_id][sg_id].batch_index,
                    sg_slot_owner[qppu_id][sg_id].sg_requests_remaining[qppu_id][sg_id]), UVM_LOW)
        end
    endfunction

    // All scheduling decisions live here. Blocking RM transactions run in
    // children; no worker holds a barrier and blocks the admission of its owner.
    virtual task work_group_scheduler();
        pscSeqWgBatch batch;
        pscSeqWgRequest request_entry;
        pscInstrInfo instr_info;
        psctWgId wg_id;
        bit [31:0] requested_ids;
        bit progress;
        bit admitted;
        bit all_admitted;
        bit pending;
        int unsigned stalled_cycles;
        longint unsigned previous_activity;
        wait (instruction_generate_done);
        classify_empty_work_group_batches();
        validate_work_group_schedule();
        stalled_cycles = 0;
        previous_activity = wg_scheduler_activity;
        forever begin
            if (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ !== 1'b1) begin
                @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
                continue;
            end
            do begin
                progress = 0;
                foreach (sg_slot_owner[qppu_id, sg_id]) begin
                    batch = sg_slot_owner[qppu_id][sg_id];
                    if (batch != null) begin
                        if ((batch.sg_requests_remaining[qppu_id][sg_id] == 0) &&
                            !sgStatusTable[qppu_id][sg_id].valid) begin
                            sg_slot_owner[qppu_id][sg_id] = null;
                            progress = 1;
                            wg_scheduler_activity++;
                        end
                    end
                end
                foreach (wg_barrier_clear_complete[wid]) begin
                    if (wg_barrier_clear_complete[wid]) begin
                        wg_barrier_clear_complete[wid] = 0;
                        wg_barrier_deallocation(psctWgId'(wid));
                        wg_barrier_needs_initial[wid] = 1;
                        progress = 1;
                    end
                end
                foreach (wg_generation_order[idx]) begin
                    batch = wg_generation_order[idx];
                    if (!batch.retired && work_group_can_retire(batch)) begin
                        foreach (barrier_owner[bar_id]) begin
                            if (barrier_owner[bar_id] == batch)
                                barrier_owner[bar_id] = null;
                        end
                        batch.retired = 1;
                        wg_scheduler_activity++;
                        progress = 1;
                    end
                end
                foreach (wg_generation_order[idx]) begin
                    batch = wg_generation_order[idx];
                    wg_id = batch.group_info.wg_number;
                    if (batch.skip_initialization || batch.initial_started ||
                        !work_group_predecessors_retired(batch) ||
                        !work_group_slot_available(wg_id))
                        continue;
                    requested_ids = work_group_barrier_mask(batch.group_info);
                    admitted = 1;
                    foreach (barrier_owner[bar_id]) begin
                        if (requested_ids[bar_id] && (barrier_owner[bar_id] != null))
                            admitted = 0;
                    end
                    if (!admitted)
                        continue;
                    foreach (barrier_owner[bar_id]) begin
                        if (requested_ids[bar_id])
                            barrier_owner[bar_id] = batch;
                    end
                    batch.initial_started = 1;
                    batch.admission_sg_remaining = batch.group_info.sg_size;
                    wg_scheduler_activity++;
                    progress = 1;
                    fork
                        automatic pscSeqWgBatch initial_batch = batch;
                        initialize_work_group_batch(initial_batch);
                    join_none
                end
                // Complete the initial wave before admitting instructions.
                // Blocked conflicting instances do not hold up this wave.
                if (!work_group_initial_startup_done && work_group_initials_idle()) begin
                    work_group_initial_startup_done = 1;
                    progress = 1;
                end
                schedule_barrier_reinitial();
                if (work_group_initial_startup_done) begin
                    foreach (wg_generation_order[idx]) begin
                        batch = wg_generation_order[idx];
                        if (!batch.initial_done || batch.admission_done || batch.state_pending)
                            continue;
                        if (batch.requests.size() == 0) begin
                            batch.admission_done = 1;
                            progress = 1;
                            continue;
                        end
                        request_entry = batch.requests[0];
                        if ((request_entry.wait_for_batch != null) &&
                            !request_entry.wait_for_batch.completed)
                            continue;
                        if (request_entry.is_state) begin
                            request_entry = batch.requests.pop_front();
                            batch.state_pending = 1;
                            progress = 1;
                            fork
                                automatic pscSeqWgBatch state_batch = batch;
                                automatic pscSeqWgRequest state_request = request_entry;
                                begin
                                    wg_initial_lock.get(1);
                                    stateload_cfi(state_request.state_cfi);
                                    wg_initial_lock.put(1);
                                    dispatched_req_num++;
                                    state_batch.state_pending = 0;
                                    wg_scheduler_activity++;
                                end
                            join_none
                            continue;
                        end
                        instr_info = request_entry.instr_info;
                        wg_id = batch.group_info.wg_number;
                        if (!batch.sg_slots_claimed) begin
                            if (!work_group_can_claim_sg_slots(batch))
                                continue;
                            foreach (sg_slot_owner[qppu_id, sg_id]) begin
                                if (batch.sg_requests_remaining[qppu_id][sg_id] != 0)
                                    sg_slot_owner[qppu_id][sg_id] = batch;
                            end
                            batch.sg_slots_claimed = 1;
                            progress = 1;
                            wg_scheduler_activity++;
                        end
                        // An unavailable SG is a nonblocking scheduling result.
                        if (sgStatusTable[instr_info.qppu_id][instr_info.group_number].valid &&
                            ((sgStatusTable[instr_info.qppu_id][instr_info.group_number].wg_number != wg_id) ||
                             sgIssueLastInstr[instr_info.qppu_id][instr_info.group_number]))
                            continue;
                        if (instr_info.opcode == OPCODE_BARRIER) begin
                            if (wg_barrier_initial_pending[wg_id] ||
                                wg_barrier_reinitial_pending[wg_id])
                                continue;
                            prepare_barrier_lifetime(instr_info, admitted);
                            if (!admitted)
                                continue;
                            instr_info.barrier_order_seq =
                                psc_singleton.alloc_barrier_order_seq(instr_info.instr_info_s.bar_id);
                        end
                        if (!sgStatusTable[instr_info.qppu_id][instr_info.group_number].valid)
                            shader_group_status_check(instr_info, batch.admission_sg_remaining);
                        if (instr_info.last_instr_of_sg) begin
                            sgIssueLastInstr[instr_info.qppu_id][instr_info.group_number] = 1;
                            batch.admission_sg_remaining--;
                        end
                        if ((instr_info.opcode == OPCODE_BARRIER) ||
                            ((instr_info.opcode == OPCODE_EXIT) && wg_barrier_initial_done[wg_id]))
                            wg_barrier_req_generated[wg_id]++;
                        request_entry = batch.requests.pop_front();
                        instr_info_q[instr_info.qppu_id].push_back(instr_info);
                        batch.sg_requests_remaining[instr_info.qppu_id][instr_info.group_number]--;
                        batch.admitted_instr_num++;
                        wg_scheduler_activity++;
                        progress = 1;
                    end
                end
                if (progress)
                    #0;
            end while (progress);
            all_admitted = 1;
            foreach (wg_generation_order[idx]) begin
                if (!wg_generation_order[idx].admission_done)
                    all_admitted = 0;
            end
            instruction_admit_done = all_admitted;
            pending = !all_admitted || !work_group_initials_idle() ||
                      (dispatched_req_num != m_plusargs.req_num);
            if (!pending || (previous_activity != wg_scheduler_activity))
                stalled_cycles = 0;
            else
                stalled_cycles++;
            previous_activity = wg_scheduler_activity;
            if ((wg_scheduler_timeout != 0) &&
                (stalled_cycles >= wg_scheduler_timeout)) begin
                report_work_group_waits();
                `uvm_fatal("PSC_WG_SCHEDULER_STALL", $sformatf(
                    "No request/initial/clear/EXIT progress for %0d cycles; dispatched=%0d expected=%0d",
                    stalled_cycles, dispatched_req_num, m_plusargs.req_num))
            end
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
        end
    endtask

    virtual task initialize_work_group_batch(pscSeqWgBatch batch);
        psctWgId wg_id;
        wg_id = batch.group_info.wg_number;
        if (!work_group_slot_available(wg_id))
            `uvm_fatal("PSC_WG_INITIAL_NOT_READY", $sformatf(
                "Scheduler attempted to initialize unavailable batch=%0d wg=%0d",
                batch.batch_index, wg_id))
        wg_barrier_initial_done[wg_id] = 0;
        wg_barrier_needs_initial[wg_id] = 0;
        wg_barrier_lifetime_valid[wg_id] = 0;
        wg_barrier_current_lifetime[wg_id] = 0;
        wg_barrier_round_ids[wg_id] = '0;
        wg_barrier_next_lifetime_pending[wg_id] = 0;
        wg_barrier_next_lifetime[wg_id] = 0;
        wg_barrier_req_generated[wg_id] = 0;
        wg_barrier_req_driven[wg_id] = 0;
        wg_barrier_initial_info[wg_id] = batch.group_info;
        foreach (group_id_status[qid, sid, wid]) begin
            if (wid == wg_id)
                group_id_status[qid][sid][wid] = 0;
        end
        active_wg_batch[wg_id] = batch;
        wg_status_table[wg_id] = batch.group_info;
        wg_status_table[wg_id].valid = 1;
        initialize_wg_barrier(batch.group_info);
        batch.initial_done = 1;
        wg_scheduler_activity++;
    endtask

    function automatic bit [31:0] count_only_barrier_ids(psctWgId wg_id);
        return wg_barrier_round_ids[wg_id] &
               barrier_count_mode_ids & ~barrier_noncount_mode_ids;
    endfunction

    function automatic bit barrier_count_clears_complete(bit [31:0] ids);
        for (int bar_id = 0; bar_id < 32; bar_id++) begin
            if (ids[bar_id] &&
                (barrier_reduce_count_clear_seq[bar_id] ==
                 barrier_reduce_count_clear_start[bar_id]))
                return 0;
        end
        return 1;
    endfunction

    function automatic bit barrier_previous_round_complete(psctWgId wg_id);
        bit [31:0] count_ids;
        count_ids = count_only_barrier_ids(wg_id);
        return barrier_count_clears_complete(count_ids) &&
               (barrier_send_gate.clear_count[wg_id] ==
                (barrier_send_gate.clear_target[wg_id] - $countones(count_ids)));
    endfunction

    virtual task prepare_barrier_lifetime(
        pscInstrInfo instr_info,
        output bit admitted
    );
        psctWgId wg_id;
        int unsigned requested_lifetime;
        bit [31:0] allocated_ids;
        bit [31:0] old_count_ids;
        wg_id = instr_info.wg_number;
        requested_lifetime = instr_info.instr_info_s.barrier_lifetime;
        admitted = 0;
        if (wg_barrier_next_lifetime_pending[wg_id])
            return;
        allocated_ids = '0;
        for (int offset = 0;
             offset < wg_barrier_initial_info[wg_id].name_barrier_size;
             offset++)
            allocated_ids[(wg_barrier_initial_info[wg_id].base + offset) % 32] = 1;

        if (!allocated_ids[instr_info.instr_info_s.bar_id]) begin
            `uvm_fatal("PSC_BARRIER_ID_NOT_ALLOCATED", $sformatf(
                "wg=%0d pc=%0d id=%0d allocated_ids=0x%08h",
                wg_id, instr_info.pc, instr_info.instr_info_s.bar_id, allocated_ids))
            return;
        end
        if (!wg_barrier_lifetime_valid[wg_id]) begin
            wg_barrier_current_lifetime[wg_id] = requested_lifetime;
            wg_barrier_lifetime_valid[wg_id] = 1;
        end
        else if (requested_lifetime < wg_barrier_current_lifetime[wg_id]) begin
            `uvm_fatal("PSC_BARRIER_LIFETIME_BACKWARDS", $sformatf(
                "wg=%0d pc=%0d active_lifetime=%0d requested_lifetime=%0d",
                wg_id, instr_info.pc, wg_barrier_current_lifetime[wg_id],
                requested_lifetime))
            return;
        end
        else if (requested_lifetime > wg_barrier_current_lifetime[wg_id]) begin
            if (wg_barrier_round_ids[wg_id] != allocated_ids) begin
                `uvm_fatal("PSC_BARRIER_LIFETIME_INCOMPLETE", $sformatf(
                    {"wg=%0d pc=%0d active_lifetime=%0d requested_lifetime=%0d ",
                     "missing_barrier_ids=0x%08h"},
                    wg_id, instr_info.pc, wg_barrier_current_lifetime[wg_id],
                    requested_lifetime, allocated_ids & ~wg_barrier_round_ids[wg_id]))
                return;
            end
            old_count_ids = count_only_barrier_ids(wg_id);
            if (old_count_ids != '0) begin
                if (!((wg_barrier_req_generated[wg_id] ==
                       wg_barrier_req_driven[wg_id]) &&
                      barrier_previous_round_complete(wg_id) &&
                      !wg_barrier_initial_pending[wg_id] &&
                      !wg_barrier_reinitial_pending[wg_id]))
                    return;
                for (int bar_id = 0; bar_id < 32; bar_id++) begin
                    if (old_count_ids[bar_id])
                        psc_singleton.notify_barrier_clear_pending(psctBarrierID'(bar_id));
                end
            end

            if (old_count_ids == allocated_ids) begin
                wg_barrier_current_lifetime[wg_id] = requested_lifetime;
                wg_barrier_round_ids[wg_id] = '0;
                `uvm_info("BARRIER_COUNT_LIFETIME_READY", $sformatf(
                    "wg=%0d lifetime=%0d count_ids=0x%08h: admit new requests without reinitial",
                    wg_id, requested_lifetime, old_count_ids), UVM_LOW)
            end
            else begin
                if (old_count_ids != '0) begin
                    barrier_send_gate.close_wg(wg_id);
                    barrier_send_gate.clear_armed[wg_id] = 0;
                    wg_barrier_deallocation(wg_id);
                    wg_barrier_needs_initial[wg_id] = 1;
                end
                wg_barrier_next_lifetime[wg_id] = requested_lifetime;
                wg_barrier_next_lifetime_pending[wg_id] = 1;
                `uvm_info("WG_BARRIER_LIFETIME_WAIT", $sformatf(
                    {"wg=%0d pc=%0d old_lifetime=%0d next_lifetime=%0d ",
                     "clear_count=%0d initial_barrier_num=%0d generated=%0d driven=%0d"},
                    wg_id, instr_info.pc, wg_barrier_current_lifetime[wg_id],
                    requested_lifetime, barrier_send_gate.clear_count[wg_id],
                    barrier_send_gate.clear_target[wg_id],
                    wg_barrier_req_generated[wg_id], wg_barrier_req_driven[wg_id]), UVM_LOW)
                return;
            end
        end
        else if (wg_barrier_needs_initial[wg_id]) begin
            `uvm_fatal("PSC_BARRIER_LIFETIME_ALREADY_CLEARED", $sformatf(
                {"wg=%0d pc=%0d id=%0d lifetime=%0d: ",
                 "the completed WG round requires a newer barrier_lifetime"},
                wg_id, instr_info.pc, instr_info.instr_info_s.bar_id,
                requested_lifetime))
            return;
        end
        if (!wg_barrier_round_ids[wg_id][instr_info.instr_info_s.bar_id]) begin
            barrier_reduce_count_clear_start[instr_info.instr_info_s.bar_id] =
                barrier_reduce_count_clear_seq[instr_info.instr_info_s.bar_id];
            barrier_count_mode_ids[instr_info.instr_info_s.bar_id] = 0;
            barrier_noncount_mode_ids[instr_info.instr_info_s.bar_id] = 0;
        end
        if (instr_info.instr_info_s.bar_mode == count)
            barrier_count_mode_ids[instr_info.instr_info_s.bar_id] = 1;
        else
            barrier_noncount_mode_ids[instr_info.instr_info_s.bar_id] = 1;
        wg_barrier_round_ids[wg_id][instr_info.instr_info_s.bar_id] = 1;
        admitted = 1;
    endtask

    virtual task shader_group_status_check(pscInstrInfo instr_info, ref int sg_cnter);
        if (sgStatusTable[instr_info.qppu_id][instr_info.group_number].valid)
            `uvm_fatal("PSC_SG_ALLOC_NOT_READY", $sformatf(
        "Scheduler attempted to allocate occupied qppu=%0d sg=%0d",
        instr_info.qppu_id, instr_info.group_number))
        if (group_id_status[instr_info.qppu_id][instr_info.group_number][instr_info.wg_number]) begin
            wg_status_table[instr_info.wg_number].sg_size++;
            sg_cnter++;
        end
        group_id_status[instr_info.qppu_id][instr_info.group_number][instr_info.wg_number] = 1;
        if (active_wg_batch.exists(instr_info.wg_number))
            active_wg_batch[instr_info.wg_number].completed = 0;
        sgStatusTable[instr_info.qppu_id][instr_info.group_number].valid = 1;
        sgStatusTable[instr_info.qppu_id][instr_info.group_number].wg_number = instr_info.wg_number;
        sgIssueLastInstr[instr_info.qppu_id][instr_info.group_number]= 0;
        `uvm_info(get_type_name(), $sformatf("[PSC SEQ] vseq:group check pass, allocate new sg: qppuId %d, sgId %d, wg_id %d",instr_info.qppu_id, instr_info.group_number,instr_info.wg_number),UVM_LOW)
    endtask

    virtual task umma_dispatch();
        forever begin
            @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
            while(umma_info_q.size() > 0)begin
                pscUmmaTran  req;
                pscPpusDataDefaultSeq #(pscUmmaTran) pscPpusData_seq;
                req = umma_info_q.pop_front();
                `uvm_info(get_type_name(), $sformatf("Get umma tran 2 %s", req.sprint()), UVM_LOW)
                // seq-level issue gap: hold global order across both PPU ports
                // (driver-side gap removed; 0 = back-to-back)
                if (req.issue_gap_cycle > 0)
                    repeat (req.issue_gap_cycle)
                        @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
                pscPpusData_seq = pscPpusDataDefaultSeq::type_id::create("pscPpusData_seq");
                pscPpusData_seq.umma_data = req;

                if (p_sequencer.m_pscPpusData_1_sequencer != null && req.ppu_id == 1'b1)
                    pscPpusData_seq.start(p_sequencer.m_pscPpusData_1_sequencer);
                else
                    pscPpusData_seq.start(p_sequencer.m_pscPpusData_sequencer);
            end
        end
    endtask

    // Local-BWG companion dispatcher: MBALLOC/MBDEALLOC are transparent to
    // the GAC local BWG queues (umma_local_bwg_schedule skipped them), so in
    // local-bwg mode this task issues them in stream order through the same
    // PpusData path umma_dispatch uses. Every non-mb instruction is left for
    // the queue consumer, so nothing is ever sent twice. mb instructions have
    // no done sideband carrying local_bwg_id, so they are not tracked as
    // inflight and never gate a release.
    virtual task umma_mb_instr_dispatch();
        int mb_idx;
        forever begin
            @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
            // umma_info_q is only appended to by instruction_generate before
            // this task starts (schedule runs after generate completes), so a
            // plain forward scan of the settled queue is safe. mb entries
            // stay in order relative to each other; their position among the
            // bwg-blocked instructions is not a protocol requirement (the mb
            // allocator state is independent of the local BWG table).
            for (mb_idx = 0; mb_idx < umma_info_q.size(); mb_idx++) begin
                pscUmmaTran req;
                pscPpusDataDefaultSeq #(pscUmmaTran) pscPpusData_seq;
                req = umma_info_q[mb_idx];
                if (!(req.opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC}))
                    continue;
                if (req.issue_gap_cycle > 0)
                    repeat (req.issue_gap_cycle)
                        @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
                pscPpusData_seq = pscPpusDataDefaultSeq::type_id::create("pscPpusData_seq");
                pscPpusData_seq.umma_data = req;
                if (p_sequencer.m_pscPpusData_1_sequencer != null && req.ppu_id == 1'b1)
                    pscPpusData_seq.start(p_sequencer.m_pscPpusData_1_sequencer);
                else
                    pscPpusData_seq.start(p_sequencer.m_pscPpusData_sequencer);
                umma_info_q.delete(mb_idx);
                mb_idx--;
            end
        end
    endtask

    // Factory for the GAC-side transactions of the local BWG flow:
    // bus_id=2'b00 assign (local_bwg_id + ls_vbase) or 2'b01 release
    // (local_bwg_id). ppu_id picks the entering side; the tran carries the
    // same opcode/pkt packing path as a normal instruction so downstream
    // drivers can consume it uniformly.
    virtual function pscUmmaTran make_local_bwg_gac_tran(
            bit [1:0] gac_bus_id,
            int bwg_id,
            int ls_vbase,
            bit ppu_id);
        pscUmmaTran req;
        req = pscUmmaTran::type_id::create("local_bwg_gac_tran");
        req.trans_type = m_config.is_dut_dppu_2ppu_mode ? umavPsd2dppumma : umavPsd2ppumma;
        req.opcode     = OPCODE_G_UMMA;
        req.wg_cnt     = m_config.is_dut_dppu_2ppu_mode ? 1'b1 : 1'b0;
        req.bus_id     = gac_bus_id;
        req.local_bwg_id = bwg_id[8:0];
        req.ls_vbase   = ls_vbase;
        req.ppu_id     = ppu_id;
        req.mma_pack();
        return req;
    endfunction

    // GAC local BWG scheduling: after instruction_generate() has built the
    // instruction stream (umma_info_q), group the instructions per streamed
    // bwg_id and interleave the GAC assign/release messages:
    //   per bwg queue = [assign(ppu0), assign(ppu1), instr x need, release,
    //                    release]
    // The assign goes ahead of the first instruction of that bwg; the
    // release goes after the instruction count reaches the streamed
    // instr_num or after the last instruction of the whole test. The last
    // stream entry drains any remaining instructions. Entries past the
    // stream keep empty blocks so the per-bwg queue structure stays
    // uniform. Dispatch order = first-seen order of the bwg_ids.
    virtual task umma_local_bwg_schedule();
        pscUmmaTran instr_c;
        int stream_idx;
        int cur_bwg;
        int instr_idx;
        int n_stream;
        bit is_last_of_bwg;
        // One counter per local_bwg_id (see the block comment below).
        int instr_cnt[int];   // instructions still owed to the open block
        int total_cnt[int];   // total instructions this bwg will receive
        int seen_cnt[int];    // instructions of this bwg placed so far
        int cur_vbase0[int];
        int cur_vbase1[int];
        // Hold mode: every bwg that opened a block (no mid-stream release),
        // used for the duplicate-block fatal and the end-of-stream drain.
        bit hold_open_q[int];
        wait (instruction_generate_done);
        if (m_plusargs.local_bwg_id_q.size() == 0)begin
            `uvm_fatal(get_type_name(), "Local bwg_id q must be configured")
            return;
        end
        n_stream = m_plusargs.local_bwg_id_q.size();

        // Single-pass build driven by one counter per local_bwg_id.
        //
        // instr_cnt[bwg] is the number of instructions still owed to that
        // bwg's currently open block:
        //   == 0  -> no block open: the next instruction of this bwg first
        //            pushes the assign (bus_id=00) in front of it;
        //   >  0  -> block open with a bounded quota: decrement as each
        //            instruction enters; landing on 0 closes the block with
        //            the release (bus_id=01);
        //   <  0  -> block open with an UNBOUNDED quota (the stream ran out
        //            of entries, the last entry keeps feeding this bwg): only
        //            the last instruction this bwg will ever receive closes
        //            it.
        // The "is this the last instruction of the bwg" test needs the total
        // count per bwg, which is obtained by a cheap pre-scan of the stream
        // shape only (no queue building).
        foreach (m_plusargs.local_bwg_id_q[i]) begin
            instr_cnt[m_plusargs.local_bwg_id_q[i]]  = 0;
            total_cnt[m_plusargs.local_bwg_id_q[i]]  = 0;
            seen_cnt[m_plusargs.local_bwg_id_q[i]]   = 0;
        end
        // Pre-scan: count how many instructions each bwg ends up with.
        begin
            int scan_left, scan_idx, scan_bwg;
            scan_left = 0;
            scan_bwg  = -2;
            stream_idx = 0;
            for (scan_idx = 0; scan_idx < umma_info_q.size(); scan_idx++) begin
                // MBALLOC/MBDEALLOC are transparent to the local BWG stream:
                // they never consume a block's instruction quota and never
                // count toward a bwg's total, so their position in the stream
                // cannot close (or open) a block.
                if (umma_info_q[scan_idx].opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC})
                    continue;
                while ((scan_left == 0) && (stream_idx < n_stream)) begin
                    scan_bwg  = m_plusargs.local_bwg_id_q[stream_idx];
                    scan_left = m_plusargs.local_bwg_instr_num_q[stream_idx];
                    stream_idx++;
                end
                if (scan_left > 0) begin
                    if (total_cnt.exists(scan_bwg)) total_cnt[scan_bwg]++;
                    scan_left--;
                end
                else if ((n_stream > 0) &&
                         total_cnt.exists(m_plusargs.local_bwg_id_q[n_stream - 1]))
                    total_cnt[m_plusargs.local_bwg_id_q[n_stream - 1]]++;
            end
        end

        // Single pass: place each instruction and maintain the counters.
        cur_bwg    = -2;
        stream_idx = 0;
        begin
            int left;
            left = 0;
            for (instr_idx = 0; instr_idx < umma_info_q.size(); instr_idx++) begin
                instr_c = umma_info_q[instr_idx];
                // MBALLOC/MBDEALLOC bypass the local BWG queues entirely and
                // flow through the ordinary instruction dispatch below (the
                // vseq forks umma_dispatch alongside the local-bwg consumer
                // when the stream is configured). They carry no
                // local_bwg_id/ls_vbase pin and must not open or close any
                // block: a 2WG paired MBALLOC clone, for instance, would
                // otherwise be placed as an extra instruction of the block
                // and stall the release behind its (nonexistent) done.
                if (instr_c.opcode inside {OPCODE_G_MBALLOC, OPCODE_G_MBDEALLOC})
                    continue;
                // Advance the stream to the entry that owns this instruction.
                while ((left == 0) && (stream_idx < n_stream)) begin
                    cur_bwg = m_plusargs.local_bwg_id_q[stream_idx];
                    left    = m_plusargs.local_bwg_instr_num_q[stream_idx];
                    if (!local_bwg_tran_q.exists(cur_bwg)) begin
                        local_bwg_order_q.push_back(cur_bwg);
                        local_bwg_tran_q[cur_bwg] = '{};
                    end
                    if (cur_bwg >= 0) begin
                        cur_vbase0[cur_bwg] = m_plusargs.ppu0_ls_vbase_q[stream_idx];
                        cur_vbase1[cur_bwg] = m_plusargs.ppu1_ls_vbase_q[stream_idx];
                        // Close a previous block of this bwg that was left
                        // open with an unbounded quota (the stream came back
                        // to it). Every instruction of the earlier run has
                        // already been placed by the time we get here.
                        if (instr_cnt[cur_bwg] < 0) begin
                            local_bwg_tran_q[cur_bwg].push_back(
                                make_local_bwg_gac_tran(2'b01, cur_bwg, 0, 1'b0));
                            if (m_config.is_dut_dppu_2ppu_mode)
                                local_bwg_tran_q[cur_bwg].push_back(
                                    make_local_bwg_gac_tran(2'b01, cur_bwg, 0, 1'b1));
                            instr_cnt[cur_bwg] = 0;
                        end
                    end
                    stream_idx++;
                end
                if (cur_bwg == -2)
                    continue;

                // 1) Counter is 0 -> this is the FIRST instruction of the
                //    bwg's block: open it with the assign message(s).
                if ((cur_bwg >= 0) && (instr_cnt[cur_bwg] == 0)) begin
                    // Hold mode: every streamed bwg stays allocated until the
                    // end of the stream, so the same bwg_id can never open a
                    // second block (a re-assign while the tag is still live
                    // would be an RTL protocol violation, not a hold test).
                    if (m_plusargs.local_bwg_hold_en && hold_open_q.exists(cur_bwg)) begin
                        `uvm_fatal(get_type_name(), $sformatf(
                            "local_bwg_hold_en: bwg_id %0d opens a second block while still held (duplicate streamed local_bwg_id); hold mode requires each streamed id to appear in exactly one block",
                            cur_bwg))
                    end
                    if (m_plusargs.local_bwg_hold_en)
                        hold_open_q[cur_bwg] = 1'b1;
                    local_bwg_tran_q[cur_bwg].push_back(
                        make_local_bwg_gac_tran(2'b00, cur_bwg, cur_vbase0[cur_bwg], 1'b0));
                    if (m_config.is_dut_dppu_2ppu_mode)
                        local_bwg_tran_q[cur_bwg].push_back(
                            make_local_bwg_gac_tran(2'b00, cur_bwg, cur_vbase1[cur_bwg], 1'b1));
                    // Arm: bounded by the entry's remaining quota, or
                    // unbounded (-1) when the stream already ran dry
                    // (left == 0 means leftovers keep landing here).
                    instr_cnt[cur_bwg] = (left > 0) ? left : -1;
                end

                // 2) Place the instruction and advance the counters.
                local_bwg_tran_q[cur_bwg].push_back(instr_c);
                seen_cnt[cur_bwg]++;
                if (instr_cnt[cur_bwg] > 0)
                    instr_cnt[cur_bwg]--;

                // 3) Close the block when the quota is used up, or when this
                //    was the last instruction this bwg will ever receive.
                //    The last-instruction test must not depend on the quota
                //    state: a quota far larger than the actual instruction
                //    count (the base-test default) never reaches 0, so the
                //    release would never be pushed.
                //    Hold mode: no mid-stream release 鈥?the release is
                //    deferred to the end of the whole stream (appended after
                //    the loop below), so every streamed bwg_id stays live in
                //    the RTL ls_vbase table simultaneously.
                is_last_of_bwg = (seen_cnt[cur_bwg] == total_cnt[cur_bwg]);
                if (!m_plusargs.local_bwg_hold_en &&
                    (cur_bwg >= 0) &&
                    ((instr_cnt[cur_bwg] == 0) || is_last_of_bwg)) begin
                    local_bwg_tran_q[cur_bwg].push_back(
                        make_local_bwg_gac_tran(2'b01, cur_bwg, 0, 1'b0));
                    if (m_config.is_dut_dppu_2ppu_mode)
                        local_bwg_tran_q[cur_bwg].push_back(
                            make_local_bwg_gac_tran(2'b01, cur_bwg, 0, 1'b1));
                    instr_cnt[cur_bwg] = 0;
                end

                if (left > 0)
                    left--;
            end
            // Stream ended: any bwg still open with an unbounded quota gets
            // its release here (all of its instructions were placed above).
            // Hold mode: EVERY held bwg is released here 鈥?the end of the
            // whole instruction stream 鈥?so the final state still returns to
            // all-clear. Non-hold mode keeps the original unbounded-only
            // drain (bounded blocks were already closed above).
            foreach (instr_cnt[b]) begin
                if ((b >= 0) &&
                    (m_plusargs.local_bwg_hold_en
                        ? hold_open_q.exists(b)
                        : (instr_cnt[b] < 0))) begin
                    local_bwg_tran_q[b].push_back(
                        make_local_bwg_gac_tran(2'b01, b, 0, 1'b0));
                    if (m_config.is_dut_dppu_2ppu_mode)
                        local_bwg_tran_q[b].push_back(
                            make_local_bwg_gac_tran(2'b01, b, 0, 1'b1));
                    instr_cnt[b] = 0;
                end
            end
        end

        `uvm_info(get_type_name(), $sformatf("[PSC SEQ] local bwg schedule: %0d bwg queues built from %0d instructions",
                local_bwg_order_q.size(), umma_info_q.size()), UVM_LOW)
    endtask

    // GAC local BWG per-cycle consumer: every cycle inspect the head of all
    // bwg queues (in first-seen order). The vseq never drives interfaces 鈥?    // GAC beats go as pscPpusRmTran items (rmGacLsAlloc/rmGacLsClear) through
    // the rm sequencer(s), and this task only SAMPLES the ls_vbase table
    // ports (mon_ck) to know when a beat has really been pushed out:
    //   bus_id=2'b10 instruction: issue it straight away (pop);
    //   bus_id=2'b00 assign: dut_mma mode -> send only to the main
    //     ppusRm agent; dut_dppu_2ppu mode -> send to both PPU0/PPU1 rm
    //     sides. Pop only after BOTH sides' valid is sampled high;
    //   bus_id=2'b01 release: the rm agents emit the clear; pop only after
    //     the clear valid is sampled (both sides in dut_dppu_2ppu mode).
    // A queue whose head cannot be popped yet (assign/release pending)
    // blocks that queue only; other queues keep flowing.
    virtual task umma_local_bwg_consume();
        virtual pscPpusRmIf rm_vif;
        pscUmmaTran head;
        int bwg_id;
        int k;
        rm_vif = p_sequencer.m_pscPpusRm_sequencer.m_config.vif;
        forever begin
            @(rm_vif.mon_ck);
            for (k = 0; k < local_bwg_order_q.size(); k++) begin
                bwg_id = local_bwg_order_q[k];
                while (local_bwg_tran_q[bwg_id].size() > 0) begin
                    head = local_bwg_tran_q[bwg_id][0];
                    `uvm_info(get_type_name(),
                        $sformatf("[PSC SEQ] local bwg consume: bwg=%0d head bus_id=%0d qsize=%0d @%0t",
                                  bwg_id, head.bus_id, local_bwg_tran_q[bwg_id].size(), $time),
                        UVM_LOW)
                    if (head.bus_id == 2'b10) begin
                        // Plain instruction beat: hand to the PpusData path.
                        drive_local_bwg_instr(head);
                        local_bwg_tran_q[bwg_id].pop_front();
                    end
                    else if (head.bus_id == 2'b00) begin
                        // Assign: send this side's rm item, then pop only
                        // after THIS side's alloc valid is sampled (each
                        // queue entry owns one side; the sibling entry
                        // follows right after for the other side).
                        drive_local_bwg_gac(head);
                        wait_local_bwg_gac_sent(2'b00, head.ppu_id);
                        local_bwg_tran_q[bwg_id].pop_front();
                    end
                    else if (head.bus_id == 2'b01) begin
                        // Release: wait until every instruction of this
                        // bwg_id is retired (inflight empty) 鈥?the done
                        // monitors pop them as the instrs finish. Then send
                        // this side's rm item and pop only after THIS side's
                        // clear valid is sampled.
                        `uvm_info(get_type_name(), "[PSC SEQ] release: pre-drain", UVM_LOW)
                        wait_local_bwg_inflight_drained(head.local_bwg_id);
                        `uvm_info(get_type_name(), "[PSC SEQ] release: drained, driving", UVM_LOW)
                        drive_local_bwg_gac(head);
                        `uvm_info(get_type_name(), "[PSC SEQ] release: driven, waiting sent", UVM_LOW)
                        wait_local_bwg_gac_sent(2'b01, head.ppu_id);
                        `uvm_info(get_type_name(), "[PSC SEQ] release: sent, popping", UVM_LOW)
                        local_bwg_tran_q[bwg_id].pop_front();
                    end
                    else begin
                        `uvm_fatal(get_type_name(), $sformatf("local bwg queue head has bad bus_id %0d", head.bus_id))
                    end
                end
            end
        end
    endtask

    // Drive ONE GAC beat: each queue entry owns exactly one side 鈥?the
    // tran's ppu_id picks the rm agent (main = PPU0/dut_mma, _1 = PPU1,
    // dut_dppu_2ppu only) and its own ls_vbase rides the beat. The
    // broadcast to both sides is done by the SCHEDULER placing two entries
    // (one per side, each with its own vbase for an assign); this task
    // never fans out on its own, so no side is double-driven and each
    // table gets its own vbase.
    virtual task drive_local_bwg_gac(pscUmmaTran gac);
        bit ppu1_side;
        ppu1_side = m_config.is_dut_dppu_2ppu_mode && (gac.ppu_id == 1'b1);
        if (gac.bus_id == 2'b00)
            send_gac_ls_item(ppu1_side, 1'b1, gac.local_bwg_id, gac.ls_vbase[11:0]);
        else
            send_gac_ls_item(ppu1_side, 1'b0, gac.local_bwg_id, 0);
    endtask

    // Block until every inflight instruction of local_bwg_id is retired
    // (dppu done-id sideband monitor pops them). When the debug sideband
    // ids are not compiled in (PSC_DPPU_DONE_SIDEBAND_DEBUG off) or the
    // monitor vif is missing, no retirement is observable: warn and
    // fall through so a release is still issued.
    virtual task wait_local_bwg_inflight_drained(bit [8:0] local_bwg_id);
        bit observ_any;
        `uvm_info(get_type_name(),
            $sformatf("[PSC SEQ] drain enter: bwg=%0d exists=%0d size=%0d @%0t",
                local_bwg_id, inflight_umma_q.exists(local_bwg_id),
                inflight_umma_q.exists(local_bwg_id) ? inflight_umma_q[local_bwg_id].size() : 0,
                $time), UVM_LOW)
        // 1WG (one_wg_done) exists in both modes; 2WG exists in both too
        // (dut_dppu_2ppu: dppu done-id sideband; dut_mma: two_wg_*_done_*
        // through psd2mma) 鈥?all sampled under VIVANTE_DV_DEBUG.
        observ_any = (p_sequencer.m_pscPpusData_sequencer != null) ||
                     (m_config.is_dut_dppu_2ppu_mode && (p_sequencer.m_pscPpusData_1_sequencer != null));
        if (!observ_any) begin
            `uvm_warning(get_type_name(), "inflight tracking: no done monitor vif, release not gated")
            return;
        end
        while (inflight_umma_q.exists(local_bwg_id) &&
               (inflight_umma_q[local_bwg_id].size() > 0)) begin
            if (p_sequencer.m_pscPpusData_sequencer != null)
                @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
            else
                @(p_sequencer.m_pscPpusData_1_sequencer.m_config.psd2mma_vif.mon_ck);
        end
    endtask

    // One rm sequencer item for a GAC ls_vbase table beat: alloc (is_alloc)
    // or clear, on the main (ppu1_side=0) or the PPU1 (ppu1_side=1) rm agent.
    virtual task send_gac_ls_item(bit ppu1_side, bit is_alloc,
                                   bit [8:0] local_bwg_id, bit [11:0] ls_vbase);
        pscPpuRmBaseSeq rm_seq;
        pscPpusRmSequencer rm_seqr;
        rm_seqr = ppu1_side ? p_sequencer.m_pscPpusRm_1_sequencer
                            : p_sequencer.m_pscPpusRm_sequencer;
        if (rm_seqr == null) begin
            `uvm_fatal(get_type_name(), $sformatf("GAC ls beat: no %s rm sequencer",
                    ppu1_side ? "PPU1" : "main"))
            return;
        end
        rm_seq = pscPpuRmBaseSeq#(pscPpusRmTran)::type_id::create("rm_seq");
        rm_seq.trans_type_c         = is_alloc ? rmGacLsAlloc : rmGacLsClear;
        rm_seq.gac_ls_local_bwg_id  = local_bwg_id;
        rm_seq.gac_ls_ls_vbase      = ls_vbase;
        rm_seq.start(rm_seqr);
    endtask

    // Sample-only wait: poll the ls_vbase table ports on mon_ck until the
    // expected beat's valid is seen (assign=alloc valid, release=clear
    // valid) on the side that owns this beat (gac.ppu_id; dut_mma mode is
    // always the main side).
    virtual task wait_local_bwg_gac_sent(bit [1:0] gac_bus_id, bit ppu_id);
        virtual pscGac2MmaIf vif;
        vif = (m_config.is_dut_dppu_2ppu_mode && (ppu_id == 1'b1)) ?
              m_config.pscGac2Mma_1_vif : m_config.pscGac2Mma_vif;
        if (vif != null)
            wait_gac_ls_beat_seen(vif, gac_bus_id);
        else
            `uvm_warning(get_type_name(), "wait_local_bwg_gac_sent: side vif is null, beat not confirmed")
    endtask

    virtual task wait_gac_ls_beat_seen(virtual pscGac2MmaIf vif, bit [1:0] gac_bus_id);
        bit seen;
        bit want_alloc;
        bit want_clear;
        want_alloc = (gac_bus_id == 2'b00);
        want_clear = (gac_bus_id == 2'b01);
        seen = 1'b0;
        while (!seen) begin
            @(vif.mon_ck);
            seen = (want_alloc && (vif.mon_ck.gac2ppu_mma_ls_alloc_valid === 1'b1)) ||
                   (want_clear && (vif.mon_ck.gac2ppu_mma_ls_clear_valid === 1'b1));
        end
    endtask

    // Hand one plain UMMA instruction beat to the PpusData sequencer
    // (same routing as umma_dispatch: ppu_id selects the PPU1 sequencer).
    virtual task drive_local_bwg_instr(pscUmmaTran instr);
        pscPpusDataDefaultSeq #(pscUmmaTran) pscPpusData_seq;
        if (instr.issue_gap_cycle > 0)
            repeat (instr.issue_gap_cycle)
                @(p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif.mon_ck);
        pscPpusData_seq = pscPpusDataDefaultSeq::type_id::create("pscPpusData_seq");
        pscPpusData_seq.umma_data = instr;
        // Track the instruction as inflight for its local_bwg_id (fixed
        // bwg only; -1 random entries have no release gate to satisfy).
        // No macro gate: VIVANTE_DV_DEBUG is always defined by
        // top_define.svh (in the compile filelist), so the done sampling
        // below always compiles and runs.
        if ((instr.bus_id == 2'b10) && (instr.local_bwg_id >= 0) &&
            (instr.opcode inside {OPCODE_G_UMMA, OPCODE_G_MBSHIFT, OPCODE_G_LDLSTMB, OPCODE_G_TEMBAR}))
            inflight_umma_q[instr.local_bwg_id].push_back(instr);
        if (p_sequencer.m_pscPpusData_1_sequencer != null && instr.ppu_id == 1'b1)
            pscPpusData_seq.start(p_sequencer.m_pscPpusData_1_sequencer);
        else
            pscPpusData_seq.start(p_sequencer.m_pscPpusData_sequencer);
    endtask

    // Inflight retirement monitors:
    //  - 1WG umma/mbshift/ldlstmb (BOTH modes): gc_ppu_mma_depchk
    //    one_wg_done_*, sampled through pscPsd2mma(_1)_vif.
    //  - TEMBAR (BOTH modes, BOTH wg_cnts): a tembar instr is done the
    //    moment ppu_mma sends its request to cbctrl (ppu_mma2cbctrl_
    //    tembar_req_valid/_pkt); local_bwg_id and the debug PC ride the
    //    beat to identify which instr finished. Sampled in the per-side
    //    loop (1wg task) since the req fires from the owning ctrl.
    //  - 2WG umma/mbshift/ldlstmb, dut_dppu_2ppu mode: the gc_dppu_mma_ctrl
    //    done-id sideband FIFOs (pscDppuMmaDone_vif).
    //  - 2WG umma/mbshift/ldlstmb, dut_mma mode: the gc_ppu_mma_instr_issue_
    //    ctrl two_wg_*_done_* fifos, sampled through pscPsd2mmaIf.
    virtual task umma_local_bwg_done_monitor();
        virtual pscDppuMmaDoneIf done_vif;
        virtual pscPsd2mmaIf psd2mma_vif;
        virtual pscPsd2mmaIf psd2mma_1_vif;
        if (!m_config.is_dut_dppu_2ppu_mode || (m_config.pscDppuMmaDone_vif == null))
            done_vif = null;
        else
            done_vif = m_config.pscDppuMmaDone_vif;
        psd2mma_vif = (p_sequencer.m_pscPpusData_sequencer != null) ?
                      p_sequencer.m_pscPpusData_sequencer.m_config.psd2mma_vif : null;
        if (m_config.is_dut_dppu_2ppu_mode && (p_sequencer.m_pscPpusData_1_sequencer != null))
            psd2mma_1_vif = p_sequencer.m_pscPpusData_1_sequencer.m_config.psd2mma_vif;
        else
            psd2mma_1_vif = null;
        fork
            if (done_vif != null && m_config.is_dut_dppu_2ppu_mode)
                umma_local_bwg_2wg_done_sample(done_vif);
            if (psd2mma_vif != null)
                umma_local_bwg_1wg_done_sample(psd2mma_vif);
            if (psd2mma_1_vif != null)
                umma_local_bwg_1wg_done_sample(psd2mma_1_vif);
            // 2WG instr_issue_ctrl two_wg_*_done_* sampling runs in BOTH
            // modes: in dut_dppu_2ppu each gc_ppu_mma_ctrl (u_ppu0/u_ppu1)
            // has its own two_wg done fifos, and the dppu done-id sideband
            // above carries no local_bwg_id (ids compiled out), so this is
            // the only id-carrying 2WG retirement observation there too.
            if (psd2mma_vif != null && (!m_config.is_dut_dppu_2ppu_mode))
                umma_local_bwg_2wg_mma_mode_done_sample(psd2mma_vif);
            if (psd2mma_1_vif != null && (!m_config.is_dut_dppu_2ppu_mode))
                umma_local_bwg_2wg_mma_mode_done_sample(psd2mma_1_vif);
        join
    endtask

    // 2WG done sampling loop (dut_dppu_2ppu mode). TEMBAR is not covered
    // here (no sideband fifo): a tembar instr is done the moment ppu_mma
    // sends its request to cbctrl, sampled in the 1wg loop below for both
    // wg_cnts.
    virtual task umma_local_bwg_2wg_done_sample(virtual pscDppuMmaDoneIf done_vif);
        forever begin
            @(done_vif.mon_ck);
`ifdef PSC_DPPU_DONE_SIDEBAND_DEBUG
            if (done_vif.mon_ck.umma_done_id_sideband_fifo_pop)
                pop_inflight(done_vif.mon_ck.umma_done_id_sideband_fifo_top_local_bwg_id,
                            done_vif.mon_ck.umma_done_id_sideband_fifo_top_ppu_id);
            if (done_vif.mon_ck.mbshift_done_id_sideband_fifo_pop)
                pop_inflight(done_vif.mon_ck.mbshift_done_id_sideband_fifo_top_local_bwg_id,
                            done_vif.mon_ck.mbshift_done_id_sideband_fifo_top_ppu_id);
            if (done_vif.mon_ck.ldlstmb_done_id_sideband_fifo_pop)
                pop_inflight(done_vif.mon_ck.ldlstmb_done_id_sideband_fifo_top_local_bwg_id,
                            done_vif.mon_ck.ldlstmb_done_id_sideband_fifo_top_ppu_id);
`endif
        end
    endtask

    // Per-side done sampling loop (both modes): 1WG umma/mbshift/ldlstmb/
    // tembar via one_wg_done_*, and ALL tembar (1WG and 2WG) via
    // ppu_mma2cbctrl_tembar_req_valid 鈥?a tembar instr is done the moment
    // ppu_mma sends its request to cbctrl; local_bwg_id (+ debug PC) rides
    // the beat to identify which instr finished.
    virtual task umma_local_bwg_1wg_done_sample(virtual pscPsd2mmaIf psd_vif);
        forever begin
            @(psd_vif.mon_ck);
            if (psd_vif.mon_ck.one_wg_done_valid) begin
                `uvm_info(get_type_name(),
                    $sformatf("[PSC SEQ] 1wg done beat: bwg=%0d ppu=%0d opcode=%0d inflight=%0d @%0t",
                        psd_vif.mon_ck.one_wg_done_local_bwg_id,
                        psd_vif.mon_ck.one_wg_done_ppu_id,
                        psd_vif.mon_ck.one_wg_done_instr_opcode,
                        inflight_umma_q.exists(psd_vif.mon_ck.one_wg_done_local_bwg_id) ?
                            inflight_umma_q[psd_vif.mon_ck.one_wg_done_local_bwg_id].size() : -1,
                        $time), UVM_LOW)
                // one_wg_done covers umma/mbshift/ldlstmb/tembar 1WG instrs;
                // tembar is retired by the cbctrl-req beat below instead.
                if (psd_vif.mon_ck.one_wg_done_instr_opcode != 10'(OPCODE_G_TEMBAR))
                    pop_inflight(psd_vif.mon_ck.one_wg_done_local_bwg_id,
                                psd_vif.mon_ck.one_wg_done_ppu_id);
            end
            // tembar (any wg_cnt): sent to cbctrl means done. The beat
            // carries local_bwg_id (+ PC for identification).
            if (psd_vif.mon_ck.ppu_mma2cbctrl_tembar_req_valid)
                pop_inflight(psd_vif.mon_ck.ppu_mma2cbctrl_tembar_req_pkt.local_bwg_id,
                            1'b0);
        end
    endtask

    // 2WG done sampling loop, dut_mma mode (bench-modeled dppu): the
    // gc_ppu_mma_instr_issue_ctrl two_wg_*_done_* fifos, sampled through
    // pscPsd2mmaIf. Each valid beat retires one 2WG instr
    // (VIVANTE_DV_DEBUG). TEMBAR is not covered here: it retires in the
    // per-side tembar-req loop above (both wg_cnts).
    virtual task umma_local_bwg_2wg_mma_mode_done_sample(virtual pscPsd2mmaIf psd_vif);
        forever begin
            @(psd_vif.mon_ck);
            if (psd_vif.mon_ck.two_wg_umma_done_valid)
                pop_inflight(psd_vif.mon_ck.two_wg_umma_done_local_bwg_id,
                            psd_vif.mon_ck.two_wg_umma_done_ppu_id);
            if (psd_vif.mon_ck.two_wg_ldlstmb_done_valid)
                pop_inflight(psd_vif.mon_ck.two_wg_ldlstmb_done_local_bwg_id,
                            psd_vif.mon_ck.two_wg_ldlstmb_done_ppu_id);
            if (psd_vif.mon_ck.two_wg_mbshift_done_valid)
                pop_inflight(psd_vif.mon_ck.two_wg_mbshift_done_local_bwg_id,
                            psd_vif.mon_ck.two_wg_mbshift_done_ppu_id);
        end
    endtask

    // Retire one inflight instruction of bwg_id (issued from ppu_id): the
    // done sideband top of each fifo is one instr per pop, matched by
    // issue ppu_id. With debug ids compiled out the pop retires from the
    // matching bwg queue head (ids unknown), still by fifo order.
    virtual function void pop_inflight(bit [8:0] local_bwg_id, bit ppu_id);
        pscUmmaTran cand[$];
        if (!inflight_umma_q.exists(local_bwg_id))begin
            `uvm_error(get_type_name(), $sformatf("local bwg_ id %d not exists", local_bwg_id))
            return;
        end
        if (inflight_umma_q[local_bwg_id].size() == 0)begin
            `uvm_error(get_type_name(), $sformatf("local bwg_ id %d not exists", local_bwg_id))
            return;
        end
        // Prefer the oldest instruction issued from that PPU side.
        cand = inflight_umma_q[local_bwg_id].find_first with (item.ppu_id == ppu_id);
        if (cand.size() > 0) begin
            foreach (inflight_umma_q[local_bwg_id][i]) begin
                if (inflight_umma_q[local_bwg_id][i].ppu_id == ppu_id) begin
                    inflight_umma_q[local_bwg_id].delete(i);
                    break;
                end
            end
        end
        else begin
            // no side match (1WG instr or mirrored clone): retire the head
            void'(inflight_umma_q[local_bwg_id].pop_front());
           //`uvm_error(get_type_name(), $sformatf("local bwg id %d not exists do not exist ppu_id %d", local_bwg_id, ppu_id))
        end
        `uvm_info(get_type_name(), $sformatf("[PSC SEQ] local bwg inflight: bwg_id=%0d retired one, %0d left",
                local_bwg_id, inflight_umma_q[local_bwg_id].size()), UVM_LOW)
    endfunction

    virtual task instruction_dispatch(psctQppuId qppu_id);
        forever begin
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
            while(instr_info_q[qppu_id].size() > 0)begin
                pscInstrInfo instr_info_c;
                bit issue_check_pass, issue_done, group_initial_done, barrier_alloc_done;
                psctNBBase current_barrier_base;
                int current_state_set;
                int current_uvm_id;
                bit current_wg_barrier_initial_done;
                int ready_idx;
                bit [63:0] blocked_wgs;
                ready_idx = -1;
                blocked_wgs = '0;
                // A barrier wait belongs to its WG, not the shared QPPU queue.
                // Skip that WG's later entries too, preserving its FIFO order.
                for (int idx = 0; idx < instr_info_q[qppu_id].size(); idx++) begin
                    pscInstrInfo candidate;
                    candidate = instr_info_q[qppu_id][idx];
                    if (blocked_wgs[candidate.wg_number])
                        continue;
                    if (((candidate.opcode == OPCODE_BARRIER) ||
                         ((candidate.opcode == OPCODE_EXIT) &&
                          wg_barrier_initial_done[candidate.wg_number])) &&
                        (wg_barrier_needs_initial[candidate.wg_number] ||
                         wg_barrier_reinitial_pending[candidate.wg_number])) begin
                        blocked_wgs[candidate.wg_number] = 1;
                        continue;
                    end
                    ready_idx = idx;
                    break;
                end
                if (ready_idx < 0)
                    break;
                instr_info_c = instr_info_q[qppu_id][ready_idx];
                instr_info_q[qppu_id].delete(ready_idx);
                current_barrier_base = wg_status_table[instr_info_c.wg_number].base;
                current_state_set = wg_status_table[instr_info_c.wg_number].state_set;
                current_uvm_id = wg_status_table[instr_info_c.wg_number].uvm_id;
                current_wg_barrier_initial_done = wg_barrier_initial_done[instr_info_c.wg_number];
                instr_info_c.pack2struct();
                if (instr_info_c.last_instr_of_sg) begin
                    sg_exit_pending[qppu_id][instr_info_c.group_number] = 1;
                    sg_exit_uses_rm[qppu_id][instr_info_c.group_number] =
                        (instr_info_c.opcode == OPCODE_EXIT);
                end
                case (qppu_id)
                    0: begin
                        pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 0) qppuctrl_seq;
                        qppuctrl_seq = pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 0)::type_id::create("qppuctrl_seq");
                        `uvm_do_on_with(qppuctrl_seq, p_sequencer.m_pscQppuCtrl_0_sequencer, {
                            `PSC_DISPATCH_INSTR
                        })
                    end
                    1: begin
                        pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 1) qppuctrl_seq;
                        qppuctrl_seq = pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 1)::type_id::create("qppuctrl_seq");
                        `uvm_do_on_with(qppuctrl_seq, p_sequencer.m_pscQppuCtrl_1_sequencer, {
                            `PSC_DISPATCH_INSTR
                        })
                    end
                    2: begin
                        pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 2) qppuctrl_seq;
                        qppuctrl_seq = pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 2)::type_id::create("qppuctrl_seq");
                        `uvm_do_on_with(qppuctrl_seq, p_sequencer.m_pscQppuCtrl_2_sequencer, {
                            `PSC_DISPATCH_INSTR
                        })
                    end
                    3: begin
                        pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 3) qppuctrl_seq;
                        qppuctrl_seq = pscQppuCtrlBaseSeq#(pscQppuCtrlTran, 3)::type_id::create("qppuctrl_seq");
                        `uvm_do_on_with(qppuctrl_seq, p_sequencer.m_pscQppuCtrl_3_sequencer, {
                            `PSC_DISPATCH_INSTR
                        })
                    end
                    default: `uvm_fatal("QPPU", $sformatf("bad qppu_id=%0d", qppu_id))
                endcase
                dispatched_req_num++;
                active_wg_batch[instr_info_c.wg_number].dispatched_instr_num++;
                wg_scheduler_activity++;
            end
        end
    endtask

    virtual task last_instr_of_sg_update(psctQppuId qppu_id);
        bit [1:0] exit_valid;
        bit [1:0] exit_update;
        psctSgId  exit_sg[2];
        psctWgId  exit_wg[2];
        psctSgId  sg_id;
        psctWgId  wg_id;

        forever begin
            exit_valid = '0;
            exit_update = '0;
            case(qppu_id)
                0: begin
                    @(m_config.pscQppuCtrl_0_vif.mon_ck);
                    exit_valid[0] =
                        (m_config.pscQppuCtrl_0_vif.mon_ck.barrier2ppusch_update_valid === 1'b1) &&
                        (m_config.pscQppuCtrl_0_vif.mon_ck.barrier2ppusch_update_mode == exit);
                    exit_sg[0] = m_config.pscQppuCtrl_0_vif.mon_ck.barrier2ppusch_update_group_number;
                    exit_valid[1] = (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_0_group_terminate_valid === 1'b1);
                    exit_sg[1] = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_0_group_terminate_group_number;
                end

                1: begin
                    @(m_config.pscQppuCtrl_1_vif.mon_ck);
                    exit_valid[0] =
                        (m_config.pscQppuCtrl_1_vif.mon_ck.barrier2ppusch_update_valid === 1'b1) &&
                        (m_config.pscQppuCtrl_1_vif.mon_ck.barrier2ppusch_update_mode == exit);
                    exit_sg[0] = m_config.pscQppuCtrl_1_vif.mon_ck.barrier2ppusch_update_group_number;
                    exit_valid[1] = (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_1_group_terminate_valid === 1'b1);
                    exit_sg[1] = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_1_group_terminate_group_number;
                end

                2: begin
                    @(m_config.pscQppuCtrl_2_vif.mon_ck);
                    exit_valid[0] =
                        (m_config.pscQppuCtrl_2_vif.mon_ck.barrier2ppusch_update_valid === 1'b1) &&
                        (m_config.pscQppuCtrl_2_vif.mon_ck.barrier2ppusch_update_mode == exit);
                    exit_sg[0] = m_config.pscQppuCtrl_2_vif.mon_ck.barrier2ppusch_update_group_number;
                    exit_valid[1] = (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_2_group_terminate_valid === 1'b1);
                    exit_sg[1] = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_2_group_terminate_group_number;
                end

                3: begin
                    @(m_config.pscQppuCtrl_3_vif.mon_ck);
                    exit_valid[0] =
                        (m_config.pscQppuCtrl_3_vif.mon_ck.barrier2ppusch_update_valid === 1'b1) &&
                        (m_config.pscQppuCtrl_3_vif.mon_ck.barrier2ppusch_update_mode == exit);
                    exit_sg[0] = m_config.pscQppuCtrl_3_vif.mon_ck.barrier2ppusch_update_group_number;
                    exit_valid[1] = (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_3_group_terminate_valid === 1'b1);
                    exit_sg[1] = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2ppusch_3_group_terminate_group_number;
                end

            endcase

            if (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ !== 1'b1)
                continue;
            for (int source = 0; source < 2; source++) begin
                if (exit_valid[source]) begin
                    exit_wg[source] = sgStatusTable[qppu_id][exit_sg[source]].wg_number;
                    if (source == 0)
                        exit_update[source] =
                            sg_exit_pending[qppu_id][exit_sg[source]] &&
                            wg_barrier_initial_done[exit_wg[source]] &&
                            !sg_exit_uses_rm[qppu_id][exit_sg[source]];
                    else
                        exit_update[source] =
                            sg_exit_pending[qppu_id][exit_sg[source]] &&
                            sg_exit_uses_rm[qppu_id][exit_sg[source]];
                end
            end
            for (int source = 0; source < 2; source++) begin
                if (exit_update[source]) begin
                    sg_id = exit_sg[source];
                    wg_id = exit_wg[source];
                    if(!sgStatusTable[qppu_id][sg_id].valid)begin
                        `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq: Group is not valid, can not terminate again: qppu_id %d, sg_id %d", qppu_id, sg_id))
                    end
                    else begin
                        if(!wg_status_table[wg_id].valid)begin
                            `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq: wg is terminated, no sg can be terminated"))
                        end
                        else if(!wg_status_table[wg_id].sg_size)begin
                            `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq: sg_size is 0 sg_id = %d, this wg need terminate", sg_id))
                        end
                        else begin
                            sgStatusTable[qppu_id][sg_id].valid = 0;
                            sg_exit_pending[qppu_id][sg_id] = 0;
                            wg_status_table[wg_id].sg_size--;
                            wg_scheduler_activity++;
                            if(wg_status_table[wg_id].sg_size == 0)begin
                                wg_status_table[wg_id].valid = 0;
                                if (active_wg_batch.exists(wg_id)) begin
                                    if ((active_wg_batch[wg_id].generated_sg_remaining == 0) &&
                                        (active_wg_batch[wg_id].admitted_instr_num ==
                                         active_wg_batch[wg_id].planned_instr_num))
                                        active_wg_batch[wg_id].completed = 1;
                                end
                            end
                        end
                    end
                end
            end
        end
    endtask

    function bit check_sg_status(psctQppuId qppu_id, psctSgId sg_id, psctWgId new_wg_num);
        bit check_pass;
        psctWgId wg_number;
        if(sgStatusTable[qppu_id][sg_id].valid == 0)
            check_pass = 1;
        else if(sgStatusTable[qppu_id][sg_id].valid == 1)begin
            wg_number = sgStatusTable[qppu_id][sg_id].wg_number;
            if(wg_number != new_wg_num)
                check_pass = 0 ;
            else
                check_pass = 1;
        end
    endfunction

    virtual task initialize_wg_barrier(pscsWorkGroupInfo initial_info);
        psctWgId wg_id;
        wg_id = initial_info.wg_number;
        barrier_send_gate.close_wg(wg_id);
        wg_barrier_initial_pending[wg_id] = 1;
        wg_status_table[wg_id].barrier_check_pass = 0;
        wg_barrier_allocation(initial_info);
        // The RM initial/state port is shared. Keep each initial transaction
        // and its acknowledgement together, without holding this lock while
        // waiting for another WG's barrier resources to become free.
        wg_initial_lock.get(1);
        // Arm the state observer while RM is sending the initial sequence, so
        // a state pulse before item completion cannot be missed.
        fork
            work_group_initial(initial_info);
            begin
                if (initial_info.name_barrier_size == 0) begin
                    wait_work_group_state(initial_info);
                    wg_status_table[wg_id].barrier_check_pass = 1;
                end
                else begin
                    wait (wg_status_table[wg_id].barrier_check_pass == 1);
                end
            end
        join
        wg_barrier_initial_pending[wg_id] = 0;
        wg_initial_lock.put(1);
    endtask

    virtual task barrier_request_drive_monitor(psctQppuId qppu_id);
        logic update_valid;
        grpsch2barrier_update_t update_pkt;
        forever begin
            case (qppu_id)
                0: begin
                    @(m_config.pscQppuCtrl_0_vif.mon_ck);
                    update_valid = m_config.pscQppuCtrl_0_vif.mon_ck.grpsch2barrier_update_valid;
                    update_pkt = m_config.pscQppuCtrl_0_vif.mon_ck.grpsch2barrier_update_pkt;
                end
                1: begin
                    @(m_config.pscQppuCtrl_1_vif.mon_ck);
                    update_valid = m_config.pscQppuCtrl_1_vif.mon_ck.grpsch2barrier_update_valid;
                    update_pkt = m_config.pscQppuCtrl_1_vif.mon_ck.grpsch2barrier_update_pkt;
                end
                2: begin
                    @(m_config.pscQppuCtrl_2_vif.mon_ck);
                    update_valid = m_config.pscQppuCtrl_2_vif.mon_ck.grpsch2barrier_update_valid;
                    update_pkt = m_config.pscQppuCtrl_2_vif.mon_ck.grpsch2barrier_update_pkt;
                end
                3: begin
                    @(m_config.pscQppuCtrl_3_vif.mon_ck);
                    update_valid = m_config.pscQppuCtrl_3_vif.mon_ck.grpsch2barrier_update_valid;
                    update_pkt = m_config.pscQppuCtrl_3_vif.mon_ck.grpsch2barrier_update_pkt;
                end
            endcase
            if ((p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ === 1'b1) &&
                (update_valid === 1'b1))
            begin
                wg_barrier_req_driven[update_pkt.work_group_number]++;
                wg_scheduler_activity++;
            end
        end
    endtask

    virtual task barrier_reduce_count_clear_monitor();
        forever begin
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
            if (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ !== 1'b1) begin
                foreach (barrier_reduce_count_clear_seq[bar_id]) begin
                    barrier_reduce_count_clear_seq[bar_id] = 0;
                    barrier_reduce_count_clear_start[bar_id] = 0;
                end
                continue;
            end
            for (int bar_id = 0; bar_id < 32; bar_id++) begin
                if (m_config.top_psc_vif.get_barrier_reduce_count_clr(bar_id) === 1'b1) begin
                    barrier_reduce_count_clear_seq[bar_id]++;
                    wg_scheduler_activity++;
                    `uvm_info("BARRIER_COUNT_CLEAR", $sformatf(
                        "id=%0d clear_seq=%0d", bar_id,
                        barrier_reduce_count_clear_seq[bar_id]), UVM_LOW)
                end
            end
        end
    endtask

    virtual task wg_barrier_clear_monitor();
        logic [5:0] clear_wg;
        logic clear_valid;
        bit all_barriers_cleared;
        forever begin
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
            if (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ !== 1'b1)
                continue;
            barrier_send_gate.sample_inputs();
            clear_valid = m_config.top_psc_vif.get_barrier_clear(clear_wg);
            if ((clear_valid === 1'b1) && !$isunknown(clear_wg) &&
                wg_barrier_resource_allocated[clear_wg] &&
                barrier_send_gate.clear_armed[clear_wg]) begin
                all_barriers_cleared =
                    barrier_send_gate.record_clear(psctWgId'(clear_wg));
                `uvm_info("WG_BARRIER_CLEAR_COUNT", $sformatf(
                    "wg=%0d lifetime=%0d clear_count=%0d initial_barrier_num=%0d all_cleared=%0b",
                    clear_wg, wg_barrier_current_lifetime[clear_wg],
                    barrier_send_gate.clear_count[clear_wg],
                    barrier_send_gate.clear_target[clear_wg],
                    all_barriers_cleared), UVM_LOW)
                wg_scheduler_activity++;
                if (all_barriers_cleared)
                    wg_barrier_clear_complete[clear_wg] = 1;
            end
        end
    endtask

    function automatic bit has_waiting_barrier_exit(psctWgId wg_id);
        foreach (instr_info_q[qppu_id]) begin
            for (int idx = 0; idx < instr_info_q[qppu_id].size(); idx++) begin
                if ((instr_info_q[qppu_id][idx].wg_number == wg_id) &&
                    (instr_info_q[qppu_id][idx].opcode == OPCODE_EXIT))
                    return 1;
            end
        end
        // Dispatch removes the request before the driver actually drives it.
        // A late clear must also see an EXIT already waiting inside the driver.
        for (int qppu_id = 0; qppu_id < 4; qppu_id++) begin
            for (int sg_id = 0; sg_id < 16; sg_id++) begin
                if (sg_exit_pending[qppu_id][sg_id] &&
                    sg_exit_uses_rm[qppu_id][sg_id] &&
                    sgStatusTable[qppu_id][sg_id].valid &&
                    (sgStatusTable[qppu_id][sg_id].wg_number == wg_id))
                    return 1;
            end
        end
        return 0;
    endfunction

    virtual task schedule_barrier_reinitial();
        pscsWorkGroupInfo initial_info;
        bit explicit_next_round;
        for (int wg_id = 0; wg_id < 64; wg_id++) begin
            explicit_next_round = wg_barrier_next_lifetime_pending[wg_id] &&
                (wg_barrier_req_generated[wg_id] == wg_barrier_req_driven[wg_id]);
            if (wg_barrier_needs_initial[wg_id] &&
                !wg_barrier_reinitial_pending[wg_id] &&
                !wg_barrier_initial_pending[wg_id] &&
                !wg_barrier_resource_allocated[wg_id] &&
                !barrier_send_gate.clear_armed[wg_id] &&
                (barrier_send_gate.clear_target[wg_id] != 0) &&
                barrier_previous_round_complete(psctWgId'(wg_id)) &&
                (explicit_next_round ||
                 ((!wg_barrier_lifetime_valid[wg_id] || has_waiting_barrier_exit(psctWgId'(wg_id))) &&
                  (wg_barrier_req_generated[wg_id] >
                   wg_barrier_req_driven[wg_id])))) begin
                wg_barrier_reinitial_pending[wg_id] = 1;
                wg_barrier_needs_initial[wg_id] = 0;
                initial_info = wg_barrier_initial_info[wg_id];
                `uvm_info("WG_BARRIER_REINITIAL", $sformatf(
                    {"wg=%0d old_lifetime=%0d next_lifetime=%0d ",
                     "clear_count=%0d initial_barrier_num=%0d generated=%0d driven=%0d"},
                    wg_id, wg_barrier_current_lifetime[wg_id],
                    wg_barrier_next_lifetime[wg_id],
                    barrier_send_gate.clear_count[wg_id],
                    barrier_send_gate.clear_target[wg_id],
                    wg_barrier_req_generated[wg_id],
                    wg_barrier_req_driven[wg_id]), UVM_LOW)
                fork
                    automatic psctWgId reinitial_wg_id = psctWgId'(wg_id);
                    automatic pscsWorkGroupInfo reinitial_info = initial_info;
                    automatic bit advance_lifetime = explicit_next_round;
                    begin
                        initialize_wg_barrier(reinitial_info);
                        if (advance_lifetime) begin
                            wg_barrier_current_lifetime[reinitial_wg_id] =
                                wg_barrier_next_lifetime[reinitial_wg_id];
                            wg_barrier_round_ids[reinitial_wg_id] = '0;
                            wg_barrier_next_lifetime_pending[reinitial_wg_id] = 0;
                            `uvm_info("WG_BARRIER_LIFETIME_READY", $sformatf(
                                "wg=%0d lifetime=%0d: actual initial observed, admit new requests",
                                reinitial_wg_id, wg_barrier_current_lifetime[reinitial_wg_id]), UVM_LOW)
                        end
                        else begin
                            // A plain EXIT queued behind a completed round
                            // still needs a live barrier context to terminate.
                            wg_barrier_lifetime_valid[reinitial_wg_id] = 0;
                            wg_barrier_round_ids[reinitial_wg_id] = '0;
                        end
                        wg_barrier_reinitial_pending[reinitial_wg_id] = 0;
                        wg_scheduler_activity++;
                    end
                join_none
            end
        end
    endtask

    virtual task work_group_initial(pscsWorkGroupInfo group_info);
        pscPpuRmBaseSeq rm_seq;
        rm_seq = pscPpuRmBaseSeq#(pscPpusRmTran)::type_id::create("rm_seq");
        `uvm_do_on_with(rm_seq , p_sequencer.m_pscPpusRm_sequencer ,{
            group_info_c.wg_number           == group_info.wg_number;
            group_info_c.name_barrier_size   == group_info.name_barrier_size;
            group_info_c.base                == group_info.base;
            group_info_c.sg_size             == group_info.sg_size;
            group_info_c.state_set           == group_info.state_set;
            group_info_c.uvm_id              == group_info.uvm_id;
            trans_type_c                     == rmBarrier;
        })
    endtask

    virtual task wait_work_group_state(pscsWorkGroupInfo group_info);
        gac2barrier_state_t state_pkt;
        bit state_done;
        do begin
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
            state_pkt = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2barrier_state_pkt;
            state_done =
                (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.reset_ === 1'b1) &&
                (p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2barrier_state_valid === 1'b1) &&
                (state_pkt.state_valid === 1'b1) &&
                (state_pkt.address === `gcregTWShaderInfoRegAddrs) &&
                (state_pkt.set === group_info.state_set) &&
                (state_pkt.data[`GCREG_TW_SHADER_INFO_THREAD_ALLOCATION_LSB +:6] === group_info.sg_size);
        end while (!state_done);
    endtask

    virtual task stateload_cfi(gac2cbctrl_us_flush_inv_t state_cfi);
        pscPpuRmBaseSeq rm_seq;
        rm_seq = pscPpuRmBaseSeq#(pscPpusRmTran)::type_id::create("rm_seq");
        `uvm_do_on_with(rm_seq, p_sequencer.m_pscPpusRm_sequencer, {
            cfi_c.wg_num                     == state_cfi.wg_num;
            cfi_c.stateload_cfi_op           == state_cfi.stateload_cfi_op;
            cfi_c.stateload_cfi_type         == state_cfi.stateload_cfi_type;
            cfi_c.cfi_datacache              == state_cfi.cfi_datacache;
            cfi_c.cfi_mbarcache              == state_cfi.cfi_mbarcache;
            cfi_c.cfi_inject                 == state_cfi.cfi_inject;
            cfi_c.uvm_id                     == state_cfi.uvm_id;
            trans_type_c                     == rmState;
        })
    endtask

    virtual task wg_barrier_allocation(pscsWorkGroupInfo group_info);
        bit [31:0] requested_ids;
        requested_ids = work_group_barrier_mask(group_info);
        // Check the complete range (including wraparound), then reserve it
        // without yielding. Concurrent WG initializers cannot overlap claims.
        foreach (barrier_owner[bar_id]) begin
            if (requested_ids[bar_id]) begin
                if (!active_wg_batch.exists(group_info.wg_number))
                    `uvm_fatal("PSC_BARRIER_OWNER_MISSING", "No active instance for barrier allocation")
                if (barrier_owner[bar_id] != active_wg_batch[group_info.wg_number])
                    `uvm_fatal("PSC_BARRIER_OWNER_MISMATCH", $sformatf(
                        "wg=%0d attempted to allocate barrier_id=%0d owned by another instance",
                        group_info.wg_number, bar_id))
            end
        end
        if ((name_barrier_reschk_vec & requested_ids) != '0)
            `uvm_fatal("PSC_BARRIER_HW_RESOURCE_BUSY", $sformatf(
                "wg=%0d requested_ids=0x%08h allocated_ids=0x%08h",
                group_info.wg_number, requested_ids, name_barrier_reschk_vec))
        name_barrier_reschk_vec |= requested_ids;
        wg_barrier_resource_allocated[group_info.wg_number] =
            (group_info.name_barrier_size != 0);
    endtask

    virtual task  name_barrier_vec_check(psceResOp op, int lsb, int msb, int check_value);
        bit chkpass;
        if(op == alloc)begin
            do  begin
                chkpass = 1;
                for(int idx = lsb ;idx <= msb; idx ++)begin
                    if(name_barrier_reschk_vec[idx] != check_value)begin
                        chkpass = 'b0;
                        break;
                    end
                end
                if(!chkpass)begin
                    @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
                end
            end while(!chkpass);
        end
        else if(op == dealloc)begin
            for(int idx = lsb ;idx <= msb; idx ++)begin
                if(name_barrier_reschk_vec[idx] != check_value)begin
                    `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq: alloc wrong name_barrier,idx:%d lsb:%d,msb%d, expect no %d in the vec",idx, lsb, msb, check_value))
                end
            end
        end
    endtask

    virtual task  name_barrier_vec_alloc(int lsb, int msb, int alloc_value);
        for(int idx = lsb ;idx <= msb; idx ++)begin
            name_barrier_reschk_vec[idx] = alloc_value;
        end
    endtask

    virtual task wg_barrier_deallocation(psctWgId wg_id);
        psctNBBase nb_base;
        int nb_size;
        int msb;
        int lsb;
        if (!wg_barrier_resource_allocated[wg_id])
            return;
        nb_base = wg_barrier_initial_info[wg_id].base;
        nb_size = wg_barrier_initial_info[wg_id].name_barrier_size;
        if(nb_size > 0)begin
            if(nb_base + nb_size <= 32)begin
                msb = nb_base + nb_size - 1;
                lsb = nb_base;
                name_barrier_vec_check(dealloc, lsb, msb, 1);
                name_barrier_vec_alloc(lsb, msb, 0);
            end
            else begin
                msb = nb_base + nb_size -32 - 1;
                lsb = nb_base;
                name_barrier_vec_check(dealloc, lsb, 31, 1);
                name_barrier_vec_alloc(lsb, 31, 0);
                name_barrier_vec_check(dealloc, 0, msb, 1);
                name_barrier_vec_alloc(0, msb, 0);
            end
        end
        wg_barrier_resource_allocated[wg_id] = 0;
    endtask

    task wg_barrier_update();
        psctWgId wg_id;
        forever begin
            @(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck);
            barrier_send_gate.sample_inputs();
            if(p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2barrier_initial_valid)begin
                wg_id = p_sequencer.m_pscPpusRm_sequencer.m_config.vif.mon_ck.gac2barrier_initial_pkt.wg_num;
                wg_barrier_initial_done[wg_id] = 1;
                wg_scheduler_activity++;
                if(!wg_barrier_initial_pending[wg_id])begin
                    `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq: unexpected barrier initial, wg_id %0d", wg_id))
                end
                else if(wg_status_table[wg_id].barrier_check_pass)begin
                    `uvm_error(get_type_name(), $sformatf("[PSC SEQ] vseq:wrong wg_id allocation, the wg_id %d doesn't need barrier", wg_id))
                end
                else begin
                    wg_status_table[wg_id].barrier_check_pass = 1;
                    `uvm_info(get_type_name(), $sformatf("[PSC SEQ] vseq:barrier allocation done, wg_id %d", wg_id),UVM_LOW)
                end
            end
        end
    endtask
endclass

`endif
