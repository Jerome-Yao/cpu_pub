# PROJECT KNOWLEDGE BASE

**Generated:** 2026-04-29
**Commit:** 9c2afeb
**Branch:** 001-integration-testing

## OVERVIEW
RISC-V RV32I single-cycle CPU in Verilog. Simulated with cocotb (Icarus/Verilator), tested with pytest-style async tests, managed with uv, speckit workflow for feature development.

## STRUCTURE
```
./
├── cpu-riscv_vivado/cpu-riscv.srcs/sources_1/new/  # All RTL (10 .v files, flat)
├── tests/                                           # cocotb testbenches (12 .py)
├── specs/                                           # Speckit output: 001-alu → 011-cpu_riscv_top
├── docs/ai-workflow/                                # Work packets + architecture spec
├── docs/cocotb_doc/                                 # cocotb official docs (reference)
├── .specify/                                        # Speckit templates & workflows
├── .claude/skills/                                  # 12 speckit skills + vcd-waveform-debug
├── .github/agents/                                  # Agent definitions (16)
├── .sisyphus/                                       # Sisyphus plans
├── test_runner.py                                   # Test orchestration (cocotb_tools.runner)
├── Makefile                                         # Traditional + modern targets
└── pyproject.toml                                   # uv: python>=3.13, cocotb>=2.0.1
```

## WHERE TO LOOK
| Task | Location | Notes |
|------|----------|-------|
| RTL source | `cpu-riscv_vivado/.../new/*.v` | All 10 modules, flat directory |
| Test runner | `test_runner.py` | Add new tests to `UNIT_TESTS` or `INTEGRATION_TESTS` dicts |
| Test files | `tests/test_*.py` | One test file per module |
| Integration test utils | `tests/cpu_riscv_top_utils.py` | IMEMModel, DMEMModel, encode_*, helpers |
| Feature specs | `specs/NNN-*/spec.md` | spec.md → plan.md → tasks.md per feature |
| Work packets (source of truth) | `docs/ai-workflow/modules/*.work-packet.md` | Architect AI contracts |
| Architecture rules | `docs/ai-workflow/10-architecture-spec.md` | Design constraints |
| Known risks | `docs/implementation-risk-breakpoints.md` | 10 documented anti-patterns/bugs |
| Project constitution | `.specify/memory/constitution.md` | 5 core principles |
| AI bootstrap | `01-agent-bootstrap-prompts.md` | Read on each new chat |

## CODE MAP

### Verilog Module Hierarchy
```
cpu_riscv_top (320 lines) — single-cycle core, top-level
├── fetch_unit (43 lines)      — PC logic, redirect, stall, flush
├── decode_unit (127 lines)    — Instruction field extraction (opcode, rd/rs, funct3/7, imm_sel)
├── controller (346 lines)     — Opcode → control signals (alu_op, reg_write_en, src2_is_imm)
├── regfile (110 lines)        — 32×32 register file, 2R1W, x0 hardwired, debug port
├── imm_gen (52 lines)         — I/S/B/U/J immediate generation + sign extension
├── alu (117 lines)            — AND, SLL, SRA (others stubbed)
├── branch_jump_unit (69 lines) — JAL/JALR target/link calculation, branch evaluation
├── lsu (134 lines)            — Load/store, address gen, handshake, misaligned detect
└── wb_mux (41 lines)          — Writeback select: ALU/LSU/link/acc
```
All submodules are leaf modules (no further instantiation).

### Python Test Architecture
| File | Lines | Tests | Role |
|------|-------|-------|------|
| `test_runner.py` | 220 | — | Orchestrator: discover → build → run |
| `cpu_riscv_top_utils.py` | 380 | — | Shared: IMEMModel, DMEMModel, encode_*, helpers |
| `test_cpu_riscv_top.py` | 1359 | 35+ | Full CPU integration tests |
| `test_cpu_riscv_top_complex.py` | 579 | 9 | Complex multi-instruction sequences |
| `test_alu.py` | 156 | 11 | ALU unit tests |
| `test_imm_gen.py` | 261 | 15 | Immediate generator unit tests |
| `test_controller.py` | 95 | 9 | Controller decode tests |
| `test_decode_unit.py` | 223 | 16 | Decode field extraction tests |
| `test_fetch_unit.py` | 201 | 8 | PC/redirect/stall tests |
| `test_branch_jump_unit.py` | 156 | 9 | JAL/JALR/branch tests |
| `test_lsu.py` | 215 | 9 | Load/store/handshake tests |
| `test_regfile.py` | 162 | 5 | Register file tests |
| `test_wb_mux.py` | 154 | 8 | Writeback mux tests |

