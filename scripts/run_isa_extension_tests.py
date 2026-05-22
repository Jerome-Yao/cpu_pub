#!/usr/bin/env python3
"""Run board-level ISA extension checks through the existing UART tools."""

from __future__ import annotations

import argparse
import sys

import run_board_perf
import run_difftest_batch


EXTENSION_CASES = ["6", "7", "8", "9"]


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Run ISA extension correctness cases and Fibonacci software-vs-accelerator "
            "performance comparison over DebugController UART."
        )
    )
    parser.add_argument("--port", required=True, help="Serial port, e.g. COM3.")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--timeout", type=float, default=1.0)
    parser.add_argument("--run-ms", type=float, default=20.0)
    parser.add_argument("--bench-timeout", type=float, default=5.0)
    parser.add_argument("--poll-ms", type=float, default=5.0)
    parser.add_argument("--mode-label", default="isa-ext")
    parser.add_argument(
        "--skip-correctness",
        action="store_true",
        help="Skip Difftest batch cases 6-9.",
    )
    parser.add_argument(
        "--skip-perf",
        action="store_true",
        help="Skip fib_soft/fib_accel performance comparison.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)

    if not args.skip_correctness:
        print("== ISA extension correctness: batch cases 6/7/8/9 ==")
        difftest_args = [
            "--port",
            args.port,
            "--baud",
            str(args.baud),
            "--timeout",
            str(args.timeout),
            "--run-ms",
            str(args.run_ms),
            "--mode-label",
            args.mode_label,
        ]
        for case_id in EXTENSION_CASES:
            difftest_args.extend(["--case", case_id])
        rc = run_difftest_batch.main(difftest_args)
        if rc != 0:
            return rc

    if not args.skip_perf:
        print("== ISA extension performance: fib_soft vs fib_accel ==")
        perf_args = [
            "--port",
            args.port,
            "--baud",
            str(args.baud),
            "--timeout",
            str(args.timeout),
            "--bench-timeout",
            str(args.bench_timeout),
            "--poll-ms",
            str(args.poll_ms),
            "--mode-label",
            args.mode_label,
            "--benchmark",
            "fib20_soft",
            "--benchmark",
            "fib20_accel",
        ]
        return run_board_perf.main(perf_args)

    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
