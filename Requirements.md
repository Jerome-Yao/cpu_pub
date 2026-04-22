# CPU Project Requirements

## 1. Scoring Overview

- Basic Functions: max 80 points
- Bonus: max 10 points

## 2. Basic Functions (max 80)

1. Logical AND operation
    - Implement `and` (logical AND).
    - 实现 `and` 运算（逻辑与）。

2. Logical left shift
    - Implement `sll` (shift logical left).
    - The shift amount is the low 5 bits of operand 2.
    - 实现 `sll` 运算（逻辑左移），移位位数取第二个操作数的低 5 bit。

3. Arithmetic right shift
    - Implement `sra` (shift right arithmetic).
    - The shift amount is the low 5 bits of operand 2.
    - 实现 `sra` 运算（算术右移），移位位数取第二个操作数的低 5 bit。

4. `lui + add` combined operation
    - Execute `lui` first, then `add`.
    - Corresponds to `lu12i + add.w` in LoongArch.
    - 实现 `lui + add` 组合运算：先做 `lui`，再做 `add`（对应 LoongArch 的 `lu12i + add.w`）。

5. `jal + auipc` combined operation
    - Corresponds to `bl + pcaddu12i` in LoongArch.
    - Specific scenarios will be provided later.
    - 实现 `jal + auipc`（对应 LoongArch 的 `bl + pcaddu12i`），具体场景后续给出。

6. `jalr + auipc` combined operation
    - Corresponds to `jirl + pcaddu12i` in LoongArch.
    - Specific scenarios will be provided later.
    - 实现 `jalr + auipc`（对应 LoongArch 的 `jirl + pcaddu12i`），具体场景后续给出。

7. Fibonacci sequence
    - Input: an index in the Fibonacci sequence.
    - Output: the Fibonacci value at that index.
    - 实现斐波那契数列计算：输入下标，输出对应的斐波那契数值。

8. Bit count in 8-bit input
    - Input: 8-bit data.
    - Output: number of `1` bits in the 8-bit data.
    - 输入 8 bit 数据，输出其中 `1` 的个数。

9. Type classification of 16-bit IEEE 754 floating-point data
    - Treat input as 16-bit IEEE 754 floating-point format:
      - sign: 1 bit
      - exponent: 5 bits
      - mantissa: 10 bits
    - Output type code:
      - `0`: +0 or -0
      - `1`: +infinity or -infinity
      - `2`: NaN
      - `3`: normalized number
      - `4`: denormalized number
    - 16 bit IEEE 754 浮点数类型判断：输入 16 bit 数据（符号位 1 bit，指数位 5 bit，尾数位 10 bit），输出类型编码：
      - `0`：正/负 0
      - `1`：正/负无穷大
      - `2`：NaN
      - `3`：规约化数
      - `4`：非规约化数

10. Floating-point quantization to Q3.4 fixed-point
    - Input: 16-bit IEEE 754 floating-point data (1/5/10 format).
    - Convert to Q3.4 fixed-point format:
      - highest bit: sign bit
      - next 3 bits: integer part
      - lowest 4 bits: fractional part
    - Output the quantized result.
    - Test data includes both positive and negative values.
    - For negative values, output two's complement.
    - 浮点数量化处理：输入 16 bit IEEE 754 浮点数（1/5/10），转换为 Q3.4 定点数（最高位符号位，3 bit 整数位，4 bit 小数位），输出量化结果。测试包含正负数，负数输出补码。

## 3. Bonus (max 10)

Bonus items include but are not limited to:
加分项包括但不限于：

1. Complex peripheral interfaces (max 4)
    - Examples: VGA, keyboard, etc.
    - Evaluation is based on implementation complexity and user experience.
    - 复杂外设接口支持（如 VGA、键盘等）【max 4】，按实现复杂度和用户体验评分。

2. ISA instruction extension (max 4)
    - Examples:
      - `ecall` (function complexity based, max 2)
      - floating-point instructions (function complexity based, max 3)
      - other hardware acceleration instructions (function complexity based, max 4)
    - Instructions implemented directly with Verilog operators such as `*` and `/` do not receive extra points.
    - ISA 指令扩展【max 4】：如 `ecall`（按功能复杂度评分，max 2）、浮点指令（max 3）或其他硬件加速指令（max 4）。直接使用 Verilog 的 `*`、`/` 等运算符实现的指令不额外加分。

3. Architecture optimization (pipeline, max 8)
    - If implementing a pipeline CPU, you must also implement a single-cycle CPU.
    - Integrate both CPUs into one top module and support mode switching.
    - You may reduce `imem` and `dmem` size to 32 KB or 16 KB.
    - Use the same test case (for example, loop code) to demonstrate performance improvement.
    - Must correctly run one or more code snippets containing control hazards and data hazards.
    - 体系结构优化（如流水线）【max 8】：实现流水线时需同时实现单周期 CPU，并在一个 top 模块中支持模式切换（可将 `imem`/`dmem` 减小到 32 KB 或 16 KB）。需在同一测试用例下展示性能提升，并能正确运行含 control hazard、data hazard 的代码片段。

4. Debug mode capability
    - Must support pausing and stepping clock cycles in debug mode.
    - Should allow real-time observation of register values and hazard handling.
    - 需支持 debug 模式下暂停与时钟步进，以实时观察寄存器值和 hazard 解决过程。

5. Test assembly requirement
    - You must provide your own assembly test code and ensure it passes.
    - 需自行提供测试汇编代码并测试通过。

6. Hardware-software co-design application (max 6)
    - Build custom software applications on top of the CPU (for example, games, image processing, sound processing, etc.).
    - 软硬件协同应用【max 6】：基于 CPU 自主实现应用，如游戏、图像处理、声音处理等。

7. Tools that improve teaching/experiment efficiency (max 2)
    - 教学与实验效率提升辅助工具【max 2】。

8. Other creative ideas
    - 其他未列出的创新点。

## 4. General Delivery Expectations

- Provide your own test cases.
- Clearly explain CPU structural modifications for any extension.
- Show performance gains compared with pure software implementation where applicable.
- For architecture optimization and ISA extension items, include reproducible demonstration materials.

通用交付要求：
- 需提供自定义测试用例。
- 需说明扩展功能相对课上 CPU 结构所做修改。
- 需在适用场景下给出相对纯软件实现的性能提升证明。
- 对架构优化与 ISA 扩展项，需提供可复现实验/演示材料。