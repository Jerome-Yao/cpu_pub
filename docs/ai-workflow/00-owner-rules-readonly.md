# Owner Rules (AI Read-Only)

Project: cpu-riscv

## 1. Scope

This file is maintained by the project owner.
All AI agents must treat this file as read-only.

## 2. Role Model

- Architect AI:
  - Owns system architecture and module planning.
  - Can update architecture docs and work packets.
- Executor AI:
  - Implements code only from approved work packets.
  - Cannot change architecture decisions directly.

## 3. Hard Constraints

- Test-first is mandatory for every module task.
- No cross-module interface edits without architecture change approval.
- No edits outside the task file whitelist.
- No hidden behavior changes without updating acceptance criteria.
- No direct force-fit patching in top-level integration to bypass module bugs.

## 4. Conflict Priority

When instructions conflict, resolve in this order:
1. Owner Rules (this file)
2. Architecture Spec
3. Module Work Packet
4. Local implementation preference

## 5. Required Execution Workflow

1. Read module work packet.
2. Implement tests defined in packet.
3. Run simulation and collect logs.
4. Implement or fix RTL in allowed files only.
5. Re-run all required tests.
6. Generate execution report.

## 6. Change Control

Use an Architecture Change Request (ACR) if any of these occur:
- Interface change needed.
- Timing contract needs to change.
- New shared dependency is introduced.
- Existing acceptance rules become invalid.

## 7. Submission Gate

A task is complete only if all are true:
- Required tests pass.
- Lint or static checks pass (if defined in packet).
- No whitelist violation.
- Execution report is complete.
- Requirement traceability is complete for affected Requirement IDs.

## 8. Execution Report Format

Each executor task output must include:
- Task ID
- Files changed
- Tests executed
- Pass or fail summary
- Known risks and follow-up items
