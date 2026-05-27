`timescale 1ns / 1ps
// Minimal CSR file for M-mode trap entry/exit (machine-mode subset).
//
// Supported CSRs:
//   0x300 mstatus  : only the MIE/MPIE bits are modeled; rest reads as 0.
//   0x305 mtvec    : trap-handler base (direct mode only; lower 2 bits ignored)
//   0x340 mscratch : scratch register (full 32 bits R/W)
//   0x341 mepc     : exception PC (writable; on MRET, PC <= mepc)
//   0x342 mcause   : exception cause code
//   0x343 mtval    : exception value
//
// Supported software CSR ops (encoded on csr_op):
//   2'b00 : no-op (read only path active)
//   2'b01 : CSRRW   (write csr_wdata)
//   2'b10 : CSRRS   (set bits: csr <= csr | csr_wdata)
//   2'b11 : CSRRC   (clear bits: csr <= csr & ~csr_wdata)
//
// Hardware trap path (priority over software ops):
//   trap_valid : on a 1-cycle pulse, store
//                  mepc   <= trap_epc
//                  mcause <= trap_cause
//                  mtval  <= trap_tval
//                  mstatus.MPIE <= mstatus.MIE
//                  mstatus.MIE  <= 0
//   mret_valid : on a 1-cycle pulse,
//                  mstatus.MIE  <= mstatus.MPIE
//                  mstatus.MPIE <= 1
//                (mepc itself is NOT changed by MRET; the core uses mepc_q as
//                 the redirect target.)
//
// commit_en gates ALL software writes (so spurious decode in a stall does not
// modify state). The hardware trap path bypasses commit_en (trap_valid is
// expected to already be qualified by the core's retire logic).

module csr_file (
    input  wire        clk,
    input  wire        rst_n,

    // Software CSR access port
    input  wire [11:0] csr_addr,
    input  wire [1:0]  csr_op,
    input  wire [31:0] csr_wdata,
    input  wire        commit_en,
    output reg  [31:0] csr_rdata,

    // Hardware trap entry / mret
    input  wire        trap_valid,
    input  wire [31:0] trap_epc,
    input  wire [31:0] trap_cause,
    input  wire [31:0] trap_tval,
    input  wire        mret_valid,

    // Exposed registers
    output wire [31:0] mtvec_q,
    output wire [31:0] mepc_q
);

    localparam CSR_MSTATUS  = 12'h300;
    localparam CSR_MTVEC    = 12'h305;
    localparam CSR_MSCRATCH = 12'h340;
    localparam CSR_MEPC     = 12'h341;
    localparam CSR_MCAUSE   = 12'h342;
    localparam CSR_MTVAL    = 12'h343;

    reg [31:0] mstatus_r;   // bit 3 = MIE, bit 7 = MPIE; others 0
    reg [31:0] mtvec_r;
    reg [31:0] mscratch_r;
    reg [31:0] mepc_r;
    reg [31:0] mcause_r;
    reg [31:0] mtval_r;

    assign mtvec_q = mtvec_r;
    assign mepc_q  = mepc_r;

    // ----------------------- combinational read -----------------------
    always @(*) begin
        case (csr_addr)
            CSR_MSTATUS  : csr_rdata = mstatus_r;
            CSR_MTVEC    : csr_rdata = mtvec_r;
            CSR_MSCRATCH : csr_rdata = mscratch_r;
            CSR_MEPC     : csr_rdata = mepc_r;
            CSR_MCAUSE   : csr_rdata = mcause_r;
            CSR_MTVAL    : csr_rdata = mtval_r;
            default      : csr_rdata = 32'h0000_0000;
        endcase
    end

    // ----------------------- next-value compute -----------------------
    // Operand the software op would commit (if any).
    reg [31:0] sw_next_value;
    always @(*) begin
        case (csr_op)
            2'b01  : sw_next_value = csr_wdata;                 // CSRRW
            2'b10  : sw_next_value = csr_rdata | csr_wdata;      // CSRRS
            2'b11  : sw_next_value = csr_rdata & ~csr_wdata;     // CSRRC
            default: sw_next_value = csr_rdata;
        endcase
    end

    wire sw_write = commit_en && (csr_op != 2'b00);

    // ----------------------- sequential update -----------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mstatus_r  <= 32'h0000_0000;
            mtvec_r    <= 32'h0000_0000;
            mscratch_r <= 32'h0000_0000;
            mepc_r     <= 32'h0000_0000;
            mcause_r   <= 32'h0000_0000;
            mtval_r    <= 32'h0000_0000;
        end else begin
            // Hardware trap path (highest priority).
            if (trap_valid) begin
                mepc_r   <= trap_epc;
                mcause_r <= trap_cause;
                mtval_r  <= trap_tval;
                // MIE -> MPIE, MIE <= 0
                mstatus_r <= {mstatus_r[31:8], mstatus_r[3], mstatus_r[6:4], 1'b0, mstatus_r[2:0]};
            end else if (mret_valid) begin
                // MPIE -> MIE, MPIE <= 1
                mstatus_r <= {mstatus_r[31:8], 1'b1, mstatus_r[6:4], mstatus_r[7], mstatus_r[2:0]};
            end else if (sw_write) begin
                case (csr_addr)
                    CSR_MSTATUS  : mstatus_r  <= sw_next_value;
                    CSR_MTVEC    : mtvec_r    <= {sw_next_value[31:2], 2'b00};
                    CSR_MSCRATCH : mscratch_r <= sw_next_value;
                    CSR_MEPC     : mepc_r     <= {sw_next_value[31:2], 2'b00};
                    CSR_MCAUSE   : mcause_r   <= sw_next_value;
                    CSR_MTVAL    : mtval_r    <= sw_next_value;
                    default      : ; // unsupported addr -> ignore
                endcase
            end
        end
    end

endmodule
