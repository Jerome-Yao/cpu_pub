#!/usr/bin/env python3
"""
Test runner for cpu_riscv_top using cocotb-tools runner.

Usage:
    python test_runner.py              # Run all tests
    python test_runner.py <test_name>  # Run specific test
    python test_runner.py --list       # List available tests
"""

import os
import sys
import argparse
import shutil
from pathlib import Path
from cocotb_tools.runner import get_runner


# Project paths
PROJ_PATH = Path(__file__).resolve().parent
RTL_PATH = PROJ_PATH / "cpu-riscv_vivado" / "cpu-riscv.srcs" / "sources_1" / "new"

# All RTL sources for cpu_riscv_top
RTL_SOURCES = [
    RTL_PATH / "cpu_riscv_top.v",
    RTL_PATH / "single_cycle_core.v",
    RTL_PATH / "pipeline_core.v",
    RTL_PATH / "fetch_unit.v",
    RTL_PATH / "decode_unit.v",
    RTL_PATH / "controller.v",
    RTL_PATH / "regfile.v",
    RTL_PATH / "imm_gen.v",
    RTL_PATH / "alu.v",
    RTL_PATH / "mdu_unit.v",
    RTL_PATH / "csr_file.v",
    RTL_PATH / "branch_jump_unit.v",
    RTL_PATH / "lsu.v",
    RTL_PATH / "wb_mux.v",
    RTL_PATH / "fib_unit.v",
    RTL_PATH / "popcount8_unit.v",
    RTL_PATH / "fp16_classify_unit.v",
    RTL_PATH / "fp16_q34_unit.v",
    RTL_PATH / "fp16_add_unit.v",
    RTL_PATH / "fp16_mul_unit.v",
    RTL_PATH / "hazard_detect_unit.v",
    RTL_PATH / "forwarding_unit.v",
    RTL_PATH / "pipeline_ctrl_unit.v",
    RTL_PATH / "debug_ctrl.v",
    RTL_PATH / "debug_snapshot.v",
    RTL_PATH / "ps2_rx.v",
    RTL_PATH / "calculator_fsm.v",
    RTL_PATH / "seg7_driver.v",
    RTL_PATH / "calculator_top.v",
]

TOPDEBUG_RTL_SOURCES = [
    RTL_PATH / "TopDebug.v",
    RTL_PATH / "instruction_memory.v",
    RTL_PATH / "data_memory.v",
    RTL_PATH / "DebugController.v",
    RTL_PATH / "UartRx.v",
    RTL_PATH / "UartTx.v",
    *RTL_SOURCES,
]

# Simulators supported
SIMULATORS = ["icarus", "verilator", "questa", "vcs", "riviera", "activehdl"]


def get_available_tests():
    """Scan tests/ directory for available test modules."""
    tests_dir = PROJ_PATH / "tests"
    tests = []
    if tests_dir.exists():
        for f in tests_dir.glob("test_*.py"):
            tests.append(f.stem)
    return sorted(tests)


# Integration tests that run against cpu_riscv_top (full RTL)
INTEGRATION_TESTS = [
    "test_cpu_riscv_top",
    "test_cpu_riscv_top_complex",
    "test_cpu_accelerators",
    "test_cpu_top_modes",
    "test_debug_mode",
    "test_benchmark_modes",
    "test_cpu_m_extension",
    "test_cpu_ecall",
    "test_cpu_riscv_top_mmio",
]

