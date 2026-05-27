# Makefile for CPU RISC-V tests
# Supports two modes:
#   1. Traditional make targets (backward compatible)
#   2. Direct test_runner.py (recommended for new tests)

SIM ?= icarus

# =============================================================================
# Traditional make targets (for backward compatibility)
# =============================================================================

CPU_RISCV_TOP_SOURCES := \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/mdu_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/popcount8_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_classify_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fp16_q34_unit.v

# cpu_riscv_top target (traditional)
.PHONY: cpu_riscv_top
cpu_riscv_top:
	$(MAKE) clean SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml
	$(MAKE) SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml

# Waveform dump target
.PHONY: cpu_riscv_top_waves
cpu_riscv_top_waves:
	$(MAKE) SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml COMPILE_ARGS="-DWAVES"

# =============================================================================
# test_runner.py based targets (recommended for new tests)
# =============================================================================

# Run tests via test_runner.py
# Usage: make test TEST=test_cpu_riscv_top SIM=icarus
.PHONY: test
test:
	uv run python test_runner.py --sim $(SIM) $(TEST)

# List available tests
.PHONY: list_tests
list_tests:
	uv run python test_runner.py --list

# =============================================================================
# Auto-test targets for individual modules (from original Makefile)
# =============================================================================

define MODULE_TEMPLATE
.PHONY: $(1)
$(1):
	$(MAKE) clean SIM=$$(SIM) TOPLEVEL=$(1) COCOTB_TEST_MODULES=test_$(1) VERILOG_SOURCES=$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/$(1).v RESULTS_FILE=results.xml && \
	$(MAKE) SIM=$$(SIM) TOPLEVEL=$(1) COCOTB_TEST_MODULES=test_$(1) VERILOG_SOURCES=$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/$(1).v RESULTS_FILE=results.xml
endef

MODULES := alu controller decode_unit fetch_unit imm_gen regfile branch_jump_unit wb_mux lsu mdu_unit popcount8_unit fp16_classify_unit fp16_q34_unit hazard_detect_unit forwarding_unit pipeline_ctrl_unit debug_ctrl debug_snapshot
$(foreach mod,$(MODULES),$(eval $(call MODULE_TEMPLATE,$(mod))))
