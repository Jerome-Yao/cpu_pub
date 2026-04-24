# AI Execution Playbook

## 1. Objective

Provide a repeatable workflow for Architect AI and Executor AI collaboration with low coupling and high pass rate.
Target project name: cpu-riscv.

## 2. Work Packet Lifecycle

1. Architect AI creates module work packet.
2. Owner approves packet.
3. Executor AI implements packet in strict order.
4. Executor AI submits execution report.
5. Architect AI validates integration readiness.

## 3. Packet State Machine

- Draft
- Approved
- In Progress
- Test Failed
- Test Passed
- Integrated
- Closed

## 4. Executor AI Rules

- Read only: owner rules and architecture spec.
- Write allowed: packet-whitelisted files only.
- Must run packet-required test commands exactly.
- If blocked by interface mismatch, stop and raise ACR request.

## 5. Suggested Command Workflow

- Lint (if configured)
- Module simulation
- Regression simulation
- Optional waveform dump for debug

## 6. Quality Metrics

Track per task:
- First-pass test success rate
- Number of repair iterations
- Files changed outside scope (should be zero)
- Mean time to green

## 7. Integration Policy

Only integrate packets that satisfy:
- Test Passed state
- No architecture conflict
- No unresolved risks marked as High
- Requirement traceability gate passed:
	- every Basic Function item in Requirements.md section 2 maps to packet ID(s)
	- mapped tests have passing evidence

## 8. Fast Failure Patterns

If any occurs, stop execution and escalate:
- Reset semantics mismatch
- Signal width mismatch
- Combinational loop detected
- Undefined acceptance criteria in packet

## 9. Code style
- follow industrial verilog code style
- write comments style in big-tech company style