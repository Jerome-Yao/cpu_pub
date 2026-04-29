# AI Artifacts and Agent Files

This repository contains both normal project files and AI-agent support files.

## Keep In Repository Root

These files stay in the repository root because current agent instructions refer to them directly:

- `AGENTS.md`
- `CLAUDE.md`
- `01-agent-bootstrap-prompts.md`

They are not ordinary project docs. Moving them would require updating agent entry instructions and can break expected behavior.

## AI Workflow Documents

These are already in the correct place under `docs/` or `specs/`:

- `docs/ai-workflow/`
- `specs/`
- generated reports such as `docs/cpu_riscv_top-integration-debug-report.md`

New AI-generated notes, plans, or debug reports should go under `docs/`, not the repository root.

## Local Generated Cache

The following local cache should not be committed:

- `.uv-cache/`

If more local tool caches appear later, add them to `.gitignore` instead of keeping them in the repo root.
