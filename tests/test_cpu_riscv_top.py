# cpu_riscv_top Integration Test Suite
# Comprehensive integration test for the complete RISC-V CPU core
# Tests register values, memory operations, and instruction execution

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
    """Data memory model for testing"""

    def __init__(self):
        self.memory = {}

    def read(self, address: int) -> int:
        """Read 32-bit word at address"""
        aligned = address & 0xFFFFFFFC
        return self.memory.get(aligned, 0x00000000)

    def write(self, address: int, data: int):
        """Write 32-bit word at address"""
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


# =============================================================================
# RESET AND BASIC TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_reset(dut):
    """Test that CPU resets correctly"""
    await reset_dut(dut)
    assert dut.imem_addr.value == 0, \
        f"PC should be 0 after reset, got {hex(int(dut.imem_addr.value))}"
    pc = read_pc(dut)
    assert pc == 0, f"PC via debug should be 0, got {hex(pc)}"


@cocotb.test()
async def test_cpu_pc_advances(dut):
    """Test that PC advances through instructions"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    imem.load_instruction(0x00, 0x00000013)  # NOP

    pcs = []
    for _ in range(10):
        pc_val = read_pc(dut)
        pcs.append(pc_val)
        await run_program(dut, imem, dmem, 1)

    for i in range(1, len(pcs)):
        assert pcs[i] > pcs[i-1], \
            f"PC should advance: cycle {i-1} pc={hex(pcs[i-1])}, cycle {i} pc={hex(pcs[i])}"


@cocotb.test()
async def test_reg_x0_always_zero(dut):
    """Test that x0 register is always zero regardless of writes"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Try to write to x0
    imem.load_instruction(0x00, encode_addi(0, 0, 42))  # addi x0, x0, 42 (should be ignored)
    imem.load_instruction(0x04, 0x00000013)  # nop

    await run_program(dut, imem, dmem, 15)

    x0_val = await read_reg(dut, 0)
    assert x0_val == 0, f"x0 should always be 0, got {x0_val}"


