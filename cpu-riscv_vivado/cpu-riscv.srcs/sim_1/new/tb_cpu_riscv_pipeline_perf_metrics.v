`timescale 1ns / 1ps
// Vivado/XSim performance benchmark testbench for the dual-mode CPU top.
//
// Run with plusargs from Vivado Tcl, for example:
// set_property xsim.simulate.xsim.more_options {-testplusarg SINGLE_CLK_NS=14.790 -testplusarg PIPE_CLK_NS=11.652} [get_filesets sim_1]
//
// End-of-benchmark condition:
//   The program writes its result to RESULT_ADDR. The testbench records the
//   active core's cycle counter and multiplies it by the routed timing period
//   supplied through plusargs.

module tb_cpu_riscv_pipeline_perf_metrics;

    localparam MEM_WORDS = 256;
    localparam RESULT_ADDR = 32'h0000_0200;
    localparam DATA_BASE_ADDR = 32'h0000_0100;
    localparam NOP = 32'h0000_0013;

    reg clk;
    reg rst_n;
    reg mode;

    wire [31:0] imem_addr;
    reg  [31:0] imem_rdata;
    wire        imem_valid;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    reg  [31:0] dmem_rdata;
    wire        dmem_we;
    wire        dmem_valid;
    reg         dmem_ready;

    wire [31:0] dbg_pc;
    wire        dbg_halted;
    wire        dbg_mode;
    reg  [4:0]  dbg_reg_addr;
    wire [31:0] dbg_reg_data;
    wire        dbg_snap_valid;
    wire [1023:0] dbg_snap_rf;
    wire [159:0]  dbg_snap_stage_pc;
    wire [159:0]  dbg_snap_stage_instr;
    wire [7:0]    dbg_snap_hazard;
    wire [31:0]   perf_cycle_cnt;
    wire [31:0]   perf_inst_cnt;
    wire [31:0]   perf_stall_cnt;
    wire [31:0]   perf_load_use_stall_cnt;
    wire [31:0]   perf_branch_flush_cnt;
    wire [31:0]   perf_mispredict_cnt;
    wire [31:0]   perf_forward_exmem_cnt;
    wire [31:0]   perf_forward_memwb_cnt;

    reg [31:0] imem [0:MEM_WORDS-1];
    reg [31:0] dmem [0:MEM_WORDS-1];

    real single_clk_ns;
    real pipe_clk_ns;

    integer cycle_count;
    integer active_result_seen;
    integer active_result_value;

    integer single_cycles;
    integer pipe_cycles;
    integer single_inst;
    integer pipe_inst;
    integer single_result;
    integer pipe_result;
    integer single_stall;
    integer pipe_stall;
    integer single_load_use_stall;
    integer pipe_load_use_stall;
    integer single_branch_flush;
    integer pipe_branch_flush;
    integer single_mispredict;
    integer pipe_mispredict;
    integer single_forward_exmem;
    integer pipe_forward_exmem;
    integer single_forward_memwb;
    integer pipe_forward_memwb;

    cpu_riscv_top dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .mode             (mode),
        .imem_addr        (imem_addr),
        .imem_rdata       (imem_rdata),
        .imem_valid       (imem_valid),
        .dmem_addr        (dmem_addr),
        .dmem_wdata       (dmem_wdata),
        .dmem_rdata       (dmem_rdata),
        .dmem_we          (dmem_we),
        .dmem_valid       (dmem_valid),
        .dmem_ready       (dmem_ready),
        .dbg_pause_req    (1'b0),
        .dbg_step_req     (1'b0),
        .dbg_continue_req (1'b0),
        .dbg_snapshot_req (1'b0),
        .dbg_pc           (dbg_pc),
        .dbg_halted       (dbg_halted),
        .dbg_mode         (dbg_mode),
        .dbg_reg_addr     (dbg_reg_addr),
        .dbg_reg_data     (dbg_reg_data),
        .dbg_snap_valid   (dbg_snap_valid),
        .dbg_snap_rf      (dbg_snap_rf),
        .dbg_snap_stage_pc(dbg_snap_stage_pc),
        .dbg_snap_stage_instr(dbg_snap_stage_instr),
        .dbg_snap_hazard  (dbg_snap_hazard),
        .perf_cycle_cnt   (perf_cycle_cnt),
        .perf_inst_cnt    (perf_inst_cnt),
        .perf_stall_cnt   (perf_stall_cnt),
        .perf_load_use_stall_cnt(perf_load_use_stall_cnt),
        .perf_branch_flush_cnt(perf_branch_flush_cnt),
        .perf_mispredict_cnt(perf_mispredict_cnt),
        .perf_forward_exmem_cnt(perf_forward_exmem_cnt),
        .perf_forward_memwb_cnt(perf_forward_memwb_cnt)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    always @(*) begin
        if (imem_valid)
            imem_rdata = imem[imem_addr[9:2]];
        else
            imem_rdata = NOP;

        dmem_rdata = dmem[dmem_addr[9:2]];
    end

    task clear_memories;
        integer i;
        begin
            for (i = 0; i < MEM_WORDS; i = i + 1) begin
                imem[i] = NOP;
                dmem[i] = 32'h0000_0000;
            end
        end
    endtask

    task load_benchmark;
        input integer bench_id;
        begin
            clear_memories();
            dmem[DATA_BASE_ADDR[9:2]] = 32'h0000_0001;

            case (bench_id)
                0: begin
                    imem[0] = 32'h01000093; // addi x1, x0, 16
                    imem[1] = 32'h00000113; // addi x2, x0, 0
                    imem[2] = 32'h00100193; // addi x3, x0, 1
                    imem[3] = 32'h00310133; // add  x2, x2, x3
                    imem[4] = 32'h00118193; // addi x3, x3, 1
                    imem[5] = 32'hfff08093; // addi x1, x1, -1
                    imem[6] = 32'hfe009ae3; // bne  x1, x0, loop
                    imem[7] = 32'h20202023; // sw   x2, 512(x0)
                    imem[8] = NOP;
                end
                1: begin
                    imem[0] = 32'h00c00093; // addi x1, x0, 12
                    imem[1] = 32'h00100113; // addi x2, x0, 1
                    imem[2] = 32'h002101b3; // add  x3, x2, x2
                    imem[3] = 32'h00218233; // add  x4, x3, x2
                    imem[4] = 32'h003202b3; // add  x5, x4, x3
                    imem[5] = 32'h00128113; // addi x2, x5, 1
                    imem[6] = 32'hfff08093; // addi x1, x1, -1
                    imem[7] = 32'hfe0096e3; // bne  x1, x0, loop
                    imem[8] = 32'h20202023; // sw   x2, 512(x0)
                    imem[9] = NOP;
                end
                2: begin
                    imem[0] = 32'h00800093; // addi x1, x0, 8
                    imem[1] = 32'h10002103; // lw   x2, 256(x0)
                    imem[2] = 32'h00110193; // addi x3, x2, 1
                    imem[3] = 32'h10302023; // sw   x3, 256(x0)
                    imem[4] = 32'hfff08093; // addi x1, x1, -1
                    imem[5] = 32'hfe0098e3; // bne  x1, x0, loop
                    imem[6] = 32'h10002203; // lw   x4, 256(x0)
                    imem[7] = 32'h20402023; // sw   x4, 512(x0)
                    imem[8] = NOP;
                end
                3: begin
                    imem[0] = 32'h00100093;
                    imem[1] = 32'h00200113;
                    imem[2] = 32'h00300193;
                    imem[3] = 32'h00400213;
                    imem[4] = 32'h00500293;
                    imem[5] = 32'h00600313;
                    imem[6] = 32'h00700393;
                    imem[7] = 32'h00800413;
                    imem[8] = 32'h00900493;
                    imem[9] = 32'h00a00513;
                    imem[10] = 32'h00b00593;
                    imem[11] = 32'h00c00613;
                    imem[12] = 32'h00d00693;
                    imem[13] = 32'h00e00713;
                    imem[14] = 32'h00f00793;
                    imem[15] = 32'h01000813;
                    imem[16] = 32'h01100893;
                    imem[17] = 32'h01200913;
                    imem[18] = 32'h01300993;
                    imem[19] = 32'h01400a13;
                    imem[20] = 32'h01500a93;
                    imem[21] = 32'h01600b13;
                    imem[22] = 32'h01700b93;
                    imem[23] = 32'h01800c13;
                    imem[24] = 32'h01900c93;
                    imem[25] = 32'h01a00d13;
                    imem[26] = 32'h01b00d93;
                    imem[27] = 32'h01c00e13;
                    imem[28] = 32'h01d00e93;
                    imem[29] = 32'h01e00f13;
                    imem[30] = 32'h00208fb3;
                    imem[31] = 32'h00418fb3;
                    imem[32] = 32'h00628fb3;
                    imem[33] = 32'h00838fb3;
                    imem[34] = 32'h00a48fb3;
                    imem[35] = 32'h00c58fb3;
                    imem[36] = 32'h00e68fb3;
                    imem[37] = 32'h01078fb3;
                    imem[38] = 32'h01288fb3;
                    imem[39] = 32'h01498fb3;
                    imem[40] = 32'h016a8fb3;
                    imem[41] = 32'h018b8fb3;
                    imem[42] = 32'h01ac8fb3;
                    imem[43] = 32'h01cd8fb3;
                    imem[44] = 32'h01ee8fb3;
                    imem[45] = 32'h21f02023;
                    imem[46] = NOP;
                end
                4: begin
                    imem[0] = 32'h00800093;
                    imem[1] = 32'h00100113;
                    imem[2] = 32'h00200193;
                    imem[3] = 32'h00300213;
                    imem[4] = 32'h00400293;
                    imem[5] = 32'h00500313;
                    imem[6] = 32'h00600393;
                    imem[7] = 32'h00700413;
                    imem[8] = 32'h00800493;
                    imem[9] = 32'h00000513;
                    imem[10] = 32'h003105b3;
                    imem[11] = 32'h00520633;
                    imem[12] = 32'h007306b3;
                    imem[13] = 32'h00940733;
                    imem[14] = 32'h00c587b3;
                    imem[15] = 32'h00e68833;
                    imem[16] = 32'h01078533;
                    imem[17] = 32'hfff08093;
                    imem[18] = 32'hfe0090e3;
                    imem[19] = 32'h20a02023;
                    imem[20] = NOP;
                end
            endcase
        end
    endtask

    task reset_cpu;
        input integer run_mode;
        begin
            mode = run_mode[0];
            dbg_reg_addr = 5'd0;
            dmem_ready = 1'b1;
            active_result_seen = 0;
            active_result_value = 0;
            cycle_count = 0;

            rst_n = 1'b0;
            repeat (5) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task run_one_mode;
        input integer run_mode;
        output integer cycles;
        output integer insts;
        output integer result;
        output integer stalls;
        output integer load_use_stalls;
        output integer branch_flushes;
        output integer mispredicts;
        output integer forward_exmem;
        output integer forward_memwb;
        integer timeout;
        begin
            reset_cpu(run_mode);
            timeout = 0;

            while (!active_result_seen && timeout < 2000) begin
                @(posedge clk);
                cycle_count = cycle_count + 1;
                timeout = timeout + 1;
            end

            if (!active_result_seen) begin
                $display("ERROR: benchmark timed out in mode %0d", run_mode);
                $finish;
            end

            cycles = perf_cycle_cnt[31:0];
            insts = perf_inst_cnt[31:0];
            result = active_result_value;
            stalls = perf_stall_cnt[31:0];
            load_use_stalls = perf_load_use_stall_cnt[31:0];
            branch_flushes = perf_branch_flush_cnt[31:0];
            mispredicts = perf_mispredict_cnt[31:0];
            forward_exmem = perf_forward_exmem_cnt[31:0];
            forward_memwb = perf_forward_memwb_cnt[31:0];
        end
    endtask

    task run_benchmark_pair;
        input integer bench_id;
        input [255:0] bench_name;
        real cycle_ratio;
        real single_cpi;
        real pipe_cpi;
        real single_time_ns;
        real pipe_time_ns;
        real speedup;
        real required_freq_ratio;
        real actual_freq_ratio;
        real break_even_tpipe;
        begin
            load_benchmark(bench_id);
            run_one_mode(0, single_cycles, single_inst, single_result,
                         single_stall, single_load_use_stall, single_branch_flush,
                         single_mispredict, single_forward_exmem, single_forward_memwb);

            load_benchmark(bench_id);
            run_one_mode(1, pipe_cycles, pipe_inst, pipe_result,
                         pipe_stall, pipe_load_use_stall, pipe_branch_flush,
                         pipe_mispredict, pipe_forward_exmem, pipe_forward_memwb);

            if (single_result != pipe_result) begin
                $display("ERROR: %0s result mismatch single=0x%08x pipe=0x%08x",
                         bench_name, single_result, pipe_result);
                $finish;
            end

            cycle_ratio = 1.0 * single_cycles / pipe_cycles;
            single_cpi = 1.0 * single_cycles / single_inst;
            pipe_cpi = 1.0 * pipe_cycles / pipe_inst;
            single_time_ns = single_cycles * single_clk_ns;
            pipe_time_ns = pipe_cycles * pipe_clk_ns;
            speedup = single_time_ns / pipe_time_ns;
            required_freq_ratio = 1.0 * pipe_cycles / single_cycles;
            actual_freq_ratio = single_clk_ns / pipe_clk_ns;
            break_even_tpipe = single_time_ns / pipe_cycles;

            $display("");
            $display("BENCH %0s", bench_name);
            $display("  cycles: single=%0d pipeline=%0d single/pipeline=%0.3fx",
                     single_cycles, pipe_cycles, cycle_ratio);
            $display("  inst:   single=%0d pipeline=%0d cpi_single=%0.3f cpi_pipeline=%0.3f",
                     single_inst, pipe_inst, single_cpi, pipe_cpi);
            $display("  result: 0x%08x", single_result);
            $display("  time:   single=%0.3f ns pipeline=%0.3f ns speedup=%0.3fx",
                     single_time_ns, pipe_time_ns, speedup);
            $display("  freq ratio: actual=%0.3fx required=%0.3fx break_even_Tpipe=%0.3f ns",
                     actual_freq_ratio, required_freq_ratio, break_even_tpipe);
            $display("  stalls: pipeline_total=%0d load_use=%0d branch_flush=%0d mispredict=%0d",
                     pipe_stall, pipe_load_use_stall, pipe_branch_flush, pipe_mispredict);
            $display("  forwarding: pipeline_exmem=%0d pipeline_memwb=%0d",
                     pipe_forward_exmem, pipe_forward_memwb);
            $display("PERFCSV,%0s,%0d,%0d,%0d,%0d,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0d,%0d,%0d,%0d,%0d,%0d,0x%08x",
                     bench_name,
                     single_cycles,
                     pipe_cycles,
                     single_inst,
                     pipe_inst,
                     single_cpi,
                     pipe_cpi,
                     single_time_ns,
                     pipe_time_ns,
                     speedup,
                     required_freq_ratio,
                     actual_freq_ratio,
                     pipe_stall,
                     pipe_load_use_stall,
                     pipe_branch_flush,
                     pipe_mispredict,
                     pipe_forward_exmem,
                     pipe_forward_memwb,
                     single_result);
        end
    endtask

    always @(posedge clk) begin
        if (!rst_n) begin
            active_result_seen <= 0;
            active_result_value <= 0;
        end else if (dmem_valid && dmem_ready) begin
            if (dmem_we) begin
                dmem[dmem_addr[9:2]] <= dmem_wdata;
                if (dmem_addr == RESULT_ADDR) begin
                    active_result_seen <= 1;
                    active_result_value <= dmem_wdata;
                end
            end
        end
    end

    // 5-bit mask: bit i = run benchmark i.  Default 0x1F = all five.
    // Override via XSim plusarg `+BENCH_MASK=04` (hex, e.g. 04 = only id=2).
    reg [31:0] bench_mask;

    initial begin
        single_clk_ns = 10.0;
        pipe_clk_ns = 10.0;
        bench_mask = 32'h1F;
        if (!$value$plusargs("SINGLE_CLK_NS=%f", single_clk_ns))
            $display("INFO: SINGLE_CLK_NS not supplied; using 10.000 ns");
        if (!$value$plusargs("PIPE_CLK_NS=%f", pipe_clk_ns))
            $display("INFO: PIPE_CLK_NS not supplied; using 10.000 ns");
        if (!$value$plusargs("BENCH_MASK=%h", bench_mask))
            bench_mask = 32'h1F;

        $display("PERF timing inputs: SINGLE_CLK_NS=%0.3f PIPE_CLK_NS=%0.3f",
                 single_clk_ns, pipe_clk_ns);
        $display("PERF bench_mask = 0x%02x (bit i selects benchmark i)", bench_mask[4:0]);
        $display("PERFCSV_HEADER,bench,single_cycles,pipeline_cycles,single_inst,pipeline_inst,single_cpi,pipeline_cpi,single_time_ns,pipeline_time_ns,speedup,required_freq_ratio,actual_freq_ratio,pipeline_stall,pipeline_load_use_stall,pipeline_branch_flush,pipeline_mispredict,pipeline_forward_exmem,pipeline_forward_memwb,result");

        if (bench_mask[0]) run_benchmark_pair(0, "arithmetic_loop");
        if (bench_mask[1]) run_benchmark_pair(1, "raw_hazard_loop");
        if (bench_mask[2]) run_benchmark_pair(2, "load_use_loop");
        if (bench_mask[3]) run_benchmark_pair(3, "independent_alu_stream");
        if (bench_mask[4]) run_benchmark_pair(4, "unrolled_independent_loop");

        $display("");
        $display("PERF metrics complete");
        $finish;
    end

endmodule