# Unit tests that run against individual modules
UNIT_TESTS = {
    "test_alu": {
        "hdl_toplevel": "alu",
        "sources": [RTL_PATH / "alu.v"],
    },
    "test_regfile": {
        "hdl_toplevel": "regfile",
        "sources": [RTL_PATH / "regfile.v"],
    },
    "test_imm_gen": {
        "hdl_toplevel": "imm_gen",
        "sources": [RTL_PATH / "imm_gen.v"],
    },
    "test_controller": {
        "hdl_toplevel": "controller",
        "sources": [RTL_PATH / "controller.v"],
    },
    "test_decode_unit": {
        "hdl_toplevel": "decode_unit",
        "sources": [RTL_PATH / "decode_unit.v"],
    },
    "test_fetch_unit": {
        "hdl_toplevel": "fetch_unit",
        "sources": [RTL_PATH / "fetch_unit.v"],
    },
    "test_branch_jump_unit": {
        "hdl_toplevel": "branch_jump_unit",
        "sources": [RTL_PATH / "branch_jump_unit.v"],
    },
    "test_lsu": {
        "hdl_toplevel": "lsu",
        "sources": [RTL_PATH / "lsu.v"],
    },
    "test_wb_mux": {
        "hdl_toplevel": "wb_mux",
        "sources": [RTL_PATH / "wb_mux.v"],
    },
    "test_mdu_unit": {
        "hdl_toplevel": "mdu_unit",
        "sources": [RTL_PATH / "mdu_unit.v"],
    },
    "test_csr_file": {
        "hdl_toplevel": "csr_file",
        "sources": [RTL_PATH / "csr_file.v"],
    },
    "test_fib_unit": {
        "hdl_toplevel": "fib_unit",
        "sources": [RTL_PATH / "fib_unit.v"],
    },
    "test_popcount8_unit": {
        "hdl_toplevel": "popcount8_unit",
        "sources": [RTL_PATH / "popcount8_unit.v"],
    },
    "test_fp16_classify_unit": {
        "hdl_toplevel": "fp16_classify_unit",
        "sources": [RTL_PATH / "fp16_classify_unit.v"],
    },
    "test_fp16_q34_unit": {
        "hdl_toplevel": "fp16_q34_unit",
        "sources": [RTL_PATH / "fp16_q34_unit.v"],
    },
    "test_fp16_add_unit": {
        "hdl_toplevel": "fp16_add_unit",
        "sources": [RTL_PATH / "fp16_add_unit.v"],
    },
    "test_fp16_mul_unit": {
        "hdl_toplevel": "fp16_mul_unit",
        "sources": [RTL_PATH / "fp16_mul_unit.v"],
    },
    "test_hazard_detect_unit": {
        "hdl_toplevel": "hazard_detect_unit",
        "sources": [RTL_PATH / "hazard_detect_unit.v"],
    },
    "test_forwarding_unit": {
        "hdl_toplevel": "forwarding_unit",
        "sources": [RTL_PATH / "forwarding_unit.v"],
    },
    "test_pipeline_ctrl_unit": {
        "hdl_toplevel": "pipeline_ctrl_unit",
        "sources": [RTL_PATH / "pipeline_ctrl_unit.v"],
    },
    "test_debug_ctrl": {
        "hdl_toplevel": "debug_ctrl",
        "sources": [RTL_PATH / "debug_ctrl.v"],
    },
    "test_debug_snapshot": {
        "hdl_toplevel": "debug_snapshot",
        "sources": [RTL_PATH / "debug_snapshot.v"],
    },
    "test_instruction_memory": {
        "hdl_toplevel": "instruction_memory",
        "sources": [RTL_PATH / "instruction_memory.v"],
    },
    "test_data_memory": {
        "hdl_toplevel": "data_memory",
        "sources": [RTL_PATH / "data_memory.v"],
    },
    "test_top_debug": {
        "hdl_toplevel": "TopDebugHarness",
        "sources": TOPDEBUG_RTL_SOURCES,
    },
    "test_top_debug_uart_serial": {
        "hdl_toplevel": "TopDebug",
        "sources": TOPDEBUG_RTL_SOURCES,
    },
    "test_debug_controller_uart": {
        "hdl_toplevel": "DebugController",
        "sources": [RTL_PATH / "DebugController.v"],
    },
    "test_ps2_rx": {
        "hdl_toplevel": "ps2_rx",
        "sources": [RTL_PATH / "ps2_rx.v"],
    },
    "test_pipeline_core_smoke": {
        "hdl_toplevel": "pipeline_core",
        "sources": [
            RTL_PATH / "pipeline_core.v",
            RTL_PATH / "fetch_unit.v",
            RTL_PATH / "decode_unit.v",
            RTL_PATH / "controller.v",
            RTL_PATH / "regfile.v",
            RTL_PATH / "imm_gen.v",
            RTL_PATH / "alu.v",
            RTL_PATH / "mdu_unit.v",
            RTL_PATH / "branch_jump_unit.v",
            RTL_PATH / "lsu.v",
            RTL_PATH / "wb_mux.v",
            RTL_PATH / "fib_unit.v",
            RTL_PATH / "popcount8_unit.v",
            RTL_PATH / "fp16_classify_unit.v",
            RTL_PATH / "fp16_q34_unit.v",
            RTL_PATH / "fp16_add_unit.v",
            RTL_PATH / "fp16_mul_unit.v",
            RTL_PATH / "hazard_detect_unit.v",
            RTL_PATH / "forwarding_unit.v",
            RTL_PATH / "pipeline_ctrl_unit.v",
        ],
    },
    "test_pipeline_hazards": {
        "hdl_toplevel": "pipeline_core",
        "sources": [
            RTL_PATH / "pipeline_core.v",
            RTL_PATH / "fetch_unit.v",
            RTL_PATH / "decode_unit.v",
            RTL_PATH / "controller.v",
            RTL_PATH / "regfile.v",
            RTL_PATH / "imm_gen.v",
            RTL_PATH / "alu.v",
            RTL_PATH / "mdu_unit.v",
            RTL_PATH / "branch_jump_unit.v",
            RTL_PATH / "lsu.v",
            RTL_PATH / "wb_mux.v",
            RTL_PATH / "fib_unit.v",
            RTL_PATH / "popcount8_unit.v",
            RTL_PATH / "fp16_classify_unit.v",
            RTL_PATH / "fp16_q34_unit.v",
            RTL_PATH / "fp16_add_unit.v",
            RTL_PATH / "fp16_mul_unit.v",
            RTL_PATH / "hazard_detect_unit.v",
            RTL_PATH / "forwarding_unit.v",
            RTL_PATH / "pipeline_ctrl_unit.v",
        ],
    },
    "test_pipeline_microbenchmarks": {
        "hdl_toplevel": "pipeline_core",
        "sources": [
            RTL_PATH / "pipeline_core.v",
            RTL_PATH / "fetch_unit.v",
            RTL_PATH / "decode_unit.v",
            RTL_PATH / "controller.v",
            RTL_PATH / "regfile.v",
            RTL_PATH / "imm_gen.v",
            RTL_PATH / "alu.v",
            RTL_PATH / "mdu_unit.v",
            RTL_PATH / "branch_jump_unit.v",
            RTL_PATH / "lsu.v",
            RTL_PATH / "wb_mux.v",
            RTL_PATH / "fib_unit.v",
            RTL_PATH / "popcount8_unit.v",
            RTL_PATH / "fp16_classify_unit.v",
            RTL_PATH / "fp16_q34_unit.v",
            RTL_PATH / "fp16_add_unit.v",
            RTL_PATH / "fp16_mul_unit.v",
            RTL_PATH / "hazard_detect_unit.v",
            RTL_PATH / "forwarding_unit.v",
            RTL_PATH / "pipeline_ctrl_unit.v",
        ],
    },
    "test_pipeline_accelerators": {
        "hdl_toplevel": "pipeline_core",
        "sources": [
            RTL_PATH / "pipeline_core.v",
            RTL_PATH / "fetch_unit.v",
            RTL_PATH / "decode_unit.v",
            RTL_PATH / "controller.v",
            RTL_PATH / "regfile.v",
            RTL_PATH / "imm_gen.v",
            RTL_PATH / "alu.v",
            RTL_PATH / "mdu_unit.v",
            RTL_PATH / "branch_jump_unit.v",
            RTL_PATH / "lsu.v",
            RTL_PATH / "wb_mux.v",
            RTL_PATH / "fib_unit.v",
            RTL_PATH / "popcount8_unit.v",
            RTL_PATH / "fp16_classify_unit.v",
            RTL_PATH / "fp16_q34_unit.v",
            RTL_PATH / "fp16_add_unit.v",
            RTL_PATH / "fp16_mul_unit.v",
            RTL_PATH / "hazard_detect_unit.v",
            RTL_PATH / "forwarding_unit.v",
            RTL_PATH / "pipeline_ctrl_unit.v",
        ],
    },
}

