// cpu_riscv_timing_top.v
// Implementation/timing wrapper for FPGA place-and-route.
//
// This is not the simulation top. It keeps the CPU's wide instruction/data
// memory interfaces inside the FPGA so Vivado does not map every bus bit to
// a package pin when generating post-route timing reports.

`timescale 1ns / 1ps

module cpu_riscv_timing_top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        mode,
    output wire [31:0] dbg_pc,
    output wire        dbg_halted,
    output wire [31:0] dbg_reg_data
);

    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire        imem_valid;

    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [31:0] dmem_rdata;
    wire        dmem_we;
    wire        dmem_valid;
    wire        dmem_ready;

    wire [4:0] dbg_reg_addr;
    assign dbg_reg_addr = dbg_pc[6:2];

    (* keep_hierarchy = "yes" *)
    cpu_riscv_top u_cpu (
        .clk          (clk),
        .rst_n        (rst_n),
        .mode         (mode),
        .imem_addr    (imem_addr),
        .imem_rdata   (imem_rdata),
        .imem_valid   (imem_valid),
        .dmem_addr    (dmem_addr),
        .dmem_wdata   (dmem_wdata),
        .dmem_rdata   (dmem_rdata),
        .dmem_we      (dmem_we),
        .dmem_valid   (dmem_valid),
        .dmem_ready   (dmem_ready),
        .dbg_pc       (dbg_pc),
        .dbg_halted   (dbg_halted),
        .dbg_reg_addr (dbg_reg_addr),
        .dbg_reg_data (dbg_reg_data)
    );

    localparam MEM_WORDS = 256;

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
            imem[i] = 32'h0000_0013; // addi x0, x0, 0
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
