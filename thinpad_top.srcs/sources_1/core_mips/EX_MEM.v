`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:15:51
// Design Name: 
// Module Name: EX_MEM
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

module EX_MEM(
    input wire clk,
    input wire rst,

    // 写寄存器相关输入
    input wire ex_wen,
    input wire [`RegAddrBus] ex_wreg,
    input wire [`RegBus] ex_wdata,

    // 访存相关输入
    input wire [2:0] ex_mem_op,
    input wire [`RegBus] ex_mem_addr,
    input wire [`RegBus] ex_mem_data,
    input wire ex_mem_wen_n,
    input wire [3:0] ex_mem_sel_n,
    input wire ex_mem_ce_o,

    input wire mul_stall,

    // 控制输出
    output reg mem_stall,

    // 写寄存器相关输出
    output reg mem_wen,
    output reg [`RegAddrBus] mem_wreg,
    output reg [`RegBus] mem_wdata,

    // 访存相关输出
    output reg [2:0] mem_mem_op,
    output reg [`RegBus] mem_mem_addr,
    output reg [`RegBus] mem_mem_data,
    output reg mem_mem_wen_n,
    output reg [3:0] mem_mem_sel_n,
    output reg mem_mem_ce_o
);

// 阶段寄存器赋值
always @(posedge clk) begin
    if (rst) begin
        mem_wen        <= `WriteDisable;
        mem_wreg       <= `NOPRegAddr;
        mem_wdata      <= `ZeroWord;
        mem_mem_op     <= `MEM_NOP_OP;
        mem_mem_addr   <= `ZeroWord;
        mem_mem_data   <= `ZeroWord;
        mem_mem_wen_n  <= `WriteDisable_n;
        mem_mem_sel_n  <= 4'b1111;
        mem_mem_ce_o   <= `ChipDisable;
    end else if (mem_stall) begin
        // 保持原值，无需显式赋值
    end else if (mul_stall) begin
        mem_wen        <= `WriteDisable;
        mem_wreg       <= `NOPRegAddr;
        mem_wdata      <= `ZeroWord;
        mem_mem_op     <= `MEM_NOP_OP;
        mem_mem_addr   <= `ZeroWord;
        mem_mem_data   <= `ZeroWord;
        mem_mem_wen_n  <= `WriteDisable_n;
        mem_mem_sel_n  <= 4'b1111;
        mem_mem_ce_o   <= `ChipDisable;
    end else begin
        mem_wen        <= ex_wen;
        mem_wreg       <= ex_wreg;
        mem_wdata      <= ex_wdata;
        mem_mem_op     <= ex_mem_op;
        mem_mem_addr   <= ex_mem_addr;
        mem_mem_data   <= ex_mem_data;
        mem_mem_wen_n  <= ex_mem_wen_n;
        mem_mem_sel_n  <= ex_mem_sel_n;
        mem_mem_ce_o   <= ex_mem_ce_o;
    end
end


// 访存阶段暂停控制
reg keep, keep_2;
always @(posedge clk) begin
    if (rst) begin
        mem_stall <= `NoStop;
        keep         <= 1'b0;
        keep_2       <= 1'b0;
    end else if (mem_stall && keep) begin
        // 第一次维持暂停
        keep         <= 1'b0;
        keep_2       <= 1'b1;
    end else if (mem_stall && keep_2) begin
        // 第二次维持暂停
        keep_2       <= 1'b0;
    end else if (mem_stall) begin
        // 退出暂停，恢复流水
        mem_stall <= `NoStop;
        keep         <= 1'b0;
        keep_2       <= 1'b0;
    end else begin
        // 判断是否新发起访存请求
        mem_stall <= ex_mem_ce_o;
        keep         <= ex_mem_ce_o;
        keep_2       <= ex_mem_ce_o;
    end
end

endmodule
