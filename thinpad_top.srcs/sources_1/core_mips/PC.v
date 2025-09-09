`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:06:35
// Design Name: 
// Module Name: PC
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

module PC(
    input wire clk,
    input wire rst,
    input wire stall,
    input wire mem_stall,

    input wire branch,
    input wire [`InstAddrBus] branch_target,

    output reg[`InstAddrBus] pc,
    output reg ce
);

// PC + 4 逻辑
wire [`InstAddrBus] pc4 = pc + 4;

// 暂停逻辑
wire not_stall = ~stall & ~mem_stall;

// PC更新逻辑
always @(posedge clk) begin
    if (rst) begin
        pc <= 32'h80000000; // 初始化地址
    end else if (not_stall) begin
        pc <= (branch == `Branch) ? branch_target : pc4;
    end
end

// 指令存储器使能输出
always @(posedge clk) begin
    if (rst) begin
        ce <= `ChipDisable;
    end else begin
        ce <= `ChipEnable;
    end
end

endmodule
