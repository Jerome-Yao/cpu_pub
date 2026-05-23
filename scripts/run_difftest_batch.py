#!/usr/bin/env python3
"""Minimal result-level batch difftest runner over DebugController UART.

This script matches the UART command protocol implemented in:
  cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/DebugController.v

It drives the batch service program loaded from assembly/batch_test.hex and
compares only RESULT-level outputs. It does not implement instruction-level
difftest because the current UART protocol does not expose a commit trace,
cycle counter, instret counter, or status word.

Example:
  python scripts/run_difftest_batch.py --port COM3
  python scripts/run_difftest_batch.py --port /dev/ttyUSB0 --run-ms 20

If pyserial is missing:
  uv pip install pyserial
"""

from __future__ import annotations

import argparse
import sys
import time
from dataclasses import dataclass
from pathlib import Path


try:
    import serial
except ImportError:  # pragma: no cover - exercised only on host setup errors.
    serial = None


# Confirmed from current code:
# - assembly/batch_test.asm: .equ TEST_BASE, 0x00004000
# - tests/test_top_debug.py: TEST_BASE = 0x00004000
TEST_BASE = 0x00004000
CASE_ID = TEST_BASE + 0x0
OPERAND1 = TEST_BASE + 0x4
OPERAND2 = TEST_BASE + 0x8
RESULT = TEST_BASE + 0xC
REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_BATCH_MEM = REPO_ROOT / "cpu-riscv_vivado" / "cpu-riscv.srcs" / "sources_1" / "new" / "batch_test.mem"


# Confirmed from DebugController.v.
CMD_PING = 0x00
CMD_RESET = 0x01
CMD_RUN = 0x02
CMD_HALT = 0x03
CMD_READ_DMEM = 0x24
CMD_WRITE_INST = 0x40
CMD_WRITE_DMEM = 0x41

RESP_PONG = 0x80
RESP_ACK = 0x81
RESP_DATA32 = 0x82
RESP_ERR = 0xFF


@dataclass(frozen=True)
class BatchCase:
    case_id: int
    operand1: int
    operand2: int
    expected: int
    name: str


CASES = [
    BatchCase(0, 0x00000F0F, 0x00001234, 0x00000204, "and_0"),
    BatchCase(0, 0xFFFFFFFF, 0x00001234, 0x00001234, "and_1"),
    BatchCase(1, 0x12481248, 0x00000004, 0x24812480, "sll_0"),
    BatchCase(1, 0x00000001, 0x0000002D, 0x00002000, "sll_1"),
    BatchCase(2, 0x71240000, 0x00000018, 0x00000071, "sra_0"),
    BatchCase(2, 0x81231234, 0x00000024, 0xF8123123, "sra_1"),
    BatchCase(3, 0x10000000, 0x00000000, 0x22345000, "lui_add_0"),
    BatchCase(3, 0x00000001, 0x00000000, 0x12345001, "lui_add_1"),
    BatchCase(4, 0x00000000, 0x00000000, 0x12345000, "jal_auipc_0"),
    BatchCase(4, 0x00000010, 0x00000000, 0x12345010, "jal_auipc_1"),
    BatchCase(5, 0x00000005, 0x00000006, 0x0000000B, "jal_jalr_add_0"),
    BatchCase(5, 0x00000001, 0x00000002, 0x00000003, "jal_jalr_add_1"),
    BatchCase(6, 0x00000001, 0x00000000, 0x00000001, "fib_0"),
    BatchCase(6, 0x00000002, 0x00000000, 0x00000001, "fib_1"),
    BatchCase(6, 0x00000003, 0x00000000, 0x00000002, "fib_2"),
    BatchCase(6, 0x00000004, 0x00000000, 0x00000003, "fib_3"),
    BatchCase(7, 0x000000C1, 0x00000000, 0x00000003, "popcount8_0"),
    BatchCase(7, 0x000000F8, 0x00000000, 0x00000005, "popcount8_1"),
    BatchCase(8, 0x00008000, 0x00000000, 0x00000000, "fp16_classify_0"),
    BatchCase(8, 0x00000000, 0x00000000, 0x00000000, "fp16_classify_1"),
    BatchCase(8, 0x00007C00, 0x00000000, 0x00000001, "fp16_classify_2"),
    BatchCase(8, 0x0000FC00, 0x00000000, 0x00000001, "fp16_classify_3"),
    BatchCase(8, 0x0000FC01, 0x00000000, 0x00000002, "fp16_classify_4"),
    BatchCase(8, 0x00002026, 0x00000000, 0x00000003, "fp16_classify_5"),
    BatchCase(8, 0x0000C202, 0x00000000, 0x00000003, "fp16_classify_6"),
    BatchCase(8, 0x00000003, 0x00000000, 0x00000004, "fp16_classify_7"),
    BatchCase(8, 0x000080E1, 0x00000000, 0x00000004, "fp16_classify_8"),
    BatchCase(9, 0x00003C00, 0x00000000, 0x00000010, "fp16_q34_0"),
    BatchCase(9, 0x00003E00, 0x00000000, 0x00000018, "fp16_q34_1"),
    BatchCase(9, 0x00004200, 0x00000000, 0x00000030, "fp16_q34_2"),
    BatchCase(9, 0x0000C400, 0x00000000, 0x000000C0, "fp16_q34_3"),
    BatchCase(9, 0x00004240, 0x00000000, 0x00000032, "fp16_q34_4"),
    BatchCase(9, 0x0000BF00, 0x00000000, 0x000000E4, "fp16_q34_5"),
    BatchCase(9, 0x00004099, 0x00000000, 0x00000024, "fp16_q34_6"),
    BatchCase(10, 0xFFFFFFF9, 0x00000003, 0xFFFFFFEB, "mul_neg7_3"),
    BatchCase(11, 0xFFFFFFFE, 0x80000000, 0x00000001, "mulh_neg2_min"),
    BatchCase(12, 0xFFFFFFFE, 0x80000000, 0xFFFFFFFF, "mulhsu_neg2_umin"),
    BatchCase(13, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFE, "mulhu_allones"),
    BatchCase(14, 0xFFFFFFF9, 0x00000003, 0xFFFFFFFE, "div_neg7_3"),
    BatchCase(14, 0x12345678, 0x00000000, 0xFFFFFFFF, "div_by_zero"),
    BatchCase(14, 0x80000000, 0xFFFFFFFF, 0x80000000, "div_overflow"),
    BatchCase(15, 0xFFFFFFFE, 0x00000002, 0x7FFFFFFF, "divu_large_2"),
    BatchCase(15, 0xFFFFFFFF, 0x00000000, 0xFFFFFFFF, "divu_by_zero"),
    BatchCase(16, 0xFFFFFFF9, 0x00000003, 0xFFFFFFFF, "rem_neg7_3"),
    BatchCase(16, 0x12345678, 0x00000000, 0x12345678, "rem_by_zero"),
    BatchCase(16, 0x80000000, 0xFFFFFFFF, 0x00000000, "rem_overflow"),
    BatchCase(17, 0xFFFFFFFE, 0x00000003, 0x00000002, "remu_large_3"),
    BatchCase(17, 0xABCDEF01, 0x00000000, 0xABCDEF01, "remu_by_zero"),
]


