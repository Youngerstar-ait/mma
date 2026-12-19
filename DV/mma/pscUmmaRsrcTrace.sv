// Immutable instruction metadata passed from pscUmmaChecker/umma_trace.
// Keep interface packet fields and mutable resource state out of this DTO.
typedef struct {
    int       pc;
    bit       wg_cnt;
    bit       keep;
    bit       reuse;
    int       wg_id;
    int       d_mode;
    int       b_buf_sel;
    bit [1:0] bs;
    int       m_size;
    bit       sp;
    // Adjacent predecessor pc in the same-wg umma_instr_valid sequence
    // (-1 = none). Used by the A-set reuse adjacency rule.
    int       prev_pc;

    // RTL A-reuse verdict from the umma_instr_valid accept cycle
    // (umma_instr_a_reuse_hit). AUTHORITATIVE hit/miss decision; the
    // bench-side is_set_reuse_hit model is no longer consulted.
    bit       rtl_a_reuse_hit;
} pscsUmmaRsrcInstrInfo;

class pscUmmaRsrcTrace extends uvm_sequence_item;

    `uvm_object_utils(pscUmmaRsrcTrace)

    typedef struct {
        bit keep;
        bit reuse;
        bit wg_cnt;
        int wg_id;
        bit vld;
        int pc;
        int d_mode;
        int b_buf_sel;

        // For B lane resource
        int ref_cnt;

        // For SFB column resource
        bit [3:0] alloc_qppu_mask;   // broadcast requests observed; target is 1111
        bit [3:0] seen_qppu_mask;    // UNUSED: old sfb_n==3 release model; kept cleared for reference
        bit [3:0] expect_qppu_mask;  // expected QPPU mask for release
        // Broadcast allocation and actual consumers are separate. Capture
        // [consumer QPPU][sfb_n] at allocation, identically on all interfaces.
        // Zero positions on a QPPU do NOT forbid its source read request.
        bit [3:0][3:0] sfb_required_n_mask;
        bit [31:0] sfb_column_mb_address;
        // Collected sfb_n positions per QPPU for this bank/address column.
        // The allocation-time matrix combines accepted request groups with
        // QPPU-local consumer positions for the selected bank; do not infer
        // fixed contiguous lanes from d_mode or from a done count.
        // Free the column only after every required position is collected.
        bit [3:0] sfb_uop_collected[4];  // [qppu_id] bitmask of collected lanes 0..3

        // For A/SFA/Meta keep/reuse: PCs that reuse this kept set in addition
        // to the original producer. Release by a reuse pc must not free the
        // producer's allocation.
        int reuse_user_pcs[$];
        // Owner (producer) has completed while reuse users still reference
        // the kept set. The pc field keeps the original producer identity.
        bit owner_done;
    } pscsOccupyStates;

    // Per-set keep record for A/SFA/Meta. A kept set survives until a fresh
    // (non-reuse) allocation overwrites that set. This mirrors the RTL, where
    // a kept set cannot be re-allocated while it is still referenced, so the
    // keep owner of a set is unambiguous once allocation is observed.
    typedef struct {
        bit valid;
        int pc;       // producer pc that last kept this set
        bit wg_cnt;
        int wg_id;
        // A-set reuse chain tail: the pc of the last instruction that USED
        // this set (the keeper itself, or the last legal reuse user). An
        // A-set reuse is legal only when the reusing instruction's adjacent
        // predecessor is exactly this chain tail (RTL umma_inst_reuse_reg
        // compares only the adjacent predecessor's fields at accept time,
        // so reuse can only hit the set the previous instruction used).
        int chain_pc; // -1: unset
    } pscsSetKeepRecord;

    psceQppuMmaTransType rsrc_type;

    // A/SFA/Meta: key = set_id, usually 0/1.
    // SFB: four physical sets, key = full set_id[1:0]. Sets 0/1 are local;
    // sets 2/3 are remote (bank = set_id[1]). Banks have independent state.
    // d_mode sharing segments describe consumers only; they do not create
    // additional copies of a physical set. No QPPU index implies a bank.
    pscsOccupyStates rsrc_states[int];

    // For B
    // key = physical B lane key
    pscsOccupyStates b_rsrc_states[bit [13:0]];

    // For A/SFA/Meta keep/reuse: per-set keep records (set_id -> keeper).
    // A set stays kept until a fresh allocation overwrites it. This is
    // independent of current occupancy: a kept set's data may outlive the
    // producer's own allocation record (see owner_done / reuse_user_pcs).
    pscsSetKeepRecord set_keep[bit];

    function new(string name = "");
        super.new(name);
        set_keep.delete();
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::new rsrc_type=%0d name=%s exit=fallthrough", this.rsrc_type, name), UVM_LOW)
    endfunction

    function void print_error(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_error("UMMA CHECKER",
            $sformatf("[UMMA RSRC TRACE] Rsrc Type %s, %s",
                      rsrc_type.name(), s), UVM_NONE, caller_file, caller_line);
    endfunction

    function void print_pass(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_info("UMMA CHECKER",
            $sformatf("[UMMA RSRC TRACE] Rsrc Type %s, %s",
                      rsrc_type.name(), s),
            UVM_LOW, caller_file, caller_line);
    endfunction

    function automatic pscsOccupyStates make_state(
        input pscsUmmaRsrcInstrInfo instr_info
    );
        pscsOccupyStates st;

        // Queue member cannot be default-initialized by '{default:0}; clear
        // it and set every scalar field explicitly.
        st.reuse_user_pcs.delete();
        st.keep      = 1'b0;
        st.reuse     = 1'b0;
        st.wg_cnt    = 1'b0;
        st.wg_id     = 0;
        st.vld       = 1'b0;
        st.pc        = 0;
        st.d_mode    = 0;
        st.b_buf_sel = 0;
        st.ref_cnt   = 0;
        st.alloc_qppu_mask  = 4'b0000;
        st.seen_qppu_mask   = 4'b0000;
        st.expect_qppu_mask = 4'b0000;
        st.sfb_required_n_mask = '0;
        st.sfb_column_mb_address = '0;
        for (int q = 0; q < 4; q++) begin
            st.sfb_uop_collected[q] = 4'b0000;
        end
        st.owner_done = 1'b0;

        st.pc        = instr_info.pc;
        st.vld       = 1'b1;
        st.wg_cnt    = instr_info.wg_cnt;
        st.keep      = instr_info.keep;
        st.reuse     = instr_info.reuse;
        st.wg_id     = instr_info.wg_id;
        st.d_mode    = instr_info.d_mode;
        st.b_buf_sel = instr_info.b_buf_sel;

        begin
            pscsOccupyStates occupancy_state_result;
            occupancy_state_result = st;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::make_state rsrc_type=%0d instr_info=%p ret=%p", this.rsrc_type, instr_info, occupancy_state_result), UVM_LOW)
            return occupancy_state_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::make_state rsrc_type=%0d instr_info=%p exit=fallthrough", this.rsrc_type, instr_info), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Keep / reuse for A / SFA / Meta
    // ------------------------------------------------------------

    function bit is_keep_reuse_resource();

        begin
            bit resource_supports_keep_reuse;
            resource_supports_keep_reuse = (rsrc_type inside {pscvA, pscvSfa, pscvMeta});
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_keep_reuse_resource rsrc_type=%0d ret=%0d", this.rsrc_type, resource_supports_keep_reuse), UVM_LOW)
            return resource_supports_keep_reuse;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::is_keep_reuse_resource rsrc_type=%0d exit=fallthrough", this.rsrc_type), UVM_LOW)
    endfunction

    // Per-set keep bookkeeping on a fresh (non-reuse) allocation:
    //   - the allocator never picks a set that is still kept-and-referenced,
    //     so a fresh alloc into this set means the previous kept data is
    //     destroyed and this instruction becomes the set's new keeper;
    //   - a keep instruction records itself as this set's keeper.
    // instr_info carries prev_pc: the adjacent predecessor pc of this
    // instruction in the same-wg umma_instr_valid sequence (-1 = none).
    // It is recorded with the keep record so the A-set reuse adjacency
    // rule (is_set_reuse_hit) can compare against it later.
    function void update_keep_state_on_src_req(
        input int                set_id,
        input pscsOccupyStates  st,
        input pscsUmmaRsrcInstrInfo instr_info
    );

        if (!is_keep_reuse_resource()) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::update_keep_state_on_src_req rsrc_type=%0d set_id=%0d st=%p exit=return_void", this.rsrc_type, set_id, st), UVM_LOW)
                return;
            end
        end

        // A keep instruction records itself as this set's keeper even when it
        // also reuses a predecessor (a_reuse forces a_keep=1 in gen), so the
        // keep record must be written BEFORE the reuse branch returns. Skipping
        // it here leaves this keeper without a set_keep record and later reuse
        // users report a false "without a matching reuse hit".
        if (st.keep) begin
            set_keep[set_id].valid  = 1'b1;
            set_keep[set_id].pc     = st.pc;
            set_keep[set_id].wg_cnt = st.wg_cnt;
            set_keep[set_id].wg_id  = st.wg_id;
            // The keeper itself is the chain tail: a following instruction
            // may reuse this set only if it is the keeper's adjacent
            // successor.
            set_keep[set_id].chain_pc = instr_info.pc;

            print_pass($sformatf(
                "Set %0d keep record set by src req pc %0d, wg_id %0d, wg_cnt %0d, chain_pc %0d",
                set_id, st.pc, st.wg_id, st.wg_cnt, instr_info.pc
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::update_keep_state_on_src_req rsrc_type=%0d set_id=%0d st=%p exit=return_void", this.rsrc_type, set_id, st), UVM_LOW)
                return;
            end
        end

        if (st.reuse) begin
            // Reuse allocation keeps the set's existing keeper record. If the
            // keeper record is gone (should not happen for a legal reuse),
            // is_reuse_hit reporting already covers it.
            if (!set_keep.exists(set_id) || !set_keep[set_id].valid) begin
                `uvm_info("UMMA CHECKER",
                    $sformatf("[UMMA RSRC TRACE] Rsrc Type %s, Reuse alloc on set %0d without a kept record, pc %0d",
                              rsrc_type.name(), set_id, st.pc), UVM_HIGH)
            end
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::update_keep_state_on_src_req rsrc_type=%0d set_id=%0d st=%p exit=return_void", this.rsrc_type, set_id, st), UVM_LOW)
                return;
            end
        end

        if (set_keep.exists(set_id) && set_keep[set_id].valid &&
            (set_keep[set_id].pc == st.pc)) begin
            // Same keeper re-allocating its own set: nothing to change.
        end
        else begin
            // Fresh non-keep allocation overwrites this set: the previously
            // kept data is destroyed.
            if (set_keep.exists(set_id) && set_keep[set_id].valid) begin
                print_pass($sformatf(
                    "Set %0d keep record cleared by fresh src req pc %0d (old keeper pc %0d)",
                    set_id, st.pc, set_keep[set_id].pc
                ), `__FILE__, `__LINE__);
            end
            set_keep.delete(set_id);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::update_keep_state_on_src_req rsrc_type=%0d set_id=%0d st=%p exit=fallthrough", this.rsrc_type, set_id, st), UVM_LOW)
    endfunction

    // Queue membership helper: .exists() is only legal on associative arrays.
    function automatic bit reuse_user_exists(int q[$], input int pc);
        foreach (q[i]) begin
            if (q[i] == pc)
                begin
                    bit reuse_user_found;
                    reuse_user_found = 1'b1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::reuse_user_exists rsrc_type=%0d q_count=%0d pc=%0d ret=%0d", this.rsrc_type, q.size(), pc, reuse_user_found), UVM_LOW)
                    return reuse_user_found;
                end
        end
        begin
            bit reuse_user_found;
            reuse_user_found = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::reuse_user_exists rsrc_type=%0d q_count=%0d pc=%0d ret=%0d", this.rsrc_type, q.size(), pc, reuse_user_found), UVM_LOW)
            return reuse_user_found;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::reuse_user_exists rsrc_type=%0d q_count=%0d pc=%0d exit=fallthrough", this.rsrc_type, q.size(), pc), UVM_LOW)
    endfunction

    // Reuse hit for this pc on this set, OR the pc was already registered
    // as a reuse user by an earlier check (same uop's ownership check, or an
    // earlier uop). The second case must not re-judge the adjacency: that
    // first hit already advanced chain_pc to this pc's own value, so a bare
    // is_set_reuse_hit here would report a false miss.
    function bit is_reuse_hit_or_registered(
        input pscsUmmaRsrcInstrInfo instr_info,
        input int                  set_id
    );
        if ((set_id >= 0) && rsrc_states.exists(set_id) && rsrc_states[set_id].vld &&
            reuse_user_exists(rsrc_states[set_id].reuse_user_pcs, instr_info.pc)) begin
            begin
                bit reuse_hit_or_registered_result;
                reuse_hit_or_registered_result = 1'b1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_reuse_hit_or_registered rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, reuse_hit_or_registered_result), UVM_LOW)
                return reuse_hit_or_registered_result;
            end
        end

        begin
            bit reuse_hit_or_registered_result;
            reuse_hit_or_registered_result = is_set_reuse_hit(instr_info, set_id);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_reuse_hit_or_registered rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, reuse_hit_or_registered_result), UVM_LOW)
            return reuse_hit_or_registered_result;
        end
    endfunction

    // Pure per-set reuse eligibility query (no side effects).
    // The uop actually references set_id: a reuse is legal only when this
    // instruction requests reuse AND that exact set still holds a kept
    // record from a producer with a compatible wg_id/wg_cnt.
    //
    // A-set adjacency rule (user directive + RTL umma_inst_reuse_reg):
    // an A set cannot be reused across an instruction chain. Reuse is
    // judged only between two adjacent umma_instr_valid instructions of
    // the same wg stream: the kept record must have been produced by
    // this instruction's ADJACENT PREDECESSOR (keeper pc == prev_pc of
    // the reusing instruction). Meta/SFA are not subject to this rule
    // (only A carries the RTL adjacent-predecessor flop comparison).
    function bit is_set_reuse_hit(
        input pscsUmmaRsrcInstrInfo instr_info,
        input int                  set_id
    );

        if (!is_keep_reuse_resource()) begin
            begin
                bit set_reuse_hit_result;
                set_reuse_hit_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
                return set_reuse_hit_result;
            end
        end

        if (!instr_info.reuse) begin
            begin
                bit set_reuse_hit_result;
                set_reuse_hit_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
                return set_reuse_hit_result;
            end
        end

        if ((set_id < 0) || !set_keep.exists(set_id) || !set_keep[set_id].valid) begin
            begin
                bit set_reuse_hit_result;
                set_reuse_hit_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
                return set_reuse_hit_result;
            end
        end

        if ((instr_info.wg_cnt != set_keep[set_id].wg_cnt) ||
            (instr_info.wg_id  != set_keep[set_id].wg_id)) begin
            begin
                bit set_reuse_hit_result;
                set_reuse_hit_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
                return set_reuse_hit_result;
            end
        end

        // A-set adjacency: the reusing instruction may only reuse the set
        // used by its ADJACENT PREDECESSOR in the umma_instr_valid sequence.
        // chain_pc is the last user (keeper or latest legal reuse user) of
        // this set; prev_pc is the reusing instruction's adjacent
        // predecessor. prev_pc < 0 means no predecessor: no legal reuse.
        // A legal chain pc1(keep) -> pc2(reuse,keep) -> pc3(reuse,keep) is
        // preserved because each legal user advances chain_pc to itself.
        if (rsrc_type == pscvA) begin
            if ((instr_info.prev_pc < 0) ||
                (set_keep[set_id].chain_pc != instr_info.prev_pc)) begin
                print_pass($sformatf(
                    "A set %0d reuse by pc %0d is not adjacent: last user pc %0d != adjacent predecessor pc %0d (A set can only be reused against the set used by the immediately preceding instruction)",
                    set_id, instr_info.pc, set_keep[set_id].chain_pc,
                    (instr_info.prev_pc < 0) ? -1 : instr_info.prev_pc
                ), `__FILE__, `__LINE__);
                begin
                    bit set_reuse_hit_result;
                    set_reuse_hit_result = 1'b0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
                    return set_reuse_hit_result;
                end
            end
        end

        begin
            bit set_reuse_hit_result;
            set_reuse_hit_result = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d ret=%0d", this.rsrc_type, instr_info, set_id, set_reuse_hit_result), UVM_LOW)
            return set_reuse_hit_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::is_set_reuse_hit rsrc_type=%0d instr_info=%p set_id=%0d exit=fallthrough", this.rsrc_type, instr_info, set_id), UVM_LOW)
    endfunction

    // Register a reusing instruction as a user of the kept set it references.
    // Ownership stays with the producer: releasing the reuser must never free
    // the producer's set. Only call after is_set_reuse_hit() returned 1.
    function void register_reuse_user(
        input pscsUmmaRsrcInstrInfo instr_info,
        input int                  set_id
    );

        if (!is_keep_reuse_resource()) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::register_reuse_user rsrc_type=%0d instr_info=%p set_id=%0d exit=return_void", this.rsrc_type, instr_info, set_id), UVM_LOW)
                return;
            end
        end

        if ((set_id < 0) || !set_keep.exists(set_id) || !set_keep[set_id].valid) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::register_reuse_user rsrc_type=%0d instr_info=%p set_id=%0d exit=return_void", this.rsrc_type, instr_info, set_id), UVM_LOW)
                return;
            end
        end

        // A-set reuse chain advance: a legal reuse user becomes the set's
        // chain tail, so the NEXT instruction may reuse this set only if it
        // is this user's adjacent successor (adjacency rule, see
        // is_set_reuse_hit). Meta/SFA keep records are untouched.
        if (rsrc_type == pscvA) begin
            set_keep[set_id].chain_pc = instr_info.pc;
            `uvm_info(get_type_name(), $sformatf("Set Id %d, Chain Pc update %d", set_id, instr_info.pc), UVM_LOW)
        end

        if (!rsrc_states.exists(set_id) || !rsrc_states[set_id].vld) begin
            // The keeper's own allocation record was already released. The
            // kept data is still valid for reuse: reactivate the set record
            // with the ORIGINAL producer as owner, and register the reusing
            // pc as a user only. Ownership is never transferred to the
            // reuser, so releasing the reuser never frees the producer's set.
            rsrc_states[set_id].reuse_user_pcs.delete();
            rsrc_states[set_id].keep      = 1'b0;
            rsrc_states[set_id].reuse     = 1'b0;
            rsrc_states[set_id].ref_cnt   = 0;
            rsrc_states[set_id].alloc_qppu_mask  = 4'b0000;
            rsrc_states[set_id].seen_qppu_mask   = 4'b0000;
            rsrc_states[set_id].expect_qppu_mask = 4'b0000;
            rsrc_states[set_id].sfb_required_n_mask = '0;
            rsrc_states[set_id].sfb_column_mb_address = '0;
            // The producer already completed (that is why the record was
            // freed): mark the owner done so the set is released once the
            // last reuse user completes.
            rsrc_states[set_id].owner_done = 1'b1;
            rsrc_states[set_id].b_buf_sel  = 0;
            rsrc_states[set_id].d_mode     = 0;
            rsrc_states[set_id].vld        = 1'b1;
            rsrc_states[set_id].pc         = set_keep[set_id].pc;
            rsrc_states[set_id].wg_cnt     = instr_info.wg_cnt;
            rsrc_states[set_id].wg_id      = instr_info.wg_id;
            rsrc_states[set_id].reuse_user_pcs.push_back(instr_info.pc);

            print_pass($sformatf(
                "Reactivated released kept set %0d for reuse by pc %0d (keeper pc %0d)",
                set_id, instr_info.pc, set_keep[set_id].pc), `__FILE__, `__LINE__);
        end
        else begin
            if (rsrc_states[set_id].pc != set_keep[set_id].pc) begin
                print_error($sformatf(
                    "Kept set %0d owner pc %0d differs from keep record pc %0d",
                    set_id, rsrc_states[set_id].pc, set_keep[set_id].pc), `__FILE__, `__LINE__);
            end
        end

        if (rsrc_states.exists(set_id) && rsrc_states[set_id].vld &&
            !reuse_user_exists(rsrc_states[set_id].reuse_user_pcs, instr_info.pc)) begin
            rsrc_states[set_id].reuse_user_pcs.push_back(instr_info.pc);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::register_reuse_user rsrc_type=%0d instr_info=%p set_id=%0d exit=fallthrough", this.rsrc_type, instr_info, set_id), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Generic set resource: A / SFA / Meta
    // ------------------------------------------------------------

    function void set_rsrc_alloc_check(
        input int                    set_id,
        input pscsUmmaRsrcInstrInfo  instr_info
    );

        // A set is really "in use" only while its owner instruction is still
        // active. Once the owner pc is done, the RTL may legally re-issue a
        // fresh read into this set (keep makes the slot only stay valid for a
        // potential reuse, but does not keep it occupied). vld alone is
        // therefore not the occupancy criterion: a done owner (owner_done)
        // means this new request is a legal re-allocation even when vld is
        // still high.
        if (rsrc_states.exists(set_id) && rsrc_states[set_id].vld &&
            !rsrc_states[set_id].owner_done) begin
            print_error($sformatf(
                "Set Id %0d is already in use by umma pc %0d (not done), new pc %0d",
                set_id,
                rsrc_states[set_id].pc,
                instr_info.pc
            ), `__FILE__, `__LINE__);
        end
        else begin
            // Owner done (or slot free): legal overwrite re-allocation. The
            // fresh make_state() clears owner_done, reuse users and rebuilds
            // the keep record, releasing any stale reuse dependency.
            rsrc_states[set_id] = make_state(instr_info);

            update_keep_state_on_src_req(set_id, rsrc_states[set_id], instr_info);

            print_pass($sformatf(
                "Set Id %0d is allocated by umma pc %0d through instruction info",
                set_id,
                instr_info.pc
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::set_rsrc_alloc_check rsrc_type=%0d set_id=%0d instr_info=%p exit=fallthrough", this.rsrc_type, set_id, instr_info), UVM_LOW)
    endfunction

    // Check that an A/SFA/Meta set referenced by a uop belongs to the current
    // instruction. A valid keep/reuse hit may legally reference the kept set
    // owned by an older instruction.
    function bit check_set_owner_for_uop(
        input int                    set_id,
        input pscsUmmaRsrcInstrInfo  instr_info,
        input bit                    first_uop_of_pc = 1'b1
    );

        // RTL-driven verdict: instr_info.rtl_a_reuse_hit (sampled
        // umma_instr_a_reuse_hit on the accept cycle) decides hit/miss. A
        // hit passes here and registers the reuser; a miss falls through to
        // the normal "must own the set" path, i.e. it must wait for its own
        // fresh allocation before issuing uops.
        // is_set_reuse_hit is no longer consulted for the decision.
        if (instr_info.rtl_a_reuse_hit && is_keep_reuse_resource() &&
            (set_id >= 0)) begin
            register_reuse_user(instr_info, set_id);
            begin
                bit set_owner_for_uop_check_passed;
                set_owner_for_uop_check_passed = 1'b1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_set_owner_for_uop rsrc_type=%0d set_id=%0d instr_info=%p ret=%0d (rtl_a_reuse_hit)", this.rsrc_type, set_id, instr_info, set_owner_for_uop_check_passed), UVM_LOW)
                return set_owner_for_uop_check_passed;
            end
        end

        if (rsrc_states.exists(set_id) &&
            rsrc_states[set_id].vld &&
            (rsrc_states[set_id].pc == instr_info.pc)) begin
            begin
                bit set_owner_for_uop_check_passed;
                set_owner_for_uop_check_passed = 1'b1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_set_owner_for_uop rsrc_type=%0d set_id=%0d instr_info=%p ret=%0d", this.rsrc_type, set_id, instr_info, set_owner_for_uop_check_passed), UVM_LOW)
                return set_owner_for_uop_check_passed;
            end
        end

        // A later uop of an instruction already registered as a reuse user
        // of this kept set: the hit verdict was passed at its first uop.
        // Re-judging here would fail the adjacency check because that first
        // uop already advanced chain_pc to this instruction's own pc.
        // UOP issue on a QPPU may be out of umma_instr_valid order, so the
        // first-uop decision is per-PC (uop_issued), not per-QPPU-instance
        // arrival order.
        if (!first_uop_of_pc) begin
            if (rsrc_states.exists(set_id) && rsrc_states[set_id].vld &&
                reuse_user_exists(rsrc_states[set_id].reuse_user_pcs, instr_info.pc)) begin
                begin
                    bit set_owner_for_uop_check_passed;
                    set_owner_for_uop_check_passed = 1'b1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_set_owner_for_uop rsrc_type=%0d set_id=%0d instr_info=%p ret=%0d", this.rsrc_type, set_id, instr_info, set_owner_for_uop_check_passed), UVM_LOW)
                    return set_owner_for_uop_check_passed;
                end
            end

            // Not registered (yet): the first uop of this pc has not been
            // observed on ANY QPPU instance (out-of-order issue). The RTL
            // verdict (rtl_a_reuse_hit, sampled at accept) already decided
            // this is a miss, so a later uop cannot become a reuse user.
        end

        if (!rsrc_states.exists(set_id) || !rsrc_states[set_id].vld) begin
            print_error($sformatf(
                "UOP pc %0d references set %0d, but the set is not allocated",
                instr_info.pc, set_id), `__FILE__, `__LINE__);
        end
        else begin
            print_error($sformatf(
                "UOP pc %0d references set %0d owned by pc %0d without a matching reuse hit",
                instr_info.pc, set_id, rsrc_states[set_id].pc), `__FILE__, `__LINE__);
        end

        begin
            bit set_owner_for_uop_check_passed;
            set_owner_for_uop_check_passed = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_set_owner_for_uop rsrc_type=%0d set_id=%0d instr_info=%p ret=%0d", this.rsrc_type, set_id, instr_info, set_owner_for_uop_check_passed), UVM_LOW)
            return set_owner_for_uop_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::check_set_owner_for_uop rsrc_type=%0d set_id=%0d instr_info=%p exit=fallthrough", this.rsrc_type, set_id, instr_info), UVM_LOW)
    endfunction

    function automatic int get_sfb_segment_id(
        input int qppu_id,
        input int d_mode
    );
        case (d_mode)
            pscvDmode4x1: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = 0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::get_sfb_segment_id rsrc_type=%0d qppu_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, d_mode, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            pscvDmode2x2: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = qppu_id / 2;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::get_sfb_segment_id rsrc_type=%0d qppu_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, d_mode, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            pscvDmode1x4: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = qppu_id;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::get_sfb_segment_id rsrc_type=%0d qppu_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, d_mode, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            default: begin
                print_error($sformatf(
                    "Unknown d_mode %0d for SFB segment, qppu%0d",
                    d_mode, qppu_id), `__FILE__, `__LINE__);
                begin
                    int sfb_segment_id_result;
                    sfb_segment_id_result = -1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::get_sfb_segment_id rsrc_type=%0d qppu_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, d_mode, sfb_segment_id_result), UVM_LOW)
                    return sfb_segment_id_result;
                end
            end
        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::get_sfb_segment_id rsrc_type=%0d qppu_id=%0d d_mode=%0d exit=fallthrough", this.rsrc_type, qppu_id, d_mode), UVM_LOW)
    endfunction

    function automatic int make_sfb_key(
        input int qppu_id,
        input int set_id,
        input int d_mode
    );
        int segment_id;

        // Reject invalid IDs before any masking, shifting or state lookup.
        if ((qppu_id < 0) || (qppu_id >= 4) ||
            (set_id < 0) || (set_id > 3)) begin
            print_error($sformatf(
                "Illegal SFB coordinate qppu%0d set_id %0d; expected qppu 0~3, set 0~3 (bit1: remote/local)",
                qppu_id, set_id), `__FILE__, `__LINE__);
            begin
                int sfb_key_result;
                sfb_key_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::make_sfb_key rsrc_type=%0d qppu_id=%0d set_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, d_mode, sfb_key_result), UVM_LOW)
                return sfb_key_result;
            end
        end
        segment_id = get_sfb_segment_id(qppu_id, d_mode);
        if (segment_id < 0)
            begin
                int sfb_key_result;
                sfb_key_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::make_sfb_key rsrc_type=%0d qppu_id=%0d set_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, d_mode, sfb_key_result), UVM_LOW)
                return sfb_key_result;
            end

        // The high bit is the bank; do not drop it or add a segment namespace.
        begin
            int sfb_key_result;
            sfb_key_result = set_id;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::make_sfb_key rsrc_type=%0d qppu_id=%0d set_id=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, d_mode, sfb_key_result), UVM_LOW)
            return sfb_key_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::make_sfb_key rsrc_type=%0d qppu_id=%0d set_id=%0d d_mode=%0d exit=fallthrough", this.rsrc_type, qppu_id, set_id, d_mode), UVM_LOW)
    endfunction

    // UNUSED: never called. The e0 uop-issue observation trails the e3
    // early-done release path by three stages, so a uop that completes the
    // column's last required lane (or any uop after a next-instruction
    // re-allocation of the same physical set) would always observe a freed
    // or re-owned slot here. Column legality lives on the early path in
    // sfb_release_by_release_done; packet-level set/n correctness lives in
    // make_uop_golden's compare at issue time.
    // qppu_id identifies the consumer interface, NOT the local/remote bank.
    // Ownership is checked against the exact physical 2-bit set ID.
    function bit check_sfb_owner_for_uop(
        input int qppu_id,
        input int set_id,
        input int pc,
        input int d_mode
    );
        int sfb_key;
        bit [3:0] qppu_mask;

        sfb_key   = make_sfb_key(qppu_id, set_id, d_mode);
        if (sfb_key < 0)
            begin
                bit sfb_owner_for_uop_check_passed;
                sfb_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
                return sfb_owner_for_uop_check_passed;
            end
        qppu_mask = 4'b0001 << qppu_id;

        if ((sfb_key < 0) ||
            !rsrc_states.exists(sfb_key) ||
            !rsrc_states[sfb_key].vld) begin
            print_error($sformatf(
                "UOP pc %0d qppu%0d references unallocated SFB set %0d, d_mode %0d",
                pc, qppu_id, set_id, d_mode), `__FILE__, `__LINE__);
            begin
                bit sfb_owner_for_uop_check_passed;
                sfb_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
                return sfb_owner_for_uop_check_passed;
            end
        end

        if (rsrc_states[sfb_key].pc != pc) begin
            print_error($sformatf(
                "UOP pc %0d qppu%0d references SFB set %0d owned by pc %0d",
                pc, qppu_id, set_id, rsrc_states[sfb_key].pc), `__FILE__, `__LINE__);
            begin
                bit sfb_owner_for_uop_check_passed;
                sfb_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
                return sfb_owner_for_uop_check_passed;
            end
        end

        if ((rsrc_states[sfb_key].d_mode != d_mode) ||
            !rsrc_states[sfb_key].expect_qppu_mask[qppu_id] ||
            (rsrc_states[sfb_key].sfb_required_n_mask[qppu_id] == 4'b0000)) begin
            print_error($sformatf(
                "UOP pc %0d qppu%0d is not a consumer of SFB set %0d bank %0d, stored mode %0d consumer mask %b",
                pc, qppu_id, set_id, set_id >> 1,
                rsrc_states[sfb_key].d_mode,
                rsrc_states[sfb_key].expect_qppu_mask), `__FILE__, `__LINE__);
            begin
                bit sfb_owner_for_uop_check_passed;
                sfb_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
                return sfb_owner_for_uop_check_passed;
            end
        end

        if ((rsrc_states[sfb_key].alloc_qppu_mask & qppu_mask) == 0) begin
            print_error($sformatf(
                "UOP pc %0d references SFB set %0d before allocation on qppu%0d interface, alloc_mask %b",
                pc, set_id, qppu_id, rsrc_states[sfb_key].alloc_qppu_mask), `__FILE__, `__LINE__);
            begin
                bit sfb_owner_for_uop_check_passed;
                sfb_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
                return sfb_owner_for_uop_check_passed;
            end
        end

        begin
            bit sfb_owner_for_uop_check_passed;
            sfb_owner_for_uop_check_passed = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d ret=%0d", this.rsrc_type, qppu_id, set_id, pc, d_mode, sfb_owner_for_uop_check_passed), UVM_LOW)
            return sfb_owner_for_uop_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::check_sfb_owner_for_uop rsrc_type=%0d qppu_id=%0d set_id=%0d pc=%0d d_mode=%0d exit=fallthrough", this.rsrc_type, qppu_id, set_id, pc, d_mode), UVM_LOW)
    endfunction

    // B ownership adapter. The main checker can call this after it decodes the
    // physical 14-bit lane key used by the current uop. reuse_hit permits a
    // lane whose original owner is an older producer.
    function bit check_b_lane_owner_for_uop(
        input bit [13:0] lane_key,
        input int pc,
        input bit reuse_hit
    );
        if (!b_rsrc_states.exists(lane_key) ||
            !b_rsrc_states[lane_key].vld ||
            (b_rsrc_states[lane_key].ref_cnt <= 0)) begin
            print_error($sformatf(
                "UOP pc %0d references B lane 0x%0h, but the lane is not allocated",
                pc, lane_key), `__FILE__, `__LINE__);
            begin
                bit b_lane_owner_for_uop_check_passed;
                b_lane_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_b_lane_owner_for_uop rsrc_type=%0d lane_key=0x%0h pc=%0d reuse_hit=%0d ret=%0d", this.rsrc_type, lane_key, pc, reuse_hit, b_lane_owner_for_uop_check_passed), UVM_LOW)
                return b_lane_owner_for_uop_check_passed;
            end
        end

        if ((b_rsrc_states[lane_key].pc != pc) && !reuse_hit) begin
            print_error($sformatf(
                "UOP pc %0d references B lane 0x%0h owned by pc %0d without reuse",
                pc, lane_key, b_rsrc_states[lane_key].pc), `__FILE__, `__LINE__);
            begin
                bit b_lane_owner_for_uop_check_passed;
                b_lane_owner_for_uop_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_b_lane_owner_for_uop rsrc_type=%0d lane_key=0x%0h pc=%0d reuse_hit=%0d ret=%0d", this.rsrc_type, lane_key, pc, reuse_hit, b_lane_owner_for_uop_check_passed), UVM_LOW)
                return b_lane_owner_for_uop_check_passed;
            end
        end

        begin
            bit b_lane_owner_for_uop_check_passed;
            b_lane_owner_for_uop_check_passed = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::check_b_lane_owner_for_uop rsrc_type=%0d lane_key=0x%0h pc=%0d reuse_hit=%0d ret=%0d", this.rsrc_type, lane_key, pc, reuse_hit, b_lane_owner_for_uop_check_passed), UVM_LOW)
            return b_lane_owner_for_uop_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::check_b_lane_owner_for_uop rsrc_type=%0d lane_key=0x%0h pc=%0d reuse_hit=%0d exit=fallthrough", this.rsrc_type, lane_key, pc, reuse_hit), UVM_LOW)
    endfunction

    // UNUSED: never called. Superseded by release_all_by_pc() from
    // pscUmmaChecker::release_umma_resources(), which handles keep/reuse
    // users correctly. Kept for reference only.
    function void set_rsrc_release_check(
        input int set_id,
        input int pc
    );

        if (!rsrc_states.exists(set_id) || !rsrc_states[set_id].vld) begin
            print_error($sformatf(
                "Try to release Set Id %0d by pc %0d, but this set is not valid",
                set_id,
                pc
            ), `__FILE__, `__LINE__);
        end
        else if (rsrc_states[set_id].pc != pc) begin
            print_error($sformatf(
                "Try to release Set Id %0d by pc %0d, but owner pc is %0d",
                set_id,
                pc,
                rsrc_states[set_id].pc
            ), `__FILE__, `__LINE__);
        end
        else if (rsrc_states[set_id].reuse_user_pcs.size() > 0) begin
            // Owner release while reuse users still reference the kept data:
            // mark the owner done; the set stays live for the reuse users.
            rsrc_states[set_id].owner_done = 1'b1;
            print_pass($sformatf(
                "Set Id %0d owner pc %0d done but kept for reuse by %0d later pcs",
                set_id,
                pc,
                rsrc_states[set_id].reuse_user_pcs.size()
            ), `__FILE__, `__LINE__);
        end
        else begin
            rsrc_states[set_id].vld       = 1'b0;
            rsrc_states[set_id].owner_done = 1'b0;

            print_pass($sformatf(
                "Set Id %0d is released by pc %0d",
                set_id,
                pc
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::set_rsrc_release_check rsrc_type=%0d set_id=%0d pc=%0d exit=fallthrough", this.rsrc_type, set_id, pc), UVM_LOW)
    endfunction

    // UNUSED: never called. No terminate path exists in the checker (all
    // releases go through release_all_by_pc / sfb_uop_release_check /
    // b_lane_release_check). Kept for reference only.
    function void set_rsrc_umma_terminate(input int pc);

        foreach (rsrc_states[set_id]) begin
            if (rsrc_states[set_id].pc == pc) begin

                if (rsrc_states[set_id].vld == 0) begin
                    print_error($sformatf(
                        "pc %0d has been terminated before, can not terminate twice",
                        pc
                    ), `__FILE__, `__LINE__);
                end
                else begin
                    rsrc_states[set_id].vld = 1'b0;

                    print_pass($sformatf(
                        "pc %0d has been terminated successfully",
                        pc
                    ), `__FILE__, `__LINE__);
                end

            end
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::set_rsrc_umma_terminate rsrc_type=%0d pc=%0d exit=fallthrough", this.rsrc_type, pc), UVM_LOW)
    endfunction

    function void release_all_by_pc(input int pc);

        foreach (rsrc_states[set_id]) begin
            if (rsrc_states[set_id].vld) begin
                if (rsrc_states[set_id].pc == pc) begin
                    if (rsrc_type == pscvSfb) begin
                        for (int q = 0; q < 4; q++) begin
                            if ((rsrc_states[set_id].sfb_uop_collected[q] &
                                 rsrc_states[set_id].sfb_required_n_mask[q]) !=
                                rsrc_states[set_id].sfb_required_n_mask[q])
                                print_error($sformatf(
                                    "SFB instruction done with unconsumed required positions: pc %0d set %0d qppu%0d collected %b required %b",
                                    pc, set_id, q, rsrc_states[set_id].sfb_uop_collected[q],
                                    rsrc_states[set_id].sfb_required_n_mask[q]), `__FILE__, `__LINE__);
                        end
                    end
                    // Own allocation of this pc: free it only when no reuse
                    // user is still referencing the kept data. The pc field
                    // keeps the original producer identity for later reuse
                    // checks; owner_done marks the producer completion.
                    if (rsrc_states[set_id].reuse_user_pcs.size() == 0) begin
                        rsrc_states[set_id].vld              = 1'b0;
                        rsrc_states[set_id].alloc_qppu_mask  = 4'b0000;
                        rsrc_states[set_id].seen_qppu_mask   = 4'b0000;
                        rsrc_states[set_id].expect_qppu_mask = 4'b0000;
                        rsrc_states[set_id].sfb_required_n_mask = '0;
                        rsrc_states[set_id].sfb_column_mb_address = '0;
                        rsrc_states[set_id].owner_done       = 1'b0;

                        print_pass($sformatf(
                            "Resource set/column %0d is released when umma pc %0d is done",
                            set_id,
                            pc
                        ), `__FILE__, `__LINE__);
                    end
                    else begin
                        // Kept data is still reused by later pcs: only mark
                        // the owner done; the set stays live until the last
                        // reuse user completes.
                        rsrc_states[set_id].owner_done = 1'b1;
                        print_pass($sformatf(
                            "Resource set/column %0d owner pc %0d done but kept for reuse by %0d later pcs",
                            set_id,
                            pc,
                            rsrc_states[set_id].reuse_user_pcs.size()
                        ), `__FILE__, `__LINE__);
                    end
                end
                else if (reuse_user_exists(rsrc_states[set_id].reuse_user_pcs, pc)) begin
                    // This pc only REUSED the set: it never allocated it.
                    // Remove it from the reuse users; free the set only when
                    // the owner and all reuse users are done.
                    foreach (rsrc_states[set_id].reuse_user_pcs[i]) begin
                        if (rsrc_states[set_id].reuse_user_pcs[i] == pc) begin
                            rsrc_states[set_id].reuse_user_pcs.delete(i);
                            break;
                        end
                    end
                    print_pass($sformatf(
                        "Reuse user pc %0d done on set/column %0d, %0d reuse users left",
                        pc, set_id, rsrc_states[set_id].reuse_user_pcs.size()
                    ), `__FILE__, `__LINE__);
                    if ((rsrc_states[set_id].reuse_user_pcs.size() == 0) &&
                        rsrc_states[set_id].owner_done) begin
                        rsrc_states[set_id].vld        = 1'b0;
                        rsrc_states[set_id].owner_done = 1'b0;
                        rsrc_states[set_id].alloc_qppu_mask  = 4'b0000;
                        rsrc_states[set_id].seen_qppu_mask   = 4'b0000;
                        rsrc_states[set_id].expect_qppu_mask = 4'b0000;
                        rsrc_states[set_id].sfb_required_n_mask = '0;
                        rsrc_states[set_id].sfb_column_mb_address = '0;
                        print_pass($sformatf(
                            "Resource set/column %0d fully released after last reuse user pc %0d done",
                            set_id, pc
                        ), `__FILE__, `__LINE__);
                    end
                end
            end
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::release_all_by_pc rsrc_type=%0d pc=%0d exit=fallthrough", this.rsrc_type, pc), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // SFB resource: four physical sets. Local = 0/1; remote = 2/3.
    // set_id[1] selects the bank; set_id[0] selects one of its two slots.
    // A local and a remote UOP cannot share the same physical set.
    // Allocation is controlled only by availability of the selected slot.
    // It is not serialized with UOP issue or UOP done: one UMMA may allocate
    // multiple future SFB columns before any preceding uop/group completes.
    // Done only frees the consumed slot so the ring may wrap and reuse it.
    // ------------------------------------------------------------

    function void sfb_column_alloc_check(
        input int                    qppu_id,
        input int                    set_id,
        input pscsUmmaRsrcInstrInfo  instr_info,
        input bit [3:0][3:0]         required_n_mask = '0,
        input bit [31:0]             column_mb_address = '0
    );

        int segment_id;
        int sfb_key;
        bit [3:0] qppu_mask;

        sfb_key = make_sfb_key(qppu_id, set_id, instr_info.d_mode);
        if (sfb_key < 0)
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_column_alloc_check rsrc_type=%0d qppu_id=%0d set_id=%0d instr_info=%p required_n_mask=0x%0h column_mb_address=0x%0h exit=return_void", this.rsrc_type, qppu_id, set_id, instr_info, required_n_mask, column_mb_address), UVM_LOW)
                return;
            end
        qppu_mask  = 4'b0001 << qppu_id;
        segment_id = get_sfb_segment_id(qppu_id, instr_info.d_mode);

        if (instr_info.bs == 0) begin
            print_error($sformatf(
                "SFB request is observed but bs == 0, pc %0d qppu%0d set_id %0d",
                instr_info.pc, qppu_id, set_id), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_column_alloc_check rsrc_type=%0d qppu_id=%0d set_id=%0d instr_info=%p required_n_mask=0x%0h column_mb_address=0x%0h exit=return_void", this.rsrc_type, qppu_id, set_id, instr_info, required_n_mask, column_mb_address), UVM_LOW)
                return;
            end
        end
        // A broadcast recipient may have no local consumer, but the whole
        // physical column must have at least one consuming UOP.
        if (required_n_mask == '0) begin
            print_error($sformatf(
                "SFB request has no UOP consumer: pc %0d qppu%0d set %0d bank %0d mb_addr 0x%0h wg_cnt %0d d_mode %0d required_n_mask %h",
                instr_info.pc, qppu_id, set_id, set_id >> 1,
                column_mb_address, instr_info.wg_cnt, instr_info.d_mode,
                required_n_mask), `__FILE__, `__LINE__);
            return;
        end

        if (!rsrc_states.exists(sfb_key) || !rsrc_states[sfb_key].vld) begin
            rsrc_states[sfb_key] = make_state(instr_info);
            rsrc_states[sfb_key].sfb_required_n_mask = required_n_mask;
            rsrc_states[sfb_key].sfb_column_mb_address = column_mb_address;
            rsrc_states[sfb_key].alloc_qppu_mask  = qppu_mask;
            rsrc_states[sfb_key].seen_qppu_mask   = 4'b0000;
            rsrc_states[sfb_key].expect_qppu_mask =
                get_sfb_expect_qppu_mask(required_n_mask);

            print_pass($sformatf(
                "SFB segment %0d set %0d allocated by pc %0d from qppu%0d interface",
                segment_id, set_id, instr_info.pc, qppu_id), `__FILE__, `__LINE__);
        end
        else if (rsrc_states[sfb_key].pc != instr_info.pc) begin
            print_error($sformatf(
                "SFB segment %0d set %0d is used by pc %0d, new pc %0d qppu%0d",
                segment_id, set_id, rsrc_states[sfb_key].pc,
                instr_info.pc, qppu_id), `__FILE__, `__LINE__);
        end
        else begin
            // Every QPPU sees the same broadcast set/column. Request qid
            // must not be used to select the expected consumer segment.
            if ((rsrc_states[sfb_key].wg_cnt != instr_info.wg_cnt) ||
                (rsrc_states[sfb_key].d_mode != instr_info.d_mode) ||
                (rsrc_states[sfb_key].expect_qppu_mask !=
                 get_sfb_expect_qppu_mask(required_n_mask))) begin
                print_error($sformatf(
                    "SFB physical set %0d bank %0d allocation consumer/mode conflict: pc %0d qppu%0d stored mode %0d mask %b, new mode %0d mask %b",
                    set_id, set_id >> 1, instr_info.pc, qppu_id,
                    rsrc_states[sfb_key].d_mode,
                    rsrc_states[sfb_key].expect_qppu_mask,
                    instr_info.d_mode,
                    get_sfb_expect_qppu_mask(required_n_mask)), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_column_alloc_check rsrc_type=%0d qppu_id=%0d set_id=%0d instr_info=%p required_n_mask=0x%0h column_mb_address=0x%0h exit=return_void", this.rsrc_type, qppu_id, set_id, instr_info, required_n_mask, column_mb_address), UVM_LOW)
                    return;
                end
            end
            // Other interfaces must refer to the SAME live physical column,
            // regardless of whether they are actual consumers of this bank.
            if ((rsrc_states[sfb_key].sfb_required_n_mask != required_n_mask) ||
                (rsrc_states[sfb_key].sfb_column_mb_address != column_mb_address)) begin
                print_error($sformatf(
                    "SFB broadcast column conflict: pc %0d qppu%0d set %0d stored addr 0x%0h mask %b, new addr 0x%0h mask %b",
                    instr_info.pc, qppu_id, set_id,
                    rsrc_states[sfb_key].sfb_column_mb_address,
                    rsrc_states[sfb_key].sfb_required_n_mask,
                    column_mb_address, required_n_mask), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_column_alloc_check rsrc_type=%0d qppu_id=%0d set_id=%0d instr_info=%p required_n_mask=0x%0h column_mb_address=0x%0h exit=return_void", this.rsrc_type, qppu_id, set_id, instr_info, required_n_mask, column_mb_address), UVM_LOW)
                    return;
                end
            end
            if (rsrc_states[sfb_key].alloc_qppu_mask[qppu_id]) begin
                print_error($sformatf(
                    "Duplicate SFB allocation request: segment %0d set %0d pc %0d qppu%0d",
                    segment_id, set_id, instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            end
            else begin
                rsrc_states[sfb_key].alloc_qppu_mask[qppu_id] = 1'b1;

                print_pass($sformatf(
                    "SFB segment %0d set %0d sees qppu%0d request, pc %0d, alloc_mask %b",
                    segment_id, set_id, qppu_id, instr_info.pc,
                    rsrc_states[sfb_key].alloc_qppu_mask), `__FILE__, `__LINE__);
            end
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::sfb_column_alloc_check rsrc_type=%0d qppu_id=%0d set_id=%0d instr_info=%p required_n_mask=0x%0h column_mb_address=0x%0h exit=fallthrough", this.rsrc_type, qppu_id, set_id, instr_info, required_n_mask, column_mb_address), UVM_LOW)
    endfunction

    function automatic bit [3:0] get_sfb_expect_qppu_mask(
        input bit [3:0][3:0] required_n_mask
    );
        bit [3:0] mask;
        mask = 4'b0000;
        for (int q = 0; q < 4; q++)
            mask[q] = (required_n_mask[q] != 4'b0000);
        begin
            bit [3:0] sfb_expected_qppu_mask_result;
            sfb_expected_qppu_mask_result = mask;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::get_sfb_expect_qppu_mask rsrc_type=%0d required_n_mask=0x%0h ret=0x%0h", this.rsrc_type, required_n_mask, sfb_expected_qppu_mask_result), UVM_LOW)
            return sfb_expected_qppu_mask_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::get_sfb_expect_qppu_mask rsrc_type=%0d required_n_mask=0x%0h exit=fallthrough", this.rsrc_type, required_n_mask), UVM_LOW)
    endfunction

    function void sfb_uop_release_check(
        input int                    qppu_id,
        input pscsUmmaRsrcInstrInfo  instr_info,
        input int                    sfb_set_id,
        input bit [1:0]              sfb_n,
        input int                    uop_done_cnt = -1,
        input int                    lanes_this_column = -1
    );

        int set_id;
        int segment_id;
        int sfb_key;
        bit [3:0] qppu_mask;
        bit [3:0] expect_qppu_mask;
        bit all_consumed;
        bit [3:0] lane_mask;
        bit [3:0] expect_lane_mask;

        // Uop done is strictly in-order per QPPU. sfb_n identifies a position
        // in the selected bank/address column. The allocation-time matrix,
        // not a global ordinal or done count, defines all required positions.
        if (instr_info.bs == 0)
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end

        set_id      = sfb_set_id;
        sfb_key     = make_sfb_key(qppu_id, set_id, instr_info.d_mode);
        if (sfb_key < 0)
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        segment_id  = get_sfb_segment_id(qppu_id, instr_info.d_mode);
        qppu_mask   = 4'b0001 << qppu_id;
        if (!rsrc_states.exists(sfb_key) || !rsrc_states[sfb_key].vld) begin
            print_error($sformatf(
                "SFB segment %0d set %0d release by pc %0d qppu%0d, but slot is not valid",
                segment_id, set_id, instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        expect_qppu_mask = rsrc_states[sfb_key].expect_qppu_mask;
        if (!expect_qppu_mask[qppu_id] ||
            (rsrc_states[sfb_key].sfb_required_n_mask[qppu_id] == 4'b0000)) begin
            print_error($sformatf(
                "SFB UOP done from non-consumer: pc %0d qppu%0d set %0d consumers %b",
                instr_info.pc, qppu_id, set_id, expect_qppu_mask), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        if (rsrc_states[sfb_key].pc != instr_info.pc) begin
            print_error($sformatf(
                "SFB segment %0d set %0d release pc mismatch, owner %0d, release %0d qppu%0d",
                segment_id, set_id, rsrc_states[sfb_key].pc,
                instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        if ((rsrc_states[sfb_key].wg_cnt != instr_info.wg_cnt) ||
            (rsrc_states[sfb_key].d_mode != instr_info.d_mode) ||
            (get_sfb_expect_qppu_mask(rsrc_states[sfb_key].sfb_required_n_mask) !=
             expect_qppu_mask)) begin
            print_error($sformatf(
                "SFB segment %0d set %0d expect QPPU mask mismatch, stored %b, new %b",
                segment_id, set_id,
                rsrc_states[sfb_key].expect_qppu_mask, expect_qppu_mask), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        if ((rsrc_states[sfb_key].alloc_qppu_mask & qppu_mask) == 0) begin
            print_error($sformatf(
                "SFB set %0d bank %0d release before allocation on qppu%0d, pc %0d alloc_mask %b",
                set_id, set_id >> 1, qppu_id, instr_info.pc,
                rsrc_states[sfb_key].alloc_qppu_mask), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        if (uop_done_cnt < 1) begin
            print_error($sformatf(
                "SFB segment %0d set %0d release with illegal uop_done_cnt %0d, pc %0d qppu%0d",
                segment_id, set_id, uop_done_cnt, instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end

        // Every mode uses the allocation-time consumer matrix. Different
        // QPPUs may need different sfb_n positions in the SAME broadcast column.
        // Neither request qid nor done count is a consumer-geometry oracle.
        expect_lane_mask = rsrc_states[sfb_key].sfb_required_n_mask[qppu_id];

        lane_mask = 4'b0001 << sfb_n;
        if ((lane_mask & expect_lane_mask) == 4'b0000) begin
            print_error($sformatf(
                "SFB segment %0d set %0d qppu%0d uop done with sfb_n %0d outside ordinal mask %b",
                segment_id, set_id, qppu_id, sfb_n, expect_lane_mask), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end
        if (rsrc_states[sfb_key].sfb_uop_collected[qppu_id] & lane_mask) begin
            print_error($sformatf(
                "SFB segment %0d set %0d over-consumed by qppu%0d: lane %0d (uop_done_cnt %0d, sfb_n %0d) already collected",
                segment_id, set_id, qppu_id, sfb_n, uop_done_cnt, sfb_n), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=return_void", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
                return;
            end
        end
        rsrc_states[sfb_key].sfb_uop_collected[qppu_id] |= lane_mask;

        all_consumed = 1'b1;
        for (int q = 0; q < 4; q++) begin
            if (expect_qppu_mask[q]) begin
                if ((rsrc_states[sfb_key].sfb_uop_collected[q] &
                     rsrc_states[sfb_key].sfb_required_n_mask[q]) !=
                    rsrc_states[sfb_key].sfb_required_n_mask[q]) begin
                    all_consumed = 1'b0;
                end
            end
        end

        print_pass($sformatf(
            "SFB segment %0d set %0d uop done qppu%0d uop_done_cnt %0d (lane %0d), collected %b expect %b, all_consumed %0d",
            segment_id, set_id, qppu_id, uop_done_cnt, sfb_n,
            rsrc_states[sfb_key].sfb_uop_collected[qppu_id],
            expect_lane_mask, all_consumed), `__FILE__, `__LINE__);

        if (all_consumed) begin

            rsrc_states[sfb_key].vld              = 1'b0;
            rsrc_states[sfb_key].alloc_qppu_mask  = 4'b0000;
            rsrc_states[sfb_key].seen_qppu_mask   = 4'b0000;
            rsrc_states[sfb_key].expect_qppu_mask = 4'b0000;
            rsrc_states[sfb_key].sfb_required_n_mask = '0;
            rsrc_states[sfb_key].sfb_column_mb_address = '0;
            for (int q = 0; q < 4; q++) begin
                rsrc_states[sfb_key].sfb_uop_collected[q] = 4'b0000;
            end

            print_pass($sformatf(
                "SFB segment %0d set %0d is fully released by pc %0d",
                segment_id, set_id, instr_info.pc), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::sfb_uop_release_check rsrc_type=%0d qppu_id=%0d instr_info=%p sfb_set_id=%0d sfb_n=0x%0h uop_done_cnt=%0d lanes_this_column=%0d exit=fallthrough", this.rsrc_type, qppu_id, instr_info, sfb_set_id, sfb_n, uop_done_cnt, lanes_this_column), UVM_LOW)
    endfunction

    // Release-only SFB path for the early umma_qppu_<qid>_uop_done (e3).
    // Same collection accounting as sfb_uop_release_check, but no legality
    // checks and no error reporting: collect this qppu's sfb_n lane and free
    // the column when every consumer QPPU has collected its lanes. The
    // coordinates are golden-derived (from the release ordinal), not read
    // from an inflight uop.
    function void sfb_release_by_release_done(
        input int                    qppu_id,
        input pscsUmmaRsrcInstrInfo  instr_info,
        input int                    sfb_set_id,
        input bit [1:0]              sfb_n,
        input int                    uop_done_cnt = -1
    );

        int set_id;
        int segment_id;
        int sfb_key;
        bit [3:0] qppu_mask;
        bit [3:0] expect_lane_mask;
        bit all_consumed;
        bit [3:0] lane_mask;

        if (instr_info.bs == 0)
            return;

        set_id      = sfb_set_id;
        sfb_key     = make_sfb_key(qppu_id, set_id, instr_info.d_mode);
        if (sfb_key < 0)
            return;
        segment_id  = get_sfb_segment_id(qppu_id, instr_info.d_mode);
        qppu_mask   = 4'b0001 << qppu_id;

        if (!rsrc_states.exists(sfb_key) || !rsrc_states[sfb_key].vld) begin
            // The column was already fully released by an earlier release
            // beat of this instruction (or was never allocated). RTL frees
            // the column bitmap on the same early-done path, and the LATER
            // qppu return path never re-references the column, so a late
            // release beat against a freed slot is not an error by itself.
            // A duplicate beat would have been caught below before the free.
            return;
        end

        // Legality checks, performed HERE on the early-done path (the same
        // point RTL clears its column bitmap). The later qppu return path
        // cannot validate these: by the time the last return done arrives,
        // the column is already released, so there is no live state left
        // to check against.
        if (rsrc_states[sfb_key].pc != instr_info.pc) begin
            print_error($sformatf(
                "SFB segment %0d set %0d early-done release pc mismatch, owner %0d, release %0d qppu%0d",
                segment_id, set_id, rsrc_states[sfb_key].pc,
                instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            return;
        end

        if ((rsrc_states[sfb_key].wg_cnt != instr_info.wg_cnt) ||
            (rsrc_states[sfb_key].d_mode != instr_info.d_mode)) begin
            print_error($sformatf(
                "SFB segment %0d set %0d early-done release owner attribute mismatch, wg_cnt %0d/%0d d_mode %0d/%0d, pc %0d qppu%0d",
                segment_id, set_id,
                rsrc_states[sfb_key].wg_cnt, instr_info.wg_cnt,
                rsrc_states[sfb_key].d_mode, instr_info.d_mode,
                instr_info.pc, qppu_id), `__FILE__, `__LINE__);
            return;
        end

        if (!rsrc_states[sfb_key].expect_qppu_mask[qppu_id] ||
            (rsrc_states[sfb_key].sfb_required_n_mask[qppu_id] == 4'b0000)) begin
            print_error($sformatf(
                "SFB early-done from non-consumer: pc %0d qppu%0d set %0d consumers %b",
                instr_info.pc, qppu_id, set_id,
                rsrc_states[sfb_key].expect_qppu_mask), `__FILE__, `__LINE__);
            return;
        end

        expect_lane_mask = rsrc_states[sfb_key].sfb_required_n_mask[qppu_id];

        lane_mask = 4'b0001 << sfb_n;
        if ((lane_mask & expect_lane_mask) == 4'b0000) begin
            print_error($sformatf(
                "SFB segment %0d set %0d qppu%0d early done with sfb_n %0d outside required mask %b (uop_done_cnt %0d)",
                segment_id, set_id, qppu_id, sfb_n, expect_lane_mask,
                uop_done_cnt), `__FILE__, `__LINE__);
            return;
        end

        if (rsrc_states[sfb_key].sfb_uop_collected[qppu_id] & lane_mask) begin
            print_error($sformatf(
                "SFB segment %0d set %0d over-released by qppu%0d: lane_mask %0d (uop_done_cnt %0d, sfb_n %0d) already collected",
                segment_id, set_id, qppu_id, lane_mask, uop_done_cnt, sfb_n), `__FILE__, `__LINE__);
            return;
        end

        rsrc_states[sfb_key].sfb_uop_collected[qppu_id] |= lane_mask;

        all_consumed = 1'b1;
        for (int q = 0; q < 4; q++) begin
            if (rsrc_states[sfb_key].expect_qppu_mask[q]) begin
                if ((rsrc_states[sfb_key].sfb_uop_collected[q] &
                     rsrc_states[sfb_key].sfb_required_n_mask[q]) !=
                    rsrc_states[sfb_key].sfb_required_n_mask[q]) begin
                    all_consumed = 1'b0;
                end
            end
        end

        if (all_consumed) begin
            rsrc_states[sfb_key].vld              = 1'b0;
            rsrc_states[sfb_key].alloc_qppu_mask  = 4'b0000;
            rsrc_states[sfb_key].seen_qppu_mask   = 4'b0000;
            rsrc_states[sfb_key].expect_qppu_mask = 4'b0000;
            rsrc_states[sfb_key].sfb_required_n_mask = '0;
            rsrc_states[sfb_key].sfb_column_mb_address = '0;
            for (int q = 0; q < 4; q++) begin
                rsrc_states[sfb_key].sfb_uop_collected[q] = 4'b0000;
            end
            print_pass($sformatf(
                "SFB segment %0d set %0d fully released by early done pc %0d",
                segment_id, set_id, instr_info.pc), `__FILE__, `__LINE__);
        end
    endfunction

    // ------------------------------------------------------------
    // B resource: per lane, with ref_cnt
    // ------------------------------------------------------------

    function void b_lane_alloc_check(
        input bit [13:0]             lane_key,
        input pscsUmmaRsrcInstrInfo  instr_info,
        input bit                    reuse_hit
    );

        if (b_rsrc_states.exists(lane_key) &&
            b_rsrc_states[lane_key].vld &&
            !reuse_hit) begin

            print_error($sformatf(
                "B lane key 0x%0h is already used by pc %0d, new pc %0d",
                lane_key,
                b_rsrc_states[lane_key].pc,
                instr_info.pc
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::b_lane_alloc_check rsrc_type=%0d lane_key=0x%0h instr_info=%p reuse_hit=%0d exit=return_void", this.rsrc_type, lane_key, instr_info, reuse_hit), UVM_LOW)
                return;
            end
        end

        if (!b_rsrc_states.exists(lane_key) ||
            !b_rsrc_states[lane_key].vld) begin

            b_rsrc_states[lane_key] = make_state(instr_info);
            b_rsrc_states[lane_key].ref_cnt = 1;

            print_pass($sformatf(
                "B lane key 0x%0h is allocated by pc %0d, ref_cnt %0d",
                lane_key,
                instr_info.pc,
                b_rsrc_states[lane_key].ref_cnt
            ), `__FILE__, `__LINE__);
        end
        else begin
            b_rsrc_states[lane_key].ref_cnt++;

            print_pass($sformatf(
                "B lane key 0x%0h is reused by pc %0d, owner pc %0d, ref_cnt %0d",
                lane_key,
                instr_info.pc,
                b_rsrc_states[lane_key].pc,
                b_rsrc_states[lane_key].ref_cnt
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::b_lane_alloc_check rsrc_type=%0d lane_key=0x%0h instr_info=%p reuse_hit=%0d exit=fallthrough", this.rsrc_type, lane_key, instr_info, reuse_hit), UVM_LOW)
    endfunction

    function void b_lane_release_check(
        input bit [13:0] lane_key,
        input int pc
    );

        if (!b_rsrc_states.exists(lane_key) ||
            !b_rsrc_states[lane_key].vld) begin

            print_error($sformatf(
                "Try to release B lane key 0x%0h by pc %0d, but it is not valid",
                lane_key,
                pc
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::b_lane_release_check rsrc_type=%0d lane_key=0x%0h pc=%0d exit=return_void", this.rsrc_type, lane_key, pc), UVM_LOW)
                return;
            end
        end

        if (b_rsrc_states[lane_key].ref_cnt <= 0) begin
            print_error($sformatf(
                "B lane key 0x%0h ref_cnt is already %0d before release, pc %0d",
                lane_key,
                b_rsrc_states[lane_key].ref_cnt,
                pc
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaRsrcTrace::b_lane_release_check rsrc_type=%0d lane_key=0x%0h pc=%0d exit=return_void", this.rsrc_type, lane_key, pc), UVM_LOW)
                return;
            end
        end

        b_rsrc_states[lane_key].ref_cnt--;

        print_pass($sformatf(
            "B lane key 0x%0h released once by pc %0d, ref_cnt becomes %0d",
            lane_key,
            pc,
            b_rsrc_states[lane_key].ref_cnt
        ), `__FILE__, `__LINE__);

        if (b_rsrc_states[lane_key].ref_cnt == 0) begin
            b_rsrc_states[lane_key].vld = 1'b0;

            print_pass($sformatf(
                "B lane key 0x%0h is fully released",
                lane_key
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaRsrcTrace::b_lane_release_check rsrc_type=%0d lane_key=0x%0h pc=%0d exit=fallthrough", this.rsrc_type, lane_key, pc), UVM_LOW)
    endfunction

endclass