# Combined - all tests
ALL_TESTS = INTEGRATION_TESTS + list(UNIT_TESTS.keys())


def run_tests(
    test_modules: list[str] = None,
    sim: str = None,
):
    """Run tests using cocotb-tools runner.

    Args:
        test_modules: List of test modules to run, or None for integration tests.
        sim: Simulator to use.
    """
    if sim is None:
        sim = os.getenv("SIM", "icarus")

    available = get_available_tests()
    if test_modules is None:
        test_modules = INTEGRATION_TESTS

    runner = get_runner(sim)

    # Separate integration vs unit tests
    integration_modules = [m for m in test_modules if m in INTEGRATION_TESTS]
    unit_modules = [(m, UNIT_TESTS[m]) for m in test_modules if m in UNIT_TESTS]

    # Add tests directory to path for module discovery
    test_dir = PROJ_PATH / "tests"
    sys.path.insert(0, str(test_dir))

    # Build and run integration tests (full cpu_riscv_top)
    for module in integration_modules:
        if module not in available:
            print(f"Warning: test module '{module}' not found, skipping")
            continue

        print(f"\n{'='*60}\nRunning {module} with simulator: {sim}\n{'='*60}")
        integration_build_dir = str(PROJ_PATH / "tests" / "sim_build" / module)
        runner.build(
            sources=RTL_SOURCES,
            hdl_toplevel="cpu_riscv_top",
            build_dir=integration_build_dir,
            clean=True,
        )
        runner.test(
            hdl_toplevel="cpu_riscv_top",
            test_module=module,
            build_dir=integration_build_dir,
        )

    # Run unit tests (individual modules)
    for module_name, config in unit_modules:
        if module_name not in available:
            print(f"Warning: test module '{module_name}' not found, skipping")
            continue
        print(f"\n{'='*60}\nRunning {module_name} with simulator: {sim}\n{'='*60}")
        unit_build_dir = str(PROJ_PATH / "tests" / "sim_build" / module_name)
        runner.build(
            sources=config["sources"],
            hdl_toplevel=config["hdl_toplevel"],
            build_dir=unit_build_dir,
            clean=True,
        )
        if module_name in {"test_instruction_memory", "test_top_debug", "test_top_debug_uart_serial"}:
            build_dir = Path(unit_build_dir)
            shutil.copyfile(PROJ_PATH / "assembly" / "batch_test.hex", build_dir / "batch_test.hex")
            shutil.copyfile(
                PROJ_PATH
                / "cpu-riscv_vivado"
                / "cpu-riscv.srcs"
                / "sources_1"
                / "new"
                / "batch_test.mem",
                build_dir / "batch_test.mem",
            )
        runner.test(
            hdl_toplevel=config["hdl_toplevel"],
            test_module=module_name,
            build_dir=unit_build_dir,
        )