class ProtocolError(RuntimeError):
    pass


class DebugUartClient:
    def __init__(self, port: str, baud: int, timeout: float) -> None:
        if serial is None:
            raise SystemExit(
                "Missing dependency: pyserial. Install it with: uv pip install pyserial"
            )
        self.uart = serial.Serial(
            port=port,
            baudrate=baud,
            bytesize=serial.EIGHTBITS,
            parity=serial.PARITY_NONE,
            stopbits=serial.STOPBITS_ONE,
            timeout=timeout,
            write_timeout=timeout,
        )

    def close(self) -> None:
        self.uart.close()

    def _read_exact(self, size: int) -> bytes:
        data = self.uart.read(size)
        if len(data) != size:
            raise TimeoutError(f"uart_timeout: expected {size} byte(s), got {len(data)}")
        return data

    def _command(self, cmd: int, payload: bytes = b"", response_len: int = 1) -> bytes:
        self.uart.write(bytes([cmd]) + payload)
        self.uart.flush()
        response = self._read_exact(response_len)
        if response and response[0] == RESP_ERR:
            detail = response[1] if len(response) > 1 else None
            raise ProtocolError(f"uart_protocol_error: command 0x{cmd:02X}, detail={detail}")
        return response

    @staticmethod
    def _word(value: int) -> bytes:
        return int(value & 0xFFFFFFFF).to_bytes(4, byteorder="big", signed=False)

    @staticmethod
    def _decode_data32(response: bytes) -> int:
        if len(response) != 5 or response[0] != RESP_DATA32:
            got = " ".join(f"{byte:02X}" for byte in response)
            raise ProtocolError(f"uart_bad_data32_response: {got}")
        return int.from_bytes(response[1:5], byteorder="big", signed=False)

    def ping(self) -> None:
        response = self._command(CMD_PING)
        if response != bytes([RESP_PONG]):
            raise ProtocolError(f"ping_failed: expected 0x80, got {response.hex()}")

    def reset(self) -> None:
        self._expect_ack(CMD_RESET, stage="reset_ack_error")

    def run(self) -> None:
        self._expect_ack(CMD_RUN, stage="run_ack_error")

    def halt(self) -> None:
        self._expect_ack(CMD_HALT, stage="halt_ack_error")

    def read_dmem(self, address: int) -> int:
        response = self._command(CMD_READ_DMEM, self._word(address), response_len=5)
        return self._decode_data32(response)

    def write_dmem(self, address: int, value: int) -> None:
        payload = self._word(address) + self._word(value)
        self._expect_ack(CMD_WRITE_DMEM, payload, stage="write_dmem_ack_error")

    def write_inst(self, address: int, value: int) -> None:
        payload = self._word(address) + self._word(value)
        self._expect_ack(CMD_WRITE_INST, payload, stage="write_inst_ack_error")

    def _expect_ack(self, cmd: int, payload: bytes = b"", stage: str = "ack_error") -> None:
        response = self._command(cmd, payload)
        if response != bytes([RESP_ACK]):
            raise ProtocolError(f"{stage}: cmd=0x{cmd:02X}, response={response.hex()}")


