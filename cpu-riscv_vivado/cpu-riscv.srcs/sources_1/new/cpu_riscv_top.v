`timescale 1ns / 1ps
// cpu_riscv_top.v
// Dual-mode top wrapper for single-cycle and pipeline cores with shared debug blocks.

module cpu_riscv_top (
    // Clock and reset
    input wire clk,
    input wire rst_n,

    // Mode selection (reset-only switch)
    input wire mode,  // 0=single-cycle, 1=pipeline

    // Instruction memory interface
    output wire [31:0] imem_addr,
    input wire [31:0] imem_rdata,
    output wire imem_valid,

    // PS/2 keyboard interface
    input wire ps2_clk,
    input wire ps2_data,

    // LED output
    output wire [5:0] led,

    // PS/2 decoded outputs (for external calculator)
    output wire [7:0] ps2_keycode,
    output wire        ps2_key_valid,

    // Data memory interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    input wire [31:0] dmem_rdata,
    output wire dmem_we,
    output wire dmem_valid,
    input wire dmem_ready,

    // Debug execution requests
    input wire dbg_pause_req,
    input wire dbg_step_req,
    input wire dbg_continue_req,
    input wire dbg_snapshot_req,

    // Debug interface
    output wire [31:0] dbg_pc,
    output wire dbg_halted,
    output wire dbg_mode,

    // Debug register read interface
    input wire [4:0] dbg_reg_addr,
    output wire [31:0] dbg_reg_data,

    // Snapshot outputs
    output wire dbg_snap_valid,
    output wire [1023:0] dbg_snap_rf,
    output wire [159:0] dbg_snap_stage_pc,
    output wire [159:0] dbg_snap_stage_instr,
    output wire [7:0] dbg_snap_hazard,

    // Performance counters (32-bit; see core RTL for rationale)
    output wire [31:0] perf_cycle_cnt,
    output wire [31:0] perf_inst_cnt,
    output wire [31:0] perf_stall_cnt,
    output wire [31:0] perf_load_use_stall_cnt,
    output wire [31:0] perf_branch_flush_cnt,
    output wire [31:0] perf_mispredict_cnt,
    output wire [31:0] perf_forward_exmem_cnt,
    output wire [31:0] perf_forward_memwb_cnt
);

`ifdef WAVES
    initial begin
        $dumpfile("sim_build/dump.vcd");
        $dumpvars(0, cpu_riscv_top);
    end
