# Feature Specification: Load Store Unit (LSU-001)

**Feature Branch**: `008-lsu`
**Created**: 2026-04-26
**Status**: Draft
**Input**: Work packet LSU-001

## User Scenarios & Testing

### User Story 1 - Load Operation (Priority: P1)

As a CPU memory access unit, LSU must perform load operations by generating effective address and returning loaded data.

**Why this priority**: Load instructions are essential for data processing.

**Independent Test**: Can be tested by asserting load signals and verifying data returned from memory.

**Acceptance Scenarios**:

1. **Given** lsu_valid=1, is_load=1, **When** inputs stable and dmem_ready=1, **Then** dmem_valid=1, dmem_addr=addr_base+addr_offs
2. **Given** load completes, **When** dmem_rdata valid, **Then** load_result=dmem_rdata, lsu_done=1

---

### User Story 2 - Store Operation (Priority: P1)

As a CPU memory access unit, LSU must perform store operations by generating effective address and writing data to memory.

**Why this priority**: Store instructions are essential for data persistence.

**Independent Test**: Can be tested by asserting store signals and verifying memory write occurs.

**Acceptance Scenarios**:

1. **Given** lsu_valid=1, is_store=1, **When** inputs stable and dmem_ready=1, **Then** dmem_valid=1, dmem_we=1, dmem_addr=addr_base+addr_offs, dmem_wdata=store_data
2. **Given** store completes, **When** dmem_ready=1, **Then** lsu_done=1

---

### User Story 3 - Misaligned Access Handling (Priority: P1)

As a CPU memory access unit, LSU must handle misaligned accesses according to frozen policy (block without side effects).

**Why this priority**: Prevents undefined behavior from misaligned accesses.

**Independent Test**: Can be tested by asserting misaligned address and verifying safe fallback.

**Acceptance Scenarios**:

1. **Given** dmem_addr[1:0] != 2'b00, **When** access attempted, **Then** dmem_valid=0, lsu_done=1, load_result=32'h0000_0000

---

## Requirements

### Functional Requirements

- **FR-001**: LSU MUST assert dmem_valid when load/store request is valid and dmem_ready=1
- **FR-002**: LSU MUST calculate effective address as addr_base + addr_offs
- **FR-003**: LSU MUST drive dmem_addr with effective address for all memory operations
- **FR-004**: LSU MUST set dmem_we=1 for store operations, dmem_we=0 for load operations
- **FR-005**: LSU MUST drive lsu_done=1 when memory operation completes
- **FR-006**: LSU MUST drive load_result with dmem_rdata when load completes
- **FR-007**: LSU MUST block misaligned accesses: dmem_addr[1:0] != 0 produces no dmem_valid, lsu_done=1, load_result=0

### Key Entities

- **lsu_valid**: Input request valid signal
- **is_load/is_store**: Input operation type selectors
- **addr_base/addr_offs**: Input address components
- **store_data**: Input data to store
- **dmem_rdata/dmem_ready**: Memory response signals
- **dmem_valid/dmem_we/dmem_addr/dmem_wdata**: Memory request signals
- **lsu_done**: Operation completion
- **load_result**: Loaded data output

## Success Criteria

### Measurable Outcomes

- **SC-001**: Effective address equals base + offset
- **SC-002**: Store operations drive correct memory write signals
- **SC-003**: Load operations return correct data
- **SC-004**: Misaligned accesses blocked safely
- **SC-005**: Handshake behavior deterministic under backpressure

## Edge Cases

- dmem_ready=0: LSU must hold request (wait)
- Misaligned addr: Block access, return zero
- Both is_load and is_store: Invalid, no operation

## Assumptions

- Word-only access (32-bit)
- dmem_ready handshake protocol
- Combinational address calculation
