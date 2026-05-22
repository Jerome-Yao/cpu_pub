#!/usr/bin/env python3
"""Assemble assembly/batch_test.asm into assembly/batch_test.hex.

This is a small project-local assembler for the fixed batch service program.
It intentionally supports only the instruction subset used by batch_test.asm.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = REPO_ROOT / "assembly" / "batch_test.asm"
DEFAULT_OUTPUT = REPO_ROOT / "assembly" / "batch_test.hex"
DEFAULT_VIVADO_OUTPUT = (
    REPO_ROOT
    / "cpu-riscv_vivado"
    / "cpu-riscv.srcs"
    / "sources_1"
    / "new"
    / "batch_test.mem"
)


R_TYPE = {
    "add": (0b000, 0b0000000),
    "sub": (0b000, 0b0100000),
    "and": (0b111, 0b0000000),
    "sll": (0b001, 0b0000000),
    "sra": (0b101, 0b0100000),
}


def reg(token: str) -> int:
    token = token.strip()
    if not re.fullmatch(r"x([0-9]|[12][0-9]|3[01])", token):
        raise ValueError(f"unsupported_register: {token}")
    return int(token[1:])


def imm(token: str) -> int:
    return int(token.strip(), 0)


def strip_line(line: str) -> str:
    return line.split("#", 1)[0].strip()


def tokenize_inst(line: str) -> list[str]:
    line = line.replace(",", " ")
    line = line.replace("(", " ")
    line = line.replace(")", " ")
    return [part for part in line.split() if part]


def load_program(path: Path) -> tuple[list[tuple[int, str]], dict[str, int]]:
    pc = 0
    labels: dict[str, int] = {}
    program: list[tuple[int, str]] = []

    for raw in path.read_text(encoding="utf-8").splitlines():
        line = strip_line(raw)
        if not line or line.startswith(".equ"):
            continue
        while ":" in line:
            label, rest = line.split(":", 1)
            label = label.strip()
            if not label:
                raise ValueError(f"empty_label: {raw}")
            labels[label] = pc
            line = rest.strip()
            if not line:
                break
        if not line:
            continue
        program.append((pc, line))
        pc += 4

    return program, labels


def signed(value: int, bits: int) -> int:
    min_value = -(1 << (bits - 1))
    max_value = (1 << (bits - 1)) - 1
    if value < min_value or value > max_value:
        raise ValueError(f"immediate_out_of_range: value={value}, bits={bits}")
    return value & ((1 << bits) - 1)


def encode_r(funct7: int, rs2: int, rs1: int, funct3: int, rd: int) -> int:
    return (
        (funct7 << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (funct3 << 12)
        | (rd << 7)
        | 0x33
    )


def encode_i(opcode: int, funct3: int, rd: int, rs1: int, imm_value: int) -> int:
    imm12 = signed(imm_value, 12)
    return (imm12 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def encode_s(funct3: int, rs2: int, rs1: int, imm_value: int) -> int:
    imm12 = signed(imm_value, 12)
    return (
        ((imm12 >> 5) << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (funct3 << 12)
        | ((imm12 & 0x1F) << 7)
        | 0x23
    )


def encode_b(funct3: int, rs1: int, rs2: int, offset: int) -> int:
    if offset % 2 != 0:
        raise ValueError(f"branch_offset_unaligned: {offset}")
    imm13 = signed(offset, 13)
    return (
        (((imm13 >> 12) & 0x1) << 31)
        | (((imm13 >> 5) & 0x3F) << 25)
        | (rs2 << 20)
        | (rs1 << 15)
        | (funct3 << 12)
        | (((imm13 >> 1) & 0xF) << 8)
        | (((imm13 >> 11) & 0x1) << 7)
        | 0x63
    )


def encode_u(opcode: int, rd: int, imm20: int) -> int:
    if imm20 < 0 or imm20 > 0xFFFFF:
        raise ValueError(f"u_immediate_out_of_range: {imm20}")
    return (imm20 << 12) | (rd << 7) | opcode


def encode_j(rd: int, offset: int) -> int:
    if offset % 2 != 0:
        raise ValueError(f"jal_offset_unaligned: {offset}")
    imm21 = signed(offset, 21)
    return (
        (((imm21 >> 20) & 0x1) << 31)
        | (((imm21 >> 1) & 0x3FF) << 21)
        | (((imm21 >> 11) & 0x1) << 20)
        | (((imm21 >> 12) & 0xFF) << 12)
        | (rd << 7)
        | 0x6F
    )


def assemble_one(pc: int, line: str, labels: dict[str, int]) -> int:
    if line.startswith(".word"):
        return imm(line.split(None, 1)[1]) & 0xFFFFFFFF

    parts = tokenize_inst(line)
    op = parts[0]

    if op in R_TYPE:
        if len(parts) != 4:
            raise ValueError(f"bad_r_type: {line}")
        funct3, funct7 = R_TYPE[op]
        return encode_r(funct7, reg(parts[3]), reg(parts[2]), funct3, reg(parts[1]))

    if op == "addi":
        return encode_i(0x13, 0b000, reg(parts[1]), reg(parts[2]), imm(parts[3]))
    if op == "lw":
        return encode_i(0x03, 0b010, reg(parts[1]), reg(parts[3]), imm(parts[2]))
    if op == "jalr":
        return encode_i(0x67, 0b000, reg(parts[1]), reg(parts[2]), imm(parts[3]))
    if op == "sw":
        return encode_s(0b010, reg(parts[1]), reg(parts[3]), imm(parts[2]))
    if op == "beq":
        target = labels[parts[3]]
        return encode_b(0b000, reg(parts[1]), reg(parts[2]), target - pc)
    if op == "lui":
        return encode_u(0x37, reg(parts[1]), imm(parts[2]))
    if op == "auipc":
        return encode_u(0x17, reg(parts[1]), imm(parts[2]))
    if op == "jal":
        target = labels[parts[2]]
        return encode_j(reg(parts[1]), target - pc)

    raise ValueError(f"unsupported_instruction: {line}")


def assemble(path: Path) -> list[str]:
    program, labels = load_program(path)
    words = [assemble_one(pc, line, labels) for pc, line in program]
    return [f"{word:08x}" for word in words]


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Assemble batch_test.asm to batch_test.hex.")
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument(
        "--vivado-output",
        type=Path,
        default=DEFAULT_VIVADO_OUTPUT,
        help="Second copy used by Vivado synthesis next to instruction_memory.v.",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Do not write; fail if output copies are not already up to date.",
    )
    return parser.parse_args(argv)


def main(argv: list[str]) -> int:
    args = parse_args(argv)
    generated = "\n".join(assemble(args.input)) + "\n"

    if args.check:
        paths = [args.output, args.vivado_output]
        for path in paths:
            if not path.exists():
                print(f"hex_missing: {path}", file=sys.stderr)
                return 1
            existing = path.read_text(encoding="utf-8")
            if existing != generated:
                print(f"hex_out_of_date: {path}", file=sys.stderr)
                return 1
        print("hex_up_to_date:")
        for path in paths:
            print(f"  {path}")
        return 0

    args.output.write_text(generated, encoding="utf-8", newline="\n")
    args.vivado_output.write_text(generated, encoding="utf-8", newline="\n")
    print(f"wrote {args.output}")
    print(f"wrote {args.vivado_output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