`endif

    reg mode_latched;
    reg mode_locked;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mode_latched <= mode;
            mode_locked <= 1'b0;
        end else if (!mode_locked) begin
            mode_latched <= mode;
            mode_locked <= 1'b1;
        end
    end

    // ============================================================
    // Forward-declared wires used in MMIO always blocks / core instantiations
    // ============================================================
    wire [31:0] active_dmem_addr;
    wire [31:0] active_dmem_wdata;
    wire        active_dmem_valid;
    wire        active_dmem_we;
    wire        mem_or_io;
    wire [31:0] core_dmem_rdata;
    wire        core_dmem_ready;

    // ============================================================
    // MMIO - Memory-Mapped I/O
    // ============================================================
    // Internal MMIO registers
    reg [7:0]  keycode_reg;
    reg        key_valid_reg;
    reg        key_data_ready;
    reg [5:0]  led_state;

    // PS/2 receiver instance
    ps2_rx u_ps2_rx (
        .clk       (clk),
        .rst_n     (rst_n),
        .ps2_clk   (ps2_clk),
        .ps2_data  (ps2_data),
        .keycode   (ps2_keycode),
        .key_valid (ps2_key_valid)
    );

    // PS/2 receive logic: latch keycode on valid, set data_ready
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            keycode_reg    <= 8'd0;
            key_valid_reg  <= 1'b0;
            key_data_ready <= 1'b0;
        end else begin
            if (ps2_key_valid) begin
                keycode_reg   <= ps2_keycode;
                key_valid_reg <= 1'b1;
                key_data_ready <= 1'b1;
            end

            // Clear data_ready when CPU reads KEYBOARD_DATA (0xFFFF_0000)
            if (mem_or_io && active_dmem_valid && !active_dmem_we &&
                active_dmem_addr[3:0] == 4'h0) begin
                key_data_ready <= 1'b0;
            end
        end
    end

    // LED control: write to LED_CTRL (0xFFFF_0008)
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            led_state <= 6'd0;
        end else begin
            if (mem_or_io && active_dmem_valid && active_dmem_we &&
                active_dmem_addr[3:0] == 4'h8) begin
                led_state <= active_dmem_wdata[5:0];
            end
        end
    end

    assign led = led_state;

    // MMIO read data mux (combinational)
    wire [31:0] mmio_rdata;
    assign mmio_rdata =
        (active_dmem_addr[3:0] == 4'h0) ? {23'd0, key_valid_reg, keycode_reg} :
        (active_dmem_addr[3:0] == 4'h4) ? {31'd0, key_data_ready} :
        (active_dmem_addr[3:0] == 4'h8) ? {26'd0, led_state} :
                                           32'd0;

    // ============================================================
    // Shared debug control
    // ============================================================
    wire debug_halt;
    wire debug_step;
    wire debug_mode;
    wire core_debug_step;

    assign dbg_mode = debug_mode;
    assign core_debug_step = debug_step;

    debug_ctrl u_debug_ctrl (
        .clk              (clk),
        .rst_n            (rst_n),
        .dbg_pause_req    (dbg_pause_req),
        .dbg_step_req     (dbg_step_req),
        .dbg_continue_req (dbg_continue_req),
        .core_busy        (1'b0),
        .debug_halt       (debug_halt),
        .debug_step       (debug_step),
        .debug_mode       (debug_mode)
    );

    // ============================================================
    // Single-cycle core wires
    // ============================================================
    wire [31:0] sc_imem_addr;
    wire        sc_imem_valid;
    wire [31:0] sc_dmem_addr;
    wire [31:0] sc_dmem_wdata;
    wire        sc_dmem_we;
    wire        sc_dmem_valid;
    wire [31:0] sc_dbg_pc;
    wire        sc_dbg_halted;
    wire [31:0] sc_dbg_reg_data;
    wire [1023:0] sc_rf_snapshot_bus;
    wire [159:0]  sc_stage_pc_bus;
    wire [159:0]  sc_stage_instr_bus;
    wire [7:0]    sc_hazard_flags;
    wire [31:0]   sc_perf_cycle_cnt;
    wire [31:0]   sc_perf_inst_cnt;

    single_cycle_core u_single_cycle_core (
        .clk            (clk),
        .rst_n          (rst_n),
        .imem_addr      (sc_imem_addr),
        .imem_rdata     (imem_rdata),
        .imem_valid     (sc_imem_valid),
        .dmem_addr      (sc_dmem_addr),
        .dmem_wdata     (sc_dmem_wdata),
        .dmem_rdata     (core_dmem_rdata),
        .dmem_we        (sc_dmem_we),
        .dmem_valid     (sc_dmem_valid),
        .dmem_ready     (core_dmem_ready),
        .debug_halt     (debug_halt),
        .debug_step     (core_debug_step),
        .dbg_pc         (sc_dbg_pc),
        .dbg_halted     (sc_dbg_halted),
        .dbg_reg_addr   (dbg_reg_addr),
        .dbg_reg_data   (sc_dbg_reg_data),
        .rf_snapshot_bus(sc_rf_snapshot_bus),
        .stage_pc_bus   (sc_stage_pc_bus),
        .stage_instr_bus(sc_stage_instr_bus),
        .hazard_flags   (sc_hazard_flags),
        .perf_cycle_cnt (sc_perf_cycle_cnt),
        .perf_inst_cnt  (sc_perf_inst_cnt)
    );

    // ============================================================
    // Pipeline core wires
    // ============================================================
    wire [31:0] pipe_imem_addr;
    wire        pipe_imem_valid;
    wire [31:0] pipe_dmem_addr;
    wire [31:0] pipe_dmem_wdata;
    wire        pipe_dmem_we;
    wire        pipe_dmem_valid;
    wire [31:0] pipe_dbg_pc;
    wire        pipe_dbg_halted;
    wire [31:0] pipe_dbg_reg_data;
    wire [1023:0] pipe_rf_snapshot_bus;
    wire [159:0]  pipe_stage_pc_bus;
    wire [159:0]  pipe_stage_instr_bus;
    wire [7:0]    pipe_hazard_flags;
    wire [31:0]   pipe_perf_cycle_cnt;
    wire [31:0]   pipe_perf_inst_cnt;
    wire [31:0]   pipe_perf_stall_cnt;
    wire [31:0]   pipe_perf_load_use_stall_cnt;
    wire [31:0]   pipe_perf_branch_flush_cnt;
    wire [31:0]   pipe_perf_mispredict_cnt;
    wire [31:0]   pipe_perf_forward_exmem_cnt;
    wire [31:0]   pipe_perf_forward_memwb_cnt;

    pipeline_core u_pipeline_core (
        .clk            (clk),
        .rst_n          (rst_n),
        .imem_addr      (pipe_imem_addr),
        .imem_rdata     (imem_rdata),
        .imem_valid     (pipe_imem_valid),
        .dmem_addr      (pipe_dmem_addr),
        .dmem_wdata     (pipe_dmem_wdata),
        .dmem_rdata     (core_dmem_rdata),
        .dmem_we        (pipe_dmem_we),
        .dmem_valid     (pipe_dmem_valid),
        .dmem_ready     (core_dmem_ready),
        .debug_halt     (debug_halt),
        .debug_step     (core_debug_step),
        .dbg_pc         (pipe_dbg_pc),
        .dbg_halted     (pipe_dbg_halted),
        .dbg_reg_addr   (dbg_reg_addr),
        .dbg_reg_data   (pipe_dbg_reg_data),
        .rf_snapshot_bus(pipe_rf_snapshot_bus),
        .stage_pc_bus   (pipe_stage_pc_bus),
        .stage_instr_bus(pipe_stage_instr_bus),
        .hazard_flags   (pipe_hazard_flags),
        .perf_cycle_cnt (pipe_perf_cycle_cnt),
        .perf_inst_cnt  (pipe_perf_inst_cnt),
        .perf_stall_cnt (pipe_perf_stall_cnt),
        .perf_load_use_stall_cnt(pipe_perf_load_use_stall_cnt),
        .perf_branch_flush_cnt(pipe_perf_branch_flush_cnt),
        .perf_mispredict_cnt(pipe_perf_mispredict_cnt),
        .perf_forward_exmem_cnt(pipe_perf_forward_exmem_cnt),
        .perf_forward_memwb_cnt(pipe_perf_forward_memwb_cnt)
    );

    // ============================================================
    // Active-core mux + MMIO routing
    // ============================================================
    // Active-core dmem signals (driven by mode-selected core)
    assign active_dmem_addr  = mode_latched ? pipe_dmem_addr  : sc_dmem_addr;
    assign active_dmem_wdata = mode_latched ? pipe_dmem_wdata : sc_dmem_wdata;
    assign active_dmem_valid = mode_latched ? pipe_dmem_valid : sc_dmem_valid;
    assign active_dmem_we    = mode_latched ? pipe_dmem_we    : sc_dmem_we;

    // MMIO address decode
    assign mem_or_io = (active_dmem_addr[31:16] == 16'hFFFF);

    // Core-facing dmem responses: MMIO is single-cycle, otherwise passthrough
    assign core_dmem_rdata = mem_or_io ? mmio_rdata : dmem_rdata;
    assign core_dmem_ready = mem_or_io ? 1'b1       : dmem_ready;

    // External dmem interface: suppress valid/we for MMIO addresses
    assign imem_addr = mode_latched ? pipe_imem_addr : sc_imem_addr;
    assign imem_valid = mode_latched ? pipe_imem_valid : sc_imem_valid;
    assign dmem_addr  = active_dmem_addr;
    assign dmem_wdata = active_dmem_wdata;
    assign dmem_we    = active_dmem_we    & ~mem_or_io;
    assign dmem_valid = active_dmem_valid & ~mem_or_io;
    assign dbg_pc = mode_latched ? pipe_dbg_pc : sc_dbg_pc;
    assign dbg_halted = mode_latched ? pipe_dbg_halted : sc_dbg_halted;
    assign dbg_reg_data = mode_latched ? pipe_dbg_reg_data : sc_dbg_reg_data;
    assign perf_cycle_cnt = mode_latched ? pipe_perf_cycle_cnt : sc_perf_cycle_cnt;
    assign perf_inst_cnt = mode_latched ? pipe_perf_inst_cnt : sc_perf_inst_cnt;
    assign perf_stall_cnt = mode_latched ? pipe_perf_stall_cnt : 32'd0;
    assign perf_load_use_stall_cnt = mode_latched ? pipe_perf_load_use_stall_cnt : 32'd0;
    assign perf_branch_flush_cnt = mode_latched ? pipe_perf_branch_flush_cnt : 32'd0;
    assign perf_mispredict_cnt = mode_latched ? pipe_perf_mispredict_cnt : 32'd0;
    assign perf_forward_exmem_cnt = mode_latched ? pipe_perf_forward_exmem_cnt : 32'd0;
    assign perf_forward_memwb_cnt = mode_latched ? pipe_perf_forward_memwb_cnt : 32'd0;

    wire [1023:0] active_rf_snapshot_bus;
    wire [159:0]  active_stage_pc_bus;
    wire [159:0]  active_stage_instr_bus;
    wire [7:0]    active_hazard_flags;

    assign active_rf_snapshot_bus = mode_latched ? pipe_rf_snapshot_bus : sc_rf_snapshot_bus;
    assign active_stage_pc_bus = mode_latched ? pipe_stage_pc_bus : sc_stage_pc_bus;
    assign active_stage_instr_bus = mode_latched ? pipe_stage_instr_bus : sc_stage_instr_bus;
    assign active_hazard_flags = mode_latched ? pipe_hazard_flags : sc_hazard_flags;

    // ============================================================
    // Snapshot capture
    // ============================================================
    debug_snapshot u_debug_snapshot (
        .clk             (clk),
        .rst_n           (rst_n),
        .snapshot_en     (dbg_snapshot_req),
        .rf_snapshot_bus (active_rf_snapshot_bus),
        .stage_pc_bus    (active_stage_pc_bus),
        .stage_instr_bus (active_stage_instr_bus),
        .hazard_flags    (active_hazard_flags),
        .snap_valid      (dbg_snap_valid),
        .snap_rf         (dbg_snap_rf),
        .snap_stage_pc   (dbg_snap_stage_pc),
        .snap_stage_instr(dbg_snap_stage_instr),
        .snap_hazard     (dbg_snap_hazard)
    );

endmodule
