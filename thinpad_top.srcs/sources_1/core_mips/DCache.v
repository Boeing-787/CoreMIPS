`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:29:05
// Design Name: 
// Module Name: DCache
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

// 具备uncache访问功能的DCache模块
// DCache设计过于复杂，在个人赛CPU中作用有限
// 最终版本没有使用

`include "defines.vh"

module DCache(
    input  wire         clk,
    input  wire         rst,       // low active
    // Interface to CPU
    input  wire [ 3:0]  data_ren,       // 来自CPU的读使能信号
    input  wire [31:0]  data_addr,      // 来自CPU的地址（读、写共用）
    output reg          data_valid,     // 输出给CPU的数据有效信号
    output wire  [31:0]  data_rdata,     // 输出给CPU的读数据
    // output reg  [31:0]  data_rdata,     // 输出给CPU的读数据
    input  wire [ 3:0]  data_wen,       // 来自CPU的写使能信号
    input  wire [31:0]  data_wdata,     // 来自CPU的写数据
    output reg          data_wresp,     // 输出给CPU的写响应（高电平表示DCache已完成写操作）
    // Interface to Write Bus
    input  wire         dev_wrdy,       // 主存/外设的写就绪信号（高电平表示主存/外设可接收DCache的写请求）
    output reg  [ 3:0]  cpu_wen,        // 输出给主存/外设的写使能信号
    output reg  [31:0]  cpu_waddr,      // 输出给主存/外设的写地址
    output reg  [31:0]  cpu_wdata,      // 输出给主存/外设的写数据
    // Interface to Read Bus
    input  wire         dev_rrdy,       // 主存/外设的读就绪信号（高电平表示主存/外设可接收DCache的读请求）
    output reg  [ 3:0]  cpu_ren,        // 输出给主存/外设的读使能信号
    output reg  [31:0]  cpu_raddr,      // 输出给主存/外设的读地址
    input  wire         dev_rvalid,     // 来自主存/外设的数据有效信号
    input  wire [`CACHE_BLK_SIZE-1:0] dev_rdata ,      // 来自主存/外设的读数据
    output wire uncached
);

// Peripherals access should be uncached.
assign uncached = (data_addr[31:16] == 16'hBFAF) & (data_ren != 4'h0 | data_wen != 4'h0) ? 1'b1 : 1'b0;

// DCache读状态机的状态及状态变量
parameter IDLE_R    = 2'b00;
parameter TAG_CHK_R = 2'b01;
parameter REFILL_R  = 2'b10;
parameter UNCACHE_R = 2'b11;

reg [1:0] current_r, next_r;

localparam IDLE_W    = 3'b000;
localparam TAG_CHK_W = 3'b010;
localparam HIT_W     = 3'b100;
localparam UNCACHE_W = 3'b110;
localparam N_HIT_W   = 3'b111;

reg [2:0] current_w, next_w;

// 主存地址分解
wire [20:0] tag_from_cpu   = data_addr[31:11];       
wire [4:0] offset         = data_addr[4:0];         

// Cache有效位、块标签、数据块的逻辑
reg [`CACHE_BLK_SIZE-1:0]  cache_data;
wire [5:0]   cache_index  = data_addr[10:5];                         
wire [277:0] cache_line_w = {1'b1, tag_from_cpu, cache_data};        
wire [277:0] cache_line_r;

wire       valid_bit      = cache_line_r[277];   
wire [20:0] tag_from_cache = cache_line_r[276:256];    

wire hit_r = (tag_from_cache == tag_from_cpu) & valid_bit & (current_r == TAG_CHK_R); // 读命中      
wire hit_w = (tag_from_cache == tag_from_cpu) & valid_bit & (current_w == TAG_CHK_W); // 写命中

wire         cache_we     = dev_rvalid | hit_w;  

reg [3:0] ren, wen;
reg [31:0] wdata;
always @(posedge clk or negedge rst) begin
    ren     <= !rst ? 4'd0 : (~(data_ren == 4'b0000) ? data_ren : ren);
    wen     <= !rst ? 4'd0 : (~(data_wen == 4'b0000) ? data_wen : wen);
    wdata   <= !rst ? 32'd0 : (~(data_wen == 4'b0000) ? data_wdata : wdata);
