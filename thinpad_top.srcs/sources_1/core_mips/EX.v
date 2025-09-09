`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:15:14
// Design Name: 
// Module Name: EX
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

`include "defines.vh"

module EX(
    input wire clk,
    input wire rst,
    input wire[`AluOpBus] aluop,
    input wire[`RegBus] reg1,
    input wire[`RegBus] reg2,
    input wire[`RegAddrBus] wreg, 
    input wire wen, 
    input wire[`InstAddrBus] link_addr, // 链接地址（JAL）
    input wire[`InstBus] inst, // 当前执行的指令

    output wire[2:0] mem_op, 
    output wire[`RegBus] mem_addr, 
    output wire[`RegBus] mem_data, 
    output wire mem_wen_n, 
    output wire[3:0] mem_sel_n, // 字节选择
    output wire mem_ce, // 内存访问使能
    output wire inst_loaded,

    output wire[`RegAddrBus] wreg_o, // 最终写回的寄存器地址
    output wire wen_o, // 最终写回使能信号
    output reg[`RegBus] wdata_o // 最终写回寄存器的数据
);

// Load指令识别
assign inst_loaded = (aluop == `EXE_LB_OP) | (aluop == `EXE_LW_OP);

// 立即数扩展
wire[`RegBus] imm_s = {{16{inst[15]}}, inst[15:0]};

// ALU运算结果
wire[`RegBus] add = reg1 + reg2;
wire[`RegBus] sub = reg1 - reg2;
wire[`RegBus] and_result = reg1 & reg2;
wire[`RegBus] or_result  = reg1 | reg2;
wire[`RegBus] xor_result = reg1 ^ reg2;
wire[`RegBus] sll = reg2 << reg1[4:0];
wire[`RegBus] srl = reg2 >> reg1[4:0];
wire[`RegBus] sra = $signed(reg2) >>> reg1[4:0];
wire[`RegBus] slt = (reg1 < reg2) ? reg2 : reg1;

// 乘法计算
/*
A×B=(a2≪16+a1)×(b2≪16+b1)
=a1⋅b1+(a2⋅b1≪16)+(a1⋅b2≪16)+(a2⋅b2≪32)
*/

wire[15:0] a1 = reg1[15:0];
wire[15:0] a2 = reg1[31:16];
wire[15:0] b1 = reg2[15:0];
wire[15:0] b2 = reg2[31:16];
wire[31:0] tmp1 = a1 * b1;
wire[31:0] tmp2 = a2 * b1;
wire[31:0] tmp3 = a1 * b2;
wire[31:0] tmp4 = a2 * b2;
reg[31:0] t1, t2, t3, t4;
always @(posedge clk) begin
    t1 <= tmp1;
    t2 <= tmp2;
    t3 <= tmp3;
    t4 <= tmp4;
end
wire[47:0] t2_ = {t2, 16'h0};
wire[47:0] t3_ = {t3, 16'h0};
wire[63:0] t4_ = {t4, 32'h0};
wire[`DoubleRegBus] mul_result = t1 + t2_ + t3_ + t4_;

// 写寄存器输出
assign wreg_o = wreg;
assign wen_o  = wen;
always @(*) begin
    case (aluop)
        `EXE_AND_OP:    wdata_o = and_result;
        `EXE_OR_OP:     wdata_o = or_result;
        `EXE_XOR_OP:    wdata_o = xor_result;
        `EXE_SLL_OP:    wdata_o = sll;
        `EXE_SRL_OP:    wdata_o = srl;
        `EXE_SRA_OP:    wdata_o = sra;
        `EXE_SLT_OP:    wdata_o = slt;
        `EXE_ADD_OP:    wdata_o = add;
        `EXE_SUB_OP:    wdata_o = sub;
        `EXE_MUL_OP:    wdata_o = mul_result[31:0];
        `EXE_JAL_OP:    wdata_o = link_addr; // 返回地址
        default:        wdata_o = `ZeroWord;
    endcase
end

// 访存计算
wire[`RegBus] addr = reg1 + imm_s;
wire[`RegBus] sb_data = {{24{reg2[7]}}, reg2[7:0]};
wire LB = (aluop == `EXE_LB_OP);
wire LW = (aluop == `EXE_LW_OP);
wire SB = (aluop == `EXE_SB_OP);
wire SW = (aluop == `EXE_SW_OP);
reg[3:0] sel_n;
always @(*) begin
    case(addr[1:0])
        2'b00: sel_n = 4'b1110;
        2'b01: sel_n = 4'b1101;
        2'b10: sel_n = 4'b1011;
        2'b11: sel_n = 4'b0111;
    endcase
end

// 访存信号
assign mem_op     = SW ? `MEM_SW_OP :
                    LW ? `MEM_LW_OP :
                    LB ? `MEM_LB_OP :
                    SB ? `MEM_SB_OP : `MEM_NOP_OP;
assign mem_wen_n  = ~(SW | SB);
assign mem_ce   = SW | LW | SB | LB;
assign mem_addr = mem_ce ? addr : `ZeroWord;
assign mem_data = SW ? reg2 : (SB ? sb_data : `ZeroWord);
assign mem_sel_n  = (SW | LW) ? 4'b0000 :
                    (SB | LB) ? sel_n : 4'b1111;



endmodule


