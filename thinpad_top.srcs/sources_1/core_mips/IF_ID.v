`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:13:03
// Design Name: 
// Module Name: IF_ID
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

module IF_ID(
    input wire clk,
    input wire rst,
    input wire stall,
    input wire mem_stall,

    input wire[`InstAddrBus] if_pc,
    input wire[`InstBus] if_inst,
    output reg[`InstAddrBus] id_pc,
    output reg[`InstBus] id_inst
);

wire not_stall = ~stall & ~mem_stall;

always @(posedge clk) begin
    if (rst) begin
        id_pc   <= `ZeroWord;
        id_inst <= `ZeroWord;
    end else if (not_stall) begin
        id_pc   <= if_pc;
        id_inst <= if_inst;
    end
    // else 情况下保持原值
end

endmodule
