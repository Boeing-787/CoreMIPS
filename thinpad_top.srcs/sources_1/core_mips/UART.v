`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 11:28:19
// Design Name: 
// Module Name: UART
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

/*
[外部串口] --9600bps--> [async_receiver FSM]
                          |
                          |-- RxD_data_ready -> UART模块
                          |
                      CPU通过 SerialData 地址读取数据

[CPU] --mem_data--> UART模块 --TxD_start=1--> [async_transmitter FSM]
                                         |
                                     输出位流至 txd 引脚
*/

// 串口已经足够完成访存功能
// 因此不再额外设置MEM模块

module UART (
    input wire clk,
    input wire rst,

    // IF阶段：取指接口
    input wire[`InstAddrBus] rom_addr, // 指令地址
    input wire rom_ce, // IROM片选
    output wire[`InstBus] inst_out, // 输出的指令

    // MEM阶段：访存接口
    input wire[`RegBus] mem_addr,
    input wire[`RegBus] mem_data, // 写数据
    input wire mem_wen_n,
    input wire[3:0] mem_sel_n,
    input wire mem_ce,
    output wire[`RegBus] ram_data,

    // BaseRAM 接口
    inout wire[`InstBus] base_ram_data,
    output wire[19:0] base_ram_addr,
    output wire[3:0] base_ram_be_n, // 字节选择
    output wire base_ram_ce_n,
    output wire base_ram_oe_n, // 读使能
    output wire base_ram_we_n, // 写使能

    // ExtRAM 接口
    inout wire[`RegBus] ext_ram_data,
    output wire[19:0] ext_ram_addr,
    output wire[3:0] ext_ram_be_n,
    output wire ext_ram_ce_n,
    output wire ext_ram_oe_n,
    output wire ext_ram_we_n,

    // 串口接口
    input wire rxd,
    output wire txd
);

// 串口变量
wire [7:0] RxD_data;
reg  [7:0] TxD_data;
wire RxD_data_ready;
wire TxD_busy;
reg  TxD_start;
wire RxD_clear;

