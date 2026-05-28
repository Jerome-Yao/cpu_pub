`timescale 1ns / 1ps
// Vivado timing wrapper for the 5-stage pipeline core — pin-minimal flavor.
//
// Same anti-DCE and pin-budget story as the single-cycle wrapper.
//
// Memory keeps SYNCHRONOUS read (BRAM output register at IF/ID boundary)
// because that is the right model for a pipelined CPU.  ram_style="block"
// here will actually map to BRAM (sync read is BRAM-legal on 7-series).
//
// Initial contents come from batch_test.mem (real program) + dmem_init.mem
// (address-derived); pre-fill with address-derived values to keep entries
// outside the hex file non-constant, otherwise Vivado collapses the address
// mux.
//
// Port budget: 1 clk + 1 rst_n + 1 imem_runtime_xor + 1 dmem_runtime_xor
//              + 32 perf_cycle_cnt + 32 perf_inst_cnt + 1 dbg_rf_xor
//            = 69 pins → fits xc7a35tcsg324-1 (210).

module cpu_riscv_pipeline_timing_wrapper (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        imem_runtime_xor,
    input  wire        dmem_runtime_xor,
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt,
    output wire        dbg_rf_xor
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

    wire [31:0] dbg_pc_unused;
    wire        dbg_halted_unused;
    wire [31:0] dbg_reg_data_unused;
    wire [1023:0] rf_snapshot_bus;
    wire [159:0]  stage_pc_bus_unused;
    wire [159:0]  stage_instr_bus_unused;
    wire [7:0]    hazard_flags_unused;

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
        .dbg_pc         (dbg_pc_unused),
        .dbg_halted     (dbg_halted_unused),
        .dbg_reg_addr   (5'b0),
        .dbg_reg_data   (dbg_reg_data_unused),
        .rf_snapshot_bus(rf_snapshot_bus),
        .stage_pc_bus   (stage_pc_bus_unused),
        .stage_instr_bus(stage_instr_bus_unused),
        .hazard_flags   (hazard_flags_unused),
        .perf_cycle_cnt (pipe_perf_cycle_cnt),
        .perf_inst_cnt  (pipe_perf_inst_cnt),
        .perf_stall_cnt (pipe_perf_stall_cnt),
        .perf_load_use_stall_cnt(pipe_perf_load_use_stall_cnt),
        .perf_branch_flush_cnt  (pipe_perf_branch_flush_cnt),
        .perf_mispredict_cnt    (pipe_perf_mispredict_cnt),
        .perf_forward_exmem_cnt (pipe_perf_forward_exmem_cnt),
        .perf_forward_memwb_cnt (pipe_perf_forward_memwb_cnt)
    );

    // XOR-fold all extra counters into perf_cycle_cnt so they survive.
    assign perf_cycle_cnt = pipe_perf_cycle_cnt ^
                            pipe_perf_stall_cnt ^
                            pipe_perf_load_use_stall_cnt ^
                            pipe_perf_branch_flush_cnt ^
                            pipe_perf_mispredict_cnt ^
                            pipe_perf_forward_exmem_cnt ^
                            pipe_perf_forward_memwb_cnt;
    assign perf_inst_cnt  = pipe_perf_inst_cnt;

    (* DONT_TOUCH = "true", ram_style = "block" *)
    reg [31:0] imem [0:MEM_WORDS-1];
    (* DONT_TOUCH = "true", ram_style = "block" *)
    reg [31:0] dmem [0:MEM_WORDS-1];

    wire [7:0] imem_word_addr = imem_addr[9:2];
    wire [7:0] dmem_word_addr = dmem_addr[9:2];

    reg [31:0] imem_rdata_q;
    reg [31:0] dmem_rdata_q;

    wire [31:0] imem_xor_vec = {32{imem_runtime_xor}};
    wire [31:0] dmem_xor_vec = {32{dmem_runtime_xor}};

    assign imem_rdata = imem_rdata_q ^ imem_xor_vec;
    assign dmem_rdata = dmem_rdata_q ^ dmem_xor_vec;
    assign dmem_ready = 1'b1;

    integer init_i;
    initial begin
        for (init_i = 0; init_i < MEM_WORDS; init_i = init_i + 1) begin
            imem[init_i] = 32'hDEAD_0000 | init_i;
            dmem[init_i] = 32'hBEEF_0000 | init_i;
        end
        $readmemh("batch_test.mem", imem);
        $readmemh("dmem_init.mem", dmem);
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

    // ---------------- Regfile observer (single-bit) ---------------
    wire [31:0] rf_xor_word;
    assign rf_xor_word = rf_snapshot_bus[1023:992] ^ rf_snapshot_bus[991:960] ^
                         rf_snapshot_bus[959:928]  ^ rf_snapshot_bus[927:896] ^
                         rf_snapshot_bus[895:864]  ^ rf_snapshot_bus[863:832] ^
                         rf_snapshot_bus[831:800]  ^ rf_snapshot_bus[799:768] ^
                         rf_snapshot_bus[767:736]  ^ rf_snapshot_bus[735:704] ^
                         rf_snapshot_bus[703:672]  ^ rf_snapshot_bus[671:640] ^
                         rf_snapshot_bus[639:608]  ^ rf_snapshot_bus[607:576] ^
                         rf_snapshot_bus[575:544]  ^ rf_snapshot_bus[543:512] ^
                         rf_snapshot_bus[511:480]  ^ rf_snapshot_bus[479:448] ^
                         rf_snapshot_bus[447:416]  ^ rf_snapshot_bus[415:384] ^
                         rf_snapshot_bus[383:352]  ^ rf_snapshot_bus[351:320] ^
                         rf_snapshot_bus[319:288]  ^ rf_snapshot_bus[287:256] ^
                         rf_snapshot_bus[255:224]  ^ rf_snapshot_bus[223:192] ^
                         rf_snapshot_bus[191:160]  ^ rf_snapshot_bus[159:128] ^
                         rf_snapshot_bus[127:96]   ^ rf_snapshot_bus[95:64]   ^
                         rf_snapshot_bus[63:32]    ^ rf_snapshot_bus[31:0];
    assign dbg_rf_xor = ^rf_xor_word;

endmodule
