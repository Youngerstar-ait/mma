######################################################
## Verbose Control
######################################################
V ?= 0
VERBOSE ?= $V
at       = $(if $(filter 0,$(VERBOSE)),@echo "$(MAKELEVEL) [ MAKE BENCH PPUS_CTRL] $@";)
MAKEFLAGS += --no-print-directory

# VCS filelist discovery shares simv/csrc/vcs.comp.log between targets.
# Keep the existing all/clean order safe even when invoked with make -j.
.NOTPARALLEL:

RELEASE = 0
###################################################################################################

#-----------------------------------------------------------------------------
# Coverage-domain / top_define selection
# Always compile top_define.svh; replace its contents before filelist discovery.
# Keep the source templates intact so switching domains is repeatable.
# bv make              -> top_define_all.svh
# bv make ppusctrl     -> ppusctrl_topdefine.svh
# bv make ppu_mma      -> ppumma_topdefine.svh
# bv make mma_ctrl_top -> mmactrltop_topdefine.svh
#-----------------------------------------------------------------------------
TOPDEF_INC_DIR := $(AQARCH)/bench/block/ppu/ppus_ctrl/tb/inc
TOP_DEFINE := $(TOPDEF_INC_DIR)/top_define.svh
TOPDEF_GOALS := $(filter ppusctrl ppu_mma mma_ctrl_top,$(MAKECMDGOALS))

ifneq ($(word 2,$(TOPDEF_GOALS)),)
    $(error Select only one coverage domain: $(TOPDEF_GOALS))
endif

ifeq ($(TOPDEF_GOALS),ppusctrl)
    TOPDEF_SOURCE := $(TOPDEF_INC_DIR)/ppusctrl_topdefine.svh
else ifeq ($(TOPDEF_GOALS),ppu_mma)
    TOPDEF_SOURCE := $(TOPDEF_INC_DIR)/ppumma_topdefine.svh
else ifeq ($(TOPDEF_GOALS),mma_ctrl_top)
    TOPDEF_SOURCE := $(TOPDEF_INC_DIR)/mmactrltop_topdefine.svh
else
    TOPDEF_SOURCE := $(TOPDEF_INC_DIR)/top_define_all.svh
endif

.DEFAULT_GOAL := all

###################################################################################################

# TODO: modify the top file
TOP_FILE_0 = gc_ppu_share_control.sv
TOP_FILE_1 = gc_ppu_mma_ctrl.sv

CHIP_CONFIG = \
    -I $(AQARCH)/tools/python/cmodel_wrap/build/linux2/perl

# Script classification root (see script/README):
#   script/ppusctrl     - ppus_ctrl cbctrl-flow specific generators
#   script/umma_ctrl    - umma_ctrl (dut_mma mode) specific generators
#   script/umma_ctrl_top- dppu mma + 2ppu mma (dut_dppu_2ppu) generators
#   script/common       - ISA/opcode/pack/unpack shared generators + PM modules
SIM_SCRIPT_DIR = $(AQARCH)/bench/block/ppu/src/seaeagle/ppus_ctrl/sim/script
SIM_SCRIPT_COMMON_DIR = $(SIM_SCRIPT_DIR)/common
# List derivation helper: reads a generated tdef once and writes every group list.
GEN_TEST_LISTS = $(SIM_SCRIPT_DIR)/gen_test_lists.pl

ifeq ($(RELEASE), 1)
    CHIP_INC_DIR = $(AQARCH)/chip/run_dir/inc
    TOP_FILE_0_LOC = $(AQARCH)/chip/run_dir/$(TOP_FILE_0)
	TOP_FILE_1_LOC = $(AQARCH)/chip/run_dir/$(TOP_FILE_1)
    DIRS = $(AQARCH)/chip/run_dir
    DIRS += $(AQARCH)/chip/run_dir/rams
