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
