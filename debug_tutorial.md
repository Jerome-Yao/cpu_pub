# Verification & Debug Tutorial

> Source: `Debug Tutorial(1).pdf`  
> Topic: CPU automated verification/debug flow and required CPU-side integration.

---

## 1. Introduction

This document introduces the CPU's automated debug flow and the code modification methods required to support automated verification.

- Video Introduction: <https://meeting.tencent.com/crm/23YBZYMq68>
- International students can click `cc` to select English subtitles.
- Author: `baiyh@sustech.edu.cn`

> This document and video are for internal use only at Southern University of Science and Technology. Please do not repost it on other public platforms without permission from the instructor.

---

## 2. System Architecture

The system consists of three major parts:

```text
Host
  |
  | UART RX/TX
  v
UART Debug Module on FPGA
  |
  | PC / Register value / Instruction memory / Data memory
  v
CPU
```

Inside the FPGA:

- CPU connects to physical switches/buttons and LEDs/7-segment display.
- UART Debug connects the CPU to the host through TX/RX.
- UART Debug can observe or modify:
  - PC
  - Register values
  - Instruction memory content
  - Data memory content

---

# 3. Debug Code Integration Method

## 3.1 CPU Internal Modifications

The CPU must expose debug interfaces so that the UART Debug module can pause the CPU, read registers, and read/write instruction/data memory.

---

## 3.1.1 IFetch Module

The `IFetch` module includes the instruction memory instantiation.

### Add Interface

```verilog
// Debug: Instruction memory read/write
input         cpu_halt,      // 1 = Pause CPU clock
input         inst_dbg_en,   // 1 = Use debug address: read or write
input         inst_wr_en,    // 1 = Write enable, only valid when inst_dbg_en = 1
input  [31:0] inst_dbg_addr, // byte address
input  [31:0] inst_wr_data,  // data to write
output [31:0] inst_rd_data   // data read
```

### Memory + Debug Logic

Debug signals are synchronized to `clk` at 25 MHz.

Reason:

```text
DebugController runs at 100 MHz.
Directly accessing 25 MHz BRAM may cause setup violations.
```

```verilog
reg        inst_dbg_en_sync;
reg        inst_wr_en_sync;
reg [31:0] inst_dbg_addr_sync;
reg [31:0] inst_wr_data_sync;

always @(posedge clk or negedge rst) begin
    if (~rst) begin
        inst_dbg_en_sync   <= 1'b0;
        inst_wr_en_sync    <= 1'b0;
        inst_dbg_addr_sync <= 32'b0;
        inst_wr_data_sync  <= 32'b0;
    end else begin
        inst_dbg_en_sync   <= inst_dbg_en;
        inst_wr_en_sync    <= inst_wr_en;
        inst_dbg_addr_sync <= inst_dbg_addr;
        inst_wr_data_sync  <= inst_wr_data;
    end
end
```

### Address MUX for Debug / Normal Fetch

```verilog
// debug: use debug address, read or write, or normal PC address
wire [13:0] rom_addr = inst_dbg_en_sync ? inst_dbg_addr_sync[15:2] : pcReg[15:2];
wire        rom_wea  = inst_dbg_en_sync & inst_wr_en_sync;
wire [31:0] inst_dout;

assign inst_rd_data = inst_dout; // debug: read data from uram output
assign inst         = inst_dout; // normal instruction also from uram output

imem urom(
    .clka (clk),
    .wea  (rom_wea),
    .addra(rom_addr),
    .dina (inst_wr_data_sync),
    .douta(inst_dout)
);
```

### Pause PC Update When `cpu_halt`

```verilog
else if (cpu_halt)
    pcReg <= pcReg; // Debug: hold PC when CPU is halted
```

Note:

```text
The memory data read by UART debugging and normal CPU operation are both instructions.
They share the original CPU instruction memory port.
```

---

## 3.1.2 DataMemory Module

The `DataMemory` module includes the data memory instantiation.

### New Interface

```verilog
// Debug: Data memory access through UART
input  wire        dmem_dbg_en,   // 1 = debug for data memory
input  wire        dmem_wr_en,    // 1 = debug write enable
input  wire [31:0] dmem_dbg_addr, // debug byte address
input  wire [31:0] dmem_wr_data,  // debug write data
output wire [31:0] dmem_rd_data   // debug read data
```

### Memory + Debug Logic

Debug signals are synchronized to the CPU clock domain.

```verilog
// Debug signals synchronized to clk domain
// DebugController runs at 100MHz, direct access to 25MHz BRAM may cause setup violation
reg        dmem_dbg_en_sync;
reg        dmem_wr_en_sync;
reg [31:0] dmem_dbg_addr_sync;
reg [31:0] dmem_wr_data_sync;

always @(negedge clk or negedge rstN) begin
    if (~rstN) begin
        dmem_dbg_en_sync   <= 1'b0;
        dmem_wr_en_sync    <= 1'b0;
        dmem_dbg_addr_sync <= 32'b0;
        dmem_wr_data_sync  <= 32'b0;
    end else begin
        dmem_dbg_en_sync   <= dmem_dbg_en;
        dmem_wr_en_sync    <= dmem_wr_en;
        dmem_dbg_addr_sync <= dmem_dbg_addr;
        dmem_wr_data_sync  <= dmem_wr_data;
    end
end
```

