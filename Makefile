# Makefile for CPU RISC-V tests
# Usage: make SIM=icarus COCOTB_TEST_MODULES=test_<module> TOPLEVEL=<module> VERILOG_SOURCES="$(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/<module>.v"

SIM ?= icarus
TOPLEVEL ?= alu
COCOTB_TEST_MODULES ?= test_alu

VERILOG_SOURCES ?= $(PWD)/cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/alu.v

RESULTS_FILE ?= results.xml

# Set PYTHONPATH so cocotb can find test modules in tests/ directory
export PYTHONPATH := tests$(if $(PYTHONPATH),:$(PYTHONPATH))

export COCOTB_RESULTS_FILE=$(RESULTS_FILE)

include $(shell cocotb-config --makefiles)/Makefile.sim

%:
	@true
