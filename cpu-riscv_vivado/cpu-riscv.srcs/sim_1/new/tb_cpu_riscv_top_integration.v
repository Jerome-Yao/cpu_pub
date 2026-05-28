`timescale 1ns / 1ps

module tb_cpu_riscv_top_integration;
    localparam IMEM_WORDS = 256;
    localparam DMEM_WORDS = 256;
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

    reg dbg_pause_req;
    reg dbg_step_req;
    reg dbg_continue_req;
    reg dbg_snapshot_req;
    wire [31:0] dbg_pc;
    wire dbg_halted;
    wire dbg_mode;
    reg [4:0] dbg_reg_addr;
    wire [31:0] dbg_reg_data;
    wire dbg_snap_valid;
    wire [1023:0] dbg_snap_rf;
    wire [159:0] dbg_snap_stage_pc;
    wire [159:0] dbg_snap_stage_instr;
    wire [7:0] dbg_snap_hazard;
    wire [31:0] perf_cycle_cnt;
    wire [31:0] perf_inst_cnt;
    wire [31:0] perf_stall_cnt;
    wire [31:0] perf_load_use_stall_cnt;
    wire [31:0] perf_branch_flush_cnt;
    wire [31:0] perf_mispredict_cnt;
    wire [31:0] perf_forward_exmem_cnt;
    wire [31:0] perf_forward_memwb_cnt;

    reg [31:0] imem [0:IMEM_WORDS-1];
    reg [31:0] dmem [0:DMEM_WORDS-1];
    integer i;
    integer errors;
    integer cycle;
    integer pass_seen;

    cpu_riscv_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .mode(mode),
        .imem_addr(imem_addr),
        .imem_rdata(imem_rdata),
        .imem_valid(imem_valid),
        .dmem_addr(dmem_addr),
        .dmem_wdata(dmem_wdata),
        .dmem_rdata(dmem_rdata),
        .dmem_we(dmem_we),
        .dmem_valid(dmem_valid),
        .dmem_ready(dmem_ready),
        .dbg_pause_req(dbg_pause_req),
        .dbg_step_req(dbg_step_req),
        .dbg_continue_req(dbg_continue_req),
        .dbg_snapshot_req(dbg_snapshot_req),
        .dbg_pc(dbg_pc),
        .dbg_halted(dbg_halted),
        .dbg_mode(dbg_mode),
        .dbg_reg_addr(dbg_reg_addr),
        .dbg_reg_data(dbg_reg_data),
        .dbg_snap_valid(dbg_snap_valid),
        .dbg_snap_rf(dbg_snap_rf),
        .dbg_snap_stage_pc(dbg_snap_stage_pc),
        .dbg_snap_stage_instr(dbg_snap_stage_instr),
        .dbg_snap_hazard(dbg_snap_hazard),
        .perf_cycle_cnt(perf_cycle_cnt),
        .perf_inst_cnt(perf_inst_cnt),
        .perf_stall_cnt(perf_stall_cnt),
        .perf_load_use_stall_cnt(perf_load_use_stall_cnt),
        .perf_branch_flush_cnt(perf_branch_flush_cnt),
        .perf_mispredict_cnt(perf_mispredict_cnt),
        .perf_forward_exmem_cnt(perf_forward_exmem_cnt),
        .perf_forward_memwb_cnt(perf_forward_memwb_cnt)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    always @(*) begin
        if (imem_addr[31:2] < IMEM_WORDS) begin
            imem_rdata = imem[imem_addr[31:2]];
        end else begin
            imem_rdata = NOP;
        end

        if (dmem_addr[31:2] < DMEM_WORDS) begin
            dmem_rdata = dmem[dmem_addr[31:2]];
        end else begin
            dmem_rdata = 32'h0000_0000;
        end
    end

    always @(posedge clk) begin
        if (rst_n && dmem_valid && dmem_we && dmem_addr[31:2] < DMEM_WORDS) begin
            dmem[dmem_addr[31:2]] <= dmem_wdata;
        end
    end

    task check32;
        input [1023:0] name;
        input [31:0] got;
        input [31:0] exp;
        begin
            if (got !== exp) begin
                $display("FAIL %0s: got=0x%08h expected=0x%08h", name, got, exp);
                errors = errors + 1;
            end else begin
                $display("PASS %0s", name);
            end
        end
    endtask

    initial begin
        errors = 0;
        pass_seen = 0;
        rst_n = 1'b0;
        mode = 1'b0;
        dmem_ready = 1'b1;
        dbg_pause_req = 1'b0;
        dbg_step_req = 1'b0;
        dbg_continue_req = 1'b0;
        dbg_snapshot_req = 1'b0;
        dbg_reg_addr = 5'd0;

        for (i = 0; i < IMEM_WORDS; i = i + 1) begin
            imem[i] = NOP;
        end
        for (i = 0; i < DMEM_WORDS; i = i + 1) begin
            dmem[i] = 32'h0000_0000;
        end
        $readmemh("cpu_integration_basic.hex", imem, 0, 19);

        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        for (cycle = 0; cycle < 200; cycle = cycle + 1) begin
            @(posedge clk);
            if (dmem[32'h120 >> 2] == 32'h0000_0055) begin
                pass_seen = 1;
                cycle = 200;
            end
        end

        repeat (2) @(posedge clk);

        if (!pass_seen) begin
            $display("FAIL pass_flag_timeout: dmem[0x120]=0x%08h", dmem[32'h120 >> 2]);
            errors = errors + 1;
        end else begin
            $display("PASS pass_flag_seen");
        end

        check32("add_result_dmem_0x100", dmem[32'h100 >> 2], 32'd17);
        check32("sub_result_dmem_0x104", dmem[32'h104 >> 2], 32'd7);
        check32("and_result_dmem_0x108", dmem[32'h108 >> 2], 32'd4);
        check32("or_result_dmem_0x10c", dmem[32'h10c >> 2], 32'd13);
        check32("lw_beq_path_dmem_0x110", dmem[32'h110 >> 2], 32'd18);
        check32("pass_flag_dmem_0x120", dmem[32'h120 >> 2], 32'h0000_0055);
        check32("fail_flag_dmem_0x124", dmem[32'h124 >> 2], 32'h0000_0000);

        if (errors == 0) $display("tb_cpu_riscv_top_integration PASS");
        else $display("tb_cpu_riscv_top_integration FAIL errors=%0d", errors);
        $finish;
    end
endmodule
