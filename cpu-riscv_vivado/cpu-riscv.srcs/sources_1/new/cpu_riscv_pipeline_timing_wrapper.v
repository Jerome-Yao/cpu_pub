`timescale 1ns / 1ps
// Vivado timing wrapper for the 5-stage pipeline core.
//
// Memory keeps SYNCHRONOUS read so the imem output register naturally lands
// between the IF and ID stages; this is the right model for a pipelined CPU
// and avoids stuffing the imem-read delay into the ID/EX stage's setup window.
// Same goes for the dmem.
//
// All eight pipeline performance counters are wired to a single 32-bit
// `perf_cycle_cnt` output (via XOR-fold) so the wrapper interface is simple
// enough to constrain, while preventing the synthesizer from pruning the
// extra counters from the core under that wrapper.

module cpu_riscv_pipeline_timing_wrapper (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] dbg_pc,
    output wire        dbg_halted,
    output wire [31:0] dbg_reg_data,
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

    wire [31:0] pipe_perf_cycle_cnt;
    wire [31:0] pipe_perf_inst_cnt;
    wire [31:0] pipe_perf_stall_cnt;
    wire [31:0] pipe_perf_load_use_stall_cnt;
    wire [31:0] pipe_perf_branch_flush_cnt;
    wire [31:0] pipe_perf_mispredict_cnt;
    wire [31:0] pipe_perf_forward_exmem_cnt;
    wire [31:0] pipe_perf_forward_memwb_cnt;

    (* keep_hierarchy = "yes" *)
    pipeline_core u_pipeline_core (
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
        .perf_cycle_cnt (pipe_perf_cycle_cnt),
        .perf_inst_cnt  (pipe_perf_inst_cnt),
        .perf_stall_cnt (pipe_perf_stall_cnt),
        .perf_load_use_stall_cnt(pipe_perf_load_use_stall_cnt),
        .perf_branch_flush_cnt  (pipe_perf_branch_flush_cnt),
        .perf_mispredict_cnt    (pipe_perf_mispredict_cnt),
        .perf_forward_exmem_cnt (pipe_perf_forward_exmem_cnt),
        .perf_forward_memwb_cnt (pipe_perf_forward_memwb_cnt)
    );

    // XOR-fold the secondary counters into perf_cycle_cnt so they are not
    // optimized away; primary cycle and instruction counts pass through.
    assign perf_cycle_cnt = pipe_perf_cycle_cnt ^
                            pipe_perf_stall_cnt ^
                            pipe_perf_load_use_stall_cnt ^
                            pipe_perf_branch_flush_cnt ^
                            pipe_perf_mispredict_cnt ^
                            pipe_perf_forward_exmem_cnt ^
                            pipe_perf_forward_memwb_cnt;
    assign perf_inst_cnt  = pipe_perf_inst_cnt;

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
