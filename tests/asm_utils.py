from pathlib import Path

from cpu_riscv_top_utils import (
    encode_add,
    encode_addi,
    encode_bne,
    encode_lw,
    encode_sw,
)


NOP = 0x00000013


TESTS_DIR = Path(__file__).resolve().parent


def _strip_comment(line: str) -> str:
    return line.split("#", 1)[0].split("//", 1)[0].strip()


def _parse_reg(token: str) -> int:
    token = token.strip().lower()
    if not token.startswith("x"):
        raise ValueError(f"unsupported register token: {token}")
    return int(token[1:], 10)


def _parse_imm(token: str) -> int:
    return int(token.strip().lower(), 0)


def _parse_mem_operand(token: str) -> tuple[int, int]:
    offset_str, rest = token.strip().lower().split("(", 1)
    base_str = rest.rstrip(")")
    return _parse_imm(offset_str), _parse_reg(base_str)


def assemble_program(source_path: str | Path, base_addr: int = 0x00000000) -> list[tuple[int, int]]:
    source_path = Path(source_path)
    if not source_path.is_absolute():
        source_path = TESTS_DIR.parent / source_path
    raw_lines = source_path.read_text(encoding="utf-8").splitlines()

    cleaned = []
    labels: dict[str, int] = {}
    pc = base_addr

    for raw in raw_lines:
        line = _strip_comment(raw)
        if not line:
            continue
        while ":" in line:
            label, rest = line.split(":", 1)
            labels[label.strip()] = pc
            line = rest.strip()
            if not line:
                break
        if not line:
            continue
        cleaned.append((pc, line))
        pc += 4

    program: list[tuple[int, int]] = []
    for pc, line in cleaned:
        parts = [part.strip() for part in line.replace(",", " ").split() if part.strip()]
        mnemonic = parts[0].lower()

        if mnemonic == "nop":
            instr = NOP
        elif mnemonic == "addi":
            instr = encode_addi(_parse_reg(parts[1]), _parse_reg(parts[2]), _parse_imm(parts[3]))
        elif mnemonic == "add":
            instr = encode_add(_parse_reg(parts[1]), _parse_reg(parts[2]), _parse_reg(parts[3]))
        elif mnemonic == "lw":
            imm, rs1 = _parse_mem_operand(parts[2])
            instr = encode_lw(_parse_reg(parts[1]), rs1, imm)
        elif mnemonic == "sw":
            imm, rs1 = _parse_mem_operand(parts[2])
            instr = encode_sw(rs1, _parse_reg(parts[1]), imm)
        elif mnemonic == "bne":
            target = labels[parts[3]]
            instr = encode_bne(_parse_reg(parts[1]), _parse_reg(parts[2]), target - pc)
        else:
            raise ValueError(f"unsupported benchmark asm instruction: {mnemonic}")

        program.append((pc, instr))

    return program
