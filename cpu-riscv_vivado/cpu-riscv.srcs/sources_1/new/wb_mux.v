`timescale 1ns / 1ps
// ============================================================================
// Writeback Mux - 选择写回数据源
// ============================================================================
//
// 【模块作用】
//   regfile 只有一个写入口，但产生数据的单元有 5 个（ALU / LSU / 跳转链接 /
//   加速器 / CSR）。这个 mux 根据 wb_sel 选其中一个送给 regfile.D。
//
// 【wb_sel 编码】
//   3'b000 = alu_res     ALU 结果（最常见，加减/位运算/移位等）
//   3'b001 = lsu_res     load 出来的数据（lw/lh/lb）
//   3'b010 = link_res    PC + 4（jal/jalr 的链接地址）
//   3'b011 = acc_res     加速器结果（fib/popcount/fp16）
//   3'b100 = csr_res     CSR 旧值（CSRRW/CSRRS/CSRRC 写回 rd）
//   其他    = 0（NOP）
//
// 【wb_sel 不在 controller 里设！】
//   wb_sel 是在 single_cycle_core.v 里手工拼出来的（line 219 那段三元链）
//   如果新指令的结果来源不是 ALU，要去改 single_cycle_core.v 那一行
//
// 【加新指令大多数不用改这里】
//   只要新指令的结果走 ALU（wb_sel=000，默认值），这里不动
// ============================================================================

module wb_mux (
    input  wire [2:0] wb_sel,    // 选择哪个数据源（来自 single_cycle_core.v 拼接）
    input  wire [31:0] alu_res,  // ALU 算的结果
    input  wire [31:0] lsu_res,  // load 出来的数据
    input  wire [31:0] link_res, // jal/jalr 的 PC+4
    input  wire [31:0] acc_res,  // 加速器结果
    input  wire [31:0] csr_res,  // CSR 读出的旧值
    output reg  [31:0] wb_data,  // 选好的写回数据（送 regfile.D）
    output reg         wb_valid  // 写回有效
);

    always @(*) begin
        case (wb_sel)
            3'b000: begin
                wb_data  = alu_res;
                wb_valid = 1'b1;
            end
            3'b001: begin
                wb_data  = lsu_res;
                wb_valid = 1'b1;
            end
            3'b010: begin
                wb_data  = link_res;
                wb_valid = 1'b1;
            end
            3'b011: begin
                wb_data  = acc_res;
                wb_valid = 1'b1;
            end
            3'b100: begin
                wb_data  = csr_res;
                wb_valid = 1'b1;
            end
            default: begin
                wb_data  = 32'h0000_0000;
                wb_valid = 1'b0;
            end
        endcase
    end

endmodule