def main():
    parser = argparse.ArgumentParser(description="Run cpu_riscv_top tests")
    parser.add_argument(
        "test",
        nargs="?",
        default=None,
        help="Test module to run (default: integration tests)",
    )
    parser.add_argument(
        "--sim",
        default=os.getenv("SIM", "icarus"),
        choices=SIMULATORS,
        help=f"Simulator to use (default: {os.getenv('SIM', 'icarus')})",
    )
    parser.add_argument(
        "--list",
        action="store_true",
        help="List available tests and exit",
    )
    parser.add_argument(
        "--all",
        action="store_true",
        help="Run all tests (including unit tests for sub-modules)",
    )

    args = parser.parse_args()

    if args.list:
        print("Available tests:")
        for t in get_available_tests():
            print(f"  {t}")
        print(f"\nIntegration tests (cpu_riscv_top):")
        for t in INTEGRATION_TESTS:
            print(f"  {t}")
        print(f"\nUnit tests (individual modules):")
        for t in UNIT_TESTS:
            print(f"  {t}")
        return

    if args.test:
        test_modules = [args.test]
    elif args.all:
        test_modules = ALL_TESTS  # All tests (integration + unit)
    else:
        test_modules = INTEGRATION_TESTS  # Default: integration tests only

    run_tests(
        test_modules=test_modules,
        sim=args.sim,
    )


if __name__ == "__main__":
    main()
