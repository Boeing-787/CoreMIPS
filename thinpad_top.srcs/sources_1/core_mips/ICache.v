`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:10:23
// Design Name: 
// Module Name: ICache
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

// 直接映射ICache模块
// 状态机采用四状态设计
// 为了简化设计，并没有采用常规的cache line形式，每个cache line仅包含一条指令
// tag(15bit) + valid(1bit) + instruction(32bit)

`include "defines.vh"

module ICache(
    input wire clk,
    input wire rst,
    input wire[`InstAddrBus] rom_addr, // PC
    input wire[`InstBus] inst, // 来自主存

    input wire ram_stall,

    output wire[`InstBus] inst_o,
    output wire icache_stall
);

parameter IDLE = 2'b00, STALL = 2'b01, REFILL = 2'b10, READY = 2'b11;
parameter TAG = 15, INDEX = 5;

// 状态机变量
reg [1:0] cur_state, next_state;

// Cache 地址分解
wire[TAG-1:0] pc_tag   = rom_addr[21:INDEX + 2];
wire[INDEX-1:0] pc_idx = rom_addr[INDEX + 1:2];

// Cache 控制信号
reg pc_valid;
reg we;
assign we_o = we;

// Cache 写入数据
wire [TAG:0] tag_out = ram_stall ? {pc_tag, 1'b0} : {pc_tag, pc_valid};
wire [TAG+32:0] ram_data_in = {tag_out, inst};
wire [TAG+32:0] ram_data_out;

wire [TAG:0] tag_in = ram_data_out[TAG+32:32];
wire [TAG-1:0] tag = tag_in[TAG:1];
wire valid = tag_in[0];

wire [`InstBus] data = ram_data_out[31:0];

// Cache 命中判断
wire hit = (cur_state == IDLE) && valid && (tag == pc_tag);

// Stall 请求判断
// 当cache不命中时需要暂停流水线
assign icache_stall = (cur_state != READY) && ~hit;

// 输出指令选择
assign inst_o = (cur_state == READY) ? inst :
                         (cur_state == IDLE)  ? data : `ZeroWord;

// Unified Cache RAM 实例：48位数据：{tag[14:0], valid[0], inst[31:0]}
distributed_ram u_icache (
    .clk(clk),
    .a(pc_idx),
    .d(ram_data_in),
    .dpra(pc_idx),
    .we(we_o),
    .dpo(ram_data_out)
);

// 状态转移逻辑
always @(posedge clk or posedge rst) begin
    if (rst) begin
        cur_state <= IDLE;
    end else begin
        cur_state <= next_state;
    end
end

always @(*) begin
    case (cur_state)
        IDLE:
            next_state = (hit || ram_stall) ? IDLE : STALL;
        STALL:
            next_state = ram_stall ? IDLE : REFILL;
        REFILL:
            next_state = ram_stall ? IDLE : READY;
        READY:
            next_state = IDLE;
        default:
            next_state = IDLE;
    endcase
end

// 写使能与 valid 控制
always @(posedge clk or posedge rst) begin
    if (rst) begin
        we <= 1'b0;
        pc_valid <= 1'b0;
    end else begin
        we        <= (cur_state == REFILL && next_state == READY);
        pc_valid  <= (cur_state == REFILL && next_state == READY);
    end
end

endmodule