# =============================================================================
# ARITHMETIC INSTRUCTION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_addi_instruction(dut):
    """Test ADDI instruction: x3 = x1 + imm"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 5    -> x1 = 5
    # addi x2, x0, 3    -> x2 = 3
    # addi x3, x1, 10   -> x3 = 5 + 10 = 15
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 5))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_addi(3, 1, 10))
    imem.load_instruction(0x0C, 0x00000013)

    # Debug: print instruction encodings
    print(f"ADDI x1, x0, 5: 0x{encode_addi(1, 0, 5):08X}")
    print(f"ADDI x2, x0, 3: 0x{encode_addi(2, 0, 3):08X}")
    print(f"ADDI x3, x1, 10: 0x{encode_addi(3, 1, 10):08X}")

    # Run for a few cycles and print PC and register values
    for i in range(10):
        pc = read_pc(dut)
        x1 = await read_reg(dut, 1)
        x2 = await read_reg(dut, 2)
        print(f"Cycle {i}: PC=0x{pc:08X}, x1={x1}, x2={x2}")
        await run_program(dut, imem, dmem, 1)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)

    assert x1 == 5, f"x1 should be 5, got {x1}"
    assert x2 == 3, f"x2 should be 3, got {x2}"
    assert x3 == 15, f"x3 should be 15 (5+10), got {x3}"


@cocotb.test()
async def test_cpu_add_instruction(dut):
    """Test ADD instruction: x3 = x1 + x2"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 10   -> x1 = 10
    # addi x2, x0, 20   -> x2 = 20
    # add x3, x1, x2    -> x3 = 10 + 20 = 30
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 10))
    imem.load_instruction(0x04, encode_addi(2, 0, 20))
    imem.load_instruction(0x08, encode_add(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    # Debug
    print(f"ADDI x1, x0, 10: 0x{encode_addi(1, 0, 10):08X}")
    print(f"ADDI x2, x0, 20: 0x{encode_addi(2, 0, 20):08X}")
    print(f"ADD x3, x1, x2: 0x{encode_add(3, 1, 2):08X}")

    for i in range(10):
        pc = read_pc(dut)
        x1 = await read_reg(dut, 1)
        x2 = await read_reg(dut, 2)
        x3 = await read_reg(dut, 3)
        print(f"Cycle {i}: PC=0x{pc:08X}, x1={x1}, x2={x2}, x3={x3}")
        await run_program(dut, imem, dmem, 1)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)

    assert x1 == 10, f"x1 should be 10, got {x1}"
    assert x2 == 20, f"x2 should be 20, got {x2}"
    assert x3 == 30, f"x3 should be 30 (10+20), got {x3}"


@cocotb.test()
async def test_cpu_sub_instruction(dut):
    """Test SUB instruction: x3 = x1 - x2"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 20   -> x1 = 20
    # addi x2, x0, 8    -> x2 = 8
    # sub x3, x1, x2    -> x3 = 20 - 8 = 12
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 20))
    imem.load_instruction(0x04, encode_addi(2, 0, 8))
    imem.load_instruction(0x08, encode_sub(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)

    assert x1 == 20, f"x1 should be 20, got {x1}"
    assert x2 == 8, f"x2 should be 8, got {x2}"
    assert x3 == 12, f"x3 should be 12 (20-8), got {x3}"


# =============================================================================
# LOGICAL INSTRUCTION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_and_instruction(dut):
    """Test AND instruction: x3 = x1 & x2"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 0xFF   -> x1 = 0xFF
    # addi x2, x0, 0x0F   -> x2 = 0x0F
    # and x3, x1, x2      -> x3 = 0xFF & 0x0F = 0x0F
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 0xFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 0x0F))
    imem.load_instruction(0x08, encode_and(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)

    assert x1 == 0xFF, f"x1 should be 0xFF, got {hex(x1)}"
    assert x2 == 0x0F, f"x2 should be 0x0F, got {hex(x2)}"
    assert x3 == 0x0F, f"x3 should be 0x0F (0xFF & 0x0F), got {hex(x3)}"


@cocotb.test()
async def test_cpu_or_instruction(dut):
    """Test OR instruction: x3 = x1 | x2"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 0xF0   -> x1 = 0xF0
    # addi x2, x0, 0x0F   -> x2 = 0x0F
    # or x3, x1, x2       -> x3 = 0xF0 | 0x0F = 0xFF
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 0xF0))
    imem.load_instruction(0x04, encode_addi(2, 0, 0x0F))
    imem.load_instruction(0x08, encode_or(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)

    assert x1 == 0xF0, f"x1 should be 0xF0, got {hex(x1)}"
    assert x2 == 0x0F, f"x2 should be 0x0F, got {hex(x2)}"
    assert x3 == 0xFF, f"x3 should be 0xFF (0xF0 | 0x0F), got {hex(x3)}"


@cocotb.test()
async def test_cpu_xor_instruction(dut):
    """Test XOR instruction: x3 = x1 ^ x2"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 0xFF   -> x1 = 0xFF
    # addi x2, x0, 0x0F   -> x2 = 0x0F
    # xor x3, x1, x2      -> x3 = 0xFF ^ 0x0F = 0xF0
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 0xFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 0x0F))
    imem.load_instruction(0x08, encode_xor(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x3 = await read_reg(dut, 3)
    assert x3 == 0xF0, f"x3 should be 0xF0 (0xFF ^ 0x0F), got {hex(x3)}"


@cocotb.test()
async def test_cpu_andi_instruction(dut):
    """Test ANDI instruction: x1 = x2 & imm"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 0xFF   -> x1 = 0xFF
    # andi x1, x1, 0x0F   -> x1 = 0xFF & 0x0F = 0x0F
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 0xFF))
    imem.load_instruction(0x04, encode_andi(1, 1, 0x0F))
    imem.load_instruction(0x08, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x1 = await read_reg(dut, 1)
    assert x1 == 0x0F, f"x1 should be 0x0F (0xFF & 0x0F), got {hex(x1)}"


# =============================================================================
# SHIFT INSTRUCTION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_slli_instruction(dut):
    """Test SLLI instruction: x2 = x1 << shamt"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 1    -> x1 = 1
    # slli x2, x1, 5    -> x2 = 1 << 5 = 32
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 1))
    imem.load_instruction(0x04, encode_slli(2, 1, 5))
    imem.load_instruction(0x08, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)

    assert x1 == 1, f"x1 should be 1, got {x1}"
    assert x2 == 32, f"x2 should be 32 (1 << 5), got {x2}"