### Debug / Normal CPU Address MUX

```verilog
// debug: debug address MUX, UART debug or normal CPU
wire [31:0] uram_addr_mux = dmem_dbg_en_sync ? dmem_dbg_addr_sync : addr;
wire        uram_wea      = dmem_dbg_en_sync ? dmem_wr_en_sync : (MemWrite && !isIOAccess);
wire [31:0] uram_din      = dmem_dbg_en_sync ? dmem_wr_data_sync : writeData;
wire [31:0] memReadData;

assign dmem_rd_data = memReadData; // debug read data directly from uram output

dmem uram(
    .clka (~clk),
    .wea  (uram_wea),
    .addra(uram_addr_mux[15:2]),
    .dina (uram_din),
    .douta(memReadData)
);
```

---

## 3.1.3 Decoder / Register File

### Add Interface

```verilog
// Debug: register read
input  [4:0]  dbg_reg_addr,
output [31:0] dbg_reg_data
```

### Register Read Debug Logic

```verilog
// Debug: register read
assign dbg_reg_data = (dbg_reg_addr == 5'd0) ? 32'b0 : regFile[dbg_reg_addr];
```

---

## 3.1.4 CPU Top Module

The CPU top module must expose debug control ports, register debug ports, instruction memory debug ports, data memory debug ports, and PC output.

### New Interface

```verilog
// Debug Ports
input cpu_step,      // 1 = single-step, valid when cpu_halt = 1
input cpu_halt,      // 1 = pause CPU clock
input cpu_dbg_reset, // 1 = debug soft reset pulse

// Debug: register read
input  [4:0]  dbg_reg_addr,
output [31:0] dbg_reg_data,

// Debug: instruction memory read/write
input         inst_dbg_en,
input         inst_wr_en,
input  [31:0] inst_dbg_addr,
input  [31:0] inst_wr_data,
output [31:0] inst_rd_data,

// Debug: data memory read/write
input         dmem_dbg_en,
input         dmem_wr_en,
input  [31:0] dmem_dbg_addr,
input  [31:0] dmem_wr_data,
output [31:0] dmem_rd_data,

// Debug: PC
output [31:0] dbg_pc
```

### Debug Code

```verilog
// debug: PC output for UART Debug
assign dbg_pc = pcCurrent;

// debug: reset merge: physical reset OR debug soft reset
wire rst_combined = rst & ~cpu_dbg_reset;
```

### Submodule Wiring

Wire the debug signals according to your actual CPU structure.

---

## 3.2 Clock Divider

Use a counter for frequency division.

Then instantiate `BUFG` to convert the original frequency-divided signal into a high-quality global clock.

Use `clk_out_global` as the CPU clock.

```verilog
// Instantiate global clock buffer BUFG
// Feed logic clock to BUFG input
BUFG BUFG_inst (
    .O(clk_out_global), // low-skew output from global clock tree
    .I(clk_out)         // logic-generated high-skew clock
);
```

---

# 4. IMem & DMem

## 4.1 Force Synthesis to BRAM

Before memory definition, add:

```verilog
(* ram_style = "block" *)
```

Purpose:

```text
Ensure memory is synthesized as Block RAM.
Avoid exhausting LUT resources.
```

Example:

```verilog
(* ram_style = "block" *) reg [31:0] mem [0:4095];
```

---

## 4.2 Data Initialization

Memory data can be initialized in an `initial` block.

The `INIT_FILE` parameter requires a relative path.

The hex-format instruction file can be placed in the same directory as the code.

```verilog
parameter INIT_FILE = "inst.txt";

initial begin
    if (INIT_FILE != "")
        $readmemh(INIT_FILE, mem);
end
```

---

## 4.3 Synchronous Read

Synchronous read must be used.

Meaning:

```text
After Address is updated, data should be output on the next Clock edge.
```

Reason:

```text
Otherwise, the memory cannot be synthesized into Block RAM.
```

---

## 4.4 Read/Write Memory

Both IMem and DMem can be designed as read/write.

Reason:

```text
Using UART debug to directly overwrite instruction memory saves time.
You do not need to repeatedly generate bitstream files after assembly code modifications.
```

---

# 5. UART Debug Module

Full Verilog code will be released later.

Expected files:

```text
DebugController.v
UartRx.v
UartTx.v
```

---

# 6. TopDebug Module

`TopDebug.v` is the top-level file.

It should instantiate:

```text
DebugController
UartRx
UartTx
CPUTop
```

Then connect all corresponding wires.

---

## 6.1 External Interface

```verilog
`timescale 1ns / 1ps

