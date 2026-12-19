`uvm_analysis_imp_decl(_newInstr2ppumma_req_if)
`uvm_analysis_imp_decl(_ppumma2qppumma_0_req_if)
`uvm_analysis_imp_decl(_ppumma2qppumma_1_req_if)
`uvm_analysis_imp_decl(_ppumma2qppumma_2_req_if)
`uvm_analysis_imp_decl(_ppumma2qppumma_3_req_if)
`uvm_analysis_imp_decl(_ppumma2l1_req_if)
`uvm_analysis_imp_decl(_rm2ppumma_req_if)

typedef enum bit {
    pscvB2bIdle,
    pscvB2bBusy
} psceB2bCheckState;

// ------------------------------------------------------------
// Instruction dependency checker
//
// Algorithm source: DV Spec > MMA CTRL Checker > PPU Dependency Check.
// Dependency domains are separated by {wg_cnt, group_id}. Therefore an
// unfinished instruction from another group_id never blocks current UMMA.
//
// Implemented dependency models:
//   1. UMMA -> UMMA: compare against every older pending UMMA, not only the
//      immediately preceding instruction; use per-column D RAW masks.
//   2. MBSHIFT -> UMMA: same {wg_cnt, group_id}; before MBSHIFT QPPU done,
//      both UMMA MB source-read and UMMA uop issue are illegal.
//   3. LDLSTMB -> UMMA: same {wg_cnt, group_id}; before LDLSTMB QPPU done,
//      both UMMA MB source-read and UMMA uop issue are illegal.
//   4. UMMA -> MBSHIFT: compare against every older pending UMMA in the same
//      wg_cnt; report only an actual RAW/WAR column overlap.
//   5. MBSHIFT -> LDLSTMB.4x256b: expected/actual chkdep sequence model.
//
// Address-based models intentionally accept normalized 512-column masks.
// The instruction decoder/monitor must generate those masks from the exact
// destD/source MB address fields; this class does not guess packet field names.
// ------------------------------------------------------------
typedef struct {
    int       pc;
    longint unsigned order_id;
    bit [3:0] issue_mask;
    bit [3:0] done_mask;
} psctUmmaDepPending;

typedef struct {
    int pc;
    longint unsigned order_id;
} psctUmmaTembarPending;

// 1WG TEMBAR reference ordering, indexed by {qppu_id, group_number[0]}.
// group_number[0] is the sg_number[0] confirmed for this interface.
typedef struct {
    int pc;
    longint unsigned order_id;
    bit is_tembar;
    bit completed;
} psctUmma1WgWaitEntry;

typedef struct {
    int          pc;
    longint unsigned order_id;
    bit [511:0]  src_read_column_mask;
    int unsigned d_write_column_refcnt[512];
} psctUmmaDDepPending;

typedef enum bit {
    pscvChkdepMbshift = 1'b0,
    pscvChkdepLdlstmb = 1'b1
} psceUmmaChkdepClient;

class pscUmmaInstDepChecker extends uvm_object;

    `uvm_object_utils(pscUmmaInstDepChecker)

    // key = {wg_cnt, group_id}
    psctUmmaDepPending mbshift_pending_q[int][$];
    psctUmmaDepPending ldlstmb_pending_q[int][$];
    // 1WG only: issue-order queues indexed by [qppu_id][group_number[0]].
    // 2WG forwarding is checked separately from this instruction scoreboard.
    psctUmmaTembarPending tembar_pending_q[4][2][$];

    // Reference queues, not an assertion about RTL internal observability.
    // Independent per-key queues: key = {qppu_id[1:0], sg_number[0]}.
    psctUmma1WgWaitEntry tembar_1wg_wait_q[8][$];

    // UMMA -> UMMA and UMMA -> MBSHIFT use instruction-order state per wg_cnt.
    // D masks are 512 columns, matching the architectural MB column space.
    psctUmmaDDepPending umma_d_pending_q[bit][$];

    // Expected sequence for MBSHIFT -> LDLSTMB.4x256b.
    // Indexed independently by {wg_cnt, qid}. Instructions of another wg_cnt
    // may be interleaved in time; they push/pop a different queue and therefore
    // do not disturb the ordering check for the current wg_cnt.
    psceUmmaChkdepClient chkdep_expected_q[bit][int][$];

    longint unsigned next_order_id[bit];
    // Dynamic order is independent for each wg_cnt. The PC is only a lookup
    // key inside that wg_cnt; every dependency comparison uses order_id.
    longint unsigned instr_order_by_pc[bit][int];

    function new(string name = "pscUmmaInstDepChecker");
        super.new(name);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::new name=%s exit=fallthrough", name), UVM_LOW)
    endfunction

    function int make_key(input bit wg_cnt, input int group_id);
        begin
            int dependency_key_result;
            dependency_key_result = (int'(wg_cnt) << 16) | (group_id & 'hffff);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::make_key wg_cnt=%0d group_id=%0d ret=%0d", wg_cnt, group_id, dependency_key_result), UVM_LOW)
            return dependency_key_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::make_key wg_cnt=%0d group_id=%0d exit=fallthrough", wg_cnt, group_id), UVM_LOW)
    endfunction

    // group_id is the architectural concatenation {qppu_id[1:0],
    // group_number[3:0]}. Do not concatenate two int variables directly:
    // casting that 64-bit concatenation back to int would drop qppu_id.
    function int make_group_id(input int qppu_id, input int group_number);
        begin
            int dependency_group_id_result;
            dependency_group_id_result = ((qppu_id & 'h3) << 4) | (group_number & 'hf);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::make_group_id qppu_id=%0d group_number=%0d ret=%0d", qppu_id, group_number, dependency_group_id_result), UVM_LOW)
            return dependency_group_id_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::make_group_id qppu_id=%0d group_number=%0d exit=fallthrough", qppu_id, group_number), UVM_LOW)
    endfunction

    function void print_error(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_error("UMMA DEP CHECKER", s, UVM_NONE, caller_file, caller_line);
    endfunction

    function void print_pass(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_info("UMMA DEP CHECKER", s, UVM_LOW, caller_file, caller_line);
    endfunction

    function void drain_1wg_wait_head(input int key);
        // Completed async items may retire only in FIFO order. A TEMBAR stays
        // until the actual request is observed; do not skip over it.
        while (tembar_1wg_wait_q[key].size() != 0) begin
            if (tembar_1wg_wait_q[key][0].is_tembar ||
                !tembar_1wg_wait_q[key][0].completed) break;
            void'(tembar_1wg_wait_q[key].pop_front());
        end
    endfunction

    function void enqueue_1wg_wait(
        input int pc, input int qppu_id, input int group_number,
        input bit is_tembar
    );
        int key;
        longint unsigned order_id;
        psctUmma1WgWaitEntry item;
        if ((qppu_id < 0) || (qppu_id > 3)) begin
            print_error($sformatf("1WG waiting FIFO invalid qppu_id %0d pc %0d", qppu_id, pc), `__FILE__, `__LINE__);
            return;
        end
        if (!get_instr_order(1'b0, pc, order_id)) return;
        key = (qppu_id << 1) | (group_number & 1);
        item.pc = pc;
        item.order_id = order_id;
        item.is_tembar = is_tembar;
        item.completed = 1'b0;
        tembar_1wg_wait_q[key].push_back(item);
    endfunction

    function void complete_1wg_wait(input bit wg_cnt, input int pc);
        if (wg_cnt != 1'b0) return;
        foreach (tembar_1wg_wait_q[key]) begin
            foreach (tembar_1wg_wait_q[key][i]) begin
                if (!tembar_1wg_wait_q[key][i].is_tembar &&
                    (tembar_1wg_wait_q[key][i].pc == pc)) begin
                    tembar_1wg_wait_q[key][i].completed = 1'b1;
                    drain_1wg_wait_head(key);
                    return;
                end
            end
        end
        print_error($sformatf("1WG completion has no waiting FIFO entry: pc %0d", pc), `__FILE__, `__LINE__);
    endfunction

    function void check_1wg_tembar_wait(input int pc);
        foreach (tembar_1wg_wait_q[key]) begin
            foreach (tembar_1wg_wait_q[key][i]) begin
                if (tembar_1wg_wait_q[key][i].is_tembar &&
                    (tembar_1wg_wait_q[key][i].pc == pc)) begin
                    if (i != 0) begin
                        print_error($sformatf(
                            "1WG TEMBAR pc %0d returned before waiting FIFO head pc %0d (key %0d, older entries %0d)",
                            pc, tembar_1wg_wait_q[key][0].pc, key, i), `__FILE__, `__LINE__);
                    end
                    // Record the observed response even after an ordering error;
                    // never remove or complete any older outstanding entry.
                    tembar_1wg_wait_q[key].delete(i);
                    drain_1wg_wait_head(key);
                    return;
                end
            end
        end
        print_error($sformatf("1WG TEMBAR pc %0d has no waiting FIFO entry", pc), `__FILE__, `__LINE__);
    endfunction

    function void register_instr_order(
        input bit wg_cnt,
        input int pc
    );
        if (instr_order_by_pc[wg_cnt].exists(pc)) begin
            print_error($sformatf(
                "Duplicate instruction-order registration: wg_cnt %0d pc %0d",
                wg_cnt, pc), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_instr_order wg_cnt=%0d pc=%0d exit=return_void", wg_cnt, pc), UVM_LOW)
                return;
            end
        end

        instr_order_by_pc[wg_cnt][pc] = next_order_id[wg_cnt];
        next_order_id[wg_cnt]++;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::register_instr_order wg_cnt=%0d pc=%0d exit=fallthrough", wg_cnt, pc), UVM_LOW)
    endfunction

    function bit get_instr_order(
        input  bit              wg_cnt,
        input  int              pc,
        output longint unsigned order_id
    );
        if (!instr_order_by_pc[wg_cnt].exists(pc)) begin
            print_error($sformatf(
                "No instruction order: wg_cnt %0d pc %0d", wg_cnt, pc), `__FILE__, `__LINE__);
            order_id = '0;
            begin
                bit instruction_order_found;
                instruction_order_found = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::get_instr_order wg_cnt=%0d pc=%0d order_id=%0d ret=%0d", wg_cnt, pc, order_id, instruction_order_found), UVM_LOW)
                return instruction_order_found;
            end
        end

        order_id = instr_order_by_pc[wg_cnt][pc];
        begin
            bit instruction_order_found;
            instruction_order_found = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::get_instr_order wg_cnt=%0d pc=%0d order_id=%0d ret=%0d", wg_cnt, pc, order_id, instruction_order_found), UVM_LOW)
            return instruction_order_found;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::get_instr_order wg_cnt=%0d pc=%0d order_id=%0d exit=fallthrough", wg_cnt, pc, order_id), UVM_LOW)
    endfunction

    // Dependency-relevant asynchronous instructions are registered at
    // newInstr time, not at their first downstream request. This lets a
    // younger instruction detect an older instruction that has not issued yet.
    function void register_mbshift_instr(
        input bit wg_cnt,
        input int group_id,
        input int pc
    );
        int key;
        longint unsigned order_id;
        psctUmmaDepPending pending;

        if (!get_instr_order(wg_cnt, pc, order_id)) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_mbshift_instr wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", wg_cnt, group_id, pc), UVM_LOW)
                return;
            end
        end

        key = make_key(wg_cnt, group_id);
        foreach (mbshift_pending_q[key][i]) begin
            if (mbshift_pending_q[key][i].pc == pc) begin
                print_error($sformatf(
                    "Duplicate MBSHIFT dependency registration: wg_cnt %0d group_id %0d pc %0d",
                    wg_cnt, group_id, pc), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_mbshift_instr wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", wg_cnt, group_id, pc), UVM_LOW)
                    return;
                end
            end
        end

        
        pending.pc       = pc;
        pending.order_id = order_id;
        mbshift_pending_q[key].push_back(pending);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::register_mbshift_instr wg_cnt=%0d group_id=%0d pc=%0d exit=fallthrough", wg_cnt, group_id, pc), UVM_LOW)
    endfunction

    function void register_ldlstmb_instr(
        input bit wg_cnt,
        input int group_id,
        input int pc
    );
        int key;
        longint unsigned order_id;
        psctUmmaDepPending pending;

        if (!get_instr_order(wg_cnt, pc, order_id)) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_ldlstmb_instr wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", wg_cnt, group_id, pc), UVM_LOW)
                return;
            end
        end

        key = make_key(wg_cnt, group_id);
        foreach (ldlstmb_pending_q[key][i]) begin
            if (ldlstmb_pending_q[key][i].pc == pc) begin
                print_error($sformatf(
                    "Duplicate LDLSTMB dependency registration: wg_cnt %0d group_id %0d pc %0d",
                    wg_cnt, group_id, pc), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_ldlstmb_instr wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", wg_cnt, group_id, pc), UVM_LOW)
                    return;
                end
            end
        end

        
        pending.pc       = pc;
        pending.order_id = order_id;
        ldlstmb_pending_q[key].push_back(pending);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::register_ldlstmb_instr wg_cnt=%0d group_id=%0d pc=%0d exit=fallthrough", wg_cnt, group_id, pc), UVM_LOW)
    endfunction

    function void observe_mbshift_issue(
        input int qid,
        input bit valid,
        input bit wg_cnt,
        input int group_id,
        input int pc = -1
    );
        int key;
        int idx;

        if (!valid) begin
            begin
                return;
            end
        end

        key = make_key(wg_cnt, group_id);
        idx = -1;

        foreach (mbshift_pending_q[key][i]) begin
            if (mbshift_pending_q[key][i].pc == pc) begin
                idx = i;
                break;
            end
        end

        if (idx < 0) begin
            print_error($sformatf(
                "MBSHIFT issue has no registered instruction: qppu%0d wg_cnt %0d group_id %0d pc %0d",
                qid, wg_cnt, group_id, pc), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_mbshift_issue qid=%0d valid=%0d wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", qid, valid, wg_cnt, group_id, pc), UVM_LOW)
                return;
            end
        end

        // A younger MBSHIFT must not overtake the broadcast of an older
        // MBSHIFT in the same dependency domain.
        foreach (mbshift_pending_q[key][i]) begin
            if ((mbshift_pending_q[key][i].order_id <
                 mbshift_pending_q[key][idx].order_id) &&
                (mbshift_pending_q[key][i].issue_mask != 4'b1111)) begin
                print_error($sformatf(
                    "MBSHIFT pc %0d issued before older MBSHIFT pc %0d was broadcast to all QPPUs, wg_cnt %0d group_id %0d older_issue_mask %b",
                    pc,
                    mbshift_pending_q[key][i].pc,
                    wg_cnt,
                    group_id,
                    mbshift_pending_q[key][i].issue_mask), `__FILE__, `__LINE__);
            end
        end

        if (mbshift_pending_q[key][idx].issue_mask[qid]) begin
            print_error($sformatf(
                "MBSHIFT pc %0d already valid for qppu%0d, issue_mask %b",
                pc, qid, mbshift_pending_q[key][idx].issue_mask), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_mbshift_issue qid=%0d valid=%0d wg_cnt=%0d group_id=%0d pc=%0d exit=return_void", qid, valid, wg_cnt, group_id, pc), UVM_LOW)
                return;
            end
        end

        mbshift_pending_q[key][idx].issue_mask[qid] = 1'b1;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_mbshift_issue qid=%0d valid=%0d wg_cnt=%0d group_id=%0d pc=%0d exit=fallthrough", qid, valid, wg_cnt, group_id, pc), UVM_LOW)
    endfunction

    function void observe_mbshift_done(
        input int qid,
        input bit done,
        input bit wg_cnt,
        input int group_id
    );
        int key;

        if (!done) begin
            begin
                return;
            end
        end

        key = make_key(wg_cnt, group_id);

        if (!mbshift_pending_q.exists(key) ||
            (mbshift_pending_q[key].size() == 0)) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_mbshift_done qid=%0d done=%0d wg_cnt=%0d group_id=%0d exit=return_void", qid, done, wg_cnt, group_id), UVM_LOW)
                return;
            end
        end

        // Different QPPUs may report done with very different latencies: one
        // QPPU can already be done with the second MBSHIFT of this
        // {wg_cnt, group_id} domain while another has not reported the first.
        // The done therefore belongs to the oldest entry that was actually
        // issued to this QPPU but is not yet done for it; head-only matching
        // would either mis-credit a younger entry or flag a legal done as
        // duplicate. Scan from the head: entries already done for this QPPU
        // are skipped, entries never issued to this QPPU stop the scan.
        begin
            bit head_guard;
            head_guard = 1'b0;
            foreach (mbshift_pending_q[key][i]) begin
                if (mbshift_pending_q[key][i].done_mask[qid]) begin
                    continue;
                end
                if (!mbshift_pending_q[key][i].issue_mask[qid]) begin
                    head_guard = 1'b1;
                    break;
                end
                mbshift_pending_q[key][i].done_mask[qid] = 1'b1;

                if (mbshift_pending_q[key][i].done_mask == 4'b1111) begin
                    complete_1wg_wait(wg_cnt, mbshift_pending_q[key][i].pc);
                    mbshift_pending_q[key].delete(i);
                    print_pass($sformatf(
                        "MBSHIFT dependency released: wg_cnt %0d group_id %0d",
                        wg_cnt, group_id), `__FILE__, `__LINE__);
                end
                head_guard = 1'b1;
                break;
            end

            if (!head_guard) begin
                print_error($sformatf(
                    "MBSHIFT done has no pending instruction issued to qppu%0d: wg_cnt %0d group_id %0d (extra done)",
                    qid, wg_cnt, group_id), `__FILE__, `__LINE__);
            end
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_mbshift_done qid=%0d done=%0d wg_cnt=%0d group_id=%0d exit=fallthrough", qid, done, wg_cnt, group_id), UVM_LOW)
    endfunction

    function void observe_ldlstmb_l1_req(
        input bit valid,
        input bit taken,
        input bit client_is_ldlstmb,
        input bit last,
        input bit wg_cnt,
        input int group_id,
        input bit [2:0] shape,
        input bit [3:0] qppu_mask,
        input int pc = -1
    );
        int key;
        int idx;

        if (!(valid && client_is_ldlstmb)) begin
            begin
                if (valid) begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_ldlstmb_l1_req valid=%0d taken=%0d client_is_ldlstmb=%0d last=%0d wg_cnt=%0d group_id=%0d shape=0x%0h qppu_mask=0x%0h pc=%0d exit=return_void", valid, taken, client_is_ldlstmb, last, wg_cnt, group_id, shape, qppu_mask, pc), UVM_LOW)
                end
                return;
            end
        end

        key = make_key(wg_cnt, group_id);
        idx = -1;

        foreach (ldlstmb_pending_q[key][i]) begin
            if (ldlstmb_pending_q[key][i].pc == pc) begin
                idx = i;
                break;
            end
        end

        if (idx < 0) begin
            print_error($sformatf(
                "LDLSTMB L1 request has no registered instruction: wg_cnt %0d group_id %0d pc %0d",
                wg_cnt, group_id, pc), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_ldlstmb_l1_req valid=%0d taken=%0d client_is_ldlstmb=%0d last=%0d wg_cnt=%0d group_id=%0d shape=0x%0h qppu_mask=0x%0h pc=%0d exit=return_void", valid, taken, client_is_ldlstmb, last, wg_cnt, group_id, shape, qppu_mask, pc), UVM_LOW)
                return;
            end
        end

        // valid is the dependency-observation point. Repeated stalled beats
        // only OR the same QPPU bits and never create another pending entry.
        ldlstmb_pending_q[key][idx].issue_mask |= qppu_mask;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_ldlstmb_l1_req valid=%0d taken=%0d client_is_ldlstmb=%0d last=%0d wg_cnt=%0d group_id=%0d shape=0x%0h qppu_mask=0x%0h pc=%0d exit=fallthrough", valid, taken, client_is_ldlstmb, last, wg_cnt, group_id, shape, qppu_mask, pc), UVM_LOW)
    endfunction

    function void observe_ldlstmb_done(
        input int qid,
        input bit done,
        input bit wg_cnt,
        input int group_id
    );
        int key;

        if (!done) begin
            begin
                return;
            end
        end

        key = make_key(wg_cnt, group_id);

        if (!ldlstmb_pending_q.exists(key) ||
            (ldlstmb_pending_q[key].size() == 0)) begin
            print_error($sformatf(
                "LDLSTMB done has no pending instruction: qppu%0d wg_cnt %0d group_id %0d",
                qid, wg_cnt, group_id), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_ldlstmb_done qid=%0d done=%0d wg_cnt=%0d group_id=%0d exit=return_void", qid, done, wg_cnt, group_id), UVM_LOW)
                return;
            end
        end

        // No PC tag: assume one completion per asserted sample and FIFO
        // order within each QPPU/key. Other QPPUs may still be on the head.
        begin : match_ldlstmb_done
            int idx;
            idx = -1;
            for (int i = 0; i < ldlstmb_pending_q[key].size(); i++) begin
                if (ldlstmb_pending_q[key][i].issue_mask[qid] &&
                    !ldlstmb_pending_q[key][i].done_mask[qid]) begin
                    idx = i;
                    break;
                end
            end
            if (idx < 0) begin
                print_error($sformatf(
                    "LDLSTMB done has no issued outstanding request: qppu%0d wg_cnt %0d group_id %0d",
                    qid, wg_cnt, group_id), `__FILE__, `__LINE__);
                return;
            end
            ldlstmb_pending_q[key][idx].done_mask[qid] = 1'b1;
        end

        // Release dependencies only in queue order.
        while (ldlstmb_pending_q[key].size() > 0 &&
               ldlstmb_pending_q[key][0].done_mask == 4'b1111) begin
            complete_1wg_wait(wg_cnt, ldlstmb_pending_q[key][0].pc);
            void'(ldlstmb_pending_q[key].pop_front());
            print_pass($sformatf(
                "LDLSTMB dependency released: wg_cnt %0d group_id %0d",
                wg_cnt, group_id), `__FILE__, `__LINE__);
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_ldlstmb_done qid=%0d done=%0d wg_cnt=%0d group_id=%0d exit=fallthrough", qid, done, wg_cnt, group_id), UVM_LOW)
    endfunction

    function void observe_1wg_tembar_issue(
        input int pc,
        input int qppu_id,
        input int group_number
    );
        longint unsigned order_id;
        psctUmmaTembarPending pending;

        if (qppu_id < 0 || qppu_id > 3) begin
            print_error($sformatf("TEMBAR issue: invalid qppu_id %0d pc %0d", qppu_id, pc), `__FILE__, `__LINE__);
            return;
        end
        if (!get_instr_order(1'b0, pc, order_id)) return;

        pending.pc = pc;
        pending.order_id = order_id;
        tembar_pending_q[qppu_id][group_number[0]].push_back(pending);
    endfunction

    function void observe_1wg_tembar_req(
        input int req_pc_plus_one,
        input int qppu_id,
        input int group_number
    );
        bit sg;
        psctUmmaTembarPending pending;

        if (qppu_id < 0 || qppu_id > 3) begin
            print_error($sformatf("1WG TEMBAR req: invalid qppu_id %0d pc %0d", qppu_id, req_pc_plus_one), `__FILE__, `__LINE__);
            return;
        end
        sg = group_number[0];
        for (int i = 0; i < tembar_pending_q[qppu_id][sg].size(); i++) begin
            pending = tembar_pending_q[qppu_id][sg][i];
            if (pending.pc != req_pc_plus_one) continue;

            if (i != 0) begin
                print_error($sformatf(
                    "1WG TEMBAR req out of order: pc %0d before pc %0d qppu %0d sg %0d",
                    pending.pc, tembar_pending_q[qppu_id][sg][0].pc,
                    qppu_id, sg), `__FILE__, `__LINE__);
            end

            check_1wg_tembar_wait(pending.pc);
            // In error recovery, remove only the observed entry.
            tembar_pending_q[qppu_id][sg].delete(i);
            print_pass($sformatf("1WG TEMBAR dependency released: pc %0d order %0d qppu %0d sg %0d",
                pending.pc, pending.order_id, qppu_id, sg), `__FILE__, `__LINE__);
            return;
        end
        print_error($sformatf("1WG TEMBAR req pc %0d has no pending entry in qppu %0d sg %0d",
            req_pc_plus_one, qppu_id, sg), `__FILE__, `__LINE__);
    endfunction

    function bit check_umma_mbshift_dependency(
        input bit wg_cnt,
        input int group_id,
        input int pc,
        input string event_name
    );
        int key;
        bit ok;
        longint unsigned current_order;

        if (!get_instr_order(wg_cnt, pc, current_order)) begin
            begin
                bit umma_mbshift_dependency_check_passed;
                umma_mbshift_dependency_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_mbshift_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s ret=%0d", wg_cnt, group_id, pc, event_name, umma_mbshift_dependency_check_passed), UVM_LOW)
                return umma_mbshift_dependency_check_passed;
            end
        end

        key = make_key(wg_cnt, group_id);
        ok  = 1'b1;

        foreach (mbshift_pending_q[key][i]) begin
            if (mbshift_pending_q[key][i].order_id >= current_order) begin
                continue;
            end

            print_error($sformatf(
                "MBSHIFT -> UMMA dependency violation: UMMA pc %0d order %0d sent %s before older MBSHIFT pc %0d order %0d completed, wg_cnt %0d group_id %0d",
                pc,
                current_order,
                event_name,
                mbshift_pending_q[key][i].pc,
                mbshift_pending_q[key][i].order_id,
                wg_cnt,
                group_id), `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        begin
            bit umma_mbshift_dependency_check_passed;
            umma_mbshift_dependency_check_passed = ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_mbshift_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s ret=%0d", wg_cnt, group_id, pc, event_name, umma_mbshift_dependency_check_passed), UVM_LOW)
            return umma_mbshift_dependency_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::check_umma_mbshift_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s exit=fallthrough", wg_cnt, group_id, pc, event_name), UVM_LOW)
    endfunction

    function bit check_umma_ldlstmb_dependency(
        input bit wg_cnt,
        input int group_id,
        input int pc,
        input string event_name
    );
        int key;
        bit ok;
        longint unsigned current_order;

        if (!get_instr_order(wg_cnt, pc, current_order)) begin
            begin
                bit umma_ldlstmb_dependency_check_passed;
                umma_ldlstmb_dependency_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_ldlstmb_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s ret=%0d", wg_cnt, group_id, pc, event_name, umma_ldlstmb_dependency_check_passed), UVM_LOW)
                return umma_ldlstmb_dependency_check_passed;
            end
        end

        key = make_key(wg_cnt, group_id);
        ok  = 1'b1;

        foreach (ldlstmb_pending_q[key][i]) begin
            if (ldlstmb_pending_q[key][i].order_id >= current_order) begin
                continue;
            end

            print_error($sformatf(
                "LDLSTMB -> UMMA dependency violation: UMMA pc %0d order %0d sent %s before older LDLSTMB pc %0d order %0d completed, wg_cnt %0d group_id %0d",
                pc,
                current_order,
                event_name,
                ldlstmb_pending_q[key][i].pc,
                ldlstmb_pending_q[key][i].order_id,
                wg_cnt,
                group_id), `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        begin
            bit umma_ldlstmb_dependency_check_passed;
            umma_ldlstmb_dependency_check_passed = ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_ldlstmb_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s ret=%0d", wg_cnt, group_id, pc, event_name, umma_ldlstmb_dependency_check_passed), UVM_LOW)
            return umma_ldlstmb_dependency_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::check_umma_ldlstmb_dependency wg_cnt=%0d group_id=%0d pc=%0d event_name=%s exit=fallthrough", wg_cnt, group_id, pc, event_name), UVM_LOW)
    endfunction

    // Allocate the dependency entry together with the UMMA entry. Destination
    // columns are registered per uop by register_umma_uop_write_columns().
    function void observe_umma_issue(
        input bit wg_cnt,
        input int pc,
        input bit [511:0] src_read_column_mask = '0
    );
        longint unsigned order_id;
        psctUmmaDDepPending pending;

        if (!get_instr_order(wg_cnt, pc, order_id)) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_umma_issue wg_cnt=%0d pc=%0d src_read_column_mask=0x%0h exit=return_void", wg_cnt, pc, src_read_column_mask), UVM_LOW)
                return;
            end
        end

        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                print_error($sformatf(
                    "Duplicate UMMA dependency registration: wg_cnt %0d pc %0d",
                    wg_cnt, pc), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_umma_issue wg_cnt=%0d pc=%0d src_read_column_mask=0x%0h exit=return_void", wg_cnt, pc, src_read_column_mask), UVM_LOW)
                    return;
                end
            end
        end

        pending.order_id            = order_id;
        pending.pc                  = pc;
        pending.src_read_column_mask = src_read_column_mask;
        foreach (pending.d_write_column_refcnt[col]) begin
            pending.d_write_column_refcnt[col] = 0;
        end
        umma_d_pending_q[wg_cnt].push_back(pending);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_umma_issue wg_cnt=%0d pc=%0d src_read_column_mask=0x%0h exit=fallthrough", wg_cnt, pc, src_read_column_mask), UVM_LOW)
    endfunction

    // Called during UMMA allocation once for every generated uop. Incrementing
    // a counter instead of only OR-ing a mask keeps release correct even if two
    // uops cover the same architectural MB column.
    function void register_umma_uop_write_columns(
        input bit wg_cnt,
        input int pc,
        input bit [511:0] uop_write_column_mask
    );
        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                foreach (uop_write_column_mask[col]) begin
                    if (uop_write_column_mask[col]) begin
                        umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col]++;
                    end
                end
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::register_umma_uop_write_columns wg_cnt=%0d pc=%0d uop_write_column_mask=0x%0h exit=return_void", wg_cnt, pc, uop_write_column_mask), UVM_LOW)
                    return;
                end
            end
        end

        print_error($sformatf(
            "UMMA uop dependency allocation has no pending instruction: wg_cnt %0d pc %0d",
            wg_cnt, pc), `__FILE__, `__LINE__);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::register_umma_uop_write_columns wg_cnt=%0d pc=%0d uop_write_column_mask=0x%0h exit=fallthrough", wg_cnt, pc, uop_write_column_mask), UVM_LOW)
    endfunction

    function void update_umma_src_read_columns(
        input bit wg_cnt,
        input int pc,
        input bit [511:0] src_read_column_mask
    );
        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                // A/Meta/SFA requests may arrive separately. Preserve every
                // source column already observed for this instruction.
                umma_d_pending_q[wg_cnt][i].src_read_column_mask |=
                    src_read_column_mask;
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::update_umma_src_read_columns wg_cnt=%0d pc=%0d src_read_column_mask=0x%0h exit=return_void", wg_cnt, pc, src_read_column_mask), UVM_LOW)
                    return;
                end
            end
        end

        print_error($sformatf(
            "UMMA source dependency update has no pending instruction: wg_cnt %0d pc %0d",
            wg_cnt, pc), `__FILE__, `__LINE__);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::update_umma_src_read_columns wg_cnt=%0d pc=%0d src_read_column_mask=0x%0h exit=fallthrough", wg_cnt, pc, src_read_column_mask), UVM_LOW)
    endfunction

    // Release only the columns written by the completed uop. This must be
    // called on each accepted qppu uop_done, not only on instruction last-done.
    function void observe_umma_uop_done(
        input bit wg_cnt,
        input int pc,
        input bit [511:0] uop_write_column_mask
    );
        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                foreach (uop_write_column_mask[col]) begin
                    if (!uop_write_column_mask[col]) begin
                        continue;
                    end

                    if (umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col] == 0) begin
                        print_error($sformatf(
                            "UMMA uop dependency release underflow: wg_cnt %0d pc %0d column %0d",
                            wg_cnt, pc, col), `__FILE__, `__LINE__);
                    end
                    else begin
                        umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col]--;
                    end
                end
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_umma_uop_done wg_cnt=%0d pc=%0d uop_write_column_mask=0x%0h exit=return_void", wg_cnt, pc, uop_write_column_mask), UVM_LOW)
                    return;
                end
            end
        end

        print_error($sformatf(
            "UMMA uop done has no dependency entry: wg_cnt %0d pc %0d",
            wg_cnt, pc), `__FILE__, `__LINE__);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_umma_uop_done wg_cnt=%0d pc=%0d uop_write_column_mask=0x%0h exit=fallthrough", wg_cnt, pc, uop_write_column_mask), UVM_LOW)
    endfunction

    // UMMA -> UMMA RAW. At the second UMMA source-read request, walk every
    // older pending UMMA. A column blocks only while at least one older uop that
    // writes it has not completed. Per-uop done decrements the column counter.
    function bit check_umma_d_src_read(
        input bit wg_cnt,
        input int pc,
        input bit [511:0] d_read_column_mask
    );
        bit found_current;
        bit ok;
        bit [511:0] older_busy_column_mask;
        longint unsigned current_order;

        if (!get_instr_order(wg_cnt, pc, current_order)) begin
            begin
                bit umma_d_src_read_check_passed;
                umma_d_src_read_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_d_src_read wg_cnt=%0d pc=%0d d_read_column_mask=0x%0h ret=%0d", wg_cnt, pc, d_read_column_mask, umma_d_src_read_check_passed), UVM_LOW)
                return umma_d_src_read_check_passed;
            end
        end

        found_current = 1'b0;
        ok            = 1'b1;

        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                found_current = 1'b1;
            end

            // Queue position is not used as an age test. Only an entry with a
            // strictly smaller order_id is a predecessor of the current UMMA.
            if (umma_d_pending_q[wg_cnt][i].order_id >= current_order) begin
                continue;
            end

            older_busy_column_mask = '0;
            foreach (umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col]) begin
                older_busy_column_mask[col] =
                    (umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col] != 0);
            end

            if ((older_busy_column_mask & d_read_column_mask) != '0) begin
                print_error($sformatf(
                    "UMMA -> UMMA D RAW violation: current pc %0d order %0d source-read overlaps unfinished uop writes of older pc %0d order %0d, wg_cnt %0d overlap %h",
                    pc,
                    current_order,
                    umma_d_pending_q[wg_cnt][i].pc,
                    umma_d_pending_q[wg_cnt][i].order_id,
                    wg_cnt,
                    older_busy_column_mask & d_read_column_mask), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end

        if (!found_current) begin
            print_error($sformatf(
                "UMMA D source read has no pending current instruction: wg_cnt %0d pc %0d",
                wg_cnt, pc), `__FILE__, `__LINE__);
            begin
                bit umma_d_src_read_check_passed;
                umma_d_src_read_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_d_src_read wg_cnt=%0d pc=%0d d_read_column_mask=0x%0h ret=%0d", wg_cnt, pc, d_read_column_mask, umma_d_src_read_check_passed), UVM_LOW)
                return umma_d_src_read_check_passed;
            end
        end

        begin
            bit umma_d_src_read_check_passed;
            umma_d_src_read_check_passed = ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_d_src_read wg_cnt=%0d pc=%0d d_read_column_mask=0x%0h ret=%0d", wg_cnt, pc, d_read_column_mask, umma_d_src_read_check_passed), UVM_LOW)
            return umma_d_src_read_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::check_umma_d_src_read wg_cnt=%0d pc=%0d d_read_column_mask=0x%0h exit=fallthrough", wg_cnt, pc, d_read_column_mask), UVM_LOW)
    endfunction

    // UMMA -> MBSHIFT. Check the new MBSHIFT against every older pending UMMA,
    // including non-adjacent instructions. RAW means MBSHIFT reads a column
    // written by UMMA; WAR means MBSHIFT writes a column still read by UMMA.
    function bit check_umma_mbshift_issue(
        input bit wg_cnt,
        input bit [511:0] mbshift_read_column_mask,
        input bit [511:0] mbshift_write_column_mask,
        input int mbshift_pc = -1
    );
        bit ok;
        bit raw_overlap;
        bit war_overlap;
        longint unsigned mbshift_order;

        if (!get_instr_order(wg_cnt, mbshift_pc, mbshift_order)) begin
            begin
                bit umma_mbshift_issue_check_passed;
                umma_mbshift_issue_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_mbshift_issue wg_cnt=%0d mbshift_read_column_mask=0x%0h mbshift_write_column_mask=0x%0h mbshift_pc=%0d ret=%0d", wg_cnt, mbshift_read_column_mask, mbshift_write_column_mask, mbshift_pc, umma_mbshift_issue_check_passed), UVM_LOW)
                return umma_mbshift_issue_check_passed;
            end
        end

        ok = 1'b1;

        foreach (umma_d_pending_q[wg_cnt][i]) begin
            // A pending UMMA that is the same age or younger cannot block the
            // current MBSHIFT, even if its columns overlap.
            if (umma_d_pending_q[wg_cnt][i].order_id >= mbshift_order) begin
                continue;
            end

            raw_overlap = 1'b0;
            foreach (umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col]) begin
                if ((umma_d_pending_q[wg_cnt][i].d_write_column_refcnt[col] != 0) &&
                    mbshift_read_column_mask[col]) begin
                    raw_overlap = 1'b1;
                end
            end
            war_overlap =
                ((umma_d_pending_q[wg_cnt][i].src_read_column_mask &
                  mbshift_write_column_mask) != '0);

            if (raw_overlap || war_overlap) begin
                print_error($sformatf(
                    "UMMA -> MBSHIFT dependency violation: MBSHIFT pc %0d order %0d overlaps older UMMA pc %0d order %0d, wg_cnt %0d RAW %0d WAR %0d",
                    mbshift_pc,
                    mbshift_order,
                    umma_d_pending_q[wg_cnt][i].pc,
                    umma_d_pending_q[wg_cnt][i].order_id,
                    wg_cnt,
                    raw_overlap,
                    war_overlap), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end

        begin
            bit umma_mbshift_issue_check_passed;
            umma_mbshift_issue_check_passed = ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_umma_mbshift_issue wg_cnt=%0d mbshift_read_column_mask=0x%0h mbshift_write_column_mask=0x%0h mbshift_pc=%0d ret=%0d", wg_cnt, mbshift_read_column_mask, mbshift_write_column_mask, mbshift_pc, umma_mbshift_issue_check_passed), UVM_LOW)
            return umma_mbshift_issue_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::check_umma_mbshift_issue wg_cnt=%0d mbshift_read_column_mask=0x%0h mbshift_write_column_mask=0x%0h mbshift_pc=%0d exit=fallthrough", wg_cnt, mbshift_read_column_mask, mbshift_write_column_mask, mbshift_pc), UVM_LOW)
    endfunction

    function void observe_umma_done(
        input bit wg_cnt,
        input int pc
    );
        foreach (umma_d_pending_q[wg_cnt][i]) begin
            if (umma_d_pending_q[wg_cnt][i].pc == pc) begin
                complete_1wg_wait(wg_cnt, pc);
                umma_d_pending_q[wg_cnt].delete(i);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::observe_umma_done wg_cnt=%0d pc=%0d exit=return_void", wg_cnt, pc), UVM_LOW)
                    return;
                end
            end
        end

        print_error($sformatf(
            "UMMA done has no dependency entry: wg_cnt %0d pc %0d",
            wg_cnt, pc), `__FILE__, `__LINE__);
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_umma_done wg_cnt=%0d pc=%0d exit=fallthrough", wg_cnt, pc), UVM_LOW)
    endfunction

    // Push the golden LDLSTMB.4x256b item after instruction decode confirms
    // shape == 4x256b. Non-4x256b LDLSTMB must not call this function.
    function void observe_ldlstmb_4x256_issue(
        input bit wg_cnt,
        input bit [3:0] qppu_mask
    );
        for (int qid = 0; qid < 4; qid++) begin
            if (qppu_mask[qid]) begin
                chkdep_expected_q[wg_cnt][qid].push_back(pscvChkdepLdlstmb);
            end
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::observe_ldlstmb_4x256_issue wg_cnt=%0d qppu_mask=0x%0h exit=fallthrough", wg_cnt, qppu_mask), UVM_LOW)
    endfunction

    // Compare the RTL one_wg/two_wg ldlstmb_chkdep valid/client stream with
    // the accepted MBSHIFT + LDLSTMB.4x256b golden sequence. Selection by the
    // observed wg_cnt keeps interleaved wg_cnt streams independent.
    function bit check_ldlstmb_chkdep_output(
        input int qid,
        input bit wg_cnt,
        input bit valid,
        input bit taken,
        input bit client
    );
        psceUmmaChkdepClient expected_client;

        if ((!valid)) begin
            begin
                bit ldlstmb_chkdep_output_check_passed;
                ldlstmb_chkdep_output_check_passed = 1'b1;
                return ldlstmb_chkdep_output_check_passed;
            end
        end

        if(valid) begin

            if (!chkdep_expected_q.exists(wg_cnt) ||
                !chkdep_expected_q[wg_cnt].exists(qid) ||
                (chkdep_expected_q[wg_cnt][qid].size() == 0)) begin
                print_error($sformatf(
                    "Unexpected LDLSTMB chkdep output: qppu%0d wg_cnt %0d client %0d",
                    qid, wg_cnt, client), `__FILE__, `__LINE__);
                begin
                    bit ldlstmb_chkdep_output_check_passed;
                    ldlstmb_chkdep_output_check_passed = 1'b0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_ldlstmb_chkdep_output qid=%0d wg_cnt=%0d valid=%0d taken=%0d client=%0d ret=%0d", qid, wg_cnt, valid, taken, client, ldlstmb_chkdep_output_check_passed), UVM_LOW)
                    return ldlstmb_chkdep_output_check_passed;
                end
            end

            // Compare on valid, but consume the expected item only on handshake.
            // A stalled valid must continue to compare against the same predecessor.
            expected_client = chkdep_expected_q[wg_cnt][qid].pop_front();

            if (client != bit'(expected_client)) begin
                print_error($sformatf(
                    "MBSHIFT -> LDLSTMB.4x256b chkdep sequence mismatch: qppu%0d wg_cnt %0d expected client %0d actual client %0d",
                    qid, wg_cnt, expected_client, client), `__FILE__, `__LINE__);
                begin
                    bit ldlstmb_chkdep_output_check_passed;
                    ldlstmb_chkdep_output_check_passed = 1'b0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_ldlstmb_chkdep_output qid=%0d wg_cnt=%0d valid=%0d taken=%0d client=%0d ret=%0d", qid, wg_cnt, valid, taken, client, ldlstmb_chkdep_output_check_passed), UVM_LOW)
                    return ldlstmb_chkdep_output_check_passed;
                end
            end
        end
        begin
            bit ldlstmb_chkdep_output_check_passed;
            ldlstmb_chkdep_output_check_passed = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstDepChecker::check_ldlstmb_chkdep_output qid=%0d wg_cnt=%0d valid=%0d taken=%0d client=%0d ret=%0d", qid, wg_cnt, valid, taken, client, ldlstmb_chkdep_output_check_passed), UVM_LOW)
            return ldlstmb_chkdep_output_check_passed;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstDepChecker::check_ldlstmb_chkdep_output qid=%0d wg_cnt=%0d valid=%0d taken=%0d client=%0d exit=fallthrough", qid, wg_cnt, valid, taken, client), UVM_LOW)
    endfunction

endclass

// ------------------------------------------------------------
// UMMA Performance Checker
//
// Verifies the uop issue rate per QPPU during sustained UMMA
// execution. Only active when the plusarg
// +UmmaUopIssue_perf_check_on=1 is passed at simulation runtime.
//
// From the QPPU side the interval between two adjacent measured UOPs is
// fixed at 4 cycles, independent of d_mode / sp / b_reuse: both faster and
// slower issue are errors.
//
// Per-QPPU measurement window: a QPPU starts measuring only after the
// last UOP (is_last=1) of its first instruction has been issued; that
// is_last UOP itself is excluded. The window is never restarted, so other
// PCs interleaved into the stream (2WG / multi-PC) do not reset it. Dummy
// UOPs are always skipped and never trigger the window.
// ------------------------------------------------------------
class pscUmmaPerfChecker;

    bit enabled;
    longint unsigned current_cycle;
    // Per-QPPU measurement gating: wait for the first instruction's last
    // UOP (is_last=1) on each QPPU independently, then measure forever.
    bit               meas_started[4];
    bit               issue_seen[4];
    longint unsigned  last_issue_cycle[4];
    int expect_gap;
    // Measured-window per-QPPU throughput state. UOPs before the first
    // instruction's is_last contribute neither timestamps, UOP count nor
    // expected span. All measured UOPs share one window; never reset it at
    // later PC boundaries or when other PCs are interleaved.
    bit               burst_seen[4];
    longint unsigned  first_issue_cycle[4];
    longint unsigned  total_uop_cnt[4];
    longint unsigned  total_expect_span[4];

    function new();
        int tmp;
        enabled = 1'b0;
        current_cycle = 0;
        tmp = 0;
        expect_gap = 4;
        if ($value$plusargs("UmmaUopIssue_perf_check_on=%d", tmp)) begin
            enabled = (tmp != 0) ? 1'b1 : 1'b0;
        end
        for (int qid = 0; qid < 4; qid++) begin
            meas_started[qid]     = 1'b0;
            issue_seen[qid]       = 1'b0;
            last_issue_cycle[qid] = 0;
            burst_seen[qid]       = 1'b0;
            first_issue_cycle[qid]= 0;
            total_uop_cnt[qid]    = 0;
            total_expect_span[qid]= 0;
        end
        if (enabled) begin
            `uvm_info("UMMA PERF CHECKER",
                "UMMA uop-issue perf checker enabled (fixed expect_gap = 4 cycles per uop from the QPPU side)",
                UVM_LOW)
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaPerfChecker::new exit=fallthrough"), UVM_LOW)
    endfunction

    // Kept for call-site compatibility: perf gating no longer depends on
    // instruction registration order, it is driven by the first is_last
    // UOP observed on each QPPU.
    function void observe_instruction(
        input int pc,
        input bit is_keep_reuse
    );
    endfunction

    function void tick();
        // Clock bookkeeping is not an RTL transaction; do not log each cycle.
        if (!enabled) 
        begin
            return;
        end
        current_cycle++;
    endfunction

    // Fixed uop issue interval, in cycles, seen from the QPPU side: one QPPU
    // consumes exactly one uop every 4 cycles, independent of the
    // instruction's d_mode / sp / b_reuse setting.
    function int get_expect_gap(
        input bit           sp,
        input psceUmmaDmode d_mode,
        input bit           b_reuse = 1'b0
    );
        begin
            int expected_issue_gap_result;
            expected_issue_gap_result = 4;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaPerfChecker::get_expect_gap sp=%0d d_mode=%0d b_reuse=%0d ret=%0d", sp, d_mode, b_reuse, expected_issue_gap_result), UVM_LOW)
            return expected_issue_gap_result;
        end
    endfunction

    function void observe_uop_issue(
        input int qid,
        input bit is_dummy,
        input bit           sp = 1'b0,
        input psceUmmaDmode d_mode = pscvDmode4x1,
        input bit           b_reuse = 1'b0,
        input int           pc = -1,
        input bit           is_last = 1'b0
    );
        longint unsigned interval;

        if (!enabled) return;
        if (is_dummy) return;
        // Per-QPPU measurement window: wait until the last UOP (is_last=1)
        // of the first instruction on this QPPU has been issued. That
        // is_last UOP itself is excluded. The window is never reset, so
        // other PCs interleaved into the stream are still measured.
        if (!meas_started[qid]) begin
            if (is_last) begin
                meas_started[qid] = 1'b1;
                `uvm_info("UMMA PERF CHECKER",
                    $sformatf("qppu%0d first instruction last uop at pc %0d cycle %0d; perf measurement starts after it",
                              qid, pc, current_cycle),
                    UVM_LOW)
            end
            return;
        end

        expect_gap = get_expect_gap(sp, d_mode, b_reuse);

        // Consecutive measured UOPs must be exactly expect_gap apart: the
        // interval between two adjacent uops is checked for EQUALITY, both
        // too-fast (< expect_gap) and too-slow (> expect_gap) are errors.

        if (issue_seen[qid]) begin
            interval = current_cycle - last_issue_cycle[qid];
            if (interval != expect_gap) begin
                `uvm_error("UMMA PERF CHECKER",
                    $sformatf("qppu%0d uop issue interval %0d != expect_gap %0d cycles (d_mode=%s sp=%0d b_reuse=%0d). prev_cycle %0d, curr_cycle %0d",
                              qid, interval, expect_gap, d_mode.name(), sp, b_reuse,
                              last_issue_cycle[qid], current_cycle))
            end
        end

        // Keep one continuous measured window from the first measured UOP
        // through every later UOP, including interleaved PCs.
        if (!burst_seen[qid]) begin
            burst_seen[qid]        = 1'b1;
            first_issue_cycle[qid] = current_cycle;
            `uvm_info("UMMA PERF CHECKER",
                $sformatf("qppu%0d perf measurement starts at pc %0d cycle %0d", qid, pc, current_cycle),
                UVM_LOW)
        end
        total_uop_cnt[qid]++;
        total_expect_span[qid] += expect_gap;

        issue_seen[qid]       = 1'b1;
        last_issue_cycle[qid] = current_cycle;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaPerfChecker::observe_uop_issue qid=%0d is_dummy=%0d sp=%0d d_mode=%0d b_reuse=%0d exit=fallthrough", qid, is_dummy, sp, d_mode, b_reuse), UVM_LOW)
    endfunction

    // Whole-test throughput check. Called once at the end of simulation.
    // The span between the first and last measured uop of a QPPU must not
    // exceed the cumulative expected span (sum of each uop's expect_gap).
    // Measured UOPs start after the first instruction's is_last UOP.
    function void check_whole_test_throughput();
        if (!enabled) 
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaPerfChecker::check_whole_test_throughput exit=return_void"), UVM_LOW)
            return;
        end
        for (int qid = 0; qid < 4; qid++) begin
            longint unsigned span;
            longint unsigned expect_span;
            if (!burst_seen[qid]) continue;
            span        = last_issue_cycle[qid] - first_issue_cycle[qid];
            // Preserve the cumulative per-UOP bound, but include only
            // measured UOPs. The whole test's first instruction contributes
            // nothing; the second and every later instruction are included.
            expect_span = total_expect_span[qid];
            `uvm_info("UMMA PERF CHECKER",
                $sformatf("qppu%0d measured span %0d cycles, uop_cnt %0d, expect_span %0d (cumulative expect_gap)",
                          qid, span, total_uop_cnt[qid], expect_span), UVM_LOW)
            if (span > expect_span) begin
                `uvm_error("UMMA PERF CHECKER",
                    $sformatf("qppu%0d issued %0d uops over %0d cycles, exceeding the %0d-cycle cumulative expect_gap bound",
                              qid, total_uop_cnt[qid], span, expect_span))
            end
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaPerfChecker::check_whole_test_throughput exit=fallthrough"), UVM_LOW)
    endfunction

    // UNUSED: never called. Per-QPPU interval state is intentionally never
    // reset; the whole-test span accumulates from first to last uop. Kept
    // for reference only.
    function void reset_qppu(input int qid);
        if (!enabled) 
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaPerfChecker::reset_qppu qid=%0d exit=return_void", qid), UVM_LOW)
            return;
        end
        issue_seen[qid]       = 1'b0;
        last_issue_cycle[qid] = 0;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaPerfChecker::reset_qppu qid=%0d exit=fallthrough", qid), UVM_LOW)
    endfunction

    function void check_phase();
        if (!enabled) 
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaPerfChecker::check_phase exit=return_void"), UVM_LOW)
            return;
        end
        check_whole_test_throughput();
        `uvm_info("UMMA PERF CHECKER",
            $sformatf("Perf check complete. Last cycle %0d. Issue seen: q0=%0d q1=%0d q2=%0d q3=%0d",
                      current_cycle,
                      issue_seen[0], issue_seen[1],
                      issue_seen[2], issue_seen[3]),
            UVM_LOW)
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaPerfChecker::check_phase exit=fallthrough"), UVM_LOW)
    endfunction

endclass


// ------------------------------------------------------------
// UMMA Performance Analyzer (statistics only, no checking)
//
// Measures UMMA execution efficiency per instruction and for the
// whole test, and writes CSV rows to ppu_mma_perf_report.csv in
// the simulation run directory. The first analyzer clears any prior report
// once per simulation process, even when reporting is disabled. When enabled,
// it writes one header and each checker appends its own rows, tagged ppu_side.
//
// Gated only by the plusarg UmmaPerfReport_on (default 0 = off):
// the tdef base tests psc_umma_perf_report_base (dut_mma) and
// psc_umma_ctrl_top_perf_report_base (dut_dppu_2ppu) turn it on.
// No mode special-casing: both topologies report when enabled.
//
//   uop_cnt   non-dummy UOPs issued to the four QPPUs of this PPU
//   valid_cyc uop_cnt * 4: one QPPU consumes one UOP in 4 cycles
//             (UMMA-UOP-001)
//   total_cyc instruction window, first non-dummy UOP issue cycle
//             through the last UOP done cycle (inclusive); a still
//             running instruction runs to the current cycle
//             (done=0 marks it)
//   eff_ratio valid_cyc / total_cyc. Aggregate QPPU busy fraction:
//             up to 4.0 when all four QPPUs issue every 4 cycles.
//
// K is not encoded in the instruction. It is derived from the fixed
// per-UOP B payload, 256B dense / 512B sparse over n=8 columns
// (UMMA-UOP-003, DESIGN-B0928): K = (sp ? 512 : 256) / elem_bits.
// ------------------------------------------------------------
class pscUmmaPerfAnalyzer;

    typedef struct {
        int              pc;
        int              wg_cnt;
        int              sp;
        bit              ws;
        bit [2:0]        kind;
        int              m_size;
        int              n;
        longint unsigned uop_cnt;
        longint unsigned first_issue_cyc;
        longint unsigned last_done_cyc;
        bit              done;
    } pscsPerfRow;

    bit              enabled;
    // Shared by all checker instances within this simulation process. The
    // first constructor resets the file, so the second PPU never truncates
    // rows already belonging to this run. A new simulation resets these bits.
    static bit report_init_attempted = 1'b0;
    static bit report_file_ready = 1'b0;
    // L1 return-data organization captured at construction from the
    // +L1_128B global plusarg (1 = shared 128B port with A/B done
    // round-robin arbitration, 0 = same-cycle A/B returns).  Recorded in
    // every CSV row so perf_experiment on/off configurations can be
    // separated in the report.
    bit              l1_128b;
    longint unsigned current_cycle;
    bit              any_issue_seen;
    bit              any_done_seen;
    longint unsigned first_issue_cyc_global;
    longint unsigned last_done_cyc_global;
    pscsPerfRow      rows[int];
    int              order_q[$];

    function new();
        int tmp;
        tmp     = 0;
        enabled = 1'b0;
        if ($value$plusargs("UmmaPerfReport_on=%d", tmp)) begin
            enabled = (tmp != 0) ? 1'b1 : 1'b0;
        end
        // Mirror the L1 return-data organization config (+L1_128B,
        // default 1) into every perf report row.
        l1_128b = 1'b1;
        if ($value$plusargs("L1_128B=%d", tmp)) begin
            l1_128b = (tmp != 0) ? 1'b1 : 1'b0;
        end
        current_cycle          = 0;
        any_issue_seen         = 1'b0;
        any_done_seen          = 1'b0;
        first_issue_cyc_global = 0;
        last_done_cyc_global   = 0;
        // Clear previous-run contents at startup, including when disabled.
        // A disabled run leaves an empty file and never emits report rows.
        prepare_report_file();
        if (enabled) begin
            `uvm_info("UMMA PERF ANALYZER",
                "UMMA perf analyzer enabled (+UmmaPerfReport_on=1): writes ppu_mma_perf_report.csv",
                UVM_LOW)
        end
    endfunction

    // Exactly one truncate per process, independent of the number of PPUs.
    // Opening in write mode creates the file or removes its old contents;
    // unlike opening a missing file in read mode, it does not probe existence.
    function void prepare_report_file();
        int fd;
        if (report_init_attempted) return;
        report_init_attempted = 1'b1;
        fd = $fopen("ppu_mma_perf_report.csv", "w");
        if (fd == 0) begin
            `uvm_warning("UMMA PERF ANALYZER",
                "Cannot reset ppu_mma_perf_report.csv; perf report skipped")
            return;
        end
        if (enabled) begin
            $fdisplay(fd, "section,pc,N,dense,kind,K,wg,M,ws,uop_cnt,valid_cyc,total_cyc,eff_ratio,done,L1_128B");
        end
        $fclose(fd);
        report_file_ready = 1'b1;
    endfunction

    function void tick();
        if (!enabled) begin
            return;
        end
        current_cycle++;
    endfunction

    function int get_elem_bits(input bit [2:0] kind);
        case (kind)
            3'h0:    return 16; // f16
            3'h1:    return 32; // tf32
            3'h2:    return 8;  // i8
            3'h3,
            3'h4:    return 8;  // f8f6f4 / mxf8f6f4
            3'h5:    return 4;  // mxf4
            default: return 16;
        endcase
    endfunction

    function int get_k_value(input bit sp, input bit [2:0] kind);
        int elem_bits;
        elem_bits = get_elem_bits(kind);
        if (elem_bits == 0) begin
            return 0;
        end
        return (sp ? 512 : 256) / elem_bits;
    endfunction

    function string get_kind_name(input bit [2:0] kind);
        case (kind)
            3'h0:    return "f16";
            3'h1:    return "tf32";
            3'h2:    return "i8";
            3'h3:    return "f8f6f4";
            3'h4:    return "mxf8f6f4";
            3'h5:    return "mxf4";
            default: return "unk";
        endcase
    endfunction

    function int get_inst_m_value(input bit [2:0] kind, input int m_size);
        if (kind inside {3'h4, 3'h5}) begin
            return m_size << 7;
        end
        return m_size << 5;
    endfunction

    function void observe_instruction(
        input int       pc,
        input bit       wg_cnt,
        input bit       sp,
        input bit       ws,
        input bit [2:0] kind,
        input int       m_size,
        input int       n
    );
        if (!enabled) begin
            return;
        end
        if (rows.exists(pc)) begin
            return;
        end
        rows[pc].pc              = pc;
        rows[pc].wg_cnt          = int'(wg_cnt);
        rows[pc].sp              = int'(sp);
        rows[pc].ws              = ws;
        rows[pc].kind            = kind;
        rows[pc].m_size          = m_size;
        rows[pc].n               = n;
        rows[pc].uop_cnt         = 0;
        rows[pc].first_issue_cyc = 0;
        rows[pc].last_done_cyc   = 0;
        rows[pc].done            = 1'b0;
        order_q.push_back(pc);
    endfunction

    function void observe_uop_issue(input int pc);
        if (!enabled) begin
            return;
        end
        if (!rows.exists(pc)) begin
            return;
        end
        rows[pc].uop_cnt++;
        if (rows[pc].uop_cnt == 1) begin
            rows[pc].first_issue_cyc = current_cycle;
        end
        if (!any_issue_seen) begin
            any_issue_seen         = 1'b1;
            first_issue_cyc_global = current_cycle;
        end
    endfunction

    function void observe_instr_complete(input int pc);
        if (!enabled) begin
            return;
        end
        if (!rows.exists(pc)) begin
            return;
        end
        rows[pc].done          = 1'b1;
        rows[pc].last_done_cyc = current_cycle;
        any_done_seen          = 1'b1;
        last_done_cyc_global   = current_cycle;
    endfunction

    // Append rows for this checker to the report initialized once at startup.
    // Both PPUs in this process share the same header and current-run file.
    function void report(input int ppu_side);
        int fd;
        string fname;
        longint unsigned total_uops;
        longint unsigned umma_span;
        real ratio;

        if (!enabled) begin
            return;
        end

        // Do not append to a stale report if startup truncation failed.
        if (!report_file_ready) return;
        fname = "ppu_mma_perf_report.csv";
        fd = $fopen(fname, "a");
        if (fd == 0) begin
            `uvm_warning("UMMA PERF ANALYZER",
                "Cannot open ppu_mma_perf_report.csv for append; perf report skipped")
            return;
        end

        total_uops = 0;
        foreach (order_q[i]) begin
            int pc;
            longint unsigned total_cyc;
            pc = order_q[i];
            if (rows[pc].done) begin
                total_cyc = rows[pc].last_done_cyc - rows[pc].first_issue_cyc - 1;
            end
            else if (rows[pc].uop_cnt > 0) begin
                total_cyc = current_cycle - rows[pc].first_issue_cyc - 1 ;
            end
            else begin
                total_cyc = 0;
            end
            ratio = (total_cyc != 0) ?
                (real'(rows[pc].uop_cnt * 4) / real'(total_cyc)) : 0.0;
            $fdisplay(fd, "ppu%0d,%0d,%0d,%s,%s,%0d,%s,%0d,%0d,%0d,%0d,%0d,%0.4f,%0d,%0d",
                      ppu_side,
                      pc,
                      rows[pc].n,
                      rows[pc].sp ? "sparse" : "dense",
                      get_kind_name(rows[pc].kind),
                      get_k_value(rows[pc].sp, rows[pc].kind),
                      rows[pc].wg_cnt ? "2wg" : "1wg",
                      get_inst_m_value(rows[pc].kind, rows[pc].m_size),
                      rows[pc].ws,
                      rows[pc].uop_cnt,
                      rows[pc].uop_cnt * 4,
                      total_cyc,
                      ratio,
                      rows[pc].done,
                      l1_128b);
            total_uops += rows[pc].uop_cnt;
        end

        // Whole-test row: empty per-instruction cells, aggregates only.
        umma_span = (any_issue_seen && any_done_seen) ?
            (last_done_cyc_global - first_issue_cyc_global + 1) : 0;
        ratio = (umma_span != 0) ?
            (real'(total_uops * 4) / real'(umma_span)) : 0.0;
        $fdisplay(fd, "ppu%0d SUMMARY,,%0d instrs,,,,,,,,%0d,%0d,%0d,%0.4f,,%0d",
                  ppu_side, order_q.size(), total_uops, total_uops * 4,
                  umma_span, ratio, l1_128b);
        $fclose(fd);

        `uvm_info("UMMA PERF ANALYZER",
            $sformatf("Perf analysis appended to %s (ppu_side=%0d, instrs=%0d, total_uops=%0d, sim_cycles=%0d)",
                      fname, ppu_side, order_q.size(), total_uops, current_cycle),
            UVM_LOW)
    endfunction

endclass


class pscUmmaChecker extends uvm_scoreboard;

    `uvm_component_utils(pscUmmaChecker)

    uvm_analysis_imp_newInstr2ppumma_req_if
        #(pscUmmaTran, pscUmmaChecker) newInstr2ppumma_imp;

    uvm_analysis_imp_ppumma2qppumma_0_req_if
        #(pscQppuMmaTran, pscUmmaChecker) ppumma2qppumma_0_imp;

    uvm_analysis_imp_ppumma2qppumma_1_req_if
        #(pscQppuMmaTran, pscUmmaChecker) ppumma2qppumma_1_imp;

    uvm_analysis_imp_ppumma2qppumma_2_req_if
        #(pscQppuMmaTran, pscUmmaChecker) ppumma2qppumma_2_imp;

    uvm_analysis_imp_ppumma2qppumma_3_req_if
        #(pscQppuMmaTran, pscUmmaChecker) ppumma2qppumma_3_imp;

    uvm_analysis_imp_ppumma2l1_req_if
        #(pscL1lstxTran, pscUmmaChecker) ppumma2l1_imp;

    uvm_analysis_imp_rm2ppumma_req_if
        #(pscPpusRmTran, pscUmmaChecker) rm2ppumma_imp;

    pscConfig m_config;

    // Which PPU's mma-side interface group this checker samples:
    // 0 = PPU0 (mma2l1_vif / psd2mma_vif / qppu_mma_{0..3}_vif),
    // 1 = PPU1 (m_config.pscMma2L1_1_vif / pscPsd2Mma_1_vif /
    //            pscQppuMma_1_{0..3}_vif, filled by set_vif_ppu1).
    // In dut_dppu_2ppu mode the two checkers must not share one group:
    // each checker registers umma_trace only from its own PPU's monitor
    // feed, so sampling the peer's streams dereferences missing keys
    // (NOA) and fires false entry_id_check errors. Set by the env before
    // connect_phase; 0 keeps dut_mma-mode behavior unchanged.
    bit ppu_side;
    // Resolved per-instance handles, bound in connect_phase from the
    // ppu_side-selected m_config group. All checking code uses these.
    // Every handle below is required and fatal-checked in connect_phase;
    // there is no optional/null vif in this checker.
    virtual pscMma2L1If    mma2l1_vif;
    virtual pscPsd2mmaIf   psd2mma_vif;
    virtual pscQppu2MmaIf#(0) qppu_mma_0_vif;
    virtual pscQppu2MmaIf#(1) qppu_mma_1_vif;
    virtual pscQppu2MmaIf#(2) qppu_mma_2_vif;
    virtual pscQppu2MmaIf#(3) qppu_mma_3_vif;

    // Checker PPU identity, injected by the env at instantiation:
    //  - dut_mma mode: env copies m_config.ppu_id (the +ppu_id plusarg the
    //    bench models, since dut_mma's RTL ppu_id port is unconnected);
    //  - dut_dppu_2ppu mode: topology wins - env sets 0 on the main checker
    //    (samples u_ppu0) and 1 on m_umma_checker_1 (samples u_ppu1); the
    //    +ppu_id plusarg only selects the stimulus target and must not
    //    redefine a checker's identity.
    // Default 0 keeps the pre-2PPU behavior if the env ever forgets to set it.
    int my_ppu_id = 0;

    // Instruction dependency model based on MMA CTRL Checker algorithm.
    pscUmmaInstDepChecker inst_dep_checker;
    pscUmmaBBufferChecker b_buffer_checker;
    pscUmmaPerfChecker    perf_checker;
    pscUmmaPerfAnalyzer   perf_analyzer;

    // ------------------------------------------------------------
    // Queues and traces
    // ------------------------------------------------------------
    pscUmmaTran psd2ppumma_q[bit][$];

    // Actual RTL PPU->QPPU monitor transactions, indexed by qid/trans_type.
    // This is not a golden queue and must never be used as the expected side
    // of a packet comparison against the same RTL interface.
    pscQppuMmaTran ppumma2qppumma_q[psctQppuId][psceQppuMmaTransType][$];

    // UOPs that have been issued to each QPPU and are waiting for qppu done.
    pscQppuMmaTran qppu_uop_inflight_q[psctQppuId][$];

    // One B-data packet carries 128B. Count actual valid monitor requests
    // independently per QPPU, including the request with last=1.
    // A dense UOP needs 2 packets; a sparse UOP needs 4. These are B-buffer
    // output packets, not LS allocations, so B reuse does not skip this check.
    int b_req_data_count[4];
    int b_req_data_group_pc[4];
    int b_req_data_expected_count[4];
    bit b_req_data_group_context_valid[4];

    // UOP issue interval check. For the same QPPU, after one uop is
    // observed, the next uop can be issued only at cycle +4 or later.
    longint unsigned uop_issue_cycle;
    bit              qppu_last_uop_issue_vld[4];
    longint unsigned qppu_last_uop_issue_cycle[4];

    // The MBSHIFT request is broadcast. Run instruction-level dependency
    // checks on the first observed QPPU valid, rather than assuming qppu0 is
    // always the first/only representative.
    bit mbshift_dep_check_done[bit][int];

    // client, set_id
    // For A: set_id is A set 0/1.
    // For LDLSTMB/B: use m_item.set_id if valid; otherwise use 0 by convention.
    pscL1lstxTran ppumma2l1_last_req_q[umma_client_enum_t][bit][$];

    // Golden LDLSTMB L1 request tracking, indexed by dynamic instruction PC.
    // RTL permits multiple LDLSTMB instructions in flight and their L1 requests
    // may be interleaved. Each active instruction therefore owns an independent
    // expected-beat queue and completion state.
    //
    // This relies on the checker's current invariant that an active umma_trace
    // has a unique PC. Supporting two simultaneous dynamic instances of the same
    // PC requires a real transaction/order tag instead of PC as the key.
    pscL1lstxTran golden_ldlstmb_l1_req_q[int][$];
    bit [3:0]     ldlstmb_qppu_served_mask[int];
    int           ldlstmb_golden_beats_remaining[int];

    // All MMA2L1 requests go through this queue for B2B client-switch check.
    pscL1lstxTran ppumma2l1_b2b_chk_q[$];

    // LS A set generation survives data completion and instruction done;
    // only the PPU->CBData availability pulse releases it. A requests may
    // be observed before that pulse and are queued without being rejected.
    bit l1_a_set_owner_valid[2];
    int l1_a_set_owner_pc[2];
    bit l1_a_set_available_credit[2];
    bit l1_a_set_users[2][int];
    pscL1lstxTran l1_a_pending_owner_q[2][$];
    bit l1_a_req_seen[int];
    bit l1_a_pending_done[int];
    // Separate data-return state: cleared at rd_done, not set release.
    bit l1_a_set_active[2];
    int l1_a_set_active_pc[2];
    int l1_a_set_active_entry_id[2];

    // PPU-level resource manager for SFB/B
    pscUmmaRsrcTrace ppu_rsrc_manage[psceQppuMmaTransType];

    // Per-QPPU resource manager for A/SFA/Meta
    pscUmmaRsrcTrace qppu_rsrc_manage[psctQppuId][psceQppuMmaTransType];

    // Per instruction trace, key = pc
    pscUmmaInstrInfo umma_trace[int];

    // 2WG forwarding expectations come only from arv observed on this PPU.
    // Retain the consumed marker so held arv_valid cannot re-arm a match.
    typedef logic [47:0] psctTembarForwardPc;
    dppu_mma2ppu_mma_tcmbar_info_t tcmbar_arv_by_pc[psctTembarForwardPc];
    bit tcmbar_forwarded_by_pc[psctTembarForwardPc];

    // ------------------------------------------------------------
    // GAC ls_vbase golden table, per local_bwg_id
    //
    // ppu_mma looks up an instruction's ls_vbase from its own per-bwg
    // table (gc_ppu_mma_ls_vbase_table), populated by the GAC assign
    // beat and torn down by the release beat. Neither the instruction
    // payload/common pkt nor the DPPU TCMBAR arv beat carries ls_vbase,
    // so every ls_vbase comparison here must resolve it from this
    // mirror table. Sampled from THIS checker's own GAC vif (ppu_side
    // selects the instance). A miss is a hard error where the table is
    // authoritative; other call sites pass a fallback.
    // ------------------------------------------------------------
    bit [11:0] gac_ls_vbase_q[bit [8:0]];
    virtual pscGac2MmaIf gac2mma_vif;

    // ------------------------------------------------------------
    // umma_instr_valid sequence monitor (A/Meta/SFA keep-reuse legality)
    //
    // RTL judges an A/Meta/SFA reuse hit at instruction-accept time against
    // the immediately preceding accepted instruction in the same wg stream
    // (umma_inst_reuse_reg flop): a_reuse & prev.a_keep & equal
    // {m_size, bs, sparse, wg_cnt, d_mode}. This monitor records that
    // sequence and, when an instruction leaves the entry table, verifies
    // every needed A/Meta/SFA source for which no src read req was observed
    // is covered by a legal reuse against its predecessor.
    // ------------------------------------------------------------
    typedef struct {
        int pc;
        bit wg_cnt;
        bit keep;      // a_keep
        bit reuse;     // a_reuse
        int m_size;
        bit [1:0] bs;
        bit sp;
        int d_mode;
        // A-reuse identity: two instructions can share a kept A set only
        // when they also agree on these routing/geometry bits.
        bit ppu_id;
        bit [3:0] qppu_id;
        bit [3:0] group_number;
        bit aloc;
        bit is_half;         // 4x1-H datapath (M/ws/sp derived)
        bit lane_id_is_16;   // d_mb_addr[20:16] == 16
        bit a_req_sent;
        bit meta_req_sent;
        bit sfa_req_sent;
        bit checked;
        bit[31:0] d_mb_addr;

    } pscsUmmaSeqEntry;
    pscsUmmaSeqEntry umma_seq_q[$];   // global umma_instr_valid acceptance order

    // Entry table mapping. Share the count/ID width with InstrInfo so its
    // ref occupancy argument has exactly the same five-bit type.

    bit [`UMMA_ENTRY_NUM-1:0] entry_vld_vec;
    int       entry2pc[`UMMA_ENTRY_NUM];
    bit       entry2pc_vld[`UMMA_ENTRY_NUM];


    //a//
    bit [1:0] rsrc_age;

    // Entry clear signals from uop_issue_ctrl drive entry deallocation
    // directly, replacing the former 2-flop umma_instr_valid pipeline.
    bit available_pulse[2];
    bit available_pulse_d[2];
    bit available_pulse_raw[2];
    // ------------------------------------------------------------
    // Externs
    // ------------------------------------------------------------

    extern function new(string name, uvm_component parent);
    extern virtual function void build_phase(uvm_phase phase);
    extern virtual function void connect_phase(uvm_phase phase);
    extern virtual function void check_phase(uvm_phase phase);
    extern virtual task main_phase(uvm_phase phase);

    extern function void print_error(string task_name, string s, input string caller_file = "", input int caller_line = 0);
    extern function void print_pass(string task_name, string s, input string caller_file = "", input int caller_line = 0);

    extern function pscsUmmaRsrcInstrInfo make_rsrc_instr_info(
        input int pc
    );

    // umma_instr_valid sequence monitor for A/Meta/SFA keep-reuse legality
    extern function void seq_monitor_record(input int pc);
    extern function bit a_reuse_accept_ready(
        input int pc,
        input int qid,
        input int issue_set_id
    );
    extern function void seq_monitor_mark_req(
        input psceQppuMmaTransType rsrc_type,
        input int                  pc
    );
    extern function void seq_monitor_check(input int pc);
    extern function bit seq_monitor_reuse_ok(
        input pscsUmmaSeqEntry curr,
        input pscsUmmaSeqEntry prev
    );
    // Compare the RTL A-reuse verdict (umma_instr_a_reuse_hit, sampled on the
    // umma_instr_valid accept cycle) against the bench prediction from the
    // adjacency predicate. Reports a UVM_ERROR on any disagreement.
    extern function void a_reuse_check(input int pc);

    extern virtual function void write_newInstr2ppumma_req_if(pscUmmaTran m_item);
    extern function void gen_golden_ldlstmb_l1_req(pscUmmaTran req);
    // GAC ls_vbase table mirror (per local_bwg_id) + lookup helper.
    extern function bit [11:0] gac_ls_vbase_lookup(
        input bit [8:0] local_bwg_id,
        input bit [11:0] fallback
    );
    extern task gac_ls_vbase_table_sample();
    extern function void observe_2wg_tcmbar_arv(
        input bit arv_valid,
        input dppu_mma2ppu_mma_tcmbar_info_t arv_info
    );
    extern function void check_2wg_tembar_forward(
        input ppu2cbctrl_tembar_req_t req_pkt,
        input psctTembarForwardPc req_pc
    );
    extern function void check_tembar_pkt_compare(
        input bit                      req_valid,
        input ppu2cbctrl_tembar_req_t  req_pkt,
        input psctTembarForwardPc       req_pc_plus_one
    );
    extern function void handle_mbshift_pkt(
        input psctQppuId qppu_id,
        input bit        valid
    );
    extern virtual function void write_ppumma2qppumma_0_req_if(pscQppuMmaTran m_item);
    extern virtual function void write_ppumma2qppumma_1_req_if(pscQppuMmaTran m_item);
    extern virtual function void write_ppumma2qppumma_2_req_if(pscQppuMmaTran m_item);
    extern virtual function void write_ppumma2qppumma_3_req_if(pscQppuMmaTran m_item);
    extern virtual function void  write_ppumma2l1_req_if(pscL1lstxTran m_item);
    extern virtual function void write_rm2ppumma_req_if(pscPpusRmTran m_item);

    extern function void check_b_req_data_count(
        input int qid,
        input int pc,
        input bit last
    );

    extern function void per_ppumma2qppumma_task(
        psctQppuId qppu_id,
        pscQppuMmaTran m_item
    );

    extern task entry_id_check();
    extern task entry_clear_check();
    extern task mma2l1_a_available_check(bit set_id);
    extern function bit [3:0] get_golden_ldlstmb_l1_qppu_mask(pscUmmaTran req, bit[3:0] qppu_mask);
    extern function void mark_a_set_write_done_all_qppu(
        input bit          set_id,
        input pscL1lstxTran a_req
    );

    extern function void allocate_l1_a_set_resource(
        input bit          set_id,
        input pscL1lstxTran a_req
    );

    extern function void handle_inst_dep_events(
        input int qid,
        input bit mbshift_valid,
        input bit mbshift_wg_cnt,
        input int mbshift_group_id,
        input bit [31:0] mbshift_mb_address,
        input int mbshift_pc,
        input bit mbshift_done,
        input bit mbshift_done_wg_cnt,
        input int mbshift_done_group_id,
        input bit ldlstmb_done,
        input bit ldlstmb_done_wg_cnt,
        input int ldlstmb_done_group_id
    );

    extern function void check_one_qppu_chkdep(
        input int qid,
        input bit one_wg_valid,
        input bit one_wg_taken,
        input bit one_wg_client,
        input bit two_wg_valid,
        input bit two_wg_taken,
        input bit two_wg_client
    );

    extern function void handle_src_req_taken(
        input int                  qid,
        input psceQppuMmaTransType rsrc_type,
        input bit                  valid,
        input bit                  taken,
        input int                  entry_id,
        input int                  set_id = -1,
        input bit [31:0]           mb_address = '0
    );

    extern function void handle_src_rd_done(
        input int                  qid,
        input psceQppuMmaTransType rsrc_type,
        input bit                  done,
        input int                  entry_id,
        input int                  set_id = -1
    );

    extern function void handle_uop_issue(
        input int                 qid,
        input bit                 valid,
        input ppu2qppu_req_uop_t  uop_pkt,
        input bit[6:0]           uop_idx,
        input logic              b_req_data_valid
    );

    extern function void handle_uop_done(
        input int qid,
        input bit done,
        input bit is_last,
        input bit done_wg_cnt
    );

    // Early uop done from uop_issue_ctrl (e3): RTL release observation ONLY.
    // These five signals (umma_qppu_<qid>_uop_done / uop_is_last /
    // uop_wg_cnt / uop_PC_plus_one / uop_id) are used solely to release
    // resources: A/SFA/META/SFB release when all QPPUs' early dones are
    // observed. The release coordinates are derived from the golden geometry
    // keyed by (uop_PC_plus_one, uop_id), the same ordinal make_uop_golden
    // uses at issue time; no checking, no inflight-queue coupling, and the
    // qppu return path (handle_uop_done) stays fully independent.
    extern function void handle_uop_release_done(
        input int         qid,
        input bit         done,
        input bit         is_last,
        input bit         done_wg_cnt,
        input logic [47:0] uop_pc,
        input logic [5:0]  uop_id
    );

    extern function void release_entry_id(
        input int entry_id,
        input int pc
    );

    extern function void release_umma_resources(
        input int pc
    );

    extern function bit check_uop_src_ready_or_reuse(
        input int                 qid,
        input int                 pc,
        input ppu2qppu_req_uop_t  uop_pkt
    );

    extern function bit compare_qppu_src_req(
        input int                  qid,
        input psceQppuMmaTransType rsrc_type,
        input pscQppuMmaTran       actual_tran
    );

    extern task src_read_check(
        psctQppuId             qid,
        psceQppuMmaTransType   rsrc_type
    );

    extern function int mma2l1_b2b_cal(
        input umma_client_enum_t client,
        input bit                trans_en,
        input bit [1:0]          data_type,
        input bit                sp
    );

    extern task mma2l1_b2b_check();

endclass


function pscUmmaChecker::new(string name, uvm_component parent);

    super.new(name, parent);

    rm2ppumma_imp        = new("rm2ppumma_imp", this);
    newInstr2ppumma_imp  = new("newInstr2ppumma_imp", this);
    ppumma2qppumma_0_imp = new("ppumma2qppumma_0_imp", this);
    ppumma2qppumma_1_imp = new("ppumma2qppumma_1_imp", this);
    ppumma2qppumma_2_imp = new("ppumma2qppumma_2_imp", this);
    ppumma2qppumma_3_imp = new("ppumma2qppumma_3_imp", this);
    ppumma2l1_imp        = new("ppumma2l1_imp", this);

    entry_vld_vec = '0;

    inst_dep_checker = new("inst_dep_checker");
    b_buffer_checker = new("b_buffer_checker");
    perf_checker     = new();
    perf_analyzer    = new();

    for (int i = 0; i < `UMMA_ENTRY_NUM; i++) begin
        entry2pc[i]     = 0;
        entry2pc_vld[i] = 1'b0;
    end

    uop_issue_cycle = 0;
    for (int qid = 0; qid < 4; qid++) begin
        qppu_last_uop_issue_vld[qid]   = 1'b0;
        qppu_last_uop_issue_cycle[qid] = 0;
        b_req_data_count[qid]               = 0;
        b_req_data_group_pc[qid]            = -1;
        b_req_data_expected_count[qid]      = 0;
        b_req_data_group_context_valid[qid] = 1'b0;
    end

    umma_seq_q.delete();

    for (int set_id = 0; set_id < 2; set_id++) begin
        l1_a_set_active[set_id]          = 1'b0;
        l1_a_set_active_pc[set_id]       = -1;
        l1_a_set_active_entry_id[set_id] = -1;
        l1_a_set_owner_valid[set_id]      = 1'b0;
        l1_a_set_owner_pc[set_id]         = -1;
        l1_a_set_available_credit[set_id] = 1'b0;
        l1_a_set_users[set_id].delete();
        l1_a_pending_owner_q[set_id].delete();
        `uvm_info("L1_A_STATE",
            $sformatf("reset: set %0d owner_valid=0 active=0 owner_pc=-1 active_pc=-1 active_entry=-1",
                      set_id), UVM_LOW)
    end

    // PPU-level resource managers
    for (psceQppuMmaTransType t = pscvUop; ; t = t.next()) begin
        ppu_rsrc_manage[t] = new($sformatf("ppu_rsrc_manage_%s", t.name()));
        ppu_rsrc_manage[t].rsrc_type = t;

        if (t == pscvLdlstmbChekDep) begin
            break;
        end
    end

    // Per-QPPU resource managers
    for (int qid = 0; qid < 4; qid++) begin
        for (psceQppuMmaTransType t = pscvUop; ; t = t.next()) begin
            qppu_rsrc_manage[qid][t] =
                new($sformatf("qppu_rsrc_manage_q%0d_%s", qid, t.name()));
            qppu_rsrc_manage[qid][t].rsrc_type = t;

            if (t == pscvLdlstmbChekDep) begin
                break;
            end
        end
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::new name=%s parent_null=%0b exit=fallthrough", name, (parent == null)), UVM_LOW)
endfunction


function void pscUmmaChecker::build_phase(uvm_phase phase);
    super.build_phase(phase);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::build_phase phase_null=%0b exit=fallthrough", (phase == null)), UVM_LOW)
endfunction


// Bind the per-instance mma-side vif group. ppu_side selects PPU0's
// (m_config.psc*_vif) or PPU1's (m_config.psc*_1_vif) interfaces; the
// env sets ppu_side on m_umma_checker_1 before this phase runs. dut_mma
// mode (ppu_side=0) reads exactly the fields it always read.
function void pscUmmaChecker::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (ppu_side) begin
        mma2l1_vif     = m_config.pscMma2L1_1_vif;
        psd2mma_vif    = m_config.pscPsd2Mma_1_vif;
        qppu_mma_0_vif = m_config.pscQppuMma_1_0_vif;
        qppu_mma_1_vif = m_config.pscQppuMma_1_1_vif;
        qppu_mma_2_vif = m_config.pscQppuMma_1_2_vif;
        qppu_mma_3_vif = m_config.pscQppuMma_1_3_vif;
        gac2mma_vif    = m_config.pscGac2Mma_1_vif;
    end
    else begin
        mma2l1_vif     = m_config.pscMma2L1_vif;
        psd2mma_vif    = m_config.pscPsd2Mma_vif;
        qppu_mma_0_vif = m_config.pscQppuMma_0_vif;
        qppu_mma_1_vif = m_config.pscQppuMma_1_vif;
        qppu_mma_2_vif = m_config.pscQppuMma_2_vif;
        qppu_mma_3_vif = m_config.pscQppuMma_3_vif;
        gac2mma_vif    = m_config.pscGac2Mma_vif;
    end

    // Fail fast: every handle this checker dereferences must be bound.
    // pscPpusDataIf is deliberately NOT required here (it only binds on
    // gc_ppu_share_control, which PPU1 does not have in dut_dppu_2ppu
    // mode) - the cycle loops clock on psd2mma_vif instead.
    if (mma2l1_vif == null || psd2mma_vif == null ||
        qppu_mma_0_vif == null || qppu_mma_1_vif == null ||
        qppu_mma_2_vif == null || qppu_mma_3_vif == null)
        `uvm_fatal("pscUmmaChecker",
            $sformatf("connect_phase: required vif missing (ppu_side=%0d) - set_vif_ppu%0d did not run",
                      ppu_side, ppu_side))
endfunction


function void pscUmmaChecker::check_phase(uvm_phase phase);
    foreach (golden_ldlstmb_l1_req_q[pc]) begin
        if (golden_ldlstmb_l1_req_q[pc].size() > 0) begin
            print_error("check_phase",
                $sformatf("LDLSTMB pc %0d has %0d golden L1 requests that were never matched",
                          pc, golden_ldlstmb_l1_req_q[pc].size()), `__FILE__, `__LINE__);
        end
    end
    foreach (ldlstmb_golden_beats_remaining[pc]) begin
        if (ldlstmb_golden_beats_remaining[pc] != 0) begin
            print_error("check_phase",
                $sformatf("LDLSTMB pc %0d is still active at end of test: served_mask %04b, beats_remaining %0d",
                          pc,
                          ldlstmb_qppu_served_mask.exists(pc) ?
                              ldlstmb_qppu_served_mask[pc] : 4'b0000,
                          ldlstmb_golden_beats_remaining[pc]), `__FILE__, `__LINE__);
        end
    end
    foreach (inst_dep_checker.mbshift_pending_q[key]) begin
        foreach (inst_dep_checker.mbshift_pending_q[key][i]) begin
            print_error("check_phase",
                $sformatf("MBSHIFT pc %0d order %0d was not completed: key 0x%0h issue_mask %04b done_mask %04b",
                          inst_dep_checker.mbshift_pending_q[key][i].pc,
                          inst_dep_checker.mbshift_pending_q[key][i].order_id,
                          key,
                          inst_dep_checker.mbshift_pending_q[key][i].issue_mask,
                          inst_dep_checker.mbshift_pending_q[key][i].done_mask), `__FILE__, `__LINE__);
        end
    end
    foreach (inst_dep_checker.ldlstmb_pending_q[key]) begin
        foreach (inst_dep_checker.ldlstmb_pending_q[key][i]) begin
            print_error("check_phase",
                $sformatf("LDLSTMB pc %0d order %0d was not completed: key 0x%0h issue_mask %04b done_mask %04b",
                          inst_dep_checker.ldlstmb_pending_q[key][i].pc,
                          inst_dep_checker.ldlstmb_pending_q[key][i].order_id,
                          key,
                          inst_dep_checker.ldlstmb_pending_q[key][i].issue_mask,
                          inst_dep_checker.ldlstmb_pending_q[key][i].done_mask), `__FILE__, `__LINE__);
        end
    end
    foreach (inst_dep_checker.chkdep_expected_q[wg]) begin
        foreach (inst_dep_checker.chkdep_expected_q[wg][qid]) begin
            if (inst_dep_checker.chkdep_expected_q[wg][qid].size() != 0) begin
                print_error("check_phase",
                    $sformatf("qppu%0d wg_cnt %0d has %0d unmatched MBSHIFT/LDLSTMB chkdep items",
                              qid,
                              wg,
                              inst_dep_checker.chkdep_expected_q[wg][qid].size()), `__FILE__, `__LINE__);
            end
        end
    end
    foreach (inst_dep_checker.tembar_pending_q[qppu, sg]) begin
        for (int i = 0; i < inst_dep_checker.tembar_pending_q[qppu][sg].size(); i++) begin
            psctUmmaTembarPending pending;
            pending = inst_dep_checker.tembar_pending_q[qppu][sg][i];
            print_error("check_phase",
                $sformatf(
                    "1WG TEMBAR pc %0d order %0d qppu %0d sg %0d not released: no matching req",
                    pending.pc, pending.order_id, qppu, sg), `__FILE__, `__LINE__);
        end
    end
    foreach (tcmbar_arv_by_pc[arv_pc]) begin
        if (!tcmbar_forwarded_by_pc[arv_pc]) begin
            print_error("check_phase",
                $sformatf("2WG TCMBAR arv pc 0x%0h on PPU%0d was not forwarded to CBCTRL",
                    arv_pc, my_ppu_id), `__FILE__, `__LINE__);
        end
    end
    foreach (umma_trace[pc]) begin
        string reasons[$];
        if (!umma_trace[pc].is_stage_complete(reasons)) begin
            foreach (reasons[i]) begin
                print_error("check_phase",
                    $sformatf("UMMA pc %0d: %s", pc, reasons[i]), `__FILE__, `__LINE__);
            end
        end
    end
    b_buffer_checker.check_phase();
    perf_checker.check_phase();
    perf_analyzer.report(ppu_side);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::check_phase phase_null=%0b exit=fallthrough", (phase == null)), UVM_LOW)
endfunction


function void pscUmmaChecker::print_error(string task_name, string s, input string caller_file, input int caller_line);
    uvm_report_error("UMMA CHECKER",
        $sformatf("[%s], %s", task_name, s), UVM_NONE, caller_file, caller_line);
endfunction


function void pscUmmaChecker::print_pass(string task_name, string s, input string caller_file, input int caller_line);
    uvm_report_info("UMMA CHECKER",
        $sformatf("[%s], %s", task_name, s),
        UVM_LOW, caller_file, caller_line);
endfunction


function pscsUmmaRsrcInstrInfo pscUmmaChecker::make_rsrc_instr_info(
    input int pc
);
    pscsUmmaRsrcInstrInfo instr_info;

    instr_info = '{default:0};

    if (!umma_trace.exists(pc)) begin
        print_error("make_rsrc_instr_info",
            $sformatf("Can not find umma_trace for pc %0d", pc), `__FILE__, `__LINE__);
        instr_info.pc = -1;
        begin
            pscsUmmaRsrcInstrInfo resource_instr_info_result;
            resource_instr_info_result = instr_info;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::make_rsrc_instr_info pc=%0d ret=%p", pc, resource_instr_info_result), UVM_LOW)
            return resource_instr_info_result;
        end
    end

    instr_info.pc        = pc;
    instr_info.wg_cnt    = umma_trace[pc].wg_cnt;
    instr_info.keep      = umma_trace[pc].a_keep;
    instr_info.reuse     = umma_trace[pc].a_reuse;
    instr_info.wg_id     = umma_trace[pc].wg_cnt;
    instr_info.d_mode    = umma_trace[pc].d_mode;
    instr_info.b_buf_sel = umma_trace[pc].b_buf_sel;
    instr_info.bs        = umma_trace[pc].bs;
    instr_info.m_size    = umma_trace[pc].m_size;
    instr_info.sp        = umma_trace[pc].sp;

    // Adjacent predecessor pc in the GLOBAL umma_instr_valid acceptance
    // order (RTL umma_inst_reuse_reg judges against the immediately
    // preceding accepted instruction regardless of wg stream).
    // Snapshot taken at acceptance time (seq_monitor_record); -1 for the
    // first accepted instruction.
    instr_info.prev_pc  = umma_trace[pc].prev_pc;

    // RTL A-reuse verdict sampled at instruction acceptance (entry_id_check).
    // AUTHORITATIVE hit/miss decision; consumers must not re-judge it.
    instr_info.rtl_a_reuse_hit = umma_trace[pc].rtl_a_reuse_hit;

    begin
        pscsUmmaRsrcInstrInfo resource_instr_info_result;
        resource_instr_info_result = instr_info;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::make_rsrc_instr_info pc=%0d ret=%p", pc, resource_instr_info_result), UVM_LOW)
        return resource_instr_info_result;
    end
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::make_rsrc_instr_info pc=%0d exit=fallthrough", pc), UVM_LOW)
endfunction

// ------------------------------------------------------------
// umma_instr_valid sequence monitor (A/Meta/SFA keep-reuse legality)
// ------------------------------------------------------------

// Called from entry_id_check() when umma_instr_valid is observed: appends the
// accepted instruction to its wg stream in acceptance order.
function void pscUmmaChecker::seq_monitor_record(input int pc);
    pscsUmmaSeqEntry e;

    if (!umma_trace.exists(pc)) begin
        print_error("seq_monitor_record",
            $sformatf("No umma_trace for pc %0d", pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_record pc=%0d exit=return_void", pc), UVM_LOW)
            return;
        end
    end

    e.pc           = pc;
    e.wg_cnt       = umma_trace[pc].wg_cnt;
    e.keep         = umma_trace[pc].a_keep;
    e.reuse        = umma_trace[pc].a_reuse;
    e.m_size       = umma_trace[pc].m_size;
    e.bs           = umma_trace[pc].bs;
    e.sp           = umma_trace[pc].sp;
    e.d_mode       = umma_trace[pc].d_mode;
    e.ppu_id       = umma_trace[pc].ppu_id;
    e.qppu_id      = umma_trace[pc].qppu_id;
    e.group_number = umma_trace[pc].group_number;
    e.aloc         = umma_trace[pc].aloc;
    e.is_half      = umma_trace[pc].get_qppu_req_is_half();
    e.lane_id_is_16 = (umma_trace[pc].d_mb_addr[20:16] == 5'd16);
    e.a_req_sent    = 1'b0;
    e.meta_req_sent = 1'b0;
    e.sfa_req_sent  = 1'b0;
    e.checked      = 1'b0;

    umma_seq_q.push_back(e);

    // Per-PC predecessor snapshot for the reuse adjacency query: every
    // later make_rsrc_instr_info() reads umma_trace[pc].prev_pc directly.
    umma_trace[pc].prev_pc = (umma_seq_q.size() > 1) ?
        umma_seq_q[umma_seq_q.size()-2].pc : -1;

    // Reuse eligibility is decided once, in global acceptance order, using
    // the same predicate as the existing sequence monitor. This snapshot
    // survives early resource release, including first-uop-is-last cases.
    // Eligibility is not data-ready and does not allocate a physical set.
    umma_trace[pc].a_reuse_accept_eligible = 1'b0;
    umma_trace[pc].a_reuse_accept_prev_pc = -1;
    if ((umma_seq_q.size() > 1) && umma_trace[pc].need_rsrc(pscvA)) begin
        int prev_pc;
        prev_pc = umma_trace[pc].prev_pc;
        if (umma_trace.exists(prev_pc) && umma_trace[prev_pc].need_rsrc(pscvA) &&
            seq_monitor_reuse_ok(e, umma_seq_q[umma_seq_q.size()-2])) begin
            umma_trace[pc].a_reuse_accept_eligible = 1'b1;
            umma_trace[pc].a_reuse_accept_prev_pc = prev_pc;
        end
    end
    `uvm_info("UMMA CHECKER", $sformatf(
        "A reuse acceptance: pc %0d eligible %0d predecessor %0d (not data-ready)",
        pc, umma_trace[pc].a_reuse_accept_eligible,
        umma_trace[pc].a_reuse_accept_prev_pc), UVM_LOW)

    print_pass("seq_monitor_record",
        $sformatf("umma_instr_valid seq: pc %0d wg_cnt %0d keep %0d reuse %0d m_size %0d bs %0d sp %0d d_mode %0d",
                  pc, e.wg_cnt, e.keep, e.reuse, e.m_size, e.bs, e.sp, e.d_mode), `__FILE__, `__LINE__);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::seq_monitor_record pc=%0d exit=fallthrough", pc), UVM_LOW)
endfunction

// Resolve the accept-time candidate through earlier accepted instructions.
// A fresh request terminates the chain; only that producer's actual A rd_done
// makes this QPPU ready. Limit traversal to the finite acceptance history.
// Set IDs are sampled RTL values used for cross-stage consistency, not an
// independently predicted allocation. A candidate with mismatching IDs is
// not allowed to bypass the ready check.
function bit pscUmmaChecker::a_reuse_accept_ready(
    input int pc,
    input int qid,
    input int issue_set_id
);
    int cursor;
    int prev;
    bit [3:0] qmask;
    if ((qid < 0) || (qid >= 4) || !umma_trace.exists(pc)) return 1'b0;
    if (!umma_trace[pc].a_reuse_accept_eligible ||
        !umma_trace[pc].golden_rsrc_set_id_valid[pscvA][qid] ||
        (umma_trace[pc].golden_rsrc_set_id[pscvA][qid] != issue_set_id))
        return 1'b0;

    qmask = 4'b0001 << qid;
    cursor = pc;
    for (int n = 0; n < umma_seq_q.size(); n++) begin
        if (!umma_trace.exists(cursor)) return 1'b0;
        // A new L1 or MB A request means this instruction is loading its own
        // data, even if its instruction fields met the reuse predicate.
        if (l1_a_req_seen.exists(cursor) ||
            (umma_trace[cursor].rsrc_send_mask.exists(pscvA) &&
             ((umma_trace[cursor].rsrc_send_mask[pscvA] & qmask) != 0)))
            return ((umma_trace[cursor].rsrc_done_mask.exists(pscvA)) &&
                    ((umma_trace[cursor].rsrc_done_mask[pscvA] & qmask) != 0));

        if (!umma_trace[cursor].a_reuse_accept_eligible) return 1'b0;
        prev = umma_trace[cursor].a_reuse_accept_prev_pc;
        if ((prev < 0) || !umma_trace.exists(prev) ||
            !umma_trace[cursor].golden_rsrc_set_id_valid[pscvA][qid] ||
            !umma_trace[prev].golden_rsrc_set_id_valid[pscvA][qid] ||
            (umma_trace[cursor].golden_rsrc_set_id[pscvA][qid] !=
             umma_trace[prev].golden_rsrc_set_id[pscvA][qid])) return 1'b0;
        cursor = prev;
    end
    return 1'b0;
endfunction

// Called when a PPU->QPPU src read req (or L1 A read req) is observed for pc.
function void pscUmmaChecker::seq_monitor_mark_req(
    input psceQppuMmaTransType rsrc_type,
    input int                  pc
);
    int idx;

    if (!(rsrc_type inside {pscvA, pscvMeta, pscvSfa})) begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_mark_req rsrc_type=%0d pc=%0d exit=return_void", rsrc_type, pc), UVM_LOW)
            return;
        end
    end

    for (int i = 0; i < umma_seq_q.size(); i++) begin
        if (umma_seq_q[i].pc == pc) begin
            case (rsrc_type)
                pscvA:    umma_seq_q[i].a_req_sent    = 1'b1;
                pscvMeta: umma_seq_q[i].meta_req_sent = 1'b1;
                pscvSfa:  umma_seq_q[i].sfa_req_sent  = 1'b1;
                default: ;
            endcase
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_mark_req rsrc_type=%0d pc=%0d exit=return_void", rsrc_type, pc), UVM_LOW)
                return;
            end
        end
    end

    `uvm_info("UMMA CHECKER",
        $sformatf("[SEQ MONITOR] %s src req for pc %0d not in umma_instr_valid sequence (L1/other path)",
                  rsrc_type.name(), pc), UVM_HIGH)
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::seq_monitor_mark_req rsrc_type=%0d pc=%0d exit=fallthrough", rsrc_type, pc), UVM_LOW)
endfunction

// RTL reuse-hit condition against the immediately preceding accepted
// instruction of the same wg stream (gc_ppu_mma_instr_read_ctrl
// umma_inst_reuse_reg / umma_instr_a_reuse_hit).
function bit pscUmmaChecker::seq_monitor_reuse_ok(
    input pscsUmmaSeqEntry curr,
    input pscsUmmaSeqEntry prev
);
    begin
        bit sequence_monitor_reuse_allowed;
        sequence_monitor_reuse_allowed = curr.reuse && prev.keep &&
           (curr.wg_cnt== prev.wg_cnt) &&
           (curr.ppu_id       == prev.ppu_id) &&
           (curr.qppu_id      == prev.qppu_id) &&
           (curr.group_number == prev.group_number) &&
           (curr.aloc         == prev.aloc) &&
           // Half datapath pairs: both must be half AND use the same lane
           // base; or both must be full, where the lane base is irrelevant.
           ((curr.is_half && prev.is_half &&
             (curr.lane_id_is_16 == prev.lane_id_is_16)) ||
            (!curr.is_half && !prev.is_half));
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_reuse_ok curr=%p prev=%p ret=%0d", curr, prev, sequence_monitor_reuse_allowed), UVM_LOW)
        return sequence_monitor_reuse_allowed;
    end
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::seq_monitor_reuse_ok curr=%p prev=%p exit=fallthrough", curr, prev), UVM_LOW)
endfunction

// Compare the RTL A-reuse verdict against the bench prediction.
//
// The prediction is purely bench-side: the instruction's own reuse/keep and
// the geometry fields must match those of the immediately preceding accepted
// instruction (seq_monitor_reuse_ok is the single source of that rule). RTL
// internal identity/tag comparators are deliberately not modelled here - the
// checkpoint is only "do the two adjacent instructions satisfy the reuse
// condition the bench can see".
//
// Only instructions that actually read A have a meaningful verdict; for every
// other opcode the RTL hit is 0 and there is nothing to compare.
function void pscUmmaChecker::a_reuse_check(input int pc);
    bit                exp_a_reuse_hit;
    pscsUmmaSeqEntry   exp_curr;

    if (!umma_trace.exists(pc)) begin
        print_error("a_reuse_check",
            $sformatf("No umma_trace for pc %0d", pc), `__FILE__, `__LINE__);
        return;
    end

    // Instructions without an A source never reuse A.
    if (!umma_trace[pc].need_rsrc(pscvA))
        return;

    exp_curr.pc     = pc;
    exp_curr.wg_cnt = umma_trace[pc].wg_cnt;
    exp_curr.keep   = umma_trace[pc].a_keep;
    exp_curr.reuse  = umma_trace[pc].a_reuse;
    exp_curr.m_size = umma_trace[pc].m_size;
    exp_curr.bs     = umma_trace[pc].bs;
    exp_curr.sp     = umma_trace[pc].sp;
    exp_curr.d_mode = umma_trace[pc].d_mode;
    exp_curr.ppu_id        = umma_trace[pc].ppu_id;
    exp_curr.qppu_id       = umma_trace[pc].qppu_id;
    exp_curr.group_number  = umma_trace[pc].group_number;
    exp_curr.aloc          = umma_trace[pc].aloc;
    exp_curr.is_half       = umma_trace[pc].get_qppu_req_is_half();
    exp_curr.lane_id_is_16 = (umma_trace[pc].d_mb_addr[20:16] == 16);

    // No predecessor in the acceptance sequence: no legal reuse.
    if (umma_seq_q.size() == 0)
        exp_a_reuse_hit = 1'b0;
    else
        exp_a_reuse_hit = seq_monitor_reuse_ok(
            exp_curr, umma_seq_q[umma_seq_q.size()-1]);

    if (umma_trace[pc].rtl_a_reuse_hit !== exp_a_reuse_hit) begin
        print_error("a_reuse_check", $sformatf(
            "A reuse hit mismatch: pc %0d expected %0d (bench: a_reuse %0d, prev pc %0d), RTL %0d (umma_instr_a_reuse_hit)",
            pc, exp_a_reuse_hit, umma_trace[pc].a_reuse,
            (umma_seq_q.size() == 0) ? -1 : umma_seq_q[umma_seq_q.size()-1].pc,
            umma_trace[pc].rtl_a_reuse_hit), `__FILE__, `__LINE__);
    end
    else begin
        `uvm_info(get_type_name(), $sformatf(
            "A reuse verdict match: pc %0d hit %0d prev pc %0d",
            pc, exp_a_reuse_hit,
            (umma_seq_q.size() == 0) ? -1 : umma_seq_q[umma_seq_q.size()-1].pc), UVM_LOW)
    end
endfunction

// Called when pc leaves the entry table (entry clear): every needed
// A/Meta/SFA source without an observed src read req must be covered by a
// legal reuse against the predecessor in the umma_instr_valid sequence.
function void pscUmmaChecker::seq_monitor_check(input int pc);
    int idx;
    pscsUmmaSeqEntry curr;
    pscsUmmaSeqEntry prev;
    bit have_prev;
    bit need_a;
    bit need_meta;
    bit need_sfa;

    idx = -1;
    for (int i = 0; i < umma_seq_q.size(); i++) begin
        if (umma_seq_q[i].pc == pc) begin
            idx = i;
            curr = umma_seq_q[i];
            umma_seq_q[i].checked = 1'b1;
            break;
        end
    end

    if (idx < 0) begin
        // Instruction never appeared in the umma_instr_valid sequence.
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_check pc=%0d exit=return_void", pc), UVM_LOW)
            return;
        end
    end

    if (!umma_trace.exists(pc)) begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::seq_monitor_check pc=%0d exit=return_void", pc), UVM_LOW)
            return;
        end
    end

    need_a    = umma_trace[pc].need_rsrc(pscvA);
    need_meta = umma_trace[pc].need_rsrc(pscvMeta);
    need_sfa  = umma_trace[pc].need_rsrc(pscvSfa);

    have_prev = (idx > 0);
    if (have_prev) begin
        prev = umma_seq_q[idx-1];
    end

    // A
    if (need_a && !curr.a_req_sent) begin
        // No A src read was issued. That is legal ONLY if the RTL reported
        // a reuse hit for this pc (umma_instr_a_reuse_hit). The bench no
        // longer re-derives the reuse condition here.
        if (!umma_trace[pc].rtl_a_reuse_hit) begin
            print_error("seq_reuse_monitor_check",
                $sformatf("pc %0d needs A and issued no A src req, but RTL reported no reuse hit (has_prev %0d)",
                          pc, have_prev), `__FILE__, `__LINE__);
        end
        else if (!seq_monitor_reuse_ok(curr, prev)) begin
            print_error("seq_reuse_monitor_check",
                $sformatf("pc %0d needs A with no A src req observed, but reuse condition vs predecessor pc %0d fails: reuse %0d, prev keep %0d, wg_cnt %0d/%0d, ppu_id %0d/%0d, qppu_id %0d/%0d, group_number %0d/%0d, aloc %0d/%0d, is_half %0d/%0d, lane_id16 %0d/%0d",
                          pc, prev.pc, curr.reuse, prev.keep,
                          curr.wg_cnt, prev.wg_cnt,
                          curr.ppu_id, prev.ppu_id,
                          curr.qppu_id, prev.qppu_id,
                          curr.group_number, prev.group_number,
                          curr.aloc, prev.aloc,
                          curr.is_half, prev.is_half,
                          curr.lane_id_is_16, prev.lane_id_is_16,
                          ), `__FILE__, `__LINE__);
        end
        else begin
            print_pass("seq_reuse_monitor_check",
                $sformatf("pc %0d A: no src req, legal reuse of predecessor pc %0d",
                          pc, prev.pc), `__FILE__, `__LINE__);
        end
    end

    // Meta
    if (need_meta && !curr.meta_req_sent) begin
        // Meta/SFA ride the A reuse hit in RTL (oldest_instr_meta/sfa_reuse_hit
        // both use umma_instr_a_reuse_hit), so the same verdict covers them.
        if (!umma_trace[pc].rtl_a_reuse_hit) begin
            print_error("seq_reuse_monitor_check",
                $sformatf("pc %0d needs Meta and issued no Meta src req, but RTL reported no reuse hit (has_prev %0d)",
                          pc, have_prev), `__FILE__, `__LINE__);
        end
        else if (!seq_monitor_reuse_ok(curr, prev)) begin
            print_error("seq_reuse_monitor_check",
                $sformatf("pc %0d needs Meta with no Meta src req observed, but reuse condition vs predecessor pc %0d fails: reuse %0d, prev keep %0d, m_size %0d/%0d, bs %0d/%0d, sp %0d/%0d, wg_cnt %0d/%0d, d_mode %0d/%0d",
                          pc, prev.pc, curr.reuse, prev.keep,
                          curr.m_size, prev.m_size, curr.bs, prev.bs,
                          curr.sp, prev.sp, curr.wg_cnt, prev.wg_cnt,
                          curr.d_mode, prev.d_mode), `__FILE__, `__LINE__);
        end
        else begin
            print_pass("seq_reuse_monitor_check",
                $sformatf("pc %0d Meta: no src req, legal reuse of predecessor pc %0d",
                          pc, prev.pc), `__FILE__, `__LINE__);
        end
    end

    // SFA
    if (need_sfa && !curr.sfa_req_sent) begin
        // Meta/SFA ride the A reuse hit in RTL (oldest_instr_meta/sfa_reuse_hit
        // both use umma_instr_a_reuse_hit), so the same verdict covers them.
        if (!umma_trace[pc].rtl_a_reuse_hit) begin
            print_error("seq_monitor_check",
                $sformatf("pc %0d needs SFA and issued no SFA src req, but RTL reported no reuse hit (has_prev %0d)",
                          pc, have_prev), `__FILE__, `__LINE__);
        end
        else if (!seq_monitor_reuse_ok(curr, prev)) begin
            print_error("seq_monitor_check",
                $sformatf("pc %0d needs SFA with no SFA src req observed, but reuse condition vs predecessor pc %0d fails: reuse %0d, prev keep %0d, m_size %0d/%0d, bs %0d/%0d, sp %0d/%0d, wg_cnt %0d/%0d, d_mode %0d/%0d",
                          pc, prev.pc, curr.reuse, prev.keep,
                          curr.m_size, prev.m_size, curr.bs, prev.bs,
                          curr.sp, prev.sp, curr.wg_cnt, prev.wg_cnt,
                          curr.d_mode, prev.d_mode), `__FILE__, `__LINE__);
        end
        else begin
            print_pass("seq_monitor_check",
                $sformatf("pc %0d SFA: no src req, legal reuse of predecessor pc %0d",
                          pc, prev.pc), `__FILE__, `__LINE__);
        end
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::seq_monitor_check pc=%0d exit=fallthrough", pc), UVM_LOW)
endfunction


function void pscUmmaChecker::write_newInstr2ppumma_req_if(pscUmmaTran m_item);
    int dep_group_id;

    if( !(m_item.trans_type inside {umavDppu2ppumma, umavPsd2ppumma}))
        return;
    // Reject a duplicate before consuming a new order_id or overwriting trace.
    if (umma_trace.exists(m_item.pc)) begin
        print_error("write_newInstr2ppumma_req_if",
            $sformatf("Duplicate instruction pc %0d is not supported while the previous trace still exists",
                      m_item.pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::write_newInstr2ppumma_req_if m_item_null=%0b m_item_pc=%0d exit=return_void", (m_item == null), (m_item == null ? -1 : m_item.pc)), UVM_LOW)
            return;
        end
    end

    inst_dep_checker.register_instr_order(
        m_item.wg_cnt,
        m_item.pc
    );

    if (m_item.opcode == OPCODE_G_UMMA) begin
        psd2ppumma_q[m_item.wg_cnt].push_back(m_item);

    end

    umma_trace[m_item.pc] = new($sformatf("umma_trace_pc_%0d", m_item.pc));
    umma_trace[m_item.pc].trace_initial(m_item);
    // Supply current checker PPU; issuing SG/qppu_id is not a PPU identity.
    umma_trace[m_item.pc].checker_ppu_id = my_ppu_id;

    dep_group_id = inst_dep_checker.make_group_id(
        m_item.qppu_id,
        m_item.group_number
    );

    `uvm_info("UMMA CHECKER",
        $sformatf("Register newInstr2ppumma pc %0d order %0d: %s",
                  m_item.pc,
                  inst_dep_checker.instr_order_by_pc[m_item.wg_cnt][m_item.pc],
                  umma_trace[m_item.pc].sprint()),
        UVM_LOW)

    // Reference enqueue at the baseline newInstr observation point. The
    // 1WG ordering key uses the issuing qppu_id and group_number[0] only.
    if ((m_item.wg_cnt == 1'b0) &&
        (m_item.opcode inside {OPCODE_G_UMMA, OPCODE_G_MBSHIFT,
                               OPCODE_G_LDLSTMB, OPCODE_G_TEMBAR})) begin
        inst_dep_checker.enqueue_1wg_wait(
            m_item.pc, m_item.qppu_id, m_item.group_number,
            (m_item.opcode == OPCODE_G_TEMBAR));
    end

    // Register every dependency-relevant instruction at newInstr time. A
    // younger event can therefore see an older instruction even when that
    // older instruction has not emitted its first downstream request yet.
    if (m_item.opcode == OPCODE_G_UMMA) begin
        // Perf-only metadata: preserve instruction order even if QPPUs
        // interleave PCs. This does not gate or alter functional checking.
        perf_checker.observe_instruction(
            m_item.pc,
            m_item.a_keep || m_item.a_reuse || m_item.b_keep || m_item.b_reuse
        );
        perf_analyzer.observe_instruction(
            m_item.pc,
            umma_trace[m_item.pc].wg_cnt,
            umma_trace[m_item.pc].sp,
            umma_trace[m_item.pc].ws,
            umma_trace[m_item.pc].kind,
            int'(umma_trace[m_item.pc].m_size),
            umma_trace[m_item.pc].get_inst_n_size()
        );
        inst_dep_checker.observe_umma_issue(
            m_item.wg_cnt,
            m_item.pc
        );

        // Register every theoretical D write immediately. Do not wait for
        // entry allocation, because that would let a younger instruction pass
        // an older, decoded-but-not-yet-allocated UMMA.
        for (int qid = 0; qid < 4; qid++) begin
            for (int uop_idx = 0;
                 uop_idx < umma_trace[m_item.pc].expected_uop_num_per_qppu[qid];
                 uop_idx++) begin
                inst_dep_checker.register_umma_uop_write_columns(
                    m_item.wg_cnt,
                    m_item.pc,
                    umma_trace[m_item.pc].get_uop_d_write_column_mask(
                        qid, uop_idx)
                );
            end
        end

    end

    if (m_item.opcode == OPCODE_G_MBSHIFT) begin
        inst_dep_checker.register_mbshift_instr(
            m_item.wg_cnt,
            dep_group_id,
            m_item.pc
        );

        for (int qid = 0; qid < 4; qid++) begin
            inst_dep_checker.chkdep_expected_q[m_item.wg_cnt][qid].push_back(
                pscvChkdepMbshift);
        end
    end

    if (m_item.opcode == OPCODE_G_LDLSTMB) begin
        inst_dep_checker.register_ldlstmb_instr(
            m_item.wg_cnt,
            dep_group_id,
            m_item.pc
        );

        gen_golden_ldlstmb_l1_req(m_item);

        if (m_item.shape == 1) begin
            // ISA shape encoding 1 is LDLSTMB.4x256b.
            inst_dep_checker.observe_ldlstmb_4x256_issue(
                m_item.wg_cnt,
                4'b1111
            );
        end
    end

    if ((m_item.opcode == OPCODE_G_TEMBAR) && (m_item.wg_cnt == 1'b0)) begin
        inst_dep_checker.observe_1wg_tembar_issue(
            m_item.pc,
            m_item.qppu_id,
            m_item.group_number
        );
    end
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_newInstr2ppumma_req_if m_item_null=%0b m_item_pc=%0d exit=fallthrough", (m_item == null), (m_item == null ? -1 : m_item.pc)), UVM_LOW)
endfunction

function bit [3:0] pscUmmaChecker::get_golden_ldlstmb_l1_qppu_mask(
    pscUmmaTran req,
    bit [3:0] qppu_mask
);
    case (req.shape)
        3'd0, 3'd2: begin
            qppu_mask = qppu_mask << 1;
            if (qppu_mask == 4'b0000) begin
                qppu_mask = 4'b0001;
            end
        end
        3'd1, 3'd4: begin
            qppu_mask = 4'b1111;
        end
        3'd3: begin
            if (req.multicast inside {1, 2}) begin
                qppu_mask = ~qppu_mask;
            end
            else begin
                print_error("get_golden_ldlstmb_l1_qppu_mask",
                    $sformatf("Illegal LDLSTMB multicast %0d for shape 64x128b, pc %0d",
                              req.multicast, req.pc), `__FILE__, `__LINE__);
                begin
                    bit [3:0] golden_ldlstmb_l1_qppu_mask_result;
                    golden_ldlstmb_l1_qppu_mask_result = 4'b0000;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::get_golden_ldlstmb_l1_qppu_mask req_null=%0b req_pc=%0d qppu_mask=0x%0h ret=0x%0h", (req == null), (req == null ? -1 : req.pc), qppu_mask, golden_ldlstmb_l1_qppu_mask_result), UVM_LOW)
                    return golden_ldlstmb_l1_qppu_mask_result;
                end
            end
        end
        default: begin
            print_error("get_golden_ldlstmb_l1_qppu_mask",
                $sformatf("Illegal LDLSTMB shape %0d, pc %0d",
                          req.shape, req.pc), `__FILE__, `__LINE__);
            begin
                bit [3:0] golden_ldlstmb_l1_qppu_mask_result;
                golden_ldlstmb_l1_qppu_mask_result = 4'b0000;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::get_golden_ldlstmb_l1_qppu_mask req_null=%0b req_pc=%0d qppu_mask=0x%0h ret=0x%0h", (req == null), (req == null ? -1 : req.pc), qppu_mask, golden_ldlstmb_l1_qppu_mask_result), UVM_LOW)
                return golden_ldlstmb_l1_qppu_mask_result;
            end
        end
    endcase
    begin
        bit [3:0] golden_ldlstmb_l1_qppu_mask_result;
        golden_ldlstmb_l1_qppu_mask_result = qppu_mask;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::get_golden_ldlstmb_l1_qppu_mask req_null=%0b req_pc=%0d qppu_mask=0x%0h ret=0x%0h", (req == null), (req == null ? -1 : req.pc), qppu_mask, golden_ldlstmb_l1_qppu_mask_result), UVM_LOW)
        return golden_ldlstmb_l1_qppu_mask_result;
    end
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::get_golden_ldlstmb_l1_qppu_mask req_null=%0b req_pc=%0d qppu_mask=0x%0h exit=fallthrough", (req == null), (req == null ? -1 : req.pc), qppu_mask), UVM_LOW)
endfunction



function void pscUmmaChecker::gen_golden_ldlstmb_l1_req(
    pscUmmaTran req
);

    int num_qppu_groups;
    int final_row_start_beat;
    bit current_qppu_last;
    int num_beats;
    int beat;

    bit [3:0] qppu_mask;
    bit [3:0] lane_qppu_done_mask;

    bit [1:0] qppu_beats;
    bit [1:0] qppu_beats_temp;

    bit [1:0] current_row_id;
    bit [1:0] current_qppu_id;

    bit [15:0] base_lane_id;
    bit [15:0] base_column_id;
    bit [15:0] request_lane_id;
    bit [15:0] request_column_id;

    bit current_col_half;

    if ((golden_ldlstmb_l1_req_q.exists(req.pc) &&
         (golden_ldlstmb_l1_req_q[req.pc].size() != 0)) ||
        ldlstmb_golden_beats_remaining.exists(req.pc)) begin

        print_error(
            "gen_golden_ldlstmb_l1_req",
            $sformatf(
                "Duplicate active LDLSTMB golden context for pc %0d",
                req.pc
            )
        , `__FILE__, `__LINE__);

        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=return_void", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
            return;
        end
    end

    case (req.shape)

        3'd0: num_beats = 32;
        3'd1: num_beats = 2;
        3'd2: num_beats = 16;
        3'd3: num_beats = 8;
        3'd4: num_beats = 4;

        default: begin

            print_error(
                "gen_golden_ldlstmb_l1_req",
                $sformatf(
                    "Illegal LDLSTMB shape %0d, pc %0d",
                    req.shape,
                    req.pc
                )
            , `__FILE__, `__LINE__);

            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=return_void", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
                return;
            end
        end

    endcase

    case (req.shape)

        3'd0,
        3'd2: begin
            qppu_mask = 4'b0001;
        end

        3'd1,
        3'd4: begin
            qppu_mask = 4'b1111;
        end

        3'd3: begin

            if (req.multicast == 1) begin
                qppu_mask = 4'b0101;
            end
            else if (req.multicast == 2) begin
                qppu_mask = 4'b0011;
            end
            else begin

                print_error(
                    "gen_golden_ldlstmb_l1_req",
                    $sformatf(
                        "Illegal LDLSTMB multicast %0d for shape 64x128b, pc %0d",
                        req.multicast,
                        req.pc
                    )
                , `__FILE__, `__LINE__);

                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=return_void", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
                    return;
                end
            end
        end

        default: begin

            print_error(
                "gen_golden_ldlstmb_l1_req",
                $sformatf(
                    "Illegal LDLSTMB shape %0d, pc %0d",
                    req.shape,
                    req.pc
                )
            , `__FILE__, `__LINE__);

            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=return_void", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
                return;
            end
        end

    endcase

    case (req.shape)

        3'd0,
        3'd1: begin
            qppu_beats = 2;
        end

        3'd2,
        3'd3,
        3'd4: begin
            qppu_beats = 1;
        end

        default: begin

            print_error(
                "gen_golden_ldlstmb_l1_req",
                $sformatf(
                    "Illegal LDLSTMB shape %0d, pc %0d",
                    req.shape,
                    req.pc
                )
            , `__FILE__, `__LINE__);

            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=return_void", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
                return;
            end
        end

    endcase

    num_qppu_groups =
        4 / $countones(qppu_mask);

    final_row_start_beat =
        num_beats -
        (num_qppu_groups * qppu_beats);

    base_lane_id         = req.mb_addr[31:16];
    base_column_id       = req.mb_addr[15:0];
    current_row_id       = 2'd0;
    lane_qppu_done_mask  = 4'b0000;

    ldlstmb_qppu_served_mask[req.pc] =
        4'b0000;

    ldlstmb_golden_beats_remaining[req.pc] =
        num_beats;

    qppu_beats_temp =
        qppu_beats;

    for (beat = 0; beat < num_beats; beat++) begin

        pscL1lstxTran golden_req;

        golden_req =
            new("golden_ldlstmb_l1_req");

        current_col_half =
            (qppu_beats == 2) &&
            (qppu_beats_temp == 1);

        current_qppu_id =
            2'd0;

        case (qppu_mask)

            4'b0001: begin
                current_qppu_id = 2'd0;
            end

            4'b0010: begin
                current_qppu_id = 2'd1;
            end

            4'b0100: begin
                current_qppu_id = 2'd2;
            end

            4'b1000: begin
                current_qppu_id = 2'd3;
            end

            4'b1010: begin
                current_qppu_id = 2'd1;
            end

            4'b0101: begin
                current_qppu_id = 2'd0;
            end
            4'b1111: begin
                current_qppu_id = 2'd0;
            end
            4'b1100: begin
                current_qppu_id = 2'd2;
            end
            4'b0011: begin
                current_qppu_id = 2'd0;
            end
            default: begin
                `uvm_error(get_type_name(), $sformatf(
                    "qppu_mask do not exists %b", qppu_mask
                ))
            end

        endcase

        case (req.shape)
                     
            3'd0,
            3'd2: begin

                request_lane_id =
                    base_lane_id
                    + 16'd32 * current_qppu_id
                    + 16'd8  * current_row_id;
            end

            3'd1: begin

                request_lane_id =
                    base_lane_id;
            end

            3'd3: begin
                request_lane_id =
                    base_lane_id 
                    + 16'd8 * current_row_id
                    + 16'd32 * qppu_mask[3];
            end

            3'd4: begin
                request_lane_id =
                    base_lane_id
                    + 16'd8 * current_row_id
                    + 16'd32 * current_qppu_id;
            end

            default: begin

                request_lane_id =
                    base_lane_id;
            end

        endcase

        request_column_id =
            base_column_id +
            (current_col_half ? 16'd4 : 16'd0);

        golden_req.req_client =
            UMMA_REQ_LDLSTMB;

        golden_req.a_ldlstmb.PC_plus_one =
            req.pc;

        golden_req.a_ldlstmb.client =
            1'b1;

        golden_req.a_ldlstmb.is_4x256b =
            (umma_shape_enum_t'(req.shape) ==
             UMMA_SHAPE_4x256);

        golden_req.a_ldlstmb.mb_address = {
            request_lane_id,
            request_column_id
        };

        golden_req.a_ldlstmb.wg_cnt =
            req.wg_cnt;

        golden_req.a_ldlstmb.group_id =
            inst_dep_checker.make_group_id(
                req.qppu_id,
                req.group_number
            );

        golden_req.a_ldlstmb.qppu_mask =
            qppu_mask;

        golden_req.a_ldlstmb.last =
            (beat == (num_beats - 1)) ?
            1'b1 :
            1'b0;

        golden_req.a_ldlstmb.decompress =
            req.decompress;

        golden_req.a_ldlstmb.swizzle_mode =
            umma_trace[req.pc].decode_swizzle();

        // ls_vbase golden comes from the GAC table mirror, not the
        // instruction beat (neither the payload nor the common pkt carries
        // it; the RTL resolves it from gc_ppu_mma_ls_vbase_table by
        // local_bwg_id). The tran's own value is only the fallback for a
        // bwg whose alloc this checker never saw (peer-PPU entry), matching
        // the A/B request compares in write_ppumma2l1_req_if.
        golden_req.a_ldlstmb.ls_vbase =
            gac_ls_vbase_lookup(req.local_bwg_id, req.ls_vbase[11:0]);

        golden_req.mma_unpack();

        `uvm_info(
            "UMMA CHECKER",
            $sformatf(
                "Generated one golden LDLSTMB L1 request for pc %0d, qppu mask %04b, lane %0d, column %0d",
                req.pc,
                qppu_mask,
                request_lane_id,
                request_column_id
            ),
            UVM_LOW
        )

        current_qppu_last =
            (beat >= final_row_start_beat) &&
            (qppu_beats_temp == 1);

        golden_req.a_ldlstmb.qppu_last =
            current_qppu_last;

        golden_req.mma_unpack();

        qppu_beats_temp -= 1;


        golden_ldlstmb_l1_req_q[req.pc].push_back(
            golden_req
        );

        if (qppu_beats_temp == 0) begin

            lane_qppu_done_mask |=
                qppu_mask;

            if (lane_qppu_done_mask == 4'b1111) begin

                if (beat != (num_beats - 1)) begin
                    current_row_id += 2'd1;
                end

                lane_qppu_done_mask =
                    4'b0000;
            end

            qppu_mask =
                get_golden_ldlstmb_l1_qppu_mask(
                    req,
                    qppu_mask
                );

            qppu_beats_temp =
                qppu_beats;
        end
    end

    `uvm_info(
        "UMMA CHECKER",
        $sformatf(
            "Generated %0d golden LDLSTMB L1 requests for pc %0d, shape %0d, wg_cnt %0d",
            num_beats,
            req.pc,
            req.shape,
            req.wg_cnt
        ),
        UVM_LOW
    )

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::gen_golden_ldlstmb_l1_req req_null=%0b req_pc=%0d exit=fallthrough", (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
endfunction


// ----------------------------------------------------------------------------
// GAC ls_vbase golden table (per local_bwg_id)
//
// ppu_mma stores an instruction's LS virtual base in its own per-bwg table
// (gc_ppu_mma_ls_vbase_table) on the GAC assign beat and drops the tag on the
// release beat; every instruction/read query then looks it up. Neither the
// instruction pkt nor the DPPU TCMBAR arv beat carries ls_vbase, so the
// expected value at any comparison site comes from this mirror, sampled from
// this checker's own GAC vif instance.
// ----------------------------------------------------------------------------
task pscUmmaChecker::gac_ls_vbase_table_sample();
    bit [8:0]  bwg_id;
    forever begin
        @(gac2mma_vif.mon_ck);
        if (gac2mma_vif.mon_ck.gac2ppu_mma_ls_alloc_valid) begin
            bwg_id = gac2mma_vif.mon_ck.gac2ppu_mma_ls_alloc_pkt.local_bwg_id;
            gac_ls_vbase_q[bwg_id] = gac2mma_vif.mon_ck.gac2ppu_mma_ls_alloc_pkt.ls_vbase;
            `uvm_info("UMMA GAC LS",
                $sformatf("[ppu%0d] gac alloc bwg_id=%0d ls_vbase=0x%0h",
                          my_ppu_id, bwg_id,
                          gac2mma_vif.mon_ck.gac2ppu_mma_ls_alloc_pkt.ls_vbase), UVM_LOW)
        end
        if (gac2mma_vif.mon_ck.gac2ppu_mma_ls_clear_valid) begin
            bwg_id = gac2mma_vif.mon_ck.gac2ppu_mma_ls_clear_pkt.local_bwg_id;
            if (gac_ls_vbase_q.exists(bwg_id))
                gac_ls_vbase_q.delete(bwg_id);
            `uvm_info("UMMA GAC LS",
                $sformatf("[ppu%0d] gac clear bwg_id=%0d", my_ppu_id, bwg_id), UVM_LOW)
        end
    end
endtask

// Resolve the expected ls_vbase for a local_bwg_id. `fallback` is returned
// when this checker never saw an alloc for that bwg (e.g. the instruction
// entered on the peer PPU), which keeps the caller's comparison meaningful
// instead of comparing against X.
function bit [11:0] pscUmmaChecker::gac_ls_vbase_lookup(
    input bit [8:0]  local_bwg_id,
    input bit [11:0] fallback
);
    if (!gac_ls_vbase_q.exists(local_bwg_id))
        return fallback;
    return gac_ls_vbase_q[local_bwg_id];
endfunction


function void pscUmmaChecker::observe_2wg_tcmbar_arv(
    input bit arv_valid,
    input dppu_mma2ppu_mma_tcmbar_info_t arv_info
);
    psctTembarForwardPc arv_pc;
    if (!arv_valid) return;
    arv_pc = arv_info.PC_plus_one;
    if ($isunknown(arv_pc)) begin
        print_error("observe_2wg_tcmbar_arv", "2WG TCMBAR arv PC_plus_one contains X/Z", `__FILE__, `__LINE__);
        return;
    end
    // A held valid may expose the same beat on multiple samples.
    if (!tcmbar_arv_by_pc.exists(arv_pc)) begin
        tcmbar_arv_by_pc[arv_pc] = arv_info;
        tcmbar_forwarded_by_pc[arv_pc] = 1'b0;
    end
endfunction

function void pscUmmaChecker::check_2wg_tembar_forward(
    input ppu2cbctrl_tembar_req_t req_pkt,
    input psctTembarForwardPc req_pc
);
    dppu_mma2ppu_mma_tcmbar_info_t expected;
    if (!tcmbar_arv_by_pc.exists(req_pc)) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR req pc 0x%0h has no matching DPPU arv on PPU%0d",
                req_pc, my_ppu_id), `__FILE__, `__LINE__);
        return;
    end
    expected = tcmbar_arv_by_pc[req_pc];
    // Mark the observed req even if a field mismatches; it was not dropped.
    tcmbar_forwarded_by_pc[req_pc] = 1'b1;
    if (req_pkt.wg_mask !== expected.wg_mask) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR wg_mask mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.wg_mask, expected.wg_mask), `__FILE__, `__LINE__);
    end
    if (req_pkt.address !== expected.mbar_addr) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR address mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.address, expected.mbar_addr), `__FILE__, `__LINE__);
    end
    if (!gac_ls_vbase_q.exists(expected.local_bwg_id)) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR pc 0x%0h: no GAC ls_vbase table entry for bwg_id=%0d",
                req_pc, expected.local_bwg_id), `__FILE__, `__LINE__);
    end
    else if (req_pkt.ls_vbase !== gac_ls_vbase_q[expected.local_bwg_id]) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR ls_vbase mismatch pc 0x%0h: CBCTRL=0x%0h GAC table(bwg=%0d)=0x%0h",
                req_pc, req_pkt.ls_vbase, expected.local_bwg_id,
                gac_ls_vbase_q[expected.local_bwg_id]), `__FILE__, `__LINE__);
    end
    if (req_pkt.multicast !== expected.multicast) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR multicast mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.multicast, expected.multicast), `__FILE__, `__LINE__);
    end
    if (req_pkt.group_number !== expected.group_number) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR group_number mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.group_number, expected.group_number), `__FILE__, `__LINE__);
    end
    if (req_pkt.qppu_id !== expected.qppu_id) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR qppu_id mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.qppu_id, expected.qppu_id), `__FILE__, `__LINE__);
    end
    if (req_pkt.local_bwg_id !== expected.local_bwg_id) begin
        print_error("check_2wg_tembar_forward",
            $sformatf("2WG TEMBAR local_bwg_id mismatch pc 0x%0h: CBCTRL=0x%0h DPPU arv=0x%0h",
                req_pc, req_pkt.local_bwg_id, expected.local_bwg_id), `__FILE__, `__LINE__);
    end
endfunction

function void pscUmmaChecker::check_tembar_pkt_compare(
    input bit                      req_valid,
    input ppu2cbctrl_tembar_req_t  req_pkt,
    input psctTembarForwardPc       req_pc_plus_one
);
    int req_pc;
    pscUmmaInstrInfo trace;

    if (!req_valid) begin
        begin
            return;
        end
    end

    if ($isunknown(req_pc_plus_one)) begin
        print_error("check_tembar_pkt_compare", "TEMBAR req PC_plus_one contains X/Z", `__FILE__, `__LINE__);
        return;
    end
    req_pc = req_pc_plus_one;

    // An observed arv identifies a forwarded 2WG request independently of
    // newInstr. A 2WG trace is only a fallback to diagnose req without arv.
    if (tcmbar_arv_by_pc.exists(req_pc_plus_one)) begin
        check_2wg_tembar_forward(req_pkt, req_pc_plus_one);
        return;
    end

    if (!umma_trace.exists(req_pc)) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR req_valid for pc %0d but no umma_trace found", req_pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::check_tembar_pkt_compare req_valid=%0d req_pkt=%p req_pc_plus_one=%0d exit=return_void", req_valid, req_pkt, req_pc_plus_one), UVM_LOW)
            return;
        end
    end

    trace = umma_trace[req_pc];

    if (trace.opcode != OPCODE_G_TEMBAR) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR req_valid for pc %0d but trace opcode is %s, not TCMBAR",
                      req_pc, trace.opcode.name()), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::check_tembar_pkt_compare req_valid=%0d req_pkt=%p req_pc_plus_one=%0d exit=return_void", req_valid, req_pkt, req_pc_plus_one), UVM_LOW)
            return;
        end
    end

    if (trace.wg_cnt == 1'b1) begin
        check_2wg_tembar_forward(req_pkt, req_pc_plus_one);
        return;
    end
    inst_dep_checker.observe_1wg_tembar_req(req_pc, req_pkt.qppu_id, req_pkt.group_number);

    if (req_pkt.wg_mask      != trace.wg_mask) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR wg_mask mismatch: actual 0x%0h, expected 0x%0h, pc %0d",
                      req_pkt.wg_mask, trace.wg_mask, req_pc), `__FILE__, `__LINE__);
    end
    if (req_pkt.address != trace.mbar_addr) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR mbar_addr mismatch: actual 0x%0h, expected 0x%0h, pc %0d",
                      req_pkt.address, trace.mbar_addr, req_pc), `__FILE__, `__LINE__);
    end
    // ls_vbase is carried by neither the instruction pkt nor the DPPU arv
    // beat; the authoritative expected value is the GAC table mirror.
    if (req_pkt.ls_vbase      != gac_ls_vbase_lookup(req_pkt.local_bwg_id, trace.ls_vbase)) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR ls_vbase mismatch: actual 0x%0h, GAC table(bwg=%0d)=0x%0h, pc %0d",
                      req_pkt.ls_vbase, req_pkt.local_bwg_id,
                      gac_ls_vbase_lookup(req_pkt.local_bwg_id, trace.ls_vbase), req_pc), `__FILE__, `__LINE__);
    end
    if (req_pkt.multicast     != trace.multicast) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR multicast mismatch: actual %0d, expected %0d, pc %0d",
                      req_pkt.multicast, trace.multicast, req_pc), `__FILE__, `__LINE__);
    end
    if (req_pkt.group_number  != trace.group_number) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR group_number mismatch: actual %0d, expected %0d, pc %0d",
                      req_pkt.group_number, trace.group_number, req_pc), `__FILE__, `__LINE__);
    end
    if (req_pkt.qppu_id       != trace.qppu_id) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR qppu_id mismatch: actual %0d, expected %0d, pc %0d",
                      req_pkt.qppu_id, trace.qppu_id, req_pc), `__FILE__, `__LINE__);
    end
    if (req_pkt.local_bwg_id  != trace.local_bwg_id) begin
        print_error("check_tembar_pkt_compare",
            $sformatf("TEMBAR local_bwg_id mismatch: actual %0d, expected %0d, pc %0d",
                      req_pkt.local_bwg_id, trace.local_bwg_id, req_pc), `__FILE__, `__LINE__);
    end

    `uvm_info("UMMA CHECKER",
        $sformatf("TEMBAR pkt compare done for pc %0d", req_pc),
        UVM_LOW)

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::check_tembar_pkt_compare req_valid=%0d req_pkt=%p req_pc_plus_one=%0d exit=fallthrough", req_valid, req_pkt, req_pc_plus_one), UVM_LOW)
endfunction


function void pscUmmaChecker::handle_mbshift_pkt(
    input psctQppuId qppu_id,
    input bit        valid
);
    pscQppuMmaTran actual_tran;
    pscQppuMmaTran golden_tran;
    int pc;

    if (!valid) begin
        begin
            return;
        end
    end

    if (ppumma2qppumma_q[qppu_id][pscvMbShift].size() == 0) begin
        print_error("handle_mbshift_pkt",
            $sformatf("ppu2qppu_req_umma_mbshift_valid high but actual monitor transaction queue is empty, qppu%0d",
                      qppu_id), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_mbshift_pkt qppu_id=%0d valid=%0d exit=return_void", qppu_id, valid), UVM_LOW)
            return;
        end
    end

    actual_tran = ppumma2qppumma_q[qppu_id][pscvMbShift].pop_front();
    pc          = actual_tran.pc;

    if (!umma_trace.exists(pc)) begin
        print_error("handle_mbshift_pkt",
            $sformatf("MBSHIFT pkt with unknown pc %0d, qppu%0d", pc, qppu_id), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_mbshift_pkt qppu_id=%0d valid=%0d exit=return_void", qppu_id, valid), UVM_LOW)
            return;
        end
    end

    golden_tran = umma_trace[pc].make_mbshift_golden(umma_trace[pc].qppu_id, actual_tran);

    if (!golden_tran.compare(actual_tran)) begin
        print_error("handle_mbshift_pkt",
            $sformatf(
                "qppu%0d MBSHIFT packet mismatch, pc %0d\nGOLDEN:\n%s\nACTUAL:\n%s",
                qppu_id, pc, golden_tran.sprint(), actual_tran.sprint()), `__FILE__, `__LINE__);
    end
    else begin
        print_pass("handle_mbshift_pkt",
            $sformatf("qppu%0d MBSHIFT packet matches, pc %0d", qppu_id, pc), `__FILE__, `__LINE__);
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_mbshift_pkt qppu_id=%0d valid=%0d exit=fallthrough", qppu_id, valid), UVM_LOW)
endfunction


// Check one UOP's B-data group at last, not the whole UMMA instruction.
// The B path may prefetch before UOP issue; never infer its PC from the
// current entry, the last issued UOP, or the head of the UOP-done queue.
function void pscUmmaChecker::check_b_req_data_count(
    input int qid,
    input int pc,
    input bit last
);
    if ((qid < 0) || (qid >= 4)) begin
        print_error("check_b_req_data_count",
            $sformatf("B data request has illegal qppu id %0d, pc %0d", qid, pc),
            `__FILE__, `__LINE__);
        return;
    end

    if (b_req_data_count[qid] == 0) begin
        b_req_data_group_pc[qid]            = pc;
        b_req_data_expected_count[qid]      = 0;
        b_req_data_group_context_valid[qid] = 1'b1;

        if (!umma_trace.exists(pc)) begin
            print_error("check_b_req_data_count",
                $sformatf("qppu%0d B data request has unknown pc %0d", qid, pc),
                `__FILE__, `__LINE__);
            b_req_data_group_context_valid[qid] = 1'b0;
        end
        else if (umma_trace[pc].opcode != OPCODE_G_UMMA) begin
            print_error("check_b_req_data_count",
                $sformatf("qppu%0d B data request pc %0d is not G_UMMA", qid, pc),
                `__FILE__, `__LINE__);
            b_req_data_group_context_valid[qid] = 1'b0;
        end
        else begin
            // Snapshot this group's expectation from instruction metadata.
            // Packet data type, d_mode, local/remote and B reuse do not change
            // the 2/4 packets delivered to one QPPU for one UOP.
            b_req_data_expected_count[qid] = umma_trace[pc].sp ? 4 : 2;
        end
    end
    else if (pc != b_req_data_group_pc[qid]) begin
        print_error("check_b_req_data_count",
            $sformatf("qppu%0d B data pc changed before last: group pc %0d, request pc %0d, previous req_count %0d",
                      qid, b_req_data_group_pc[qid], pc, b_req_data_count[qid]),
            `__FILE__, `__LINE__);
        b_req_data_group_context_valid[qid] = 1'b0;
    end

    // Increment first: the last request is part of the group.
    b_req_data_count[qid]++;

    if (last) begin
        if ((b_req_data_expected_count[qid] != 0) &&
            (b_req_data_count[qid] != b_req_data_expected_count[qid])) begin
            print_error("check_b_req_data_count",
                $sformatf("qppu%0d B data last req_count mismatch: group pc %0d, last pc %0d, actual %0d, expected %0d",
                          qid, b_req_data_group_pc[qid], pc,
                          b_req_data_count[qid], b_req_data_expected_count[qid]),
                `__FILE__, `__LINE__);
        end
        else if (b_req_data_group_context_valid[qid]) begin
            print_pass("check_b_req_data_count",
                $sformatf("qppu%0d B data last req_count matches: pc %0d, actual %0d, expected %0d",
                          qid, pc, b_req_data_count[qid],
                          b_req_data_expected_count[qid]),
                `__FILE__, `__LINE__);
        end

        // Always resynchronize at the observed last, including an erroneous
        // group. Otherwise its count would contaminate the next UOP's group.
        b_req_data_count[qid]               = 0;
        b_req_data_group_pc[qid]            = -1;
        b_req_data_expected_count[qid]      = 0;
        b_req_data_group_context_valid[qid] = 1'b0;
    end
endfunction


function void pscUmmaChecker::per_ppumma2qppumma_task(
    psctQppuId qppu_id,
    pscQppuMmaTran m_item
);
    bit trans_valid;
    if(m_item.trans_type == pscvUop && (m_item.is_dummy == 1))
        trans_valid = 0;
    else
        trans_valid = 1;

    if (trans_valid) begin
        if (m_item.trans_type == pscvB) begin
            // The existing monitor emits one B transaction per data_valid
            // cycle. Use its PC only to identify instruction metadata; do not
            // compare the RTL payload against a copy of the same payload.
            check_b_req_data_count(qppu_id, m_item.pc, m_item.b.last);
        end
        else begin
            ppumma2qppumma_q[qppu_id][m_item.trans_type].push_back(m_item);
        end
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::per_ppumma2qppumma_task qppu_id=%0d m_item_null=%0b m_item_pc=%0d m_item_trans_type=%0d exit=fallthrough", qppu_id, (m_item == null), (m_item == null ? -1 : m_item.pc), (m_item == null ? -1 : int'(m_item.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::write_ppumma2qppumma_0_req_if(pscQppuMmaTran m_item);
    per_ppumma2qppumma_task(0, m_item);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_ppumma2qppumma_0_req_if m_item_null=%0b m_item_pc=%0d m_item_trans_type=%0d exit=fallthrough", (m_item == null), (m_item == null ? -1 : m_item.pc), (m_item == null ? -1 : int'(m_item.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::write_ppumma2qppumma_1_req_if(pscQppuMmaTran m_item);
    per_ppumma2qppumma_task(1, m_item);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_ppumma2qppumma_1_req_if m_item_null=%0b m_item_pc=%0d m_item_trans_type=%0d exit=fallthrough", (m_item == null), (m_item == null ? -1 : m_item.pc), (m_item == null ? -1 : int'(m_item.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::write_ppumma2qppumma_2_req_if(pscQppuMmaTran m_item);
    per_ppumma2qppumma_task(2, m_item);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_ppumma2qppumma_2_req_if m_item_null=%0b m_item_pc=%0d m_item_trans_type=%0d exit=fallthrough", (m_item == null), (m_item == null ? -1 : m_item.pc), (m_item == null ? -1 : int'(m_item.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::write_ppumma2qppumma_3_req_if(pscQppuMmaTran m_item);
    per_ppumma2qppumma_task(3, m_item);
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_ppumma2qppumma_3_req_if m_item_null=%0b m_item_pc=%0d m_item_trans_type=%0d exit=fallthrough", (m_item == null), (m_item == null ? -1 : m_item.pc), (m_item == null ? -1 : int'(m_item.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::write_ppumma2l1_req_if(pscL1lstxTran m_item);

    bit set_id;
    int pc;
    bit check_client;
    string event_name;

    set_id = m_item.set_id;
    pc     = m_item.pc;

    check_client = 1'b1;

    case (m_item.req_client)

        UMMA_REQ_A: begin
            event_name = "UMMA matrix-A L1 request";

            if (umma_trace.exists(pc) &&
                (umma_trace[pc].opcode != OPCODE_G_UMMA)) begin
                print_error(
                    "write_ppumma2l1_req_if",
                    $sformatf(
                        "A request pc %0d opcode is %s, expect G_UMMA",
                        pc,
                        umma_trace[pc].opcode.name()
                    )
                , `__FILE__, `__LINE__);
            end

            // Per-field packet compare against instruction-derived golden
            // values, mirroring RTL gc_ppu_mma_a_read_ctrl: static fields
            // (ls_vbase/client/decompress/is_half/data_type/swizzle/trans)
            // decode straight from the instruction; per-beat walk fields
            // (base_address/wr_row_id/wr_col_id/qppu_mask/last/entry_id/
            // set_id/wg_cnt) are NOT compared here - they follow the RTL
            // LS read walk state machine and are listed as unchecked.
            if (umma_trace.exists(pc)) begin
                bit expected_trans_en;
                umma_decompress_enum_t expected_decompress;
                umma_swiz_mode_enum_t expected_swizzle;
                umma_data_type_enum_t expected_data_type;
                bit [63:0] a_desc;

                if (umma_trace[pc].wg_cnt == 0)
                    a_desc = umma_trace[pc].cb2ppumma.a_ls_desc;
                else
                    a_desc = umma_trace[pc].dppu2ppumma.a_ls_desc;

                // ls_vbase: instruction LS virtual base (11-bit). The RTL
                // resolves it from its GAC ls_vbase table by the
                // local_bwg_id carried in the instruction's common pkt
                // (gc_ppu_mma_ls_vbase_table); neither the instruction beat
                // nor its payload carries it, so the monitor-sampled tran's
                // ls_vbase member is always 0. Golden therefore comes from
                // this checker's own mirror of the GAC table, seeded by the
                // GAC assign beats (gac_ls_vbase_table_sample); the tran's
                // value is only the fallback for a bwg whose alloc was
                // never seen (peer-PPU entry).
                if (m_item.a_ldlstmb.ls_vbase !=
                    gac_ls_vbase_lookup(umma_trace[pc].local_bwg_id,
                                        umma_trace[pc].ls_vbase[11:0])) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request ls_vbase mismatch for pc %0d: actual 0x%0h, expected 0x%0h (bwg_id=%0d)",
                                  pc, m_item.a_ldlstmb.ls_vbase,
                                  gac_ls_vbase_lookup(umma_trace[pc].local_bwg_id,
                                                       umma_trace[pc].ls_vbase[11:0]),
                                  umma_trace[pc].local_bwg_id), `__FILE__, `__LINE__);
                end

                // client: 0 for UMMA-A (1 = LDLSTMB).
                if (m_item.a_ldlstmb.client != 1'b0) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request client mismatch for pc %0d: actual %0d, expected 0 (UMMA-A)",
                                  pc, m_item.a_ldlstmb.client), `__FILE__, `__LINE__);
                end

                // data_type: kind decode (32b/16b/8b/4b), same as B path.
                expected_data_type = umma_trace[pc].decode_umma_src_data_type(umma_trace[pc].kind);
                if (m_item.a_ldlstmb.data_type != expected_data_type) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request data_type mismatch for pc %0d: actual %0d, expected %0d (kind=%0d)",
                                  pc, m_item.a_ldlstmb.data_type, expected_data_type,
                                  umma_trace[pc].kind), `__FILE__, `__LINE__);
                end

                // decompress: kind + a_type decode (E2M3->1, E2M1->2, else 0).
                expected_decompress = umma_decompress_enum_t'(
                    umma_trace[pc].decode_umma_decompress(
                        umma_trace[pc].kind,
                        umma_trace[pc].a_type));
                if (m_item.a_ldlstmb.decompress != expected_decompress) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request decompress mismatch for pc %0d: actual %0d, expected %0d (kind=%0d, a_type=%0d)",
                                  pc, m_item.a_ldlstmb.decompress, expected_decompress,
                                  umma_trace[pc].kind, umma_trace[pc].a_type), `__FILE__, `__LINE__);
                end

                // swizzle_mode: a_ls_desc[63:61].
                expected_swizzle = umma_swiz_mode_enum_t'(a_desc[63:61]);
                if (m_item.a_ldlstmb.swizzle_mode != expected_swizzle) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request swizzle_mode mismatch for pc %0d: actual %0d, expected %0d (a_ls_desc[63:61]=%0d)",
                                  pc, m_item.a_ldlstmb.swizzle_mode, expected_swizzle,
                                  a_desc[63:61]), `__FILE__, `__LINE__);
                end

                // trans_en: instruction a_trans (wg_cnt selects the source
                // descriptor set); the old standalone check is folded here.
                if (umma_trace[pc].wg_cnt == 0)
                    expected_trans_en = umma_trace[pc].cb2ppumma.a_trans;
                else
                    expected_trans_en = umma_trace[pc].dppu2ppumma.a_trans;

                if (m_item.a_ldlstmb.trans_en != expected_trans_en) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("A request trans_en mismatch for pc %0d: actual %0d, expected %0d (a_trans %0d, data_type %0d)",
                                  pc, m_item.a_ldlstmb.trans_en, expected_trans_en,
                                  expected_trans_en, umma_trace[pc].data_type), `__FILE__, `__LINE__);
                end
            end
        end

        UMMA_REQ_B: begin
            event_name = "UMMA matrix-B L1 request";
            // Catch a B request at the real transaction monitor, even if no
            // delayed B-lane allocation debug event is observed afterward.
            b_buffer_checker.observe_b_l1_req(pc);

            if (umma_trace.exists(pc) &&
                (umma_trace[pc].opcode != OPCODE_G_UMMA)) begin
                print_error(
                    "write_ppumma2l1_req_if",
                    $sformatf(
                        "B request pc %0d opcode is %s, expect G_UMMA",
                        pc,
                        umma_trace[pc].opcode.name()
                    )
                , `__FILE__, `__LINE__);
            end

            // Field comparison against instruction-derived golden values.
            // entry_id, last, is_normal, is_shift are RTL-determined and
            // cannot be predicted from the instruction, so they are excluded.
            if (umma_trace.exists(pc)) begin
                bit expected_trans_en;
                umma_swiz_mode_enum_t expected_swizzle;
                umma_decompress_enum_t expected_decompress;
                if (umma_trace[pc].wg_cnt == 0)
                    expected_trans_en = umma_trace[pc].b_trans;
                else
                    expected_trans_en = umma_trace[pc].b_trans;

                if (m_item.b.trans_en != expected_trans_en) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("B request trans_en mismatch for pc %0d: actual %0d, expected %0d (b_trans %0d, data_type %0d)",
                                  pc, m_item.b.trans_en, expected_trans_en,
                                  (umma_trace[pc].wg_cnt == 0) ? umma_trace[pc].b_trans : umma_trace[pc].b_trans,
                                  umma_trace[pc].data_type), `__FILE__, `__LINE__);
                end
                expected_swizzle = umma_swiz_mode_enum_t'(umma_trace[pc].b_ls_desc[63:61]);
                if (m_item.b.swizzle_mode != expected_swizzle) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("B request swizzle_mode mismatch for pc %0d: actual %0d, expected %0d (b_ls_desc[63:61]=%0d)",
                                  pc, m_item.b.swizzle_mode, expected_swizzle,
                                  umma_trace[pc].b_ls_desc[63:61]), `__FILE__, `__LINE__);
                end
                expected_decompress = umma_decompress_enum_t'(
                    umma_trace[pc].decode_umma_decompress(
                        umma_trace[pc].kind,
                        umma_trace[pc].b_type));
                if (m_item.b.decompress != expected_decompress) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("B request decompress mismatch for pc %0d: actual %0d, expected %0d (kind=%0d, b_type=%0d)",
                                  pc, m_item.b.decompress, expected_decompress,
                                  umma_trace[pc].kind, umma_trace[pc].b_type), `__FILE__, `__LINE__);
                end
                if (m_item.b.data_type != umma_trace[pc].data_type) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("B request data_type mismatch for pc %0d: actual %0d, expected %0d (kind=%0d)",
                                  pc, m_item.b.data_type, umma_trace[pc].data_type,
                                  umma_trace[pc].kind), `__FILE__, `__LINE__);
                end
                // if (m_item.b.base_address != umma_trace[pc].b_ls_desc[13:0]) begin
                //     print_error("write_ppumma2l1_req_if",
                //         $sformatf("B request base_address mismatch for pc %0d: actual 0x%0h, expected 0x%0h (b_ls_desc[13:0])",
                //                   pc, m_item.b.base_address, umma_trace[pc].b_ls_desc[13:0]));
                // end
                // ls_vbase golden comes from the GAC table mirror, not the
                // monitor-sampled tran (see the A request compare above).
                if (m_item.b.ls_vbase !=
                    gac_ls_vbase_lookup(umma_trace[pc].local_bwg_id,
                                        umma_trace[pc].ls_vbase[11:0])) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("B request ls_vbase mismatch for pc %0d: actual 0x%0h, expected 0x%0h (bwg_id=%0d)",
                                  pc, m_item.b.ls_vbase,
                                  gac_ls_vbase_lookup(umma_trace[pc].local_bwg_id,
                                                       umma_trace[pc].ls_vbase[11:0]),
                                  umma_trace[pc].local_bwg_id), `__FILE__, `__LINE__);
                end
            end
        end

        UMMA_REQ_LDLSTMB: begin
            event_name = "LDLSTMB L1 request";

            if (umma_trace.exists(pc) &&
                (umma_trace[pc].opcode != OPCODE_G_LDLSTMB)) begin
                print_error(
                    "write_ppumma2l1_req_if",
                    $sformatf(
                        "LDLSTMB request pc %0d opcode is %s, expect G_LDLSTMB",
                        pc,
                        umma_trace[pc].opcode.name()
                    )
                , `__FILE__, `__LINE__);
            end
        end

        default: begin
            check_client = 1'b0;
        end

    endcase

    if (check_client) begin
        if (!umma_trace.exists(pc)) begin
            print_error(
                "write_ppumma2l1_req_if",
                $sformatf(
                    "%s has no instruction trace, pc %0d",
                    event_name,
                    pc
                )
            , `__FILE__, `__LINE__);
        end
    end



    // Record the first observed A request per instruction without waiting for
    // a set-available pulse. Later beats remain legal while the old set owner
    // is still running. The last-beat queue below is used only to pair rd_done.
    if ((m_item.req_client == UMMA_REQ_A) && !l1_a_req_seen.exists(pc)) begin
        l1_a_req_seen[pc] = 1'b1;
        l1_a_pending_done[pc] = 1'b1;
        l1_a_pending_owner_q[set_id].push_back(m_item);
        `uvm_info("L1_A_STATE",
            $sformatf("first A req: l1_a_pending_done[%0d] 0->1, queued to pending_owner_q[set %0d], entry_id %0d (owner_valid=%0d active=%0d owner_pc=%0d)",
                      pc, set_id, m_item.entry_id,
                      l1_a_set_owner_valid[set_id], l1_a_set_active[set_id],
                      l1_a_set_owner_pc[set_id]), UVM_LOW)
        seq_monitor_mark_req(pscvA, pc);
    end

    // Only matrix-A requests are consumed by mma2l1_a_available_check().
    // LDLSTMB is compared against its per-PC golden queue below, while B is
    // handled by the B/B2B paths. Do not retain B or LDLSTMB forever in this
    // A-transfer queue.
    if (m_item.req_client == UMMA_REQ_A && m_item.last) begin
        ppumma2l1_last_req_q[UMMA_REQ_A][set_id].push_back(m_item);
    end
    else if (!(m_item.req_client inside {
                   UMMA_REQ_B,
                   UMMA_REQ_LDLSTMB,
                   UMMA_REQ_DATA,
                   UMMA_REQ_A
               })) begin
        print_error("write_ppumma2l1_req_if",
            $sformatf("Unexpected req_client %0d", m_item.req_client), `__FILE__, `__LINE__);
    end

    if(!m_item.req_client inside{ UMMA_REQ_B , UMMA_REQ_DATA})
        ppumma2l1_b2b_chk_q.push_back(m_item);

    if (m_item.req_client == UMMA_REQ_LDLSTMB) begin
        int ldlstmb_pc;
        pscL1lstxTran golden_req;

        ldlstmb_pc = m_item.pc;

        if (!golden_ldlstmb_l1_req_q.exists(ldlstmb_pc) ||
            (golden_ldlstmb_l1_req_q[ldlstmb_pc].size() == 0)) begin
            print_error("write_ppumma2l1_req_if",
                $sformatf("Unexpected LDLSTMB L1 req for pc %0d, no golden entry pending",
                          ldlstmb_pc), `__FILE__, `__LINE__);
        end
        else begin
            golden_req = golden_ldlstmb_l1_req_q[ldlstmb_pc][0];

            if (!golden_req.compare(m_item)) begin
                print_error("write_ppumma2l1_req_if",
                    $sformatf("LDLSTMB L1 req mismatch for pc %0d\nGOLDEN:\n%s\nACTUAL:\n%s",
                              ldlstmb_pc,
                              golden_req.sprint(),
                              m_item.sprint()), `__FILE__, `__LINE__);
            end

            ldlstmb_qppu_served_mask[ldlstmb_pc] |=
                m_item.a_ldlstmb.qppu_mask;
            void'(golden_ldlstmb_l1_req_q[ldlstmb_pc].pop_front());
            ldlstmb_golden_beats_remaining[ldlstmb_pc]--;

            if (ldlstmb_golden_beats_remaining[ldlstmb_pc] < 0) begin
                print_error("write_ppumma2l1_req_if",
                    $sformatf("LDLSTMB pc %0d received too many L1 requests",
                              ldlstmb_pc), `__FILE__, `__LINE__);
            end

            `uvm_info("UMMA CHECKER",
                $sformatf("LDLSTMB pc %0d matched golden beat: shape %0d wg_cnt %0d last %0d qppu_mask %04b, served_mask %04b, beats_remaining %0d",
                          ldlstmb_pc,
                          m_item.a_ldlstmb.is_4x256b,
                          m_item.a_ldlstmb.wg_cnt,
                          m_item.a_ldlstmb.last,
                          m_item.a_ldlstmb.qppu_mask,
                          ldlstmb_qppu_served_mask[ldlstmb_pc],
                          ldlstmb_golden_beats_remaining[ldlstmb_pc]),
                UVM_LOW)

            // Completion is determined by this instruction's expected queue,
            // not by an early/malformed actual last bit. This preserves the
            // context after a last mismatch and avoids corrupting another PC.
            if (golden_ldlstmb_l1_req_q[ldlstmb_pc].size() == 0) begin
                if (ldlstmb_golden_beats_remaining[ldlstmb_pc] != 0) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("LDLSTMB pc %0d queue/beat-count mismatch: remaining %0d",
                                  ldlstmb_pc,
                                  ldlstmb_golden_beats_remaining[ldlstmb_pc]), `__FILE__, `__LINE__);
                end
                if (ldlstmb_qppu_served_mask[ldlstmb_pc] != 4'b1111) begin
                    print_error("write_ppumma2l1_req_if",
                        $sformatf("LDLSTMB pc %0d completed but not all QPPUs were served: served_mask %04b",
                                  ldlstmb_pc,
                                  ldlstmb_qppu_served_mask[ldlstmb_pc]), `__FILE__, `__LINE__);
                end

                golden_ldlstmb_l1_req_q.delete(ldlstmb_pc);
                ldlstmb_qppu_served_mask.delete(ldlstmb_pc);
                ldlstmb_golden_beats_remaining.delete(ldlstmb_pc);
            end
        end
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_ppumma2l1_req_if m_item_null=%0b exit=fallthrough", (m_item == null)), UVM_LOW)
endfunction


function void pscUmmaChecker::write_rm2ppumma_req_if(pscPpusRmTran m_item);
    // TODO: Add RM -> PPU MMA checker when needed.
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::write_rm2ppumma_req_if m_item_null=%0b exit=fallthrough", (m_item == null)), UVM_LOW)
endfunction

task pscUmmaChecker::entry_id_check();

    dppu_mma2ppu_mma_instr_info_t        instr_info;
    dppu_mma2ppu_mma_instr_common_info_t common_info;
    bit [`UMMA_ENTRY_ID_WIDTH-1:0]          entry_id;
    pscUmmaTran                          inst;
    bit                                  set_id;
    if(psd2mma_vif.mon_ck.umma_instr_valid) begin

        instr_info  = psd2mma_vif.mon_ck.umma_instr_bundle;
        common_info = psd2mma_vif.mon_ck.umma_instr_common_info;
        entry_id    = psd2mma_vif.mon_ck.umma_instr_entry_id_nxt;
        set_id      = psd2mma_vif.mon_ck.umma_instr_a_set_id_nxt;
        if (entry_id >= `UMMA_ENTRY_NUM) begin
            print_error("entry_id_check",
                $sformatf("Illegal entry_id %0d; expected 0 through %0d",
                          entry_id, `UMMA_ENTRY_NUM - 1), `__FILE__, `__LINE__);
            return;
        end
        
        if (psd2ppumma_q[common_info.wg_cnt].size() == 0) begin
            print_error("entry_id_check",
                $sformatf("umma_instr_valid but psd2ppumma_q[%0d] is empty",
                          common_info.wg_cnt), `__FILE__, `__LINE__);
            return;
        end

        inst = psd2ppumma_q[common_info.wg_cnt].pop_front();

        if (!umma_trace.exists(inst.pc)) begin
            print_error("entry_id_check",
                $sformatf("Can not find umma_trace for pc %0d", inst.pc), `__FILE__, `__LINE__);
            return;
        end

        umma_trace[inst.pc].trace_entry_id(entry_id, entry_vld_vec);
        // RTL A-reuse verdict on this very accept cycle: the DUT's own
        // umma_instr_a_reuse_hit is the AUTHORITATIVE A/Meta/SFA hit/miss
        // decision for every later checker path (uop ownership, src gating).
        umma_trace[inst.pc].rtl_a_reuse_hit = psd2mma_vif.mon_ck.umma_instr_a_reuse_hit;
        `uvm_info(get_type_name(), $sformatf(
            "RTL A reuse verdict: pc %0d rtl_a_reuse_hit %0d",
            inst.pc, umma_trace[inst.pc].rtl_a_reuse_hit), UVM_LOW)
        // Compare against the independently derived bench prediction.
        a_reuse_check(inst.pc);
        // The RTL-selected A set is available at umma_instr_valid, before
        // source request or first UOP. Keep it in the per-instruction trace
        // for all QPPUs, including a first UOP that is also the last UOP.
        // This only records the selected ID; it does not allocate or mark ready.
        if (umma_trace[inst.pc].need_rsrc(pscvA)) begin
            for (int qid = 0; qid < 4; qid++) begin
                umma_trace[inst.pc].record_golden_rsrc_set_id(pscvA, qid, int'(set_id));
            end
        end
        umma_trace[inst.pc].rsrc_age = rsrc_age;
        rsrc_age ++;
        // Dependency state and theoretical D writes were registered at
        // newInstr time. Entry allocation only binds this instruction to the
        // RTL entry_id; registering again here would double the refcounts.

        entry2pc[entry_id]     = inst.pc;
        entry2pc_vld[entry_id] = 1'b1;

        b_buffer_checker.observe_instr_register(
            inst.pc,
            inst.b_keep,
            inst.b_reuse,
            inst.b_buf_sel,
            inst.ws,
            inst.wg_cnt,
            inst.sp,
            inst.n_size,
            umma_trace[inst.pc].d_mode,
            inst.max_shift,
            inst.ppu_id,
            {inst.qppu_id[1:0], inst.group_number[3:0]},
            inst.kind,
            inst.b_type,
            inst.m_size,
            inst.b_trans,
            inst.b_ls_desc[63:61]
        );
        `uvm_info(get_type_name(), $sformatf("Get Umma Instr Valid %s", inst.sprint()), UVM_LOW)

        // Record the accepted instruction for the A/Meta/SFA keep-reuse
        // sequence monitor (umma_instr_valid order).
        seq_monitor_record(inst.pc);
    end

endtask


task pscUmmaChecker::entry_clear_check();
    // RTL asserts umma_instr_entry_N_clear when entry N is deallocated.
    // Use these signals to release the checker's entry table directly,
    // replacing the former release_entry_id call in handle_uop_issue.
    bit entry_clear[`UMMA_ENTRY_NUM];
    int entry_id;
    int pc;

    entry_clear[0] = psd2mma_vif.mon_ck.umma_instr_entry_0_clear;
    entry_clear[1] = psd2mma_vif.mon_ck.umma_instr_entry_1_clear;
    entry_clear[2] = psd2mma_vif.mon_ck.umma_instr_entry_2_clear;
//    entry_clear[3] = psd2mma_vif.mon_ck.umma_instr_entry_3_clear;
//    entry_clear[4] = psd2mma_vif.mon_ck.umma_instr_entry_4_clear;

    for (entry_id = 0; entry_id < `UMMA_ENTRY_NUM; entry_id++) begin
        if (entry_clear[entry_id]) begin
            if (entry2pc_vld[entry_id]) begin
                pc = entry2pc[entry_id];

                entry_vld_vec[entry_id] = 1'b0;
                entry2pc_vld[entry_id]  = 1'b0;
                entry2pc[entry_id]      = 0;

                if (umma_trace.exists(pc)) begin
                    umma_trace[pc].entry_id_release_done = 1'b1;
                end

                // Entry deallocated: finalize the A/Meta/SFA keep-reuse
                // sequence check for this instruction.
                seq_monitor_check(pc);

                print_pass("entry_clear_check",
                    $sformatf("Entry %0d cleared by RTL, pc %0d released",
                              entry_id, pc), `__FILE__, `__LINE__);
            end
        end
    end
endtask


// The PPU->L1 request is independent of the CBData availability pulse.
// A slot notification releases the OLD generation and authorizes a later
// CBData transfer. CBData's internal request itself is not observable here.
task pscUmmaChecker::mma2l1_a_available_check(bit set_id);

    bit set_done;
    bit release_ok;
    bit in_chain;
    int owner_pc;
    pscL1lstxTran a_req;
    pscsUmmaSeqEntry prev;
    pscsUmmaSeqEntry curr;



    // One-cycle delay on the RTL available pulse: the RTL release is keyed to
    // the e3 early uop done, which leads the e0 issue interface the uop checks
    // sample by up to 3 cycles. Delaying the pulse keeps the generation swap
    // (release + rebind) from racing the still-arriving last-uop observations
    // of the released generation.
    
    available_pulse[set_id] = available_pulse_d[set_id];
    available_pulse_d[set_id] = available_pulse_raw[set_id];
    set_done = mma2l1_vif.mon_ck.cbdata2ppu_mma_a_rd_done &&
               (mma2l1_vif.mon_ck.cbdata2ppu_mma_a_rd_pkt.set_id == set_id);

    // This runs before any QPPU done handlers. Thus a last QPPU done in the
    // same sampled cycle is deliberately NOT sufficient to release the set.
    if (available_pulse[set_id]) begin
        if (l1_a_set_owner_valid[set_id]) begin
            owner_pc = l1_a_set_owner_pc[set_id];
            release_ok = 1'b1;
            l1_a_set_users[set_id][owner_pc] = 1'b1;

            // Include accepted, not-yet-issued reuse instructions. Reuse is
            // decided against the immediate predecessor in the same WG
            // stream; a fresh A request terminates the old generation.
            in_chain = 1'b0;
            if (umma_trace.exists(owner_pc)) begin
                for (int i = 0; i < umma_seq_q.size(); i++) begin
                    curr = umma_seq_q[i];
                    if (!in_chain) begin
                        if (curr.pc == owner_pc) begin
                            in_chain = 1'b1;
                            prev = curr;
                        end
                    end
                    else if (!l1_a_req_seen.exists(curr.pc) &&
                             !curr.a_req_sent && seq_monitor_reuse_ok(curr, prev)) begin
                        l1_a_set_users[set_id][curr.pc] = 1'b1;
                        prev = curr;
                    end
                    else break;
                end
            end

            if (!in_chain) begin
                print_error("mma2l1_a_available_check",
                    $sformatf("A set %0d owner pc %0d has no accepted-instruction sequence; reuse users are unknown", set_id, owner_pc),
                    `__FILE__, `__LINE__);
                release_ok = 1'b0;
            end
            foreach (l1_a_set_users[s, pc]) begin
                if (s != set_id) continue;
                if (!umma_trace.exists(pc)) begin
                    print_error("mma2l1_a_available_check",
                        $sformatf("A set %0d release: missing instruction trace pc %0d", set_id, pc),
                        `__FILE__, `__LINE__);
                    release_ok = 1'b0;
                end
                else if (!umma_trace[pc].is_all_rsrc_release_done()) begin
                    print_error("mma2l1_a_available_check",
                        $sformatf("A set %0d released before user pc %0d released all resources (owner pc %0d)",
                                  set_id, pc, owner_pc), `__FILE__, `__LINE__);
                    release_ok = 1'b0;
                end
            end
            if (release_ok)
                print_pass("mma2l1_a_available_check",
                    $sformatf("A set %0d released after all users released all resources, owner pc %0d", set_id, owner_pc),
                    `__FILE__, `__LINE__);

            // A valid pulse ends reuse of this LS-loaded generation even when
            // the completion check failed. Do not touch unrelated owners.
            for (int qid = 0; qid < 4; qid++) begin
                if (qppu_rsrc_manage[qid][pscvA].rsrc_states.exists(set_id) &&
                    l1_a_set_users[set_id].exists(
                        qppu_rsrc_manage[qid][pscvA].rsrc_states[set_id].pc))
                    qppu_rsrc_manage[qid][pscvA].rsrc_states.delete(set_id);
                if (qppu_rsrc_manage[qid][pscvA].set_keep.exists(set_id) &&
                    l1_a_set_users[set_id].exists(
                        qppu_rsrc_manage[qid][pscvA].set_keep[set_id].pc))
                    qppu_rsrc_manage[qid][pscvA].set_keep.delete(set_id);
            end
            l1_a_set_owner_valid[set_id] = 1'b0;
            l1_a_set_owner_pc[set_id] = -1;
            l1_a_set_users[set_id].delete();
            l1_a_set_active[set_id] = 1'b0;
            l1_a_set_active_pc[set_id] = -1;
            l1_a_set_active_entry_id[set_id] = -1;
            `uvm_info("L1_A_STATE",
                $sformatf("release by available pulse: set %0d owner_valid 1->0, active 1->0, owner_pc %0d cleared",
                          set_id, owner_pc), UVM_LOW)
        end
        // Store the notification even if no PPU->L1 request has appeared yet.
        l1_a_set_available_credit[set_id] = 1'b1;
    end

    // Bind the next observed PPU request to the now-available generation.
    // This is checker bookkeeping, not a restriction on issuing L1 requests.
    // A done is also sufficient observation to bind, since the internal
    // CBData request/handshake is not visible at this checker boundary.
    if (!l1_a_set_owner_valid[set_id] &&
        (l1_a_set_available_credit[set_id] || set_done) &&
        (l1_a_pending_owner_q[set_id].size() > 0)) begin
        a_req = l1_a_pending_owner_q[set_id].pop_front();
        l1_a_set_available_credit[set_id] = 1'b0;
        l1_a_set_owner_valid[set_id] = 1'b1;
        l1_a_set_owner_pc[set_id] = a_req.pc;
        l1_a_set_users[set_id][a_req.pc] = 1'b1;
        l1_a_set_active[set_id] = 1'b1;
        l1_a_set_active_pc[set_id] = a_req.pc;
        l1_a_set_active_entry_id[set_id] = a_req.entry_id;
        `uvm_info("L1_A_STATE",
            $sformatf("bind owner: set %0d owner_valid 0->1 (pc %0d entry %0d), active 0->1, credit consumed",
                      set_id, a_req.pc, a_req.entry_id), UVM_LOW)
        allocate_l1_a_set_resource(set_id, a_req);
    end

    // Each CBData A rd_done denotes the last return for one instruction.
    if (set_done) begin
        if (ppumma2l1_last_req_q[UMMA_REQ_A][set_id].size() == 0) begin
            print_error("mma2l1_a_available_check",
                $sformatf("A set %0d rd_done without a queued last A request", set_id), `__FILE__, `__LINE__);
            return;
        end
        a_req = ppumma2l1_last_req_q[UMMA_REQ_A][set_id].pop_front();
        if (!l1_a_set_active[set_id] ||
            a_req.pc != l1_a_set_active_pc[set_id] ||
            a_req.entry_id != l1_a_set_active_entry_id[set_id] ||
            a_req.entry_id != mma2l1_vif.mon_ck.cbdata2ppu_mma_a_rd_pkt.entry_id) begin
            print_error("mma2l1_a_available_check",
                $sformatf("A set %0d rd_done mismatch: queued pc %0d entry %0d, active %0b pc %0d entry %0d, returned entry %0d",
                          set_id, a_req.pc, a_req.entry_id, l1_a_set_active[set_id],
                          l1_a_set_active_pc[set_id], l1_a_set_active_entry_id[set_id],
                          mma2l1_vif.mon_ck.cbdata2ppu_mma_a_rd_pkt.entry_id),
                `__FILE__, `__LINE__);
        end
        else begin
            l1_a_pending_done[a_req.pc] = 1'b0;
            mark_a_set_write_done_all_qppu(set_id, a_req);
            l1_a_set_active[set_id] = 1'b0;
            l1_a_set_active_pc[set_id] = -1;
            l1_a_set_active_entry_id[set_id] = -1;
            `uvm_info("L1_A_STATE",
                $sformatf("a_rd_done: set %0d active 1->0 (was pc %0d), l1_a_pending_done[%0d] 1->0",
                          set_id, a_req.pc, a_req.pc), UVM_LOW)
        end
    end
endtask


function void pscUmmaChecker::mark_a_set_write_done_all_qppu(
    input bit          set_id,
    input pscL1lstxTran a_req
);

    int pc;

    pc = a_req.pc;

    if (!umma_trace.exists(pc)) begin
        print_error("mark_a_set_write_done_all_qppu",
            $sformatf(
                "A set %0d write done, but can not find umma_trace for pc %0d",
                set_id,
                pc
            )
        , `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::mark_a_set_write_done_all_qppu set_id=%0d a_req_null=%0b exit=return_void", set_id, (a_req == null)), UVM_LOW)
            return;
        end
    end

    umma_trace[pc].mark_a_l1_write_done_all_qppu();

    // L1 A path data becomes ready only after cbdata dec of the last beat.
    // The set generation was associated with this instruction separately;
    // data readiness is established by this rd_done only.
    print_pass("mark_a_set_write_done_all_qppu",
        $sformatf("A set %0d L1 path write done, pc %0d", set_id, pc), `__FILE__, `__LINE__);

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::mark_a_set_write_done_all_qppu set_id=%0d a_req_null=%0b exit=fallthrough", set_id, (a_req == null)), UVM_LOW)
endfunction


function void pscUmmaChecker::allocate_l1_a_set_resource(
    input bit          set_id,
    input pscL1lstxTran a_req
);

    int pc;
    pscsUmmaRsrcInstrInfo instr_info;

    pc = a_req.pc;

    if (!umma_trace.exists(pc)) begin
        print_error("allocate_l1_a_set_resource",
            $sformatf(
                "A set %0d allocation observed, but can not find umma_trace for pc %0d",
                set_id,
                pc
            )
        , `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::allocate_l1_a_set_resource set_id=%0d a_req_null=%0b exit=return_void", set_id, (a_req == null)), UVM_LOW)
            return;
        end
    end

    instr_info = make_rsrc_instr_info(pc);

    // L1 A path: mark A req as sent for all QPPUs. L1 path has no
    // per-QPPU A source request; the LS read req (req_client == UMMA_REQ_A)
    // is the send flag.
    umma_trace[pc].mark_a_l1_req_sent();

    // L1 A read req observed: mark A sent for the sequence monitor.
    seq_monitor_mark_req(pscvA, pc);

    // L1 A path occupies the per-QPPU A set and may update A keep state.
    // This is allocation only. It does not mean A data is ready for uop issue.
    for (int qid = 0; qid < 4; qid++) begin
        qppu_rsrc_manage[qid][pscvA].set_rsrc_alloc_check(
            set_id,
            instr_info
        );

        // Keep the instruction-time set binding. A later L1 allocation is
        // checked against it and must not replace it.
        void'(umma_trace[pc].check_instr_a_set_id(qid, int'(set_id), "L1 A allocation"));
    end

    print_pass("allocate_l1_a_set_resource",
        $sformatf("A set %0d L1 path resource allocated, pc %0d", set_id, pc), `__FILE__, `__LINE__);

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::allocate_l1_a_set_resource set_id=%0d a_req_null=%0b exit=fallthrough", set_id, (a_req == null)), UVM_LOW)
endfunction


function void pscUmmaChecker::handle_inst_dep_events(
    input int qid,
    input bit mbshift_valid,
    input bit mbshift_wg_cnt,
    input int mbshift_group_id,
    input bit [31:0] mbshift_mb_address,
    input int mbshift_pc,
    input bit mbshift_done,
    input bit mbshift_done_wg_cnt,
    input int mbshift_done_group_id,
    input bit ldlstmb_done,
    input bit ldlstmb_done_wg_cnt,
    input int ldlstmb_done_group_id
);

    if (mbshift_valid) begin

        if (!umma_trace.exists(mbshift_pc)) begin
            print_error(
                "handle_inst_dep_events",
                $sformatf(
                    "MBSHIFT request has no instruction trace, pc %0d qppu%0d wg_cnt %0d",
                    mbshift_pc,
                    qid,
                    mbshift_wg_cnt
                )
            , `__FILE__, `__LINE__);
        end
        else begin
            if (umma_trace[mbshift_pc].wg_cnt != mbshift_wg_cnt) begin
                print_error(
                    "handle_inst_dep_events",
                    $sformatf(
                        "MBSHIFT wg_cnt mismatch: packet %0d trace %0d, pc %0d qppu%0d",
                        mbshift_wg_cnt,
                        umma_trace[mbshift_pc].wg_cnt,
                        mbshift_pc,
                        qid
                    )
                , `__FILE__, `__LINE__);
            end
        end
    end


    // UMMA -> MBSHIFT column dependency check.
    // Per ISA spec: MBSHIFT operates on 8 columns starting at mb_address[15:0].
    // If any pending UMMA has unfinished D writes (RAW) or unfinished A/Meta/SFA
    // source reads (WAR) on those columns, MBSHIFT must not be issued.
    if (mbshift_valid &&
        !mbshift_dep_check_done[mbshift_wg_cnt][mbshift_pc]) begin
        bit [511:0] mbshift_read_column_mask;
        bit [511:0] mbshift_write_column_mask;
        int base_col;

        mbshift_read_column_mask  = '0;
        mbshift_write_column_mask = '0;
        base_col = int'(mbshift_mb_address[15:0]);

        for (int i = 0; i < 8; i++) begin
            int col;
            col = base_col + i;
            if (col >= 0 && col < 512) begin
                mbshift_read_column_mask[col]  = 1'b1;
                mbshift_write_column_mask[col] = 1'b1;
            end
        end

        void'(inst_dep_checker.check_umma_mbshift_issue(
            mbshift_wg_cnt,
            mbshift_read_column_mask,
            mbshift_write_column_mask,
            mbshift_pc
        ));

        mbshift_dep_check_done[mbshift_wg_cnt][mbshift_pc] = 1'b1;
    end

    inst_dep_checker.observe_mbshift_issue(
        qid,
        mbshift_valid,
        mbshift_wg_cnt,
        mbshift_group_id,
        mbshift_pc
    );

    inst_dep_checker.observe_mbshift_done(
        qid,
        mbshift_done,
        mbshift_done_wg_cnt,
        mbshift_done_group_id
    );

    inst_dep_checker.observe_ldlstmb_done(
        qid,
        ldlstmb_done,
        ldlstmb_done_wg_cnt,
        ldlstmb_done_group_id
    );

    if (mbshift_valid || mbshift_done || ldlstmb_done) begin
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_inst_dep_events qid=%0d mbshift_valid=%0d mbshift_wg_cnt=%0d mbshift_group_id=%0d mbshift_mb_address=0x%0h mbshift_pc=%0d mbshift_done=%0d mbshift_done_wg_cnt=%0d mbshift_done_group_id=%0d ldlstmb_done=%0d ldlstmb_done_wg_cnt=%0d ldlstmb_done_group_id=%0d exit=fallthrough", qid, mbshift_valid, mbshift_wg_cnt, mbshift_group_id, mbshift_mb_address, mbshift_pc, mbshift_done, mbshift_done_wg_cnt, mbshift_done_group_id, ldlstmb_done, ldlstmb_done_wg_cnt, ldlstmb_done_group_id), UVM_LOW)
    end
endfunction

function void pscUmmaChecker::handle_src_req_taken(
    input int                  qid,
    input psceQppuMmaTransType rsrc_type,
    input bit                  valid,
    input bit                  taken,
    input int                  entry_id,
    input int                  set_id,
    input bit [31:0]           mb_address
);

    int pc;
    int column_id;
    bit [511:0] src_read_column_mask;

    // Dependency is checked when MMA CTRL asserts source-request valid.
    // taken is generated by the downstream consumer and must not delay the
    // observation of an illegal request.
    if (!valid) begin
        begin
            return;
        end
    end

    if (entry_id < 0 || entry_id >= `UMMA_ENTRY_NUM) begin
        print_error("handle_src_req_taken",
            $sformatf("%s req taken with illegal entry_id %0d, qppu%0d",
                      rsrc_type.name(), entry_id, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_req_taken qid=%0d rsrc_type=%0d valid=%0d taken=%0d entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", qid, rsrc_type, valid, taken, entry_id, set_id, mb_address), UVM_LOW)
            return;
        end
    end

    if (!entry2pc_vld[entry_id]) begin
        print_error("handle_src_req_taken",
            $sformatf("%s req taken with unknown entry_id %0d, qppu%0d",
                      rsrc_type.name(), entry_id, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_req_taken qid=%0d rsrc_type=%0d valid=%0d taken=%0d entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", qid, rsrc_type, valid, taken, entry_id, set_id, mb_address), UVM_LOW)
            return;
        end
    end

    pc = entry2pc[entry_id];

    if (!umma_trace.exists(pc)) begin
        print_error("handle_src_req_taken",
            $sformatf("%s req taken but umma_trace does not exist, pc %0d qppu%0d",
                      rsrc_type.name(), pc, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_req_taken qid=%0d rsrc_type=%0d valid=%0d taken=%0d entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", qid, rsrc_type, valid, taken, entry_id, set_id, mb_address), UVM_LOW)
            return;
        end
    end

    // Both MBSHIFT -> UMMA and LDLSTMB -> UMMA are checked only when UMMA
    // actually sends an MMA-buffer source read. Pending instructions from a
    // different group_id are ignored by the dependency key.
    // UMMA -> UMMA only check 
    if (rsrc_type inside {pscvUop,pscvA, pscvMeta, pscvSfa, pscvSfb}) begin
        src_read_column_mask = '0;
        column_id = int'(mb_address[15:0]);

        if(rsrc_type == pscvUop)begin
            if ((column_id >= 0) && (column_id < 512)) begin
                src_read_column_mask[column_id] = 1'b1;

                void'(inst_dep_checker.check_umma_d_src_read(
                    umma_trace[pc].wg_cnt,
                    pc,
                    src_read_column_mask
                ));
                inst_dep_checker.update_umma_src_read_columns(
                    umma_trace[pc].wg_cnt,
                    pc,
                    src_read_column_mask
                );
            end
            else begin
                print_error("handle_src_req_taken",
                    $sformatf("%s source MB column %0d is outside normalized 0~511 range, pc %0d qppu%0d",
                            rsrc_type.name(), column_id, pc, qid), `__FILE__, `__LINE__);
            end
        end
        
        void'(inst_dep_checker.check_umma_mbshift_dependency(
            umma_trace[pc].wg_cnt,
            inst_dep_checker.make_group_id(
                umma_trace[pc].qppu_id,
                umma_trace[pc].group_number
            ),
            pc,
            $sformatf("%s MB source read", rsrc_type.name())
        ));

        void'(inst_dep_checker.check_umma_ldlstmb_dependency(
            umma_trace[pc].wg_cnt,
            inst_dep_checker.make_group_id(
                umma_trace[pc].qppu_id,
                umma_trace[pc].group_number
            ),
            pc,
            $sformatf("%s MB source read", rsrc_type.name())
        ));
    end

    // Bookkeeping fires on valid alone; taken is bench behavior and not used.
    umma_trace[pc].trace_src_req_taken(
        rsrc_type,
        qid,
        entry_id,
        set_id,
        mb_address
    );

    // A/Meta/SFA src read req observed: mark it sent for the sequence monitor.
    seq_monitor_mark_req(rsrc_type, pc);

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_src_req_taken qid=%0d rsrc_type=%0d valid=%0d taken=%0d entry_id=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", qid, rsrc_type, valid, taken, entry_id, set_id, mb_address), UVM_LOW)
endfunction


function void pscUmmaChecker::handle_src_rd_done(
    input int                  qid,
    input psceQppuMmaTransType rsrc_type,
    input bit                  done,
    input int                  entry_id,
    input int                  set_id
);

    int pc;

    if (!done) begin
        begin
            return;
        end
    end

    if (entry_id < 0 || entry_id >= `UMMA_ENTRY_NUM) begin
        print_error("handle_src_rd_done",
            $sformatf("%s rd_done with illegal entry_id %0d, qppu%0d",
                      rsrc_type.name(), entry_id, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_rd_done qid=%0d rsrc_type=%0d done=%0d entry_id=%0d set_id=%0d exit=return_void", qid, rsrc_type, done, entry_id, set_id), UVM_LOW)
            return;
        end
    end

    if (!entry2pc_vld[entry_id]) begin
        print_error("handle_src_rd_done",
            $sformatf("%s rd_done with unknown entry_id %0d, qppu%0d",
                      rsrc_type.name(), entry_id, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_rd_done qid=%0d rsrc_type=%0d done=%0d entry_id=%0d set_id=%0d exit=return_void", qid, rsrc_type, done, entry_id, set_id), UVM_LOW)
            return;
        end
    end

    pc = entry2pc[entry_id];

    if (!umma_trace.exists(pc)) begin
        print_error("handle_src_rd_done",
            $sformatf("%s rd_done but umma_trace does not exist, pc %0d qppu%0d",
                      rsrc_type.name(), pc, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_src_rd_done qid=%0d rsrc_type=%0d done=%0d entry_id=%0d set_id=%0d exit=return_void", qid, rsrc_type, done, entry_id, set_id), UVM_LOW)
            return;
        end
    end

    // Bench-generated done: only update ready mask. Do not check done-before-req here.
    umma_trace[pc].trace_src_rd_done(
        rsrc_type,
        qid,
        entry_id,
        set_id
    );

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_src_rd_done qid=%0d rsrc_type=%0d done=%0d entry_id=%0d set_id=%0d exit=fallthrough", qid, rsrc_type, done, entry_id, set_id), UVM_LOW)
endfunction


function bit pscUmmaChecker::check_uop_src_ready_or_reuse(
    input int                 qid,
    input int                 pc,
    input ppu2qppu_req_uop_t  uop_pkt
);

    bit ok;
    bit first_uop_of_pc;
    pscsUmmaRsrcInstrInfo instr_info;

    ok = 1'b1;

    if (!umma_trace.exists(pc)) begin
        print_error("check_uop_src_ready_or_reuse",
            $sformatf("Can not find umma_trace for pc %0d qppu%0d", pc, qid), `__FILE__, `__LINE__);
        begin
            bit uop_src_ready_or_reuse_result;
            uop_src_ready_or_reuse_result = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::check_uop_src_ready_or_reuse qid=%0d pc=%0d uop_pkt=%p ret=%0d", qid, pc, uop_pkt, uop_src_ready_or_reuse_result), UVM_LOW)
            return uop_src_ready_or_reuse_result;
        end
    end

    instr_info = make_rsrc_instr_info(pc);

    // First uop of this pc on ANY QPPU (per-PC flag in the trace, set at
    // the first observed uop): only the pc's first uop judges the reuse
    // hit AND advances the A-set reuse chain. Later uops must not
    // re-judge, or the advanced chain reports a false miss.
    first_uop_of_pc = !umma_trace[pc].uop_issued;

    // A: ownership first (own set, or the kept set of a legal reuse hit 脙垄脗聙?    // the verdict also registers the reuser and advances the reuse chain),
    // then readiness. rd_done can be bypassed only by that same reuse hit.
    if (umma_trace[pc].need_rsrc(pscvA)) begin
        // Last uop: the rsrc_trace A set may already be released/rebound by
        // the RTL available pulse (keyed to the e3 early done, which leads
        // this e0 issue observation). Skip the live-owner check; check_uop_
        // issue() still verifies the uop's a_set_id against the golden set
        // recorded for this instruction at allocation/reuse time.
        if (!uop_pkt.is_last) begin
            ok &= qppu_rsrc_manage[qid][pscvA].check_set_owner_for_uop(
                uop_pkt.a_set_id,
                instr_info,
                first_uop_of_pc
            );
        end
        else if (umma_trace[pc].golden_rsrc_set_id_valid[pscvA][qid] &&
                 (uop_pkt.a_set_id !=
                  umma_trace[pc].golden_rsrc_set_id[pscvA][qid])) begin
            print_error("check_uop_src_ready_or_reuse",
                $sformatf("qppu%0d pc %0d last uop A set mismatch: actual %0d, golden allocated/reused %0d (live-owner check skipped: set may be released)",
                          qid, pc, uop_pkt.a_set_id,
                          umma_trace[pc].golden_rsrc_set_id[pscvA][qid]),
                `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        if (!umma_trace[pc].is_rsrc_ready_for_uop(pscvA, qid)) begin
            // RTL verdict (rtl_a_reuse_hit, sampled at accept) decides
            // hit/miss: on a hit the reuser is ready without its own A read;
            // on a miss the instruction must wait for its own fresh
            // allocation's rd_done before issuing uops.
            if (instr_info.rtl_a_reuse_hit) begin
                umma_trace[pc].set_rsrc_reuse_hit(pscvA, qid, 1'b1, uop_pkt.a_set_id);
                qppu_rsrc_manage[qid][pscvA].register_reuse_user(instr_info, uop_pkt.a_set_id);
            end
            else if (!uop_pkt.is_last) begin

                    print_error("check_uop_src_ready_or_reuse",
                        $sformatf(
                            "qppu%0d pc %0d A is not ready and reuse miss. expected A path %s, observed A path %s, done_mask %b, reuse_mask %b",
                            qid,
                            pc,
                            umma_trace[pc].expected_a_path.name(),
                            umma_trace[pc].observed_a_path.name(),
                            umma_trace[pc].rsrc_done_mask[pscvA],
                            umma_trace[pc].rsrc_reuse_hit_mask.exists(pscvA) ?
                                umma_trace[pc].rsrc_reuse_hit_mask[pscvA] : 4'b0000
                        ), `__FILE__, `__LINE__);
                    ok = 1'b0;
            end
        end
    end

    if (umma_trace[pc].need_rsrc(pscvMeta)) begin
        // Last uop: the Meta set is likewise released ahead of this e0
        // observation by the early-done release path; only the golden
        // set identity compare below remains meaningful.
        if (!uop_pkt.is_last) begin
            ok &= qppu_rsrc_manage[qid][pscvMeta].check_set_owner_for_uop(
                uop_pkt.meta_set_id,
                instr_info,
                first_uop_of_pc
            );
        end
        else if (umma_trace[pc].golden_rsrc_set_id_valid[pscvMeta][qid] &&
                 (uop_pkt.meta_set_id !=
                  umma_trace[pc].golden_rsrc_set_id[pscvMeta][qid])) begin
            print_error("check_uop_src_ready_or_reuse",
                $sformatf("qppu%0d pc %0d last uop Meta set mismatch: actual %0d, golden allocated/reused %0d (live-owner check skipped: set may be released)",
                          qid, pc, uop_pkt.meta_set_id,
                          umma_trace[pc].golden_rsrc_set_id[pscvMeta][qid]),
                `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        if (!umma_trace[pc].is_rsrc_ready_for_uop(pscvMeta, qid)) begin
            // RTL verdict: Meta/SFA ride the A reuse hit (instr_read_ctrl
            // oldest_instr_meta/sfa_reuse_hit both use umma_instr_a_reuse_hit).
            // hit -> ready via reuse; miss -> must wait for its own read done.
            // Binding must NOT be gated by is_last: a single-uop instruction
            // (first uop == last uop) still needs its golden Meta set bound
            // and its reuse user registered for release accounting.
            if (instr_info.rtl_a_reuse_hit) begin
                umma_trace[pc].set_rsrc_reuse_hit(pscvMeta, qid, 1'b1, uop_pkt.meta_set_id);
                qppu_rsrc_manage[qid][pscvMeta].register_reuse_user(instr_info, uop_pkt.meta_set_id);
            end
            else if (!uop_pkt.is_last) begin
                print_error("check_uop_src_ready_or_reuse",
                    $sformatf(
                        "qppu%0d pc %0d Meta is not ready and reuse miss. done_mask %b, reuse_mask %b",
                        qid,
                        pc,
                        umma_trace[pc].rsrc_done_mask[pscvMeta],
                        umma_trace[pc].rsrc_reuse_hit_mask.exists(pscvMeta) ?
                            umma_trace[pc].rsrc_reuse_hit_mask[pscvMeta] : 4'b0000
                    ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end
    end

    if (umma_trace[pc].need_rsrc(pscvSfa)) begin
        // Last uop: SFA set may already be released by the early-done
        // release path; only the golden set identity compare remains.
        if (!uop_pkt.is_last) begin
            ok &= qppu_rsrc_manage[qid][pscvSfa].check_set_owner_for_uop(
                uop_pkt.sfa_set_id,
                instr_info,
                first_uop_of_pc
            );
        end
        else if (umma_trace[pc].golden_rsrc_set_id_valid[pscvSfa][qid] &&
                 (uop_pkt.sfa_set_id !=
                  umma_trace[pc].golden_rsrc_set_id[pscvSfa][qid])) begin
            print_error("check_uop_src_ready_or_reuse",
                $sformatf("qppu%0d pc %0d last uop SFA set mismatch: actual %0d, golden allocated/reused %0d (live-owner check skipped: set may be released)",
                          qid, pc, uop_pkt.sfa_set_id,
                          umma_trace[pc].golden_rsrc_set_id[pscvSfa][qid]),
                `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        if (!umma_trace[pc].is_rsrc_ready_for_uop(pscvSfa, qid)) begin
            // RTL verdict: SFA rides the A reuse hit; hit -> ready via
            // reuse, miss -> must wait for its own read done.
            // Binding must NOT be gated by is_last: a single-uop instruction
            // (first uop == last uop) still needs its golden SFA set bound
            // and its reuse user registered for release accounting.
            if (instr_info.rtl_a_reuse_hit) begin
                umma_trace[pc].set_rsrc_reuse_hit(pscvSfa, qid, 1'b1, uop_pkt.sfa_set_id);
                qppu_rsrc_manage[qid][pscvSfa].register_reuse_user(instr_info, uop_pkt.sfa_set_id);
            end
            else if (!uop_pkt.is_last) begin
                print_error("check_uop_src_ready_or_reuse",
                    $sformatf(
                        "qppu%0d pc %0d SFA is not ready and reuse miss. done_mask %b, reuse_mask %b",
                        qid,
                        pc,
                        umma_trace[pc].rsrc_done_mask[pscvSfa],
                        umma_trace[pc].rsrc_reuse_hit_mask.exists(pscvSfa) ?
                            umma_trace[pc].rsrc_reuse_hit_mask[pscvSfa] : 4'b0000
                    ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end
    end

    // SFB ownership: column-based, no keep/reuse.
    if (umma_trace[pc].need_rsrc(pscvSfb)) begin
        // The live-column owner/readiness checks are NOT valid at this e0
        // observation point: the early-done release path (e3, three stages
        // AHEAD of e0) frees the column as soon as its LAST required lane's
        // early done is seen 脙垄脗聙?and that lane's own uop may still be in
        // flight to e0, or the next instruction may have already
        // re-allocated the same physical set. Column correctness is
        // guaranteed by make_uop_golden's packet compare (golden set/n from
        // the allocation history) plus the legality checks inside
        // sfb_release_by_release_done on the early path.
        //
        // Keep only the instruction-local readiness trace (sfb_done_mask,
        // pc-keyed, never freed early) for non-last uops.
        if (!uop_pkt.is_last) begin
            // SFB has four physical sets: 0/1 local, 2/3 remote. Readiness is
            // checked with the full 2-bit set ID; SFB does not support reuse.
            if (!umma_trace[pc].is_rsrc_ready_for_uop(pscvSfb, qid, uop_pkt.sfb_set_id)) begin
                print_error("check_uop_src_ready_or_reuse",
                    $sformatf(
                        "qppu%0d pc %0d SFB is not ready. sfb_set_id %0d, done_mask %b",
                        qid,
                        pc,
                        uop_pkt.sfb_set_id,
                        umma_trace[pc].sfb_done_mask.exists(uop_pkt.sfb_set_id) ?
                            umma_trace[pc].sfb_done_mask[uop_pkt.sfb_set_id] : 4'b0000
                    ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end
    end

    // B ownership is checked after the physical 14-bit B lane key and reuse
    // decision are decoded. pscUmmaRsrcTrace::check_b_lane_owner_for_uop()
    // provides the ownership API; the lane-key adapter is still required.

    begin
        bit uop_src_ready_or_reuse_result;
        uop_src_ready_or_reuse_result = ok;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::check_uop_src_ready_or_reuse qid=%0d pc=%0d uop_pkt=%p ret=%0d", qid, pc, uop_pkt, uop_src_ready_or_reuse_result), UVM_LOW)
        return uop_src_ready_or_reuse_result;
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::check_uop_src_ready_or_reuse qid=%0d pc=%0d uop_pkt=%p exit=fallthrough", qid, pc, uop_pkt), UVM_LOW)
endfunction


function void pscUmmaChecker::release_entry_id(
    input int entry_id,
    input int pc
);

    if (entry_id < 0 || entry_id >= `UMMA_ENTRY_NUM) begin
        print_error("release_entry_id",
            $sformatf("Illegal entry_id %0d, pc %0d", entry_id, pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::release_entry_id entry_id=%0d pc=%0d exit=return_void", entry_id, pc), UVM_LOW)
            return;
        end
    end

    if (!entry2pc_vld[entry_id]) begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::release_entry_id entry_id=%0d pc=%0d exit=return_void", entry_id, pc), UVM_LOW)
            return;
        end
    end

    if (entry2pc[entry_id] != pc) begin
        print_error("release_entry_id",
            $sformatf("Entry %0d owner pc %0d mismatch release pc %0d",
                      entry_id,
                      entry2pc[entry_id],
                      pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::release_entry_id entry_id=%0d pc=%0d exit=return_void", entry_id, pc), UVM_LOW)
            return;
        end
    end

    entry_vld_vec[entry_id] = 1'b0;
    entry2pc_vld[entry_id]  = 1'b0;
    entry2pc[entry_id]      = 0;

    print_pass("release_entry_id",
        $sformatf("Entry %0d released after PPU MMA issued the last uop to all QPPUs, pc %0d",
                  entry_id,
                  pc), `__FILE__, `__LINE__);

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::release_entry_id entry_id=%0d pc=%0d exit=fallthrough", entry_id, pc), UVM_LOW)
endfunction


function void pscUmmaChecker::handle_uop_done(
    input int qid,
    input bit done,
    input bit is_last,
    input bit done_wg_cnt
);

    pscQppuMmaTran uop_tran;
    int pc;

    if (!done) begin
        begin
            return;
        end
    end

    // The qppu return done owns its own inflight queue, popped in issue
    // order. The early umma_qppu_<qid>_uop_done path (handle_uop_release_
    // done) is release-only and never touches this queue.
    if (qppu_uop_inflight_q[qid].size() == 0) begin
        print_error("handle_uop_done",
            $sformatf("qppu%0d uop_done observed but inflight queue is empty", qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_done qid=%0d done=%0d is_last=%0d done_wg_cnt=%0d exit=return_void", qid, done, is_last, done_wg_cnt), UVM_LOW)
            return;
        end
    end

    uop_tran = qppu_uop_inflight_q[qid].pop_front();
    pc       = uop_tran.pc;

    if (!umma_trace.exists(pc)) begin
        print_error("handle_uop_done",
            $sformatf("qppu%0d uop_done with unknown pc %0d", qid, pc), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_done qid=%0d done=%0d is_last=%0d done_wg_cnt=%0d exit=return_void", qid, done, is_last, done_wg_cnt), UVM_LOW)
            return;
        end
    end

    if (done_wg_cnt != umma_trace[pc].wg_cnt) begin
        print_error("handle_uop_done",
            $sformatf(
                "qppu%0d uop_done wg_cnt mismatch. done_wg_cnt %0d, expected wg_cnt %0d, pc %0d",
                qid,
                done_wg_cnt,
                umma_trace[pc].wg_cnt,
                pc
            ), `__FILE__, `__LINE__);
    end

    umma_trace[pc].trace_uop_done(qid, is_last, done_wg_cnt);

    // Done is strictly in order per QPPU, so release the theoretical D mask of
    // the just-completed UOP.
    inst_dep_checker.observe_umma_uop_done(
        umma_trace[pc].wg_cnt,
        pc,
        umma_trace[pc].get_uop_d_write_column_mask(
            qid,
            umma_trace[pc].actual_uop_done_cnt[qid] - 1
        )
    );

    // SFB execution-resource release is owned by the early release path
    // (handle_uop_release_done -> sfb_release_by_release_done); this return
    // path must not collect/release the same lanes a second time.

    if (umma_trace[pc].is_all_qppu_done()) begin
        inst_dep_checker.observe_umma_done(umma_trace[pc].wg_cnt, pc);
        `uvm_info(get_type_name(), $sformatf("PC %d, all qppu uop done", pc), UVM_LOW)
        perf_analyzer.observe_instr_complete(pc);
        // Execution-resource release is keyed to the early release done in
        // handle_uop_release_done; this return path only advances done
        // accounting and SFB consumption.
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_uop_done qid=%0d done=%0d is_last=%0d done_wg_cnt=%0d exit=fallthrough", qid, done, is_last, done_wg_cnt), UVM_LOW)
endfunction

// Early uop done observed on umma_qppu_<qid>_uop_done (uop_issue_ctrl e3).
// RELEASE-ONLY handler: the four signals (umma_qppu_<qid>_uop_done /
// uop_is_last / uop_wg_cnt / uop_PC_plus_one) are used exclusively to
// release execution resources (A/SFA/META/SFB), keyed by the uop_PC_plus_one
// tag. No consistency checks, no inflight-queue coupling, no pc-mismatch or
// is_last/wg_cnt errors, and nothing that substitutes the qppu return path
// (handle_uop_done keeps its own issue-order inflight queue and its done
// accounting). The SFB release coordinates are decoded from the golden
// geometry for this QPPU's zero-based release ordinal, the same decode
// make_uop_golden applies to the same ordinal at issue time.
function void pscUmmaChecker::handle_uop_release_done(
    input int          qid,
    input bit          done,
    input bit          is_last,
    input bit          done_wg_cnt,
    input logic [47:0] uop_pc,
    input logic [5:0]  uop_id
);

    int pc;
    int uop_idx;
    int sfb_bank;
    int sfb_set_id;

    if (!done) begin
        return;
    end

    pc = int'(uop_pc);

    if (!umma_trace.exists(pc)) begin
        `uvm_info(get_type_name(),
            $sformatf("handle_uop_release_done: qppu%0d early uop_done with unknown pc %0d, skip release", qid, pc), UVM_LOW)
        return;
    end

    // Release-only progression: this QPPU's zero-based release ordinal.
    uop_idx = umma_trace[pc].actual_uop_release_done_cnt[qid];

    // The e3 debug uop_id (issue-side ppu2qppu_<qid>_req_uop_id pipelined to
    // the done stage) identifies the exact uop of this QPPU, the same
    // ordinal handle_uop_issue/make_uop_golden use. Trust the RTL-provided
    // uop_id over the release counter so the SFB release statistics stay
    // keyed to the true uop even if a release beat is ever dropped.
    if ((uop_id >= 6'd0) && (int'(uop_id) != uop_idx)) begin
        `uvm_info(get_type_name(),
            $sformatf("handle_uop_release_done: qppu%0d pc %0d uop_id %0d != release ordinal %0d, follow uop_id", qid, pc, int'(uop_id), uop_idx), UVM_LOW)
        uop_idx = int'(uop_id);
    end

    umma_trace[pc].trace_uop_release_done(qid, is_last);

    // SFB column release: golden-derived coordinates for this (pc, uop_id),
    // mirroring make_uop_golden's SFB decode of the same ordinal at issue
    // time. The legality checks (owner pc, consumer mask, lane mask,
    // over-consumption) run inside sfb_release_by_release_done on THIS early
    // path 脙垄脗聙?the same point RTL clears its column bitmap. The later qppu
    // return path must not validate the column: the last return done arrives
    // after the column is already released, so no live state remains there.
    if (umma_trace[pc].need_rsrc(pscvSfb)) begin
        sfb_bank   = umma_trace[pc].get_expected_sfb_bank(qid, uop_idx);
        sfb_set_id = -1;
        if (sfb_bank >= 0) begin
            sfb_set_id = umma_trace[pc].sfb_slot_set_id_for_uop(qid, uop_idx, sfb_bank);
        end
        if (sfb_set_id >= 0) begin
            ppu_rsrc_manage[pscvSfb].sfb_release_by_release_done(
                qid,
                make_rsrc_instr_info(pc),
                sfb_set_id,
                umma_trace[pc].get_golden_sfb_n(qid, uop_idx),
                uop_idx + 1
            );
        end
        else begin
            `uvm_info(get_type_name(),
                $sformatf("handle_uop_release_done: qppu%0d pc %0d uop_id %0d has no golden SFB coordinate, skip SFB release", qid, pc, uop_idx), UVM_LOW)
        end
    end

    // All four QPPUs' early dones observed: the RTL execution-resource
    // release point for this instruction.
    if (umma_trace[pc].is_all_qppu_release_done()) begin
        `uvm_info(get_type_name(), $sformatf("PC %d, all qppu early uop done (release)", pc), UVM_LOW)
        // Entry ID was released earlier at PPU issue completion.
        // A/SFA/META/SFB execution-resource release keyed to the early done.
        release_umma_resources(pc);
    end
endfunction

function void pscUmmaChecker::release_umma_resources(
    input int pc
);

    for (int qid = 0; qid < 4; qid++) begin
        qppu_rsrc_manage[qid][pscvA].release_all_by_pc(pc);
        qppu_rsrc_manage[qid][pscvMeta].release_all_by_pc(pc);
        qppu_rsrc_manage[qid][pscvSfa].release_all_by_pc(pc);
    end

    // SFB is PPU-level column resource. B buffer is intentionally not handled
    // here yet.
    ppu_rsrc_manage[pscvSfb].release_all_by_pc(pc);

    print_pass("release_umma_resources",
        $sformatf("Released A/Meta/SFA/SFB resources for done pc %0d", pc), `__FILE__, `__LINE__);

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::release_umma_resources pc=%0d exit=fallthrough", pc), UVM_LOW)
endfunction


// Build and compare one UMMA QPPU resource request in the cycle it is
// observed. These requests are not queued as golden transactions and are not
// separated by wg_cnt: packet.entry_id selects the owning instruction trace.
// pscQppuMmaTran already registers the active packet fields with UVM, so use
// the standard object compare() implementation without overriding do_compare.
function bit pscUmmaChecker::compare_qppu_src_req(
    input int                  qid,
    input psceQppuMmaTransType rsrc_type,
    input pscQppuMmaTran       actual_tran
);
    pscQppuMmaTran golden_tran;
    int entry_id;
    int pc;

    case (rsrc_type)
        pscvA:    entry_id = actual_tran.a.entry_id;
        pscvMeta: entry_id = actual_tran.meta.entry_id;
        pscvSfa:  entry_id = actual_tran.sfa.entry_id;
        pscvSfb:  entry_id = actual_tran.sfb.entry_id;
        default: begin
            print_error("compare_qppu_src_req",
                $sformatf("Unsupported resource type %s", rsrc_type.name()), `__FILE__, `__LINE__);
            begin
                bit qppu_src_req_compare_passed;
                qppu_src_req_compare_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d ret=%0d", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type)), qppu_src_req_compare_passed), UVM_LOW)
                return qppu_src_req_compare_passed;
            end
        end
    endcase

    if ((entry_id < 0) || (entry_id >= `UMMA_ENTRY_NUM) || !entry2pc_vld[entry_id]) begin
        print_error("compare_qppu_src_req",
            $sformatf("qppu%0d %s request has unknown entry_id %0d",
                      qid, rsrc_type.name(), entry_id), `__FILE__, `__LINE__);
        begin
            bit qppu_src_req_compare_passed;
            qppu_src_req_compare_passed = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d ret=%0d", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type)), qppu_src_req_compare_passed), UVM_LOW)
            return qppu_src_req_compare_passed;
        end
    end

    pc = entry2pc[entry_id];
    if (!umma_trace.exists(pc)) begin
        print_error("compare_qppu_src_req",
            $sformatf("qppu%0d %s request can not find trace for pc %0d",
                      qid, rsrc_type.name(), pc), `__FILE__, `__LINE__);
        begin
            bit qppu_src_req_compare_passed;
            qppu_src_req_compare_passed = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d ret=%0d", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type)), qppu_src_req_compare_passed), UVM_LOW)
            return qppu_src_req_compare_passed;
        end
    end

    golden_tran = umma_trace[pc].make_qppu_src_golden(actual_tran, qid);

    if (!golden_tran.compare(actual_tran)) begin
        print_error("compare_qppu_src_req",
            $sformatf(
                "qppu%0d %s packet mismatch, pc %0d entry_id %0d\nGOLDEN:\n%s\nACTUAL:\n%s",
                qid,
                rsrc_type.name(),
                pc,
                entry_id,
                golden_tran.sprint(),
                actual_tran.sprint()), `__FILE__, `__LINE__);
        begin
            bit qppu_src_req_compare_passed;
            qppu_src_req_compare_passed = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d ret=%0d", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type)), qppu_src_req_compare_passed), UVM_LOW)
            return qppu_src_req_compare_passed;
        end
    end

    print_pass("compare_qppu_src_req",
        $sformatf("qppu%0d %s packet matches instruction pc %0d entry_id %0d",
                  qid, rsrc_type.name(), pc, entry_id), `__FILE__, `__LINE__);
    begin
        bit qppu_src_req_compare_passed;
        qppu_src_req_compare_passed = 1'b1;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d ret=%0d", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type)), qppu_src_req_compare_passed), UVM_LOW)
        return qppu_src_req_compare_passed;
    end
    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::compare_qppu_src_req qid=%0d rsrc_type=%0d actual_tran_null=%0b actual_tran_pc=%0d actual_tran_trans_type=%0d exit=fallthrough", qid, rsrc_type, (actual_tran == null), (actual_tran == null ? -1 : actual_tran.pc), (actual_tran == null ? -1 : int'(actual_tran.trans_type))), UVM_LOW)
endfunction


function void pscUmmaChecker::handle_uop_issue(
    input int                 qid,
    input bit                 valid,
    input ppu2qppu_req_uop_t  uop_pkt,
    input bit[6:0]          uop_idx,
    input logic              b_req_data_valid
);

    pscQppuMmaTran uop_tran;
    pscQppuMmaTran golden_uop_tran;
    int pc;
    //int uop_idx;
    bit src_ok;
    bit compare_ok;
    bit issue_ok;

    if (!valid) begin
        begin
            return;
        end
    end

    if(uop_pkt.is_dummy)begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_issue qid=%0d valid=%0d uop_pkt=%p uop_idx=0x%0h exit=return_void", qid, valid, uop_pkt, uop_idx), UVM_LOW)
            return;
        end
    end

    // Require B data on this QPPU in the real UOP launch cycle. Later B
    // beats still belong to this UOP and need not repeat the UOP valid.
    if (b_req_data_valid !== 1'b1) begin
        print_error("handle_uop_issue",
            $sformatf("qppu%0d non-dummy UOP issued without B data valid in the same cycle: uop_idx %0d, cycle %0d, b_req_data_valid %b",
                      qid, uop_idx, uop_issue_cycle, b_req_data_valid),
            `__FILE__, `__LINE__);
        // Report but continue: never drop an observed UOP from done tracking.
    end

    // From the QPPU side one uop is consumed every fixed 4 cycles. If the
    // previous uop was issued at cycle C, the next legal issue cycle is C+4
    // or later. Report the violation but continue checking the observed uop
    // to keep queues aligned.
    if (qppu_last_uop_issue_vld[qid] &&
        ((uop_issue_cycle - qppu_last_uop_issue_cycle[qid]) < 4)) begin
        print_error("handle_uop_issue",
            $sformatf(
                "qppu%0d uop issue interval is less than %0d cycles (d_mode=%s sp=%0d). current cycle %0d, previous cycle %0d, interval %0d",
                qid,
                4,
                umma_trace[pc].d_mode.name(),
                umma_trace[pc].sp,
                uop_issue_cycle,
                qppu_last_uop_issue_cycle[qid],
                uop_issue_cycle - qppu_last_uop_issue_cycle[qid]
            ), `__FILE__, `__LINE__);
    end

    qppu_last_uop_issue_vld[qid]   = 1'b1;
    qppu_last_uop_issue_cycle[qid] = uop_issue_cycle;

    if (ppumma2qppumma_q[qid][pscvUop].size() == 0) begin
        print_error("handle_uop_issue",
            $sformatf("ppu2qppu_req_uop_valid high but actual monitor transaction queue is empty, qppu%0d",
                      qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_issue qid=%0d valid=%0d uop_pkt=%p uop_idx=0x%0h exit=return_void", qid, valid, uop_pkt, uop_idx), UVM_LOW)
            return;
        end
    end

    uop_tran = ppumma2qppumma_q[qid][pscvUop].pop_front();
    if(!uop_pkt.is_dummy)
        qppu_uop_inflight_q[qid].push_back(uop_tran);
        
    pc       = uop_tran.pc;

    if (!umma_trace.exists(pc)) begin
        print_error("handle_uop_issue",
            $sformatf("UOP issue with unknown pc %0d, qppu%0d", pc, qid), `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_issue qid=%0d valid=%0d uop_pkt=%p uop_idx=0x%0h exit=return_void", qid, valid, uop_pkt, uop_idx), UVM_LOW)
            return;
        end
    end

    // Perf check: from the QPPU side the uop issue interval is fixed at 4
    // cycles whatever the instruction mode (d_mode/sp/b_reuse only logged).
    perf_checker.observe_uop_issue(qid, uop_pkt.is_dummy,
                                   umma_trace[pc].sp,
                                   umma_trace[pc].d_mode,
                                   umma_trace[pc].b_reuse,
                                   pc,
                                   uop_pkt.is_last);
    if(qid==0)
        perf_analyzer.observe_uop_issue(pc);

    if (umma_trace[pc].uop_last_done_qppu_mask[qid]) begin
        print_error("handle_uop_issue",
            $sformatf("QPPU%0d issues another UOP after RTL last-done for pc %0d",
                      qid, pc), `__FILE__, `__LINE__);
    end

    // uop_tran is the actual RTL transaction. Do not build a golden queue from
    // this interface. The instruction trace already pre-decodes expected uop
    // count in trace_initial(); actual_uop_issue_cnt[qid] before increment is
    // the current per-instruction uop index used by per-uop fields such as SFB.
    // Dynamic set IDs must come from the earlier recorded allocation event.
    // Packet compare is added by constructing one pscQppuMmaTran from that
    // instruction trace and calling golden_tran.compare(uop_tran).
    // Ownership checking is folded into check_uop_src_ready_or_reuse below.

    // Record every observed consumer, including reuse users. Do not discard
    // an observed UOP when it violates the A-data-ready requirement.
    // Last uop: the live owner/active state may already be swapped to the
    // next generation by the available pulse (e3 early-done keyed, leads
    // this e0 observation); the golden a_set_id compare in check_uop_issue
    // still validates the set identity, so skip the live-state error here.
    if (umma_trace[pc].need_rsrc(pscvA) && !uop_pkt.is_last) begin
        if (l1_a_set_owner_valid[uop_pkt.a_set_id])
            l1_a_set_users[uop_pkt.a_set_id][pc] = 1'b1;
        if ((l1_a_pending_done.exists(pc) && l1_a_pending_done[pc]) ||
            (l1_a_set_owner_valid[uop_pkt.a_set_id] &&
             l1_a_set_active[uop_pkt.a_set_id])) begin
            print_error("handle_uop_issue",
                $sformatf("qppu%0d pc %0d UOP issued before A set %0d rd_done , l1_a_pending_done %d, l1_a_set_owner_valid %d, l1_a_set_active %d",
                          qid, pc, uop_pkt.a_set_id, l1_a_pending_done[pc], l1_a_set_owner_valid[uop_pkt.a_set_id], l1_a_set_active[uop_pkt.a_set_id]), `__FILE__, `__LINE__);
        end
    end

    // MBSHIFT/LDLSTMB -> UMMA also gates uop issue. Report a violation when
    // the same {wg_cnt, group_id} predecessor has not completed on all QPPUs.
    // Keep processing the observed uop after reporting so the checker inflight
    // queue remains aligned with later qppu uop_done events.
    void'(inst_dep_checker.check_umma_mbshift_dependency(
        umma_trace[pc].wg_cnt,
        inst_dep_checker.make_group_id(
            umma_trace[pc].qppu_id,
            umma_trace[pc].group_number
        ),
        pc,
        $sformatf("qppu%0d uop", qid)
    ));

    void'(inst_dep_checker.check_umma_ldlstmb_dependency(
        umma_trace[pc].wg_cnt,
        inst_dep_checker.make_group_id(
            umma_trace[pc].qppu_id,
            umma_trace[pc].group_number
        ),
        pc,
        $sformatf("qppu%0d uop", qid)
    ));

    src_ok = check_uop_src_ready_or_reuse(qid, pc, uop_pkt);

    // Build the expected packet before check_uop_issue() increments the actual
    // sequence counter. Static fields come from newInstrInfo; set IDs come from
    // earlier allocation/reuse history; rmask/cmask/D address are decoded from
    // mask_data, d_mb_addr, d_mode, qid and this zero-based uop index.
    //uop_idx = umma_trace[pc].actual_uop_issue_cnt[qid];
    golden_uop_tran = umma_trace[pc].make_uop_golden(
        uop_tran,
        qid,
        uop_idx
    );

    compare_ok = golden_uop_tran.compare(uop_tran);
    if (!compare_ok) begin
        print_error("handle_uop_issue",
            $sformatf(
                "qppu%0d UOP packet mismatch, pc %0d uop_idx %0d\nGOLDEN:\n%s\nACTUAL:\n%s",
                qid,
                pc,
                uop_idx,
                golden_uop_tran.sprint(),
                uop_tran.sprint()
            ), `__FILE__, `__LINE__);
        if (golden_uop_tran.uop.cmask !== uop_tran.uop.cmask) begin
            print_error("handle_uop_issue",
                $sformatf(
                    "qppu%0d UOP cmask mismatch detail, pc %0d uop_idx %0d: golden cmask 0x%0h, actual cmask 0x%0h, N %0d, global_uop_idx %0d, full golden cmask (N bits) 0x%0h",
                    qid,
                    pc,
                    uop_idx,
                    golden_uop_tran.uop.cmask,
                    uop_tran.uop.cmask,
                    int'(umma_trace[pc].n_size) << 3,
                    umma_trace[pc].get_global_uop_idx(qid, uop_idx),
                    umma_trace[pc].build_golden_cmask()
                ), `__FILE__, `__LINE__);
        end
    end
    else begin
        print_pass("handle_uop_issue",
            $sformatf("qppu%0d UOP packet matches newInstr, pc %0d uop_idx %0d",
                      qid, pc, uop_idx), `__FILE__, `__LINE__);
    end

    // check_uop_issue() reports resource/sequence legality, but it also
    // advances the actual per-QPPU sequence for every RTL-issued uop. Do not
    // drop an illegal observed uop: uop_done is strictly in-order and still
    // needs this transaction in the inflight queue to preserve association.
    issue_ok = umma_trace[pc].check_uop_issue(qid, uop_pkt, uop_idx);


    // Entry deallocation is now driven by RTL umma_instr_entry_N_clear
    // signals, monitored in entry_clear_check(). Do not release here.

    if (!(src_ok && compare_ok && issue_ok)) begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::handle_uop_issue qid=%0d valid=%0d uop_pkt=%p uop_idx=0x%0h exit=return_void", qid, valid, uop_pkt, uop_idx), UVM_LOW)
            return;
        end
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::handle_uop_issue qid=%0d valid=%0d uop_pkt=%p uop_idx=0x%0h exit=fallthrough", qid, valid, uop_pkt, uop_idx), UVM_LOW)
endfunction


task pscUmmaChecker::src_read_check(
    psctQppuId             qid,
    psceQppuMmaTransType   rsrc_type
);

    pscQppuMmaTran qppu_mma_tran;
    int entry_id;
    int set_id;
    int pc;
    pscsUmmaRsrcInstrInfo instr_info;

    if (ppumma2qppumma_q[qid][rsrc_type].size() == 0) begin
        return;
    end

    qppu_mma_tran = ppumma2qppumma_q[qid][rsrc_type].pop_front();

    // Extract only interface-owned fields from the active packet. Resolve the
    // instruction through entry_id, then source all instruction metadata from
    // umma_trace. Do not expect flattened instruction fields in QppuMmaTran.
    case (rsrc_type)
        pscvA: begin
            entry_id = qppu_mma_tran.a.entry_id;
            set_id   = qppu_mma_tran.a.set_id;
        end
        pscvMeta: begin
            entry_id = qppu_mma_tran.meta.entry_id;
            set_id   = qppu_mma_tran.meta.set_id;
        end
        pscvSfa: begin
            entry_id = qppu_mma_tran.sfa.entry_id;
            set_id   = qppu_mma_tran.sfa.set_id;
        end
        pscvSfb: begin
            entry_id = qppu_mma_tran.sfb.entry_id;
            set_id   = qppu_mma_tran.sfb.set_id;
        end
        default: begin
            print_error("src_read_check",
                $sformatf("Unexpected rsrc_type %s", rsrc_type.name()), `__FILE__, `__LINE__);
            return;
        end
    endcase

    void'(compare_qppu_src_req(qid, rsrc_type, qppu_mma_tran));

    if ((entry_id < 0) || (entry_id >= `UMMA_ENTRY_NUM) || !entry2pc_vld[entry_id]) begin
        print_error("src_read_check",
            $sformatf("QPPU%0d %s request has unknown entry_id %0d",
                      qid, rsrc_type.name(), entry_id), `__FILE__, `__LINE__);
        return;
    end

    pc = entry2pc[entry_id];
    if (!umma_trace.exists(pc)) begin
        print_error("src_read_check",
            $sformatf("QPPU%0d %s request can not find umma_trace for pc %0d",
                      qid, rsrc_type.name(), pc), `__FILE__, `__LINE__);
        return;
    end

    instr_info = make_rsrc_instr_info(pc);

    case (rsrc_type)
        pscvA,
        pscvSfa,
        pscvMeta: begin
            if (set_id > 1) begin
                print_error("src_read_check",
                    $sformatf("QPPU%0d %s invalid set_id %0d, expect 0/1, pc %0d",
                              qid, rsrc_type.name(), set_id, pc), `__FILE__, `__LINE__);
            end

            qppu_rsrc_manage[qid][rsrc_type].set_rsrc_alloc_check(
                set_id,
                instr_info
            );
        end

        pscvSfb: begin
            // Request qid identifies a broadcast recipient, not a consumer.
            // Supply the SAME per-QPPU consumer matrix on all four interfaces.
            // Timing stays in the resource model; no new top-level queue.
            ppu_rsrc_manage[pscvSfb].sfb_column_alloc_check(
                qid,
                set_id,
                instr_info,
                umma_trace[pc].get_sfb_req_consumer_n_mask(
                    set_id, qppu_mma_tran.sfb.mb_address),
                qppu_mma_tran.sfb.mb_address
            );
        end
    endcase

endtask


function int pscUmmaChecker::mma2l1_b2b_cal(
    input umma_client_enum_t client,
    input bit                trans_en,
    input bit [1:0]          data_type,
    input bit                sp
);

    int b2b_number;

    b2b_number = -1;

    case (client)

        UMMA_REQ_A,
        UMMA_REQ_LDLSTMB: begin
            if (trans_en && (data_type == UMMA_BIT8)) begin
                b2b_number = 2;
            end
        end

        UMMA_REQ_B: begin
            if (trans_en && (data_type == UMMA_BIT8)) begin
                if (sp == 1'b0) begin
                    b2b_number = 4;
                end
                else begin
                    b2b_number = 8;
                end
            end
        end

        default: begin
            b2b_number = -1;
        end

    endcase

    begin
        int mma2l1_back_to_back_gap_result;
        mma2l1_back_to_back_gap_result = b2b_number;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaChecker::mma2l1_b2b_cal client=%p trans_en=%0d data_type=0x%0h sp=%0d ret=%0d", client, trans_en, data_type, sp, mma2l1_back_to_back_gap_result), UVM_LOW)
        return mma2l1_back_to_back_gap_result;
    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::mma2l1_b2b_cal client=%p trans_en=%0d data_type=0x%0h sp=%0d exit=fallthrough", client, trans_en, data_type, sp), UVM_LOW)
endfunction


task pscUmmaChecker::mma2l1_b2b_check();

    psceB2bCheckState check_state;

    int expected_b2b_num;
    int remain_b2b_num;

    pscL1lstxTran inflight_req;
    pscL1lstxTran req;

    bit sp;

    check_state      = pscvB2bIdle;
    expected_b2b_num = -1;
    remain_b2b_num   = 0;
    inflight_req     = null;

    forever begin
        // Clock on this PPU's own psd2mma interface (bound inside every
        // gc_ppu_mma_ctrl): pscPpusDataIf only exists on share_control,
        // which PPU1 does not have in dut_dppu_2ppu mode.
        @(psd2mma_vif.mon_ck);

        // No continuity requirement. If no request appears, keep waiting.
        if (ppumma2l1_b2b_chk_q.size() == 0) begin
            continue;
        end

        req = ppumma2l1_b2b_chk_q.pop_front();

        case (check_state)

            pscvB2bIdle: begin

                if (!umma_trace.exists(req.pc)) begin
                    print_error("MMA2L1 B2B CHECK",
                        $sformatf("Can not find umma_trace for pc %0d", req.pc), `__FILE__, `__LINE__);
                    continue;
                end

                sp = umma_trace[req.pc].sp;

                expected_b2b_num = mma2l1_b2b_cal(
                    req.req_client,
                    req.trans_en,
                    req.data_type,
                    sp
                );

                if (expected_b2b_num > 1) begin

                    if (!$cast(inflight_req, req.clone())) begin
                        print_error("MMA2L1 B2B CHECK", "Failed to clone inflight_req", `__FILE__, `__LINE__);
                        inflight_req = req;
                    end

                    remain_b2b_num = expected_b2b_num - 1;

                    print_pass("MMA2L1 B2B CHECK",
                        $sformatf(
                            "Start B2B group: client %0d, pc %0d, expected_num %0d, remain %0d",
                            req.req_client,
                            req.pc,
                            expected_b2b_num,
                            remain_b2b_num
                        )
                    , `__FILE__, `__LINE__);

                    if (req.last) begin
                        print_error("MMA2L1 B2B CHECK",
                            $sformatf(
                                "First request has last=1, but expected B2B number is %0d, pc %0d, client %0d",
                                expected_b2b_num,
                                req.pc,
                                req.req_client
                            )
                        , `__FILE__, `__LINE__);

                        check_state      = pscvB2bIdle;
                        expected_b2b_num = -1;
                        remain_b2b_num   = 0;
                        inflight_req     = null;
                    end
                    else begin
                        check_state = pscvB2bBusy;
                    end

                end

            end

            pscvB2bBusy: begin

                // Main rule: no client switch while B2B group is not finished.
                if (req.req_client != inflight_req.req_client) begin

                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "Client switched during B2B group. Expected client %0d, current client %0d, previous pc %0d, current pc %0d, remain %0d",
                            inflight_req.req_client,
                            req.req_client,
                            inflight_req.pc,
                            req.pc,
                            remain_b2b_num
                        )
                    , `__FILE__, `__LINE__);

                    // Recover and allow current req to be processed as a new possible group.
                    ppumma2l1_b2b_chk_q.push_front(req);

                    check_state      = pscvB2bIdle;
                    expected_b2b_num = -1;
                    remain_b2b_num   = 0;
                    inflight_req     = null;

                    continue;
                end

                if (req.pc != inflight_req.pc) begin
                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "PC changed during B2B group. Previous pc %0d, current pc %0d, client %0d",
                            inflight_req.pc,
                            req.pc,
                            req.req_client
                        )
                    , `__FILE__, `__LINE__);
                end

                if (req.trans_en != inflight_req.trans_en) begin
                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "trans_en changed during B2B group. Previous %0d, current %0d, pc %0d, client %0d",
                            inflight_req.trans_en,
                            req.trans_en,
                            req.pc,
                            req.req_client
                        )
                    , `__FILE__, `__LINE__);
                end

                if (req.data_type != inflight_req.data_type) begin
                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "data_type changed during B2B group. Previous %0d, current %0d, pc %0d, client %0d",
                            inflight_req.data_type,
                            req.data_type,
                            req.pc,
                            req.req_client
                        )
                    , `__FILE__, `__LINE__);
                end

                remain_b2b_num -= 1;

                if ((remain_b2b_num > 0) && req.last) begin

                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "B2B early last. Still need %0d requests, pc %0d, client %0d",
                            remain_b2b_num,
                            req.pc,
                            req.req_client
                        )
                    , `__FILE__, `__LINE__);

                    check_state      = pscvB2bIdle;
                    expected_b2b_num = -1;
                    remain_b2b_num   = 0;
                    inflight_req     = null;

                end
                else if (remain_b2b_num == 0) begin

                    if (!req.last) begin
                        print_error("MMA2L1 B2B CHECK",
                            $sformatf(
                                "B2B final request should have last=1, but last=0. pc %0d, client %0d, expected_num %0d",
                                req.pc,
                                req.req_client,
                                expected_b2b_num
                            )
                        , `__FILE__, `__LINE__);
                    end

                    print_pass("MMA2L1 B2B CHECK",
                        $sformatf(
                            "B2B group finished. client %0d, pc %0d, expected_num %0d",
                            req.req_client,
                            req.pc,
                            expected_b2b_num
                        )
                    , `__FILE__, `__LINE__);

                    check_state      = pscvB2bIdle;
                    expected_b2b_num = -1;
                    remain_b2b_num   = 0;
                    inflight_req     = null;

                end
                else if (remain_b2b_num < 0) begin

                    print_error("MMA2L1 B2B CHECK",
                        $sformatf(
                            "B2B over-issued. remain %0d, pc %0d, client %0d",
                            remain_b2b_num,
                            req.pc,
                            req.req_client
                        )
                    , `__FILE__, `__LINE__);

                    check_state      = pscvB2bIdle;
                    expected_b2b_num = -1;
                    remain_b2b_num   = 0;
                    inflight_req     = null;

                end

            end

            default: begin

                print_error("MMA2L1 B2B CHECK", "Unknown B2B check state", `__FILE__, `__LINE__);

                check_state      = pscvB2bIdle;
                expected_b2b_num = -1;
                remain_b2b_num   = 0;
                inflight_req     = null;

            end

        endcase

    end

endtask


`define UMMA_CHECK_ONE_QPPU_SRC(QID, VIF)                                         \
begin                                                                             \
    handle_src_req_taken(                                                         \
        QID,                                                                      \
        pscvA,                                                                    \
        VIF.mon_ck.ppu2qppu_req_umma_a_valid,                                     \
        VIF.mon_ck.ppu2qppu_req_umma_a_taken,                                     \
        VIF.mon_ck.ppu2qppu_req_umma_a_pkt.entry_id,                              \
        VIF.mon_ck.ppu2qppu_req_umma_a_pkt.set_id,                                \
        VIF.mon_ck.ppu2qppu_req_umma_a_pkt.mb_address                             \
    );                                                                            \
                                                                                  \
    handle_src_req_taken(                                                         \
        QID,                                                                      \
        pscvMeta,                                                                 \
        VIF.mon_ck.ppu2qppu_req_umma_meta_valid,                                  \
        VIF.mon_ck.ppu2qppu_req_umma_meta_taken,                                  \
        VIF.mon_ck.ppu2qppu_req_umma_meta_pkt.entry_id,                           \
        VIF.mon_ck.ppu2qppu_req_umma_meta_pkt.set_id,                             \
        VIF.mon_ck.ppu2qppu_req_umma_meta_pkt.mb_address                          \
    );                                                                            \
                                                                                  \
    handle_src_req_taken(                                                         \
        QID,                                                                      \
        pscvSfa,                                                                  \
        VIF.mon_ck.ppu2qppu_req_umma_sfa_valid,                                   \
        VIF.mon_ck.ppu2qppu_req_umma_sfa_taken,                                   \
        VIF.mon_ck.ppu2qppu_req_umma_sfa_pkt.entry_id,                            \
        VIF.mon_ck.ppu2qppu_req_umma_sfa_pkt.set_id,                              \
        VIF.mon_ck.ppu2qppu_req_umma_sfa_pkt.mb_address                           \
    );                                                                            \
                                                                                  \
    handle_src_req_taken(                                                         \
        QID,                                                                      \
        pscvSfb,                                                                  \
        VIF.mon_ck.ppu2qppu_req_umma_sfb_valid,                                   \
        VIF.mon_ck.ppu2qppu_req_umma_sfb_taken,                                   \
        VIF.mon_ck.ppu2qppu_req_umma_sfb_pkt.entry_id,                            \
        VIF.mon_ck.ppu2qppu_req_umma_sfb_pkt.set_id,                              \
        VIF.mon_ck.ppu2qppu_req_umma_sfb_pkt.mb_address                           \
    );                                                                            \
                                                                                  \
    handle_src_rd_done(                                                           \
        QID,                                                                      \
        pscvA,                                                                    \
        VIF.mon_ck.qppu2ppu_req_umma_a_rd_done,                                   \
        VIF.mon_ck.qppu2ppu_req_umma_a_rd_done_entry_id,                          \
        -1                                                                        \
    );                                                                            \
                                                                                  \
    handle_src_rd_done(                                                           \
        QID,                                                                      \
        pscvMeta,                                                                 \
        VIF.mon_ck.qppu2ppu_req_umma_meta_rd_done,                                \
        VIF.mon_ck.qppu2ppu_req_umma_meta_rd_done_entry_id,                       \
        -1                                                                        \
    );                                                                            \
                                                                                  \
    handle_src_rd_done(                                                           \
        QID,                                                                      \
        pscvSfa,                                                                  \
        VIF.mon_ck.qppu2ppu_req_umma_sfa_rd_done,                                 \
        VIF.mon_ck.qppu2ppu_req_umma_sfa_rd_done_entry_id,                        \
        -1                                                                        \
    );                                                                            \
                                                                                  \
    handle_src_rd_done(                                                           \
        QID,                                                                      \
        pscvSfb,                                                                  \
        VIF.mon_ck.qppu2ppu_req_umma_sfb_rd_done,                                 \
        VIF.mon_ck.qppu2ppu_req_umma_sfb_rd_done_entry_id,                        \
        VIF.mon_ck.qppu2ppu_req_umma_sfb_rd_done_set_id                           \
    );                                                                            \
end

function void pscUmmaChecker::check_one_qppu_chkdep(
    input int qid,
    input bit one_wg_valid,
    input bit one_wg_taken,
    input bit one_wg_client,
    input bit two_wg_valid,
    input bit two_wg_taken,
    input bit two_wg_client
);
    void'(inst_dep_checker.check_ldlstmb_chkdep_output(
        qid, 1'b0, one_wg_valid, one_wg_taken, one_wg_client));
    void'(inst_dep_checker.check_ldlstmb_chkdep_output(
        qid, 1'b1, two_wg_valid, two_wg_taken, two_wg_client));
    if (one_wg_valid || two_wg_valid) begin
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaChecker::check_one_qppu_chkdep qid=%0d one_wg_valid=%0d one_wg_taken=%0d one_wg_client=%0d two_wg_valid=%0d two_wg_taken=%0d two_wg_client=%0d exit=fallthrough", qid, one_wg_valid, one_wg_taken, one_wg_client, two_wg_valid, two_wg_taken, two_wg_client), UVM_LOW)
    end
endfunction

`define UMMA_CHECK_ONE_QPPU_UOP(QID, VIF)                                         \
begin                                                                             \
    handle_uop_release_done(                                                      \
        QID,                                                                      \
        VIF.mon_ck.umma_qppu_uop_done,                                            \
        VIF.mon_ck.umma_qppu_uop_is_last,                                         \
        VIF.mon_ck.umma_qppu_uop_wg_cnt,                                          \
        VIF.mon_ck.umma_qppu_uop_PC_plus_one,                                     \
        VIF.mon_ck.umma_qppu_uop_id                                               \
    );                                                                            \
                                                                                  \
    handle_uop_done(                                                              \
        QID,                                                                      \
        VIF.mon_ck.qppu2ppu_umma_uop_done,                                        \
        VIF.mon_ck.qppu2ppu_umma_uop_is_last,                                     \
        VIF.mon_ck.qppu2ppu_umma_wg_cnt                                           \
    );                                                                            \
                                                                                  \
    handle_uop_issue(                                                             \
        QID,                                                                      \
        VIF.mon_ck.ppu2qppu_req_uop_valid,                                        \
        VIF.mon_ck.ppu2qppu_req_uop_pkt,                                          \
        VIF.mon_ck.ppu2qppu_req_uop_id,                                           \
        VIF.mon_ck.ppu2qppu_b_req_data_valid                                      \
    );                                                                            \
end


task pscUmmaChecker::main_phase(uvm_phase phase);

    super.main_phase(phase);

    fork

        // GAC ls_vbase table mirror for this PPU side: build/tear the
        // per-local_bwg_id golden table from the assign/release beats.
        if (gac2mma_vif != null)
            gac_ls_vbase_table_sample();

        begin
            forever begin
                // Clock on this PPU's own psd2mma interface (bound inside
                // every gc_ppu_mma_ctrl): pscPpusDataIf only exists on
                // share_control, which PPU1 does not have in dut_dppu_2ppu
                // mode. Plain single clocking event: a ternary over two
                // clocking blocks crashes the vcs1fe Rewrite phase.
                @(psd2mma_vif.mon_ck);
                available_pulse_raw[0] = mma2l1_vif.mon_ck.ppu_mma2cbdata_a_set_available_set_pkt.set_0;
                available_pulse_raw[1] = mma2l1_vif.mon_ck.ppu_mma2cbdata_a_set_available_set_pkt.set_1;
                // Checker-local cycle counter used by per-QPPU uop issue
                // interval checking.
                uop_issue_cycle++;
                perf_checker.tick();
                perf_analyzer.tick();
`ifdef VIVANTE_DV_DEBUG
                b_buffer_checker.tick();
`endif
                entry_id_check();
                entry_clear_check();

`ifdef VIVANTE_DV_DEBUG
                // RTL B-reuse verdict: the DUT taps are the authority for
                // whether this instruction reuses B or does a fresh read.
                // Sampled every cycle right after the instruction-acceptance
                // check, keyed by the RTL PC_plus_one (the checker's pc key).
                if (psd2mma_vif.mon_ck.umma_dbg_b_instr_valid) begin
                    int b_verdict_pc;
                    b_verdict_pc = psd2mma_vif.mon_ck.umma_dbg_b_reuse_hit_PC_plus_one;
                    if (umma_trace.exists(b_verdict_pc)) begin
                        b_buffer_checker.b_reuse_check(
                            b_verdict_pc,
                            psd2mma_vif.mon_ck.umma_dbg_b_reuse_hit_valid
                        );
                    end
                    else begin
                        `uvm_info(get_type_name(), $sformatf(
                            "RTL B reuse verdict for pc %0d not registered in this checker (peer PPU?), skip",
                            b_verdict_pc), UVM_LOW)
                    end
                end
`endif

                mma2l1_a_available_check(1'b0);
                mma2l1_a_available_check(1'b1);

                // Collect instruction dependency events before checking the
                // current cycle's UMMA source-read behavior.
                inst_dep_checker.observe_ldlstmb_l1_req(
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_valid,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_taken,
                    (mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.client ==
                     UMMA_REQ_LDLSTMB),
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.last,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.wg_cnt,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.group_id,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.is_4x256b,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.qppu_mask,
                    mma2l1_vif.mon_ck.ppu2l1lstx_rd_a_ldlstmb_req_pkt.PC_plus_one
                );

`ifdef VIVANTE_DV_DEBUG
                if(mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_wr_valid)begin
                    // An alloc request may reference a pc that this checker never
                    // registered (e.g. the peer PPU's instruction in dut_dppu_2ppu
                    // mode). Such a pc must not be checked - report and skip, like
                    // every other umma_trace access site in this checker.
                    if (umma_trace.exists(
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_PC_plus_one)) begin
                        b_buffer_checker.observe_b_lane_alloc(
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_wr_valid,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_is_normal_flag,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_is_shift_flag,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_normal_wr_addr,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_shift_wr_addr,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_normal_wr_quadrant_id,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_shift_wr_quadrant_id,
                            mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_PC_plus_one,
                            my_ppu_id,
                            umma_trace[mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_PC_plus_one].d_mode,
                            umma_trace[mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_PC_plus_one].wg_cnt
                        );
                    end
                    else begin
                        `uvm_warning("UMMA CHECKER",
                            $sformatf("[main_phase], B lane alloc request for unregistered pc %0d (ppu_side=%0d), skip b_buffer_checker observe",
                                      mma2l1_vif.mon_ck.ppu2l1lstx_rd_b_req_PC_plus_one, ppu_side))
                    end
                end
`endif

                handle_inst_dep_events(
                    0,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.wg_cnt,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.group_id,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.mb_address,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_PC_plus_one,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_mbshift_done,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_mbshift_wg_cnt,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_mbshift_group_id,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_ldlstmb_done,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_ldlstmb_wg_cnt,
                    qppu_mma_0_vif.mon_ck.qppu2ppu_ldlstmb_group_id
                );
                handle_inst_dep_events(
                    1,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.wg_cnt,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.group_id,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.mb_address,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_PC_plus_one,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_mbshift_done,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_mbshift_wg_cnt,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_mbshift_group_id,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_ldlstmb_done,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_ldlstmb_wg_cnt,
                    qppu_mma_1_vif.mon_ck.qppu2ppu_ldlstmb_group_id
                );
                handle_inst_dep_events(
                    2,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.wg_cnt,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.group_id,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.mb_address,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_PC_plus_one,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_mbshift_done,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_mbshift_wg_cnt,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_mbshift_group_id,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_ldlstmb_done,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_ldlstmb_wg_cnt,
                    qppu_mma_2_vif.mon_ck.qppu2ppu_ldlstmb_group_id
                );
                handle_inst_dep_events(
                    3,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.wg_cnt,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.group_id,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_pkt.mb_address,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_PC_plus_one,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_mbshift_done,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_mbshift_wg_cnt,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_mbshift_group_id,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_ldlstmb_done,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_ldlstmb_wg_cnt,
                    qppu_mma_3_vif.mon_ck.qppu2ppu_ldlstmb_group_id
                );

                handle_mbshift_pkt(
                    0,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid
                );
                handle_mbshift_pkt(
                    1,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid
                );
                handle_mbshift_pkt(
                    2,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid
                );
                handle_mbshift_pkt(
                    3,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_umma_mbshift_valid
                );

                // Sample arv first so same-cycle forwarding can match.
                observe_2wg_tcmbar_arv(
                    psd2mma_vif.mon_ck.dppu_mma2ppu_mma_tcmbar_arv_valid_mon,
                    psd2mma_vif.mon_ck.dppu_mma2ppu_mma_tcmbar_arv_info_mon
                );
                check_tembar_pkt_compare(
                    psd2mma_vif.mon_ck.ppu_mma2cbctrl_tembar_req_valid,
                    psd2mma_vif.mon_ck.ppu_mma2cbctrl_tembar_req_pkt,
                    psd2mma_vif.mon_ck.ppu_mma2cbctrl_tembar_req_PC_plus_one
                );

                // Compare the one-WG/two-WG LDLSTMB chkdep outputs against the
                // MBSHIFT plus LDLSTMB.4x256b expected streams.
                check_one_qppu_chkdep(
                    0,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_client,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_client
                );
                check_one_qppu_chkdep(
                    1,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_client,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_client
                );
                check_one_qppu_chkdep(
                    2,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_client,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_client
                );
                check_one_qppu_chkdep(
                    3,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_one_wg_ldlstmb_chkdep_instr_client,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_valid,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_taken,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_two_wg_ldlstmb_chkdep_instr_client
                );

                // 1. Check source-request dependency at valid. Accepted-request
                // bookkeeping remains valid && taken; then collect rd_done.
                `UMMA_CHECK_ONE_QPPU_SRC(0, qppu_mma_0_vif)
                `UMMA_CHECK_ONE_QPPU_SRC(1, qppu_mma_1_vif)
                `UMMA_CHECK_ONE_QPPU_SRC(2, qppu_mma_2_vif)
                `UMMA_CHECK_ONE_QPPU_SRC(3, qppu_mma_3_vif)

                // 2. Then update RsrcTrace and keep_state from src read requests.
                for (int qid = 0; qid < 4; qid++) begin
                    src_read_check(qid, pscvA);
                    src_read_check(qid, pscvSfa);
                    src_read_check(qid, pscvSfb);
                    src_read_check(qid, pscvMeta);
                end

                // 3. Finally check uop done/issue after resource trace is current.
                `UMMA_CHECK_ONE_QPPU_UOP(0, qppu_mma_0_vif)
                `UMMA_CHECK_ONE_QPPU_UOP(1, qppu_mma_1_vif)
                `UMMA_CHECK_ONE_QPPU_UOP(2, qppu_mma_2_vif)
                `UMMA_CHECK_ONE_QPPU_UOP(3, qppu_mma_3_vif)

`ifdef VIVANTE_DV_DEBUG
                // UOP paddr/debug_req_valid triggers the B read checker:
                // first-read reuse/allocation prerequisite + lane ownership.
                // Never allocate owners or free lanes from this read path.
                b_buffer_checker.observe_uop_lane_read_check(
                    qppu_mma_0_vif.mon_ck.ppu2qppu_dbg_req_valid, 0,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_uop_paddr_0,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_uop_paddr_1,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_req_uop_mask_shift_bit,
                    qppu_mma_0_vif.mon_ck.ppu2qppu_dbg_req_PC_plus_one
                );
                b_buffer_checker.observe_uop_lane_read_check(
                    qppu_mma_1_vif.mon_ck.ppu2qppu_dbg_req_valid, 1,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_uop_paddr_0,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_uop_paddr_1,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_req_uop_mask_shift_bit,
                    qppu_mma_1_vif.mon_ck.ppu2qppu_dbg_req_PC_plus_one
                );
                b_buffer_checker.observe_uop_lane_read_check(
                    qppu_mma_2_vif.mon_ck.ppu2qppu_dbg_req_valid, 2,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_uop_paddr_0,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_uop_paddr_1,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_req_uop_mask_shift_bit,
                    qppu_mma_2_vif.mon_ck.ppu2qppu_dbg_req_PC_plus_one
                );
                b_buffer_checker.observe_uop_lane_read_check(
                    qppu_mma_3_vif.mon_ck.ppu2qppu_dbg_req_valid, 3,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_uop_paddr_0,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_uop_paddr_1,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_req_uop_mask_shift_bit,
                    qppu_mma_3_vif.mon_ck.ppu2qppu_dbg_req_PC_plus_one
                );

                // ref_cnt_dbg_q0..q3 are quadrant IDs, not QPPU IDs.
                // Each valid DEC directly releases its {PC, physical lane}.
                b_buffer_checker.observe_b_lane_dec(
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_dec_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_dec_addr,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_dec_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_dec_addr,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_dec_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_dec_addr,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_dec_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_dec_addr,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_dec_PC_plus_one
                );

                // MaxShift CLEAR events also identify quadrants, not QPPUs.
                // clear_lane_mask selects addr_0..addr_3 for direct PC/lane release.
                b_buffer_checker.observe_b_lane_clear(
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_0,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_1,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_2,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_3,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_4,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_5,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_6,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q0_clear_addr_7,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_0,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_1,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_2,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_3,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_4,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_5,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_6,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q1_clear_addr_7,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_0,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_1,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_2,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_3,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_4,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_5,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_6,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q2_clear_addr_7,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_valid,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_0,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_1,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_2,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_3,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_4,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_5,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_6,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_q3_clear_addr_7,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_clear_lane_mask,
                    mma2l1_vif.mon_ck.ref_cnt_dbg_clear_PC_plus_one
                );

`endif
            end
        end

        begin
            mma2l1_b2b_check();
        end

    join

endtask

