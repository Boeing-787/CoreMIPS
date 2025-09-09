`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:14:52
// Design Name: 
// Module Name: ID_EX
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

module ID_EX(
    input wire clk,
    input wire rst,

    input wire [`AluOpBus]   id_aluop,
    input wire [`RegBus]     id_reg1,
    input wire [`RegBus]     id_reg2,
    input wire [`RegAddrBus] id_wreg,
    input wire               id_wen,

    input wire [`InstAddrBus] id_link_addr,
    input wire [`InstBus]     id_inst,

    input wire stall,          // load 或 baseram 冲突 -> 插入空指令
    input wire mem_stall,   // MEM双周期访问 -> 保持
    input wire ex_stall,    // MUL双周期访问 -> 保持

    output reg [`AluOpBus]   ex_aluop,
    output reg [`RegBus]     ex_reg1,
    output reg [`RegBus]     ex_reg2,
    output reg [`RegAddrBus] ex_wreg,
    output reg               ex_wen,

    output reg [`InstAddrBus] ex_link_addr,
    output reg [`InstBus]     ex_inst,

    output reg mul_stall
);

// 是否为乘法操作
wire is_mul = (id_aluop == `EXE_MUL_OP);


// ID/EX 寄存器赋值逻辑
always @(posedge clk) begin
    if (rst) begin
        ex_aluop     <= `EXE_NOP_OP;
        ex_reg1      <= `ZeroWord;
        ex_reg2      <= `ZeroWord;
        ex_wen       <= `WriteDisable;
        ex_wreg      <= `NOPRegAddr;
        ex_link_addr <= `ZeroWord;
        ex_inst      <= `ZeroWord;
        mul_stall <= `NoStop;
    end else if (mem_stall || ex_stall) begin
        // MEM 或 EX 阶段请求暂停：保持当前状态
        mul_stall <= `NoStop;
    end else if (!stall) begin
        // 正常传递指令
        ex_aluop     <= id_aluop;
        ex_reg1      <= id_reg1;
        ex_reg2      <= id_reg2;
        ex_wen       <= id_wen;
        ex_wreg      <= id_wreg;
        ex_link_addr <= id_link_addr;
        ex_inst      <= id_inst;
        mul_stall <= is_mul;
    end else begin
        // load冲突等：插入空指令
        ex_aluop     <= `EXE_NOP_OP;
        ex_reg1      <= `ZeroWord;
        ex_reg2      <= `ZeroWord;
        ex_wen       <= `WriteDisable;
        ex_wreg      <= `NOPRegAddr;
        ex_link_addr <= `ZeroWord;
        ex_inst      <= `ZeroWord;
        mul_stall <= `NoStop;
    end
end



endmodule
