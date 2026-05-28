`timescale 1ns / 1ps
// Vivado timing wrapper for the single-cycle core.
//
// This wrapper exposes the textbook single-cycle long combinational path
//
//   pc_if -> imem -> decode -> ALU -> wb_mux -> regfile.D
//
// to setup analysis. Two anti-DCE knobs are required because Vivado is very
// aggressive about constant-folding when memories have only initial values:
//
//  1. `imem_runtime_xor` / `dmem_runtime_xor` are 32-bit input pins that get
//     XOR-ed into the memory read outputs. Drive them to 0 at the constraint
//     level and behaviour is identical to a normal RAM read, but synthesis
//     cannot prove the imem/dmem contents are constants, so the whole
//     datapath downstream of imem_rdata must be preserved.
//
//  2. `dbg_rf_xor` exposes an XOR-fold of every architectural register in
//     the regfile. Because that output depends on the entire writeback chain,
//     synthesis must compute wb_data correctly, which in turn forces
//     decode -> ALU -> wb_mux to stay alive.
//
// Without these knobs Vivado prunes everything except the PC adder and the
// perf counter, making the reported Fmax meaningless (>300 MHz).

module cpu_riscv_single_timing_wrapper (
    input  wire        clk,
    input  wire        rst_n,
    // Anti-DCE inputs: drive to 0 externally; their presence prevents the
    // synthesizer from folding the imem/dmem contents into constants.
    input  wire [31:0] imem_runtime_xor,
    input  wire [31:0] dmem_runtime_xor,
    output wire [31:0] dbg_pc,
    output wire        dbg_halted,
    output wire [31:0] dbg_reg_data,
    output wire [31:0] dbg_rf_xor,
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt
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

    // ---------------- Async-read distributed RAM ---------------------------
    // The DONT_TOUCH attribute, plus the XOR with imem_runtime_xor on the
    // read path, defeats Vivado's constant-folding of the memory contents.
    (* DONT_TOUCH = "true", ram_style = "distributed" *)
    reg [31:0] imem [0:MEM_WORDS-1];
    (* DONT_TOUCH = "true", ram_style = "distributed" *)
    reg [31:0] dmem [0:MEM_WORDS-1];

    wire [7:0] imem_word_addr = imem_addr[9:2];
    wire [7:0] dmem_word_addr = dmem_addr[9:2];

    // Combinational reads -- gated only by an XOR against an external port to
    // stop synthesis from treating the memory output as a known constant.
    assign imem_rdata = imem[imem_word_addr] ^ imem_runtime_xor;
    assign dmem_rdata = dmem[dmem_word_addr] ^ dmem_runtime_xor;
    assign dmem_ready = 1'b1;

    integer i;
    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) begin
            imem[i] = 32'h0000_0013;
            dmem[i] = 32'h0000_0000;
        end
    end

    // dmem writes still clocked so regfile.D remains the only synchronous
    // endpoint of the long combinational chain.
    always @(posedge clk) begin
        if (dmem_valid && dmem_we)
            dmem[dmem_word_addr] <= dmem_wdata;
    end

    // ---------------- Force the whole regfile to be observed --------------
    // Without an output that depends on the WB chain, synthesis sees no
    // observable consumer of regfile.D and prunes the whole datapath.
    reg [31:0] rf_xor;
    integer k;
    always @(*) begin
        rf_xor = 32'b0;
        for (k = 0; k < 32; k = k + 1)
            rf_xor = rf_xor ^ rf_snapshot_bus[k*32 +: 32];
    end
    assign dbg_rf_xor = rf_xor;

endmodule
