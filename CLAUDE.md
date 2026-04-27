<!-- SPECKIT START -->
For additional context about technologies to be used, project structure,
shell commands, and other important information, read the current plan at:
- docs/ai-workflow/PROGRESS.md (implementation progress)
- specs/010-fib_unit/plan.md (fib_unit implementation plan)
<!-- SPECKIT END -->
# project information
- riscv cpu project
- structure in vivado style
- use cocobt to simulate and test
- use uv to manage python dependencies
- use github/speckit ai workflow

# upon each new chat
- read `01-agent-bootstrap-prompts.md` first

# Verilog 注意事项
- J-type/B-type 立即数包含非连续位（如 bit[11] 和 bits[19:12]），**禁止**用拼接操作符 `{A,B,C}` 表达，会连续排列而非目标位置。**必须**用显式位选择赋值：`r[11]=x; r[19:12]=y;`

# test command
uv run make <test_module_name>
e.g `uv run make alu`

# test
- when test, you can add debug code (verilog or python) as needed, but please remove them before submission.