`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:13:34
// Design Name: 
// Module Name: RF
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

module RF (
    input wire clk,
    input wire rst,

    input wire wen,
    input wire[`RegAddrBus] wreg,
    input wire[`RegBus] wdata,

    input wire reg1_read,
    input wire[`RegAddrBus] reg1_addr,
    input wire reg2_read,
    input wire[`RegAddrBus] reg2_addr,

    output wire[`RegBus] reg1_data,
    output wire[`RegBus] reg2_data
);


// 寄存器堆
reg [`RegBus] regfile[0:31];

// 写使能，不允许写x0寄存器
wire write_enable = (wen == `WriteEnable) && (wreg != 5'd0);

// 写操作
always @(posedge clk) begin
    if (rst == `RstEnable) begin
        regfile[0] <= `ZeroWord;
        regfile[1] <= `ZeroWord;
        regfile[2] <= `ZeroWord;
        regfile[3] <= `ZeroWord;
        regfile[4] <= `ZeroWord;
        regfile[5] <= `ZeroWord;
        regfile[6] <= `ZeroWord;
        regfile[7] <= `ZeroWord;
        regfile[8] <= `ZeroWord;
        regfile[9] <= `ZeroWord;
        regfile[10] <= `ZeroWord;
        regfile[11] <= `ZeroWord;
        regfile[12] <= `ZeroWord;
        regfile[13] <= `ZeroWord;
        regfile[14] <= `ZeroWord;
        regfile[15] <= `ZeroWord;
        regfile[16] <= `ZeroWord;
        regfile[17] <= `ZeroWord;
        regfile[18] <= `ZeroWord;
        regfile[19] <= `ZeroWord;
        regfile[20] <= `ZeroWord;
        regfile[21] <= `ZeroWord;
        regfile[22] <= `ZeroWord;
        regfile[23] <= `ZeroWord;
        regfile[24] <= `ZeroWord;
        regfile[25] <= `ZeroWord;
        regfile[26] <= `ZeroWord;
        regfile[27] <= `ZeroWord;
        regfile[28] <= `ZeroWord;
        regfile[29] <= `ZeroWord;
        regfile[30] <= `ZeroWord;
        regfile[31] <= `ZeroWord;
    end else if (write_enable) begin
        regfile[wreg] <= wdata;
    end
end

// 读端口1逻辑
wire reg1_read_zero     = (reg1_addr == 5'd0);
wire reg1_write_forward = (reg1_addr == wreg) && (wen == `WriteEnable);
wire [`RegBus] reg1_val = regfile[reg1_addr];

assign reg1_data = (!reg1_read || reg1_read_zero) ? `ZeroWord :
                     reg1_write_forward               ? wdata :
                                                       reg1_val;
// 读端口2逻辑
wire reg2_read_zero     = (reg2_addr == 5'd0);
wire reg2_write_forward = (reg2_addr == wreg) && (wen == `WriteEnable);
wire [`RegBus] reg2_val = regfile[reg2_addr];

assign reg2_data = (!reg2_read || reg2_read_zero) ? `ZeroWord :
                     reg2_write_forward               ? wdata :
                                                       reg2_val;
    
endmodule