else
    CHIP_INC_DIR = $(AQARCH)/chip/inc
    CHIP_PPU_DIR = $(AQARCH)/chip/ppu
    TOP_FILE_0_LOC = $(AQARCH)/chip/ppu/$(TOP_FILE_0)
	TOP_FILE_1_LOC = $(AQARCH)/chip/tensor/$(TOP_FILE_1)
    DIRS = $(subst run_dir,,$(subst ,,$(wildcard $(AQARCH)/chip/*)))
endif

library = -y $(dir)
directorys = $(foreach dir,$(DIRS),$(library))
bench_dir = $(AQARCH)/bench/block/ppu/ppus_ctrl
vec_define_dir = $(AQARCH)/bench/define/vec_cnt_define
src_define_dir = $(AQARCH)/bench/define/instr_src_type_constraint
asm_define_dir = $(AQARCH)/bench/lib/asm/base


CHIP_SHCTRL_DIR=$(AQARCH)/chip/shctrl
CHIP_SHMISC_DIR=$(AQARCH)/chip/shmisc
CHIP_MISC_DIR=$(AQARCH)/chip/misc
CHIP_COM_DIR=$(AQARCH)/chip/common
CHIP_INC_DIR=$(AQARCH)/chip/inc
CHIP_DPPU_DIR=$(AQARCH)/chip/dppu
CHIP_L1D_DIR=$(AQARCH)/chip/l1d
CHIP_PPU_DIR=$(AQARCH)/chip/ppu
CHIP_TC_DIR=$(AQARCH)/chip/tensor
CHIP_QPPU_DIR=$(AQARCH)/chip/qppu

chip_dir = $(subst /,\/,${AQARCH})\/chip
# Keep model ISA and RTL ISA as separate inputs.
RTL_ISA_SOURCE ?= $(CHIP_INC_DIR)/isa_instruction_definition.svh
RTL_ISA_LOCAL := isa_instruction_definition.svh
INSTR_WORD_LIST = $(RTL_ISA_LOCAL)

# TODO: 1. if there has some stub files, need to add them in ../filelist/stub
# TODO: and make sure the file name is same as original RTL file
# TODO: 2. modify the path of TOP file
DUT_0_CONFIG = \
    +incdir+$(CHIP_INC_DIR) \
    +incdir+../top \
    +incdir+../inc \
    +incdir+$(AQARCH)/bench/uvm_standalone/common \
    +incdir+$(AQARCH)/bench/define \
    $(AQARCH)/bench/define/ipDefines.svh \
    +incdir+$(AQARCH)/chip/ppu \
    +incdir+$(AQARCH)/chip/ppu/inc \
    +incdir+$(OVL_PATH) \
    -y $(OVL_PATH) \
    +libext+.v+.sv+.vlib+.svh \
    -y ../filelist/stub/ \
    $(directorys) \
    $(TOP_FILE_0_LOC)

DUT_1_CONFIG = \
    +incdir+$(CHIP_INC_DIR) \
    +incdir+../top \
    +incdir+../inc \
    +incdir+$(AQARCH)/bench/uvm_standalone/common \
    +incdir+$(AQARCH)/bench/define \
    $(AQARCH)/bench/define/ipDefines.svh \
    +incdir+$(AQARCH)/chip/tensor \
    +incdir+$(AQARCH)/chip/ppu/ \
    +incdir+$(OVL_PATH) \
    -y $(OVL_PATH) \
    +libext+.v+.sv+.vlib+.svh \
    -y ../filelist/stub/ \
    $(directorys) \
    $(TOP_FILE_1_LOC)


SKIP_TDEF ?= 0
SKIP_UMMA_TDEF ?= 0
SKIP_TOP_TDEF ?= 0
.PHONY: all
ifeq ($(SKIP_TDEF),1)
    all: clean opcode psc_filelist mma_filelist plusargs instr_word cbctrl2cbdata decode_golden decode_vec_cnt src_cnt_decode cbdata2mma ppu2qppumma  l12mma gen_chip_define
else ifeq ($(SKIP_UMMA_TDEF),1)
    all: clean opcode psc_filelist mma_filelist plusargs instr_word cbctrl2cbdata decode_golden decode_vec_cnt src_cnt_decode  cbdata2mma ppu2qppumma  l12mma  gen_chip_define tdef
else ifeq ($(SKIP_TOP_TDEF),1)
    all: clean opcode psc_filelist mma_filelist plusargs instr_word cbctrl2cbdata decode_golden decode_vec_cnt src_cnt_decode cbdata2mma ppu2qppumma  l12mma  gen_chip_define tdef umma_tdef
else
    all: clean opcode psc_filelist mma_filelist plusargs instr_word cbctrl2cbdata decode_golden decode_vec_cnt src_cnt_decode  cbdata2mma ppu2qppumma  l12mma  gen_chip_define tdef umma_tdef umma_ctrl_top_tdef
endif

# Full common bench build, followed by the selected test domain.
# umma_ctrl_top.tdef includes umma_ctrl.tdef for its inherited base tests;
# its existing dependency also generates the single-PPU UMMA lists.
.PHONY: common_build ppusctrl ppu_mma mma_ctrl_top
common_build: clean opcode psc_filelist mma_filelist plusargs instr_word cbctrl2cbdata decode_golden decode_vec_cnt src_cnt_decode cbdata2mma ppu2qppumma l12mma gen_chip_define

ppusctrl: common_build tdef
ppu_mma: common_build umma_tdef
mma_ctrl_top: common_build umma_ctrl_top_tdef

.PHONY: clean
clean:
	$(at) rm -rf ../filelist/list_dut_ppus_ctrl.f
	@rm -rf ../tb/psc_env/psc_plusargs.sv
	@rm -rf ../../dpi/libdpi.*
	@rm -rf ../../dpi/irun
	@rm -rf ../../dpi/vcs

.PHONY: select_top_define
select_top_define:
	$(at) test -r "$(TOPDEF_SOURCE)" || { echo "ERROR: missing $(TOPDEF_SOURCE)" >&2; exit 1; }
	@cp "$(TOPDEF_SOURCE)" "$(TOP_DEFINE).tmp" && mv -f "$(TOP_DEFINE).tmp" "$(TOP_DEFINE)"
	@echo "TOP_DEFINE: $(TOPDEF_SOURCE) -> $(TOP_DEFINE)"

.PHONY: psc_filelist
psc_filelist: select_top_define
	$(at) rm -rf simv.daidir simv csrc vcs.comp.log vcs.comp.log
	@vcs -full64 +vcs+lic+wait -sverilog -timescale=1ns/1ps $(DUT_0_CONFIG) -l vcs.comp.log >/dev/null
	@echo $(AQARCH)/bench/define/ipDefines.svh                        >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(TOP_DEFINE)                                               >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(OVL_PATH)                                                             >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(CHIP_INC_DIR)                                                         >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(CHIP_PPU_DIR)                                                         >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(TOP_FILE_0_LOC)                                                                 >> ../filelist/list_dut_ppus_ctrl.f
	@grep "Parsing library directory file" vcs.comp.log | sed 's/.*'\''\(.*\)'\''.*/\1/' >> ../filelist/list_dut_ppus_ctrl.f
	@rm -rf simv.daidir simv csrc

.PHONY: mma_filelist
mma_filelist: select_top_define
	$(at) rm -rf simv.daidir simv csrc vcs.comp.log vcs.comp.log
	@vcs -full64 +vcs+lic+wait -sverilog -timescale=1ns/1ps $(DUT_1_CONFIG) -l vcs.comp.log >/dev/null
	@echo $(AQARCH)/bench/define/ipDefines.svh                        >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(TOP_DEFINE)                                               >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(OVL_PATH)                                                             >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(CHIP_INC_DIR)                                                         >> ../filelist/list_dut_ppus_ctrl.f
	@echo +incdir+$(CHIP_TC_DIR)                                                         >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(TOP_FILE_1_LOC)                                                                 >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(CHIP_TC_DIR)/gc_dppu_mma_ctrl.sv                                          >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(CHIP_TC_DIR)/gc_dppu_mma_ctrl_flop_in.sv                                  >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(CHIP_TC_DIR)/gc_dppu_mma_ctrl_mb_manager.sv                               >> ../filelist/list_dut_ppus_ctrl.f
	@echo $(CHIP_TC_DIR)/gc_dppu_mma_ctrl_mb_ldone.v                                   >> ../filelist/list_dut_ppus_ctrl.f
	@grep "Parsing library directory file" vcs.comp.log | sed 's/.*'\''\(.*\)'\''.*/\1/' >> ../filelist/list_dut_ppus_ctrl.f
	@rm -rf simv.daidir simv csrc


.PHONY: plusargs
plusargs:
	$(at)
	@cd $(AQARCH)/bench/block/ppu/ppus_ctrl/tb/psc_env && \
	rm -f psc_plusargs.sv &&\
	perl $(CHIP_CONFIG) gen_psc_plusargs.pl > psc_plusargs.sv

.PHONY: isa_source
isa_source:
	$(at) test -r "$(RTL_ISA_SOURCE)"
	@cp "$(RTL_ISA_SOURCE)" "$(RTL_ISA_LOCAL).tmp" && \
	mv -f "$(RTL_ISA_LOCAL).tmp" "$(RTL_ISA_LOCAL)"
	@rm -f instruction_word_definition.svh script/common/instruction_opcode.svh

.PHONY: opcode
opcode: isa_source
	$(at) rm -f script/common/opcode_enum.svh isa_instructions.svh
	@$(MAKE) -C $(AQARCH) isa_generate_sv_asm
	@cp $(asm_define_dir)/isa_instructions.svh ./
	@perl script/common/gen_opcode.pl isa_instructions.svh script/common/opcode_enum.svh

.PHONY: instr_word
instr_word: isa_source
	$(at)
	@perl script/common/psc_gen_instr_field_declare.pl "$(INSTR_WORD_LIST)" > script/common/psc_instr_field_declare.svh.tmp && \
	mv -f script/common/psc_instr_field_declare.svh.tmp script/common/psc_instr_field_declare.svh && \
	perl script/common/psc_gen_psc_instr_word.pl "$(INSTR_WORD_LIST)" > script/common/psc_instr_word_definition.svh.tmp && \
	mv -f script/common/psc_instr_word_definition.svh.tmp script/common/psc_instr_word_definition.svh && \
	perl script/common/gen_instr_field_assign.pl "$(INSTR_WORD_LIST)" && \
	perl script/common/gen_psc_instr_uvm_field_macros.pl script/common/psc_instr_word_definition.svh

.PHONY: cbctrl2cbdata
cbctrl2cbdata:
	$(at)
	@rm -f script/ppusctrl/cbdata_args_flatten.svh &&\
	cd $(AQARCH)/bench/block/ppu/agent/transaction/psc2psd &&\
	make &&\
	cd - &&\
	perl script/ppusctrl/gen_cbdata_flatten_struct.pl ${CHIP_PPU_DIR}/ppu_ctrl_top.svh script/ppusctrl/cbdata_args_flatten.svh

.PHONY: cbdata2mma
cbdata2mma:
	$(at)
	@cd $(AQARCH)/bench/block/ppu/agent/transaction/psd2mma &&\
	make &&\
	cd - 

.PHONY:l12mma
l12mma:
	$(at)
	@cd $(AQARCH)/bench/block/ppu/agent/transaction/ppu2l1lstx &&\
	make &&\
	cd - 

.PHONY: ppu2qppumma
ppu2qppumma:
	$(at)
	@cd $(AQARCH)/bench/block/ppu/agent/transaction/ppu2qppumma &&\
	make &&\
	cd - 

.PHONY: decode_golden
decode_golden: instr_word cbctrl2cbdata
	$(at)
	@rm -rf script/ppusctrl/cbctrl_instr_decode_golden.svh &&\
	perl script/ppusctrl/gen_cbctrl_instr_decode_golden.pl

.PHONY: decode_vec_cnt
decode_vec_cnt:
	$(at)
	@rm -rf psc_vec_cnt_decode.svh &&\
	perl ${vec_define_dir}/psc_vec_cnt_decode.pl ${vec_define_dir}/l1lstx_vec_cnt_mapping.pm psc_vec_cnt_decode.svh

.PHONY: src_cnt_decode
src_cnt_decode:
	$(at)
	@rm -rf src_complete_constraints.svh &&\
	rm -rf uvm_field_src_by_opcode.svh &&\
	rm -rf psc_valid_src_mask_by_opcode.svh &&\
	perl -I $(src_define_dir)  ${src_define_dir}/gen_psc_instr_uvm_macros.pl &&\
	perl -I $(src_define_dir)  ${src_define_dir}/gen_psc_instr_src_type_constraint.pl &&\
	perl ./script/common/gen_valid_src_mask.pl \
		src_complete_constraints.svh \
		psc_valid_src_mask_by_opcode.svh

.PHONY: gen_chip_define
gen_chip_define:
	$(at)
	@rm -rf psc_chip_define.svh &&\
	perl -I $(CHIP_SHCTRL_DIR)\
		 -I $(CHIP_SHMISC_DIR)\
		 -I $(CHIP_MISC_DIR)\
		 -I $(CHIP_COM_DIR)\
		 -I $(CHIP_INC_DIR)\
		 -I $(CHIP_DPPU_DIR)\
		 -I $(CHIP_L1D_DIR)\
		 -I $(CHIP_PPU_DIR)\
		 -I $(CHIP_QPPU_DIR)\
		 -I $(SIM_SCRIPT_COMMON_DIR)\
		 script/common/gen_chip_parameter.pl $(CHIP_PPU_DIR)/ppu_top_isa_latency.pm psc_chip_define.svh

.PHONY: tdef
tdef:
	$(at)
	@set -e; \
	cd $(AQARCH)/bench/block/ppu/ppus_ctrl/sim; \
	\
	rm -f ppus_ctrl.tdef test.list; \
	rm -f sanity.list direct.list perf.list random.list; \
	rm -f all_test.list barrier.list no_barrier.list; \
	\
	perl $(CHIP_CONFIG) script/ppusctrl/gen_tdef.pl > ppus_ctrl.tdef; \
	\
	: > sanity.list; \
	: > direct.list; \
	: > perf.list; \
	: > random.list; \
	\
	awk ' \
		/section begin sanity/ { \
			current_list = "sanity.list"; \
			sanity_begin_found = 1; \
			next; \
		} \
		/section end sanity/ { \
			current_list = ""; \
			sanity_end_found = 1; \
			next; \
		} \
		/section begin direct/ { \
			current_list = "direct.list"; \
			direct_begin_found = 1; \
			next; \
		} \
		/section end direct/ { \
			current_list = ""; \
			direct_end_found = 1; \
			next; \
		} \
		/section begin perf/ { \
			current_list = "perf.list"; \
			perf_begin_found = 1; \
			next; \
		} \
		/section end perf/ { \
			current_list = ""; \
			perf_end_found = 1; \
			next; \
		} \
		/section begin random/ { \
			current_list = "random.list"; \
			random_begin_found = 1; \
			next; \
		} \
		/section end random/ { \
			current_list = ""; \
			random_end_found = 1; \
			next; \
		} \
		current_list != "" { \
			line = $$0; \
			if (line !~ /^[[:space:]]*test[[:space:]]+/) { \
				next; \
			} \
			sub(/^[[:space:]]*test[[:space:]]+/, "", line); \
			if (match(line, /^ppusctrl[[:alnum:]_]*test/)) { \
				test_name = substr(line, RSTART, RLENGTH); \
				key = current_list SUBSEP test_name; \
				if (!(key in generated)) { \
					print test_name >> current_list; \
					generated[key] = 1; \
				} \
			} \
		} \
		END { \
			if (!sanity_begin_found || !sanity_end_found) { \
				print "ERROR: sanity section marker is incomplete" > "/dev/stderr"; \
				exit 1; \
			} \
			if (!direct_begin_found || !direct_end_found) { \
				print "ERROR: direct section marker is incomplete" > "/dev/stderr"; \
				exit 1; \
			} \
			if (!perf_begin_found || !perf_end_found) { \
				print "ERROR: perf section marker is incomplete" > "/dev/stderr"; \
				exit 1; \
			} \
			if (!random_begin_found || !random_end_found) { \
				print "ERROR: random section marker is incomplete" > "/dev/stderr"; \
				exit 1; \
			} \
		} \
	' ppus_ctrl.tdef; \
	\
	if [ ! -s sanity.list ]; then \
		echo "ERROR: no test found in sanity section" >&2; \
		exit 1; \
	fi; \
	\
	if [ ! -s direct.list ]; then \
		echo "ERROR: no test found in direct section" >&2; \
		exit 1; \
	fi; \
	\
	if [ ! -s perf.list ]; then \
		echo "ERROR: no test found in perf section" >&2; \
		exit 1; \
	fi; \
	\
	if [ ! -s random.list ]; then \
		echo "ERROR: no test found in random section" >&2; \
		exit 1; \
	fi; \
	\
	cat sanity.list direct.list perf.list random.list > all_test.list; \
	\
	: > barrier.list; \
	: > no_barrier.list; \
	\
	awk ' \
		index($$0, "bar_ctrl") { \
			print >> "barrier.list"; \
			next; \
		} \
		{ \
			print >> "no_barrier.list"; \
		} \
	' all_test.list; \
	\
	echo "Generated test lists:"; \
	echo "  sanity.list     : $$(wc -l < sanity.list) tests"; \
	echo "  direct.list     : $$(wc -l < direct.list) tests"; \
	echo "  perf.list       : $$(wc -l < perf.list) tests"; \
	echo "  random.list     : $$(wc -l < random.list) tests"; \
	echo "  all_test.list   : $$(wc -l < all_test.list) tests"; \
	echo "  barrier.list    : $$(wc -l < barrier.list) tests"; \
	echo "  no_barrier.list : $$(wc -l < no_barrier.list) tests"

# --- Generated tdef / test lists -------------------------------------------
# Both tdef targets regenerate unconditionally on every invocation, exactly
# like the ppusctrl 'tdef' target: the generators are cheap enough that a
# stale tdef is a worse failure mode than ~10 s of extra perl. No stamp file
# or fingerprint cache is kept, so `make ppu_mma` after editing a generator,
# a tdef input or a test-list source always reflects the current sources.
#
# The *.list files are always re-derived from the freshly written tdef.
#
# The lists used to come from 'uvmrunsim3 <group> --lists'. That path is very
# expensive here: uvmrunsim3 loads every tdef listed in bench/scripts/tdef_list.py
# (~110 MB, umma_ctrl.tdef alone ~56 MB) and TestDB.Load of that single file
# takes ~84 s, so one --lists call costs ~87 s and a full umma_tdef flow needed
# five of them. The section a test is declared in maps one-to-one onto the
# generated group (see the group block emitted by the generators: group
# <domain>_<section>_group lists exactly the tests of section <section>), so
# script/gen_test_lists.pl reads one tdef sequentially and writes every list in
# ~1 s. Its output was verified byte-identical to the --lists output for all
# five groups of umma_ctrl and all four groups of umma_ctrl_top.


.PHONY: umma_tdef
umma_tdef:
	$(at)
	@set -e; \
	cd $(AQARCH)/bench/block/ppu/ppus_ctrl/sim; \
	echo "  Regenerating umma_ctrl.tdef"; \
	chmod u+w umma_ctrl.tdef 2>/dev/null || true; \
	perl $(CHIP_CONFIG) script/umma_ctrl/gen_umma_tdef.pl > umma_ctrl.tdef.tmp; \
	mv -f umma_ctrl.tdef.tmp umma_ctrl.tdef; \
	\
	echo "  Deriving UMMA test lists from umma_ctrl.tdef"; \
	perl $(GEN_TEST_LISTS) umma_ctrl.tdef umma \
	    smoke=umma_smoke.list sanity=umma_sanity.list \
	    directed=umma_directed.list random=umma_random.list \
	    performance=umma_perf.list; \
	\
	rm -f test.list; \
	echo "Generated UMMA test lists:"; \
	echo "  umma_smoke.list    : $$(wc -l < umma_smoke.list) tests"; \
	echo "  umma_sanity.list   : $$(wc -l < umma_sanity.list) tests"; \
	echo "  umma_directed.list : $$(wc -l < umma_directed.list) tests"; \
	echo "  umma_perf.list     : $$(wc -l < umma_perf.list) tests"; \
	echo "  umma_random.list   : $$(wc -l < umma_random.list) tests"; \
	echo "  umma_all_test.list : $$(wc -l < umma_all_test.list) tests"

.PHONY: umma_ctrl_top_tdef
umma_ctrl_top_tdef: 
	$(at)
	@set -e; \
	cd $(AQARCH)/bench/block/ppu/ppus_ctrl/sim; \
	echo "  Regenerating umma_ctrl_top.tdef"; \
	chmod u+w umma_ctrl_top.tdef 2>/dev/null || true; \
	perl $(CHIP_CONFIG) script/umma_ctrl_top/gen_umma_ctrl_top_tdef.pl > umma_ctrl_top.tdef.tmp; \
	mv -f umma_ctrl_top.tdef.tmp umma_ctrl_top.tdef; \
	\
	echo "  Deriving umma_ctrl_top test lists from umma_ctrl_top.tdef"; \
	perl $(GEN_TEST_LISTS) umma_ctrl_top.tdef umma_ctrl_top \
	    smoke=umma_ctrl_top_smoke.list sanity=umma_ctrl_top_sanity.list \
	    directed=umma_ctrl_top_directed.list random=umma_ctrl_top_random.list; \
	\
	rm -f test.list; \
	echo "Generated umma_ctrl_top.tdef (dppu mma + 2ppu mma whole-DUT tests)"; \
	echo "  umma_ctrl_top_smoke.list   : $$(wc -l < umma_ctrl_top_smoke.list) tests"; \
	echo "  umma_ctrl_top_sanity.list  : $$(wc -l < umma_ctrl_top_sanity.list) tests"; \
	echo "  umma_ctrl_top_directed.list: $$(wc -l < umma_ctrl_top_directed.list) tests"; \
	echo "  umma_ctrl_top_random.list  : $$(wc -l < umma_ctrl_top_random.list) tests"; \
	echo "  umma_ctrl_top_all_test.list: $$(wc -l < umma_ctrl_top_all_test.list) tests"

# perf_experiment sweep ONLY: generated by umma_autocheck_test --perf_analyze
# (the 220-row workbook x 4 counts x 2 L1 configs sweep is huge and only
# needed for performance analysis, so the default tdef flow skips it)
.PHONY: umma_perf_experiment_tdef
umma_perf_experiment_tdef: 
	$(at)
	@set -e; \
	cd $(AQARCH)/bench/block/ppu/ppus_ctrl/sim; \
	rm -f umma_perf_experiment.tdef; \
	perl $(CHIP_CONFIG) script/umma_ctrl/gen_umma_perf_experiment_tdef.pl > umma_perf_experiment.tdef; \
	\
	rm -f test.list umma_perf_experiment.list; \
	uvmrunsim3 ummactrl_perf_experiment_group --lists; \
	if [ ! -s test.list ]; then echo "Error: ummactrl_perf_experiment_group resolved to 0 tests (uvmrunsim3 --lists silent-empty trap)"; rm -f test.list; exit 1; fi; \
	mv test.list umma_perf_experiment.list; \
	\
	echo "Generated umma_perf_experiment.tdef (perf_experiment sweep only, --perf_analyze, single-umma dut_mma topology)"; \
	echo "  umma_perf_experiment.list: $$(wc -l < umma_perf_experiment.list) tests"

# perf_experiment sweep ONLY: generated by umma_ctrl_top_Autocheck --perf_analyze
# (the 220-row workbook x 4 counts x 2 L1 configs sweep is huge and only
# needed for performance analysis, so the default tdef flow skips it)
.PHONY: umma_ctrl_top_perf_experiment_tdef
umma_ctrl_top_perf_experiment_tdef: 
	$(at)
	@set -e; \
	cd $(AQARCH)/bench/block/ppu/ppus_ctrl/sim; \
	rm -f umma_ctrl_top_perf_experiment.tdef; \
	perl $(CHIP_CONFIG) script/umma_ctrl_top/gen_umma_ctrl_top_perf_experiment_tdef.pl > umma_ctrl_top_perf_experiment.tdef; \
	\
	rm -f test.list umma_ctrl_top_perf_experiment.list; \
	uvmrunsim3 ummactrltop_perf_experiment_group --lists; \
	mv test.list umma_ctrl_top_perf_experiment.list; \
	\
	echo "Generated umma_ctrl_top_perf_experiment.tdef (perf_experiment sweep only, --perf_analyze)"; \
	echo "  umma_ctrl_top_perf_experiment.list: $$(wc -l < umma_ctrl_top_perf_experiment.list) tests"
