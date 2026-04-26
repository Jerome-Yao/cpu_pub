# Feature Specification: Fetch Unit (IFU-001)

**Feature Branch**: `005-fetch_unit`
**Created**: 2026-04-26
**Status**: Draft
**Input**: Work packet IFU-001

## User Scenarios & Testing

### User Story 1 - Sequential Instruction Fetch (Priority: P1)

As a CPU fetch stage, the unit must sequentially fetch instructions from memory starting at reset vector, incrementing PC by 4 for each instruction.

**Why this priority**: Basic fetch behavior - all instruction execution depends on correct PC progression.

**Independent Test**: Can be fully tested by observing PC values over multiple cycles without external state dependencies.

**Acceptance Scenarios**:

1. **Given** reset signal asserted, **When** first clock edge arrives, **Then** PC equals 0x0000_0000
2. **Given** normal operation (no stall/flush/redirect), **When** clock edge arrives, **Then** PC increments by 4
3. **Given** normal operation, **When** instruction fetched, **Then** imem_addr mirrors current PC value

---

### User Story 2 - Redirect Handling (Priority: P1)

As a CPU fetch stage, the unit must redirect to a new PC when branch/jump unit signals a redirect.

**Why this priority**: Control flow instructions (jal, jalr, branches) require PC redirect capability.

**Independent Test**: Can be tested by asserting redirect_valid and verifying PC takes redirect_pc value.

**Acceptance Scenarios**:

1. **Given** redirect_valid=1 with redirect_pc=X, **When** next clock edge arrives, **Then** PC equals X
2. **Given** redirect_valid=1, **When** redirect PC is latched, **Then** next sequential fetch resumes from redirect_pc+4

---

### User Story 3 - Stall and Flush (Priority: P2)

As a CPU fetch stage, the unit must correctly handle stall and flush signals from pipeline control.

**Why this priority**: Pipeline hazards require fetch stage to pause or discard fetched instructions.

**Independent Test**: Can be tested by asserting stall_if or flush_if and verifying correct hold/discard behavior.

**Acceptance Scenarios**:

1. **Given** stall_if=1, **When** clock edge arrives, **Then** PC and instr_valid_if hold previous values
2. **Given** flush_if=1, **When** clock edge arrives, **Then** instr_valid_if is deasserted for that cycle
3. **Given** stall and flush both asserted, **When** clock edge arrives, **Then** flush takes priority (discard fetch)

---

## Requirements

### Functional Requirements

- **FR-001**: Fetch unit MUST present pc_if signal indicating current fetch address
- **FR-002**: Fetch unit MUST assert instr_valid_if when instruction data is valid
- **FR-003**: Fetch unit MUST drive imem_addr equal to active PC when fetch is valid
- **FR-004**: On reset, PC MUST initialize to 32'h0000_0000 within one clock cycle
- **FR-005**: When redirect_valid=1, next PC MUST be redirect_pc (not increment from current PC)
- **FR-006**: When stall_if=1, PC MUST hold current value (no increment)
- **FR-007**: When flush_if=1, instr_valid_if MUST be deasserted
- **FR-008**: PC update MUST occur on clock positive edge

### Key Entities

- **Program Counter (PC)**: 32-bit register holding current fetch address
- **Fetch Enable**: Signal allowing fetch unit to proceed
- **Redirect Valid**: Control signal indicating branch/jump redirect is pending
- **Redirect PC**: Target address for redirect
- **Stall IF**: Pipeline stall signal for fetch stage
- **Flush IF**: Pipeline flush signal for fetch stage

## Success Criteria

### Measurable Outcomes

- **SC-001**: PC correctly starts at 0x0000_0000 after reset
- **SC-002**: PC increments by 4 each cycle during normal operation
- **SC-003**: Redirect with valid signal immediately sets PC to redirect_pc
- **SC-004**: Stall signal freezes PC value
- **SC-005**: Flush signal invalidates current fetch
- **SC-006**: imem_addr correctly reflects active PC for instruction memory interface

## Edge Cases

- Reset and redirect both asserted: Reset takes priority
- PC overflow (reaching end of addressable memory): Behavior undefined for simple RV32I
- Stall and redirect both asserted: Redirect takes priority over stall
- fetch_en deasserted: Fetch stage should hold state, not reset

## Assumptions

- Clock and reset signals follow constitution naming (clk, rst_n)
- imem_addr mirrors active fetch PC always when fetch is enabled
- No branch prediction - redirect is explicit only
- Reset vector is fixed at 32'h0000_0000