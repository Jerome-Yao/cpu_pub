#!/usr/bin/env python3
"""Board-level performance runner through DebugController UART.

The RTL captures perf counters when the CPU writes RESULT_ADDR. This avoids
including host UART polling latency in the measured cycle count.
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

try:
    import serial
except ImportError:  # pragma: no cover
    serial = None


REPO_ROOT = Path(__file__).resolve().parents[1]
RESULT_ADDR = 0x00000200
LOAD_DATA_ADDR = 0x00000100
NOP = 0x00000013

CMD_PING = 0x00
CMD_RESET = 0x01
CMD_RUN = 0x02
CMD_HALT = 0x03
CMD_READ_DMEM = 0x24
CMD_READ_PERF_CYCLE = 0x25
CMD_READ_PERF_INST = 0x26
CMD_READ_STATUS = 0x27
CMD_WRITE_INST = 0x40
CMD_WRITE_DMEM = 0x41

RESP_PONG = 0x80
RESP_ACK = 0x81
RESP_DATA32 = 0x82
RESP_ERR = 0xFF


ASM_BENCHMARKS = {
    "arithmetic_loop": "tests/asm/bench_arithmetic_loop.S",
    "raw_hazard_loop": "tests/asm/bench_raw_hazard_loop.S",
    "load_use_loop": "tests/asm/bench_load_use_loop.S",
    "unrolled_independent_loop": "tests/asm/bench_unrolled_independent_loop.S",
}

ASM_EXPECTED_RESULTS = {
    "raw_hazard_loop": 0x12309CE5,
    "load_use_loop": 0x00000008,
    "unrolled_independent_loop": 0x00000024,
}

FIB20_EXPECTED = 6765


class ProtocolError(RuntimeError):
    pass


class DebugUartClient:
    def __init__(self, port: str, baud: int, timeout: float) -> None:
        if serial is None:
            raise SystemExit("Missing dependency: pyserial. Install it with: uv sync")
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

    @staticmethod
    def _word(value: int) -> bytes:
        return int(value & 0xFFFFFFFF).to_bytes(4, "big", signed=False)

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
            raise ProtocolError(f"uart_protocol_error: cmd=0x{cmd:02X}")
        return response

    @staticmethod
    def _data32(response: bytes) -> int:
        if len(response) != 5 or response[0] != RESP_DATA32:
            raise ProtocolError(f"uart_bad_data32_response: {response.hex()}")
        return int.from_bytes(response[1:5], "big", signed=False)

    def ping(self) -> None:
        response = self._command(CMD_PING)
        if response != bytes([RESP_PONG]):
            raise ProtocolError(f"ping_failed: {response.hex()}")

    def ack(self, cmd: int, payload: bytes = b"") -> None:
        response = self._command(cmd, payload)
        if response != bytes([RESP_ACK]):
            raise ProtocolError(f"ack_error: cmd=0x{cmd:02X}, response={response.hex()}")

    def reset(self) -> None:
        self.ack(CMD_RESET)

    def run(self) -> None:
        self.ack(CMD_RUN)

    def halt(self) -> None:
        self.ack(CMD_HALT)

    def read32_cmd(self, cmd: int) -> int:
        return self._data32(self._command(cmd, response_len=5))

    def read_dmem(self, address: int) -> int:
        return self._data32(self._command(CMD_READ_DMEM, self._word(address), response_len=5))

    def write_dmem(self, address: int, value: int) -> None:
        self.ack(CMD_WRITE_DMEM, self._word(address) + self._word(value))

    def write_inst(self, address: int, value: int) -> None:
        self.ack(CMD_WRITE_INST, self._word(address) + self._word(value))


def reg(token: str) -> int:
    token = token.strip().lower()
    if not token.startswith("x"):
        raise ValueError(f"unsupported_register: {token}")
    return int(token[1:])


def imm(token: str) -> int:
    return int(token.strip().lower(), 0)


def encode_addi(rd: int, rs1: int, value: int) -> int:
    return ((value & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | ((rd & 0x1F) << 7) | 0x13


def encode_add(rd: int, rs1: int, rs2: int) -> int:
    return ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((rd & 0x1F) << 7) | 0x33


def encode_lw(rd: int, rs1: int, value: int) -> int:
    return ((value & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | (2 << 12) | ((rd & 0x1F) << 7) | 0x03


def encode_sw(rs1: int, rs2: int, value: int) -> int:
    imm12 = value & 0xFFF
    return (
        ((imm12 >> 5) << 25)
        | ((rs2 & 0x1F) << 20)
        | ((rs1 & 0x1F) << 15)
        | (2 << 12)
        | ((imm12 & 0x1F) << 7)
        | 0x23
    )


def encode_bne(rs1: int, rs2: int, offset: int) -> int:
    value = offset & 0x1FFF
    return (
        (((value >> 12) & 1) << 31)
        | (((value >> 5) & 0x3F) << 25)
        | ((rs2 & 0x1F) << 20)
        | ((rs1 & 0x1F) << 15)
        | (1 << 12)
        | (((value >> 1) & 0xF) << 8)
        | (((value >> 11) & 1) << 7)
        | 0x63
    )


def parse_mem(token: str) -> tuple[int, int]:
    off, rest = token.split("(", 1)
    return imm(off), reg(rest.rstrip(")"))


def assemble_file(path: str) -> list[int]:
    source = (REPO_ROOT / path).read_text(encoding="utf-8").splitlines()
    labels: dict[str, int] = {}
    cleaned: list[tuple[int, str]] = []
    pc = 0
    for raw in source:
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        while ":" in line:
            label, rest = line.split(":", 1)
            labels[label.strip()] = pc
            line = rest.strip()
            if not line:
                break
        if line:
            cleaned.append((pc, line))
            pc += 4

    program: list[int] = []
    for pc, line in cleaned:
        parts = [p.strip() for p in line.replace(",", " ").split() if p.strip()]
        op = parts[0].lower()
        if op == "nop":
            word = NOP
        elif op == "addi":
            word = encode_addi(reg(parts[1]), reg(parts[2]), imm(parts[3]))
        elif op == "add":
            word = encode_add(reg(parts[1]), reg(parts[2]), reg(parts[3]))
        elif op == "lw":
            off, base = parse_mem(parts[2])
            word = encode_lw(reg(parts[1]), base, off)
        elif op == "sw":
            off, base = parse_mem(parts[2])
            word = encode_sw(base, reg(parts[1]), off)
        elif op == "bne":
            word = encode_bne(reg(parts[1]), reg(parts[2]), labels[parts[3]] - pc)
        else:
            raise ValueError(f"unsupported_asm_instruction: {line}")
        program.append(word)
    return program


def builtin_program(name: str) -> tuple[list[int], int]:
    if name == "fib_accel":
        return [
            encode_addi(10, 0, 10),
            0x1005060B,
            encode_sw(0, 12, RESULT_ADDR),
            NOP,
        ], 55

    if name == "fib20_accel":
        return [
            encode_addi(10, 0, 20),
            0x1005060B,
            encode_sw(0, 12, RESULT_ADDR),
            NOP,
        ], FIB20_EXPECTED

    if name == "fib_soft":
        # fib(10): x2=prev, x3=curr, x4=next, x1=count.
        loop_pc = 12
        return [
            encode_addi(1, 0, 10),
            encode_addi(2, 0, 0),
            encode_addi(3, 0, 1),
            encode_add(4, 2, 3),
            encode_addi(2, 3, 0),
            encode_addi(3, 4, 0),
            encode_addi(1, 1, -1),
            encode_bne(1, 0, loop_pc - 28),
            encode_sw(0, 2, RESULT_ADDR),
            NOP,
        ], 55

    if name == "fib20_soft":
        # fib(20): same software loop as fib_soft, with a longer trip count.
        loop_pc = 12
        return [
            encode_addi(1, 0, 20),
            encode_addi(2, 0, 0),
            encode_addi(3, 0, 1),
            encode_add(4, 2, 3),
            encode_addi(2, 3, 0),
            encode_addi(3, 4, 0),
            encode_addi(1, 1, -1),
            encode_bne(1, 0, loop_pc - 28),
            encode_sw(0, 2, RESULT_ADDR),
            NOP,
        ], FIB20_EXPECTED

    raise ValueError(f"unknown_builtin_benchmark: {name}")


def benchmark_program(name: str) -> tuple[list[int], int | None]:
    if name in ASM_BENCHMARKS:
        return assemble_file(ASM_BENCHMARKS[name]), ASM_EXPECTED_RESULTS.get(name)
    return builtin_program(name)


def load_program(client: DebugUartClient, program: list[int], clear_words: int) -> None:
    for idx in range(clear_words):
        client.write_inst(idx * 4, NOP)
    for idx, word in enumerate(program):
        client.write_inst(idx * 4, word)


def run_benchmark(client: DebugUartClient, name: str, timeout_s: float, poll_ms: float, clear_words: int) -> dict[str, int]:
    program, expected = benchmark_program(name)
    client.halt()
    load_program(client, program, clear_words)
    client.write_dmem(RESULT_ADDR, 0)
    client.write_dmem(LOAD_DATA_ADDR, 0)
    client.reset()

    deadline = time.monotonic() + timeout_s
    status = client.read32_cmd(CMD_READ_STATUS)
    if not (status & 1):
        client.run()
    while time.monotonic() < deadline:
        status = client.read32_cmd(CMD_READ_STATUS)
        if status & 1:
            break
        time.sleep(poll_ms / 1000.0)
    else:
        client.halt()
        raise TimeoutError(f"benchmark_timeout: {name}")

    client.halt()
    result = client.read_dmem(RESULT_ADDR)
    cycles = client.read32_cmd(CMD_READ_PERF_CYCLE)
    instret = client.read32_cmd(CMD_READ_PERF_INST)
    if expected is not None and result != expected:
        raise AssertionError(f"result_mismatch: {name} expected=0x{expected:08X} actual=0x{result:08X}")
    return {"result": result, "cycles": cycles, "instret": instret, "program_words": len(program)}


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Run board-level CPU performance benchmark over UART.")
    parser.add_argument("--port", required=True)
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--timeout", type=float, default=1.0)
    parser.add_argument("--bench-timeout", type=float, default=5.0)
    parser.add_argument("--poll-ms", type=float, default=5.0)
    parser.add_argument("--mode-label", default="board-config")
    parser.add_argument("--clear-words", type=int, default=96)
    parser.add_argument(
        "--benchmark",
        action="append",
        choices=sorted(list(ASM_BENCHMARKS) + ["fib_soft", "fib_accel", "fib20_soft", "fib20_accel"]),
        help="Benchmark to run. May be passed multiple times.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    benchmarks = args.benchmark or ["raw_hazard_loop", "load_use_loop", "fib20_soft", "fib20_accel"]
    client = DebugUartClient(args.port, args.baud, args.timeout)
    try:
        client.ping()
        print("PASS ping")
        print("mode_label,benchmark,result_hex,cycles,instret,program_words,cpi")
        for name in benchmarks:
            row = run_benchmark(client, name, args.bench_timeout, args.poll_ms, args.clear_words)
            cpi = row["cycles"] / row["instret"] if row["instret"] else 0.0
            print(
                f"{args.mode_label},{name},0x{row['result']:08X},"
                f"{row['cycles']},{row['instret']},{row['program_words']},{cpi:.3f}"
            )
        return 0
    finally:
        client.close()


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
