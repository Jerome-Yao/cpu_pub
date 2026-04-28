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
from pathlib import Path
from cocotb_tools.runner import get_runner


# Project paths
PROJ_PATH = Path(__file__).resolve().parent
RTL_PATH = PROJ_PATH / "cpu-riscv_vivado" / "cpu-riscv.srcs" / "sources_1" / "new"

# All RTL sources for cpu_riscv_top
RTL_SOURCES = [
    RTL_PATH / "cpu_riscv_top.v",
    RTL_PATH / "fetch_unit.v",
    RTL_PATH / "decode_unit.v",
    RTL_PATH / "controller.v",
    RTL_PATH / "regfile.v",
    RTL_PATH / "imm_gen.v",
    RTL_PATH / "alu.v",
    RTL_PATH / "branch_jump_unit.v",
    RTL_PATH / "lsu.v",
    RTL_PATH / "wb_mux.v",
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


def run_tests(
    test_module: str = "test_cpu_riscv_top",
    sim: str = None,
):
    """Run tests using cocotb-tools runner."""
    if sim is None:
        sim = os.getenv("SIM", "icarus")

    available = get_available_tests()
    if test_module not in available:
        print(f"Error: test module '{test_module}' not found")
        print(f"Available: {available}")
        sys.exit(1)

    runner = get_runner(sim)
    runner.build(
        sources=RTL_SOURCES,
        hdl_toplevel="cpu_riscv_top",
    )

    # Add tests directory to path for module discovery
    test_dir = PROJ_PATH / "tests"
    sys.path.insert(0, str(test_dir))

    runner.test(
        hdl_toplevel="cpu_riscv_top",
        test_module=test_module,
    )


def main():
    parser = argparse.ArgumentParser(description="Run cpu_riscv_top tests")
    parser.add_argument(
        "test",
        nargs="?",
        default="test_cpu_riscv_top",
        help="Test module to run (default: test_cpu_riscv_top)",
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

    args = parser.parse_args()

    if args.list:
        print("Available tests:")
        for t in get_available_tests():
            print(f"  {t}")
        return

    print(f"Running {args.test} with simulator: {args.sim}")

    run_tests(
        test_module=args.test,
        sim=args.sim,
    )


if __name__ == "__main__":
    main()