end

reg [31:0] data_rdata_t;

always @(*) begin
    // data_valid = (current_r == UNCACHE_R) ? dev_rvalid : hit_r;
    data_valid = (current_r == UNCACHE_R) ? dev_rvalid : hit_r;
    case (ren)
        // <base> +: <width> 表示从表示从 base 位开始，提取 <width> 位
        4'b1111: begin // word 读取
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        cache_line_r[offset[4:0]*8 +: 32];
        end
        4'b0011: begin // low halfword
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {16'd0, cache_line_r[offset[4:0]*8 +: 16]};
        end
        4'b1100: begin // high halfword
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {16'd0, cache_line_r[offset[4:0]*8 + 16 +: 16]};
        end
        4'b0001: begin // byte 0
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {24'd0, cache_line_r[offset[4:0]*8 +: 8]};
        end
        4'b0010: begin // byte 1
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {24'd0, cache_line_r[offset[4:0]*8 + 8 +: 8]};
        end
        4'b0100: begin // byte 2
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {24'd0, cache_line_r[offset[4:0]*8 + 16 +: 8]};
        end
        4'b1000: begin // byte 3
            data_rdata_t = (current_r == UNCACHE_R) ? 
                        dev_rdata[31:0] : 
                        {24'd0, cache_line_r[offset[4:0]*8 + 24 +: 8]};
        end
        default: data_rdata_t = 32'd0;
    endcase
end

// 检测到uncached情况需要将data_rdata多缓存一个周期
reg [31:0] data_rdata_r;
reg need_store;
always @(posedge clk or negedge rst) begin
    if(!rst) begin
        data_rdata_r <= 32'b0;
        need_store <= 1'b0;
    end
    else if(current_r == UNCACHE_R) begin
         data_rdata_r <= data_rdata_t; 
         need_store <= 1'b1;  
    end
    else if(need_store) begin
        data_rdata_r <= 32'b0; 
        need_store <= 1'b0; 
    end
end

assign data_rdata = need_store ? data_rdata_r : data_rdata_t;

// DCache存储体
// blk_mem_gen_1 U_dsram (
//     .clka   (clk),
//     .wea    (cache_we),
//     .addra  (cache_index),
//     .dina   (cache_line_w),
//     .douta  (cache_line_r)
// );

// DCache读状态机现态的更新逻辑
always @(posedge clk or negedge rst) begin
    current_r <= !rst ? IDLE_R : next_r;
end

// DCache读状态机的状态转移逻辑
always @(*) begin
    case (current_r)
        IDLE_R:     next_r = |data_ren ? (uncached ? UNCACHE_R : TAG_CHK_R) : IDLE_R;
        TAG_CHK_R:  next_r = hit_r ? IDLE_R : REFILL_R;
        REFILL_R:   next_r = dev_rvalid ? TAG_CHK_R : REFILL_R;
        UNCACHE_R:  next_r = dev_rvalid ? IDLE_R : UNCACHE_R;
        default:    next_r = IDLE_R;
    endcase
end

// DCache读状态机的输出信号
// 拍一拍使得读使能信号只有效一个周期
reg[1:0] prev_r;
always @(posedge clk) begin
    if (!rst) begin
        prev_r <= IDLE_R;
    end else begin
        prev_r <= current_r;
    end
end

// 使状态机读信号只有效一个周期
wire refill_enter = (current_r == REFILL_R) & (prev_r != REFILL_R);
wire uncache_enter = (current_r == UNCACHE_R) & (prev_r != UNCACHE_R);
always @(posedge clk or negedge rst) begin
    if (!rst)  cpu_ren <= 4'h0;
    else case (current_r)
        IDLE_R:  cpu_ren  <= 4'h0;
        TAG_CHK_R: begin
            cpu_ren       <= 4'h0;
            cpu_raddr     <= 32'h0;
        end
        REFILL_R: begin
            cpu_ren       <= (~hit_r & dev_rrdy & ~dev_rvalid & refill_enter) ? 4'hF : 4'h0;
            // 一次读取128B数据，按照4bit对齐
            cpu_raddr     <= (~hit_r & dev_rrdy & ~dev_rvalid & refill_enter) ? {data_addr[31:5],5'b00000} : 32'h0;
        end
        UNCACHE_R: begin
            cpu_ren       <= (dev_rrdy & uncache_enter) ? 4'hF : 4'h0;
            // cpu_raddr     <= (dev_rrdy & uncache_enter)  ? {data_addr[31:4],4'b0000} : 32'h0;
            cpu_raddr     <= (dev_rrdy & uncache_enter)  ? data_addr : 32'h0;
        end
        default: cpu_ren  <= 4'h0;
    endcase
end

// DCache写状态机的现态更新逻辑
always @(posedge clk or negedge rst) begin
    current_w <= !rst ? IDLE_W : next_w;
end
// DCache写状态机的状态转移逻辑
always @(*) begin
    case (current_w)
        IDLE_W:     next_w = |data_wen ? (uncached ? UNCACHE_W : TAG_CHK_W) : IDLE_W;
        TAG_CHK_W:  next_w = hit_w ? (data_wresp ? IDLE_W : HIT_W) : N_HIT_W;
        HIT_W:      next_w = (dev_wrdy & (cpu_wen == 4'd0)) ? TAG_CHK_W : HIT_W;
        N_HIT_W:    next_w = (dev_wrdy & (cpu_wen == 4'd0)) ? IDLE_W : N_HIT_W;
        UNCACHE_W:  next_w = (dev_wrdy & (cpu_wen == 4'd0)) ? IDLE_W : UNCACHE_W;
        default: next_w = IDLE_W;
    endcase
end

// DCache写状态机的输出信号
always @(posedge clk or negedge rst) begin
    if (!rst) begin
        cpu_wen         <= 4'h0;
        data_wresp      <= 1'b0;
    end
    else case (current_w)
        IDLE_W: begin
            data_wresp  <= 1'b0;
            cpu_wen     <= uncached ? wen : 4'h0;
            cpu_waddr   <= uncached ? data_addr : 32'h0;
            cpu_wdata   <= uncached ? data_wdata : 32'h0;
        end 
        TAG_CHK_W: begin
            // 写使能和写地址只能有效一个周期
            cpu_wen     <= (dev_wrdy & ~data_wresp) ? wen : 4'h0;
            cpu_waddr   <= (dev_wrdy & ~data_wresp) ? data_addr : 32'h0;
            cpu_wdata   <= (dev_wrdy & ~data_wresp) ? wdata : 32'h0;
        end
        HIT_W: begin
            cpu_wen     <= 4'h0;
            data_wresp  <= (dev_wrdy & (cpu_wen == 4'd0)) ? 1'b1 : 1'b0;
        end 
        N_HIT_W: begin
            cpu_wen     <= 4'h0;
            data_wresp  <= (dev_wrdy & (cpu_wen == 4'd0)) ? 1'b1 : 1'b0;
        end
        UNCACHE_W: begin
            cpu_wen     <= 4'h0;
            data_wresp  <= (dev_wrdy & (cpu_wen == 4'd0)) ? 1'b1 : 1'b0;
        end
        default: begin
            cpu_wen     <= 4'h0;
            data_wresp  <= 1'b0;
        end
    endcase
end

// 写命中时，只需修改Cache行中的其中一个字
always @(*) begin
    if (current_r == REFILL_R) cache_data = dev_rdata;
    else if (current_w == TAG_CHK_W) case (offset)
        5'd0: cache_data = {cache_line_r[255:32], wdata};
        5'd4: cache_data = {cache_line_r[255:64], wdata, cache_line_r[31:0]};
        5'd8: cache_data = {cache_line_r[255:96], wdata, cache_line_r[63:0]};
        5'd12: cache_data = {cache_line_r[255:128], wdata, cache_line_r[95:0]};
        5'd16: cache_data = {cache_line_r[255:160], wdata, cache_line_r[127:0]};
        5'd20: cache_data = {cache_line_r[255:192], wdata, cache_line_r[159:0]};
        5'd24: cache_data = {cache_line_r[255:224], wdata, cache_line_r[191:0]};
        5'd28: cache_data = {wdata, cache_line_r[223:0]};
        default: cache_data = cache_line_r;
    endcase
    else cache_data = cache_line_r;
end

endmodule