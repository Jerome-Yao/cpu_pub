# Specification: cpu_riscv_top

**Module**: cpu_riscv_top
**Packet**: TOP-001
**Status**: Draft
**Last Updated**: 2026-04-27

## Overview

Top-level integration module for RISC-V CPU that combines all baseline modules into a coherent single-cycle core. Debug interface signals are reserved for future UART debug module.

## Interface

### External Pins

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| clk | 1 | Input | System clock |
| rst_n | 1 | Input | Active-low reset |
| mode | 1 | Input | 0=single-cycle, 1=pipeline (reset-only switch) |

### Instruction Memory Interface

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| imem_addr | 32 | Output | Instruction memory address |
| imem_rdata | 32 | Input | Instruction memory read data |
| imem_valid | 1 | Output | Instruction fetch valid |

### Data Memory Interface

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| dmem_addr | 32 | Output | Data memory address |
| dmem_wdata | 32 | Output | Data memory write data |
| dmem_rdata | 32 | Input | Data memory read data |
| dmem_we | 1 | Output | Data memory write enable |
| dmem_valid | 1 | Output | Data memory request valid |
| dmem_ready | 1 | Input | Data memory ready |

### Debug Interface (Reserved)

| Signal | Width | Direction | Description |
|--------|-------|-----------|-------------|
| dbg_pc | 32 | Output | Current PC for debugging |
| dbg_halted | 1 | Output | CPU halted status |

## Architecture

### Single-Cycle Data Path

1. **Fetch**: fetch_unit updates PC, outputs PC to imem_addr
2. **Decode**: decode_unit extracts instruction fields, controller generates control signals
3. **Read**: regfile reads rs1 and rs2 values
4. **Execute**: imm_gen generates immediate, ALU performs operation
5. **Memory**: lsu handles load/store if needed
6. **Writeback**: wb_mux selects result source, regfile writes back

### Control Signal Routing

| Signal | Source | Destination | Description |
|--------|--------|-------------|-------------|
| alu_op | controller | alu | ALU operation select |
| src2_is_imm | controller | alu (src2 mux) | Select imm vs rs2 |
| reg_write_en | controller | regfile.wr_en | Register write enable |
| is_branch | controller | bju | Branch operation indicator |
| is_jal | controller | bju | JAL operation indicator |
| is_jalr | controller | bju | JALR operation indicator |
| lsu_valid | controller | lsu | LSU operation valid |
| is_load | controller | lsu | Load operation |
| is_store | controller | lsu | Store operation |
| wb_sel | controller | wb_mux | Writeback source select |
| imm_sel | decode_unit | imm_gen | Immediate format select |
| branch_taken | alu/compare | bju | Branch condition result |

## Module Instantiation Order

1. fetch_unit - PC generation and instruction fetch
2. decode_unit - Instruction decode and field extraction
3. controller - Control signal generation
4. regfile - Register read (combinational)
5. imm_gen - Immediate generation (combinational)
6. alu - Arithmetic/logic operations
7. branch_jump_unit - Branch/jump target calculation
8. lsu - Load/store operations
9. wb_mux - Writeback source selection
10. regfile - Register write (sequential)

## Pipeline Integration (Future)

For mode=1 (pipeline), additional control modules required:
- hazard_detect_unit (HDU-001)
- forwarding_unit (FWD-001)
- pipeline_ctrl_unit (PCTRL-001)

These are not part of M1 baseline.

## Debug Integration (Future)

Debug module interfaces to:
- regfile: Debug read (dbg_regfile_addr, dbg_regfile_data)
- fetch_unit: PC visibility, halt/step control
- All pipeline registers for state inspection

## Constraints

1. **Reset Policy**: mode is latched on reset release; cannot switch during operation
2. **Memory Alignment**: LSU enforces word-aligned accesses
3. **Register x0**: Hardwired to zero; writes ignored
4. **Control Hazards**: Branch/jump redirects PC in same cycle

## Verification

### Integration Test Cases

| Test | Description | Expected Result |
|------|-------------|-----------------|
| and_test | AND operation | rd = rs1 & rs2 |
| sll_test | Shift left logical | rd = rs1 << shamt |
| sra_test | Shift right arithmetic | rd = $signed(rs1) >>> shamt |
| lui_test | Load upper immediate | rd = imm << 12 |
| add_test | Add register/imm | rd = rs1 + rs2/imm |
| jal_test | Jump and link | rd = PC+4, PC = PC + imm |
| jalr_test | Jump and link register | rd = PC+4, PC = rs1 + imm |
| lw_test | Load word | rd = mem[rs1+imm] |
| sw_test | Store word | mem[rs1+imm] = rs2 |
| beq_test | Branch if equal | PC = (rs1==rs2) ? PC+imm : PC+4 |

## Change Log

| Date | Version | Change | Author |
|------|---------|--------|--------|
| 2026-04-27 | 0.1 | Initial draft | Claude |