## CONVENTIONS

### Verilog
- Vivado-style flat source directory (no subdirs per module)
- `timescale 1ns / 1ps` on all files
- `WAVES` define gated: `$dumpfile` + `$dumpvars` only when `-DWAVES`
- Module instance prefix: `u_<name>` (e.g., `u_fetch`, `u_alu`)
- Signal naming: `<meaning>_<stage>` for pipeline signals (e.g., `pc_if`, `dec_valid`)

### Python / cocotb
- Test files: `test_<module>.py`, test functions: `test_<description>`
- `@cocotb.test()` decorator on all async test functions
- Manual clock generation (1ns ticks) — NOT cocotb Clock helper (except regfile test)
- `sys.path.insert` for test module discovery (not package imports)
- Add new tests to `UNIT_TESTS` dict + `INTEGRATION_TESTS` list in `test_runner.py`

### Speckit Workflow
- Feature cycle: `/speckit.specify → clarify → plan → tasks → implement → analyze`
- Specs live in `specs/NNN-<short-name>/` with sequential numbering
- Work packets (`docs/ai-workflow/modules/`) are source of truth for pre-existing modules
- TDD enforced: write test FIRST, then implement

## ANTI-PATTERNS (THIS PROJECT)

From `docs/implementation-risk-breakpoints.md` — 10 known issues:

| ID | Issue | Module |
|----|-------|--------|
| BP-1 | Controller/Decode overlapping responsibility | controller.v, decode_unit.v |
| BP-2 | R-type uses imm_out instead of rs2_val | controller.v |
| BP-3 | ALU opcode mapping incomplete (add/lui/auipc missing) | alu.v |
| BP-4 | `mode` input declared but unused | cpu_riscv_top.v |
| BP-5 | dmem_valid vs dmem_req naming inconsistency | lsu.v |
| BP-6 | load_result driven in both combinational AND sequential blocks | lsu.v |
| BP-7 | regs array driven in both reset AND write blocks | regfile.v |
| BP-8 | J-type immediate sign extension broken (high bits = 0) | imm_gen.v |
| BP-9 | Writeback doesn't gate on alu_valid/lsu_done | cpu_riscv_top.v |
| BP-10 | PROGRESS.md outdated vs actual implementation | docs/ |

**Critical**: BP-6 and BP-7 are multi-driver Verilog violations — synthesis/simulation mismatch.
**Correctness bugs**: BP-2, BP-8.

### Owner Rules (from 00-owner-rules-readonly.md)
- **NO cross-module interface changes** without Architecture Change Request
- **NO force-fit patches** in top-level to work around module bugs
- **NO hidden behavior changes** — must update acceptance criteria
- Debug code ALLOWED in tests/Verilog, but MUST remove before commit

## COMMANDS
```bash
# Testing
uv run python test_runner.py                    # Integration tests (default)
uv run python test_runner.py --all              # All tests (integration + unit)
uv run python test_runner.py <test_name>        # Specific test
uv run python test_runner.py --list             # List available tests
uv run python test_runner.py --sim verilator    # Use Verilator

# Makefile (traditional)
make test TEST=test_cpu_riscv_top SIM=icarus    # Run specific test
make cpu_riscv_top_waves                        # Run with VCD waveform dump
make list_tests                                 # List tests
make alu controller regfile ...                 # Unit tests per module

# Dependency management
uv sync                                          # Install dependencies
uv add <package>                                 # Add dependency
```

## NOTES
- cocotb official docs: `docs/cocotb_doc/` — reference for triggers, coroutines, testbench patterns
- Speckit skills in `.claude/skills/` define the full AI workflow; agent defs in `.github/agents/`
- `01-agent-bootstrap-prompts.md` contains per-session bootstrap instructions — read first on each new chat
- sim_build/ directories are generated by cocotb — gitignored, do not commit
- `results.xml` is generated by test runs — gitignored
- This project uses `.python-version` for uv; `>=3.13` required

# answer style
- answer in chinese no matter the user ask in english or chinese, unless the user explicitly ask you to answer in english.