module TopDebug (
    input  clk,      // 100MHz system clock, EGO1: P17
    input  rst,      // active-low reset button, EGO1: P15

    // UART
    input  uart_rxd, // PC to FPGA, EGO1: N5
    output uart_txd  // FPGA to PC, EGO1: T4

    // Other physical IO such as switches/LEDs, same as CPU Top
);
```

---

## 6.2 Partial Instantiation Code

### UART RX / TX

```verilog
// ================================
// UART RX / TX
// ================================
wire [7:0] rx_data;
wire       rx_valid;
wire [7:0] tx_data;
wire       tx_start;
wire       tx_busy;

UartRx #(.CLK_FREQ(100_000_000), .BAUD(115200)) uUartRx (
    .clk     (clk),
    .rst_n   (rst),
    .rx_pin  (uart_rxd),
    .rx_data (rx_data),
    .rx_valid(rx_valid)
);

UartTx #(.CLK_FREQ(100_000_000), .BAUD(115200)) uUartTx (
    .clk     (clk),
    .rst_n   (rst),
    .tx_data (tx_data),
    .tx_start(tx_start),
    .tx_busy (tx_busy),
    .tx_pin  (uart_txd)
);
```

---

### Debug Controller

```verilog
// ================================
// Debug Controller
// ================================
wire        cpu_halt;
wire        cpu_step;
wire        cpu_reset;
wire [4:0]  dbg_reg_addr;
wire [31:0] dbg_reg_data;
wire [31:0] dbg_pc;

wire        inst_dbg_en;
wire        inst_wr_en;
wire [31:0] inst_dbg_addr;
wire [31:0] inst_wr_data;
wire [31:0] dbg_inst_data;

wire        dmem_dbg_en;
wire        dmem_wr_en;
wire [31:0] dmem_dbg_addr;
wire [31:0] dmem_wr_data;
wire [31:0] dmem_rd_data;

DebugController uDebugCtrl (
    .clk       (clk),
    .rst_n     (rst),

    // UART
    .rx_data   (rx_data),
    .rx_valid  (rx_valid),
    .tx_data   (tx_data),
    .tx_start  (tx_start),
    .tx_busy   (tx_busy),

    // CPU control
    .cpu_halt  (cpu_halt),
    .cpu_step  (cpu_step),
    .cpu_reset (cpu_reset),

    // Register read
    .dbg_reg_addr(dbg_reg_addr),
    .dbg_reg_data(dbg_reg_data),

    // Instruction memory debug
    .inst_dbg_en  (inst_dbg_en),
    .inst_wr_en   (inst_wr_en),
    .inst_dbg_addr(inst_dbg_addr),
    .inst_wr_data (inst_wr_data),
    .inst_rd_data (dbg_inst_data),

    // Data memory debug
    .dmem_dbg_en  (dmem_dbg_en),
    .dmem_wr_en   (dmem_wr_en),
    .dmem_dbg_addr(dmem_dbg_addr),
    .dmem_wr_data (dmem_wr_data),
    .dmem_rd_data (dmem_rd_data),

    // PC
    .dbg_pc       (dbg_pc)
);
```

---

### CPU Instance

```verilog
// ================================
// CPU instance
// ================================
// Instantiate your CPU top module here.
// Connect cpu_halt, cpu_step, cpu_reset,
// register debug ports,
// instruction memory debug ports,
// data memory debug ports,
// and dbg_pc.
```

---

# 7. Implementation Checklist

## CPU Internal Interfaces

- [ ] Add `cpu_halt` to IFetch.
- [ ] Add instruction memory debug ports.
- [ ] Add data memory debug ports.
- [ ] Add register read debug port.
- [ ] Add debug soft reset.
- [ ] Expose PC through `dbg_pc`.

## Memory Requirements

- [ ] Use `(* ram_style = "block" *)` for IMem and DMem.
- [ ] Use synchronous read.
- [ ] Support read/write IMem.
- [ ] Support read/write DMem.
- [ ] Add `INIT_FILE` and `$readmemh` initialization.

## TopDebug Requirements

- [ ] Create `TopDebug.v`.
- [ ] Instantiate `UartRx`.
- [ ] Instantiate `UartTx`.
- [ ] Instantiate `DebugController`.
- [ ] Instantiate CPU top.
- [ ] Connect UART signals.
- [ ] Connect CPU debug control signals.
- [ ] Connect register debug signals.
- [ ] Connect IMem debug signals.
- [ ] Connect DMem debug signals.
- [ ] Connect PC debug signal.

---

# 8. Core Design Logic

The debug system adds an external control path beside the normal CPU execution path.

```text
Normal mode:
PC -> IMem -> CPU execute -> DMem/Register writeback

Debug mode:
Host -> UART -> DebugController -> IMem / DMem / Register / PC
```

The most important invariant is:

```text
When cpu_halt = 1, CPU execution pauses, but DebugController can still inspect or modify CPU-visible state.
```

This allows automated verification to:

1. Pause the CPU.
2. Write instructions into IMem.
3. Write data into DMem.
4. Step or resume the CPU.
5. Read PC, registers, IMem, and DMem.
6. Compare observed state with expected output.

