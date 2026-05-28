`timescale 1ns / 1ps
// Vivado timing wrapper for the single-cycle core — pin-minimal flavor.
//
// This wrapper exposes the textbook single-cycle long combinational path
//   pc_if -> imem -> decode -> ALU -> wb_mux -> regfile.D
// to setup analysis without blowing the FPGA I/O budget.
//
// Memory model: single-cycle requires ASYNCHRONOUS IMEM read (same-cycle
// PC -> rdata), so ram_style="block" is requested but Vivado will downgrade
// to distributed LUT-RAM (BRAM has no true async read on 7-series).  This
// matches what the real instruction_memory.v does on-board.
//
// Anti-DCE strategy:
//   imem_runtime_xor / dmem_runtime_xor are single-bit input pins replicated
//   across all 32 bits of the read data.  Combined with non-constant initial
//   contents loaded by $readmemh, this prevents Vivado from collapsing the
//   memory into a single constant — the read-mux tree survives synthesis.
//
//   dbg_rf_xor is a single-bit XOR-fold of all 32 architectural registers —
//   a tiny observer that still forces the WB chain to produce correct values.
//
// Port budget (xc7a35tcsg324-1 has 210 user I/O):
//   1 clk + 1 rst_n + 1 imem_runtime_xor + 1 dmem_runtime_xor
//   + 32 perf_cycle_cnt + 32 perf_inst_cnt + 1 dbg_rf_xor = 69 pins.

module cpu_riscv_single_timing_wrapper (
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
        .dbg_pc         (dbg_pc_unused),
        .dbg_halted     (dbg_halted_unused),
        .dbg_reg_addr   (5'b0),
        .dbg_reg_data   (dbg_reg_data_unused),
        .rf_snapshot_bus(rf_snapshot_bus),
        .stage_pc_bus   (stage_pc_bus_unused),
        .stage_instr_bus(stage_instr_bus_unused),
        .hazard_flags   (hazard_flags_unused),
        .perf_cycle_cnt (perf_cycle_cnt),
        .perf_inst_cnt  (perf_inst_cnt)
    );

    // ---------------- Async-read memory (BRAM-attributed) ------------
    // ram_style="block" is requested for parity with instruction_memory.v.
    // Vivado will downgrade to distributed LUT-RAM because the read is async
    // (required by single-cycle semantics) — but the resulting mux tree is
    // what the real on-board IMEM also synthesizes to.
    (* DONT_TOUCH = "true", ram_style = "block" *)
    reg [31:0] imem [0:MEM_WORDS-1];
    (* DONT_TOUCH = "true", ram_style = "block" *)
    reg [31:0] dmem [0:MEM_WORDS-1];

    wire [7:0] imem_word_addr = imem_addr[9:2];
    wire [7:0] dmem_word_addr = dmem_addr[9:2];

    // Single-bit XOR replicated 32× → all 32 data bits depend on the
    // unknown external pin → no constant folding possible.
    wire [31:0] imem_xor_vec = {32{imem_runtime_xor}};
    wire [31:0] dmem_xor_vec = {32{dmem_runtime_xor}};

    assign imem_rdata = imem[imem_word_addr] ^ imem_xor_vec;
    assign dmem_rdata = dmem[dmem_word_addr] ^ dmem_xor_vec;
    assign dmem_ready = 1'b1;

    // Load real (non-constant) contents so Vivado cannot collapse the
    // address mux. Pre-fill with address-derived values to cover entries
    // not present in the hex file, then overlay real program / data.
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
        if (dmem_valid && dmem_we)
            dmem[dmem_word_addr] <= dmem_wdata;
    end

    // ---------------- Regfile observer (single-bit) ---------------
    // XOR fold of all 32 regs → 1 output bit. Existence forces the WB
    // chain to be preserved by synthesis.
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
