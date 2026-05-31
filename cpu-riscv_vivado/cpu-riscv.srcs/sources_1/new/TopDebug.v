`timescale 1ns / 1ps

module TopDebug (
    input wire clk,
    input wire rst_n,
    input wire mode,
    input wire uart_rx,
    output wire uart_tx,

    input wire ps2_clk,
    input wire ps2_data,
    output wire [5:0] led,
    output wire [6:0]  seg0,
    output wire        seg0_dp,
    output wire [3:0]  dig0_sel,
    output wire [6:0]  seg1,
    output wire        seg1_dp,
    output wire [3:0]  dig1_sel,

    // Debug LEDs (D2_0~D2_7) for calculator FSM state
    output wire [7:0] dbg_led
);

    reg [1:0] clk_div;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_div <= 2'b00;
        end else begin
            clk_div <= clk_div + 2'b01;
        end
    end

    wire logic_clk = clk_div[1];

    TopDebugSystem #(
        .CLK_FREQ             (25_000_000)
    ) u_top_debug_system (
        .clk                  (logic_clk),
        .rst_n                (rst_n),
        .mode                 (mode),
        .uart_rx              (uart_rx),
        .uart_tx              (uart_tx),
        .ps2_clk              (ps2_clk),
        .ps2_data             (ps2_data),
        .led                  (led),
        .dbg_led              (dbg_led),
        .seg0                 (seg0),
        .seg0_dp              (seg0_dp),
        .dig0_sel             (dig0_sel),
        .seg1                 (seg1),
        .seg1_dp              (seg1_dp),
        .dig1_sel             (dig1_sel),
        .host_imem_we         (1'b0),
        .host_imem_addr       (32'b0),
        .host_imem_wdata      (32'b0),
        .host_dmem_we         (1'b0),
        .host_dmem_addr       (32'b0),
        .host_dmem_wdata      (32'b0),
        .host_dmem_rdata      (),
        .dbg_pause_req        (1'b0),
        .dbg_step_req         (1'b0),
        .dbg_continue_req     (1'b0),
        .dbg_snapshot_req     (1'b0),
        .dbg_reg_addr         (5'b0),
        .dbg_reg_data         (),
        .dbg_pc               (),
        .dbg_halted           (),
        .dbg_mode             (),
        .dbg_snap_valid       (),
        .dbg_snap_rf          (),
        .dbg_snap_stage_pc    (),
        .dbg_snap_stage_instr (),
        .dbg_snap_hazard      (),
        .perf_cycle_cnt       (),
        .perf_inst_cnt        ()
    );

endmodule

module TopDebugHarness (
    input wire clk,
    input wire rst_n,
    input wire mode,
    input wire uart_rx,
    output wire uart_tx,

    input wire ps2_clk,
    input wire ps2_data,
    output wire [5:0] led,

    output wire [6:0]  seg0,
    output wire        seg0_dp,
    output wire [3:0]  dig0_sel,
    output wire [6:0]  seg1,
    output wire        seg1_dp,
    output wire [3:0]  dig1_sel,


    output wire [7:0]  dbg_led,
    input wire host_imem_we,
    input wire [31:0] host_imem_addr,
    input wire [31:0] host_imem_wdata,

    input wire host_dmem_we,
    input wire [31:0] host_dmem_addr,
    input wire [31:0] host_dmem_wdata,
    output wire [31:0] host_dmem_rdata,

    input wire dbg_pause_req,
    input wire dbg_step_req,
    input wire dbg_continue_req,
    input wire dbg_snapshot_req,
    input wire [4:0] dbg_reg_addr,
    output wire [31:0] dbg_reg_data,
    output wire [31:0] dbg_pc,
    output wire dbg_halted,
    output wire dbg_mode,
    output wire dbg_snap_valid,
    output wire [1023:0] dbg_snap_rf,
    output wire [159:0] dbg_snap_stage_pc,
    output wire [159:0] dbg_snap_stage_instr,
    output wire [7:0] dbg_snap_hazard,
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt
);

    TopDebugSystem u_top_debug_system (
        .clk                  (clk),
        .rst_n                (rst_n),
        .mode                 (mode),
        .uart_rx              (uart_rx),
        .uart_tx              (uart_tx),
        .ps2_clk              (ps2_clk),
        .ps2_data             (ps2_data),
        .led                  (led),
        .dbg_led              (dbg_led),
        .seg0                 (seg0),
        .seg0_dp              (seg0_dp),
        .dig0_sel             (dig0_sel),
        .seg1                 (seg1),
        .seg1_dp              (seg1_dp),
        .dig1_sel             (dig1_sel),
        .host_imem_we         (host_imem_we),
        .host_imem_addr       (host_imem_addr),
        .host_imem_wdata      (host_imem_wdata),
        .host_dmem_we         (host_dmem_we),
        .host_dmem_addr       (host_dmem_addr),
        .host_dmem_wdata      (host_dmem_wdata),
        .host_dmem_rdata      (host_dmem_rdata),
        .dbg_pause_req        (dbg_pause_req),
        .dbg_step_req         (dbg_step_req),
        .dbg_continue_req     (dbg_continue_req),
        .dbg_snapshot_req     (dbg_snapshot_req),
        .dbg_reg_addr         (dbg_reg_addr),
        .dbg_reg_data         (dbg_reg_data),
        .dbg_pc               (dbg_pc),
        .dbg_halted           (dbg_halted),
        .dbg_mode             (dbg_mode),
        .dbg_snap_valid       (dbg_snap_valid),
        .dbg_snap_rf          (dbg_snap_rf),
        .dbg_snap_stage_pc    (dbg_snap_stage_pc),
        .dbg_snap_stage_instr (dbg_snap_stage_instr),
        .dbg_snap_hazard      (dbg_snap_hazard),
        .perf_cycle_cnt       (perf_cycle_cnt),
        .perf_inst_cnt        (perf_inst_cnt)
    );

endmodule

module TopDebugSystem #(
    parameter CLK_FREQ = 100_000_000
) (
    input wire clk,
    input wire rst_n,
    input wire mode,
    input wire uart_rx,
    output wire uart_tx,

    input wire ps2_clk,
    input wire ps2_data,
    output wire [5:0] led,

    output wire [6:0]  seg0,
    output wire        seg0_dp,
    output wire [3:0]  dig0_sel,
    output wire [6:0]  seg1,
    output wire        seg1_dp,
    output wire [3:0]  dig1_sel,


    output wire [7:0]  dbg_led,
    input wire host_imem_we,
    input wire [31:0] host_imem_addr,
    input wire [31:0] host_imem_wdata,

    input wire host_dmem_we,
    input wire [31:0] host_dmem_addr,
    input wire [31:0] host_dmem_wdata,
    output wire [31:0] host_dmem_rdata,

    input wire dbg_pause_req,
    input wire dbg_step_req,
    input wire dbg_continue_req,
    input wire dbg_snapshot_req,
    input wire [4:0] dbg_reg_addr,
    output wire [31:0] dbg_reg_data,
    output wire [31:0] dbg_pc,
    output wire dbg_halted,
    output wire dbg_mode,
    output wire dbg_snap_valid,
    output wire [1023:0] dbg_snap_rf,
    output wire [159:0] dbg_snap_stage_pc,
    output wire [159:0] dbg_snap_stage_instr,
    output wire [7:0] dbg_snap_hazard,
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt
);

    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire [31:0] host_imem_rdata;
    wire imem_valid;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire dmem_we;
    wire dmem_valid;
    wire dmem_ready;
    reg bench_done;
    reg [31:0] bench_cycle_cnt;
    reg [31:0] bench_inst_cnt;

    wire [7:0] uart_rx_data;
    wire uart_rx_valid;
    wire [7:0] uart_tx_data;
    wire uart_tx_start;
    wire uart_tx_busy;

    wire uart_cpu_halt;
    wire uart_cpu_step;
    wire uart_cpu_reset;
    wire [4:0] uart_dbg_reg_addr;
    wire uart_inst_dbg_en;
    wire uart_inst_wr_en;
    wire [31:0] uart_inst_dbg_addr;
    wire [31:0] uart_inst_wr_data;
    wire uart_dmem_dbg_en;
    wire uart_dmem_wr_en;
    wire [31:0] uart_dmem_dbg_addr;
    wire [31:0] uart_dmem_wr_data;

    reg uart_cpu_halt_d;
    reg uart_cpu_step_d;

    wire uart_pause_req;
    wire uart_continue_req;
    wire uart_step_req;
    wire cpu_rst_n;

    wire effective_host_imem_we;
    wire [31:0] effective_host_imem_addr;
    wire [31:0] effective_host_imem_wdata;
    wire effective_host_dmem_we;
    wire [31:0] effective_host_dmem_addr;
    wire [31:0] effective_host_dmem_wdata;
    wire [4:0] effective_dbg_reg_addr;
    wire [31:0] status_data;

    localparam [31:0] PERF_RESULT_ADDR = 32'h0000_0200;

    assign uart_pause_req = uart_cpu_halt & ~uart_cpu_halt_d;
    assign uart_continue_req = ~uart_cpu_halt & uart_cpu_halt_d;
    assign uart_step_req = uart_cpu_halt & uart_cpu_step & ~uart_cpu_step_d;
    assign cpu_rst_n = rst_n;  // FIXME: bypass uart_cpu_reset for debug
    // assign cpu_rst_n = rst_n & ~uart_cpu_reset;

    assign effective_host_imem_we = uart_inst_dbg_en ? uart_inst_wr_en : host_imem_we;
    assign effective_host_imem_addr = uart_inst_dbg_en ? uart_inst_dbg_addr : host_imem_addr;
    assign effective_host_imem_wdata = uart_inst_dbg_en ? uart_inst_wr_data : host_imem_wdata;
    assign effective_host_dmem_we = uart_dmem_dbg_en ? uart_dmem_wr_en : host_dmem_we;
    assign effective_host_dmem_addr = uart_dmem_dbg_en ? uart_dmem_dbg_addr : host_dmem_addr;
    assign effective_host_dmem_wdata = uart_dmem_dbg_en ? uart_dmem_wr_data : host_dmem_wdata;
    assign effective_dbg_reg_addr = (dbg_reg_addr != 5'b0) ? dbg_reg_addr : uart_dbg_reg_addr;
    assign status_data = {31'b0, bench_done};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || !cpu_rst_n) begin
            uart_cpu_halt_d <= 1'b0;
            uart_cpu_step_d <= 1'b0;
        end else begin
            uart_cpu_halt_d <= uart_cpu_halt;
            uart_cpu_step_d <= uart_cpu_step;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bench_done <= 1'b0;
            bench_cycle_cnt <= 32'b0;
            bench_inst_cnt <= 32'b0;
        end else if (!cpu_rst_n) begin
            bench_done <= 1'b0;
            bench_cycle_cnt <= 32'b0;
            bench_inst_cnt <= 32'b0;
        end else if (!bench_done && dmem_valid && dmem_we && (dmem_addr == PERF_RESULT_ADDR)) begin
            bench_done <= 1'b1;
            bench_cycle_cnt <= perf_cycle_cnt[31:0];
            bench_inst_cnt <= perf_inst_cnt[31:0];
        end
    end

    UartRx #(
        .CLK_FREQ (CLK_FREQ)
    ) u_uart_rx (
        .clk      (clk),
        .rst_n    (rst_n),
        .rx_pin   (uart_rx),
        .rx_data  (uart_rx_data),
        .rx_valid (uart_rx_valid)
    );

    UartTx #(
        .CLK_FREQ (CLK_FREQ)
    ) u_uart_tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .tx_data  (uart_tx_data),
        .tx_start (uart_tx_start),
        .tx_busy  (uart_tx_busy),
        .tx_pin   (uart_tx)
    );

    DebugController u_debug_controller (
        .clk           (clk),
        .rst_n         (rst_n),
        .rx_data       (uart_rx_data),
        .rx_valid      (uart_rx_valid),
        .tx_data       (uart_tx_data),
        .tx_start      (uart_tx_start),
        .tx_busy       (uart_tx_busy),
        .cpu_halt      (uart_cpu_halt),
        .cpu_step      (uart_cpu_step),
        .cpu_reset     (uart_cpu_reset),
        .dbg_reg_addr  (uart_dbg_reg_addr),
        .dbg_reg_data  (dbg_reg_data),
        .inst_dbg_en   (uart_inst_dbg_en),
        .inst_wr_en    (uart_inst_wr_en),
        .inst_dbg_addr (uart_inst_dbg_addr),
        .inst_wr_data  (uart_inst_wr_data),
        .inst_rd_data  (host_imem_rdata),
        .dmem_dbg_en   (uart_dmem_dbg_en),
        .dmem_wr_en    (uart_dmem_wr_en),
        .dmem_dbg_addr (uart_dmem_dbg_addr),
        .dmem_wr_data  (uart_dmem_wr_data),
        .dmem_rd_data  (host_dmem_rdata),
        .perf_cycle_data(bench_cycle_cnt),
        .perf_inst_data (bench_inst_cnt),
        .status_data    (status_data),
        .dbg_pc        (dbg_pc)
    );

    instruction_memory u_instruction_memory (
        .clk        (clk),
        .cpu_addr   (imem_addr),
        .cpu_rdata  (imem_rdata),
        .host_we    (effective_host_imem_we),
        .host_addr  (effective_host_imem_addr),
        .host_wdata (effective_host_imem_wdata),
        .host_rdata (host_imem_rdata)
    );

    data_memory u_data_memory (
        .clk        (clk),
        .cpu_valid  (dmem_valid),
        .cpu_we     (dmem_we),
        .cpu_addr   (dmem_addr),
        .cpu_wdata  (dmem_wdata),
        .cpu_rdata  (dmem_rdata),
        .cpu_ready  (dmem_ready),
        .host_we    (effective_host_dmem_we),
        .host_addr  (effective_host_dmem_addr),
        .host_wdata (effective_host_dmem_wdata),
        .host_rdata (host_dmem_rdata)
    );

    // ── PS/2 decoded signals (from cpu_riscv_top, used by calculator below) ──
    // Must be declared BEFORE the instantiation that uses them, otherwise
    // Verilog implicitly creates 1-bit wires at first use and the later
    // explicit declarations cause "already implicitly declared" errors.
    wire [7:0] ps2_keycode;
    wire       ps2_key_valid;

    cpu_riscv_top u_cpu_riscv_top (
        .clk                  (clk),
        .rst_n                (cpu_rst_n),
        .mode                 (mode),
        .ps2_clk              (ps2_clk),
        .ps2_data             (ps2_data),
        .ps2_keycode          (ps2_keycode),
        .ps2_key_valid        (ps2_key_valid),
        .led                  (led),  // restored for MMIO
        .imem_addr            (imem_addr),
        .imem_rdata           (imem_rdata),
        .imem_valid           (imem_valid),
        .dmem_addr            (dmem_addr),
        .dmem_wdata           (dmem_wdata),
        .dmem_rdata           (dmem_rdata),
        .dmem_we              (dmem_we),
        .dmem_valid           (dmem_valid),
        .dmem_ready           (dmem_ready),
        .dbg_pause_req        (dbg_pause_req | uart_pause_req),
        .dbg_step_req         (dbg_step_req | uart_step_req),
        .dbg_continue_req     (dbg_continue_req | uart_continue_req),
        .dbg_snapshot_req     (dbg_snapshot_req),
        .dbg_pc               (dbg_pc),
        .dbg_halted           (dbg_halted),
        .dbg_mode             (dbg_mode),
        .dbg_reg_addr         (effective_dbg_reg_addr),
        .dbg_reg_data         (dbg_reg_data),
        .dbg_snap_valid       (dbg_snap_valid),
        .dbg_snap_rf          (dbg_snap_rf),
        .dbg_snap_stage_pc    (dbg_snap_stage_pc),
        .dbg_snap_stage_instr (dbg_snap_stage_instr),
        .dbg_snap_hazard      (dbg_snap_hazard),
        .perf_cycle_cnt       (perf_cycle_cnt),
        .perf_inst_cnt        (perf_inst_cnt)
    );

    // ── Calculator (independent of CPU) ──────────────────────────
    wire [13:0] calc_result;
    wire        calc_result_valid;
    wire [2:0]  calc_state;

    calculator_fsm u_calc_fsm (
        .clk          (clk),
        .rst_n        (rst_n),
        .keycode      (ps2_keycode),
        .key_valid    (ps2_key_valid),
        .result       (calc_result),
        .result_valid (calc_result_valid),
        .state_out    (calc_state)
    );

    // ── DEBUG: show calculator state on dbg_led (D2_0~D2_7) ─────
    reg [23:0] key_stretch_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            key_stretch_cnt <= 24'd0;
        else if (ps2_key_valid)
            key_stretch_cnt <= 24'd12_500_000;  // 0.5s at 25MHz
        else if (key_stretch_cnt > 0)
            key_stretch_cnt <= key_stretch_cnt - 1;
    end
    assign dbg_led = {1'b0, 1'b0, (key_stretch_cnt > 0), calc_result_valid, calc_state};

    seg7_driver u_seg7 (
        .clk          (clk),
        .rst_n        (rst_n),
        .value        (calc_result),
        .value_valid  (calc_result_valid),
        .seg0         (seg0),
        .seg0_dp      (seg0_dp),
        .dig0_sel     (dig0_sel),
        .seg1         (seg1),
        .seg1_dp      (seg1_dp),
        .dig1_sel     (dig1_sel)
    );


endmodule
