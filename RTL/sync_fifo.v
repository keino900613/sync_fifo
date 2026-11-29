/*
============================================================================
Module: syn_fifo
功能說明：Synchronous Ring-Buffer FIFO

規格與設計重點：
1. 介面定義：
  - 輸入：clk（正緣觸發）、rst（非同步低電位重置，rst == 0 有效）
             wr（寫入致能，高電位有效）、rd（讀取致能，高電位有效）
             din[7:0]（8-bit 寫入資料匯流排）
- 輸出：dout[7:0]（8-bit 讀出資料匯流排）
             full（滿載旗標，1 = 已滿，不可再寫入）
             empty（空載旗標，1 = 已空，不可再讀取）
2. 儲存架構：
- 資料寬度（DATA_WIDTH）：8 bits
  - 佇列深度（DATA_DEPTH）：64 entries（採用 Ring Buffer 循環定址）
3. 時序行為：
- dout、full、empty 皆為暫存器輸出，僅於 clk 上昇緣或 rst == 0 時更新。
4. 狀態旗標約束：
- full 與 empty 嚴格互斥，任何時刻皆不會同時為 1。
  - 重置（rst == 0）後初始狀態為：empty = 1、full = 0。
============================================================================
*/

`timescale 1ns/1ps

module sync_fifo #(
    parameter DATA_WIDTH = 8,   
    parameter DATA_DEPTH = 64   
) (
    input  wire                  clk,  
    input  wire                  rst,  
    input  wire                  wr,    
    input  wire                  rd,    
    input  wire [DATA_WIDTH-1:0] din,   
    output reg  [DATA_WIDTH-1:0] dout,  
    output reg                   full,  
    output reg                   empty  
);

    
    // ==================================
    // Depth = 64 需要 6-bit 位址 (0~63) ;
    // 資料計數範圍 0~64 需要 7-bit ;
    // ==================================
    localparam ADDR_WIDTH  = $clog2(DATA_DEPTH);     // 位址寬度：64 所以需要 6 bits (0~63)
    localparam COUNT_WIDTH = $clog2(DATA_DEPTH + 1); // 計數寬度：0~64 共 65 種狀態 所以需要 7 bits

    // ===============================
    // 內部儲存陣列、讀寫指標與資料計數器
    // Ring type 搭配指標回繞
    // ===============================
    reg [DATA_WIDTH-1:0] mem_ram [0:DATA_DEPTH-1]; // FIFO 儲存陣列（64 x 8-bit）
    reg [ADDR_WIDTH-1:0]  wr_ptr;                  // 寫入指標
    reg [ADDR_WIDTH-1:0]  rd_ptr;                  // 讀取指標
    reg [COUNT_WIDTH-1:0] fifo_number;             // 目前 FIFO 內有效資料筆數（0 ~ 64）

    // ============================================================
    // 寫入指標控制 (Write Pointer Control)
    // - !rst (低電位重置) : wr_ptr <= 0
    // - posedge clk 且 wr && !full :
    //     * 若 wr_ptr == DATA_DEPTH - 1，回繞歸零 (wr_ptr <= 0)
    //     * 否則遞增 (wr_ptr <= wr_ptr + 1)
    // - 其餘情況 (!wr 或 full) : wr_ptr 保持不變
    // ============================================================
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            wr_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (wr && !full) begin
            wr_ptr <= (wr_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (wr_ptr + 1'b1);
        end
    end

    // ============================================================
    // 讀取指標控制 (Read Pointer Control)
    // - !rst (低電位重置) : rd_ptr <= 0
    // - posedge clk 且 rd && !empty :
    //     * 若 rd_ptr == DATA_DEPTH - 1，回繞歸零 (rd_ptr <= 0)
    //     * 否則遞增 (rd_ptr <= rd_ptr + 1)
    // - 其餘情況 (!rd 或 empty) : rd_ptr 保持不變
    // ============================================================
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            rd_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (rd && !empty) begin
            rd_ptr <= (rd_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (rd_ptr + 1'b1);
        end
    end

    // ============================================================
    // 資料寫入記憶體 
    // posedge clk && wr && !full : store din
    // ============================================================
    always @(posedge clk) begin
        if (wr && !full) begin
            mem_ram[wr_ptr] <= din; 
        end
    end

    // ============================================================
    // FIFO Counter
    // 1. !rst              : fifo_number <= 0
    // 2. wr && !full       : fifo_number + 1'b1 (2'b10)
    // 3. rd && !empty      : fifo_number - 1'b1 (2'b01)
    // 4. (wr && !full) && (rd && !empty) : fifo_number keep (2'b11)
    // 5. 無效讀寫或皆不動作（wr && full / rd && empty / !wr && !rd）: fifo_number keep (2'b00)
    // ============================================================
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            fifo_number <= {COUNT_WIDTH{1'b0}};
        end
        else begin
            case ({wr && !full, rd && !empty})
                2'b10: fifo_number <= fifo_number + 1'b1; 
                2'b01: fifo_number <= fifo_number - 1'b1; 
                2'b11: fifo_number <= fifo_number;        
                2'b00: fifo_number <= fifo_number;        
            endcase
        end
    end

    // ============================================================
    // dout , full , empty update only at positive edge of clk or !rst
    // Both full and empty are 1 is not allowed 
    // 1. !rst : dout : 0 ; full : 0 ; empty : 1 ; 
    // 2. rd && !empty (registered read data) : dout <= mem_ram[rd_ptr]
    // 3. 2'b10 且 fifo_number != DATA_DEPTH - 1 : empty = 0 , full 維持原值
    // 4. 2'b10 且 fifo_number == DATA_DEPTH - 1 : empty = 0 , full = 1
    // 5. 2'b01 且 fifo_number != 1 : full = 0 , empty 維持原值
    // 6. 2'b01 且 fifo_number == 1 : full = 0 , empty = 1
    // 7. 2'b11 或 2'b00 : full 與 empty 維持原值
    // ============================================================
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            dout  <= {DATA_WIDTH{1'b0}};
            full  <= 1'b0;
            empty <= 1'b1;
        end
        else begin
            if (rd && !empty) begin
                dout <= mem_ram[rd_ptr];
            end

            case ({wr && !full, rd && !empty})
                2'b10: begin 
                    empty <= 1'b0;
                    if (fifo_number == DATA_DEPTH - 1)
                        full <= 1'b1;
                end
                2'b01: begin 
                    full <= 1'b0;
                    if (fifo_number == 1)
                        empty <= 1'b1;
                end
                default: ;
            endcase
        end
    end

endmodule