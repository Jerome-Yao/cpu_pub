# CPU RISC-V Top Test Utilities
# Reusable utility functions and classes for testing cpu_riscv_top

import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge
from cocotb.utils import get_sim_time


class IMEMModel:
    """Instruction memory model for testing"""

    def __init__(self):
        self.memory = {}

    def load_instruction(self, address: int, instruction: int):
        """Load a 32-bit instruction at address"""
        self.memory[address] = instruction & 0xFFFFFFFF

    def read(self, address: int) -> int:
        """Read instruction at address"""
        return self.memory.get(address, 0x00000013)  # Default: ADDI x0, x0, 0 (NOP)


class DMEMModel:
    """Data memory model with MMIO support for testing"""

    MMIO_BASE = 0xFFFF0000
    KEYBOARD_DATA   = 0x0
    KEYBOARD_STATUS = 0x4
    LED_CTRL        = 0x8

    def __init__(self):
        self.memory = {}
        self.keycode_queue = []
        self.led_state = 0

    def _is_mmio(self, address: int) -> bool:
        return (address >> 16) == 0xFFFF

    def _handle_mmio_read(self, address: int) -> int:
        offset = address & 0xF
        if offset == self.KEYBOARD_DATA:
            key_valid = 1 if self.keycode_queue else 0
            keycode = self.keycode_queue[0] if self.keycode_queue else 0
            if self.keycode_queue:
                self.keycode_queue.pop(0)
            return (key_valid << 8) | keycode
        elif offset == self.KEYBOARD_STATUS:
            return 1 if self.keycode_queue else 0
        elif offset == self.LED_CTRL:
            return self.led_state & 0x3F
        return 0

    def _handle_mmio_write(self, address: int, data: int):
        offset = address & 0xF
        if offset == self.LED_CTRL:
            self.led_state = data & 0x3F

    def queue_keycode(self, keycode: int):
        self.keycode_queue.append(keycode & 0xFF)

    def read(self, address: int) -> int:
        if self._is_mmio(address):
            return self._handle_mmio_read(address)
        aligned = address & 0xFFFFFFFC
        return self.memory.get(aligned, 0x00000000)

    def write(self, address: int, data: int):
        if self._is_mmio(address):
            self._handle_mmio_write(address, data)
            return
        aligned = address & 0xFFFFFFFC
        self.memory[aligned] = data & 0xFFFFFFFF


# RISC-V Instruction Encodings (RV32I)
def encode_lui(instr_rd: int, imm: int) -> int:
    """LUI instruction: lui rd, imm"""
    return ((imm & 0xFFFFF) << 12) | ((instr_rd & 0x1F) << 7) | 0x37


def encode_auipc(instr_rd: int, imm: int) -> int:
    """AUIPC instruction: auipc rd, imm"""
    return ((imm & 0xFFFFF) << 12) | ((instr_rd & 0x1F) << 7) | 0x17


def encode_jal(instr_rd: int, imm: int) -> int:
    """JAL instruction: jal rd, imm"""
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3FF) << 21) | \
           (((imm >> 11) & 1) << 20) | (((imm >> 12) & 0xFF) << 12) | \
           ((instr_rd & 0x1F) << 7) | 0x6F


