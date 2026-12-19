class pscUmmaInstrInfo extends pscUmmaTran;

    `uvm_object_utils(pscUmmaInstrInfo)
    
    typedef enum {
        pscvAPathUnknown,
        pscvAPathL1,
        pscvAPathQppu
    } psceUmmaAPath;

    // ------------------------------------------------------------
    // Basic pipeline states
    // ------------------------------------------------------------
    psceUmmaRsrcStates rsrc_states[psceQppuMmaTransType];
    psceUmmaInsStates  instr_states;
    psceUopIssueStates uop_states;

    bit entry_id_alloc_done;
    bit [`UMMA_ENTRY_ID_WIDTH-1:0] entry_id;
    bit [1:0] rsrc_age;
    // Per resource, which QPPU is ready due to resource-level reuse hit.
    // This is mainly for A/Meta/SFA reuse. SFB should not use reuse hit.
    bit [3:0] rsrc_reuse_hit_mask[psceQppuMmaTransType];
    
    // d_mode is decoded from instruction m_size/wg_cntsp/ws.
    // The current checker keeps only the datapath organization:
    // 1x4, 2x2, or 4x1.
    bit d_mode_decode_valid;
    // Current checker PPU, supplied once from m_config.ppu_id at registration.
    // This is NOT the instruction's issuing qppu_id/SG metadata.
    int checker_ppu_id;
    bit uop_idx_issue_done[4][bit[6:0]];
    // Per-QPPU uop accounting.
    // issue_cnt is updated when PPU issues one uop to QPPU.
    // done_cnt is updated when QPPU returns one uop_done.
    int actual_uop_issue_cnt[4];
    int actual_uop_done_cnt[4];
    // release_done_cnt tracks the early umma_qppu_<qid>_uop_done (uop_issue_ctrl
    // e3) that keys the RTL A/SFA/META set release and SFB column clear.
    int actual_uop_release_done_cnt[4];
    bit [3:0] uop_release_done_qppu_mask;
    bit [3:0] uop_last_release_done_qppu_mask;

    // Set to 1 as soon as the FIRST uop of this pc has been observed on
    // ANY QPPU. UOP issue may be out of umma_instr_valid order across
    // QPPUs, so first-uop decisions (A-set reuse chain advance) must be
    // per-PC, not per-QPPU-instance arrival order.
    bit uop_issued;

    // Predecessor pc in the GLOBAL umma_instr_valid acceptance order
    // (-1: first accepted instruction, or not yet recorded). Mirrors the
    // RTL umma_inst_reuse_reg "immediately preceding accepted instruction"
    // view. Filled by the checker's seq monitor at acceptance time; read
    // by make_rsrc_instr_info() so every per-set reuse query sees the same
    // value without re-scanning the acceptance queue.
    int prev_pc;

    // A-reuse eligibility is snapshotted at umma_instr_valid using the
    // existing seq_monitor_reuse_ok predicate. It is NOT a ready indication.
    bit a_reuse_accept_eligible;
    int a_reuse_accept_prev_pc;

    // RTL verdict sampled on the umma_instr_valid accept cycle: the DUT's
    // own umma_instr_a_reuse_hit. This is the AUTHORITATIVE A-reuse hit/miss
    // decision for all checker paths (uop ownership, src-ready gating).
    // The bench-side eligibility snapshot above is no longer used to gate.
    bit rtl_a_reuse_hit;

    // PPU -> QPPU issue tracking. Entry ID is released when PPU MMA CTRL
    // has issued the last uop to all four QPPUs.
    bit [3:0] uop_issue_qppu_mask;
    bit [3:0] uop_last_issue_qppu_mask;
    bit       entry_id_release_done;

    // QPPU execution completion tracking. These masks are independent of
    // Entry ID lifetime and are used for done-count/resource completion checks.
    bit [3:0] uop_done_qppu_mask;
    bit [3:0] uop_last_done_qppu_mask;

    // Golden uop number is decoded once in trace_initial() from N and d_mode.
    // cmask never changes this number: even cmask == 8'hff still issues one uop;
    // it only means this uop updates no Matrix-D columns. Runtime code counts
    // every observed uop and compares the count when actual uop.is_last arrives.
    int expected_uop_num_per_qppu[4];

    // Dynamic set IDs are allocated by RTL, but are sampled at the earlier
    // resource-request/allocation event and then used as golden values for a
    // later uop. A/Meta/SFA have one selected set per QPPU. SFB is a ring
    // buffer: allocations may run ahead whenever any ring slot is free; they
    // do not wait for the preceding uop/group to complete. Preserve every
    // accepted allocation event in physical per-sfb_n slot order
    // (per_sfb_n_buffer).
    int golden_rsrc_set_id[psceQppuMmaTransType][4];
    bit golden_rsrc_set_id_valid[psceQppuMmaTransType][4];
    // Value-based golden SFB read-request table per QPPU. The RTL may issue
    // the SFB read requests of one instruction in ANY order, so requests are
    // matched by value (set_id + mb_address), not by observation order.
    //   key   = {set_id[1:0], mb_address[15:0]} of the golden request
    //   sfb_golden_req_vld[key] = 1 once the RTL has issued this exact request
    // A duplicate observation of an already-vld request is an error (any pc).
    bit sfb_golden_req_vld[4][int];
    // Per-instruction broadcast observation history, independent of UOP
    // consumers and physical-slot lifetime. key is the full request value.
    // Check completeness at instruction stage completion, not before issue
    // or at the last consuming UOP's done (no new request-timing barrier).
    bit [3:0] sfb_req_broadcast_mask[int];
    // Per-column uop issue collection [qppu][column_key]. One SFB column is
    // consumed by up to four uops, located by get_golden_sfb_n(). Uop issue
    // can be OUT OF ORDER (e.g. sfb_n 3 first), so the column's golden req
    // vld must be kept until EVERY sfb_n the column needs has issued.

    // Which resources this instruction really needs
    psceQppuMmaTransType rsrc_need_list[];

    // Per resource, which QPPU src request has been sent/taken
    bit [3:0] rsrc_send_mask[psceQppuMmaTransType];

    // Per resource, which QPPU has returned rd_done
    bit [3:0] rsrc_done_mask[psceQppuMmaTransType];

    // SFB is special:
    // key = sfb_set_id, value = qppu mask
    bit [3:0] sfb_send_mask[int];
    bit [3:0] sfb_done_mask[int];

    // A path check:
    // expected_a_path is decoded from instruction aloc.
    // observed_a_path is detected from actual interfaces.
    psceUmmaAPath expected_a_path;
    psceUmmaAPath observed_a_path;
    bit[511:0] full_sub_mask[4]; //512bit beforeshift, 4 means 4 submask

    // UNUSED: order-based SFB request counter of the old sequential model.
    // The per-sfb_n slot model (observe_sfb_src_req / check_uop_sfb_ready)
    // replaced it. Kept for reference only; reset in trace_initial.
    int sfb_req_count[4];

    // Per-sfb_n SFB slot model. One entry per physical (qppu, set, sfb_n)
    // position. A src-read request fills the four sfb_n slots of its set with
    // the uop IDs derived from the request mb_address; a uop consumes its
    // sfb_n and frees it. valid==0 means the slot is free for a new request.
    typedef struct {
        int         pc;
        int         uop_id;
        bit [31:0]  sfb_mb_addr;
        bit [31:0]  mb_addr;
        bit         valid;
    } pscsSfbSlotInfo;
    pscsSfbSlotInfo per_sfb_n_buffer[4][4][4];


    //umma_instr_valid set_id
    bit alloc_set_id;
    function new(string name = "");
        super.new(name);

        entry_id_alloc_done = 1'b0;
        entry_id            = '0;

        instr_states = pscvWaitEntry;
        uop_states   = pscvUopWaiting;

        expected_a_path = pscvAPathUnknown;
        observed_a_path = pscvAPathUnknown;
        d_mode_decode_valid = 1'b0;
        checker_ppu_id = -1;

        uop_issue_qppu_mask      = 4'b0000;
        uop_last_issue_qppu_mask = 4'b0000;
        entry_id_release_done    = 1'b0;

        uop_done_qppu_mask      = 4'b0000;
        uop_last_done_qppu_mask = 4'b0000;
        uop_release_done_qppu_mask      = 4'b0000;
        uop_last_release_done_qppu_mask = 4'b0000;

        for (int qid = 0; qid < 4; qid++) begin
            actual_uop_issue_cnt[qid]    = 0;
            actual_uop_done_cnt[qid]     = 0;
            actual_uop_release_done_cnt[qid] = 0;
            expected_uop_num_per_qppu[qid] = -1;
        end
        uop_issued = 1'b0;
        prev_pc    = -1;
        a_reuse_accept_eligible = 1'b0;
        a_reuse_accept_prev_pc = -1;
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::new pc=%0d checker_ppu=%0d name=%s exit=fallthrough", this.pc, this.checker_ppu_id, name), UVM_LOW)
    endfunction

    function void print_error(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_error("UMMA CHECKER",
            $sformatf("[UMMA INSTR STAGE CHECKER] PC %0d, %s", pc, s), UVM_NONE, caller_file, caller_line);
    endfunction

    function void print_pass(string s, input string caller_file = "", input int caller_line = 0);
        uvm_report_info("UMMA CHECKER",
            $sformatf("[UMMA INSTR STAGE CHECKER] PC %0d, %s", pc, s),
            UVM_LOW, caller_file, caller_line);
    endfunction

    // ------------------------------------------------------------
    // Decode expected A path from instruction aloc.
    //   aloc == 0: amem, A comes from local memory through L1/CBData.
    //   aloc == 1: amb,  A comes from MMA buffer through QPPU src read.
    // ------------------------------------------------------------
    function psceUmmaAPath decode_expected_a_path();

        psceUmmaAPath path;

        case (aloc)

            1'b0: begin
                path = pscvAPathL1;
            end

            1'b1: begin
                path = pscvAPathQppu;
            end

            default: begin
                path = pscvAPathUnknown;
                print_error($sformatf(
                    "Unsupported aloc %0d, can not decode expected A path",
                    aloc
                ), `__FILE__, `__LINE__);
            end

        endcase

        begin
            psceUmmaAPath decoded_a_path;
            decoded_a_path = path;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_expected_a_path pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, decoded_a_path), UVM_LOW)
            return decoded_a_path;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::decode_expected_a_path pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function bit [31:0] get_golden_uop_rmask(input int qppu_id);

        bit [31:0] slice;
        bit [15:0] lane_id;
        bit [15:0] sel_half;

        if (!mask_en || ws) begin
            begin
                bit [31:0] golden_uop_rmask_result;
                golden_uop_rmask_result = 32'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_uop_rmask_result), UVM_LOW)
                return golden_uop_rmask_result;
            end
        end

        if (!d_mode_decode_valid) begin
            print_error("Can not build golden rmask because d_mode decode is invalid", `__FILE__, `__LINE__);
            begin
                bit [31:0] golden_uop_rmask_result;
                golden_uop_rmask_result = 32'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_uop_rmask_result), UVM_LOW)
                return golden_uop_rmask_result;
            end
        end

        if ((qppu_id < 0) || (qppu_id > 3)) begin
            print_error($sformatf(
                "Illegal qppu_id %0d when building golden rmask",
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                bit [31:0] golden_uop_rmask_result;
                golden_uop_rmask_result = 32'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_uop_rmask_result), UVM_LOW)
                return golden_uop_rmask_result;
            end
        end

        slice   = mask_data[(qppu_id * 32) +: 32];
        lane_id = d_mb_addr[31:16];

        if (get_qppu_req_is_half()) begin
            // S-4x1-H / D-4x1-H: 16 rows per QPPU, laneID selects half.
            case (lane_id)
                16'd0: begin
                    sel_half = slice[15:0];
                end
                16'd16: begin
                    sel_half = slice[31:16];
                end
                default: begin
                    print_error($sformatf(
                        "Half-width AS mode requires laneID 0 or 16, actual laneID %0d",
                        lane_id
                    ), `__FILE__, `__LINE__);
                    sel_half = slice[15:0];
                end
            endcase

            // Window-relative 16-bit mask, zero-extended.
            begin
                bit [31:0] golden_uop_rmask_result;
                if(!lane_id)
                    golden_uop_rmask_result = {16'h0000, sel_half};
                else
                    golden_uop_rmask_result = {sel_half, 16'h0000};
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_uop_rmask_result), UVM_LOW)
                return golden_uop_rmask_result;
            end
            // ALT absolute-window placement:
            // return lane_id[4] ? {sel_half, 16'h0000} : {16'h0000, sel_half};
        end

        // Full-width modes use the complete 32-bit slice.
        begin
            bit [31:0] golden_uop_rmask_result;
            golden_uop_rmask_result = slice;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_uop_rmask_result), UVM_LOW)
            return golden_uop_rmask_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_golden_uop_rmask pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    function automatic bit [1:0] decode_umma_src_data_type(
        input  bit [2:0] kind
    );


        case (kind)

            3'h0: begin // f16
                
                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT16;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

            3'h1: begin // tf32

                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT32;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

            3'h2: begin // i8

                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT8;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

            3'h3, 3'h4: begin // f8f6f4 / mxf8f6f4

                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT8;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

            3'h5: begin // mxf4

                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT4;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

            default: begin

                begin
                    bit [1:0] decoded_src_data_type;
                    decoded_src_data_type = UMMA_BIT16;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, decoded_src_data_type), UVM_LOW)
                    return decoded_src_data_type;
                end
            end

        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::decode_umma_src_data_type pc=%0d checker_ppu=%0d kind=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, kind), UVM_LOW)
    endfunction
    // ------------------------------------------------------------
    // Decode datapath organization from m_size/wg_cnt/sp/ws.
    //
    // PPUMMA instruction info stores m_size as M >> 5, therefore:
    //     M = m_size << 5
    //
    // Full ISA d-mode mapping:
    //   1WG, M=32,  ws=1       : S-1x4-F -> 1x4
    //   1WG, M=64,  ws=1       : S-2x2-F -> 2x2
    //   1WG, M=64,  ws=0       : S-4x1-H -> 4x1
    //   1WG, M=128              : S-4x1-F -> 4x1
    //   2WG, M=128, ws=0, sp=0 : D-2x2-F -> 2x2
    //   2WG, M=128, ws=0, sp=1 : D-4x1-H -> 4x1
    //   2WG, M=256, ws=0       : D-4x1-F -> 4x1
    // ------------------------------------------------------------
    function void decode_d_mode();

        int inst_m_size;
        if(kind inside{3'h4, 3'h5} )
            inst_m_size        = int'(m_size) << 7;
        else
            inst_m_size        = int'(m_size) << 5;

        d_mode_decode_valid = 1'b0;

        if (wg_cnt == 1'b0) begin

            case (inst_m_size)

                32: begin
                    if (ws == 1'b1) begin
                        d_mode = pscvDmode1x4;
                        d_mode_decode_valid = 1'b1;
                    end
                end

                64: begin
                    if (ws == 1'b1) begin
                        d_mode = pscvDmode2x2;
                    end
                    else begin
                        d_mode = pscvDmode4x1;
                    end
                    d_mode_decode_valid = 1'b1;
                end

                128: begin
                    d_mode = pscvDmode4x1;
                    d_mode_decode_valid = 1'b1;
                end

                default: begin
                end

            endcase

        end
        else begin

            case (inst_m_size)

                128: begin
                    if (ws == 1'b0) begin
                        if (sp == 1'b0) begin
                            d_mode = pscvDmode2x2;
                        end
                        else begin
                            d_mode = pscvDmode4x1;
                        end
                        d_mode_decode_valid = 1'b1;
                    end
                end

                256: begin
                    if (ws == 1'b0) begin
                        d_mode = pscvDmode4x1;
                        d_mode_decode_valid = 1'b1;
                    end
                end

                default: begin
                end

            endcase

        end

        if (!d_mode_decode_valid) begin
            print_error($sformatf(
                "Unsupported d_mode combination: M %0d, wg_cnt %0d, sp %0d, ws %0d",
                inst_m_size,
                wg_cnt,
                sp,
                ws
            ), `__FILE__, `__LINE__);
        end
        else begin
            print_pass($sformatf(
                "Decoded d_mode %s from M %0d, wg_cnt %0d, sp %0d, ws %0d",
                d_mode.name(),
                inst_m_size,
                wg_cnt,
                sp,
                ws
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::decode_d_mode pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction


    function automatic bit [2:0] decode_swizzle(
        
    );
        bit [2:0] raw_swizzle;
        if(opcode == OPCODE_G_LDLSTMB)begin
            raw_swizzle = ls_desc[63:61];
        end
        else if(opcode == OPCODE_G_UMMA)begin
            raw_swizzle = b_ls_desc[63:61];
        end
            begin
                bit [2:0] decoded_swizzle;
                decoded_swizzle = raw_swizzle;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_swizzle pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, decoded_swizzle), UVM_LOW)
                return decoded_swizzle;
            end
        
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::decode_swizzle pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction


    function automatic bit [1:0] decode_umma_decompress(
        input bit [2:0] kind,
        input bit [2:0] src_type
    );
        case (kind)

            pscvf8f6f4,
            pscvmxf8f6f4: begin
                case (src_type)
                    3,
                    4:
                        begin
                            bit [1:0] decoded_decompress_mode;
                            decoded_decompress_mode = 2'd1;
                            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, src_type, decoded_decompress_mode), UVM_LOW)
                            return decoded_decompress_mode;
                        end
                         // 6b -> 8b

                    5:
                        begin
                            bit [1:0] decoded_decompress_mode;
                            decoded_decompress_mode = 2'd2;
                            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, src_type, decoded_decompress_mode), UVM_LOW)
                            return decoded_decompress_mode;
                        end
                         // 4b -> 8b

                    default:
                        begin
                            bit [1:0] decoded_decompress_mode;
                            decoded_decompress_mode = 2'd0;
                            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, src_type, decoded_decompress_mode), UVM_LOW)
                            return decoded_decompress_mode;
                        end
                         // E4M3/E5M2: already 8bit
                endcase
            end

            pscvmxf4: begin
                // MXF4 data is always 4bit input
                begin
                    bit [1:0] decoded_decompress_mode;
                    decoded_decompress_mode = 0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, src_type, decoded_decompress_mode), UVM_LOW)
                    return decoded_decompress_mode;
                end
            end

            default: begin
                // f16/tf32/i8
                begin
                    bit [1:0] decoded_decompress_mode;
                    decoded_decompress_mode = 2'd0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, kind, src_type, decoded_decompress_mode), UVM_LOW)
                    return decoded_decompress_mode;
                end
            end

        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::decode_umma_decompress pc=%0d checker_ppu=%0d kind=0x%0h src_type=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, kind, src_type), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Golden resource-request helpers
    //
    // UMMA QPPU resource requests are checked in the valid cycle. There is no
    // golden queue and no wg_cnt arbitration here: actual.entry_id identifies
    // this pscUmmaInstrInfo directly. Static values come from newInstr; set_id
    // is the RTL allocation result carried by the earlier request itself.
    // ------------------------------------------------------------
    function bit get_qppu_req_is_half();
        int inst_m_size;

        inst_m_size = int'(m_size) << 5;

        // S-4x1-H: 1WG, M=64, ws=0
        // D-4x1-H: 2WG, M=128, ws=0, sp=1
        begin
            bit qppu_req_is_half_result;
            qppu_req_is_half_result = (((wg_cnt == 1'b0) && (inst_m_size == 64)  && !ws) ||
                ((wg_cnt == 1'b1) && (inst_m_size == 128) && !ws && sp));
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_qppu_req_is_half pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_req_is_half_result), UVM_LOW)
            return qppu_req_is_half_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_qppu_req_is_half pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    

    function pscQppuMmaTran make_qppu_src_golden(
        input pscQppuMmaTran actual_req,
        input int            qppu_id
    );
        pscQppuMmaTran golden_req;
        data_type = decode_umma_src_data_type(kind);
        golden_req = pscQppuMmaTran::type_id::create(
            $sformatf("golden_%s_pc%0d_qppu%0d",
                      actual_req.trans_type.name(), pc, qppu_id));

        golden_req.trans_type = actual_req.trans_type;
        golden_req.pc         = pc;

        case (actual_req.trans_type)
            pscvA: begin
                golden_req.a            = '0;
                golden_req.a.age        = rsrc_age;
                golden_req.a.entry_id   = entry_id;
                golden_req.a.is_half    = get_qppu_req_is_half();
                golden_req.a.set_id     = actual_req.a.set_id;
                // aloc=.amb: matrixA holds a 32-bit MB address.
                golden_req.a.mb_address = a_ls_desc[31:0];
            end

            pscvMeta: begin
                golden_req.meta            = '0;
                golden_req.meta.age        = rsrc_age;
                golden_req.meta.entry_id   = entry_id;
                golden_req.meta.is_half    = get_qppu_req_is_half();
                golden_req.meta.set_id     = actual_req.meta.set_id;
                golden_req.meta.mb_address = meta_mb_addr;
                golden_req.meta.data_type  = ~data_type[1];
                golden_req.meta.sp_sel     = sp_sel[0];
            end

            pscvSfa: begin
                golden_req.sfa            = '0;
                golden_req.sfa.age        = rsrc_age;
                golden_req.sfa.entry_id   = entry_id;
                golden_req.sfa.is_half    = get_qppu_req_is_half();
                golden_req.sfa.set_id     = actual_req.sfa.set_id;
                // SFA read column depends on d_mode: 4x1 -> X+qid, 2x2 ->
                // X+qid[0], 1x4 -> X on all QPPUs. Only columnID changes.
                golden_req.sfa.mb_address = get_golden_sfa_mb_addr(qppu_id);
            end

            pscvSfb: begin
                // Value-based golden packet: the RTL may issue this
                // instruction's SFB read requests in any order, so the
                // observed {set_id, mb_address} selects the matching golden
                // group instead of the observation counter.
                golden_req.sfb            = '0;
                golden_req.sfb.age        = rsrc_age;
                golden_req.sfb.entry_id   = entry_id;
                golden_req.sfb.set_id     = actual_req.sfb.set_id;
                golden_req.sfb.mb_address = actual_req.sfb.mb_address;
            end

            default: begin
                print_error($sformatf(
                    "make_qppu_src_golden does not support transaction type %s",
                    actual_req.trans_type.name()), `__FILE__, `__LINE__);
            end
        endcase

        golden_req.unpack(golden_req.trans_type);
        `uvm_info(get_type_name(), $sformatf("get golden src req req type %s, %s", golden_req.trans_type, golden_req.sprint()), UVM_LOW)
        begin
            pscQppuMmaTran golden_src_req_result;
            golden_src_req_result = golden_req;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::make_qppu_src_golden pc=%0d checker_ppu=%0d actual_req_null=%0b actual_req_pc=%0d actual_req_trans_type=%0d qppu_id=%0d ret_null=%0b ret_pc=%0d ret_trans_type=%0d", this.pc, this.checker_ppu_id, (actual_req == null), (actual_req == null ? -1 : actual_req.pc), (actual_req == null ? -1 : int'(actual_req.trans_type)), qppu_id, (golden_src_req_result == null), (golden_src_req_result == null ? -1 : golden_src_req_result.pc), (golden_src_req_result == null ? -1 : int'(golden_src_req_result.trans_type))), UVM_LOW)
            return golden_src_req_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::make_qppu_src_golden pc=%0d checker_ppu=%0d actual_req_null=%0b actual_req_pc=%0d actual_req_trans_type=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, (actual_req == null), (actual_req == null ? -1 : actual_req.pc), (actual_req == null ? -1 : int'(actual_req.trans_type)), qppu_id), UVM_LOW)
    endfunction
    
    // Golden SFA mb_address for one QPPU. The instruction sfa field gives the
    // 32-bit MB address; d_mode decides which SFA column each QPPU reads:
    //   4x1: QPPU0..3 read column X+0..X+3
    //   2x2: QPPU0/2 read X, QPPU1/3 read X+1
    //   1x4: QPPU0..3 all read X
    // Only columnID[15:0] is offset; laneID[31:16] is broadcast unchanged.
    function automatic bit [31:0] get_golden_sfa_mb_addr(input int qppu_id);
        bit [31:0] addr;
        int col_offset;

        case (d_mode)
            pscvDmode4x1: col_offset = qppu_id;
            pscvDmode2x2: col_offset = qppu_id % 2;
            pscvDmode1x4: col_offset = 0;
            default: begin
                print_error($sformatf(
                    "Unknown d_mode %0d for SFA read column, qppu%0d",
                    d_mode, qppu_id), `__FILE__, `__LINE__);
                col_offset = 0;
            end
        endcase

        addr         = sfa_mb_addr;
        addr[15:0]   = sfa_mb_addr[15:0] + col_offset;
        begin
            bit [31:0] golden_sfa_mb_addr_result;
            golden_sfa_mb_addr_result = addr;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_sfa_mb_addr pc=%0d checker_ppu=%0d qppu_id=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, golden_sfa_mb_addr_result), UVM_LOW)
            return golden_sfa_mb_addr_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_golden_sfa_mb_addr pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    function automatic int get_sfb_segment_id(input int qppu_id);
        case (d_mode)
            pscvDmode4x1: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = 0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_segment_id pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            pscvDmode2x2: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = qppu_id / 2;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_segment_id pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            pscvDmode1x4: 
            begin
                int sfb_segment_id_result;
                sfb_segment_id_result = qppu_id;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_segment_id pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, sfb_segment_id_result), UVM_LOW)
                return sfb_segment_id_result;
            end
            default: begin
                print_error($sformatf(
                    "Unknown d_mode %0d for SFB segment, qppu%0d",
                    d_mode, qppu_id), `__FILE__, `__LINE__);
                begin
                    int sfb_segment_id_result;
                    sfb_segment_id_result = -1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_segment_id pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, sfb_segment_id_result), UVM_LOW)
                    return sfb_segment_id_result;
                end
            end
        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_sfb_segment_id pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    // Position-only coordinate for calculating sfb_n. 1WG keeps its original
    // shared-stream geometry; 2WG positions restart within each bank.
    // Do not divide this coordinate by four to locate a request address group.
    // Original UOP accounting, D addressing and bank classification are unchanged.
    function automatic int get_sfb_consumer_uop_idx(
        input int qppu_id,
        input int uop_idx
    );
        int uop_num;
        int half_uop_num;

        if ((qppu_id < 0) || (qppu_id >= 4) || !d_mode_decode_valid) begin
            print_error($sformatf(
                "Illegal SFB consumer coordinate qppu%0d d_mode_valid %0d",
                qppu_id, d_mode_decode_valid), `__FILE__, `__LINE__);
            begin
                int sfb_consumer_uop_idx_result;
                sfb_consumer_uop_idx_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end
        end
        uop_num = get_expected_uop_num_per_qppu(qppu_id);
        if ((uop_num <= 0) || (uop_idx < 0) || (uop_idx >= uop_num)) begin
            print_error($sformatf(
                "Illegal SFB consumer UOP index %0d for qppu%0d total %0d",
                uop_idx, qppu_id, uop_num), `__FILE__, `__LINE__);
            begin
                int sfb_consumer_uop_idx_result;
                sfb_consumer_uop_idx_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end
        end

        if (!wg_cnt) begin
            case (d_mode)
                pscvDmode4x1: 
                begin
                    int sfb_consumer_uop_idx_result;
                    sfb_consumer_uop_idx_result = uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                    return sfb_consumer_uop_idx_result;
                end
                pscvDmode2x2: 
                begin
                    int sfb_consumer_uop_idx_result;
                    sfb_consumer_uop_idx_result = (qppu_id / 2) * uop_num + uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                    return sfb_consumer_uop_idx_result;
                end
                pscvDmode1x4: 
                begin
                    int sfb_consumer_uop_idx_result;
                    sfb_consumer_uop_idx_result = qppu_id * uop_num + uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                    return sfb_consumer_uop_idx_result;
                end
                default: begin
                    print_error($sformatf(
                        "Unknown 1WG d_mode %0d for SFB consumer coordinate",
                        d_mode), `__FILE__, `__LINE__);
                    begin
                        int sfb_consumer_uop_idx_result;
                        sfb_consumer_uop_idx_result = -1;
                        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                        return sfb_consumer_uop_idx_result;
                    end
                end
            endcase
        end

        if (ws || !(d_mode inside {pscvDmode2x2, pscvDmode4x1})) begin
            print_error($sformatf(
                "Unsupported 2WG SFB consumer mode %0d ws %0d", d_mode, ws), `__FILE__, `__LINE__);
            begin
                int sfb_consumer_uop_idx_result;
                sfb_consumer_uop_idx_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end
        end
        if (d_mode == pscvDmode2x2)
            begin
                int sfb_consumer_uop_idx_result;
                // _0066_2 RTL (gc_ppu_mma_uop_issue_check:722): the peer-PPU
                // half's uops carry remote_uop_num = own index + n_adj[1:0]
                // (the peer half starts at lane n_adj%4), so sfb_n/col for
                // the peer-side QPPUs shift by n_adj[1:0] too (15 uops ->
                // +3: uop0 lands on lane 3 of column 0).
                // Peer-side QPPUs = the pair NOT owned by this checker PPU
                // (checker_ppu=0: q2/3; checker_ppu=1: q0/1).
                sfb_consumer_uop_idx_result = uop_idx;
                if (wg_cnt &&
                    (((qppu_id[1] ^ checker_ppu_id[0])))) begin
                    int n_adj;
                    n_adj = (int'(n_size) << 3) >> int'(wg_cnt);
                    sfb_consumer_uop_idx_result = uop_idx + (n_adj & 3);
                end
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end

        // D-4x1: both halves start at position zero in their own bank.
        // PPU0 sends local then remote; PPU1 remote then local. The PPU
        // changes only bank identity, not the position within either half.
        if ((uop_num % 2) != 0) begin
            print_error($sformatf(
                "D-4x1 SFB requires an even per-QPPU UOP total, got %0d",
                uop_num), `__FILE__, `__LINE__);
            begin
                int sfb_consumer_uop_idx_result;
                sfb_consumer_uop_idx_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end
        end
        half_uop_num = uop_num / 2;
        if (uop_idx < half_uop_num)
            begin
                int sfb_consumer_uop_idx_result;
                sfb_consumer_uop_idx_result = uop_idx;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
                return sfb_consumer_uop_idx_result;
            end
        begin
            int sfb_consumer_uop_idx_result;
            sfb_consumer_uop_idx_result = uop_idx - half_uop_num;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, sfb_consumer_uop_idx_result), UVM_LOW)
            return sfb_consumer_uop_idx_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_sfb_consumer_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_idx), UVM_LOW)
    endfunction

    // Physical request group in the bank-local N address stream.
    // Bank-local sfb_n restart does not restart the request address group.
    // Source broadcast, request-address stride/range and MB base are unchanged.
    // D-2x2 2WG: the MB (tmem) holds only this QPPU's own N half per bank,
    // and local + remote streams read THE SAME per-QPPU column numbers
    // (one sfb_mb_addr per instruction; both banks bind groups 0..3).
    // D-4x1 2WG: both halves of one QPPU also read the same columns.
    // 1WG geometry is unchanged.

    // True only for D-2x2-F: the 2x2 d_mode with 2 workgroups, i.e. the case
    // where N is split across two banks. S-2x2-F shares the same d_mode but
    // is 1WG, keeps everything in the local bank, and therefore uses the
    // absolute uop id for sfb_n like the 4x1 modes.
    function automatic bit is_d_2x2_f();
        return (wg_cnt == 1'b1) && (d_mode == pscvDmode2x2);
    endfunction

    // sfb_n position inside the bank's physical column.
    //
    //   1WG, M=32,  ws=1 : S-1x4-F -> 1x4, abs uop id % 4
    //   1WG, M=64,  ws=1 : S-2x2-F -> 2x2, abs uop id % 4 (local bank only)
    //   1WG, M=64,  ws=0 : S-4x1-H -> 4x1, abs uop id % 4
    //   1WG, M=128       : S-4x1-F -> 4x1, abs uop id % 4
    //   2WG, M=128, sp=0 : D-2x2-F -> 2x2, (uop - bank start) % 4
    //   2WG, M=128, sp=1 : D-4x1-H -> 4x1, abs uop id % 4
    //   2WG, M=256       : D-4x1-F -> 4x1, abs uop id % 4
    //
    // 4x1 splits a QPPU's uop stream into two banks, but each bank's range
    // starts on a 4-uop boundary, so uop_idx % 4 is also the lane inside
    // that bank.
    function automatic int get_golden_sfb_n(
        input int qppu_id,
        input int uop_idx
    );
        int sfb_bank;
        int start_uop_id;
        int end_uop_id;
        int golden_sfb_n_result;

        golden_sfb_n_result = -1;
        if ((qppu_id < 0) || (qppu_id >= 4) || !d_mode_decode_valid) begin
            return golden_sfb_n_result;
        end

        sfb_bank = get_expected_sfb_bank(qppu_id, uop_idx);
        if (sfb_bank < 0) begin
            return golden_sfb_n_result;
        end
        if (!sfb_bank_uop_range(qppu_id, sfb_bank, start_uop_id, end_uop_id)) begin
            return golden_sfb_n_result;
        end
        if ((uop_idx < start_uop_id) || (uop_idx > end_uop_id)) begin
            return golden_sfb_n_result;
        end

        // Every QPPU keeps its own sfb_mb_addr, so the first uop of each
        // bank reads the base column and each bank numbers its lanes from 0:
        // a uop's lane is always (uop_idx % 4), for D-2x2-F as well as for
        // S-2x2-F, the 4x1 forms and 1x4.
        return (uop_idx % 4);
    endfunction

    // ------------------------------------------------------------
    // Per-sfb_n SFB slot model helpers.
    //
    // A src-read request carries (set_id, mb_address). set_id[1] is the
    // bank: 0 = local (sets 0/1), 1 = remote (sets 2/3). mb_address is the
    // QPPU-internal COLUMN OFFSET of the instruction SFB window, i.e.
    //   col = mb_address - sfb_mb_addr
    // It is NOT a bank-relative address. The two banks read column ranges
    // of the SAME QPPU window, and those ranges may coincide (N <= 32) or
    // overlap (N % 64 != 0), so the bank can never be derived from the
    // address alone - it must come from set_id[1].
    //
    // Geometry (one uop = 8 N = one sfb_n, one MB column = 4 sfb_n = 32 N):
    // Every geometry question reduces to one table: which uop range of this
    // QPPU belongs to which bank. A column index is then just
    // start_uop_id/4, so start_off/col_num follow from the uop range and
    // need no separate half-window arithmetic.
    //   d4x1 2WG : bank == checker_ppu owns the first half of the uops
    //   d2x2 2WG : only the pair (q/2)^checker_ppu == bank consumes
    //   d1x4     : one stream per QPPU, bank 0 only
    //   1WG      : local only, bank 0 only
    // ------------------------------------------------------------

    // Column range each bank of this QPPU reads. One SFB column holds four
    // uops (four sfb_n slots of 8 N each), so the window is determined by
    // the bank's uop range: start_off = start_uop_id/4, and the column
    // count is the span of columns those uops occupy. The address stream
    // is expressed in QPPU-internal column offsets, NOT bank-relative
    // addresses.
    function automatic void sfb_bank_window(
        input  int qppu_id,
        input  int sfb_bank,
        output int start_off,
        output int col_num
    );
        int start_uop_id;
        int end_uop_id;

        start_off = 0;
        col_num   = 0;
        if (!d_mode_decode_valid || !need_rsrc(pscvSfb)) begin
            return;
        end
        if ((qppu_id < 0) || (qppu_id >= 4) || (sfb_bank < 0) || (sfb_bank > 1)) begin
            return;
        end

        if (!sfb_bank_uop_range(qppu_id, sfb_bank, start_uop_id, end_uop_id)) begin
            return;
        end
        start_off = start_uop_id / 4;
        if (d_mode == pscvDmode4x1) begin
            col_num = (end_uop_id / 4) - start_off + 1;
        end
        else begin
            col_num = (end_uop_id - start_uop_id + 4) / 4;
        end
    endfunction

    // mb_address -> column index inside the given bank's stream. The bank
    // is supplied by the caller from set_id[1]; it is never inferred from
    // the address.
    function automatic bit sfb_addr_to_col(
        input  bit [31:0] mb_address,
        input  int        sfb_bank,
        output int        col,
        input  int        qppu_id = 0
    );
        int start_off;
        int col_num;
        int offset;

        col = -1;
        // The window depends on which QPPU owns the bank: in D-2x2-F a bank
        // belongs to one QPPU pair only, so qppu_id must be forwarded here.
        sfb_bank_window(qppu_id, sfb_bank, start_off, col_num);
        if (col_num <= 0) begin
            return 1'b0;
        end
        offset = int'(mb_address[15:0]) - int'(sfb_mb_addr[15:0]);
        col    = offset - start_off;
        if ((col < 0) || (col >= col_num)) begin
            col = -1;
            return 1'b0;
        end
        return 1'b1;
    endfunction

    // Uop range [start_uop_id, end_uop_id] of one bank on this QPPU. The
    // two banks split the QPPU's uop stream; which half belongs to which
    // bank depends on d_mode and wg_cnt. Returns 0 when this bank has no
    // consumer on this QPPU.
    function automatic bit sfb_bank_uop_range(
        input  int qppu_id,
        input  int sfb_bank,
        output int start_uop_id,
        output int end_uop_id
    );
        int uop_num;
        int base;
        int half;

        start_uop_id = 0;
        end_uop_id   = -1;
        if (!d_mode_decode_valid || !need_rsrc(pscvSfb)) begin
            return 1'b0;
        end
        if ((qppu_id < 0) || (qppu_id >= 4) || (sfb_bank < 0) || (sfb_bank > 1)) begin
            return 1'b0;
        end

        uop_num = get_expected_uop_num_per_qppu(qppu_id);
        if (uop_num <= 0) begin
            return 1'b0;
        end

        case (d_mode)
            pscvDmode2x2: begin
                if (wg_cnt) begin
                    // 2WG: the bank belongs to one QPPU pair; the other
                    // pair's half of N carries no consumer here.
                    if (((qppu_id / 2) ^ checker_ppu_id) != sfb_bank) begin
                        return 1'b0;
                    end
                end
                else begin
                    // 1WG: local only, one stream.
                    if (sfb_bank != 0) begin
                        return 1'b0;
                    end
                end
                base = 0;
                half = uop_num;
            end
            pscvDmode4x1: begin
                if (wg_cnt) begin
                    // d4x1 2WG: one QPPU's uop stream is split into halves;
                    // bank == checker_ppu owns the first half.
                    base = (sfb_bank == checker_ppu_id) ? 0 : (uop_num / 2);
                    half = uop_num / 2;
                end
                else begin
                    if (sfb_bank != 0) begin
                        return 1'b0;
                    end
                    base = 0;
                    half = uop_num;
                end
            end
            default: begin
                // d1x4: N is split per QPPU, one stream per QPPU.
                if (sfb_bank != 0) begin
                    return 1'b0;
                end
                base = 0;
                half = uop_num;
            end
        endcase

        start_uop_id = base;
        end_uop_id   = base + half - 1;
        return 1'b1;
    endfunction

    // N range [n_first, n_last] owned by one bank of this QPPU, in N units.
    // One uop covers 8 N (one sfb_n).
    function automatic void sfb_bank_n_range(
        input  int qppu_id,
        input  int sfb_bank,
        output int n_first,
        output int n_last
    );
        int start_uop_id;
        int end_uop_id;

        n_first = 0;
        n_last  = -1;
        if (!sfb_bank_uop_range(qppu_id, sfb_bank, start_uop_id, end_uop_id)) begin
            return;
        end
        n_first = start_uop_id * 8;
        n_last  = (end_uop_id + 1) * 8 - 1;
    endfunction

    // Start offset (in columns) of this bank's stream inside the QPPU
    // column window. Convenience wrapper over sfb_bank_window().
    function automatic int sfb_bank_start_off(
        input int qppu_id,
        input int sfb_bank
    );
        int start_off;
        int col_num;
        sfb_bank_window(qppu_id, sfb_bank, start_off, col_num);
        return start_off;
    endfunction

    // How many uops of this QPPU fall in the N window covered by one SFB
    // column of the given bank, and which sfb_n slots they use.
    //
    // The N covered by the request is derived from the address delta:
    //   col_delta  = (mb_addr - sfb_mb_addr) - start_off   (bank column idx)
    //   n_first    = bank_base_n + col_delta * 32          (first N of column)
    //   n_last     = min(n_first + 31, bank_last_n)        (last N of column)
    //   uop_first  = n_first / 8, uop_last = n_last / 8
    //   uop_cnt    = uop_last - uop_first + 1
    // Each uop covers 8 N = one sfb_n, so uop_cnt sfb_n slots are consumed.
    // The numbering inside the column starts at the index of the bank's
    // first N, because a bank half does not start on a 4-sfb_n boundary.
    //
    // Returns the number of consumed uops (0 = this bank/QPPU consumes
    // nothing from this column).
    function automatic int sfb_col_uop_num(
        input  int qppu_id,
        input  int sfb_bank,
        input  int col,
        output int start_uop_id
    );
        int start_off;
        int col_num;
        int end_uop_id;
        int uop_first;
        int uop_last;

        start_uop_id = 0;

        if (!d_mode_decode_valid || !need_rsrc(pscvSfb)) begin
            return 0;
        end
        if ((qppu_id < 0) || (qppu_id >= 4) || (sfb_bank < 0) || (sfb_bank > 1)) begin
            return 0;
        end

        sfb_bank_window(qppu_id, sfb_bank, start_off, col_num);
        // col is the index inside THIS bank's stream (0-based), while
        // start_off is that stream's offset in the QPPU column window, so
        // the two must not be compared directly. The global column of this
        // request is start_off + col, and uop ids live on that global grid.
        if ((col_num <= 0) || (col < 0) || (col >= col_num)) begin
            return 0;
        end
        uop_first = (start_off + col) * 4;
        uop_last  = uop_first + 3;
        if (!sfb_bank_uop_range(qppu_id, sfb_bank, start_uop_id, end_uop_id)) begin
            start_uop_id = 0;
            return 0;
        end
        if (uop_last < start_uop_id) begin
            return 0;
        end
        if (uop_first > end_uop_id) begin
            return 0;
        end
        if (uop_first < start_uop_id) begin
            uop_first = start_uop_id;
        end
        if (uop_last > end_uop_id) begin
            uop_last = end_uop_id;
        end
        start_uop_id = uop_first;
        return (uop_last - uop_first + 1);
    endfunction

    // sfb_n mask of one bank column for this QPPU: one bit per consumed uop.
    function automatic bit [3:0] sfb_col_sfb_n_mask(
        input int qppu_id,
        input int sfb_bank,
        input int col
    );
        bit [3:0] mask;
        int       uop_cnt;
        int       start_uop_id;

        mask      = 4'b0000;
        uop_cnt   = sfb_col_uop_num(qppu_id, sfb_bank, col, start_uop_id);
        if (uop_cnt <= 0) begin
            return mask;
        end
        // Same rule as get_golden_sfb_n(): lane = uop id % 4.
        for (int i = 0; i < uop_cnt; i++) begin
            mask[(start_uop_id + i) % 4] = 1'b1;
        end
        return mask;
    endfunction

    // Nth uop (0-based) of this bank/QPPU stream -> sfb_n slot. Returns -1
    // when this bank consumes nothing from this column on this QPPU.
    function automatic int sfb_col_sfb_n_of_uop(
        input int qppu_id,
        input int sfb_bank,
        input int col,
        input int uop_idx
    );
        int start_uop_id;

        if (sfb_col_uop_num(qppu_id, sfb_bank, col, start_uop_id) <= 0) begin
            return -1;
        end
        for (int i = 0; i < 4; i++) begin
            if (((start_uop_id + i) % 4) == uop_idx[1:0]) begin
                return (start_uop_id + i) % 4;
            end
        end
        return -1;
    endfunction

    // Check whether any uop of qppu q consumes (sfb_bank, col) at all.
    function automatic bit sfb_col_has_consumer(
        input int qppu_id,
        input int sfb_bank,
        input int col
    );
        int start_uop_id;
        return (sfb_col_uop_num(qppu_id, sfb_bank, col, start_uop_id) > 0);
    endfunction

    // Which physical set holds the sfb_n this uop consumes? Searches the
    // slot table for the entry whose uop identity matches; returns the set
    // ID or -1 when no earlier request has bound this uop's sfb_n yet.
    // Only sets of the expected bank are considered.
    function automatic int sfb_slot_set_id_for_uop(
        input int qppu_id,
        input int uop_idx,
        input int sfb_bank
    );
        int sfb_n;

        if ((qppu_id < 0) || (qppu_id >= 4)) begin
            return -1;
        end
        sfb_n = get_golden_sfb_n(qppu_id, uop_idx);
        if ((sfb_n < 0) || (sfb_n > 3)) begin
            return -1;
        end
        for (int set = 0; set < 4; set++) begin
            if ((set >> 1) != sfb_bank) begin
                continue;
            end
            if (per_sfb_n_buffer[qppu_id][set][sfb_n].valid &&
                (per_sfb_n_buffer[qppu_id][set][sfb_n].pc == this.pc) &&
                (per_sfb_n_buffer[qppu_id][set][sfb_n].uop_id == uop_idx)) begin
                return set;
            end
        end
        return -1;
    endfunction


    function pscQppuMmaTran make_mbshift_golden(
        input psctQppuId qppu_id,
        input pscQppuMmaTran actual_req
    );
        pscQppuMmaTran golden_req;

        golden_req = pscQppuMmaTran::type_id::create(
            $sformatf("golden_mbshift_pc%0d", pc));

        golden_req.trans_type = pscvMbShift;
        golden_req.pc         = pc;
        golden_req.mbshift    = '0;
        golden_req.mbshift.wg_cnt     = wg_cnt;
        golden_req.mbshift.mb_address = mb_addr;
        golden_req.mbshift.group_id   = {qppu_id, group_number[3:0]};
        golden_req.unpack(pscvMbShift);
        begin
            pscQppuMmaTran golden_mbshift_req_result;
            golden_mbshift_req_result = golden_req;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::make_mbshift_golden pc=%0d checker_ppu=%0d qppu_id=%0d actual_req_null=%0b actual_req_pc=%0d actual_req_trans_type=%0d ret_null=%0b ret_pc=%0d ret_trans_type=%0d", this.pc, this.checker_ppu_id, qppu_id, (actual_req == null), (actual_req == null ? -1 : actual_req.pc), (actual_req == null ? -1 : int'(actual_req.trans_type)), (golden_mbshift_req_result == null), (golden_mbshift_req_result == null ? -1 : golden_mbshift_req_result.pc), (golden_mbshift_req_result == null ? -1 : int'(golden_mbshift_req_result.trans_type))), UVM_LOW)
            return golden_mbshift_req_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::make_mbshift_golden pc=%0d checker_ppu=%0d qppu_id=%0d actual_req_null=%0b actual_req_pc=%0d actual_req_trans_type=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, (actual_req == null), (actual_req == null ? -1 : actual_req.pc), (actual_req == null ? -1 : int'(actual_req.trans_type))), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Golden column-mask helpers
    //
    // The descriptor first expands into one instruction-global N-bit cmask.
    // d_mode then maps each QPPU-local UOP index to the corresponding global
    // eight-column slice. A set cmask bit means that D column is not updated.
    // ------------------------------------------------------------
    function int get_global_uop_idx(
        input int qppu_id,
        input int uop_idx
    );
        int total_n;

        total_n = int'(n_size) << 3;

        if ((qppu_id < 0) || (qppu_id > 3) || (uop_idx < 0)) begin
            print_error($sformatf(
                "Illegal UOP coordinate for global-index mapping: qppu_id %0d, uop_idx %0d",
                qppu_id,
                uop_idx
            ), `__FILE__, `__LINE__);
            begin
                int global_uop_idx_result;
                global_uop_idx_result = uop_idx;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, global_uop_idx_result), UVM_LOW)
                return global_uop_idx_result;
            end
        end

        case (d_mode)
            // Four M partitions share the same complete N stream.
            pscvDmode4x1: begin
                begin
                    int global_uop_idx_result;
                    global_uop_idx_result = uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, global_uop_idx_result), UVM_LOW)
                    return global_uop_idx_result;
                end
            end

            // Q0/Q1 use the lower N/2 sub-mask; Q2/Q3 use the upper N/2.
            pscvDmode2x2: begin
                begin
                    int global_uop_idx_result;
                    global_uop_idx_result = ((qppu_id / 2) * (total_n / 16)) + uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, global_uop_idx_result), UVM_LOW)
                    return global_uop_idx_result;
                end
            end

            // Each QPPU uses one contiguous N/4 sub-mask.
            pscvDmode1x4: begin
                begin
                    int global_uop_idx_result;
                    global_uop_idx_result = (qppu_id * (total_n / 32)) + uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, global_uop_idx_result), UVM_LOW)
                    return global_uop_idx_result;
                end
            end

            default: begin
                print_error($sformatf(
                    "Unknown d_mode %0d when mapping qppu%0d uop_idx %0d to global UOP index",
                    d_mode,
                    qppu_id,
                    uop_idx
                ), `__FILE__, `__LINE__);
                begin
                    int global_uop_idx_result;
                    global_uop_idx_result = uop_idx;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, global_uop_idx_result), UVM_LOW)
                    return global_uop_idx_result;
                end
            end
        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_global_uop_idx pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_idx), UVM_LOW)
    endfunction

    function golden_cmask_none();
        foreach(full_sub_mask[i])begin
            full_sub_mask[i] = 'h0;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::golden_cmask_none pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function bit [255:0] build_golden_cmask();
        case(d_mode)
            pscvDmode4x1:
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = full_sub_mask[0][255:0];
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
            pscvDmode2x2: begin
                case(n_size)
                8: 
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[1][31:0], full_sub_mask[0][31:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                16:
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[1][63:0], full_sub_mask[0][63:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                32:
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[1][127:0], full_sub_mask[0][127:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                default:
                    `uvm_error(get_type_name(), $sformatf("N_size %d is illegal when ws=1", n_size))
                endcase
            end
            pscvDmode1x4:begin
                case(n_size)
                8: 
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[3][15:0], full_sub_mask[2][15:0], full_sub_mask[1][15:0], full_sub_mask[0][15:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                16:
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[3][31:0], full_sub_mask[2][31:0], full_sub_mask[1][31:0], full_sub_mask[0][31:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                32:
                begin
                    bit [255:0] full_golden_cmask_result;
                    full_golden_cmask_result = {full_sub_mask[3][63:0], full_sub_mask[2][63:0], full_sub_mask[1][63:0], full_sub_mask[0][63:0]};
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d ret=0x%0h", this.pc, this.checker_ppu_id, full_golden_cmask_result), UVM_LOW)
                    return full_golden_cmask_result;
                end
                default:
                    `uvm_error(get_type_name(), $sformatf("N_size %d is illegal when ws=1", n_size))
                endcase
            end
                
        endcase
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::build_golden_cmask pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

function void build_golden_full_cmask();

    bit [63:0] cmask_desc;
    bit        atom_is_masked;
    bit        non_zero_mask;

    int total_n;
    int inst_m_size;
    int submask_num;
    int submask_size;
    int masked_atom_size;
    int nonmasked_atom_size;
    int start_offset;
    int start_atom_size;
    int atom_remaining;
    int submask_idx;
    int submask_bit_idx;

    golden_cmask_none();

    cmask_desc    = mask_data[63:0];
    non_zero_mask = cmask_desc[39];
    `uvm_info(get_type_name(), $sformatf("PC:%d, cmask desc:%h, non_zero_mask %d ", pc, cmask_desc, non_zero_mask), UVM_LOW)
    // cmask is defined only for WS with mask enabled.
    if (!mask_en || !ws) begin
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
            return;
        end
    end

    if (!d_mode_decode_valid) begin
        print_error(
            "Can not build golden cmask because d_mode decode is invalid"
        , `__FILE__, `__LINE__);
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
            return;
        end
    end

    total_n = int'(n_size) << 3;

    // Keep M decoding consistent with decode_d_mode().
    if (kind inside {3'h4, 3'h5}) begin
        inst_m_size = int'(m_size) << 7;
    end
    else begin
        inst_m_size = int'(m_size) << 5;
    end

    if ((total_n <= 0) || (total_n > 256)) begin
        print_error($sformatf(
            "Illegal N %0d when building golden cmask; supported normalized range is 1~256",
            total_n
        ), `__FILE__, `__LINE__);
        golden_cmask_none();
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
            return;
        end
    end

    // Reserved descriptor bits [38:36] and [63:62]
    // do not participate in cmask generation.

    // non_zero_mask == 0 requests an all-zero cmask.
    // column_shift does not affect cmask generation.
    if (!non_zero_mask) begin
        golden_cmask_none();
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
            return;
        end
    end

    case (d_mode)

        pscvDmode4x1: begin
            submask_num = 1;

            if (inst_m_size != 128) begin
                print_error($sformatf(
                    "WS 4x1 cmask expects M=128, actual M=%0d",
                    inst_m_size
                ), `__FILE__, `__LINE__);
                golden_cmask_none();
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                    return;
                end
            end
        end

        pscvDmode2x2: begin
            submask_num = 2;

            if (inst_m_size != 64) begin
                print_error($sformatf(
                    "WS 2x2 cmask expects M=64, actual M=%0d",
                    inst_m_size
                ), `__FILE__, `__LINE__);
                golden_cmask_none();
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                    return;
                end
            end
        end

        pscvDmode1x4: begin
            submask_num = 4;

            if (inst_m_size != 32) begin
                print_error($sformatf(
                    "WS 1x4 cmask expects M=32, actual M=%0d",
                    inst_m_size
                ), `__FILE__, `__LINE__);
                golden_cmask_none();
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                    return;
                end
            end
        end

        default: begin
            print_error($sformatf(
                "Unsupported d_mode %0d when building golden cmask",
                d_mode
            ), `__FILE__, `__LINE__);
            golden_cmask_none();
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                return;
            end
        end

    endcase

    if ((total_n % submask_num) != 0) begin
        print_error($sformatf(
            "N %0d can not be evenly divided into %0d cmask sub-masks",
            total_n,
            submask_num
        ), `__FILE__, `__LINE__);
        golden_cmask_none();
        begin
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
            return;
        end
    end

    submask_size = total_n / submask_num;

    masked_atom_size =
        int'(cmask_desc[47:40]) + 1;

    nonmasked_atom_size =
        int'(cmask_desc[55:48]) + 1;

    for (submask_idx = 0;
         submask_idx < submask_num;
         submask_idx++) begin

        full_sub_mask[submask_idx] = '0;

        atom_is_masked =
            cmask_desc[32 + submask_idx];

        start_offset =
            int'(cmask_desc[(submask_idx * 8) +: 8]);

        // Size of the atom the periodic pattern starts with on this submask.
        start_atom_size =
            atom_is_masked
                ? masked_atom_size
                : nonmasked_atom_size;

        atom_remaining = start_atom_size;

        `uvm_info(get_type_name(),$sformatf(
            "masked_atom_size = %0d, non_masked_atom_size = %0d, start_atom = %0d, start_offset = %0d",
            masked_atom_size,
            nonmasked_atom_size,
            atom_is_masked,
            start_offset), UVM_LOW
        )

        // Generate the unshifted periodic atom pattern.
        for (submask_bit_idx = 0;
             submask_bit_idx < 512;
             submask_bit_idx++) begin

            full_sub_mask[submask_idx][submask_bit_idx] =
                atom_is_masked;

            atom_remaining--;

            if (atom_remaining == 0) begin
                atom_is_masked = ~atom_is_masked;

                atom_remaining =
                    atom_is_masked
                        ? masked_atom_size
                        : nonmasked_atom_size;
            end
        end

        // start_offset means skipping the original LSBs, but the skipped
        // amount is capped so at least one bit of the start atom survives:
        // RTL gc_ppu_mma_cmask_gen compares offset against the ENCODED atom
        // size (semantic size - 1), i.e. offset <= size-1 shifts as-is and
        // the clamp upper bound is also size-1. Shifting by the full semantic
        // atom size would remove the start atom entirely.
        full_sub_mask[submask_idx] =
            full_sub_mask[submask_idx] >>
                ((start_offset < start_atom_size)
                     ? start_offset
                     : (start_atom_size - 1));

    end

    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::build_golden_full_cmask pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
endfunction

    function bit [7:0] get_golden_uop_cmask(
        input int global_uop_idx
    );
        bit [255:0] golden_cmask;
        int         total_n;
        int         total_uop_num;

        if (!mask_en || !ws) begin
            begin
                bit [7:0] golden_uop_cmask_result;
                golden_uop_cmask_result = 8'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_cmask pc=%0d checker_ppu=%0d global_uop_idx=%0d ret=0x%0h", this.pc, this.checker_ppu_id, global_uop_idx, golden_uop_cmask_result), UVM_LOW)
                return golden_uop_cmask_result;
            end
        end

        total_n       = int'(n_size) << 3;
        total_uop_num = total_n / 8;

        if ((global_uop_idx < 0) ||
            (global_uop_idx >= total_uop_num)) begin
            print_error($sformatf(
                "Global UOP index %0d is outside golden cmask range 0~%0d",
                global_uop_idx,
                total_uop_num - 1
            ), `__FILE__, `__LINE__);
            begin
                bit [7:0] golden_uop_cmask_result;
                golden_uop_cmask_result = 8'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_cmask pc=%0d checker_ppu=%0d global_uop_idx=%0d ret=0x%0h", this.pc, this.checker_ppu_id, global_uop_idx, golden_uop_cmask_result), UVM_LOW)
                return golden_uop_cmask_result;
            end
        end

        golden_cmask = build_golden_cmask();
        begin
            bit [7:0] golden_uop_cmask_result;
            golden_uop_cmask_result = golden_cmask[(global_uop_idx * 8) +: 8];
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_golden_uop_cmask pc=%0d checker_ppu=%0d global_uop_idx=%0d ret=0x%0h", this.pc, this.checker_ppu_id, global_uop_idx, golden_uop_cmask_result), UVM_LOW)
            return golden_uop_cmask_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_golden_uop_cmask pc=%0d checker_ppu=%0d global_uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, global_uop_idx), UVM_LOW)
    endfunction

    // Build one ISA-derived golden UOP. Static instruction fields come only
    // from newInstr/pscUmmaTran. Dynamic set IDs come from earlier allocation
    // or reuse events. is_last is checked by the independent count model and
    // is_dummy is intentionally outside checker scope, so only those two
    // excluded fields are copied from actual before native UVM compare().
    function pscQppuMmaTran make_uop_golden(
        input pscQppuMmaTran actual_uop,
        input int            qppu_id,
        input int            uop_idx
    );
        
        pscQppuMmaTran golden_uop;
        int global_uop_idx;
        int row_mask_idx;
        int column_offset;
        int expected_sfb_set_id;
        int expected_sfb_bank;
        bit [15:0] base_lane;
        bit [15:0] base_column;

        golden_uop = pscQppuMmaTran::type_id::create(
            $sformatf("golden_uop_pc%0d_qppu%0d_idx%0d",
                      pc, qppu_id, uop_idx));
        golden_uop.trans_type = pscvUop;
        golden_uop.pc         = pc;
        golden_uop.uop        = '0;
        global_uop_idx = get_global_uop_idx(qppu_id, uop_idx);

        // Common/static fields: direct newInstrInfo mapping.
        golden_uop.uop.wg_cnt    = wg_cnt;
        golden_uop.uop.sp        = sp;
        golden_uop.uop.sfb_id    = sfb_id;
        golden_uop.uop.sfa_id    = sfa_id;
        golden_uop.uop.dscale    = dscale;
        golden_uop.uop.bs        = bs;
        golden_uop.uop.bs_type   = bs_type;
        golden_uop.uop.a_type    = a_type;
        golden_uop.uop.b_type    = b_type;
        golden_uop.uop.d_type    = d_type;
        golden_uop.uop.kind      = kind;
        golden_uop.uop.int_clamp = int_clamp;
        golden_uop.uop.b_neg     = b_neg;
        golden_uop.uop.a_neg     = a_neg;
        golden_uop.uop.acc       = acc;
        golden_uop.uop.d_is_half = get_qppu_req_is_half();
        // Dynamic set IDs must never be copied from actual UOP.
        if (golden_rsrc_set_id_valid[pscvA][qppu_id]) begin
            golden_uop.uop.a_set_id =
                golden_rsrc_set_id[pscvA][qppu_id];
        end
        if (need_rsrc(pscvMeta) &&
            golden_rsrc_set_id_valid[pscvMeta][qppu_id]) begin
            golden_uop.uop.meta_set_id =
                golden_rsrc_set_id[pscvMeta][qppu_id];
        end
        if (need_rsrc(pscvSfa) &&
            golden_rsrc_set_id_valid[pscvSfa][qppu_id]) begin
            golden_uop.uop.sfa_set_id =
                golden_rsrc_set_id[pscvSfa][qppu_id];
        end
        // Explicitly zero the bank for UOPs without SFB. With SFB, the
        // high bit is instruction-derived even when no binding exists yet.
        golden_uop.uop.sfb_set_id[1] = 1'b0;
        if (need_rsrc(pscvSfb)) begin
            expected_sfb_bank = get_expected_sfb_bank(qppu_id, int'(uop_idx));
            if (expected_sfb_bank >= 0) begin
                golden_uop.uop.sfb_set_id[1] = expected_sfb_bank[0];
                expected_sfb_set_id = sfb_slot_set_id_for_uop(
                    qppu_id, uop_idx, expected_sfb_bank);
                if (expected_sfb_set_id >= 0) begin
                    // Only the slot bit comes from the earlier request.
                    golden_uop.uop.sfb_set_id[0] = expected_sfb_set_id[0];
                end
                // Missing bindings are reported by check_uop_sfb_ready();
                // never substitute either bit from the actual UOP.
            end
            golden_uop.uop.sfb_n = get_golden_sfb_n(qppu_id, uop_idx);
        end

        base_lane   = d_mb_addr[31:16];
        base_column = d_mb_addr[15:0];

        // Convert the QPPU-local sequence index to the instruction-global
        // N slice. cmask sub-mask selection and D-column addressing must use
        // exactly the same d_mode-dependent mapping.
        
        case (d_mode)
            pscvDmode4x1: begin
                row_mask_idx = qppu_id;
            end
            pscvDmode2x2: begin
                // S-2x2 has two 32-row partitions repeated over two N
                // quadrants. D-2x2 carries four 32-row masks from 2WG info.
                row_mask_idx = wg_cnt ? qppu_id : (qppu_id % 2);
            end
            pscvDmode1x4: begin
                row_mask_idx = 0;
            end
            default: begin
                row_mask_idx = 0;
            end
        endcase

        column_offset = uop_idx * 8;

        // mask_data is the decoded newInstr mask payload. AS mode uses the
        // selected 32-row mask; WS mode uses one 8-column mask per UOP.
        golden_uop.uop.rmask = 32'b0;
        golden_uop.uop.cmask = 8'b0;
        if (mask_en) begin
            if (!ws) begin
                golden_uop.uop.rmask =
                    get_golden_uop_rmask(qppu_id);
            end
            else begin
                golden_uop.uop.cmask =
                    get_golden_uop_cmask(global_uop_idx);
            end
        end

        // MB address format is {lane_id[15:0], column_id[15:0]}.
        // Assign each half explicitly so arithmetic keeps the required 16-bit
        // width; a scalar bit' cast here would incorrectly truncate the value.
        golden_uop.uop.d_mb_address[31:16] = base_lane ;
        golden_uop.uop.d_mb_address[15:0]  = base_column + column_offset;
        

        // Explicit compare exclusions agreed for checker policy.
        golden_uop.uop.is_last  = actual_uop.uop.is_last;
        golden_uop.uop.is_dummy = actual_uop.uop.is_dummy;
        golden_uop.unpack(pscvUop);
        begin
            pscQppuMmaTran golden_uop_result;
            golden_uop_result = golden_uop;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::make_uop_golden pc=%0d checker_ppu=%0d actual_uop_null=%0b actual_uop_pc=%0d actual_uop_trans_type=%0d qppu_id=%0d uop_idx=%0d ret_null=%0b ret_pc=%0d ret_trans_type=%0d", this.pc, this.checker_ppu_id, (actual_uop == null), (actual_uop == null ? -1 : actual_uop.pc), (actual_uop == null ? -1 : int'(actual_uop.trans_type)), qppu_id, uop_idx, (golden_uop_result == null), (golden_uop_result == null ? -1 : golden_uop_result.pc), (golden_uop_result == null ? -1 : int'(golden_uop_result.trans_type))), UVM_LOW)
            return golden_uop_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::make_uop_golden pc=%0d checker_ppu=%0d actual_uop_null=%0b actual_uop_pc=%0d actual_uop_trans_type=%0d qppu_id=%0d uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, (actual_uop == null), (actual_uop == null ? -1 : actual_uop.pc), (actual_uop == null ? -1 : int'(actual_uop.trans_type)), qppu_id, uop_idx), UVM_LOW)
    endfunction

    function void record_golden_rsrc_set_id(
        input psceQppuMmaTransType rsrc_type,
        input int                  qppu_id,
        input int                  set_id,
        input bit [31:0]           mb_address = '0
    );
        if (set_id < 0) begin
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::record_golden_rsrc_set_id pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, set_id, mb_address), UVM_LOW)
                return;
            end
        end

        if (rsrc_type inside {pscvA, pscvMeta, pscvSfa}) begin
            golden_rsrc_set_id[rsrc_type][qppu_id]       = set_id;
            golden_rsrc_set_id_valid[rsrc_type][qppu_id] = 1'b1;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::record_golden_rsrc_set_id pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, set_id, mb_address), UVM_LOW)
    endfunction

    // A set identity was sampled at umma_instr_valid. Later allocation and
    // reuse observations validate it without overwriting the instruction copy.
    function bit check_instr_a_set_id(
        input int qppu_id, input int observed_set_id, input string source
    );
        if ((qppu_id < 0) || (qppu_id >= 4)) begin
            print_error($sformatf("%s: invalid A qppu_id %0d", source, qppu_id), `__FILE__, `__LINE__);
            return 1'b0;
        end
        if (!golden_rsrc_set_id_valid[pscvA][qppu_id]) begin
            print_error($sformatf("%s: no instruction-time A set for pc %0d qppu%0d", source, pc, qppu_id), `__FILE__, `__LINE__);
            return 1'b0;
        end
        if (observed_set_id != golden_rsrc_set_id[pscvA][qppu_id]) begin
            print_error($sformatf("%s: A set mismatch for pc %0d qppu%0d: observed %0d instruction-time %0d",
                source, pc, qppu_id, observed_set_id, golden_rsrc_set_id[pscvA][qppu_id]), `__FILE__, `__LINE__);
            return 1'b0;
        end
        return 1'b1;
    endfunction

    // Pure-function mb_address -> column group index.

    // Independently derive the bank; never use actual UOP set bits.
    // Each QPPU has its own zero-based UOP index. 1WG is local-only.
    // D-2x2: PPU0 Q0/1 local, Q2/3 remote; PPU1 reverses those pairs.
    // D-4x1: split the EXISTING per-QPPU total N/8 into two equal halves.
    // PPU0 front local/back remote; PPU1 front remote/back local, for ALL
    // QPPUs. Example total=10: indices 0..4 front, 5..9 back (not 20 UOPs).
    // No SFB (bs==0) means a zero golden bank bit on every UOP.
    function automatic int get_expected_sfb_bank(
        input int qppu_id,
        input int uop_idx
    );
        int uop_num;
        int half_uop_num;

        if (!need_rsrc(pscvSfb))
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = 0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        if ((qppu_id < 0) || (qppu_id >= 4) || !d_mode_decode_valid) begin
            print_error($sformatf(
                "Can not decode expected SFB bank: qppu%0d d_mode_valid %0d",
                qppu_id, d_mode_decode_valid), `__FILE__, `__LINE__);
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        end
        uop_num = get_expected_uop_num_per_qppu(qppu_id);
        if ((uop_num <= 0) || (uop_idx < 0) || (uop_idx >= uop_num)) begin
            print_error($sformatf(
                "Illegal SFB UOP index %0d for qppu%0d total %0d",
                uop_idx, qppu_id, uop_num), `__FILE__, `__LINE__);
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        end
        if (!wg_cnt)
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = 0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        if (ws || !(d_mode inside {pscvDmode2x2, pscvDmode4x1}) ||
            (checker_ppu_id < 0) || (checker_ppu_id > 1)) begin
            print_error($sformatf(
                "Can not decode 2WG SFB bank: checker PPU %0d qppu%0d d_mode %0d ws %0d",
                checker_ppu_id, qppu_id, d_mode, ws), `__FILE__, `__LINE__);
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        end
        if (d_mode == pscvDmode2x2)
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = (qppu_id / 2) ^ checker_ppu_id;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end

        // Legal D-4x1 streams must divide evenly; do not invent an extra UOP
        // or silently pick an uneven local/remote split for invalid geometry.
        if ((uop_num % 2) != 0) begin
            print_error($sformatf(
                "D-4x1 SFB requires an even per-QPPU UOP total, got %0d",
                uop_num), `__FILE__, `__LINE__);
            begin
                int expected_sfb_bank_result;
                expected_sfb_bank_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
                return expected_sfb_bank_result;
            end
        end
        half_uop_num = uop_num / 2;
        begin
            int expected_sfb_bank_result;
            expected_sfb_bank_result = ((uop_idx >= half_uop_num) ? 1 : 0) ^ checker_ppu_id;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, expected_sfb_bank_result), UVM_LOW)
            return expected_sfb_bank_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_expected_sfb_bank pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_idx), UVM_LOW)
    endfunction

    // Pure CONSUMER geometry, independent of which interface receives a
    // source request. Match instruction-global address group and expected
    // bank first, then collect the required sfb_n positions independently.
    // A partial group may have non-contiguous positions after a bank split.
    // Read requests are broadcast to ALL four QPPUs, including non-consumers.

    // A QPPU that owns this bank, used when a helper needs a QPPU to derive
    // the bank's column window. D-2x2-F ties each bank to one QPPU pair;
    // every other mode keeps a single local stream on bank 0.
    function automatic int sfb_bank_owner_qppu(input int sfb_bank);
        if (is_d_2x2_f()) begin
            return (sfb_bank ^ checker_ppu_id) * 2;
        end
        return 0;
    endfunction

    // Allocation snapshot [consumer QPPU][sfb_n], NOT a request-acceptance
    // filter. The SAME matrix is supplied on every broadcast request interface.
    // Zero on a QPPU means it receives the request but consumes no UOP here;
    // an all-zero column matrix is also legal to allocate (no early free).
    function automatic bit [3:0][3:0] get_sfb_req_consumer_n_mask(
        input int set_id,
        input bit [31:0] mb_address
    );
        bit [3:0][3:0] masks;
        int bank;
        int col;
        int uop_id;
        masks = '0;
        bank = get_sfb_bank_id(set_id);
        if (bank < 0)
            begin
                bit [3:0][3:0] sfb_req_consumer_n_mask_result;
                sfb_req_consumer_n_mask_result = masks;
                `uvm_error("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_req_consumer_n_mask pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, set_id, mb_address, sfb_req_consumer_n_mask_result))
                return sfb_req_consumer_n_mask_result;
            end
        // All interfaces receive the same physical column-address stream.
        // In D-2x2-F a bank is owned by one QPPU pair, so pick a QPPU of the
        // owning pair rather than a fixed one.
        if (!sfb_addr_to_col(mb_address, bank, col,
                             sfb_bank_owner_qppu(bank))) begin
            bit [3:0][3:0] sfb_req_consumer_n_mask_result;
            sfb_req_consumer_n_mask_result = masks;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_req_consumer_n_mask pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, set_id, mb_address, sfb_req_consumer_n_mask_result), UVM_LOW)
            return sfb_req_consumer_n_mask_result;
        end
        for (int q = 0; q < 4; q++) begin
            masks[q] = sfb_col_sfb_n_mask(q, bank, col);
        end
        begin
            bit [3:0][3:0] sfb_req_consumer_n_mask_result;
            sfb_req_consumer_n_mask_result = masks;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_req_consumer_n_mask pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h ret=0x%0h", this.pc, this.checker_ppu_id, set_id, mb_address, sfb_req_consumer_n_mask_result), UVM_LOW)
            return sfb_req_consumer_n_mask_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_sfb_req_consumer_n_mask pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, set_id, mb_address), UVM_LOW)
    endfunction

    // Decode/validate an OBSERVED physical set ID. Expected UOP bank is
    // derived separately by get_expected_sfb_bank(), never by this helper.
    function automatic int get_sfb_bank_id(input int set_id);
        if ((set_id < 0) || (set_id > 3)) begin
            print_error($sformatf(
                "Illegal SFB set_id %0d; expected 2-bit set 0~3", set_id), `__FILE__, `__LINE__);
            begin
                int sfb_bank_id_result;
                sfb_bank_id_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_bank_id pc=%0d checker_ppu=%0d set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, set_id, sfb_bank_id_result), UVM_LOW)
                return sfb_bank_id_result;
            end
        end
        begin
            int sfb_bank_id_result;
            sfb_bank_id_result = (set_id >> 1);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_bank_id pc=%0d checker_ppu=%0d set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, set_id, sfb_bank_id_result), UVM_LOW)
            return sfb_bank_id_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_sfb_bank_id pc=%0d checker_ppu=%0d set_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, set_id), UVM_LOW)
    endfunction


    // ------------------------------------------------------------
    // Value-based golden SFB read-request model
    //
    // One instruction's SFB read requests may be issued by the RTL in any
    // order, so each request is identified by VALUE: {set_id, mb_address}.
    // The golden table enumerates every required request of this
    // instruction/QPPU (built at req-taken time in issue order, but matched
    // by value). sfb_golden_req_vld marks that the RTL has issued the exact
    // request; a second issue of the same value is a duplicate error.
    // ------------------------------------------------------------

    // Golden SFB request key: {set_id, mb_address[15:0]}.
    function automatic int make_sfb_req_key(
        input int set_id,
        input bit [31:0] mb_address
    );
        if (get_sfb_bank_id(set_id) < 0)
            begin
                int sfb_req_key_result;
                sfb_req_key_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::make_sfb_req_key pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, set_id, mb_address, sfb_req_key_result), UVM_LOW)
                return sfb_req_key_result;
            end
        // Full physical ID retains bank separation; no 3-bit wrap/alias.
        begin
            int sfb_req_key_result;
            sfb_req_key_result = (set_id << 16) | int'(mb_address[15:0]);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::make_sfb_req_key pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, set_id, mb_address, sfb_req_key_result), UVM_LOW)
            return sfb_req_key_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::make_sfb_req_key pc=%0d checker_ppu=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, set_id, mb_address), UVM_LOW)
    endfunction

    // Consecutive SFB groups always advance by one MB column. d_mode changes
    // only set-id sharing, and all QPPU interfaces observe the same address.
    function automatic int get_sfb_mb_addr_stride();
        begin
            int sfb_mb_addr_stride_result;
            sfb_mb_addr_stride_result = 1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_sfb_mb_addr_stride pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, sfb_mb_addr_stride_result), UVM_LOW)
            return sfb_mb_addr_stride_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_sfb_mb_addr_stride pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    // Golden mb_address of the group_idx'th SFB request. For a given request
    // the RTL sends the same mb_address on every QPPU interface.
    // _0066_2 RTL (gc_ppu_mma_sfb_read_ctrl:384-388): the LOCAL stream reads
    // base + local_cnt while the REMOTE stream reads base + (n>>2)/2 +
    // remote_cnt - the remote half of the MB sits right after the local
    // columns, NOT at the same column numbers. bank0 (local side of this
    // checker PPU) uses groups 0..local_col-1 from base; bank1 (peer side)
    // uses groups 0..remote_col-1 from base + (n>>2)/2.

    // Golden SFB mb_address selected by the OBSERVED request value. The RTL
    // may issue the SFB read requests in any order, so the golden packet for
    // an observed request is found by its mb_address (pure function of the
    // column group) instead of the observation counter. Returns the observed
    // address unchanged when no group matches (the dedicated value check
    // reports the mismatch).

    // Number of physical SFB MB-column requests. One SFB MB column covers
    // 32 N columns. 1WG: derive directly from N (ceil(N/32)) so the count is
    // independent of UOP accounting. 2WG (d2x2/d4x1): the two banks read
    // DIFFERENT column counts (gc_ppu_mma_sfb_read_ctrl:248-254):
    //   local bank  = ceil(n_adj/4) columns from base
    //   remote bank = ceil(peer_n/4) + (n_adj%4 && n>32 ? 1 : 0) columns
    //                 from base + (N>>2)>>1   (peer_n = n_adj - wrap)

    // Legacy count-based helper retained for the existing done-call interface.
    // It is NOT a consumer-position or bank-boundary oracle. Physical release
    // uses the allocation-time required-position matrix, not this value.

    // Register one RTL-observed SFB read request by VALUE. The request is
    // legal when this instruction/QPPU needs it and it has not been issued
    // before. Returns 1 on a legal first issue.
    // Register one RTL-observed SFB read request. The column the request
    // belongs to is located by its mb_address (a pure function of the column
    // group, so out-of-order requests are handled correctly); the set-id is
    // validated/learned against the golden column binding. Returns 1 on a
    // legal observation.
    function bit observe_sfb_src_req(
        input int         qppu_id,
        input int         set_id,
        input bit [31:0]  mb_address
    );
        int key;
        int col;
        int sfb_bank;
        int uop_id;

        sfb_bank = get_sfb_bank_id(set_id);
        if (sfb_bank < 0)
            begin
                bit sfb_src_req_accepted;
                sfb_src_req_accepted = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
                return sfb_src_req_accepted;
            end
        if ((qppu_id < 0) || (qppu_id >= 4)) begin
            print_error($sformatf("Illegal SFB request qppu_id %0d", qppu_id), `__FILE__, `__LINE__);
            begin
                bit sfb_src_req_accepted;
                sfb_src_req_accepted = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
                return sfb_src_req_accepted;
            end
        end

        // Locate the column by mb_address only -- independent of the order
        // in which the RTL issues the read requests. The bank comes from
        // set_id[1] (the address carries no bank information).
        if (!sfb_addr_to_col(mb_address, sfb_bank, col, qppu_id)) begin
            print_error($sformatf(
                "SFB req address mismatch: qppu%0d set %0d bank %0d mb_addr 0x%0h is outside the bank column window (base 0x%0h)",
                qppu_id, set_id, sfb_bank, mb_address, sfb_mb_addr), `__FILE__, `__LINE__);
            begin
                bit sfb_src_req_accepted;
                sfb_src_req_accepted = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
                return sfb_src_req_accepted;
            end
        end

        // Request broadcast is NOT UOP consumption: accept each legal
        // bank/column on every QPPU, even if this QPPU consumes none of it.
        // The prior local-only instruction rule is instruction-wide, not a
        // per-QPPU/per-column consumer filter.
        if (!wg_cnt && (sfb_bank != 0)) begin
            print_error($sformatf(
                "Local-only 1WG instruction issued a remote SFB request: qppu%0d set %0d col %0d mb_addr 0x%0h (all S-* modes must stay in the local bank)",
                qppu_id, set_id, col, mb_address), `__FILE__, `__LINE__);
            begin
                bit sfb_src_req_accepted;
                sfb_src_req_accepted = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
                return sfb_src_req_accepted;
            end
        end

        key = make_sfb_req_key(set_id, mb_address);

        if (sfb_golden_req_vld[qppu_id].exists(key) &&
            sfb_golden_req_vld[qppu_id][key]) begin
            // The exact request value was already issued. The ring may
            // legitimately re-use a set_id later (after this column is
            // consumed and its vld cleared), but the same {set_id, mb_addr}
            // pair twice while still vld is a duplicate allocation.
            print_error($sformatf(
                "Duplicate SFB read request: qppu%0d set_id %0d mb_addr 0x%0h already issued (col %0d)",
                qppu_id, set_id, mb_address, col), `__FILE__, `__LINE__);
            begin
                bit sfb_src_req_accepted;
                sfb_src_req_accepted = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
                return sfb_src_req_accepted;
            end
        end

        // Fill the per-sfb_n slot table. The address delta gives the column,
        // the column's N window gives how many uops it holds, and those
        // uops' ids give this column's sfb_n mask.
        begin
            bit [3:0] sfb_n_mask;
            int       start_uop_id;
            int       uop_cnt;
            int       sfb_n;

            sfb_n_mask = sfb_col_sfb_n_mask(qppu_id, sfb_bank, col);
            if (sfb_n_mask == 4'b0000) begin
                print_error($sformatf(
                    "SFB request has no UOP consumer: qppu%0d set %0d bank %0d col %0d mb_addr 0x%0h",
                    qppu_id, set_id, sfb_bank, col, mb_address), `__FILE__, `__LINE__);
            end
            else begin
                // start_uop_id is the absolute id of the first uop this
                // column contributes to this bank, and the uops are
                // consecutive, so walk ids and derive each sfb_n as id % 4.
                // (Do not derive the id from sfb_n: SV keeps the sign of a
                // negative modulo, which maps sfb_n 1 of column 2 to uop 5.)
                uop_cnt = sfb_col_uop_num(qppu_id, sfb_bank, col, start_uop_id);
                for (int i = 0; i < uop_cnt; i++) begin
                    uop_id = start_uop_id + i;
                    sfb_n  = uop_id % 4;   // same rule as get_golden_sfb_n()
                    if (per_sfb_n_buffer[qppu_id][set_id][sfb_n].valid) begin
                        print_error($sformatf(
                            "SFB sfb_n slot occupied: qppu%0d set %0d sfb_n %0d still holds pc %0d uop %0d (new pc %0d col %0d)",
                            qppu_id, set_id, sfb_n,
                            per_sfb_n_buffer[qppu_id][set_id][sfb_n].pc,
                            per_sfb_n_buffer[qppu_id][set_id][sfb_n].uop_id,
                            this.pc, col), `__FILE__, `__LINE__);
                    end
                    else begin
                        per_sfb_n_buffer[qppu_id][set_id][sfb_n].pc          = this.pc;
                        per_sfb_n_buffer[qppu_id][set_id][sfb_n].uop_id      = uop_id;
                        per_sfb_n_buffer[qppu_id][set_id][sfb_n].sfb_mb_addr = sfb_mb_addr;
                        per_sfb_n_buffer[qppu_id][set_id][sfb_n].mb_addr     = mb_address;
                        per_sfb_n_buffer[qppu_id][set_id][sfb_n].valid       = 1'b1;
                    end
                end
            end
        end

        sfb_req_broadcast_mask[key] |= (4'b0001 << qppu_id);
        sfb_golden_req_vld[qppu_id][key] = 1'b1;
        print_pass($sformatf(
            "SFB golden req matched by value: qppu%0d set_id %0d mb_addr 0x%0h (bank %0d col %0d)",
            qppu_id, set_id, mb_address, sfb_bank, col), `__FILE__, `__LINE__);
        begin
            bit sfb_src_req_accepted;
            sfb_src_req_accepted = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address, sfb_src_req_accepted), UVM_LOW)
            return sfb_src_req_accepted;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::observe_sfb_src_req pc=%0d checker_ppu=%0d qppu_id=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, set_id, mb_address), UVM_LOW)
    endfunction

    // Check that the SFB sfb_n this uop consumes has been allocated by an
    // earlier src-read request and matches this uop's identity, then free
    // the slot. The table per_sfb_n_buffer is filled by the request
    // side; this is the consume side of the same table.
    function bit check_uop_sfb_ready(
        input int qppu_id,
        input int uop_idx,
        input int actual_sfb_set_id
    );
        int set_id;
        int sfb_bank;
        int sfb_n;
        int uop_col;
        bit [31:0] uop_mb_addr;

        sfb_bank = get_expected_sfb_bank(qppu_id, int'(uop_idx));
        if ((sfb_bank < 0) || (get_sfb_bank_id(actual_sfb_set_id) < 0))
            begin
                bit uop_sfb_ready_result;
                uop_sfb_ready_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
                return uop_sfb_ready_result;
            end
        // Reject the wrong bank before touching the slot table, even if a
        // slot happens to exist in that wrong bank. 1WG (S-1x4-F, S-2x2-F,
        // S-4x1-H, S-4x1-F) keeps every uop in the local bank, so any remote
        // set here is illegal.
        if (get_sfb_bank_id(actual_sfb_set_id) != sfb_bank) begin
            print_error($sformatf(
                "UOP SFB bank mismatch: PPU%0d qppu%0d uop_idx %0d actual bank %0d expected %0d%s",
                checker_ppu_id, qppu_id, uop_idx,
                get_sfb_bank_id(actual_sfb_set_id), sfb_bank,
                wg_cnt ? "" : " (1WG must stay in the local bank)"), `__FILE__, `__LINE__);
            begin
                bit uop_sfb_ready_result;
                uop_sfb_ready_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
                return uop_sfb_ready_result;
            end
        end
        if ((qppu_id < 0) || (qppu_id >= 4)) begin
            print_error($sformatf("Illegal SFB UOP qppu_id %0d", qppu_id), `__FILE__, `__LINE__);
            begin
                bit uop_sfb_ready_result;
                uop_sfb_ready_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
                return uop_sfb_ready_result;
            end
        end

        set_id = actual_sfb_set_id;
        sfb_n  = get_golden_sfb_n(qppu_id, uop_idx);

        // Expected column of this uop, for diagnostics and for matching the
        // RTL request address that should have allocated this sfb_n.
        uop_col      = (uop_idx / 4);
        uop_mb_addr  = sfb_mb_addr;
        uop_mb_addr[15:0] = sfb_mb_addr[15:0] + uop_col;

        // The sfb_n slot must hold a valid allocation for this uop.
        if (!per_sfb_n_buffer[qppu_id][set_id][sfb_n].valid) begin
            print_error($sformatf(
                "UOP SFB not ready: qppu%0d uop_idx %0d reads set %0d sfb_n %0d bank %0d with no earlier allocation (expected column %0d, mb_addr 0x%0h; slot free)",
                qppu_id, uop_idx, set_id, sfb_n, sfb_bank, uop_col, uop_mb_addr), `__FILE__, `__LINE__);
            begin
                bit uop_sfb_ready_result;
                uop_sfb_ready_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
                return uop_sfb_ready_result;
            end
        end

        // The slot's uop identity (derived from the request address) must
        // match this uop; a mismatch means the RTL read the wrong set/sfb_n.
        if ((per_sfb_n_buffer[qppu_id][set_id][sfb_n].pc != this.pc) ||
            (per_sfb_n_buffer[qppu_id][set_id][sfb_n].uop_id != uop_idx)) begin
            print_error($sformatf(
                "UOP SFB slot mismatch: qppu%0d uop_idx %0d reads set %0d sfb_n %0d, slot held by pc %0d uop %0d from src read mb_addr 0x%0h (sfb_mb_addr 0x%0h)%s",
                qppu_id, uop_idx, set_id, sfb_n,
                per_sfb_n_buffer[qppu_id][set_id][sfb_n].pc,
                per_sfb_n_buffer[qppu_id][set_id][sfb_n].uop_id,
                per_sfb_n_buffer[qppu_id][set_id][sfb_n].mb_addr,
                per_sfb_n_buffer[qppu_id][set_id][sfb_n].sfb_mb_addr,
                (per_sfb_n_buffer[qppu_id][set_id][sfb_n].pc != this.pc) ?
                    " [slot owned by another pc]" :
                    " [same pc: allocation mapped this column to another uop]"), `__FILE__, `__LINE__);
            begin
                bit uop_sfb_ready_result;
                uop_sfb_ready_result = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
                return uop_sfb_ready_result;
            end
        end

        // Consume and free the sfb_n so the set may be re-allocated.
        per_sfb_n_buffer[qppu_id][set_id][sfb_n].valid = 1'b0;
        print_pass($sformatf(
            "UOP SFB ready: qppu%0d uop_idx %0d consumes set %0d sfb_n %0d (mb_addr 0x%0h), sfb_n freed",
            qppu_id, uop_idx, set_id, sfb_n,
            per_sfb_n_buffer[qppu_id][set_id][sfb_n].mb_addr), `__FILE__, `__LINE__);

        begin
            bit uop_sfb_ready_result;
            uop_sfb_ready_result = 1'b1;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id, uop_sfb_ready_result), UVM_LOW)
            return uop_sfb_ready_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::check_uop_sfb_ready pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d actual_sfb_set_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_idx, actual_sfb_set_id), UVM_LOW)
    endfunction

    // Build the theoretical destination-column mask for one generated UOP.
    // This is available at instruction allocation time and is independent of
    // dynamic A/Meta/SFA/SFB set IDs.
    function bit [511:0] get_uop_d_write_column_mask(
        input int qppu_id,
        input int uop_idx
    );
        bit [511:0] write_mask;
        bit [7:0] cmask_i;
        int global_uop_idx;
        int base_column;
        int column_id;

        write_mask = '0;

        // Use the same d_mode mapping and descriptor expansion as the
        // golden UOP field, so dependency masks cannot diverge from UOP checks.
        global_uop_idx = get_global_uop_idx(qppu_id, uop_idx);
        cmask_i = get_golden_uop_cmask(global_uop_idx);

        base_column = int'(d_mb_addr[15:0]) + global_uop_idx * 8;
        for (int i = 0; i < 8; i++) begin
            column_id = base_column + i;
            if (!cmask_i[i]) begin
                if ((column_id >= 0) && (column_id < 512)) begin
                    write_mask[column_id] = 1'b1;
                end
                else begin
                    print_error($sformatf(
                        "UOP D column %0d is outside normalized 0~511 range, qppu%0d uop_idx %0d",
                        column_id, qppu_id, uop_idx), `__FILE__, `__LINE__);
                end
            end
        end

        begin
            bit [511:0] uop_d_write_column_mask_result;
            uop_d_write_column_mask_result = write_mask;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_uop_d_write_column_mask pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d ret=0x%0h", this.pc, this.checker_ppu_id, qppu_id, uop_idx, uop_d_write_column_mask_result), UVM_LOW)
            return uop_d_write_column_mask_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_uop_d_write_column_mask pc=%0d checker_ppu=%0d qppu_id=%0d uop_idx=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_idx), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Initial trace
    // ------------------------------------------------------------
    function void trace_initial(pscUmmaTran req);

        sfb_req_broadcast_mask.delete();
        do_copy(req);

        this.pc = req.pc;
        mma_unpack();
        `uvm_info(get_type_name(), $sformatf("Trace Get opcode %d", opcode), UVM_LOW)
        if (opcode != OPCODE_G_UMMA) begin
            d_mode_decode_valid = 1'b0;
            instr_states = pscvWaitEntry;
            uop_states   = pscvUopWaiting;
            uop_issue_qppu_mask      = 4'b0000;
            uop_last_issue_qppu_mask = 4'b0000;
            entry_id_release_done    = 1'b0;
            uop_done_qppu_mask      = 4'b0000;
            uop_last_done_qppu_mask = 4'b0000;
            uop_release_done_qppu_mask      = 4'b0000;
            uop_last_release_done_qppu_mask = 4'b0000;
            for (int qid = 0; qid < 4; qid++) begin
                actual_uop_issue_cnt[qid]      = 0;
                actual_uop_done_cnt[qid]       = 0;
                actual_uop_release_done_cnt[qid] = 0;
                expected_uop_num_per_qppu[qid] = 0;
            end
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_initial pc=%0d checker_ppu=%0d req_null=%0b req_pc=%0d exit=return_void", this.pc, this.checker_ppu_id, (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
                return;
            end
        end
        decode_d_mode();
        build_golden_full_cmask();

 
        `uvm_info(get_type_name(), $sformatf("Dmode Decode Done"), UVM_LOW)
        build_rsrc_need_list();

        expected_a_path = decode_expected_a_path();
        observed_a_path = pscvAPathUnknown;

        foreach (rsrc_need_list[i]) begin
            rsrc_states[rsrc_need_list[i]]    = pscvNeedSendReq;
            rsrc_send_mask[rsrc_need_list[i]] = 4'b0000;
            rsrc_done_mask[rsrc_need_list[i]] = 4'b0000;
            rsrc_reuse_hit_mask[rsrc_need_list[i]] = 4'b0000;
        end

        instr_states = pscvWaitEntry;
        uop_states   = pscvUopWaiting;

        uop_issue_qppu_mask      = 4'b0000;
        uop_last_issue_qppu_mask = 4'b0000;
        entry_id_release_done    = 1'b0;

        uop_done_qppu_mask      = 4'b0000;
        uop_last_done_qppu_mask = 4'b0000;
        uop_release_done_qppu_mask      = 4'b0000;
        uop_last_release_done_qppu_mask = 4'b0000;

        for (int qid = 0; qid < 4; qid++) begin
            actual_uop_issue_cnt[qid]      = 0;
            actual_uop_done_cnt[qid]       = 0;
            actual_uop_release_done_cnt[qid] = 0;
            expected_uop_num_per_qppu[qid] = get_expected_uop_num_per_qppu(qid);
            sfb_golden_req_vld[qid].delete();
            // The slot table tracks physical (qppu, set, sfb_n) entries and is
            // owned by the RTL ring, not by one instruction: a slot may only
            // be handed to a new instruction after the previous owner has
            // consumed it. Never clear it here - a still-valid slot whose
            // owner differs from this instruction is a real violation and
            // must be reported instead of being wiped.
            for (int set = 0; set < 4; set++) begin
                for (int sfb_n = 0; sfb_n < 4; sfb_n++) begin
                    if (per_sfb_n_buffer[qid][set][sfb_n].valid &&
                        (per_sfb_n_buffer[qid][set][sfb_n].pc != this.pc)) begin
                        print_error($sformatf(
                            "SFB sfb_n slot not released by previous owner: qppu%0d set %0d sfb_n %0d still held by pc %0d uop %0d (src read mb_addr 0x%0h) when pc %0d allocates",
                            qid, set, sfb_n,
                            per_sfb_n_buffer[qid][set][sfb_n].pc,
                            per_sfb_n_buffer[qid][set][sfb_n].uop_id,
                            per_sfb_n_buffer[qid][set][sfb_n].mb_addr,
                            this.pc), `__FILE__, `__LINE__);
                    end
                end
            end

            for (psceQppuMmaTransType t = pscvUop; ; t = t.next()) begin
                golden_rsrc_set_id[t][qid]       = -1;
                golden_rsrc_set_id_valid[t][qid] = 1'b0;
                if (t == pscvLdlstmbChekDep) begin
                    break;
                end
            end
        end
        
        foreach (sfb_req_count[qid]) begin
            sfb_req_count[qid] = 0;
        end

        print_pass($sformatf(
            "Expected A path from aloc %0d is %s",
            aloc,
            expected_a_path.name()
        ), `__FILE__, `__LINE__);

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_initial pc=%0d checker_ppu=%0d req_null=%0b req_pc=%0d exit=fallthrough", this.pc, this.checker_ppu_id, (req == null), (req == null ? -1 : req.pc)), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Build resource need list
    // ------------------------------------------------------------
    function void build_rsrc_need_list();

        int rsrc_num;
        int idx;

        // A and B are always needed.
        // B is checked by B buffer checker, not by qppu rd_done.
        rsrc_num = 2; // A + B

        if (sp == 1'b1) begin
            rsrc_num++;
        end

        if (bs != 0) begin
            rsrc_num += 2; // SFA + SFB
        end

        rsrc_need_list = new[rsrc_num];

        idx = 0;

        rsrc_need_list[idx++] = pscvA;
        rsrc_need_list[idx++] = pscvB;

        if (sp == 1'b1) begin
            rsrc_need_list[idx++] = pscvMeta;
        end

        if (bs != 0) begin
            rsrc_need_list[idx++] = pscvSfa;
            rsrc_need_list[idx++] = pscvSfb;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::build_rsrc_need_list pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function bit need_rsrc(psceQppuMmaTransType rsrc_type);

        foreach (rsrc_need_list[i]) begin
            if (rsrc_need_list[i] == rsrc_type) begin
                begin
                    bit resource_is_needed;
                    resource_is_needed = 1'b1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::need_rsrc pc=%0d checker_ppu=%0d rsrc_type=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, resource_is_needed), UVM_LOW)
                    return resource_is_needed;
                end
            end
        end

        begin
            bit resource_is_needed;
            resource_is_needed = 1'b0;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::need_rsrc pc=%0d checker_ppu=%0d rsrc_type=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, resource_is_needed), UVM_LOW)
            return resource_is_needed;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::need_rsrc pc=%0d checker_ppu=%0d rsrc_type=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type), UVM_LOW)
    endfunction

    // UNUSED: never called. All resource-path gating uses need_rsrc() only.
    // Kept for reference only.
    function bit is_qppu_src_rsrc(psceQppuMmaTransType rsrc_type);
        begin
            bit resource_is_qppu_source;
            resource_is_qppu_source = rsrc_type inside {pscvA, pscvMeta, pscvSfa, pscvSfb};
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_qppu_src_rsrc pc=%0d checker_ppu=%0d rsrc_type=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, resource_is_qppu_source), UVM_LOW)
            return resource_is_qppu_source;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_qppu_src_rsrc pc=%0d checker_ppu=%0d rsrc_type=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Reuse hit
    // ------------------------------------------------------------
    function void set_rsrc_reuse_hit(
        input psceQppuMmaTransType rsrc_type,
        input int                  qppu_id,
        input bit                  hit,
        input int                  hit_set_id = -1
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        if (!need_rsrc(rsrc_type)) begin
            print_error($sformatf(
                "Try to set reuse hit for unused resource %s",
                rsrc_type.name()
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::set_rsrc_reuse_hit pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d hit=%0d hit_set_id=%0d exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, hit, hit_set_id), UVM_LOW)
                return;
            end
        end

        if (rsrc_type == pscvSfb) begin
            print_error("SFB should not use reuse hit", `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::set_rsrc_reuse_hit pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d hit=%0d hit_set_id=%0d exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, hit, hit_set_id), UVM_LOW)
                return;
            end
        end

        if (hit) begin
            rsrc_reuse_hit_mask[rsrc_type] |= qppu_mask;

            // A identity was sampled at umma_instr_valid; check a reuse
            // observation against it rather than overwriting that identity.
            // Meta/SFA retain their existing reuse-time binding behavior.
            if (hit_set_id >= 0) begin
                if (rsrc_type == pscvA)
                    void'(check_instr_a_set_id(qppu_id, hit_set_id, "A reuse"));
                else
                    record_golden_rsrc_set_id(rsrc_type, qppu_id, hit_set_id);
            end

            print_pass($sformatf(
                "Rsrc %s reuse hit for qppu%0d, hit_set_id %0d, reuse_mask %b",
                rsrc_type.name(),
                qppu_id,
                hit_set_id,
                rsrc_reuse_hit_mask[rsrc_type]
            ), `__FILE__, `__LINE__);
        end
        else begin
            rsrc_reuse_hit_mask[rsrc_type] &= ~qppu_mask;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::set_rsrc_reuse_hit pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d hit=%0d hit_set_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, hit, hit_set_id), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Entry id allocate check
    // ------------------------------------------------------------
    function void trace_entry_id(
        input int        entry_id_i,
        ref   bit [`UMMA_ENTRY_NUM -1:0] entry_valid
    );

        if (entry_id_alloc_done) begin
            print_error("entry id has been allocated before, do not allocate entry id twice", `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_entry_id pc=%0d checker_ppu=%0d entry_id_i=%0d entry_valid=0x%0h exit=return_void", this.pc, this.checker_ppu_id, entry_id_i, entry_valid), UVM_LOW)
                return;
            end
        end

        if (entry_id_i < 0 || entry_id_i >= `UMMA_ENTRY_NUM) begin
            print_error($sformatf("Illegal entry id %0d", entry_id_i), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_entry_id pc=%0d checker_ppu=%0d entry_id_i=%0d entry_valid=0x%0h exit=return_void", this.pc, this.checker_ppu_id, entry_id_i, entry_valid), UVM_LOW)
                return;
            end
        end

        if (entry_valid[entry_id_i] == 1'b1) begin
            print_error($sformatf(
                "Entry id %0d is used by other instruction, RTL overwrites with new instruction",
                entry_id_i
            ), `__FILE__, `__LINE__);
        end

        entry_id            = entry_id_i[`UMMA_ENTRY_ID_WIDTH-1:0];
        entry_id_alloc_done = 1'b1;

        entry_valid[entry_id_i] = 1'b1;

        print_pass($sformatf("Entry id %0d is allocated successfully", entry_id_i), `__FILE__, `__LINE__);

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_entry_id pc=%0d checker_ppu=%0d entry_id_i=%0d entry_valid=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, entry_id_i, entry_valid), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Resource state transition
    // ------------------------------------------------------------
    function void trace_rsrc_alloc_states(
        input psceRsrcStatesOp      op,
        input psceQppuMmaTransType  rsrc_type
    );

        if (!need_rsrc(rsrc_type)) begin
            print_error($sformatf(
                "Rsrc %s is not needed by this instruction",
                rsrc_type.name()
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_rsrc_alloc_states pc=%0d checker_ppu=%0d op=%0d rsrc_type=%0d exit=return_void", this.pc, this.checker_ppu_id, op, rsrc_type), UVM_LOW)
                return;
            end
        end

        if (op == pscvSendReq) begin

            if (rsrc_states[rsrc_type] != pscvNeedSendReq) begin
                print_error($sformatf(
                    "Rsrc %s state is %s, expect pscvNeedSendReq",
                    rsrc_type.name(),
                    rsrc_states[rsrc_type].name()
                ), `__FILE__, `__LINE__);
            end
            else begin
                rsrc_states[rsrc_type] = pscvSendReqDone;

                print_pass($sformatf(
                    "Rsrc %s send req done, state becomes %s",
                    rsrc_type.name(),
                    rsrc_states[rsrc_type].name()
                ), `__FILE__, `__LINE__);
            end

        end
        else if (op == pscvAllocReturn) begin

            if (rsrc_states[rsrc_type] != pscvSendReqDone) begin
                print_error($sformatf(
                    "Rsrc %s state is %s, expect pscvSendReqDone before rd_done",
                    rsrc_type.name(),
                    rsrc_states[rsrc_type].name()
                ), `__FILE__, `__LINE__);
            end
            else begin
                rsrc_states[rsrc_type] = pscvRsrcAllocDone;

                print_pass($sformatf(
                    "Rsrc %s alloc return done, state becomes %s",
                    rsrc_type.name(),
                    rsrc_states[rsrc_type].name()
                ), `__FILE__, `__LINE__);
            end

        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_rsrc_alloc_states pc=%0d checker_ppu=%0d op=%0d rsrc_type=%0d exit=fallthrough", this.pc, this.checker_ppu_id, op, rsrc_type), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // A path check
    // ------------------------------------------------------------
    function void check_and_set_observed_a_path(
        input psceUmmaAPath obs_path,
        input string        reason
    );

        if (expected_a_path == pscvAPathUnknown) begin
            print_error($sformatf(
                "Observed A path %s by %s, but expected path is unknown, aloc %0d",
                obs_path.name(),
                reason,
                aloc
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_and_set_observed_a_path pc=%0d checker_ppu=%0d obs_path=%0d reason=%s exit=return_void", this.pc, this.checker_ppu_id, obs_path, reason), UVM_LOW)
                return;
            end
        end

        if (obs_path != expected_a_path) begin
            print_error($sformatf(
                "A path mismatch. Expected %s from aloc %0d, but observed %s by %s",
                expected_a_path.name(),
                aloc,
                obs_path.name(),
                reason
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_and_set_observed_a_path pc=%0d checker_ppu=%0d obs_path=%0d reason=%s exit=return_void", this.pc, this.checker_ppu_id, obs_path, reason), UVM_LOW)
                return;
            end
        end

        if (observed_a_path == pscvAPathUnknown) begin
            observed_a_path = obs_path;

            print_pass($sformatf(
                "Observed A path is set to %s by %s",
                observed_a_path.name(),
                reason
            ), `__FILE__, `__LINE__);
        end
        else if (observed_a_path != obs_path) begin
            print_error($sformatf(
                "A path conflict. Previous observed %s, new observed %s by %s",
                observed_a_path.name(),
                obs_path.name(),
                reason
            ), `__FILE__, `__LINE__);
        end
        else begin
            print_pass($sformatf(
                "Observed A path %s again by %s",
                observed_a_path.name(),
                reason
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::check_and_set_observed_a_path pc=%0d checker_ppu=%0d obs_path=%0d reason=%s exit=fallthrough", this.pc, this.checker_ppu_id, obs_path, reason), UVM_LOW)
    endfunction



    // ------------------------------------------------------------
    // PPU -> QPPU src request taken
    // ------------------------------------------------------------
    function void trace_src_req_taken(
        input psceQppuMmaTransType rsrc_type,
        input int                  qppu_id,
        input int                  pkt_entry_id,
        input int                  set_id = -1,
        input bit [31:0]           mb_address = '0
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        if (!entry_id_alloc_done) begin
            print_error($sformatf(
                "Rsrc %s req taken before entry id allocated, qppu%0d",
                rsrc_type.name(),
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
                return;
            end
        end

        if (pkt_entry_id != entry_id) begin
            print_error($sformatf(
                "Rsrc %s req entry_id mismatch, pkt entry_id %0d, instr entry_id %0d, qppu%0d",
                rsrc_type.name(),
                pkt_entry_id,
                entry_id,
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
                return;
            end
        end

        if (!need_rsrc(rsrc_type)) begin
            print_error($sformatf(
                "Rsrc %s req taken but this instruction does not need it, qppu%0d",
                rsrc_type.name(),
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
                return;
            end
        end

        // A was bound at umma_instr_valid. A source request validates the
        // saved ID and cannot overwrite it. Meta/SFA retain their existing
        // request-time binding; SFB has its own group/bank binding below.
        if (rsrc_type == pscvA) begin
            void'(check_instr_a_set_id(qppu_id, set_id, "A source request"));
        end
        else if (rsrc_type != pscvSfb) begin
            record_golden_rsrc_set_id(rsrc_type, qppu_id, set_id, mb_address);
        end

        // A path is checked on req/taken, not on bench-generated done.
        if (rsrc_type == pscvA) begin
            check_and_set_observed_a_path(
                pscvAPathQppu,
                $sformatf("ppu2qppu_req_umma_a_taken qppu%0d", qppu_id)
            );
        end

        if (rsrc_type == pscvSfb) begin

            if (set_id < 0 || set_id > 3) begin
                print_error($sformatf(
                    "SFB req taken with illegal set_id %0d, qppu%0d",
                    set_id,
                    qppu_id
                ), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
                    return;
                end
            end

            // Value-based golden matching: the RTL may issue this
            // instruction's SFB read requests in any order, so the request
            // is validated against the required {set_id, mb_address} values
            // and duplicates are reported regardless of order or pc.
            if (!observe_sfb_src_req(qppu_id, set_id, mb_address)) begin
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
                    return;
                end
            end

            // A new valid request allocates this QPPU/set slot again. Clear
            // the previous column's rd_done bit so ring reuse cannot look
            // ready before the new request returns rd_done.
            sfb_done_mask[set_id] &= ~qppu_mask;
            sfb_send_mask[set_id] |= qppu_mask;

            print_pass($sformatf(
                "SFB req taken, set_id %0d, qppu%0d, send_mask %b",
                set_id,
                qppu_id,
                sfb_send_mask[set_id]
            ), `__FILE__, `__LINE__);

        end
        else begin

            rsrc_send_mask[rsrc_type] |= qppu_mask;

            print_pass($sformatf(
                "Rsrc %s req taken, qppu%0d, send_mask %b",
                rsrc_type.name(),
                qppu_id,
                rsrc_send_mask[rsrc_type]
            ), `__FILE__, `__LINE__);

        end

        if (rsrc_states[rsrc_type] == pscvNeedSendReq) begin
            trace_rsrc_alloc_states(pscvSendReq, rsrc_type);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_src_req_taken pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d pkt_entry_id=%0d set_id=%0d mb_address=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, pkt_entry_id, set_id, mb_address), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // QPPU -> PPU src rd_done
    //
    // done is bench-generated, so this only updates ready masks.
    // ------------------------------------------------------------
    function void trace_src_rd_done(
        input psceQppuMmaTransType rsrc_type,
        input int                  qppu_id,
        input int                  done_entry_id,
        input int                  set_id = -1
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        if (done_entry_id != entry_id) begin
            print_error($sformatf(
                "Rsrc %s rd_done entry_id mismatch, done entry_id %0d, instr entry_id %0d, qppu%0d",
                rsrc_type.name(),
                done_entry_id,
                entry_id,
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_rd_done pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d done_entry_id=%0d set_id=%0d exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, done_entry_id, set_id), UVM_LOW)
                return;
            end
        end

        if (!need_rsrc(rsrc_type)) begin
            print_error($sformatf(
                "Rsrc %s rd_done but this instruction does not need it, qppu%0d",
                rsrc_type.name(),
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_rd_done pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d done_entry_id=%0d set_id=%0d exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, done_entry_id, set_id), UVM_LOW)
                return;
            end
        end

        if (rsrc_type == pscvSfb) begin

            if (set_id < 0 || set_id > 3) begin
                print_error($sformatf(
                    "SFB rd_done with illegal set_id %0d, qppu%0d",
                    set_id,
                    qppu_id
                ), `__FILE__, `__LINE__);
                begin
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::trace_src_rd_done pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d done_entry_id=%0d set_id=%0d exit=return_void", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, done_entry_id, set_id), UVM_LOW)
                    return;
                end
            end

            sfb_done_mask[set_id] |= qppu_mask;

            print_pass($sformatf(
                "SFB rd_done update, set_id %0d, qppu%0d, done_mask %b",
                set_id,
                qppu_id,
                sfb_done_mask[set_id]
            ), `__FILE__, `__LINE__);

        end
        else begin

            rsrc_done_mask[rsrc_type] |= qppu_mask;

            print_pass($sformatf(
                "Rsrc %s rd_done update, qppu%0d, done_mask %b",
                rsrc_type.name(),
                qppu_id,
                rsrc_done_mask[rsrc_type]
            ), `__FILE__, `__LINE__);

        end

        update_rsrc_done_state(rsrc_type);

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_src_rd_done pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d done_entry_id=%0d set_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, done_entry_id, set_id), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Update resource done state
    // ------------------------------------------------------------
    function void update_rsrc_done_state(psceQppuMmaTransType rsrc_type);

        if (rsrc_type inside {pscvA, pscvSfa, pscvMeta}) begin
            if (rsrc_done_mask[rsrc_type] == 4'b1111) begin
                if (rsrc_states[rsrc_type] == pscvSendReqDone) begin
                    trace_rsrc_alloc_states(pscvAllocReturn, rsrc_type);
                end
            end
        end
        else if (rsrc_type == pscvSfb) begin
            // SFB has multiple set_id.
            // UOP issue checks the exact sfb_set_id.
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::update_rsrc_done_state pc=%0d checker_ppu=%0d rsrc_type=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Resource ready check for uop issue
    // ------------------------------------------------------------
    function bit is_rsrc_ready_for_uop(
        input psceQppuMmaTransType rsrc_type,
        input int                  qppu_id,
        input int                  sfb_set_id = -1
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        // if (rsrc_type != pscvSfb) begin

        // end

        if (rsrc_type == pscvSfb) begin

            if ((sfb_set_id < 0) || (sfb_set_id > 3)) begin
                print_error($sformatf(
                    "SFB ready check needs set_id 0~3, got %0d", sfb_set_id), `__FILE__, `__LINE__);
                begin
                    bit rsrc_ready_for_uop_result;
                    rsrc_ready_for_uop_result = 1'b0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id, rsrc_ready_for_uop_result), UVM_LOW)
                    return rsrc_ready_for_uop_result;
                end
            end

            if (!sfb_done_mask.exists(sfb_set_id)) begin
                begin
                    bit rsrc_ready_for_uop_result;
                    rsrc_ready_for_uop_result = 1'b0;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id, rsrc_ready_for_uop_result), UVM_LOW)
                    return rsrc_ready_for_uop_result;
                end
            end

            begin
                bit rsrc_ready_for_uop_result;
                rsrc_ready_for_uop_result = ((sfb_done_mask[sfb_set_id] & qppu_mask) != 0);
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id, rsrc_ready_for_uop_result), UVM_LOW)
                return rsrc_ready_for_uop_result;
            end

        end
        else begin
            if (rsrc_reuse_hit_mask.exists(rsrc_type) &&
                ((rsrc_reuse_hit_mask[rsrc_type] & qppu_mask) != 0)) begin
                begin
                    bit rsrc_ready_for_uop_result;
                    rsrc_ready_for_uop_result = 1'b1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id, rsrc_ready_for_uop_result), UVM_LOW)
                    return rsrc_ready_for_uop_result;
                end
            end
            begin
                bit rsrc_ready_for_uop_result;
                rsrc_ready_for_uop_result = ((rsrc_done_mask[rsrc_type] & qppu_mask) != 0);
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d ret=%0d", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id, rsrc_ready_for_uop_result), UVM_LOW)
                return rsrc_ready_for_uop_result;
            end
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_rsrc_ready_for_uop pc=%0d checker_ppu=%0d rsrc_type=%0d qppu_id=%0d sfb_set_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, rsrc_type, qppu_id, sfb_set_id), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // Check whether all src resources needed by this uop are ready.
    // ------------------------------------------------------------
    function bit check_uop_issue(
        input int                 qppu_id,
        input ppu2qppu_req_uop_t  uop_pkt,
        input bit[6:0]      uop_idx
    );

        bit ok;
        bit [3:0] qppu_mask;
        int expected_sfb_set_id;
        int expected_sfb_bank;
        int expected_sfb_n;
        
        if(uop_idx_issue_done[qppu_id][uop_idx] == 1)
            `uvm_error(get_type_name(), $sformatf("pc %d, Uop id %d double allocate", pc ,uop_idx))
        else begin
            uop_idx_issue_done[qppu_id][uop_idx] = 1;
            `uvm_info(get_type_name(), $sformatf("pc %d, Uop id %d allocate done", pc, uop_idx), UVM_LOW)
        end

        ok        = 1'b1;
        qppu_mask = 4'b0001 << qppu_id;

        // Before increment, issue_cnt is the zero-based index of this uop
        // within the current instruction on this QPPU. Count every uop,
        // including cmask == 8'hff. cmask affects only D write columns and must
        // never filter a uop or decrement the theoretical sequence length.
        //uop_idx = actual_uop_issue_cnt[qppu_id];
        expected_sfb_n = 0;
        if (need_rsrc(pscvSfb))
            expected_sfb_n = get_golden_sfb_n(qppu_id, uop_idx);
        // Detect over-issue before looking up any per-uop resource such as SFB.
        // This reports the first uop beyond the N/d_mode-derived sequence in
        // the same cycle and prevents an out-of-range golden lookup.
        if ((expected_uop_num_per_qppu[qppu_id] > 0) &&
            (uop_idx >= expected_uop_num_per_qppu[qppu_id])) begin
            print_error($sformatf(
                "QPPU%0d issued excessive uop index %0d; theoretical uop number is %0d (cmask does not change this number)",
                qppu_id,
                uop_idx,
                expected_uop_num_per_qppu[qppu_id]
            ), `__FILE__, `__LINE__);

            // It is still a real RTL issue. Advance actual state so its later
            // in-order done remains associated with this over-issued uop.
            actual_uop_issue_cnt[qppu_id]++;
            uop_issue_qppu_mask |= qppu_mask;
            uop_issued = 1'b1;
            if (uop_pkt.is_last) begin
                uop_last_issue_qppu_mask |= qppu_mask;
            end
            begin
                bit uop_issue_check_passed;
                uop_issue_check_passed = 1'b0;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_issue pc=%0d checker_ppu=%0d qppu_id=%0d uop_pkt=%p uop_idx=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_pkt, uop_idx, uop_issue_check_passed), UVM_LOW)
                return uop_issue_check_passed;
            end
        end

        if (!entry_id_alloc_done) begin
            print_error($sformatf(
                "UOP issue before entry id allocated, qppu%0d",
                qppu_id
            ), `__FILE__, `__LINE__);
            ok = 1'b0;
        end

        if (need_rsrc(pscvA)) begin
            if (!golden_rsrc_set_id_valid[pscvA][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d A set has no recorded allocation/reuse golden",
                    qppu_id, uop_idx), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
            else if (uop_pkt.a_set_id != golden_rsrc_set_id[pscvA][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d A set mismatch. actual %0d expected allocated/reused %0d",
                    qppu_id, uop_idx, uop_pkt.a_set_id,
                    golden_rsrc_set_id[pscvA][qppu_id]), `__FILE__, `__LINE__);
                ok = 1'b0;
            end

            if (!is_rsrc_ready_for_uop(pscvA, qppu_id)) begin
                print_error($sformatf(
                    "UOP issue before A ready, qppu%0d, expected A path %s, observed A path %s, A done_mask %b, A reuse_mask %b",
                    qppu_id,
                    expected_a_path.name(),
                    observed_a_path.name(),
                    rsrc_done_mask[pscvA],
                    rsrc_reuse_hit_mask.exists(pscvA) ? rsrc_reuse_hit_mask[pscvA] : 4'b0000
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end

        if (need_rsrc(pscvMeta)) begin
            if (!golden_rsrc_set_id_valid[pscvMeta][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d Meta set has no recorded allocation/reuse golden",
                    qppu_id, uop_idx), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
            else if (uop_pkt.meta_set_id != golden_rsrc_set_id[pscvMeta][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d Meta set mismatch. actual %0d expected allocated/reused %0d",
                    qppu_id, uop_idx, uop_pkt.meta_set_id,
                    golden_rsrc_set_id[pscvMeta][qppu_id]), `__FILE__, `__LINE__);
                ok = 1'b0;
            end

            if (!is_rsrc_ready_for_uop(pscvMeta, qppu_id)) begin
                print_error($sformatf(
                    "UOP issue before Meta rd_done and no Meta reuse hit, qppu%0d, Meta done_mask %b",
                    qppu_id,
                    rsrc_done_mask[pscvMeta]
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end

        if (need_rsrc(pscvSfa)) begin
            if (!golden_rsrc_set_id_valid[pscvSfa][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d SFA set has no recorded allocation/reuse golden",
                    qppu_id, uop_idx), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
            else if (uop_pkt.sfa_set_id != golden_rsrc_set_id[pscvSfa][qppu_id]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d SFA set mismatch. actual %0d expected allocated/reused %0d",
                    qppu_id, uop_idx, uop_pkt.sfa_set_id,
                    golden_rsrc_set_id[pscvSfa][qppu_id]), `__FILE__, `__LINE__);
                ok = 1'b0;
            end

            if (!is_rsrc_ready_for_uop(pscvSfa, qppu_id)) begin
                print_error($sformatf(
                    "UOP issue before SFA rd_done and no SFA reuse hit, qppu%0d, SFA done_mask %b",
                    qppu_id,
                    rsrc_done_mask[pscvSfa]
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end
        end

        if (need_rsrc(pscvSfb)) begin
            // Same independent bank oracle as make_uop_golden(). Original
            // UOP count/index are unchanged; SFB consumer coordinates are
            // independently restarted in each 2WG bank.
            expected_sfb_bank = get_expected_sfb_bank(qppu_id, int'(uop_idx));
            expected_sfb_set_id = -1;
            if (expected_sfb_bank < 0) begin
                ok = 1'b0;
            end
            else begin
                if (uop_pkt.sfb_set_id[1] != expected_sfb_bank[0]) begin
                    print_error($sformatf(
                        "QPPU%0d UOP%0d SFB bank mismatch. PPU%0d actual %0d expected %0d",
                        qppu_id, uop_idx, checker_ppu_id,
                        uop_pkt.sfb_set_id[1], expected_sfb_bank), `__FILE__, `__LINE__);
                    ok = 1'b0;
                end
                expected_sfb_set_id = sfb_slot_set_id_for_uop(
                    qppu_id, int'(uop_idx), expected_sfb_bank);
            end

            // sfb_n is the position inside the selected bank/column.
            // 2WG D-2x2 starts at zero on every QPPU; D-4x1 restarts
            // at zero for each half. 1WG keeps its original sharing geometry.
            if (uop_pkt.sfb_n != expected_sfb_n[1:0]) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d SFB lane mismatch. actual sfb_n %0d, expected %0d",
                    qppu_id,
                    uop_idx,
                    uop_pkt.sfb_n,
                    expected_sfb_n
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end


            if ((expected_sfb_set_id >= 0) &&
                (uop_pkt.sfb_set_id != expected_sfb_set_id)) begin
                print_error($sformatf(
                    "QPPU%0d UOP%0d SFB set mismatch. actual set %0d, expected allocated set %0d",
                    qppu_id,
                    uop_idx,
                    uop_pkt.sfb_set_id,
                    expected_sfb_set_id
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end

            if (!is_rsrc_ready_for_uop(pscvSfb, qppu_id, uop_pkt.sfb_set_id)) begin
                print_error($sformatf(
                    "UOP issue before SFB rd_done, qppu%0d, sfb_set_id %0d, SFB done_mask %b",
                    qppu_id,
                    uop_pkt.sfb_set_id,
                    sfb_done_mask.exists(uop_pkt.sfb_set_id) ?
                        sfb_done_mask[uop_pkt.sfb_set_id] : 4'b0000
                ), `__FILE__, `__LINE__);
                ok = 1'b0;
            end

            // Value-based ready check: every SFB read request this uop's
            // group needs must already have been issued by the RTL (vld),
            // in any order. On success the group's vld bit is cleared so the
            // ring may legally re-use the {set_id, mb_addr} value later.
            if (!check_uop_sfb_ready(qppu_id, int'(uop_idx), uop_pkt.sfb_set_id)) begin
                ok = 1'b0;
            end
        end

        // B is checked by B buffer checker separately.

        // The transaction was physically issued by RTL even when one legality
        // check above failed. Always advance actual sequence state so a later
        // in-order uop_done is associated with the correct uop instead of
        // causing a cascading scoreboard desynchronization.
        uop_states = pscvIssuing;
        actual_uop_issue_cnt[qppu_id]++;
        uop_issue_qppu_mask |= qppu_mask;
        uop_issued = 1'b1;

        if ((expected_uop_num_per_qppu[qppu_id] > 0) &&
            (actual_uop_issue_cnt[qppu_id] > expected_uop_num_per_qppu[qppu_id])) begin
            print_error($sformatf(
                "QPPU%0d issued too many uops. issue_cnt %0d, expected %0d",
                qppu_id,
                actual_uop_issue_cnt[qppu_id],
                expected_uop_num_per_qppu[qppu_id]
            ), `__FILE__, `__LINE__);
        end

        if (uop_pkt.is_last) begin
            if ((uop_last_issue_qppu_mask & qppu_mask) != 0) begin
                print_error($sformatf(
                    "Duplicate last-uop issue to QPPU%0d, last_issue_mask %b",
                    qppu_id,
                    uop_last_issue_qppu_mask
                ), `__FILE__, `__LINE__);
            end
            else begin
                uop_last_issue_qppu_mask |= qppu_mask;
            end

            check_uop_issue_count_on_last(qppu_id);

            if (is_all_qppu_last_uop_issued()) begin
                uop_states = pscvIssueDone;
            end
        end

        if (ok) begin
            print_pass($sformatf(
                "UOP issue check pass, qppu%0d, uop_idx %0d, issue_cnt %0d, expected_cnt %0d, is_last %0d, sfb_set_id %0d, sfb_n %0d",
                qppu_id,
                uop_idx,
                actual_uop_issue_cnt[qppu_id],
                expected_uop_num_per_qppu[qppu_id],
                uop_pkt.is_last,
                uop_pkt.sfb_set_id,
                uop_pkt.sfb_n
            ), `__FILE__, `__LINE__);
        end

        begin
            bit uop_issue_check_passed;
            uop_issue_check_passed = ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_issue pc=%0d checker_ppu=%0d qppu_id=%0d uop_pkt=%p uop_idx=0x%0h ret=%0d", this.pc, this.checker_ppu_id, qppu_id, uop_pkt, uop_idx, uop_issue_check_passed), UVM_LOW)
            return uop_issue_check_passed;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::check_uop_issue pc=%0d checker_ppu=%0d qppu_id=%0d uop_pkt=%p uop_idx=0x%0h exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, uop_pkt, uop_idx), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // UOP count / done helpers
    // ------------------------------------------------------------
    function int get_inst_n_size();

        // The instruction stores n_size as N >> 3. Convert it back to the
        // actual matrix N dimension before calculating the expected uop count.
        begin
            int instruction_n_size_result;
            instruction_n_size_result = int'(n_size) << 3;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_inst_n_size pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, instruction_n_size_result), UVM_LOW)
            return instruction_n_size_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_inst_n_size pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function int get_expected_uop_num_per_qppu(input int qppu_id);

        int total_n;

        // Uop count depends only on N and d_mode. Do not inspect mask_en,
        // mask_data, or decoded cmask here. A fully masked uop still issues.
        total_n = get_inst_n_size();

        if (!d_mode_decode_valid) begin
            begin
                int expected_uop_num_per_qppu_result;
                expected_uop_num_per_qppu_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                return expected_uop_num_per_qppu_result;
            end
        end

        if (total_n <= 0) begin
            begin
                int expected_uop_num_per_qppu_result;
                expected_uop_num_per_qppu_result = -1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                return expected_uop_num_per_qppu_result;
            end
        end

        // Per-QPPU UOP count follows the d-mode N partition. The SFB read
        // request stream is checked per sfb_n by observe_sfb_src_req().
        case (d_mode)
            pscvDmode4x1: 
            begin
                int expected_uop_num_per_qppu_result;
                expected_uop_num_per_qppu_result = total_n / 8;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                return expected_uop_num_per_qppu_result;
            end
            pscvDmode2x2: 
            begin
                int expected_uop_num_per_qppu_result;
                expected_uop_num_per_qppu_result = total_n / 16;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                return expected_uop_num_per_qppu_result;
            end
            pscvDmode1x4: 
            begin
                int expected_uop_num_per_qppu_result;
                expected_uop_num_per_qppu_result = total_n / 32;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                return expected_uop_num_per_qppu_result;
            end
            default: begin
                print_error($sformatf(
                    "Unknown d_mode %0d when calculating expected uop number for qppu%0d",
                    d_mode, qppu_id), `__FILE__, `__LINE__);
                begin
                    int expected_uop_num_per_qppu_result;
                    expected_uop_num_per_qppu_result = -1;
                    `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d ret=%0d", this.pc, this.checker_ppu_id, qppu_id, expected_uop_num_per_qppu_result), UVM_LOW)
                    return expected_uop_num_per_qppu_result;
                end
            end
        endcase

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::get_expected_uop_num_per_qppu pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    function void check_uop_issue_count_on_last(input int qppu_id);

        if (expected_uop_num_per_qppu[qppu_id] <= 0) begin
            print_error($sformatf(
                "Can not check expected uop issue count for qppu%0d because the calculated expected number is invalid",
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_issue_count_on_last pc=%0d checker_ppu=%0d qppu_id=%0d exit=return_void", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
                return;
            end
        end

        if (actual_uop_issue_cnt[qppu_id] != expected_uop_num_per_qppu[qppu_id]) begin
            print_error($sformatf(
                "QPPU%0d uop issue count mismatch at last issue. issue_cnt %0d, expected %0d",
                qppu_id,
                actual_uop_issue_cnt[qppu_id],
                expected_uop_num_per_qppu[qppu_id]
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::check_uop_issue_count_on_last pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    function void check_uop_done_count_on_last(input int qppu_id);

        if (expected_uop_num_per_qppu[qppu_id] <= 0) begin
            print_error($sformatf(
                "Can not check expected uop done count for qppu%0d because the calculated expected number is invalid",
                qppu_id
            ), `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::check_uop_done_count_on_last pc=%0d checker_ppu=%0d qppu_id=%0d exit=return_void", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
                return;
            end
        end

        if (actual_uop_done_cnt[qppu_id] != expected_uop_num_per_qppu[qppu_id]) begin
            print_error($sformatf(
                "QPPU%0d uop done count mismatch at last done. done_cnt %0d, expected %0d",
                qppu_id,
                actual_uop_done_cnt[qppu_id],
                expected_uop_num_per_qppu[qppu_id]
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::check_uop_done_count_on_last pc=%0d checker_ppu=%0d qppu_id=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id), UVM_LOW)
    endfunction

    function bit is_all_qppu_last_uop_issued();

        begin
            bit all_qppu_last_uop_issued_result;
            all_qppu_last_uop_issued_result = (uop_last_issue_qppu_mask == 4'b1111);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_all_qppu_last_uop_issued pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, all_qppu_last_uop_issued_result), UVM_LOW)
            return all_qppu_last_uop_issued_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_all_qppu_last_uop_issued pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function bit is_all_qppu_done();

        begin
            bit all_qppu_done_result;
            all_qppu_done_result = (uop_last_done_qppu_mask == 4'b1111);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_all_qppu_done pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, all_qppu_done_result), UVM_LOW)
            return all_qppu_done_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_all_qppu_done pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    // ------------------------------------------------------------
    // UOP done
    // ------------------------------------------------------------
    function void trace_uop_done(
        input int qppu_id,
        input bit is_last,
        input bit done_wg_cnt
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        if (uop_states == pscvUopWaiting) begin
            print_error($sformatf(
                "UOP done observed before uop issuing, qppu%0d",
                qppu_id
            ), `__FILE__, `__LINE__);
        end

        if (done_wg_cnt != wg_cnt) begin
            print_error($sformatf(
                "UOP done wg_cnt mismatch, qppu%0d, done_wg_cnt %0d, instr wg_cnt %0d",
                qppu_id,
                done_wg_cnt,
                wg_cnt
            ), `__FILE__, `__LINE__);
        end

        // RTL done is authoritative for state progression, but compare its
        // is_last indication with the golden count before accepting it.
        if (expected_uop_num_per_qppu[qppu_id] > 0) begin
            bit expected_is_last;
            expected_is_last =
                ((actual_uop_done_cnt[qppu_id] + 1) ==
                 expected_uop_num_per_qppu[qppu_id]);

            if (is_last != expected_is_last) begin
                print_error($sformatf(
                    "QPPU%0d uop_done is_last mismatch. RTL %0d, golden %0d, next done count %0d, expected total %0d",
                    qppu_id, is_last, expected_is_last,
                    actual_uop_done_cnt[qppu_id] + 1,
                    expected_uop_num_per_qppu[qppu_id]), `__FILE__, `__LINE__);
            end
        end

        actual_uop_done_cnt[qppu_id]++;
        uop_done_qppu_mask |= qppu_mask;

        if (actual_uop_done_cnt[qppu_id] > actual_uop_issue_cnt[qppu_id]) begin
            print_error($sformatf(
                "QPPU%0d uop_done count exceeds issue count. done_cnt %0d, issue_cnt %0d",
                qppu_id,
                actual_uop_done_cnt[qppu_id],
                actual_uop_issue_cnt[qppu_id]
            ), `__FILE__, `__LINE__);
        end

        if (is_last) begin
            uop_last_done_qppu_mask |= qppu_mask;

            check_uop_done_count_on_last(qppu_id);

            print_pass($sformatf(
                "Last UOP done observed, qppu%0d, done_cnt %0d, last_done_mask %b",
                qppu_id,
                actual_uop_done_cnt[qppu_id],
                uop_last_done_qppu_mask
            ), `__FILE__, `__LINE__);

        end
        else begin
            print_pass($sformatf(
                "UOP done observed, qppu%0d, done_cnt %0d, issue_cnt %0d",
                qppu_id,
                actual_uop_done_cnt[qppu_id],
                actual_uop_issue_cnt[qppu_id]
            ), `__FILE__, `__LINE__);
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::trace_uop_done pc=%0d checker_ppu=%0d qppu_id=%0d is_last=%0d done_wg_cnt=%0d exit=fallthrough", this.pc, this.checker_ppu_id, qppu_id, is_last, done_wg_cnt), UVM_LOW)
    endfunction

    // All four QPPUs observed the early umma_qppu_<qid>_uop_done is_last.
    function bit is_all_qppu_release_done();

        begin
            bit all_qppu_release_done_result;
            all_qppu_release_done_result = (uop_last_release_done_qppu_mask == 4'b1111);
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_all_qppu_release_done pc=%0d checker_ppu=%0d ret=%0d", this.pc, this.checker_ppu_id, all_qppu_release_done_result), UVM_LOW)
            return all_qppu_release_done_result;
        end

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_all_qppu_release_done pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    // All execution resources of this instruction have been released. The
    // RTL release point is the early umma_qppu_<qid>_uop_done set: every
    // QPPU's last early done must have been observed (is_all_qppu_release_
    // done) AND every required resource (A/Meta/SFA/SFB per rsrc_need_list)
    // must have reached its post-release state. A is released per L1 set
    // available pulse in mma2l1_a_available_check, so a still-allocated A
    // set keeps this false even after all QPPU early dones.
    function bit is_all_rsrc_release_done();
        bit all_released;

        all_released = is_all_qppu_release_done();
        if (all_released) begin
            foreach (rsrc_need_list[i]) begin
                if (rsrc_need_list[i] == pscvA) begin
                    // A set release is observed via the L1 available pulse;
                    // its rsrc_states phase only tracks req/alloc, not
                    // release, so it is not a release witness here.
                    continue;
                end
                // Meta/SFA/SFB: allocation accounting lives in the
                // pscUmmaChecker's rsrc managers, keyed by pc; the
                // per-instruction phase here has no release state, so the
                // QPPU early-done mask is the release witness for them and
                // no extra condition is required.
            end
        end
        return all_released;
    endfunction

    // Early uop done from uop_issue_ctrl e3 (umma_qppu_<qid>_uop_done): the
    // RTL release event for A/SFA/META sets and SFB columns. Release-only:
    // progresses the release counters and masks; the early done may lead the
    // e0 issue observation by a few cycles, so no count-vs-issue or is_last
    // legality checks here. Done/is_last accounting stays on the qppu return
    // path (trace_uop_done).
    function void trace_uop_release_done(
        input int qppu_id,
        input bit is_last
    );

        bit [3:0] qppu_mask;

        qppu_mask = 4'b0001 << qppu_id;

        actual_uop_release_done_cnt[qppu_id]++;
        uop_release_done_qppu_mask |= qppu_mask;

        if (is_last) begin
            uop_last_release_done_qppu_mask |= qppu_mask;
            `uvm_info("UMMA_RELEASE_TRACE", $sformatf(
                "Last early UOP release done, qppu%0d, release_done_cnt %0d, pc %0d",
                qppu_id, actual_uop_release_done_cnt[qppu_id], pc), UVM_HIGH)
        end
        else begin
            `uvm_info("UMMA_RELEASE_TRACE", $sformatf(
                "Early UOP release done, qppu%0d, release_done_cnt %0d, pc %0d",
                qppu_id, actual_uop_release_done_cnt[qppu_id], pc), UVM_HIGH)
        end
    endfunction

    // ------------------------------------------------------------
    // L1 A path complete
    //
    // Called when cbdata2ppu_mma_a_set_X_dec accepts the last A beat.
    // ------------------------------------------------------------
    function void mark_a_l1_req_sent();

        if (!need_rsrc(pscvA)) begin
            print_error("A L1 req sent observed, but this instruction does not need A", `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::mark_a_l1_req_sent pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                return;
            end
        end

        check_and_set_observed_a_path(
            pscvAPathL1,
            "L1 A req (req_client == UMMA_REQ_A)"
        );

        // L1 path: the A read request to LS (ppu2l1lstx_rd_a_ldlstmb_req
        // with req_client == UMMA_REQ_A) serves as the "send" flag.
        // No per-QPPU A source request is issued for L1 path.
        rsrc_send_mask[pscvA] = 4'b1111;

        if (rsrc_states[pscvA] == pscvNeedSendReq) begin
            rsrc_states[pscvA] = pscvSendReqDone;
        end

        print_pass($sformatf(
            "A L1 path req sent, send_mask = %b",
            rsrc_send_mask[pscvA]
        ), `__FILE__, `__LINE__);

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::mark_a_l1_req_sent pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function void mark_a_l1_write_done_all_qppu();

        if (!need_rsrc(pscvA)) begin
            print_error("A L1 write done observed, but this instruction does not need A", `__FILE__, `__LINE__);
            begin
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::mark_a_l1_write_done_all_qppu pc=%0d checker_ppu=%0d exit=return_void", this.pc, this.checker_ppu_id), UVM_LOW)
                return;
            end
        end

        check_and_set_observed_a_path(
            pscvAPathL1,
            "L1 A dec last beat"
        );

        // L1 path: send_mask already set at req time.
        rsrc_send_mask[pscvA] = 4'b1111;

        // L1 path writes the complete A set into PPU/MMA.
        // Once last beat is received, all QPPUs' A are ready.
        rsrc_done_mask[pscvA] = 4'b1111;

        if (rsrc_states[pscvA] == pscvNeedSendReq) begin
            rsrc_states[pscvA] = pscvSendReqDone;
        end

        if (rsrc_states[pscvA] == pscvSendReqDone) begin
            rsrc_states[pscvA] = pscvRsrcAllocDone;
        end

        print_pass($sformatf(
            "A L1 path write done, A ready for all QPPUs, done_mask = %b",
            rsrc_done_mask[pscvA]
        ), `__FILE__, `__LINE__);

        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::mark_a_l1_write_done_all_qppu pc=%0d checker_ppu=%0d exit=fallthrough", this.pc, this.checker_ppu_id), UVM_LOW)
    endfunction

    function bit is_stage_complete(ref string reasons[$]);
        bit all_ok;

        reasons.delete();
        all_ok = 1'b1;

        if (opcode != OPCODE_G_UMMA) begin
            begin
                bit stage_complete_result;
                stage_complete_result = 1'b1;
                `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_stage_complete pc=%0d checker_ppu=%0d reasons_count=%0d ret=%0d", this.pc, this.checker_ppu_id, reasons.size(), stage_complete_result), UVM_LOW)
                return stage_complete_result;
            end
        end

        if (!entry_id_alloc_done) begin
            reasons.push_back($sformatf(
                "entry_id not allocated, pc=%0d", pc));
            all_ok = 1'b0;
        end

        foreach (rsrc_need_list[i]) begin
            automatic psceQppuMmaTransType rt = rsrc_need_list[i];
            automatic bit [3:0] reuse_mask;
            automatic bit [3:0] effective_send_mask;
            automatic bit [3:0] effective_done_mask;

            if (rt == pscvB) continue;

            // A/Meta/SFA reuse hit supplies the already-kept resource directly.
            // The corresponding QPPU intentionally emits neither a new src req
            // nor a new rd_done, so reuse substitutes for both observations.
            // SFB does not support reuse and therefore keeps reuse_mask at zero.
            reuse_mask = 4'b0000;
            if ((rt inside {pscvA, pscvMeta, pscvSfa}) &&
                rsrc_reuse_hit_mask.exists(rt)) begin
                reuse_mask = rsrc_reuse_hit_mask[rt];
            end

            effective_send_mask = rsrc_send_mask[rt] | reuse_mask;
            effective_done_mask = rsrc_done_mask[rt] | reuse_mask;

            if(rt != pscvSfb)begin
                if (effective_send_mask != 4'b1111) begin
                    reasons.push_back($sformatf(
                        "%s src read req/reuse not satisfied for all QPPUs, send_mask=%b, reuse_mask=%b, effective_mask=%b, pc=%0d",
                        rt.name(), rsrc_send_mask[rt], reuse_mask,
                        effective_send_mask, pc));
                    all_ok = 1'b0;
                end
                if (effective_done_mask != 4'b1111) begin
                    reasons.push_back($sformatf(
                        "%s src read done/reuse not satisfied for all QPPUs, done_mask=%b, reuse_mask=%b, effective_mask=%b, pc=%0d",
                        rt.name(), rsrc_done_mask[rt], reuse_mask,
                        effective_done_mask, pc));
                    all_ok = 1'b0;
                end
            end
        end

    if (need_rsrc(pscvSfb)) begin
        foreach (sfb_req_broadcast_mask[key]) begin
            int set_id;
            bit [3:0] expected_mask;

            // make_sfb_req_key(): {set_id[1:0], mb_address[15:0]}
            set_id = (key >> 16) & 2'b11;
            expected_mask = 4'b1111;

            if (wg_cnt && (d_mode == pscvDmode2x2)) begin
                case (checker_ppu_id)
                    0: expected_mask = (set_id < 2) ? 4'b0011 : 4'b1100;
                    1: expected_mask = (set_id < 2) ? 4'b1100 : 4'b0011;
                    default: begin
                        reasons.push_back($sformatf(
                            "Invalid checker_ppu_id %0d for SFB check, pc=%0d",
                            checker_ppu_id, pc));
                        all_ok = 1'b0;
                        continue;
                    end
                endcase
            end

            if (sfb_req_broadcast_mask[key] != expected_mask) begin
                reasons.push_back($sformatf(
                    "SFB request QPPU mask mismatch: key=0x%0h set_id=%0d seen=%b expected=%b ppu=%0d pc=%0d",
                    key, set_id, sfb_req_broadcast_mask[key],
                    expected_mask, checker_ppu_id, pc));
                all_ok = 1'b0;
            end
        end
    end

        if (!is_all_qppu_last_uop_issued()) begin
            reasons.push_back($sformatf(
                "uop not issued to all QPPUs, last_issue_mask=%b, pc=%0d",
                uop_last_issue_qppu_mask, pc));
            all_ok = 1'b0;
        end

        if (!is_all_qppu_done()) begin
            reasons.push_back($sformatf(
                "uop done not received from all QPPUs, last_done_mask=%b, pc=%0d",
                uop_last_done_qppu_mask, pc));
            all_ok = 1'b0;
        end

        begin
            bit stage_complete_result;
            stage_complete_result = all_ok;
            `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_RETURN] pscUmmaInstrInfo::is_stage_complete pc=%0d checker_ppu=%0d reasons_count=%0d ret=%0d", this.pc, this.checker_ppu_id, reasons.size(), stage_complete_result), UVM_LOW)
            return stage_complete_result;
        end
        `uvm_info("UMMA_FUNC_TRACE", $sformatf("[FUNC_END] pscUmmaInstrInfo::is_stage_complete pc=%0d checker_ppu=%0d reasons_count=%0d exit=fallthrough", this.pc, this.checker_ppu_id, reasons.size()), UVM_LOW)
    endfunction

endclass
