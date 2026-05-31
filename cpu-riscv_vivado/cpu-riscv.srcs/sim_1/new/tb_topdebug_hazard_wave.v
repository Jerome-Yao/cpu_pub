`timescale 1ns / 1ps
// tb_topdebug_hazard_wave.v
//
// Minimal wave-only testbench for the TopDebug top.  Used solely to capture
// 3 hazard-resolution waveforms (load-use stall / forwarding / branch flush)
// while CPU runs hazard_demo.mem.  Make sure instruction_memory.v's HEX_FILE
// parameter points at hazard_demo.mem before running this simulation.
//
// Usage in Vivado:
//   Set this file as the simulation top.
//   Flow -> Run Simulation -> Run Behavioral Simulation.
//   In wave window add signals under:
//     dut.u_top_debug_system.u_cpu_riscv_top.u_pipeline_core.*
//   Then `run 5us` and zoom to the interesting cycles.

module tb_topdebug_hazard_wave;

    reg clk;
    reg rst_n;

    // Tie unused inputs to safe defaults
    wire        ps2_clk_q     = 1'b1;
    wire        ps2_data_q    = 1'b1;
    wire        uart_rx_q     = 1'b1;
    wire        uart_tx_q;
    wire [5:0]  led_q;
    wire [6:0]  seg0_q;
    wire        seg0_dp_q;
    wire [3:0]  dig0_sel_q;
    wire [6:0]  seg1_q;
    wire        seg1_dp_q;
    wire [3:0]  dig1_sel_q;
    wire [7:0]  dbg_led_q;

    // 100 MHz clock (TopDebug internally divides to 25 MHz logic_clk)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // mode = 1 -> pipeline core, where hazard handling lives
    TopDebug dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .mode     (1'b1),
        .uart_rx  (uart_rx_q),
        .uart_tx  (uart_tx_q),
        .ps2_clk  (ps2_clk_q),
        .ps2_data (ps2_data_q),
        .led      (led_q),
        .seg0     (seg0_q),
        .seg0_dp  (seg0_dp_q),
        .dig0_sel (dig0_sel_q),
        .seg1     (seg1_q),
        .seg1_dp  (seg1_dp_q),
        .dig1_sel (dig1_sel_q),
        .dbg_led  (dbg_led_q)
    );

    initial begin
        rst_n = 1'b0;
        #200;
        rst_n = 1'b1;
        #50000;        // ~50 us -- enough for hazard_demo to finish many times
        $finish;
    end

endmodule
