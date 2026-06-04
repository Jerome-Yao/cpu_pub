`timescale 1ns / 1ps
// ============================================================================
// tb_exam_template.v — 考场答辩自检测试模板
// ============================================================================
// 用法: 你只需要填 3 个地方 (搜索 "USER:"):
//   1. 指令区: 把你的测试指令 hex 填进 imem_init 数组
//   2. 预期结果: 在 check_results 段填预期值和地址
//   3. 最大周期数: MAX_CYCLES (默认 50, 不够就改大)
//
// 验证方法:
//   - Vivado: Add Sources → 加本文件, 设为 Simulation-Only
//   - 跑行为仿真 (Run Behavioral Simulation)
//   - 看 Tcl Console 里的 PASS/FAIL 输出
// ============================================================================

module tb_exam_template;

    // ========================================================================
    // 参数配置
    // ========================================================================
    localparam MAX_CYCLES  = 50;           // ★ USER: 最大运行周期, 指令多就改大
    localparam IMEM_WORDS  = 64;
    localparam DMEM_WORDS  = 64;
    localparam NOP         = 32'h0000_0013; // addi x0, x0, 0 (真 NOP)

    // ========================================================================
    // 时钟和复位
    // ========================================================================
    reg clk;
    reg rst_n;
    reg mode;                              // 0 = 单周期核 (答辩用这个最稳)

    initial clk = 1'b0;
    always #5 clk = ~clk;                  // 100 MHz 时钟

    // ========================================================================
    // CPU 接口信号
    // ========================================================================
    wire [31:0] imem_addr;
    reg  [31:0] imem_rdata;
    wire        imem_valid;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    reg  [31:0] dmem_rdata;
    wire        dmem_we;
    wire        dmem_valid;
    reg         dmem_ready;

    // 未用的 debug/ps2 信号全部接 0
    wire [31:0] dbg_pc;
    wire        dbg_halted;
    wire        dbg_mode;
    wire [31:0] dbg_reg_data;
    wire [31:0] perf_cycle_cnt, perf_inst_cnt;

    reg         dbg_pause_req, dbg_step_req, dbg_continue_req, dbg_snapshot_req;
    reg  [4:0]  dbg_reg_addr;

    cpu_riscv_top dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .mode            (mode),
        .imem_addr       (imem_addr),
        .imem_rdata      (imem_rdata),
        .imem_valid      (imem_valid),
        .ps2_clk         (1'b0),
        .ps2_data        (1'b0),
        .led             (),
        .ps2_keycode     (),
        .ps2_key_valid   (),
        .dmem_addr       (dmem_addr),
        .dmem_wdata      (dmem_wdata),
        .dmem_rdata      (dmem_rdata),
        .dmem_we         (dmem_we),
        .dmem_valid      (dmem_valid),
        .dmem_ready      (dmem_ready),
        .dbg_pause_req   (dbg_pause_req),
        .dbg_step_req    (dbg_step_req),
        .dbg_continue_req(dbg_continue_req),
        .dbg_snapshot_req(dbg_snapshot_req),
        .dbg_pc          (dbg_pc),
        .dbg_halted      (dbg_halted),
        .dbg_mode        (dbg_mode),
        .dbg_reg_addr    (dbg_reg_addr),
        .dbg_reg_data    (dbg_reg_data),
        .dbg_snap_valid  (),
        .dbg_snap_rf     (),
        .dbg_snap_stage_pc(),
        .dbg_snap_stage_instr(),
        .dbg_snap_hazard (),
        .perf_cycle_cnt  (perf_cycle_cnt),
        .perf_inst_cnt   (perf_inst_cnt),
        .perf_stall_cnt  (),
        .perf_load_use_stall_cnt(),
        .perf_branch_flush_cnt (),
        .perf_mispredict_cnt   (),
        .perf_forward_exmem_cnt(),
        .perf_forward_memwb_cnt()
    );

    // ========================================================================
    // IMEM / DMEM 行为模型
    // ========================================================================
    reg [31:0] imem [0:IMEM_WORDS-1];
    reg [31:0] dmem [0:DMEM_WORDS-1];

    // IMEM 组合读
    always @(*) begin
        if (imem_addr[31:2] < IMEM_WORDS)
            imem_rdata = imem[imem_addr[31:2]];
        else
            imem_rdata = NOP;
    end

    // DMEM 组合读
    always @(*) begin
        if (dmem_addr[31:2] < DMEM_WORDS)
            dmem_rdata = dmem[dmem_addr[31:2]];
        else
            dmem_rdata = 32'h0000_0000;
    end

    // DMEM 时序写
    always @(posedge clk) begin
        if (rst_n && dmem_valid && dmem_we && dmem_addr[31:2] < DMEM_WORDS)
            dmem[dmem_addr[31:2]] <= dmem_wdata;
    end

    // ========================================================================
    // 自检工具: check32
    // ========================================================================
    integer errors;

    task check32;
        input [1023:0] name;
        input [31:0]   got;
        input [31:0]   exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=0x%08h  expected=0x%08h", name, got, exp);
                errors = errors + 1;
            end else begin
                $display("OK   %0s = 0x%08h", name, got);
            end
        end
    endtask

    // ========================================================================
    // ★ USER: 在这里填写你的指令 (hex 格式)
    // ========================================================================
    // 测试程序骨架 (用 RV32I 基础指令配合你的新指令):
    //
    //   addi x10, x0, <a>        # rs1 = a
    //   addi x11, x0, <b>        # rs2 = b
    //   <你的指令> x12, x10, x11  # 测试指令
    //   sw   x12, 0(x0)          # 锁结果到 dmem[0]
    //   jal  x0, 0               # 死循环, 防止 PC 跑飞
    //
    // 手算 hex 参考: addi rd, rs1, imm → 32'h[imm(12)][rs1(5)][000][rd(5)][0010011]
    //   addi x10, x0, 5  → 0x00500513
    //   addi x11, x0, 3  → 0x00300593
    //   sw   x12, 0(x0)  → 0x00C02023
    //   jal  x0, 0       → 0x0000006F
    // ========================================================================
    reg [31:0] imem_init [0:31];    // ★ USER: 在这下面填指令 hex
    initial begin
        // -------- 你的测试程序 (从地址 0x00 开始) --------
        // 第 0 条 (PC=0x00): 准备操作数 1
        imem_init[0]  = 32'h00500513;  // addi x10, x0, 5     (改这里)
        // 第 1 条 (PC=0x04): 准备操作数 2
        imem_init[1]  = 32'h00300593;  // addi x11, x0, 3     (改这里)
        // 第 2 条 (PC=0x08): ★ 你的新指令 (替换这里)
        imem_init[2]  = 32'h00000013;  // TODO: 替换为你的指令 hex
        // 第 3 条 (PC=0x0C): 锁结果到 dmem[0]
        imem_init[3]  = 32'h00C02023;  // sw x12, 0(x0)
        // 第 4 条 (PC=0x10): 死循环 — 必须保留!
        imem_init[4]  = 32'h0000006F;  // jal x0, 0 (死循环)

        // 其余地址填 NOP
    end

    // ========================================================================
    // 读寄存器 helper (通过 dbg_reg_addr 端口, 无需层次路径)
    // ========================================================================
    reg [31:0] reg_val;

    task read_reg;
        input [4:0] r;
        begin
            @(negedge clk);              // 在半拍后设地址
            dbg_reg_addr = r;
            @(negedge clk);              // 等一拍让数据稳定
            reg_val = dbg_reg_data;
        end
    endtask

    // ========================================================================
    // ★ USER: 在这下面填写预期结果
    // ========================================================================
    // 可用的检查对象:
    //   dmem[word_addr]   — 数据内存 (通过 sw 指令写的值)
    //                        例: dmem[0] = 字节地址 0x00 处的值
    //   reg_val           — 调用 read_reg(N) 后, reg_val 就是 xN 的值
    //
    // 注意事项:
    //   - dmem 地址按 word 对齐, dmem[0] → 字节地址 0x00
    //   - x0 永远是 0, 检查没意义
    // ========================================================================
    task check_results;
        begin
            // ------ 示例: 检查 dmem[0] (sw x12, 0(x0) 写入的值) ------
            check32("dmem[0] 你的结果",  dmem[0], 32'hXXXXXXXX);  // ★ 改 XXXXXXXX

            // ------ 示例: 检查寄存器 x10 ------
            // read_reg(10);
            // check32("x10", reg_val, 32'hXXXXXXXX);          // ★ 改 XXXXXXXX

            // ------ 示例: 检查寄存器 x12 (目的寄存器) ------
            // read_reg(12);
            // check32("x12", reg_val, 32'hXXXXXXXX);          // ★ 改 XXXXXXXX
        end
    endtask

    // ========================================================================
    // 主测试流程 — 不需要改
    // ========================================================================
    integer i, cycle;
    reg    timed_out;

    initial begin
        // 初始化
        errors    = 0;
        timed_out = 0;
        rst_n     = 1'b0;
        mode      = 1'b0;           // ★ 单周期模式, 最稳
        dmem_ready = 1'b1;
        dbg_pause_req    = 1'b0;
        dbg_step_req     = 1'b0;
        dbg_continue_req = 1'b0;
        dbg_snapshot_req = 1'b0;
        dbg_reg_addr     = 5'd0;

        // IMEM: 先全部填 NOP, 再覆盖用户指令
        for (i = 0; i < IMEM_WORDS; i = i + 1)
            imem[i] = NOP;
        for (i = 0; i < 32; i = i + 1)
            imem[i] = imem_init[i];

        // DMEM: 清零
        for (i = 0; i < DMEM_WORDS; i = i + 1)
            dmem[i] = 32'h0000_0000;

        // 复位
        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        // 运行 MAX_CYCLES 个周期 (或直到死循环被检测到)
        for (cycle = 0; cycle < MAX_CYCLES; cycle = cycle + 1) begin
            @(posedge clk);
            // 检测死循环: 如果 PC 连续 3 拍停在同一条 jal x0,0, 提前结束
            if (cycle > 10 && dbg_pc == imem_addr && imem[imem_addr[31:2]] == 32'h0000006F) begin
                // PC 停在死循环指令上, 等 2 拍让写回完成
                repeat (2) @(posedge clk);
                cycle = MAX_CYCLES;
            end
        end

        if (cycle >= MAX_CYCLES && !timed_out) begin
            $display("WARN: 达到最大周期数 MAX_CYCLES=%0d, 可能死循环没检测到或指令太多", MAX_CYCLES);
        end

        // 打印 CPU 最终状态
        $display("========================================");
        $display("仿真结束: cycle=%0d  PC=0x%08h", cycle, dbg_pc);
        $display("========================================");

        // ★ 执行结果检查
        check_results();

        // 最终结论
        if (errors == 0) begin
            $display("");
            $display("  ====================");
            $display("  ||  ALL TESTS PASS ||");
            $display("  ====================");
            $display("");
        end else begin
            $display("");
            $display("  ====================");
            $display("  ||  %0d TEST(S) FAIL ||", errors);
            $display("  ====================");
            $display("");
        end

        $finish;
    end

endmodule
