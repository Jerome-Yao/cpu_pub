`timescale 1ns / 1ps
// Vivado timing wrapper for the single-cycle core.
//
// This top keeps instruction/data memory inside the FPGA fabric so timing
// reports measure the CPU path instead of package-pin memory buses.

module cpu_riscv_single_timing_wrapper (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] dbg_pc,
    output wire        dbg_halted,
    output wire [31:0] dbg_reg_data,
    output wire [63:0] perf_cycle_cnt,
    output wire [63:0] perf_inst_cnt
);

    localparam MEM_WORDS = 256;

    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire        imem_valid;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire        dmem_we;
    wire        dmem_valid;
    wire        dmem_ready;

    wire [4:0] dbg_reg_addr = dbg_pc[6:2];
    wire [1023:0] rf_snapshot_bus;
    wire [159:0]  stage_pc_bus;
    wire [159:0]  stage_instr_bus;
    wire [7:0]    hazard_flags;

    (* keep_hierarchy = "yes" *)
    single_cycle_core u_single_cycle_core (
        .clk            (clk),
        .rst_n          (rst_n),
        .imem_addr      (imem_addr),
        .imem_rdata     (imem_rdata),
        .imem_valid     (imem_valid),
        .dmem_addr      (dmem_addr),
        .dmem_wdata     (dmem_wdata),
        .dmem_rdata     (dmem_rdata),
        .dmem_we        (dmem_we),
        .dmem_valid     (dmem_valid),
        .dmem_ready     (dmem_ready),
        .debug_halt     (1'b0),
        .debug_step     (1'b0),
        .dbg_pc         (dbg_pc),
        .dbg_halted     (dbg_halted),
        .dbg_reg_addr   (dbg_reg_addr),
        .dbg_reg_data   (dbg_reg_data),
        .rf_snapshot_bus(rf_snapshot_bus),
        .stage_pc_bus   (stage_pc_bus),
        .stage_instr_bus(stage_instr_bus),
        .hazard_flags   (hazard_flags),
        .perf_cycle_cnt (perf_cycle_cnt),
        .perf_inst_cnt  (perf_inst_cnt)
    );

    (* ram_style = "distributed" *) reg [31:0] imem [0:MEM_WORDS-1];
    (* ram_style = "distributed" *) reg [31:0] dmem [0:MEM_WORDS-1];

    wire [7:0] imem_word_addr = imem_addr[9:2];
    wire [7:0] dmem_word_addr = dmem_addr[9:2];

    reg [31:0] imem_rdata_q;
    reg [31:0] dmem_rdata_q;

    assign imem_rdata = imem_rdata_q;
    assign dmem_rdata = dmem_rdata_q;
    assign dmem_ready = 1'b1;

    integer i;
    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) begin
            imem[i] = 32'h0000_0013;
            dmem[i] = 32'h0000_0000;
        end
    end

    always @(posedge clk) begin
        if (imem_valid)
            imem_rdata_q <= imem[imem_word_addr];

        if (dmem_valid) begin
            dmem_rdata_q <= dmem[dmem_word_addr];
            if (dmem_we)
                dmem[dmem_word_addr] <= dmem_wdata;
        end
    end

endmodule
