`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:22:43
// Design Name: 
// Module Name: MEM_WB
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

module MEM_WB(
    input wire clk,
    input wire rst,

    //写回寄存器相关变量
    input wire mem_wen,
    input wire[`RegAddrBus] mem_wreg,
    input wire[`RegBus] mem_wdata,

    input wire mem_stall,

    //写回寄存器相关变量
    output reg wb_wen,
    output reg[`RegAddrBus] wb_wreg,
    output reg[`RegBus] wb_wdata
);

// MEM/WB阶段寄存器逻辑
always @(posedge clk) begin
    if (rst) begin
        wb_wen  <= `WriteDisable;
        wb_wreg <= `NOPRegAddr;
        wb_wdata<= `ZeroWord;
    end else if (mem_stall) begin
        wb_wen  <= `WriteDisable;
        wb_wreg <= `NOPRegAddr;
        wb_wdata<= `ZeroWord;
    end else begin
        wb_wen  <= mem_wen;
        wb_wreg <= mem_wreg;
        wb_wdata<= mem_wdata;
    end
end


endmodule
