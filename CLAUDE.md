<!-- SPECKIT START -->
<!-- SPECKIT END -->
# project information
- riscv cpu project
- structure in vivado style
- use cocobt to simulate and test
- use uv to manage python dependencies
- use github/speckit ai workflow

# upon each new chat
- read `01-agent-bootstrap-prompts.md` first

# usage of cocotb
- the project use cocotb for simulation and testing. Make sure you follow the cocotb conventions for testbenches and test cases. The official document can be found in `docs/ai-workflow/cocotb_doc/`. 

# test command
uv run python test_runner.py              # 运行集成测试 (默认)
uv run python test_runner.py --all         # 运行所有测试      
uv run python test_runner.py test_cpu_riscv_top_complex  # 运行特定测试
uv run python test_runner.py --list        # 列出所有测试 

# test
- when test, you can add debug code (verilog or python) as needed, but please remove them before submission.
- modify the `test_runner.py` and `Makefile` to include your test cases.

# answer style
- answer in chinese no matter the user ask in english or chinese, unless the user explicitly ask you to answer in english.