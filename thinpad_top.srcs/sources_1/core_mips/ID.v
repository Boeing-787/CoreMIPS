`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:14:16
// Design Name: 
// Module Name: ID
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

module ID (
    input wire clk,
    input wire rst,

    input wire[`InstAddrBus] id_pc,
    input wire[`InstBus] id_inst,

    input wire[`RegBus] reg1_data,
    input wire[`RegBus] reg2_data,

    // 前递相关
    input wire ex_wen,
    input wire[`RegBus] ex_wdata,
    input wire[`RegAddrBus] ex_wreg,
    
    input wire mem_wen,
    input wire[`RegBus] mem_wdata,
    input wire[`RegAddrBus] mem_wreg,

    // load
    input wire pre_inst_loaded,

    // regfile
    output reg reg1_read,
    output reg reg2_read,
    output wire[`RegAddrBus] reg1_addr,
    output wire[`RegAddrBus] reg2_addr,

    // ex
    output reg[`AluOpBus] aluop,
    output wire[`RegBus] reg1, 
    output wire[`RegBus] reg2, 
    output reg[`RegAddrBus] wreg, // 写回寄存器编号
    output reg wen,   

    // 分支
    output reg branch,
    output wire[`InstAddrBus] branch_target,
    output wire[`InstAddrBus] link_addr,

    output wire stall  

);


// 指令字段分解
wire[5:0] op = id_inst[31:26];
wire[4:0] rs = id_inst[25:21];
wire[4:0] rt = id_inst[20:16];
wire[4:0] rd = id_inst[15:11];
wire[4:0] sa = id_inst[10:6];
wire[5:0] fun = id_inst[5:0];

wire[15:0] imm = id_inst[15:0];

wire[25:0] inst_index = id_inst[25:0];

// 寄存器
assign reg1_addr = id_inst[25:21];
assign reg2_addr = id_inst[20:16];

wire[`RegBus] imm_u = {{16{1'b0}}, imm};
wire[`RegBus] imm_s = {{16{imm[15]}}, imm};
wire[`RegBus] imm_lui = {imm, 16'h0000};
wire[`RegBus] imm_logic_shift = {27'h0, sa};
reg[`RegBus] imm_o;


// 跳转
wire[`InstAddrBus] pc_plus_8;
wire[`InstAddrBus] pc_plus_4;
wire[`InstAddrBus] jump_addr = {pc_plus_4[31:28], inst_index, 2'b00};
wire[`InstAddrBus] branch_addr = pc_plus_4 + {imm_s[29:0], 2'b00};

assign pc_plus_8 = id_pc + 8;
assign pc_plus_4 = id_pc + 4;

assign link_addr = pc_plus_8;

wire b2reg1 = (op == `SPECIAL_OP && fun_is_JR_JALR);
wire b2j = (op == `J_OP || op == `JAL_OP);

wire R_b = fun_is_JR_JALR;
wire S_b = ((rt == `BGEZ_RT && reg1[31] == 1'b0) | (rt == `BLTZ_RT && reg1[31] == 1'b1));
wire beq_b = ((reg1 ^ reg2) == `ZeroWord);
wire bne_b = ((reg1 ^ reg2) != `ZeroWord);
wire blez_b = ((reg1[31]) || (reg1 == `ZeroWord));
wire bgtz_b = ((~reg1[31]) && (reg1 != `ZeroWord));

wire fun_is_JR_JALR;
assign fun_is_JR_JALR = (fun == `JR_FUNC) | (fun == `JALR_FUNC);

// 数据前递
wire ex_forward_reg1;
wire ex_forward_reg2;
wire mem_forward_reg1;
wire mem_forward_reg2;

assign ex_forward_reg1 = (reg1_read == 1'b1 && ex_wen == 1'b1 && ex_wreg == reg1_addr);
assign ex_forward_reg2 = (reg2_read == 1'b1 && ex_wen == 1'b1 && ex_wreg == reg2_addr);
assign mem_forward_reg1 = (reg1_read == 1'b1 && mem_wen == 1'b1 && mem_wreg == reg1_addr);
assign mem_forward_reg2 = (reg2_read == 1'b1 && mem_wen == 1'b1 && mem_wreg == reg2_addr);
assign stall = (pre_inst_loaded == 1'b1 && ex_wreg == reg1_addr && reg1_read == 1'b1)
                    | (pre_inst_loaded == 1'b1 && ex_wreg == reg2_addr && reg2_read == 1'b1);


wire fun_is_SLL_SRL_SRA;
assign fun_is_SLL_SRL_SRA = (fun == `SLL_FUNC) | (fun == `SRL_FUNC) | (fun == `SRA_FUNC);

assign branch_target = b2reg1 ? reg1 :
                            b2j ? jump_addr :
                            branch_addr;


// EX操作数
assign reg1 = stall ? `ZeroWord :
                ex_forward_reg1 ? ex_wdata :
                mem_forward_reg1 ? mem_wdata :
                reg1_read ? reg1_data : imm_o;

assign reg2 = stall ? `ZeroWord :
                ex_forward_reg2 ? ex_wdata :
                mem_forward_reg2 ? mem_wdata :
                reg2_read ? reg2_data : imm_o;


// ALUOP
always @(*) begin
    case(op)
        `SPECIAL_OP:      begin
            case(fun)
                `ADDU_FUNC,`ADD_FUNC:  aluop = `EXE_ADD_OP;
                `SUB_FUNC:  aluop = `EXE_SUB_OP;
                `SLT_FUNC:  aluop = `EXE_SLT_OP;
                `AND_FUNC:  aluop = `EXE_AND_OP;
                `OR_FUNC:   aluop = `EXE_OR_OP;
                `XOR_FUNC:  aluop = `EXE_XOR_OP;
                `SLL_FUNC,`SLLV_FUNC: aluop = `EXE_SLL_OP;
                `SRL_FUNC,`SRLV_FUNC: aluop = `EXE_SRL_OP;
                `SRA_FUNC,`SRAV_FUNC: aluop = `EXE_SRA_OP;
                `JALR_FUNC: aluop = `EXE_JAL_OP;
                default:    aluop = `EXE_NOP_OP;
            endcase
        end
        `MUL_OP:    aluop = `EXE_MUL_OP;
        `ADDIU_OP,`ADDI_OP:   aluop = `EXE_ADD_OP;
        `ANDI_OP:   aluop = `EXE_AND_OP;
        `LUI_OP,`ORI_OP:    aluop = `EXE_OR_OP;
        `XORI_OP:   aluop = `EXE_XOR_OP;
        `JAL_OP:    aluop = `EXE_JAL_OP;
        `SW_OP:     aluop = `EXE_SW_OP;
        `SB_OP:     aluop = `EXE_SB_OP;
        `LW_OP:      aluop = `EXE_LW_OP;
        `LB_OP:     aluop = `EXE_LB_OP;
        default:    aluop = `EXE_NOP_OP;
    endcase
end

// 寄存器写使能
always @(*) begin
    case(op) 
        `SPECIAL_OP:  
            wen = ((fun == `JR_FUNC)) ? `WriteDisable : `WriteEnable;
        `MUL_OP,`ADDIU_OP,`ADDI_OP,`ANDI_OP,`ORI_OP,`XORI_OP,`LUI_OP,`JAL_OP,`LW_OP,`LB_OP: 
            wen = `WriteEnable;
        default:    
            wen = `WriteDisable;
    endcase
end

// 寄存器写使能
always @(*) begin
    case(op) 
        `SPECIAL_OP:  
            wen = ((fun == `JR_FUNC)) ? `WriteDisable : `WriteEnable;
        `MUL_OP,`ADDIU_OP,`ADDI_OP,`ANDI_OP,`ORI_OP,`XORI_OP,`LUI_OP,`JAL_OP,`LW_OP,`LB_OP: 
            wen = `WriteEnable;
        default:    
            wen = `WriteDisable;
    endcase
end

// 写寄存器号
always @(*) begin
    case(op)
        `ADDIU_OP,`ADDI_OP,`ANDI_OP,`ORI_OP,`XORI_OP,`LUI_OP,`LW_OP,`LB_OP:    
            wreg = rt;
        `JAL_OP:    
            wreg = 5'b11111;
        default:    
            wreg = rd;
    endcase
end

// 寄存器读使能
always @(*) begin
    case(op)
        `SPECIAL_OP:     
            reg1_read = (fun_is_SLL_SRL_SRA) ? 1'b0 : 1'b1;
        `REGIMM_OP,`MUL_OP,`ADDIU_OP,`ADDI_OP,`ANDI_OP,`ORI_OP,`XORI_OP,`LUI_OP,
        `BEQ_OP,`BNE_OP,`BLEZ_OP,`BGTZ_OP,`SW_OP,`SB_OP,`LW_OP,`LB_OP:    
            reg1_read = 1'b1;
        default:    
            reg1_read = 1'b0;
    endcase
end

always @(*) begin
    case(op)
        `SPECIAL_OP:      
            reg2_read = (fun_is_JR_JALR) ? 1'b0 : 1'b1;
        `MUL_OP,`BEQ_OP,`BNE_OP,`SW_OP,`SB_OP:     
            reg2_read = 1'b1;
        default:    
            reg2_read = 1'b0;
    endcase
end


// 立即数扩展
always @(*) begin
    case(op)
        `SPECIAL_OP:      
            imm_o = fun_is_SLL_SRL_SRA ? imm_logic_shift : `ZeroWord;
        `ADDIU_OP,`ADDI_OP,`LW_OP,`LB_OP:   
            imm_o = imm_s;
        `ANDI_OP,`ORI_OP,`XORI_OP:   
            imm_o = imm_u; 
        `LUI_OP:    
            imm_o = imm_lui;
        default:    
            imm_o = `ZeroWord;
    endcase
end

// 判断分支类型
always @(*) begin
    case(op)
        `SPECIAL_OP:   branch = R_b;
        `REGIMM_OP:    branch = S_b;
        `BEQ_OP:       branch = beq_b;
        `BNE_OP:       branch = bne_b;
        `BLEZ_OP:      branch = blez_b;
        `BGTZ_OP:      branch = bgtz_b;
        `J_OP,`JAL_OP: branch = `Branch;
        default:       branch = `NotBranch;
    endcase
end

endmodule