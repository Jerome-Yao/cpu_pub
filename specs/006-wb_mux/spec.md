# Feature Specification: Writeback Mux (WBM-001)

**Feature Branch**: `006-wb_mux`
**Created**: 2026-04-26
**Status**: Draft
**Input**: Work packet WBM-001

## User Scenarios & Testing

### User Story 1 - Source Selection (Priority: P1)

As a CPU writeback stage, the mux must select the correct data source based on wb_sel control signal to feed the register file writeback port.

**Why this priority**: All execution results must be written back correctly.

**Independent Test**: Can be tested by asserting each wb_sel value and verifying output matches expected source.

**Acceptance Scenarios**:

1. **Given** wb_sel=000, **When** inputs stable, **Then** wb_data equals alu_res
2. **Given** wb_sel=001, **When** inputs stable, **Then** wb_data equals lsu_res
3. **Given** wb_sel=010, **When** inputs stable, **Then** wb_data equals link_res
4. **Given** wb_sel=011, **When** inputs stable, **Then** wb_data equals acc_res

---

### User Story 2 - Invalid Selector Handling (Priority: P1)

As a CPU writeback stage, the mux must handle unknown selector values deterministically to prevent random writeback data.

**Why this priority**: Prevents undefined behavior from invalid control signals.

**Independent Test**: Can be tested by asserting unknown wb_sel values and verifying safe fallback.

**Acceptance Scenarios**:

1. **Given** wb_sel=100 or higher, **When** inputs stable, **Then** wb_data equals 32'h0000_0000
2. **Given** wb_sel=100 or higher, **When** inputs stable, **Then** wb_valid equals 1'b0

---

## Requirements

### Functional Requirements

- **FR-001**: WBM-001 MUST output wb_data as 32-bit result from selected source
- **FR-002**: WBM-001 MUST assert wb_valid=1 when valid source selected (wb_sel <= 011)
- **FR-003**: WBM-001 MUST deassert wb_valid=0 when invalid source selected (wb_sel > 011)
- **FR-004**: WBM-001 MUST output wb_data=32'h0000_0000 when invalid source selected
- **FR-005**: Selection MUST be combinational (no internal state)

### Key Entities

- **wb_sel**: 3-bit control signal selecting writeback source
- **alu_res**: 32-bit ALU operation result
- **lsu_res**: 32-bit load store unit result
- **link_res**: 32-bit branch/jump link value (PC+4 or imm)
- **acc_res**: 32-bit accelerator result
- **wb_data**: 32-bit selected writeback data
- **wb_valid**: 1-bit writeback validity indicator

## Success Criteria

### Measurable Outcomes

- **SC-001**: All four valid selectors produce correct output
- **SC-002**: Invalid selector produces zero data with invalid flag
- **SC-003**: Selection is purely combinational (no clock dependency)

## Edge Cases

- wb_sel=111: Invalid, fallback to zero
- wb_sel=X (undefined): Deterministic zero output
- All inputs zero: Selection should still be correct

## Assumptions

- wb_sel encoding is frozen per work packet
- No other signals should affect writeback behavior
- Combinational mux implementation (no registers)