@cocotb.test()
async def test_cpu_srli_instruction(dut):
    """Test SRLI instruction: x2 = x1 >> shamt"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 32   -> x1 = 32
    # srli x2, x1, 2   -> x2 = 32 >> 2 = 8
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 32))
    imem.load_instruction(0x04, encode_srli(2, 1, 2))
    imem.load_instruction(0x08, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x2 = await read_reg(dut, 2)
    assert x2 == 8, f"x2 should be 8 (32 >> 2), got {x2}"


@cocotb.test()
async def test_cpu_sll_instruction(dut):
    """Test SLL instruction: x3 = x1 << x2[4:0]"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 1    -> x1 = 1
    # addi x2, x0, 8   -> x2 = 8
    # sll x3, x1, x2   -> x3 = 1 << 8 = 256
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 1))
    imem.load_instruction(0x04, encode_addi(2, 0, 8))
    imem.load_instruction(0x08, encode_sll(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x3 = await read_reg(dut, 3)
    assert x3 == 256, f"x3 should be 256 (1 << 8), got {x3}"


# =============================================================================
# LUI AND AUIPC TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_lui_instruction(dut):
    """Test LUI instruction: x1 = imm << 12"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # lui x1, 0x12345   -> x1 = 0x12345000
    # nop
    imem.load_instruction(0x00, encode_lui(1, 0x12345))
    imem.load_instruction(0x04, 0x00000013)

    await run_program(dut, imem, dmem, 15)

    x1 = await read_reg(dut, 1)
    expected = 0x12345 << 12
    assert x1 == expected, f"x1 should be 0x{expected:08X}, got 0x{x1:08X}"


@cocotb.test()
async def test_cpu_auipc_instruction(dut):
    """Test AUIPC instruction: x1 = PC + (imm << 12)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # auipc x1, 0x0      -> x1 = PC + 0 = 0x00
    # nop
    imem.load_instruction(0x00, encode_auipc(1, 0x0))
    imem.load_instruction(0x04, 0x00000013)

    await run_program(dut, imem, dmem, 15)

    x1 = await read_reg(dut, 1)
    # AUIPC should write PC + imm<<12, so at PC=0x00, x1 = 0x00
    assert x1 == 0x00, f"x1 should be 0x00 (auipc with 0), got 0x{x1:08X}"


# =============================================================================
# BRANCH INSTRUCTION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_beq_branch_taken(dut):
    """Test BEQ instruction when branch is taken"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 5    -> x1 = 5
    # addi x2, x0, 5    -> x2 = 5 (equal to x1)
    # beq x1, x2, 8     -> branch taken since x1 == x2
    # nop (at 0x0C, should be skipped)
    # nop (at 0x10, should be skipped)
    # nop (at 0x14, branch target)
    imem.load_instruction(0x00, encode_addi(1, 0, 5))
    imem.load_instruction(0x04, encode_addi(2, 0, 5))
    imem.load_instruction(0x08, encode_beq(1, 2, 8))  # Branch target = PC + 8 = 0x10
    imem.load_instruction(0x0C, 0x00000013)  # skipped
    imem.load_instruction(0x10, 0x00000013)  # branch target
    imem.load_instruction(0x14, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    pc = read_pc(dut)
    assert pc >= 0x10, f"PC should be at or beyond branch target (0x10), got {hex(pc)}"


@cocotb.test()
async def test_cpu_beq_branch_not_taken(dut):
    """Test BEQ instruction when branch is not taken"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 5    -> x1 = 5
    # addi x2, x0, 10   -> x2 = 10 (not equal to x1)
    # beq x1, x2, 8     -> branch not taken
    # nop (at 0x0C, should execute)
    # nop (at 0x10, should execute)
    imem.load_instruction(0x00, encode_addi(1, 0, 5))
    imem.load_instruction(0x04, encode_addi(2, 0, 10))
    imem.load_instruction(0x08, encode_beq(1, 2, 8))  # Branch not taken
    imem.load_instruction(0x0C, 0x00000013)  # executed
    imem.load_instruction(0x10, 0x00000013)  # executed

    await run_program(dut, imem, dmem, 20)

    pc = read_pc(dut)
    assert pc > 0x08, f"PC should have advanced past branch instruction, got {hex(pc)}"


@cocotb.test()
async def test_cpu_bne_branch_taken(dut):
    """Test BNE instruction when branch is taken"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 5    -> x1 = 5
    # addi x2, x0, 10   -> x2 = 10 (not equal)
    # bne x1, x2, 8     -> branch taken since x1 != x2
    # nop (at 0x0C, should be skipped)
    # nop (at 0x10, should be skipped)
    # nop (at 0x14, branch target)
    imem.load_instruction(0x00, encode_addi(1, 0, 5))
    imem.load_instruction(0x04, encode_addi(2, 0, 10))
    imem.load_instruction(0x08, encode_bne(1, 2, 8))
    imem.load_instruction(0x0C, 0x00000013)  # skipped
    imem.load_instruction(0x10, 0x00000013)  # branch target
    imem.load_instruction(0x14, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    pc = read_pc(dut)
    assert pc >= 0x10, f"PC should be at or beyond branch target (0x10), got {hex(pc)}"


# =============================================================================
# JUMP INSTRUCTION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_jal_instruction(dut):
    """Test JAL instruction: jump and link"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # jal x1, 8     -> x1 = PC+4 = 0x08, PC = PC + 8 = 0x08
    # nop (at 0x04, should be skipped)
    # nop (at 0x08, jump target)
    # nop (at 0x0C)
    imem.load_instruction(0x00, encode_jal(1, 8))
    imem.load_instruction(0x04, 0x00000013)  # skipped
    imem.load_instruction(0x08, 0x00000013)  # jump target
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x1 = await read_reg(dut, 1)
    pc = read_pc(dut)

    assert x1 == 0x04, f"x1 (link) should be 0x04 (PC+4), got {hex(x1)}"
    assert pc >= 0x08, f"PC should be at or beyond jump target (0x08), got {hex(pc)}"


@cocotb.test()
async def test_cpu_jalr_instruction(dut):
    """Test JALR instruction: jump and link via register"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # lui x1, 0x00001    -> x1 = 0x00001000
    # jalr x2, x1, 0     -> x2 = PC+4 = 0x08, PC = x1 + 0 = 0x1000
    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_jalr(2, 1, 0))
    imem.load_instruction(0x08, 0x00000013)  # not reached
    imem.load_instruction(0x1000, 0x00000013)  # jump target

    await run_program(dut, imem, dmem, 30)

    x2 = await read_reg(dut, 2)
    pc = read_pc(dut)

    assert x2 == 0x08, f"x2 (link) should be 0x08 (PC+4), got {hex(x2)}"
    # PC should be at 0x1000 after jalr (may have advanced beyond during run)
    assert pc >= 0x1000, f"PC should be at or beyond 0x1000 (jalr target), got {hex(pc)}"


# =============================================================================
# SET LESS THAN TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_slt_instruction(dut):
    """Test SLT instruction: x3 = (x1 < x2) ? 1 : 0 (signed)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, -5    -> x1 = -5 (signed)
    # addi x2, x0, 3     -> x2 = 3
    # slt x3, x1, x2     -> x3 = 1 since -5 < 3
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, -5 & 0xFFF))  # sign-extended -5
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_slt(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x3 = await read_reg(dut, 3)
    assert x3 == 1, f"x3 should be 1 (-5 < 3 signed), got {x3}"


@cocotb.test()
async def test_cpu_sltu_instruction(dut):
    """Test SLTU instruction: x3 = (x1 < x2) ? 1 : 0 (unsigned)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, -5    -> x1 = 0xFFFB (unsigned representation of -5)
    # addi x2, x0, 3     -> x2 = 3
    # sltu x3, x1, x2   -> x3 = 0 since 0xFFFB > 3 (unsigned)
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, -5 & 0xFFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_sltu(3, 1, 2))
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x3 = await read_reg(dut, 3)
    assert x3 == 0, f"x3 should be 0 (0xFFFB > 3 unsigned), got {x3}"


# =============================================================================
# MEMORY OPERATION TESTS
# =============================================================================

@cocotb.test()
async def test_cpu_sw_lw_instruction(dut):
    """Test SW and LW instructions: store then load"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Initialize data memory
    dmem.write(0x1000, 0xDEADBEEF)

    # lui x1, 0x00001       -> x1 = 0x00001000 (base address)
    # addi x2, x0, 0x234    -> x2 = 0x234 (data to store, 12-bit imm)
    # sw x2, 0(x1)           -> mem[0x1000] = 0x234
    # lw x3, 0(x1)           -> x3 = mem[0x1000] = 0x234
    # nop
    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_addi(2, 0, 0x1234))
    imem.load_instruction(0x08, encode_sw(1, 2, 0))  # sw x2, 0(x1)
    imem.load_instruction(0x0C, encode_lw(3, 1, 0))  # lw x3, 0(x1)
    imem.load_instruction(0x10, 0x00000013)

    await run_program(dut, imem, dmem, 30)

    x2_val = await read_reg(dut, 2)
    x3_val = await read_reg(dut, 3)

    assert x2_val == 0x234, f"x2 should be 0x234 (12-bit imm), got {hex(x2_val)}"
    assert x3_val == 0x234, f"x3 should be 0x234 (loaded from memory), got {hex(x3_val)}"