def encode_jalr(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """JALR instruction: jalr rd, rs1, imm"""
    return (((imm >> 11) & 1) << 31) | (((imm >> 1) & 0x7FF) << 20) | \
           ((instr_rs1 & 0x1F) << 15) | (0 << 12) | \
           ((instr_rd & 0x1F) << 7) | 0x67


def _encode_btype(rs1: int, rs2: int, offset: int, funct3: int) -> int:
    """Standard RISC-V B-type encoding (BEQ/BNE/BLT/BGE/BLTU/BGEU).

    B-type layout: imm[12|10:5] rs2 rs1 funct3 imm[4:1|11] opcode
    """
    b_imm_12 = (offset >> 12) & 1
    b_imm_11 = (offset >> 11) & 1
    b_imm_10_5 = (offset >> 5) & 0x3F
    b_imm_4_1 = (offset >> 1) & 0xF
    return (b_imm_12 << 31) | (b_imm_10_5 << 25) | \
           ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | (b_imm_4_1 << 8) | (b_imm_11 << 7) | 0x63


def encode_beq(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BEQ instruction: beq rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 0)


def encode_bne(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BNE instruction: bne rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 1)


def encode_blt(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BLT instruction: blt rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 4)


def encode_bge(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BGE instruction: bge rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 5)


def encode_addi(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """ADDI instruction: addi rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (0 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_slti(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """SLTI instruction: slti rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (2 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_sltiu(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """SLTIU instruction: sltiu rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (3 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_xori(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """XORI instruction: xori rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (4 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_ori(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """ORI instruction: ori rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (6 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_andi(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """ANDI instruction: andi rd, rs1, imm"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (7 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_add(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """ADD instruction: add rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (0 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_sub(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SUB instruction: sub rd, rs1, rs2"""
    return (0x20 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (0 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_sll(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SLL instruction: sll rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (1 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_slt(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SLT instruction: slt rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (2 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_sltu(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SLTU instruction: sltu rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (3 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_xor(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """XOR instruction: xor rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (4 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_srl(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SRL instruction: srl rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (5 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_sra(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """SRA instruction: sra rd, rs1, rs2"""
    return (0x20 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (5 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_or(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """OR instruction: or rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (6 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_and(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """AND instruction: and rd, rs1, rs2"""
    return (0 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (7 << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_mext(instr_rd: int, instr_rs1: int, instr_rs2: int, funct3: int) -> int:
    """RV32M R-type instruction with funct7=0000001."""
    return (1 << 25) | ((instr_rs2 & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((instr_rd & 0x1F) << 7) | 0x33


def encode_mul(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """MUL instruction: mul rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 0)


def encode_mulh(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """MULH instruction: mulh rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 1)


def encode_mulhsu(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """MULHSU instruction: mulhsu rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 2)


def encode_mulhu(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """MULHU instruction: mulhu rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 3)


def encode_div(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """DIV instruction: div rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 4)


def encode_divu(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """DIVU instruction: divu rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 5)


def encode_rem(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """REM instruction: rem rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 6)


def encode_remu(instr_rd: int, instr_rs1: int, instr_rs2: int) -> int:
    """REMU instruction: remu rd, rs1, rs2"""
    return encode_mext(instr_rd, instr_rs1, instr_rs2, 7)


def encode_slli(instr_rd: int, instr_rs1: int, shamt: int) -> int:
    """SLLI instruction: slli rd, rs1, shamt"""
    return ((shamt & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (1 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_srli(instr_rd: int, instr_rs1: int, shamt: int) -> int:
    """SRLI instruction: srli rd, rs1, shamt"""
    return ((shamt & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (5 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_srai(instr_rd: int, instr_rs1: int, shamt: int) -> int:
    """SRAI instruction: srai rd, rs1, shamt"""
    return (0x20 << 25) | ((shamt & 0x1F) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (5 << 12) | ((instr_rd & 0x1F) << 7) | 0x13


def encode_lw(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """LW instruction: lw rd, imm(rs1)"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (2 << 12) | ((instr_rd & 0x1F) << 7) | 0x03


def encode_lb(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """LB instruction: lb rd, imm(rs1)"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (0 << 12) | ((instr_rd & 0x1F) << 7) | 0x03


def encode_lh(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """LH instruction: lh rd, imm(rs1)"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (1 << 12) | ((instr_rd & 0x1F) << 7) | 0x03


def encode_lbu(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """LBU instruction: lbu rd, imm(rs1)"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (4 << 12) | ((instr_rd & 0x1F) << 7) | 0x03


def encode_lhu(instr_rd: int, instr_rs1: int, imm: int) -> int:
    """LHU instruction: lhu rd, imm(rs1)"""
    return ((imm & 0xFFF) << 20) | ((instr_rs1 & 0x1F) << 15) | \
           (5 << 12) | ((instr_rd & 0x1F) << 7) | 0x03


def encode_sb(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """SB instruction: sb rs2, imm(rs1)"""
    imm12 = imm & 0xFFF
    return (((imm12 >> 5) & 0x7F) << 25) | ((instr_rs2 & 0x1F) << 20) | \
           ((instr_rs1 & 0x1F) << 15) | (0 << 12) | ((imm12 & 0x1F) << 7) | 0x23


def encode_sh(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """SH instruction: sh rs2, imm(rs1)"""
    imm12 = imm & 0xFFF
    return (((imm12 >> 5) & 0x7F) << 25) | ((instr_rs2 & 0x1F) << 20) | \
           ((instr_rs1 & 0x1F) << 15) | (1 << 12) | ((imm12 & 0x1F) << 7) | 0x23


def encode_sw(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """SW instruction: sw rs2, imm(rs1)"""
    imm12 = imm & 0xFFF
    return (((imm12 >> 5) & 0x7F) << 25) | ((instr_rs2 & 0x1F) << 20) | \
           ((instr_rs1 & 0x1F) << 15) | (2 << 12) | ((imm12 & 0x1F) << 7) | 0x23


def encode_bltu(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BLTU instruction: bltu rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 6)


def encode_bgeu(instr_rs1: int, instr_rs2: int, imm: int) -> int:
    """BGEU instruction: bgeu rs1, rs2, offset"""
    return _encode_btype(instr_rs1, instr_rs2, imm, 7)


# ---------------- SYSTEM / CSR / trap ----------------

def encode_ecall() -> int:
    """ECALL: opcode=0x73, funct3=0, imm12=0x000"""
    return 0x00000073


def encode_mret() -> int:
    """MRET: opcode=0x73, funct3=0, imm12=0x302"""
    return 0x30200073


def _encode_csr(rd: int, rs1: int, csr_addr: int, funct3: int) -> int:
    return ((csr_addr & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | 0x73


def encode_csrrw(rd: int, csr_addr: int, rs1: int) -> int:
    """CSRRW rd, csr, rs1: rd <= csr_old, csr <= rs1"""
    return _encode_csr(rd, rs1, csr_addr, 1)


def encode_csrrs(rd: int, csr_addr: int, rs1: int) -> int:
    """CSRRS rd, csr, rs1: rd <= csr_old, csr <= csr_old | rs1"""
    return _encode_csr(rd, rs1, csr_addr, 2)


def encode_csrrc(rd: int, csr_addr: int, rs1: int) -> int:
    """CSRRC rd, csr, rs1: rd <= csr_old, csr <= csr_old & ~rs1"""
    return _encode_csr(rd, rs1, csr_addr, 3)


async def reset_dut(dut, cycles: int = 5):
    """Reset the CPU"""
    if hasattr(dut, "mode"):
        dut.mode.value = 0
    if hasattr(dut, "dbg_pause_req"):
        dut.dbg_pause_req.value = 0
    if hasattr(dut, "dbg_step_req"):
        dut.dbg_step_req.value = 0
    if hasattr(dut, "dbg_continue_req"):
        dut.dbg_continue_req.value = 0
    if hasattr(dut, "dbg_snapshot_req"):
        dut.dbg_snapshot_req.value = 0
    dut.rst_n.value = 0
    for _ in range(cycles):
        dut.clk.value = 0
        await Timer(1, unit="ns")
        dut.clk.value = 1
        await Timer(1, unit="ns")
    dut.rst_n.value = 1
    dut.clk.value = 0
    await Timer(1, unit="ns")


async def clock_tick(dut):
    """Single clock cycle"""
    dut.clk.value = 0
    await Timer(1, unit="ns")
    dut.clk.value = 1
    await Timer(1, unit="ns")
    dut.clk.value = 0
    await Timer(1, unit="ns")


async def run_program(dut, imem: IMEMModel, dmem: DMEMModel, num_cycles: int, sync_read: bool = True):
    """Run the CPU for a number of cycles with memory models

    Args:
        dut: The DUT object
        imem: Instruction memory model
        dmem: Data memory model
        num_cycles: Number of cycles to run
        sync_read: If True, adds extra clock tick to ensure writes complete before returning
    """
    for _ in range(num_cycles):
        if hasattr(dut.imem_rdata, 'value'):
            try:
                pc_val = int(dut.imem_addr.value)
                dut.imem_rdata.value = imem.read(pc_val)
            except ValueError:
                dut.imem_rdata.value = 0x00000013

        if hasattr(dut.dmem_rdata, 'value'):
            dut.dmem_ready.value = 1
            await Timer(1, unit="ns")
            try:
                if int(dut.dmem_valid.value):
                    addr_val = int(dut.dmem_addr.value)
                    dut.dmem_rdata.value = dmem.read(addr_val)
                    await Timer(1, unit="ns")
                    if int(dut.dmem_we.value):
                        dmem.write(addr_val, int(dut.dmem_wdata.value))
                    else:
                        dut.dmem_rdata.value = dmem.read(addr_val)
                else:
                    dut.dmem_rdata.value = 0
            except ValueError:
                dut.dmem_rdata.value = 0

        await clock_tick(dut)

    # Wait for NBA assignments to settle so reads return latest values
    if sync_read:
        await Timer(1, unit="ns")


async def read_reg(dut, reg_idx: int) -> int:
    """Read a register value using debug interface"""
    try:
        dut.dbg_reg_addr.value = reg_idx
        await Timer(1, unit="ns")
        return int(dut.dbg_reg_data.value)
    except (ValueError, AttributeError):
        return 0


def read_pc(dut) -> int:
    """Read current PC value"""
    try:
        return int(dut.dbg_pc.value)
    except ValueError:
        return 0


async def dump_cpu_state(dut) -> dict:
    """Dump current CPU state for debugging

    Returns:
        dict with pc, registers (x0-x31)
    """
    state = {
        'pc': read_pc(dut),
        'registers': {},
    }
    for i in range(32):
        state['registers'][f'x{i}'] = await read_reg(dut, i)
    return state


async def verify_registers(dut, expected: dict):
    """Verify multiple register values match expected

    Args:
        dut: The DUT object
        expected: Dict of {reg_idx: expected_value, ...} where reg_idx is 0-31

    Raises:
        AssertionError: If any register value doesn't match
    """
    for reg_idx, expected_val in expected.items():
        actual_val = await read_reg(dut, reg_idx)
        reg_name = f'x{reg_idx}'
        assert actual_val == expected_val, \
            f"{reg_name} mismatch: expected {expected_val}, got {actual_val}"


async def run_until_deadloop(dut, imem: IMEMModel, dmem: DMEMModel,
                              max_cycles: int = 1000, stable_cycles: int = 3) -> bool:
    """Run CPU until PC remains unchanged for consecutive cycles (dead loop detected).

    A dead loop is defined as the PC holding the same value for `stable_cycles`
    consecutive cycles. This is the program termination signal — the test program
    should end with a self-jump (e.g. ``jal x0, 0``) when computation is complete.

    Args:
        dut: The DUT object (cpu_riscv_top instance)
        imem: Instruction memory model
        dmem: Data memory model
        max_cycles: Maximum cycles to run before giving up (safety timeout)
        stable_cycles: Number of consecutive identical PC values to treat as dead loop

    Returns:
        True if dead loop detected, False if max_cycles exceeded (timeout)
    """
    prev_pc = -1
    same_count = 0

    for __ in range(max_cycles):
        if hasattr(dut.imem_rdata, 'value'):
            try:
                pc_val = int(dut.imem_addr.value)
                dut.imem_rdata.value = imem.read(pc_val)
            except ValueError:
                dut.imem_rdata.value = 0x00000013

        if hasattr(dut.dmem_rdata, 'value'):
            dut.dmem_ready.value = 1
            await Timer(1, unit="ns")
            try:
                if int(dut.dmem_valid.value):
                    addr_val = int(dut.dmem_addr.value)
                    if int(dut.dmem_we.value):
                        dmem.write(addr_val, int(dut.dmem_wdata.value))
                    else:
                        dut.dmem_rdata.value = dmem.read(addr_val)
                else:
                    dut.dmem_rdata.value = 0
            except ValueError:
                dut.dmem_rdata.value = 0

        await clock_tick(dut)

        pc_val = read_pc(dut)
        if pc_val == prev_pc:
            same_count += 1
            if same_count >= stable_cycles:
                await Timer(1, unit="ns")
                return True
        else:
            same_count = 0
        prev_pc = pc_val

    return False
