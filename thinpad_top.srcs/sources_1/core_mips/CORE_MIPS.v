`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 10:54:00
// Design Name: 
// Module Name: CORE_MIPS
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

module CORE_MIPS (
    input wire clk,
    input wire rst,

    // IROM
    input wire[`InstBus] inst,
    output wire[`InstAddrBus] rom_addr,
    output wire rom_ce,
    
    // DRAM
    input wire[`RegBus] ram_data_i,
    output wire ram_wen_n,
    output wire[`RegBus] ram_addr,
    output wire[`RegBus] ram_data_o,
    output wire[3:0] ram_sel_n,
    output wire ram_ce
);

// 暂停
wire stall;
wire mem_stall;
wire load_stall;
wire ram_stall;
wire icache_stall;
wire mul_stall;

assign ram_stall = (ram_addr[31:22] == 10'b1000000000);

assign stall = load_stall | ram_stall | icache_stall | mul_stall;

/************************** IF阶段 **************************/
wire branch;
wire[`InstAddrBus] branch_target;

PC u_PC(
    .clk(clk),
    .rst(rst),

    .stall(stall),
    .mem_stall(mem_stall),

    .branch(branch),
    .branch_target(branch_target),

    .pc(rom_addr),
    .ce(rom_ce)

);

wire[`InstBus] inst_from_cache;

ICache u_ICache(
    .clk(clk),
    .rst(rst),

    .rom_addr(rom_addr),
    .inst(inst),
    
    .ram_stall(ram_stall),

    .inst_o(inst_from_cache),
    .icache_stall(icache_stall)
);

/************************** ID阶段 **************************/
wire[`InstAddrBus] id_pc;
wire[`InstBus] id_inst;

wire reg1_read;
wire[`RegAddrBus] reg1_addr;
wire[`RegBus] reg1_data;

wire reg2_read;
wire[`RegAddrBus] reg2_addr;
wire[`RegBus] reg2_data;

wire[`AluOpBus] id_aluop;
wire[`RegBus] id_reg1;
wire[`RegBus] id_reg2;
wire[`RegAddrBus] id_wreg;
wire id_wen;

wire[`InstAddrBus] id_link_addr;


wire wb_wen;
wire[`RegAddrBus] wb_wreg;
wire[`RegBus] wb_wdata;

// BPU
// wire if_valid;
// wire [`InstAddrBus] if_pc;
// wire [`InstAddrBus] pred_target_o;
// wire pred_error;
// wire ex_valid;
// wire id_is_bj;
// wire ex_is_bj;
// wire [`InstAddrBus] ex_pc;
// wire real_taken;
// wire [`InstAddrBus] real_target;
// wire to_be_jump;


IF_ID u_IF_ID(
    .clk(clk),
    .rst(rst),
    .stall(stall),
    .mem_stall(mem_stall),

    .if_pc(rom_addr),
    .if_inst(inst_from_cache),
    .id_pc(id_pc),
    .id_inst(id_inst)
);

wire ex_wen_o;
wire[`RegAddrBus] ex_wreg_o;
wire[`RegBus] ex_wdata_o;


wire mem_wen; // ex_mem
wire[`RegAddrBus] mem_wreg; // ex_mem
wire[`RegBus] mem_wdata_o; // mem
wire inst_is_load;


RF u_RF(
    .clk(clk),
    .rst(rst),

    .wen(wb_wen),
    .wreg(wb_wreg),
    .wdata(wb_wdata),

    .reg1_read(reg1_read),
    .reg2_read(reg2_read),
    .reg1_addr(reg1_addr),
    .reg2_addr(reg2_addr),

    .reg1_data(reg1_data),
    .reg2_data(reg2_data)
);

// 效果一般，未启用
BPU u_BPU(
    // .clk(clk),
    // .rst(rst),
    // .if_valid(if_valid),
    // .if_pc(if_pc),
    // .pred_target_o(pred_target_o),
    // .pred_error(pred_error),
    // .ex_valid(ex_valid),
    // .id_is_bj(id_is_bj),
    // .ex_is_bj(ex_is_bj),
    // .ex_pc(ex_pc),
    // .real_taken(real_taken),
    // .real_target(real_target),
    // .to_be_jump(to_be_jump)
);


ID u_ID(
    .clk(clk),
    .rst(rst),

    .id_pc(id_pc),
    .id_inst(id_inst),

    .reg1_data(reg1_data),
    .reg2_data(reg2_data),

    .ex_wen(ex_wen_o),
    .ex_wdata(ex_wdata_o),
    .ex_wreg(ex_wreg_o),

    .mem_wen(mem_wen),
    .mem_wdata(mem_wdata_o),
    .mem_wreg(mem_wreg),

    .pre_inst_loaded(inst_is_load),

    .reg1_read(reg1_read),
    .reg2_read(reg2_read),
    .reg1_addr(reg1_addr),
    .reg2_addr(reg2_addr),

    .aluop(id_aluop),
    .reg1(id_reg1),
    .reg2(id_reg2),
    .wreg(id_wreg),
    .wen(id_wen),

    .branch(branch),
    .branch_target(branch_target),
    .link_addr(id_link_addr),

    .stall(load_stall)
);

/************************** EX阶段 **************************/
wire[`AluOpBus] ex_aluop;
wire[`RegBus] ex_reg1;
wire[`RegBus] ex_reg2;
wire[`RegAddrBus] ex_wreg;
wire ex_wen;

wire[`InstAddrBus] ex_link_addr;
wire[`InstBus] ex_inst;

wire[2:0] ex_mem_op;
wire[`RegBus] ex_mem_addr;
wire[`RegBus] ex_mem_data;



ID_EX u_ID_EX(
    .clk(clk),
    .rst(rst),

    .id_aluop(id_aluop),
    .id_reg1(id_reg1),
    .id_reg2(id_reg2),
    .id_wreg(id_wreg),
    .id_wen(id_wen),

    .id_link_addr(id_link_addr),

    .id_inst(id_inst),

    .stall(stall),
    .mem_stall(mem_stall),
    .ex_stall(mul_stall),

    .ex_aluop(ex_aluop),
    .ex_reg1(ex_reg1),
    .ex_reg2(ex_reg2),
    .ex_wreg(ex_wreg),
    .ex_wen(ex_wen),

    .ex_link_addr(ex_link_addr),
    .ex_inst(ex_inst),

    .mul_stall(mul_stall)
);

wire[`RegBus] mem_wdata;

wire[2:0] mem_mem_op;
wire[`RegBus] mem_mem_addr;
wire[`RegBus] mem_mem_data;
wire ex_mem_wen_n;
wire[3:0] ex_mem_sel_n;
wire ex_mem_ce_o;

EX u_EX(
    .clk(clk),
    .rst(rst),
    
    .aluop(ex_aluop),
    .reg1(ex_reg1),
    .reg2(ex_reg2),
    .wreg(ex_wreg),
    .wen(ex_wen),

    .link_addr(ex_link_addr),

    .inst(ex_inst),

    .mem_op(ex_mem_op),
    .mem_addr(ex_mem_addr),
    .mem_data(ex_mem_data),
    .mem_wen_n(ex_mem_wen_n),
    .mem_sel_n(ex_mem_sel_n),
    .mem_ce(ex_mem_ce_o),
    .inst_loaded(inst_is_load),

    .wreg_o(ex_wreg_o),
    .wen_o(ex_wen_o),
    .wdata_o(ex_wdata_o)
);

/************************** MEM阶段 **************************/
// DCache
// wire data_ren;
// wire [`RegBus] data_addr;
// wire data_valid;
// wire [`RegBus] data_rdata;
// wire data_wen;
// wire [`RegBus] data_wdata;
// wire data_wresp;
// wire dev_wrdy;
// wire cpu_wen;
// wire cpu_waddr;
// wire [`RegBus] cpu_wdata;
// wire dev_rrdy;
// wire cpu_ren;
// wire [`RegBus] cpu_raddr;
// wire dev_rvalid;
// wire [`RegBus] dev_rdata;
// wire uncached;

EX_MEM u_EX_MEM(
    .clk(clk),
    .rst(rst),

    .ex_wen(ex_wen_o),
    .ex_wreg(ex_wreg_o),
    .ex_wdata(ex_wdata_o),

    .ex_mem_op(ex_mem_op),
    .ex_mem_addr(ex_mem_addr),
    .ex_mem_data(ex_mem_data),
    .ex_mem_wen_n(ex_mem_wen_n),
    .ex_mem_sel_n(ex_mem_sel_n),
    .ex_mem_ce_o(ex_mem_ce_o),

    .mul_stall(mul_stall),

    .mem_stall(mem_stall),

    .mem_wen(mem_wen),
    .mem_wreg(mem_wreg),
    .mem_wdata(mem_wdata),

    .mem_mem_op(mem_mem_op),
    .mem_mem_addr(ram_addr),
    .mem_mem_data(ram_data_o),
    .mem_mem_wen_n(ram_wen_n),
    .mem_mem_sel_n(ram_sel_n),
    .mem_mem_ce_o(ram_ce)
);

assign mem_wdata_o = mem_mem_op[0] ? ram_data_i : mem_wdata; 

// 效果一般，未启用
DCache u_DCache(
    // .clk(clk),
    // .rst(rst),

    // .data_ren(data_ren),
    // .data_addr(data_addr),
    // .data_valid(data_valid),
    // .data_rdata(data_rdata),

    // .data_wen(data_wen),
    // .data_wdata(data_wdata),
    // .data_wresp(data_wresp),

    // .dev_wrdy(dev_wrdy),

    // .cpu_wen(cpu_wen),
    // .cpu_waddr(cpu_waddr),
    // .cpu_wdata(cpu_wdata),

    // .dev_rrdy(dev_rrdy),

    // .cpu_ren(cpu_ren),
    // .cpu_raddr(cpu_raddr),

    // .dev_rvalid(dev_rvalid),
    // .dev_rdata(dev_rdata),

    // .uncached(uncached)
);

/************************** WB阶段 **************************/
MEM_WB u_MEM_WB(
    .clk(clk),
    .rst(rst),

    .mem_wen(mem_wen),
    .mem_wreg(mem_wreg),
    .mem_wdata(mem_wdata_o),

    .mem_stall(mem_stall),

    .wb_wen(wb_wen),
    .wb_wreg(wb_wreg),
    .wb_wdata(wb_wdata)
);

endmodule