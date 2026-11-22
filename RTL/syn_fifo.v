`timescale 1ns/1ps

// ============================================================================
// Module: syn_fifo
// 功能說明：同步 Ring-type FIFO，支援參數化資料寬度與深度。
// 規格對應重點：
//   1. 腳位：輸入 din[7:0], rd, wr, rst, clk；輸出 dout[7:0], full, empty
//   2. 架構：Depth = 64, Width = 8, Ring buffer 循環定址
//   3. 時序：dout, full, empty 僅在 clk 上昇緣或 rst 為低電位 (0) 時更新
//   4. 旗標：full 與 empty 互斥（不可同時為 1），重置時 empty=1, full=0
// ============================================================================
module syn_fifo #(
    parameter DATA_WIDTH = 8,   // [規格 1] 資料寬度預設 8 bits (din[7:0], dout[7:0])
    parameter DATA_DEPTH = 64   // [規格 1] FIFO 深度預設 64 筆
) (
    input  wire                  clk,   // 時脈訊號（正緣觸發）
    input  wire                  rst,   // 非同步重置訊號（低電位有效：rst == 0 時重置）
    input  wire                  wr,    // 寫入致能訊號（高電位有效）
    input  wire                  rd,    // 讀取致能訊號（高電位有效）
    input  wire [DATA_WIDTH-1:0] din,   // 寫入資料匯流排 [7:0]
    output reg  [DATA_WIDTH-1:0] dout,  // 讀出資料匯流排 [7:0]
    output reg                   full,  // 滿載旗標（1 表示 FIFO 已滿，不可再寫入）
    output reg                   empty  // 空載旗標（1 表示 FIFO 為空，不可再讀取）
);

    // ------------------------------------------------------------------------
    // 區域參數與位元寬度計算
    // [規格 1] Depth = 64 需要 6-bit 位址 (0~63)；資料計數範圍 0~64 需要 7-bit
    // ------------------------------------------------------------------------
    localparam ADDR_WIDTH  = $clog2(DATA_DEPTH);     // 位址寬度：64 -> 6 bits (0~63)
    localparam COUNT_WIDTH = $clog2(DATA_DEPTH + 1); // 計數寬度：0~64 共 65 種狀態 -> 7 bits

    // ------------------------------------------------------------------------
    // 內部儲存陣列、讀寫指標與資料計數器
    // [規格 1] Ring type 搭配指標回繞 (Wrap-around) 實現環狀緩衝區
    // ------------------------------------------------------------------------
    reg [DATA_WIDTH-1:0] mem_ram [0:DATA_DEPTH-1]; // FIFO 儲存陣列（64 x 8-bit）
    reg [ADDR_WIDTH-1:0]  r_wr_ptr;                // 寫入指標（指向下一個可寫入位址）
    reg [ADDR_WIDTH-1:0]  r_rd_ptr;                // 讀取指標（指向下一個可讀取位址）
    reg [COUNT_WIDTH-1:0] r_fifo_number;           // 目前 FIFO 內有效資料筆數（0 ~ 64）

    // ------------------------------------------------------------------------
    // 1. 寫入指標控制 (Write Pointer)
    // [規格 2] rst=0 時歸零；clk 上昇緣且 (wr=1 且 full=0) 時遞增，達 63 回繞至 0
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_wr_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (wr && !full) begin
            // 若已到最末位址 (DATA_DEPTH-1)，下一個週期回到 0（Ring 循環）
            r_wr_ptr <= (r_wr_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (r_wr_ptr + 1'b1);
        end
        // 若 full=1 或 wr=0：指標保持不變（對應真值表 Skip din / Keep）
    end

    // ------------------------------------------------------------------------
    // 2. 讀取指標控制 (Read Pointer)
    // [規格 2] rst=0 時歸零；clk 上昇緣且 (rd=1 且 empty=0) 時遞增，達 63 回繞至 0
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_rd_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (rd && !empty) begin
            // 若已到最末位址 (DATA_DEPTH-1)，下一個週期回到 0（Ring 循環）
            r_rd_ptr <= (r_rd_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (r_rd_ptr + 1'b1);
        end
        // 若 empty=1 或 rd=0：指標保持不變（對應真值表 Keep）
    end

    // ------------------------------------------------------------------------
    // 3. 資料寫入記憶體 (RAM Write)
    // [規格 1, 2] 僅在 clk 上昇緣且允許寫入 (wr && !full) 時將 din 存入 mem_ram
    // ------------------------------------------------------------------------
    always @(posedge clk) begin
        if (wr && !full) begin
            mem_ram[r_wr_ptr] <= din; // 對應真值表 store din
        end
        // 若 full=1（即使 wr=1）：不寫入（對應真值表 Skip din，防止覆蓋未讀資料）
    end

    // ------------------------------------------------------------------------
    // 4. FIFO 有效資料計數器 (Occupancy Counter)
    // [規格 1, 2, 3] 追蹤 FIFO 內有效資料數 (0~64)，作為旗標判斷與驗證比對依據
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_fifo_number <= {COUNT_WIDTH{1'b0}}; // 重置時有效資料數為 0
        end
        else begin
            case ({wr && !full, rd && !empty})
                2'b10:   r_fifo_number <= r_fifo_number + 1'b1; // 僅有效寫入：資料數 +1
                2'b01:   r_fifo_number <= r_fifo_number - 1'b1; // 僅有效讀取：資料數 -1
                default: r_fifo_number <= r_fifo_number;        // 同時有效讀寫(+1-1抵消)或無動作：數量不變
            endcase
        end
    end

    // ------------------------------------------------------------------------
    // 5. 輸出與狀態旗標更新 (dout, full, empty)
    // [規格 2] dout, full, empty 僅於 posedge clk 或 negedge rst 更新
    // [規格 3] 確保 full 與 empty 互斥（不會同時為 1）
    // ------------------------------------------------------------------------
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            // [規格 2, 3] rst 為低電位時：dout 歸零、empty=1、full=0
            dout  <= {DATA_WIDTH{1'b0}};
            full  <= 1'b0;
            empty <= 1'b1;
        end
        else begin
            // [規格 2] 有效讀取時，於 clk 上昇緣將 r_rd_ptr 所指資料送至 dout
            if (rd && !empty) begin
                dout <= mem_ram[r_rd_ptr];
            end
            // 若 rd=0 或 empty=1：dout 保持原值（對應真值表 Keep）

            // [規格 2, 3] 依有效讀寫動作更新 full 與 empty（維持互斥與同步更新）
            case ({wr && !full, rd && !empty})
                2'b10: begin // 僅寫入：FIFO 至少有 1 筆資料，故 empty 必為 0
                    empty <= 1'b0;
                    // 若寫入前已有 DATA_DEPTH-1 (63) 筆，寫入後達 64 筆即變滿
                    if (r_fifo_number == DATA_DEPTH - 1)
                        full <= 1'b1;
                end
                2'b01: begin // 僅讀取：FIFO 至少空出 1 格，故 full 必為 0
                    full <= 1'b0;
                    // 若讀取前只剩 1 筆，讀出後變為 0 筆即變空
                    if (r_fifo_number == 1)
                        empty <= 1'b1;
                end
                default: begin
                    // 同時有效讀寫或皆無有效動作：資料總數不變，full / empty 維持原狀態
                end
            endcase
        end
    end

endmodule