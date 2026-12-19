

// ============================================================
// B-Buffer Lane Resource Checker
// Target model:
//   * Resolve B reuse at umma_instr_valid by walking instruction order.
//   * Changes in ws/wg_cnt/sp/n_size clear all keeps. Check max_shift per sub-buffer.
//   * Reuse only a previously kept/valid B sub-buffer source.
//   * Ownership is tracked per {physical lane, QPPU, PC}.
//   * On the first valid UOP read request, a reuse miss must have sent a
//     B lane allocation request; delayed allocation readiness is separate.
//   * UOP paddr/read debug validates that the requested lane is allocated
//     and owned; it never releases a lane.
//   * ref_cnt_dbg_q0..q3 identify QUADRANTS, not QPPUs.
//   * DEC/CLEAR valid, PC, addresses and CLEAR mask are sampled together.
//     After three checker cycles, each selected address retires its {lane,PC}
//     reference once. No QPPU release-mask wait.
//   * QPPU masks describe read ownership only; other PCs/reusers stay live.
// ============================================================
class pscUmmaBBufferChecker;

    localparam int NUM_LANES = 128;
    localparam int ALLOC_CHECK_DELAY = 4;
    localparam int RELEASE_CHECK_DELAY = 3;

    typedef struct {
        bit           b_keep;
        bit           b_reuse;
        bit [1:0]     b_buf_sel;
        bit           ws;
        bit           wg_cnt;
        bit           sp;
        int           n_size;
        bit [1:0]     max_shift;
        psceUmmaDmode d_mode;
        bit           ppu_id;
        bit[5:0]      group_id;
        // Reuse-identity fields the kept B data depends on.
        bit [2:0]     kind;
        bit [2:0]     b_type;
        bit [3:0]     m_size;
        bit           b_trans;
        bit [2:0]     swizzle_mode;   // b_ls_desc[44:42]
        bit [3:0]     b_buf_sel_read_done;
    } bbuf_instr_t;

    // One bit per available physical B sub-buffer, indexed by b0..b3.
    typedef enum bit [3:0] {
        B0       = 4'b0001,
        B0B1     = 4'b0011,
        B0B1B2B3 = 4'b1111
    } b_physical_layout_t;
    b_physical_layout_t physical_layout;

    bbuf_instr_t instr_info[int];
    int          instr_order[$];
    int          reuse_source_pc[int];
    bit          reuse_match[int];
    bit          b_data_ready[int];
    bit          own_b_req_seen[int];

    // Request observation is separate from delayed lane-allocation readiness.
    // Set ONLY by wr_valid with a normal/shift allocation request for this PC.
    bit          b_lane_alloc_req_seen[int];
    // First valid UOP read request across all QPPUs, one check per PC.
    bit          first_uop_read_seen[int];

    // Lane state. lane_pc is the original physical-data producer and is
    // preserved across all reuse users.
    bit       lane_valid[NUM_LANES];
    bit       lane_keep[NUM_LANES];
    bit       lane_is_shift[NUM_LANES];
    int       lane_pc[NUM_LANES];
    int       lane_ref_cnt[NUM_LANES];
    int       lane_qppu_owner_count[NUM_LANES][4];
    int       lane_last_reuse_pc[NUM_LANES];

    // Nested associative maps: lane_qppu_pc_user[{lane,qppu}][pc].
    bit       lane_qppu_pc_user[int][int];
    bit [3:0] lane_pc_expected_qppu_mask[NUM_LANES][int];
    // One RefCnt per {lane,PC}; true after a quadrant DEC/CLEAR retires it.
    bit       lane_pc_ref_released[NUM_LANES][int];

    // Per instruction, index = qppu*NUM_LANES + lane.
    bit       instr_lane_owned[int][int];

    int cycle_cnt;
    typedef struct {
        int       pc;
        int       lane;
        bit [3:0] cover_mask;
        bit       is_shift;
        string    kind;
        int       due_cycle;
    } alloc_evt_t;
    alloc_evt_t alloc_q[$];

    // Complete debug-event snapshots, copied by value into one ordered queue.
    // DEC uses addr[][0] and addr_mask=8'h01; CLEAR retains all eight slots.
    typedef struct {
        int       pc;
        bit       is_shift;
        bit [3:0] quadrant_valid;
        bit [6:0] addr[4][8];
        bit [7:0] addr_mask;
        int       due_cycle;
    } release_evt_t;
    release_evt_t release_q[$];

    function new(string name = "pscUmmaBBufferChecker");
        reset();
    endfunction

    function void reset();
        for (int lane = 0; lane < NUM_LANES; lane++) begin
            lane_valid[lane]        = 1'b0;
            lane_keep[lane]         = 1'b0;
            lane_is_shift[lane]     = 1'b0;
            lane_pc[lane]           = -1;
            lane_ref_cnt[lane]      = 0;
            lane_last_reuse_pc[lane]= -1;
            lane_pc_expected_qppu_mask[lane].delete();
            lane_pc_ref_released[lane].delete();
            for (int qid = 0; qid < 4; qid++)
                lane_qppu_owner_count[lane][qid] = 0;
        end
        instr_info.delete();
        instr_order.delete();
        physical_layout = B0;
        reuse_source_pc.delete();
        reuse_match.delete();
        b_data_ready.delete();
        own_b_req_seen.delete();
        b_lane_alloc_req_seen.delete();
        first_uop_read_seen.delete();
        lane_qppu_pc_user.delete();
        instr_lane_owned.delete();
        alloc_q.delete();
        release_q.delete();
        cycle_cnt = 0;
    endfunction

    function int get_b_sub_buffer_num(bit ws, bit wg_cnt, bit sp, int n_size);
        if (ws && !wg_cnt && !sp && (n_size == 8))
            return 4;
        else if (ws && !wg_cnt && !sp && (n_size == 16))
            return 2;
        else if (ws && !wg_cnt && sp && (n_size == 8))
            return 2;
        else
            return 1;
    endfunction

    // QPPU coverage of a lane allocation, matching the existing allocation
    // mapping. The resulting mask is recorded per lane and per PC.
    function bit [3:0] get_qppu_cover_mask(
        input bit           wg_cnt,
        input bit           ppu_id,
        input psceUmmaDmode d_mode,
        input bit [1:0]     quadrant_id
    );
        bit [3:0] mask;
        mask = 4'b0000;
        case (d_mode)
            pscvDmode1x4: begin
                if (!wg_cnt && (quadrant_id < 4))
                    mask = (4'b0001 << quadrant_id);
            end
            pscvDmode2x2: begin
                if (!wg_cnt) begin
                    if (quadrant_id == 2'd0)      mask = 4'b0011;
                    else if (quadrant_id == 2'd1) mask = 4'b1100;
                end
                else if (quadrant_id == 2'd0) begin
                    mask = ppu_id ? 4'b1100 : 4'b0011;
                end
            end
            pscvDmode4x1: begin
                if (quadrant_id == 2'd0)
                    mask = 4'b1111;
            end
            default: mask = 4'b0000;
        endcase
        return mask;
    endfunction

    function int qppu_lane_index(input int qppu_id, input int lane);
        return qppu_id * NUM_LANES + lane;
    endfunction

    function int lane_qppu_key(input int lane, input int qppu_id);
        return lane * 4 + qppu_id;
    endfunction

    // Walk back from pc to the most recent user of the same physical B sub-buffer.
    function int find_reuse_source(input int pc);
        int idx;
        int candidate_pc;
        int start_index = -1;
        bit [1:0] sel_mask;
        bit [1:0] p_buf_sel;
        bbuf_instr_t prev, curr;
        string diff = "";

        if (!instr_info.exists(pc)) begin
            `uvm_info("B_BUFFER_CHECKER",
                $sformatf("find_reuse_source MISS pc=%0d unregistered", pc), UVM_LOW)
            return -1;
        end

        curr = instr_info[pc];
        for (idx = instr_order.size() - 1; idx >= 0; idx--) begin
            if (instr_order[idx] == pc) begin
                start_index = idx;
                break;
            end
        end
        if (start_index == -1) begin
            `uvm_error("B_BUFFER_CHECKER", $sformatf("find_reuse_source MISS pc=%0d missing from instr_order", pc))
            return -1;
        end

        // Later instructions may already be registered when this verdict arrives.
        if (start_index == 0) begin

            `uvm_info("B_BUFFER_CHECKER",
                $sformatf("find_reuse_source MISS pc=%0d first instruction", pc), UVM_LOW)
            return -1;
        end

        // Use the committed layout for slot selection only.
        case (physical_layout)
            B0:       sel_mask = 2'b00;
            B0B1:     sel_mask = 2'b01;
            B0B1B2B3: sel_mask = 2'b11;
            default: begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("find_reuse_source pc=%0d invalid physical_layout=%b", pc, physical_layout))
                return -1;
            end
        endcase
        p_buf_sel = curr.b_buf_sel & sel_mask;

        for (idx = start_index - 1; idx >= 0; idx--) begin
            candidate_pc = instr_order[idx];
            prev = instr_info[candidate_pc];

            // Check global clear before skipping a different sub-buffer.
            if (prev.ws != curr.ws)
                diff = {diff, $sformatf(" ws=%0d->%0d", prev.ws, curr.ws)};
            if (prev.wg_cnt != curr.wg_cnt)
                diff = {diff, $sformatf(" wg_cnt=%0d->%0d", prev.wg_cnt, curr.wg_cnt)};
            if (prev.sp != curr.sp)
                diff = {diff, $sformatf(" sp=%0d->%0d", prev.sp, curr.sp)};
            if (prev.n_size != curr.n_size)
                diff = {diff, $sformatf(" n_size=%0d->%0d", prev.n_size, curr.n_size)};
            if (diff != "") begin

                `uvm_info("B_BUFFER_CHECKER",
                    $sformatf("find_reuse_source MISS pc=%0d candidate_pc=%0d global_clear (candidate->current)%s",
                              pc, candidate_pc, diff), UVM_LOW)
                return -1;
            end

            // Even a fresh read can change the layout, so check global clear first.
            if (!curr.b_reuse || !curr.ws || curr.wg_cnt) begin
                `uvm_info("B_BUFFER_CHECKER",
                    $sformatf("find_reuse_source MISS pc=%0d ineligible b_reuse=%0b ws=%0b wg_cnt=%0b (required 1/1/0)",
                              pc, curr.b_reuse, curr.ws, curr.wg_cnt), UVM_LOW)
                return -1;
            end

            if ((prev.b_buf_sel & sel_mask) != p_buf_sel)
                continue;

            // Report every mismatch on the latest matching sub-buffer.
            if (!prev.b_keep)
                diff = {diff, " candidate.b_keep=0 (required 1)"};
            if (prev.ppu_id != curr.ppu_id)
                diff = {diff, $sformatf(" ppu_id=%0d->%0d", prev.ppu_id, curr.ppu_id)};
            if (prev.group_id != curr.group_id)
                diff = {diff, $sformatf(" group_id=%0d->%0d", prev.group_id, curr.group_id)};
            if (prev.b_buf_sel != curr.b_buf_sel)
                diff = {diff, $sformatf(" b_buf_sel=%0d->%0d", prev.b_buf_sel, curr.b_buf_sel)};
            if (prev.kind != curr.kind)
                diff = {diff, $sformatf(" kind=%0d->%0d", prev.kind, curr.kind)};
            if (prev.b_type != curr.b_type)
                diff = {diff, $sformatf(" b_type=%0d->%0d", prev.b_type, curr.b_type)};
            if (prev.m_size != curr.m_size)
                diff = {diff, $sformatf(" m_size=%0d->%0d", prev.m_size, curr.m_size)};
            if (prev.b_trans != curr.b_trans)
                diff = {diff, $sformatf(" b_trans=%0d->%0d", prev.b_trans, curr.b_trans)};
            if (prev.swizzle_mode != curr.swizzle_mode)
                diff = {diff, $sformatf(" swizzle_mode=%0d->%0d", prev.swizzle_mode, curr.swizzle_mode)};
            if (prev.max_shift != curr.max_shift)
                diff = {diff, $sformatf(" max_shift=%0d->%0d", prev.max_shift, curr.max_shift)};
            if (diff != "") begin
                `uvm_info("B_BUFFER_CHECKER",
                    $sformatf("find_reuse_source MISS pc=%0d candidate_pc=%0d layout=%s p_buf_sel=%0d (candidate->current)%s",
                              pc, candidate_pc, physical_layout.name(), p_buf_sel, diff), UVM_LOW)
                return -1;
            end

            `uvm_info("B_BUFFER_CHECKER",
                $sformatf("find_reuse_source HIT pc=%0d source_pc=%0d b_buf_sel=%0d",
                          pc, candidate_pc, curr.b_buf_sel), UVM_LOW)
            return candidate_pc;
        end
        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("find_reuse_source MISS pc=%0d no earlier record with layout=%s p_buf_sel=%0d (scanned %0d)",
                      pc, physical_layout.name(), p_buf_sel, start_index), UVM_LOW)
        return -1;
    endfunction

    // RTL B-reuse verdict observer and comparator:
    //   umma_dbg_b_instr_valid           - a B read stream event is visible
    //   umma_dbg_b_reuse_hit_valid       - 1 reuses, 0 fresh read
    //   umma_dbg_b_reuse_hit_PC_plus_one - instruction the event belongs to
    // The expected value is recomputed independently from the b_keep/b_reuse
    // fields with the same flop formula the RTL uses, so a disagreement is a
    // real design/bench defect rather than a tautology.
    // Key is the RTL PC_plus_one, the same key every umma_trace lookup uses.
    function void b_reuse_check(
        input int pc,
        input bit rtl_reuse_hit
    );
        int exp_source;
        if (!instr_info.exists(pc)) begin
            `uvm_info("B_BUFFER_CHECKER",
                $sformatf("RTL B reuse verdict for unregistered pc %0d, skip", pc), UVM_LOW)
            return;
        end

        // Independent expected value, derived only from the instruction
        // fields (b_reuse/b_keep) and the modelled keep state.
        begin
            bit exp_hit;
            exp_source = find_reuse_source(pc);
            exp_hit    = (exp_source >= 0);
            if (rtl_reuse_hit !== exp_hit) begin
                `uvm_error("B_BUFFER_CHECKER", $sformatf(
                    "B reuse hit mismatch: pc %0d expected %0d, RTL %0d (b_reuse %0d, b_keep %0d, b_buf_sel %0d, ws %0d, wg_cnt %0d, sp %0d, n_size %0d, max_shift %0d, expected source pc %0d)",
                    pc, exp_hit, rtl_reuse_hit,
                    instr_info[pc].b_reuse, instr_info[pc].b_keep,
                    instr_info[pc].b_buf_sel,
                    instr_info[pc].ws, instr_info[pc].wg_cnt,
                    instr_info[pc].sp, instr_info[pc].n_size,
                    instr_info[pc].max_shift,
                    exp_source))
                return;
            end
            else begin
                `uvm_info("B_BUFFER_CHECKER", $sformatf(
                    "B reuse verdict match: pc %0d hit %0d source pc %0d",
                    pc, exp_hit, exp_source), UVM_LOW)
            end
        end

        // Commit layout only on an agreed miss, using the RTL verdict PC.
        if (!rtl_reuse_hit) begin
            bbuf_instr_t curr;
            curr = instr_info[pc];
            // Table 4-1: n_size encodes N / 8.
            physical_layout = B0;
            if (curr.ws && !curr.wg_cnt) begin
                if (!curr.sp && curr.n_size == 8)
                    physical_layout = B0B1B2B3;
                else if ((!curr.sp && curr.n_size == 16) || (curr.sp && curr.n_size == 8))
                    physical_layout = B0B1;
            end

            reuse_match[pc] = 1'b0;
            reuse_source_pc[pc] = -1;
            `uvm_info("B_BUFFER_CHECKER",
                $sformatf("RTL B reuse MISS: pc %0d b_buf_sel %0d -> fresh full B read physical_layout=%s",
                          pc, curr.b_buf_sel, physical_layout.name()), UVM_LOW)
            return;
        end

        reuse_match[pc] = 1'b1;
        reuse_source_pc[pc] = exp_source;
        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("RTL B reuse HIT: pc %0d b_buf_sel %0d -> source pc %0d",
                      pc, instr_info[pc].b_buf_sel, reuse_source_pc[pc]), UVM_LOW)
        if (reuse_source_pc[pc] >= 0)
            bind_existing_source_lanes(pc, reuse_source_pc[pc]);
    endfunction

    // Called at umma_instr_valid. Records the reuse INTENT only; the hit/miss
    // verdict arrives later through b_reuse_check (b_read_ctrl is
    // a later pipeline stage than instruction acceptance).
    function void observe_instr_register(
        input int pc,
        input bit b_keep_val,
        input bit b_reuse_val,
        input bit [1:0] b_buf_sel,
        input bit ws,
        input bit wg_cnt,
        input bit sp,
        input int n_size,
        input psceUmmaDmode d_mode,
        input bit [1:0] max_shift_val,
        input bit ppu_id,
        input bit [5:0] group_id,
        input bit [2:0] kind,
        input bit [2:0] b_type,
        input bit [3:0] m_size,
        input bit b_trans,
        input bit [2:0] swizzle_mode
    );
        if (instr_info.exists(pc)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("Duplicate UMMA instruction registration for pc %0d", pc))
            return;
        end

        instr_info[pc].b_keep    = b_keep_val;
        instr_info[pc].b_reuse   = b_reuse_val;
        instr_info[pc].b_buf_sel = b_buf_sel;
        instr_info[pc].ws        = ws;
        instr_info[pc].wg_cnt    = wg_cnt;
        instr_info[pc].sp        = sp;
        instr_info[pc].n_size    = n_size;
        instr_info[pc].d_mode    = d_mode;
        instr_info[pc].max_shift = max_shift_val;
        instr_info[pc].ppu_id       = ppu_id;
        instr_info[pc].group_id     = group_id;
        instr_info[pc].kind          = kind;
        instr_info[pc].b_type        = b_type;
        instr_info[pc].m_size        = m_size;
        instr_info[pc].b_trans       = b_trans;
        instr_info[pc].swizzle_mode  = swizzle_mode;
        instr_order.push_back(pc);
        reuse_match[pc] = 1'b0;
        reuse_source_pc[pc] = -1;
        b_data_ready[pc] = 1'b0;
        own_b_req_seen[pc] = 1'b0;
        // Preserve an allocation request if its monitor event arrived earlier.
        if (!b_lane_alloc_req_seen.exists(pc))
            b_lane_alloc_req_seen[pc] = 1'b0;
        first_uop_read_seen[pc] = 1'b0;

        for (int qid = 0; qid < 4; qid++) begin
            for (int lane = 0; lane < NUM_LANES; lane++) begin
                instr_lane_owned[pc][qppu_lane_index(qid, lane)] = 1'b0;
            end
        end

        // Reuse INTENT only. The hit/miss verdict is taken from the RTL
        // taps in b_reuse_check(); a b_reuse=1 instruction is
        // NOT marked as a reuse user here.
    endfunction

    // Called from the actual PPU2L1 transaction monitor, not only from the
    // delayed B-lane allocation debug signal. A reuse-matched instruction
    // must not issue its own B read request; a reuse MISS (reuse_match=0)
    // is a legal fresh producer and does read.
    function void observe_b_l1_req(input int pc);
        if (!instr_info.exists(pc))
            return; // The top-level request checker reports unknown PCs.

        if (reuse_match.exists(pc) && reuse_match[pc]) begin
            if (!own_b_req_seen[pc]) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B_REUSE_UNEXPECTED_L1_REQ: pc %0d matched reuse source pc %0d but issued a PPU2L1 B request",
                              pc, reuse_source_pc[pc]))
            end
            own_b_req_seen[pc] = 1'b1;
            return;
        end

        own_b_req_seen[pc] = 1'b1;
    endfunction

    // When a producer allocates a B lane, every later reuse-matched
    // instruction whose source is this producer gains a reference to the
    // same lane (the physical data and refCnt persist across reuse users).
    // A reuse-matched instruction inherits the B lanes its source already
    // allocated. If the source lanes have not been allocated yet, the binding
    // happens later in propagate_lane_to_reusers when the source allocates.
    function void bind_existing_source_lanes(input int child_pc, input int source_pc);
        bit [3:0] source_mask;
        int lane;
        if (!b_data_ready.exists(source_pc) || !b_data_ready[source_pc])
            return;
        for (lane = 0; lane < NUM_LANES; lane++) begin
            if (lane_pc_expected_qppu_mask[lane].exists(source_pc)) begin
                source_mask = lane_pc_expected_qppu_mask[lane][source_pc];
                add_lane_owner(child_pc, lane, source_mask,
                               lane_is_shift[lane], lane_pc[lane], 1'b1);
            end
        end
    endfunction

    function void propagate_lane_to_reusers(input int source_pc, input int lane);
        int child_pc;
        bit [3:0] source_mask;
        if (!lane_pc_expected_qppu_mask[lane].exists(source_pc))
            return;
        source_mask = lane_pc_expected_qppu_mask[lane][source_pc];
        foreach (instr_order[i]) begin
            child_pc = instr_order[i];
            if (reuse_match.exists(child_pc) && reuse_match[child_pc] &&
                (reuse_source_pc[child_pc] == source_pc)) begin
                add_lane_owner(child_pc, lane, source_mask,
                               lane_is_shift[lane], lane_pc[lane], 1'b1);
            end
        end
    endfunction

    function void add_lane_owner(
        input int pc,
        input int lane,
        input bit [3:0] cover_mask,
        input bit is_shift,
        input int root_pc,
        input bit propagate
    );
        int key;
        int idx;
        if ((lane < 0) || (lane >= NUM_LANES)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B lane allocation/reuse has out-of-range lane %0d for pc %0d", lane, pc))
            return;
        end
        if (cover_mask == 4'b0000) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B lane %0d pc %0d has empty expected QPPU mask", lane, pc))
            return;
        end
        // Repeated binding must not resurrect a retired reference for the
        // same PC. A later reuse PC gets its own new lane-PC reference.
        if (lane_pc_expected_qppu_mask[lane].exists(pc) &&
            lane_pc_ref_released[lane][pc]) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B lane %0d pc %0d owner was already released; cannot rebind the same reference", lane, pc))
            return;
        end
        if (!lane_valid[lane]) begin
            lane_valid[lane] = 1'b1;
            lane_pc[lane] = root_pc;
            lane_is_shift[lane] = is_shift;
        end
        else begin
            if (lane_is_shift[lane] != is_shift) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B lane %0d type mismatch: existing is_shift=%0d, new pc %0d is_shift=%0d",
                              lane, lane_is_shift[lane], pc, is_shift))
                return;
            end
            if (lane_pc[lane] != root_pc) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B lane %0d is still owned by root pc %0d; pc %0d attempted a different producer %0d",
                              lane, lane_pc[lane], pc, root_pc))
                return;
            end
        end

        if (!lane_pc_expected_qppu_mask[lane].exists(pc)) begin
            lane_pc_expected_qppu_mask[lane][pc] = 4'b0000;
            lane_pc_ref_released[lane][pc] = 1'b0;
            // RTL RefCnt is one reference per lane/PC, not one per QPPU bit.
            lane_ref_cnt[lane]++;
        end
        lane_pc_expected_qppu_mask[lane][pc] |= cover_mask;
        for (int qid = 0; qid < 4; qid++) begin
            if (cover_mask[qid]) begin
                key = lane_qppu_key(lane, qid);
                idx = qppu_lane_index(qid, lane);
                if (!lane_qppu_pc_user.exists(key) ||
                    !lane_qppu_pc_user[key].exists(pc)) begin
                    lane_qppu_pc_user[key][pc] = 1'b1;
                    lane_qppu_owner_count[lane][qid]++;
                end
                instr_lane_owned[pc][idx] = 1'b1;
            end
        end
        if (instr_info.exists(pc) && instr_info[pc].b_keep)
            lane_keep[lane] = 1'b1;
        b_data_ready[pc] = 1'b1;
        if (pc != lane_pc[lane])
            lane_last_reuse_pc[lane] = pc;
        if (propagate)
            propagate_lane_to_reusers(pc, lane);
    endfunction

    // Advance once at the start of each checker cycle. Allocations retain
    // their existing four-cycle delay. Releases are drained AFTER B reads,
    // internally at observe_b_lane_dec() entry, not here.
    function void tick();
        alloc_evt_t evt;
        cycle_cnt++;
        while ((alloc_q.size() > 0) && (alloc_q[0].due_cycle <= cycle_cnt)) begin
            evt = alloc_q.pop_front();
            alloc_lane_now(evt.pc, evt.lane, evt.cover_mask,
                           evt.is_shift, evt.kind);
        end
    endfunction

    function void alloc_lane(
        input int pc,
        input int lane,
        input bit [3:0] cover_mask,
        input bit is_shift,
        input string kind
    );
        alloc_evt_t evt;
        evt.pc = pc;
        evt.lane = lane;
        evt.cover_mask = cover_mask;
        evt.is_shift = is_shift;
        evt.kind = kind;
        evt.due_cycle = cycle_cnt + ALLOC_CHECK_DELAY;
        alloc_q.push_back(evt);
        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("B lane alloc queued: lane %0d %s pc %0d qppu_mask=%04b due=%0d",
                      lane, kind, pc, cover_mask, evt.due_cycle), UVM_LOW)
    endfunction

    function void alloc_lane_now(
        input int pc,
        input int lane,
        input bit [3:0] cover_mask,
        input bit is_shift,
        input string kind
    );
        if (!instr_info.exists(pc)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B lane alloc for unregistered pc %0d lane %0d", pc, lane))
            return;
        end
        if (reuse_match.exists(pc) && reuse_match[pc]) begin
            if (!own_b_req_seen[pc]) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B_REUSE_UNEXPECTED_L1_ALLOC: pc %0d matched reuse source pc %0d but produced a PPU2L1 B lane allocation without a prior request callback (lane %0d, %s)",
                              pc, reuse_source_pc[pc], lane, kind))
            end
            own_b_req_seen[pc] = 1'b1;
            return;
        end
        own_b_req_seen[pc] = 1'b1;
        if (lane_valid[lane] && (lane_pc[lane] != pc)) begin
            if (lane_ref_cnt[lane] != 0) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B lane %0d is still referenced (refCnt=%0d, root pc=%0d); fresh pc %0d cannot overwrite it",
                              lane, lane_ref_cnt[lane], lane_pc[lane], pc))
                return;
            end
            // Once all PC/QPPU users have released, a fresh allocation may
            // replace stale kept contents. Pending reuse users would already
            // hold their own references, so refCnt would be non-zero.
            lane_valid[lane] = 1'b0;
            lane_keep[lane] = 1'b0;
            lane_is_shift[lane] = 1'b0;
            lane_pc[lane] = -1;
        end
        add_lane_owner(pc, lane, cover_mask, is_shift, pc, 1'b1);
    endfunction

    function void observe_b_lane_alloc(
        input bit wr_valid,
        input bit is_normal,
        input bit is_shift,
        input bit [6:0] normal_wr_addr,
        input bit [6:0] shift_wr_addr,
        input bit [1:0] normal_quadrant_id,
        input bit [1:0] shift_quadrant_id,
        input int pc,
        input bit ppu_id,
        input psceUmmaDmode d_mode,
        input bit wg_cnt
    );
        if (!wr_valid) return;
        `uvm_info("[B Buffer B Lane Alloc]", $sformatf("ppu_id %d, pc %d, dmode %s, quadrant_id %d", ppu_id, pc, d_mode, normal_quadrant_id), UVM_LOW)
        // Record the request now, before ALLOC_CHECK_DELAY. A mere B L1
        // read request or inherited reuse lane does not satisfy this flag.
        if (is_normal || is_shift)
            b_lane_alloc_req_seen[pc] = 1'b1;
        if (is_normal)
            alloc_lane(pc, int'(normal_wr_addr),
                       get_qppu_cover_mask(wg_cnt, ppu_id, d_mode,
                                           normal_quadrant_id),
                       1'b0, "normal");
        if (is_shift)
            alloc_lane(pc, int'(shift_wr_addr),
                       get_qppu_cover_mask(wg_cnt, ppu_id, d_mode,
                                           shift_quadrant_id),
                       1'b1, "maxShift");
    endfunction

    // dbg_req_valid marks a UOP read attempt. On the first valid read for
    // this PC, check reuse or an observed own B lane allocation request.
    // Every read still validates physical-lane ownership. This path never
    // creates owners, updates release state, or decrements RefCnt.
    function void observe_uop_lane_read_check(
        input bit uop_valid,
        input int qppu_id,
        input bit [6:0] paddr_0,
        input bit [6:0] paddr_1,
        input bit [2:0] mask_shift_bit,
        input int uop_pc
    );
        bit [15:0] mask;
        bit [7:0]  mask_0;
        bit [7:0]  mask_1;
        bit [NUM_LANES-1:0] checked_lane;

        if (!uop_valid) return;
        if ((qppu_id < 0) || (qppu_id > 3)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("UOP lane read has illegal QPPU id %0d, pc %0d", qppu_id, uop_pc))
            return;
        end
        if (!instr_info.exists(uop_pc)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("UOP lane read for unregistered UMMA pc %0d qppu%0d", uop_pc, qppu_id))
            return;
        end

        // First-read prerequisite, once per PC across all QPPUs. Do not
        // confuse request observation with delayed allocation/data readiness.
        // Report and continue the normal lane checks; never control release.
        if (!first_uop_read_seen[uop_pc]) begin
            first_uop_read_seen[uop_pc] = 1'b1;
            if (!reuse_match[uop_pc] && !b_lane_alloc_req_seen[uop_pc]) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B_FIRST_UOP_NO_ALLOC_REQ: pc %0d qppu%0d first valid UOP read requested with reuse_match=0 and no B lane allocation request (b_reuse=%0b b_buf_sel=%0d)",
                              uop_pc, qppu_id, instr_info[uop_pc].b_reuse,
                              instr_info[uop_pc].b_buf_sel))
            end
        end

        mask   = 16'h00ff << mask_shift_bit;
        mask_0 = (mask_shift_bit == 3'd0) ? 8'hff : mask[7:0];
        mask_1 = (mask_shift_bit == 3'd0) ? 8'h00 : mask[15:8];
        checked_lane = '0;

        // Several set positions may select the same paddr. Validate each
        // distinct physical lane once; this path does not release ownership.
        for (int set = 0; set < 8; set++) begin
            int lane;
            if (mask_0[set])
                lane = int'(paddr_0);
            else if (mask_1[set])
                lane = int'(paddr_1);
            else
                continue;

            if ((lane < 0) || (lane >= NUM_LANES)) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("UOP lane read has out-of-range lane %0d pc %0d qppu%0d",
                              lane, uop_pc, qppu_id))
            end
            else if (!checked_lane[lane]) begin
                checked_lane[lane] = 1'b1;
                check_lane_read_owner(uop_pc, qppu_id, lane);
            end
        end
    endfunction

    // Validate a read against live lane ownership. Release is handled only
    // by observe_b_lane_dec()/observe_b_lane_clear() below.
    function void check_lane_read_owner(input int uop_pc, input int qppu_id, input int lane);
        int idx;
        int key;
        bit [3:0] expected_mask;

        if ((lane < 0) || (lane >= NUM_LANES)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("UOP lane read has out-of-range lane %0d pc %0d qppu%0d",
                          lane, uop_pc, qppu_id))
            return;
        end
        if (!lane_valid[lane]) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B_UOP_LANE_UNALLOCATED: lane %0d pc %0d qppu%0d",
                          lane, uop_pc, qppu_id))
            return;
        end
        if (!lane_pc_expected_qppu_mask[lane].exists(uop_pc)) begin
            expected_mask = lane_pc_expected_qppu_mask[lane].exists(lane_pc[lane]) ?
                            lane_pc_expected_qppu_mask[lane][lane_pc[lane]] : 4'b0000;
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B_UOP_LANE_PC_OWNER_MISMATCH: lane %0d qppu%0d read pc %0d, root pc %0d expected mask=%04b",
                          lane, qppu_id, uop_pc, lane_pc[lane], expected_mask))
            return;
        end

        expected_mask = lane_pc_expected_qppu_mask[lane][uop_pc];
        if (!expected_mask[qppu_id]) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B_UOP_LANE_UNEXPECTED_QPPU: lane %0d pc %0d qppu%0d expected mask=%04b",
                          lane, uop_pc, qppu_id, expected_mask))
            return;
        end
        if (lane_pc_ref_released[lane][uop_pc]) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B_UOP_LANE_READ_AFTER_RELEASE: lane %0d pc %0d qppu%0d",
                          lane, uop_pc, qppu_id))
            return;
        end

        idx = qppu_lane_index(qppu_id, lane);
        key = lane_qppu_key(lane, qppu_id);
        if (!lane_qppu_pc_user.exists(key) ||
            !lane_qppu_pc_user[key].exists(uop_pc) ||
            !instr_lane_owned[uop_pc][idx]) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B_UOP_LANE_NO_OWNERSHIP: lane %0d qppu%0d pc %0d has no live owner",
                          lane, qppu_id, uop_pc))
            return;
        end

        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("Validated B lane read: lane %0d pc %0d qppu%0d root pc %0d",
                      lane, uop_pc, qppu_id, lane_pc[lane]), UVM_LOW)
    endfunction

    // A quadrant DEC/CLEAR retires one lane-PC reference directly.
    // The QPPU mask is used ONLY to validate/clean this PC's read ownership;
    // it is never matched against debug-channel indices or release events.
    // Validate all affected owners before making any state change.
    function void release_lane_pc_refcnt(input int pc, input int lane);
        int key;
        int idx;
        bit [3:0] owner_mask;

        if ((lane < 0) || (lane >= NUM_LANES)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("B lane-PC release has out-of-range lane %0d pc %0d", lane, pc))
            return;
        end
        if (!lane_valid[lane] ||
            !lane_pc_expected_qppu_mask[lane].exists(pc)) begin
            `uvm_error("B_RELEASE_NO_OWNERSHIP",
                $sformatf("lane %0d pc %0d has no allocated lane-PC reference", lane, pc))
            return;
        end
        if (lane_pc_ref_released[lane][pc]) begin
            `uvm_error("B_RELEASE_DUPLICATE",
                $sformatf("lane %0d pc %0d reference was already released", lane, pc))
            return;
        end
        owner_mask = lane_pc_expected_qppu_mask[lane][pc];
        if (owner_mask == 4'b0000) begin
            `uvm_error("B_RELEASE_NO_OWNERSHIP",
                $sformatf("lane %0d pc %0d has an empty read-owner mask", lane, pc))
            return;
        end

        for (int qid = 0; qid < 4; qid++) begin
            if (owner_mask[qid]) begin
                key = lane_qppu_key(lane, qid);
                idx = qppu_lane_index(qid, lane);
                if (!lane_qppu_pc_user.exists(key) ||
                    !lane_qppu_pc_user[key].exists(pc) ||
                    !instr_lane_owned[pc][idx] ||
                    (lane_qppu_owner_count[lane][qid] <= 0)) begin
                    `uvm_error("B_RELEASE_NO_OWNERSHIP",
                        $sformatf("lane %0d pc %0d read ownership is not live on qppu%0d",
                                  lane, pc, qid))
                    return;
                end
            end
        end
        if (lane_ref_cnt[lane] <= 0) begin
            `uvm_error("B_RELEASE_REFCNT_UNDERFLOW",
                $sformatf("lane %0d pc %0d RefCnt underflow (refCnt=%0d)",
                          lane, pc, lane_ref_cnt[lane]))
            return;
        end

        for (int qid = 0; qid < 4; qid++) begin
            if (owner_mask[qid]) begin
                key = lane_qppu_key(lane, qid);
                idx = qppu_lane_index(qid, lane);
                lane_qppu_pc_user[key].delete(pc);
                lane_qppu_owner_count[lane][qid]--;
                instr_lane_owned[pc][idx] = 1'b0;
            end
        end
        lane_pc_ref_released[lane][pc] = 1'b1;
        // One reference per lane-PC, not one decrement per QPPU bit.
        lane_ref_cnt[lane]--;

        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("Released one B lane-PC reference: lane %0d pc %0d removed read-owner mask %04b, remaining RefCnt %0d",
                      lane, pc, owner_mask, lane_ref_cnt[lane]), UVM_LOW)
        if ((lane_ref_cnt[lane] == 0) && !lane_keep[lane]) begin
            lane_valid[lane] = 1'b0;
            lane_is_shift[lane] = 1'b0;
            lane_pc[lane] = -1;
        end
    endfunction

    // Normal DEC channels are quadrants 0..3. Snapshot all fields now;
    // consume at cycle_cnt+3, without accumulating any release mask.
    function void observe_b_lane_dec(
        input bit quad0_dec_valid, input bit [6:0] quad0_dec_addr,
        input bit quad1_dec_valid, input bit [6:0] quad1_dec_addr,
        input bit quad2_dec_valid, input bit [6:0] quad2_dec_addr,
        input bit quad3_dec_valid, input bit [6:0] quad3_dec_addr,
        input int dec_pc_plus_one
    );

        release_evt_t evt;

        // Existing top-level DEC observation is called EVERY cycle, including
        // all-invalid DEC cycles, after all four QPPU B read checks. Drain both
        // DEC and CLEAR snapshots here before capturing this cycle's DEC.
        // Delay/maturity handling stays entirely inside this B checker.
        process_pending_releases();

        evt.pc = dec_pc_plus_one;
        evt.is_shift = 1'b0;
        evt.addr_mask = 8'h01;
        evt.due_cycle = cycle_cnt + RELEASE_CHECK_DELAY;
        evt.quadrant_valid[0] = quad0_dec_valid;
        evt.quadrant_valid[1] = quad1_dec_valid;
        evt.quadrant_valid[2] = quad2_dec_valid;
        evt.quadrant_valid[3] = quad3_dec_valid;
        for (int quadrant_id = 0; quadrant_id < 4; quadrant_id++) begin
            for (int slot = 0; slot < 4; slot++)
                evt.addr[quadrant_id][slot] = '0;
        end
        evt.addr[0][0] = quad0_dec_addr;
        evt.addr[1][0] = quad1_dec_addr;
        evt.addr[2][0] = quad2_dec_addr;
        evt.addr[3][0] = quad3_dec_addr;

        if (evt.quadrant_valid != 4'b0000)
            release_q.push_back(evt);
    endfunction

    // MaxShift CLEAR channels are quadrants 0..3. Valid, PC, addresses and
    // clear_lane_mask travel together through the same three-cycle delay.
    function void observe_b_lane_clear(
        input bit quad0_clear_valid,
        input bit [6:0] quad0_clear_addr_0, input bit [6:0] quad0_clear_addr_1,
        input bit [6:0] quad0_clear_addr_2, input bit [6:0] quad0_clear_addr_3,
        input bit [6:0] quad0_clear_addr_4, input bit [6:0] quad0_clear_addr_5,
        input bit [6:0] quad0_clear_addr_6, input bit [6:0] quad0_clear_addr_7,
        input bit quad1_clear_valid,
        input bit [6:0] quad1_clear_addr_0, input bit [6:0] quad1_clear_addr_1,
        input bit [6:0] quad1_clear_addr_2, input bit [6:0] quad1_clear_addr_3,
        input bit [6:0] quad1_clear_addr_4, input bit [6:0] quad1_clear_addr_5,
        input bit [6:0] quad1_clear_addr_6, input bit [6:0] quad1_clear_addr_7,
        input bit quad2_clear_valid,
        input bit [6:0] quad2_clear_addr_0, input bit [6:0] quad2_clear_addr_1,
        input bit [6:0] quad2_clear_addr_2, input bit [6:0] quad2_clear_addr_3,
        input bit [6:0] quad2_clear_addr_4, input bit [6:0] quad2_clear_addr_5,
        input bit [6:0] quad2_clear_addr_6, input bit [6:0] quad2_clear_addr_7,
        input bit quad3_clear_valid,
        input bit [6:0] quad3_clear_addr_0, input bit [6:0] quad3_clear_addr_1,
        input bit [6:0] quad3_clear_addr_2, input bit [6:0] quad3_clear_addr_3,
        input bit [6:0] quad3_clear_addr_4, input bit [6:0] quad3_clear_addr_5,
        input bit [6:0] quad3_clear_addr_6, input bit [6:0] quad3_clear_addr_7,
        input bit [7:0] clear_lane_mask,
        input int clear_pc_plus_one
    );
        release_evt_t evt;

        evt.pc = clear_pc_plus_one;
        evt.is_shift = 1'b1;
        evt.addr_mask = clear_lane_mask;
        evt.due_cycle = cycle_cnt + RELEASE_CHECK_DELAY;
        evt.quadrant_valid[0] = quad0_clear_valid;
        evt.quadrant_valid[1] = quad1_clear_valid;
        evt.quadrant_valid[2] = quad2_clear_valid;
        evt.quadrant_valid[3] = quad3_clear_valid;

        evt.addr[0][0] = quad0_clear_addr_0;
        evt.addr[0][1] = quad0_clear_addr_1;
        evt.addr[0][2] = quad0_clear_addr_2;
        evt.addr[0][3] = quad0_clear_addr_3;
        evt.addr[0][4] = quad0_clear_addr_4;
        evt.addr[0][5] = quad0_clear_addr_5;
        evt.addr[0][6] = quad0_clear_addr_6;
        evt.addr[0][7] = quad0_clear_addr_7;

        evt.addr[1][0] = quad1_clear_addr_0;
        evt.addr[1][1] = quad1_clear_addr_1;
        evt.addr[1][2] = quad1_clear_addr_2;
        evt.addr[1][3] = quad1_clear_addr_3;
        evt.addr[1][4] = quad1_clear_addr_4;
        evt.addr[1][5] = quad1_clear_addr_5;
        evt.addr[1][6] = quad1_clear_addr_6;
        evt.addr[1][7] = quad1_clear_addr_7;

        evt.addr[2][0] = quad2_clear_addr_0;
        evt.addr[2][1] = quad2_clear_addr_1;
        evt.addr[2][2] = quad2_clear_addr_2;
        evt.addr[2][3] = quad2_clear_addr_3;
        evt.addr[2][4] = quad2_clear_addr_4;
        evt.addr[2][5] = quad2_clear_addr_5;
        evt.addr[2][6] = quad2_clear_addr_6;
        evt.addr[2][7] = quad2_clear_addr_7;

        evt.addr[3][0] = quad3_clear_addr_0;
        evt.addr[3][1] = quad3_clear_addr_1;
        evt.addr[3][2] = quad3_clear_addr_2;
        evt.addr[3][3] = quad3_clear_addr_3;
        evt.addr[3][4] = quad3_clear_addr_4;
        evt.addr[3][5] = quad3_clear_addr_5;
        evt.addr[3][6] = quad3_clear_addr_6;
        evt.addr[3][7] = quad3_clear_addr_7;

        if (evt.quadrant_valid != 4'b0000)
            release_q.push_back(evt);
    endfunction

    // Internal drain, called by observe_b_lane_dec() once each checker cycle
    // AFTER all B reads, even when all DEC valids are zero. T -> T+3;
    // current observation is captured only after old snapshots are consumed.
    // Same-cycle DEC then CLEAR order is kept; no new top-level call is needed.
    local function void process_pending_releases();
        release_evt_t evt;
        bit [NUM_LANES-1:0] seen_lane_by_quadrant[4];

        while ((release_q.size() > 0) &&
               (release_q[0].due_cycle <= cycle_cnt)) begin
            evt = release_q.pop_front();
            for (int quadrant_id = 0; quadrant_id < 4; quadrant_id++) begin
                seen_lane_by_quadrant[quadrant_id] = '0;
                if (evt.quadrant_valid[quadrant_id]) begin
                    for (int slot = 0; slot < 8; slot++) begin
                        int lane;
                        if (!evt.addr_mask[slot])
                            continue;
                        lane = int'(evt.addr[quadrant_id][slot]);
                        // Dedup selected CLEAR slots only within this quadrant;
                        // cross-quadrant/event duplicates still reach the guard.
                        if (!seen_lane_by_quadrant[quadrant_id][lane]) begin
                            seen_lane_by_quadrant[quadrant_id][lane] = 1'b1;
                            record_lane_release_quadrant(
                                evt.pc, quadrant_id, lane, evt.is_shift,
                                evt.is_shift ? "maxShift CLEAR" : "normal DEC");
                        end
                    end
                end
            end
        end
    endfunction

    // Debug channel q0..q3 means quadrant_id 0..3, NEVER qppu_id.
    // PC and the physical address identify the reference to retire. The
    // quadrant is event metadata; do not wait for other quadrants/QPPUs.
    function void record_lane_release_quadrant(
        input int pc,
        input int quadrant_id,
        input int lane,
        input bit is_shift,
        input string release_kind
    );
        if (!instr_info.exists(pc)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("%s for unregistered UMMA pc %0d lane %0d quadrant%0d",
                          release_kind, pc, lane, quadrant_id))
            return;
        end
        if ((quadrant_id < 0) || (quadrant_id > 3) ||
            (lane < 0) || (lane >= NUM_LANES)) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("%s has illegal lane/quadrant: lane %0d pc %0d quadrant%0d",
                          release_kind, lane, pc, quadrant_id))
            return;
        end
        if (!lane_pc_expected_qppu_mask[lane].exists(pc)) begin
            `uvm_error("B_RELEASE_NO_OWNERSHIP",
                $sformatf("%s has no lane-PC owner: lane %0d pc %0d quadrant%0d root pc %0d",
                          release_kind, lane, pc, quadrant_id, lane_pc[lane]))
            return;
        end
        if (lane_pc_ref_released[lane][pc]) begin
            `uvm_error("B_RELEASE_DUPLICATE",
                $sformatf("Duplicate %s: lane %0d pc %0d quadrant%0d reference already released",
                          release_kind, lane, pc, quadrant_id))
            return;
        end
        if (!lane_valid[lane]) begin
            `uvm_error("B_RELEASE_LANE_UNALLOCATED",
                $sformatf("%s for unallocated lane %0d pc %0d quadrant%0d",
                          release_kind, lane, pc, quadrant_id))
            return;
        end
        if (lane_is_shift[lane] != is_shift) begin
            `uvm_error("B_RELEASE_LANE_KIND_MISMATCH",
                $sformatf("%s kind mismatch on lane %0d pc %0d quadrant%0d (lane is_shift=%0d)",
                          release_kind, lane, pc, quadrant_id, lane_is_shift[lane]))
            return;
        end

        `uvm_info("B_BUFFER_CHECKER",
            $sformatf("B quadrant release event: %s lane %0d pc %0d quadrant%0d",
                      release_kind, lane, pc, quadrant_id), UVM_LOW)
        release_lane_pc_refcnt(pc, lane);
    endfunction

    function void check_phase();
        // Do not flush early at end-of-test; pending releases need real clocks.
        if (release_q.size() != 0) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("%0d delayed B lane releases remain pending at sim end (cycle=%0d, first pc=%0d due=%0d)",
                          release_q.size(), cycle_cnt, release_q[0].pc, release_q[0].due_cycle))
        end
        if (alloc_q.size() != 0) begin
            `uvm_error("B_BUFFER_CHECKER",
                $sformatf("%0d delayed B lane allocations remain pending at sim end", alloc_q.size()))
        end
        foreach (instr_info[pc]) begin
            if (instr_info[pc].b_reuse && reuse_match.exists(pc) && reuse_match[pc] &&
                !b_data_ready[pc]) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B_REUSE_DATA_NOT_READY: pc %0d waiting for source pc %0d", pc, reuse_source_pc[pc]))
            end
        end
        for (int lane = 0; lane < NUM_LANES; lane++) begin
            if (lane_ref_cnt[lane] != 0) begin
                `uvm_error("B_BUFFER_CHECKER",
                    $sformatf("B lane %0d not clean at sim end, lane refCnt=%0d qppu owner counts={%0d,%0d,%0d,%0d} root pc=%0d",
                              lane, lane_ref_cnt[lane], lane_qppu_owner_count[lane][0],
                              lane_qppu_owner_count[lane][1], lane_qppu_owner_count[lane][2],
                              lane_qppu_owner_count[lane][3], lane_pc[lane]))
            end
            if (lane_keep[lane]) begin
                `uvm_info("B_BUFFER_CHECKER",
                    $sformatf("B lane %0d retained for reuse (root pc %0d, last reuse pc %0d)",
                              lane, lane_pc[lane], lane_last_reuse_pc[lane]), UVM_LOW)
            end
        end
    endfunction

endclass