// 地址判断
wire is_serial_state = (mem_addr == `SerialState);
wire is_serial_data  = (mem_addr == `SerialData);
// 0x80000000～0x803FFFFF映射到BaseRAM；
// 0x80400000～0x807FFFFF映射到ExtRAM。
wire is_base_ram     = (mem_addr[31:22] == 10'b1000000000);
wire is_ext_ram      = (mem_addr[31:22] == 10'b1000000001);

// 外设
reg [`RegBus] serial_o;
wire[`InstBus] base_ram_o;
wire[`RegBus]  ext_ram_o;

assign base_ram_data = is_base_ram && (mem_wen_n == `WriteEnable_n) ? mem_data : 32'hzzzzzzzz;
assign ext_ram_data  = is_ext_ram  && (mem_wen_n == `WriteEnable_n) ? mem_data : 32'hzzzzzzzz;
assign base_ram_o    = base_ram_data;
assign ext_ram_o     = ext_ram_data;

// 串口实例化
// 这里的frequency需要随cpu主频变化
async_receiver #(.ClkFrequency(115000000), .Baud(9600)) uart_rx (
    .clk(clk),
    .RxD(rxd),
    .RxD_data_ready(RxD_data_ready),
    .RxD_clear(RxD_clear),
    .RxD_data(RxD_data)
);

async_transmitter #(.ClkFrequency(115000000), .Baud(9600)) uart_tx (
    .clk(clk),
    .TxD(txd),
    .TxD_busy(TxD_busy),
    .TxD_start(TxD_start),
    .TxD_data(TxD_data)
);

// 串口数据
// 读状态 (is_SerialState)：返回 RxD_data_ready 和 TxD_busy，CPU 可以判断是否可以读或写串口。
// 读数据 (is_SerialData, 写使能为禁用)：返回最近接收的 8 位串口数据。
// 写数据 (is_SerialData, 写使能为启用)：只要 TxD_busy 为0，即发送器空闲，就触发 TxD_start=1 进行发送。
always @(*) begin
    TxD_start = 1'b0;
    TxD_data  = 8'h00;
    serial_o  = `ZeroWord;

    if (is_serial_state) begin
        // 读取串口状态
        serial_o = {{30{1'b0}}, RxD_data_ready, ~TxD_busy};
    end else if (is_serial_data) begin
        if (mem_wen_n == `WriteDisable_n) begin
            // 读取串口接收数据
            serial_o = {24'h0, RxD_data};
        end else if (!TxD_busy) begin
            // 向串口发送数据
            TxD_start = 1'b1;
            TxD_data  = mem_data[7:0];
        end
    end
end

// 确认串口字节已经被上层读取，从而释放接收缓冲区准备接收下一个字节
assign RxD_clear = RxD_data_ready && is_serial_data && mem_wen_n == `WriteDisable_n;

// BaseRAM 接口
assign base_ram_addr = is_base_ram ? mem_addr[21:2] : rom_addr[21:2];
assign base_ram_be_n = is_base_ram ? mem_sel_n : 4'b0000;
assign base_ram_ce_n = 1'b0;
assign base_ram_oe_n = is_base_ram ? ~mem_wen_n : 1'b0;
assign base_ram_we_n = is_base_ram ? mem_wen_n : 1'b1;
assign inst_out      = is_base_ram ? `ZeroWord : base_ram_o;

// ExtRAM 接口
assign ext_ram_addr = is_ext_ram ? mem_addr[21:2] : 20'h00000;
assign ext_ram_be_n = is_ext_ram ? mem_sel_n : 4'b1111;
assign ext_ram_ce_n = ~is_ext_ram;
assign ext_ram_oe_n = is_ext_ram ? ~mem_wen_n : 1'b1;
assign ext_ram_we_n = is_ext_ram ? mem_wen_n : 1'b1;

// 字节选择
wire[`RegBus] base_ram_ext [3:0];
assign base_ram_ext[0] = {{24{base_ram_o[7]}},  base_ram_o[7:0]};
assign base_ram_ext[1] = {{24{base_ram_o[15]}}, base_ram_o[15:8]};
assign base_ram_ext[2] = {{24{base_ram_o[23]}}, base_ram_o[23:16]};
assign base_ram_ext[3] = {{24{base_ram_o[31]}}, base_ram_o[31:24]};

wire[`RegBus] ext_ram_ext [3:0];
assign ext_ram_ext[0] = {{24{ext_ram_o[7]}},  ext_ram_o[7:0]};
assign ext_ram_ext[1] = {{24{ext_ram_o[15]}}, ext_ram_o[15:8]};
assign ext_ram_ext[2] = {{24{ext_ram_o[23]}}, ext_ram_o[23:16]};
assign ext_ram_ext[3] = {{24{ext_ram_o[31]}}, ext_ram_o[31:24]};

// 最终输出数据
reg[`RegBus] base_ram_sel, ext_ram_sel;

always @(*) begin
    case (mem_sel_n)
        4'b1110: begin base_ram_sel = base_ram_ext[0]; ext_ram_sel = ext_ram_ext[0]; end
        4'b1101: begin base_ram_sel = base_ram_ext[1]; ext_ram_sel = ext_ram_ext[1]; end
        4'b1011: begin base_ram_sel = base_ram_ext[2]; ext_ram_sel = ext_ram_ext[2]; end
        4'b0111: begin base_ram_sel = base_ram_ext[3]; ext_ram_sel = ext_ram_ext[3]; end
        default: begin base_ram_sel = base_ram_o;     ext_ram_sel = ext_ram_o;     end
    endcase
end

// MEM 输出数据
assign ram_data = is_ext_ram              ? ext_ram_sel :
                  is_base_ram             ? base_ram_sel :
                  (is_serial_state |
                   is_serial_data)        ? serial_o :
                  `ZeroWord;
endmodule