# Makefile for CPU RISC-V tests
# Usage: uv run make alu   (uv auto-activates .venv and makes cocotb available)
# Or after activating venv: source .venv/bin/activate && make alu

SIM ?= icarus
TOPLEVEL ?= alu
COCOTB_TEST_MODULES ?= test_alu

VERILOG_SOURCES ?= $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v

RESULTS_FILE ?= results.xml

# Set PYTHONPATH so cocotb can find test modules in tests/ directory
export PYTHONPATH := tests$(if $(PYTHONPATH),:$(PYTHONPATH))

export COCOTB_RESULTS_FILE=$(RESULTS_FILE)

include $(shell cocotb-config --makefiles)/Makefile.sim

# Auto-test targets for each module
# Usage: make alu, make controller, etc.
define MODULE_TEMPLATE
.PHONY: $(1)
$(1):
	$(MAKE) clean SIM=$$(SIM) TOPLEVEL=$(1) COCOTB_TEST_MODULES=test_$(1) VERILOG_SOURCES=$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/$(1).v RESULTS_FILE=results.xml && \
	$(MAKE) SIM=$$(SIM) TOPLEVEL=$(1) COCOTB_TEST_MODULES=test_$(1) VERILOG_SOURCES=$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/$(1).v RESULTS_FILE=results.xml
endef

MODULES := alu controller decode_unit fetch_unit imm_gen regfile branch_jump_unit wb_mux lsu
$(foreach mod,$(MODULES),$(eval $(call MODULE_TEMPLATE,$(mod))))

# cpu_riscv_top needs all 9 sub-modules as sources
CPU_RISCV_TOP_SOURCES := \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/cpu_riscv_top.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/fetch_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/decode_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/controller.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/regfile.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/imm_gen.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/branch_jump_unit.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/lsu.v \
	$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/wb_mux.v

.PHONY: cpu_riscv_top
cpu_riscv_top:
	$(MAKE) clean SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml
	$(MAKE) SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml

# Waveform dump target — generates sim_build/dump.vcd
# Usage: uv run make cpu_riscv_top_waves
# View:  gtkwave sim_build/dump.vcd
.PHONY: cpu_riscv_top_waves
cpu_riscv_top_waves:
	$(MAKE) SIM=$(SIM) TOPLEVEL=cpu_riscv_top COCOTB_TEST_MODULES=test_cpu_riscv_top VERILOG_SOURCES="$(CPU_RISCV_TOP_SOURCES)" RESULTS_FILE=results.xml COMPILE_ARGS="-DWAVES"