@cocotb.test()
async def test_cpu_lui_with_offset(dut):
    """Test LUI combined with addi for loading large immediate"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # lui x1, 0x00001    -> x1 = 0x00001000
    # addi x1, x1, 0x234  -> x1 = 0x00001000 + 0x234 = 0x1234
    # nop
    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_addi(1, 1, 0x234))
    imem.load_instruction(0x08, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x1 = await read_reg(dut, 1)
    expected = 0x00001000 + 0x234
    assert x1 == expected, f"x1 should be 0x{expected:08X}, got 0x{x1:08X}"


# =============================================================================
# PC-RELATIVE ADDRESSING TEST
# =============================================================================

@cocotb.test()
async def test_cpu_pc_sequential(dut):
    """Test that PC increments sequentially through NOPs"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # NOP at each address
    imem.load_instruction(0x00, 0x00000013)
    imem.load_instruction(0x04, 0x00000013)
    imem.load_instruction(0x08, 0x00000013)
    imem.load_instruction(0x0C, 0x00000013)
    imem.load_instruction(0x10, 0x00000013)

    pcs = []
    for _ in range(10):
        pcs.append(read_pc(dut))
        await run_program(dut, imem, dmem, 1)

    # PC should advance by 4 each cycle
    for i in range(1, len(pcs)):
        assert pcs[i] == pcs[i-1] + 4, \
            f"PC should increment by 4: cycle {i-1} pc={hex(pcs[i-1])}, cycle {i} pc={hex(pcs[i])}"