def run_case(client: DebugUartClient, case: BatchCase, run_ms: float) -> bool:
    client.write_dmem(CASE_ID, case.case_id)
    client.write_dmem(OPERAND1, case.operand1)
    client.write_dmem(OPERAND2, case.operand2)
    client.write_dmem(RESULT, 0)

    client.run()
    time.sleep(run_ms / 1000.0)
    client.halt()

    actual = client.read_dmem(RESULT)
    passed = actual == (case.expected & 0xFFFFFFFF)
    status = "PASS" if passed else "FAIL"
    print(
        f"{status} case{case.case_id} {case.name}: "
        f"op1=0x{case.operand1:08X} op2=0x{case.operand2:08X} "
        f"expected=0x{case.expected & 0xFFFFFFFF:08X} actual=0x{actual:08X}"
    )
    return passed


def load_instruction_mem(client: DebugUartClient, path: Path) -> int:
    words = []
    for line in path.read_text(encoding="utf-8").splitlines():
        text = line.strip()
        if not text or text.startswith("#"):
            continue
        words.append(int(text, 16))

    for idx, word in enumerate(words):
        client.write_inst(idx * 4, word)
    return len(words)


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Run minimal result-level batch difftest through DebugController UART.",
        epilog=(
            "Known protocol gaps: no UART command currently exposes commit trace, "
            "cycle counter, instret counter, status word, or a run-N-cycles primitive. "
            "This script therefore uses RUN + host-side sleep + HALT and compares only RESULT."
        ),
    )
    parser.add_argument("--port", required=True, help="Serial port, e.g. COM3 or /dev/ttyUSB0.")
    parser.add_argument(
        "--baud",
        type=int,
        default=115200,
        help="UART baud rate. Current UartRx/UartTx default is 115200.",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=1.0,
        help="UART read/write timeout in seconds.",
    )
    parser.add_argument(
        "--run-ms",
        type=float,
        default=10.0,
        help="Host-side wait time after RUN before HALT for each case.",
    )
    parser.add_argument(
        "--mode-label",
        default="board-config",
        help=(
            "Label printed in logs only. The current UART protocol has no command "
            "to change the TopDebug mode input."
        ),
    )
    parser.add_argument(
        "--case",
        type=int,
        action="append",
        choices=sorted({case.case_id for case in CASES}),
        help="Run only selected case id. May be passed multiple times.",
    )
    parser.add_argument(
        "--program",
        type=Path,
        default=DEFAULT_BATCH_MEM,
        help="Instruction memory hex/mem file to load before running cases.",
    )
    parser.add_argument(
        "--no-load-program",
        action="store_true",
        help="Do not write the batch program into IMEM before running cases.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    selected = CASES if args.case is None else [case for case in CASES if case.case_id in args.case]

    print("Difftest batch runner: result-level comparison only")
    print(f"mode_label={args.mode_label}")
    print(
        "data_region: "
        f"CASE_ID=0x{CASE_ID:08X} OPERAND1=0x{OPERAND1:08X} "
        f"OPERAND2=0x{OPERAND2:08X} RESULT=0x{RESULT:08X}"
    )
    print("protocol_gaps: no commit trace or run-n-cycles UART command; batch runner compares RESULT only")

    client = DebugUartClient(args.port, args.baud, args.timeout)
    try:
        client.ping()
        print("PASS ping")
        client.halt()
        print("PASS halt")
        if not args.no_load_program:
            loaded_words = load_instruction_mem(client, args.program)
            print(f"PASS load_program words={loaded_words} path={args.program}")
        client.reset()
        print("PASS reset")
        client.halt()
        print("PASS halt_after_reset")

        all_passed = True
        for case in selected:
            all_passed = run_case(client, case, args.run_ms) and all_passed

        print("SUMMARY " + ("PASS" if all_passed else "FAIL"))
        return 0 if all_passed else 1
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
