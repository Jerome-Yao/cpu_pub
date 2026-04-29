# Feature Specification: Branch and Jump Unit (BJU-001)

**Feature Branch**: `007-branch_jump_unit`
**Created**: 2026-04-26
**Status**: Draft
**Input**: Work packet BJU-001

## User Scenarios & Testing

### User Story 1 - JAL Instruction (Priority: P1)

As a CPU control unit, BJU must calculate correct JAL target and link address for procedure calls.

**Why this priority**: JAL is essential for function calls and program flow control.

**Independent Test**: Can be tested by asserting PC and immediate values and verifying redirect and link outputs.

**Acceptance Scenarios**:

1. **Given** is_jal=1, pc_curr=X, imm_j=Y, **When** inputs stable, **Then** redirect_valid=1, redirect_pc=X+Y
2. **Given** is_jal=1, **When** JAL executed, **Then** link_pc=pc_curr+4

---

### User Story 2 - JALR Instruction (Priority: P1)

As a CPU control unit, BJU must calculate correct JALR target with proper bit0 masking for return addresses.

**Why this priority**: JALR is essential for function returns and indirection.

**Independent Test**: Can be tested by asserting rs1_val and imm_i and verifying target with bit0 cleared.

**Acceptance Scenarios**:

1. **Given** is_jalr=1, rs1_val=X, imm_i=Y, **When** inputs stable, **Then** redirect_valid=1, redirect_pc=(X+Y)&32'hFFFF_FFFE
2. **Given** is_jalr=1, **When** JALR executed, **Then** link_pc=pc_curr+4

---

### User Story 3 - Branch Redirect (Priority: P1)

As a CPU control unit, BJU must generate redirect when branch is taken (predict-not-taken correction).

**Why this priority**: Branch misprediction correction requires redirect capability.

**Independent Test**: Can be tested by asserting branch signals and verifying redirect behavior.

**Acceptance Scenarios**:

1. **Given** is_branch=1, branch_taken=1, **When** inputs stable, **Then** redirect_valid=1
2. **Given** is_branch=1, branch_taken=0, **When** inputs stable, **Then** redirect_valid=0

---

## Requirements

### Functional Requirements

- **FR-001**: BJU MUST assert redirect_valid=1 when JAL or JALR or taken branch is pending
- **FR-002**: BJU MUST output correct JAL target: redirect_pc = pc_curr + imm_j
- **FR-003**: BJU MUST output correct JALR target: redirect_pc = (rs1_val + imm_i) & 32'hFFFF_FFFE
- **FR-004**: BJU MUST output link_pc = pc_curr + 4 for both jal and jalr
- **FR-005**: BJU MUST output correct branch redirect when is_branch && branch_taken
- **FR-006**: Selection MUST be combinational (no internal state)

### Key Entities

- **pc_curr**: 32-bit current program counter
- **rs1_val**: 32-bit register value (base for jalr)
- **imm_i/imm_b/imm_j**: 32-bit signed immediates
- **is_branch/is_jal/is_jalr**: 1-bit operation selection
- **branch_taken**: 1-bit branch condition result
- **redirect_valid**: 1-bit redirect request
- **redirect_pc**: 32-bit redirect target address
- **link_pc**: 32-bit return address (pc+4)

## Success Criteria

### Measurable Outcomes

- **SC-001**: JAL target equals pc_curr + imm_j
- **SC-002**: JALR target equals (rs1_val + imm_i) with bit0 cleared
- **SC-003**: Link address for both jal/jalr equals pc_curr + 4
- **SC-004**: Branch redirect generated only when taken

## Edge Cases

- JALR target bit0 must be masked to 0 per RISCV spec
- Branch not taken produces no redirect
- All three is_* signals may not overlap

## Assumptions

- All inputs valid when control signals asserted
- Combinational implementation (no state)
- Bit0 masking on jalr target is mandatory