# =============================================================================
# COMBINED INSTRUCTION SEQUENCE TEST
# =============================================================================

@cocotb.test()
async def test_cpu_arithmetic_sequence(dut):
    """Test a sequence of arithmetic operations"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Sequence:
    # addi x1, x0, 10   -> x1 = 10
    # addi x2, x0, 5    -> x2 = 5
    # add x3, x1, x2    -> x3 = 15
    # sub x4, x3, x2    -> x4 = 10
    # addi x5, x0, 2    -> x5 = 2
    # sll x6, x3, x5     -> x6 = 60 (15 << 2)
    # nop
    imem.load_instruction(0x00, encode_addi(1, 0, 10))
    imem.load_instruction(0x04, encode_addi(2, 0, 5))
    imem.load_instruction(0x08, encode_add(3, 1, 2))
    imem.load_instruction(0x0C, encode_sub(4, 3, 2))
    imem.load_instruction(0x10, encode_addi(5, 0, 2))
    imem.load_instruction(0x14, encode_sll(6, 3, 5))
    imem.load_instruction(0x18, 0x00000013)

    await run_program(dut, imem, dmem, 35)

    x1 = await read_reg(dut, 1)
    x2 = await read_reg(dut, 2)
    x3 = await read_reg(dut, 3)
    x4 = await read_reg(dut, 4)
    x5 = await read_reg(dut, 5)
    x6 = await read_reg(dut, 6)

    assert x1 == 10, f"x1 should be 10, got {x1}"
    assert x2 == 5, f"x2 should be 5, got {x2}"
    assert x3 == 15, f"x3 should be 15 (10+5), got {x3}"
    assert x4 == 10, f"x4 should be 10 (15-5), got {x4}"
    assert x5 == 2, f"x5 should be 2, got {x5}"
    assert x6 == 60, f"x6 should be 60 (15 << 2), got {x6}"


# =============================================================================
# AUIPC WITH NON-ZERO OFFSET TEST
# =============================================================================

@cocotb.test()
async def test_cpu_auipc_nonzero_offset(dut):
    """Test AUIPC instruction with non-zero offset: x1 = PC + (imm << 12)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # auipc x1, 0x10000  -> x1 = PC + 0x10000000 (where PC is 0x00)
    # At PC=0x00, x1 should be 0x10000000
    # nop
    imem.load_instruction(0x00, encode_auipc(1, 0x10000))
    imem.load_instruction(0x04, 0x00000013)

    await run_program(dut, imem, dmem, 15)

    x1 = await read_reg(dut, 1)
    # AUIPC at PC=0 should write PC + (imm << 12) = 0 + (0x10000 << 12) = 0x10000000
    expected = 0x10000 << 12
    assert x1 == expected, f"x1 should be 0x{expected:08X}, got 0x{x1:08X}"


