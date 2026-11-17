`timescale 1ns/1ps

module syn_fifo #(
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

    // 計算 clogb2 的函數 
    function integer clogb2;
        input [31:0] data;
        integer i;
        begin
            clogb2 = 0;
            for (i = 0; data > 0; i = i + 1) begin
                data = data >> 1;
                clogb2 = i;
            end
        end
    endfunction

    // 區域參數
    localparam ADDR_WIDTH = clogb2(DATA_DEPTH-1);
    localparam COUNT_WIDTH = clogb2(DATA_DEPTH);

    // 記憶體陣列
    reg [DATA_WIDTH-1:0] mem_ram [0:DATA_DEPTH-1];

    // 讀寫指標與計數器
    reg [ADDR_WIDTH-1:0]  r_wr_ptr;
    reg [ADDR_WIDTH-1:0]  r_rd_ptr;
    reg [COUNT_WIDTH:0]   r_fifo_number;

    // 1. 寫入指標 (Write Pointer)
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_wr_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (wr && !full) begin
            r_wr_ptr <= (r_wr_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (r_wr_ptr + 1'b1);
        end
    end

    // 2. 讀取指標 (Read Pointer)
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_rd_ptr <= {ADDR_WIDTH{1'b0}};
        end
        else if (rd && !empty) begin
            r_rd_ptr <= (r_rd_ptr == DATA_DEPTH - 1) ? {ADDR_WIDTH{1'b0}} : (r_rd_ptr + 1'b1);
        end
    end

    // 3. 資料寫入記憶體
    always @(posedge clk) begin
        if (wr && !full) begin
            mem_ram[r_wr_ptr] <= din;
        end
    end

    // 4. FIFO 內部資料計數器
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            r_fifo_number <= {(COUNT_WIDTH+1){1'b0}};
        end
        else begin
            case ({wr && !full, rd && !empty})
                2'b10:   r_fifo_number <= r_fifo_number + 1'b1; // 僅寫入
                2'b01:   r_fifo_number <= r_fifo_number - 1'b1; // 僅讀取
                default: r_fifo_number <= r_fifo_number;        // 同時讀寫或皆無
            endcase
        end
    end

    // 5. 輸出更新：dout, full, empty 全部改為時脈上升緣同步更新
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            dout  <= {DATA_WIDTH{1'b0}};
            full  <= 1'b0;
            empty <= 1'b1; // 重置時 FIFO 為空
        end
        else begin
            // 讀取資料更新
            if (rd && !empty) begin
                dout <= mem_ram[r_rd_ptr];
            end

            // 狀態旗標更新 (依據下一個周期的 r_fifo_number 預先計算或直接反應)
            // 為了確保在 clk 上昇緣同步更新，這裡根據當前控制邏輯預判下個狀態
            case ({wr && !full, rd && !empty})
                2'b10: begin // 僅寫入
                    empty <= 1'b0;
                    if (r_fifo_number == DATA_DEPTH - 1)
                        full <= 1'b1;
                end
                2'b01: begin // 僅讀取
                    full <= 1'b0;
                    if (r_fifo_number == 1)
                        empty <= 1'b1;
                end
                default: begin
                    // 同時讀寫或無動作，旗標保持不變
                end
            endcase
        end
    end

endmodule