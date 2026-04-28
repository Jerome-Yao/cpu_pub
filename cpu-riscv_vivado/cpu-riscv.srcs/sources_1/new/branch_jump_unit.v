`timescale 1ns / 1ps
// Branch and Jump Unit (BJU)
// Calculates branch/jump targets and link addresses for RISC-V CPU
//
// Function: Combinational redirect target generation for JAL, JALR, and branch-compare
// - JAL:   redirect_pc = pc_curr + imm_j
// - JALR:  redirect_pc = (rs1_val + imm_i) & ~1  (bit0 forced to 0 per RISCV spec)
// - Branch:redirect_pc = pc_curr + imm_b (only when is_branch && branch_taken)
// - Link:  link_pc = pc_curr + 4 (for both jal and jalr)

module branch_jump_unit (
    input  wire [31:0] pc_curr,
    input  wire [31:0] rs1_val,
    input  wire [31:0] imm_i,
    input  wire [31:0] imm_b,
    input  wire [31:0] imm_j,
    input  wire        is_branch,
    input  wire        is_jal,
    input  wire        is_jalr,
    input  wire        branch_taken,

    output reg  [31:0] redirect_pc,
    output reg         redirect_valid,
    output reg  [31:0] link_pc
);

    // JAL target: pc + J-type immediate
    wire [31:0] jal_target;
    assign jal_target = pc_curr + imm_j;

    // JALR target: (rs1 + I-type immediate) with bit0 masked to 0
    wire [31:0] jalr_target;
    assign jalr_target = {rs1_val + imm_i} & 32'hFFFF_FFFE;

    // Branch target: pc + B-type immediate
    wire [31:0] branch_target;
    assign branch_target = pc_curr + imm_b;

    // Link address is always pc + 4 for jal/jalr
    wire [31:0] link_addr;
    assign link_addr = pc_curr + 32'd4;

    // Combinational redirect logic
    always @(*) begin
        if (is_jal) begin
            redirect_valid = 1'b1;
            redirect_pc = jal_target;
        end else if (is_jalr) begin
            redirect_valid = 1'b1;
            redirect_pc = jalr_target;
        end else if (is_branch && branch_taken) begin
            redirect_valid = 1'b1;
            redirect_pc = branch_target;
        end else begin
            redirect_valid = 1'b0;
            redirect_pc = 32'h0;
        end
    end

    // Link PC is pc + 4 when jal or jalr is active
    always @(*) begin
        if (is_jal || is_jalr) begin
            link_pc = link_addr;
        end else begin
            link_pc = 32'h0;
        end
    end

endmodule
