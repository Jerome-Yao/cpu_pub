# Feature Specification: Immediate Generator (IMM-001)

**Feature Branch**: `009-imm_gen`
**Created**: 2026-04-26
**Status**: Draft
**Input**: Work packet IMM-001

## User Scenarios & Testing

### User Story 1 - I-Type Immediate (Priority: P1)

As a CPU decode unit, IMM-001 must generate correct I-type immediate from instruction for arithmetic and load operations.

**Why this priority**: I-type is used by addi, lw, and other essential instructions.

**Independent Test**: Can be tested by asserting instruction bits and verifying sign-extended output.

**Acceptance Scenarios**:

1. **Given** imm_sel=000, instr with I-type encoding, **When** inputs stable, **Then** imm_out[31:12] = {20{instr[31]}}, imm_out[11:0] = instr[31:20]
2. **Given** negative I-type immediate, **When** generated, **Then** upper bits correctly sign-extended

---

### User Story 2 - S-Type Immediate (Priority: P1)

As a CPU decode unit, IMM-001 must generate correct S-type immediate for store operations.

**Why this priority**: S-type is used by sw and other store instructions.

**Independent Test**: Can be tested by asserting S-type encoded instruction and verifying output.

**Acceptance Scenarios**:

1. **Given** imm_sel=001, instr with S-type encoding, **When** inputs stable, **Then** imm_out = {20{instr[31]}, instr[31:25], instr[11:7]}

---

### User Story 3 - B-Type Immediate (Priority: P1)

As a CPU decode unit, IMM-001 must generate correct B-type immediate for branch operations.

**Why this priority**: B-type is used by beq, bne and other branch instructions.

**Independent Test**: Can be tested by asserting B-type encoded instruction and verifying output.

**Acceptance Scenarios**:

1. **Given** imm_sel=010, instr with B-type encoding, **When** inputs stable, **Then** imm_out = {20{instr[31]}, instr[31:31], instr[7:7], instr[30:25], instr[11:8], 1'b0}

---

### User Story 4 - U-Type Immediate (Priority: P1)

As a CPU decode unit, IMM-001 must generate correct U-type immediate for lui and auipc.

**Why this priority**: U-type is used by lui, auipc for large immediate loading.

**Independent Test**: Can be tested by asserting U-type encoded instruction and verifying left-shifted output.

**Acceptance Scenarios**:

1. **Given** imm_sel=011, instr with U-type encoding, **When** inputs stable, **Then** imm_out = {instr[31:12], 12'b0}

---

### User Story 5 - J-Type Immediate (Priority: P1)

As a CPU decode unit, IMM-001 must generate correct J-type immediate for jal.

**Why this priority**: J-type is used by jal for function calls.

**Independent Test**: Can be tested by asserting J-type encoded instruction and verifying output.

**Acceptance Scenarios**:

1. **Given** imm_sel=100, instr with J-type encoding, **When** inputs stable, **Then** imm_out = {11{instr[31]}, instr[30:21], instr[19:12], instr[20], 1'b0}

---

### User Story 6 - Invalid Selector (Priority: P1)

As a CPU decode unit, IMM-001 must handle unknown selector values deterministically.

**Why this priority**: Prevents undefined behavior from invalid control signals.

**Independent Test**: Can be tested by asserting invalid imm_sel values and verifying safe fallback.

**Acceptance Scenarios**:

1. **Given** imm_sel > 100, **When** inputs stable, **Then** imm_out = 32'h0000_0000

---

## Requirements

### Functional Requirements

- **FR-001**: IMM-001 MUST output correct I-type immediate when imm_sel=000
- **FR-002**: IMM-001 MUST output correct S-type immediate when imm_sel=001
- **FR-003**: IMM-001 MUST output correct B-type immediate when imm_sel=010
- **FR-004**: IMM-001 MUST output correct U-type immediate when imm_sel=011
- **FR-005**: IMM-001 MUST output correct J-type immediate when imm_sel=100
- **FR-006**: IMM-001 MUST output 32'h0000_0000 when imm_sel > 100
- **FR-007**: Selection MUST be combinational (no internal state)

### Key Entities

- **instr**: 32-bit instruction input
- **imm_sel**: 3-bit immediate type selector
- **imm_out**: 32-bit sign-extended immediate output

## Success Criteria

### Measurable Outcomes

- **SC-001**: All 5 immediate types generate correct 32-bit values
- **SC-002**: Sign-extension correct for negative immediates
- **SC-003**: Unknown selector produces deterministic zero
- **SC-004**: Selection purely combinational

## Edge Cases

- imm_sel=101/110/111: Fallback to zero
- Bit 31 of instruction is 1: Sign-extension should fill upper bits with 1
- U-type: Left shift by 12 bits should be enforced

## Assumptions

- All RISC-V base encoding rules followed per spec
- No compressed instruction formats
- Combinational implementation (no state)