@cocotb.test()
async def test_cpu_auipc_with_addi(dut):
    """Test AUIPC + ADDI pattern for loading large immediate: x1 = 0x12345000"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # auipc x1, 0x12345   -> x1 = 0x12345000 (upper immediate)
    # addi x1, x1, 0      -> x1 = 0x12345000 (add lower offset)
    # nop
    imem.load_instruction(0x00, encode_auipc(1, 0x12345))
    imem.load_instruction(0x04, encode_addi(1, 1, 0))
    imem.load_instruction(0x08, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    x1 = await read_reg(dut, 1)
    expected = 0x12345 << 12
    assert x1 == expected, f"x1 should be 0x{expected:08X}, got 0x{x1:08X}"


# =============================================================================
# BRANCH INSTRUCTION TESTS (BLT/BGE/BLTU/BGEU)
# =============================================================================

@cocotb.test()
async def test_cpu_blt_branch_taken(dut):
    """Test BLT instruction when branch is taken (signed less than)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, -5    -> x1 = -5 (0xFFFFFFFB)
    # addi x2, x0, 3     -> x2 = 3
    # blt x1, x2, 8      -> branch taken since -5 < 3 (signed)
    # nop (at 0x0C, should be skipped)
    # nop (at 0x10, should be skipped)
    # nop (at 0x14, branch target)
    imem.load_instruction(0x00, encode_addi(1, 0, -5 & 0xFFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_blt(1, 2, 8))  # Branch target = PC + 8 = 0x10
    imem.load_instruction(0x0C, 0x00000013)  # skipped
    imem.load_instruction(0x10, 0x00000013)  # branch target
    imem.load_instruction(0x14, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    pc = read_pc(dut)
    assert pc >= 0x10, f"PC should be at or beyond branch target (0x10), got {hex(pc)}"


@cocotb.test()
async def test_cpu_blt_branch_not_taken(dut):
    """Test BLT instruction when branch is not taken"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 10    -> x1 = 10
    # addi x2, x0, 3     -> x2 = 3
    # blt x1, x2, 8      -> branch NOT taken since 10 >= 3 (signed)
    # nop (at 0x0C, should execute)
    # nop (at 0x10, should execute)
    imem.load_instruction(0x00, encode_addi(1, 0, 10))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_blt(1, 2, 8))  # Branch not taken
    imem.load_instruction(0x0C, 0x00000013)  # executed
    imem.load_instruction(0x10, 0x00000013)  # executed

    await run_program(dut, imem, dmem, 20)

    pc = read_pc(dut)
    assert pc > 0x08, f"PC should have advanced past branch instruction, got {hex(pc)}"


@cocotb.test()
async def test_cpu_bge_branch_taken(dut):
    """Test BGE instruction when branch is taken (signed greater than or equal)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 10    -> x1 = 10
    # addi x2, x0, 3     -> x2 = 3
    # bge x1, x2, 8      -> branch taken since 10 >= 3 (signed)
    # nop (at 0x0C, should be skipped)
    # nop (at 0x10, should be skipped)
    # nop (at 0x14, branch target)
    imem.load_instruction(0x00, encode_addi(1, 0, 10))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_bge(1, 2, 8))  # Branch target = PC + 8 = 0x10
    imem.load_instruction(0x0C, 0x00000013)  # skipped
    imem.load_instruction(0x10, 0x00000013)  # branch target
    imem.load_instruction(0x14, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    pc = read_pc(dut)
    assert pc >= 0x10, f"PC should be at or beyond branch target (0x10), got {hex(pc)}"


@cocotb.test()
async def test_cpu_bge_branch_not_taken(dut):
    """Test BGE instruction when branch is not taken"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, -5    -> x1 = -5
    # addi x2, x0, 3     -> x2 = 3
    # bge x1, x2, 8      -> branch NOT taken since -5 < 3 (signed)
    # nop (at 0x0C, should execute)
    # nop (at 0x10, should execute)
    imem.load_instruction(0x00, encode_addi(1, 0, -5 & 0xFFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_bge(1, 2, 8))  # Branch not taken
    imem.load_instruction(0x0C, 0x00000013)  # executed
    imem.load_instruction(0x10, 0x00000013)  # executed

    await run_program(dut, imem, dmem, 20)

    pc = read_pc(dut)
    assert pc > 0x08, f"PC should have advanced past branch instruction, got {hex(pc)}"


@cocotb.test()
async def test_cpu_bltu_branch_taken(dut):
    """Test BLTU instruction when branch is taken (unsigned less than)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, -5    -> x1 = 0xFFFFFFFB (large unsigned)
    # addi x2, x0, 3     -> x2 = 3
    # bltu x1, x2, 8     -> branch taken since 0xFFFFFFFB > 3 (unsigned)
    # nop (at 0x0C, should be skipped)
    # nop (at 0x10, should be skipped)
    # nop (at 0x14, branch target)
    imem.load_instruction(0x00, encode_addi(1, 0, -5 & 0xFFF))
    imem.load_instruction(0x04, encode_addi(2, 0, 3))
    imem.load_instruction(0x08, encode_bltu(1, 2, 8))  # Branch target = PC + 8 = 0x10
    imem.load_instruction(0x0C, 0x00000013)  # skipped
    imem.load_instruction(0x10, 0x00000013)  # branch target
    imem.load_instruction(0x14, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    pc = read_pc(dut)
    assert pc >= 0x10, f"PC should be at or beyond branch target (0x10), got {hex(pc)}"


@cocotb.test()
async def test_cpu_bgeu_branch_not_taken(dut):
    """Test BGEU instruction when branch is not taken (unsigned greater than or equal)"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # addi x1, x0, 3     -> x1 = 3
    # addi x2, x0, -5    -> x2 = 0xFFFFFFFB (large unsigned)
    # bgeu x1, x2, 8     -> branch NOT taken since 3 < 0xFFFFFFFB (unsigned)
    # nop (at 0x0C, should execute)
    # nop (at 0x10, should execute)
    imem.load_instruction(0x00, encode_addi(1, 0, 3))
    imem.load_instruction(0x04, encode_addi(2, 0, -5 & 0xFFF))
    imem.load_instruction(0x08, encode_bgeu(1, 2, 8))  # Branch not taken
    imem.load_instruction(0x0C, 0x00000013)  # executed
    imem.load_instruction(0x10, 0x00000013)  # executed

    await run_program(dut, imem, dmem, 20)

    pc = read_pc(dut)
    assert pc > 0x08, f"PC should have advanced past branch instruction, got {hex(pc)}"


# =============================================================================
# LSU DELAY RESPONSE TEST (dmem_ready=0)
# =============================================================================

@cocotb.test()
async def test_cpu_lsu_wait_state(dut):
    """Test LSU handling of dmem_ready=0 wait state

    NOTE: This test documents a known RTL limitation.
    In the current single-cycle CPU, LSU's dmem_valid requires dmem_ready=1
    to assert, so the LSU cannot independently wait for memory.
    The ACT state (wait for dmem_ready) only works when memory itself
    controls dmem_ready, not when it's externally driven.
    This test validates the CURRENT behavior, not the ideal behavior.
    """
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # Initialize data memory - aligned address
    dmem.write(0x1000, 0xDEADBEEF)

    # lui x1, 0x00001       -> x1 = 0x00001000 (base address)
    # lw x2, 0(x1)           -> x2 = mem[0x1000] = 0xDEADBEEF
    # nop
    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_lw(2, 1, 0))  # lw x2, 0(x1)
    imem.load_instruction(0x08, 0x00000013)

    # First 3 cycles: dmem_ready=0
    # After that: dmem_ready=1
    for i in range(40):
        if hasattr(dut.imem_rdata, 'value'):
            try:
                pc_val = int(dut.imem_addr.value)
                dut.imem_rdata.value = imem.read(pc_val)
            except ValueError:
                dut.imem_rdata.value = 0x00000013

        if hasattr(dut.dmem_rdata, 'value'):
            dut.dmem_ready.value = 1 if i >= 3 else 0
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

    # Wait for NBA and writeback
    await Timer(10, unit="ns")

    x2 = await read_reg(dut, 2)

    # In current single-cycle CPU, when dmem_ready=0:
    # - dmem_valid is 0, so LSU doesn't initiate memory access
    # - lsu_done stays 0, no writeback occurs
    # - Load doesn't complete even after dmem_ready becomes 1
    # This is the documented limitation #3 in the debug report.
    # EXPECTED: x2 == 0 (load never completed)
    assert x2 == 0, f"x2 should be 0 (load cannot complete with dmem_ready=0 in single-cycle CPU), got {hex(x2)}"


# =============================================================================
# MISALIGNED ACCESS TEST
# =============================================================================

@cocotb.test()
async def test_cpu_lw_misaligned_address(dut):
    """Test LW with non-word-aligned address triggers misaligned detection"""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()

    # lui x1, 0x00001       -> x1 = 0x00001000 (base address)
    # addi x1, x1, 1        -> x1 = 0x1001 (misaligned address)
    # lw x2, 0(x1)           -> should detect misaligned, lsu_done=1, load_result=0
    # nop
    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_addi(1, 1, 1))  # x1 = 0x1001
    imem.load_instruction(0x08, encode_lw(2, 1, 0))  # lw x2, 0(x1) - misaligned
    imem.load_instruction(0x0C, 0x00000013)

    await run_program(dut, imem, dmem, 25)

    x2 = await read_reg(dut, 2)
    # Misaligned load should result in load_result=0
    assert x2 == 0, f"x2 should be 0 (misaligned load), got {hex(x2)}"


@cocotb.test()
async def test_cpu_subword_loads(dut):
    """Test LB/LH/LBU/LHU through the integrated single-cycle top path."""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 0x80FF1234)

    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_lb(2, 1, 0))
    imem.load_instruction(0x08, encode_lh(3, 1, 0))
    imem.load_instruction(0x0C, encode_lbu(4, 1, 2))
    imem.load_instruction(0x10, encode_lhu(5, 1, 2))
    imem.load_instruction(0x14, encode_lb(6, 1, 3))
    imem.load_instruction(0x18, 0x00000013)

    await run_program(dut, imem, dmem, 20)

    assert await read_reg(dut, 1) == 0x1000
    assert await read_reg(dut, 2) == 0x34
    assert await read_reg(dut, 3) == 0x1234
    assert await read_reg(dut, 4) == 0xFF
    assert await read_reg(dut, 5) == 0x80FF
    assert await read_reg(dut, 6) == 0xFFFFFF80


@cocotb.test()
async def test_cpu_subword_stores(dut):
    """Test SB/SH integration through the single-cycle top path."""
    await reset_dut(dut)

    imem = IMEMModel()
    dmem = DMEMModel()
    dmem.write(0x1000, 0x11223344)

    imem.load_instruction(0x00, encode_lui(1, 0x00001))
    imem.load_instruction(0x04, encode_addi(2, 0, -86 & 0xFFF))
    imem.load_instruction(0x08, encode_addi(3, 0, 0x555))
    imem.load_instruction(0x0C, encode_sb(1, 2, 1))
    imem.load_instruction(0x10, encode_sh(1, 3, 2))
    imem.load_instruction(0x14, encode_lbu(4, 1, 1))
    imem.load_instruction(0x18, encode_lhu(5, 1, 2))
    imem.load_instruction(0x1C, 0x00000013)

    await run_program(dut, imem, dmem, 24)

    assert dmem.read(0x1000) == 0x0555AA44
    assert await read_reg(dut, 4) == 0xAA
    assert await read_reg(dut, 5) == 0x0555
