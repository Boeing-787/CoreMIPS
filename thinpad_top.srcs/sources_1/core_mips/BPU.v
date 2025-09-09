`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/07/02 12:23:33
// Design Name: 
// Module Name: BPU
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

// 具有动态分支预测功能的BPU，采用2bit记录分支情况
// 采用BPU后虽然能部分降低延时
// 但是预测错误后恢复PC的逻辑会降低主频
// 在个人赛最终版本中并没有采用

`include "defines.vh"

module BPU (
    input  wire         clk    ,
    input  wire         rst   ,
    input  wire         if_valid   ,        // IF阶段有效信号
    input  wire [31:0]  if_pc      ,        // IF阶段PC
    // predict branch direction and target
    output wire [31:0]  pred_target_o,      // 预测目标地址
    output wire         pred_error ,        // 是否预测错误
    // signals to update BHT and BTB
    input  wire         ex_valid   ,        // EX阶段有效信号
    input  wire         id_is_bj,
    input  wire         ex_is_bj   ,        // EX阶段是否是分支跳转指令
    input  wire [31:0]  ex_pc      ,        // EX阶段PC
    input  wire         real_taken ,        // EX阶段得到的真实跳转方向
    input  wire [31:0]  real_target,         // EX阶段得到的真实目标地址

    input wire to_be_jump
);

// BHT and BTB
reg  [`BHT_TAG_W-1:0] tag     [`BHT_ENTRY-1:0];
reg  [`BHT_ENTRY-1:0] valid;
reg  [           1:0] history [`BHT_ENTRY-1:0];
reg  [          31:0] target  [`BHT_ENTRY-1:0];

wire [`BHT_TAG_W-1:0] if_tag = if_pc[31:24];      // IF阶段指令地址标签
wire [`BHT_TAG_W-1:0] ex_tag = ex_pc[31:24];      // EX阶段指令地址标签

wire [          31:0] pc_hash = if_pc[31:22] ^ if_pc[21:12] ^ if_pc[11:2];                 // 地址折叠
wire [`BHT_IDX_W-1:0] index   = pc_hash[`BHT_IDX_W+1:2];    // 表索引

// 生成预测跳转方向
wire   pred_taken  = if_valid && !id_is_bj && !ex_is_bj  && !to_be_jump && valid[index] && (tag[index] == if_tag) && (history[index] >= 2'b10);        
// wire   pred_taken = 0;
// assign pred_target =  pred_taken ? target[index] : (if_pc + 32'h4);        // 生成预测跳转的目标地址
// assign pred_target = (valid[index] && (tag[index] == if_tag)) ? target[index] : (if_pc + 32'h4);
wire [31:0] pred_target =  pred_taken ? target[index] : (if_pc + 32'h4);        // 生成预测跳转的目标地址

// 假设在EX阶段才能判断分支跳转是否错误，故需把IF阶段的预测信号缓存起来
reg  [`BHT_IDX_W-1:0] id_index      , ex_index;
reg                   id_pred_taken , ex_pred_taken;
reg  [          31:0] id_pred_target, ex_pred_target;
reg                   pred_taken_r;     // 把预测信号缓存一个时钟周期，
reg  [          31:0] pred_target_r;    // 等延迟槽指令进入IF阶段后再修改PC
always @(posedge clk or negedge rst) begin
    if (!rst) begin
        id_index <= 0;
        ex_index <= 0;
        id_pred_taken <= 0;
        ex_pred_taken <= 0;
        id_pred_target <= 0;
        ex_pred_target <= 0;
        pred_taken_r   <= 0;
        pred_target_r  <= 0;
    end else begin
        id_index <= index;
        ex_index <= id_index;
        id_pred_taken <= pred_taken;
        ex_pred_taken <= id_pred_taken;
        id_pred_target <= pred_target;
        ex_pred_target <= id_pred_target;

        // pred_taken_r   <= !rst | (ex_is_bj &pred_error & real_taken) ? 0 : ((pred_taken & if_valid));
        pred_taken_r   <= !rst? 0 : ((pred_taken & if_valid));
        pred_target_r  <= !rst ? 0 : pred_target;
    end
end

// 若指令i预测跳转，则指令i+1应当是延迟槽指令。但如果指令i+1也预测跳转，
// 则仍然把指令i+1的预测信号通过pred_taken_r和pred_target_r暂时先缓存起来。
// 当指令i进入EX阶段，若指令i实际要跳转，则指令i+1确实是延迟槽指令。
// 延迟槽指令不会是分支跳转指令，即指令i+1不可能发生跳转，故此时需要通过
// ex_pred_correct信号屏蔽先前对指令i+1的预测信号（即pred_taken_r和pred_target_r）
wire   ex_pred_correct = ex_valid & ex_is_bj & !pred_error;    // 为1表示在EX阶段检测到预测正确
assign pred_target_o   = pred_taken_r & !ex_pred_correct ? pred_target_r : if_pc + 32'h4;

wire taken_error  = (ex_is_bj & (ex_pred_taken != real_taken)) | // EX 阶段的指令是分支跳转指令但预测方向错误
                     (~ex_is_bj & ex_pred_taken); // EX 阶段的指令不是分支跳转指令但预测跳转
wire target_error = (ex_pred_taken && (ex_pred_target != real_target));                 // 检测目标地址是否预测错误
assign pred_error = ex_valid & (taken_error | target_error);
// assign pred_error = (taken_error | target_error);

wire add_entry     = ex_valid & ex_is_bj & !valid[ex_index];    // 判断何种情形需要在BHT和BTB中新增表项
wire update_entry  = ex_valid & ex_is_bj & valid[ex_index] & (tag[ex_index] == ex_pc[`BHT_TAG_W-1:0]);  // 判断何种情形需要更新BHT和BTB的现有表项
wire replace_entry = ex_valid & ex_is_bj & valid[ex_index] & (tag[ex_index] != ex_pc[`BHT_TAG_W-1:0]);  // 判断何种情形需要替换BHT和BTB的现有表项


// Update BHT and BTB
integer i;
always @(posedge clk or negedge rst) begin
    if (!rst) begin
        valid <= {`BHT_ENTRY{1'b0}};
        for (i = 0; i < `BHT_ENTRY; i = i + 1)
            history[i] <= 2'b10;
    end else begin
        // 根据add_entry、update_entry和replace_entry更新BHT和BTB表项
        if (add_entry) begin
            valid[ex_index] <= 1;
            // tag[ex_index] <= ex_pc[`BHT_TAG_W-1:0];
            tag[ex_index] <= ex_pc[31:24];
            target[ex_index] <= real_target;
            // history[ex_index] <= real_taken ? 2'b01 : 2'b00;
            history[ex_index] <= real_taken ? 2'b11 : 2'b00;
        end else if (update_entry) begin
            target[ex_index] <= real_target;
            history[ex_index] <= real_taken ? (history[ex_index] + 1) : (history[ex_index] - 1);
        end else if (replace_entry) begin
            tag[ex_index] <= ex_pc[31:24];
            target[ex_index] <= real_target;
            // history[ex_index] <= real_taken ? 2'b01 : 2'b00;
            history[ex_index] <= real_taken ? 2'b11 : 2'b00;
        end
    end
end


endmodule
