/*
============================================================================
Module: sync_fifo
功能說明：Synchronous Ring-Buffer FIFO (Registered dout, full, empty)
============================================================================
*/

`timescale 1ns/1ps

module sync_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DATA_DEPTH = 64
) (
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire                  wr,
    input  wire                  rd,
    input  wire [DATA_WIDTH-1:0] din,
    output reg  [DATA_WIDTH-1:0] dout,
    output reg                   full,
    output reg                   empty
);

    localparam ADDR_WIDTH = $clog2(DATA_DEPTH);

    // 儲存陣列與多一 bit 讀寫指標
    reg [DATA_WIDTH-1:0] mem_ram [0:DATA_DEPTH-1];
    reg [ADDR_WIDTH:0]   wr_ptr;
    reg [ADDR_WIDTH:0]   rd_ptr;


    wire wr_en = wr && (!full  || rd);
    wire rd_en = rd && (!empty || wr);

    wire [ADDR_WIDTH:0] wr_ptr_next = wr_en ? (wr_ptr + 1'b1) : wr_ptr;
    wire [ADDR_WIDTH:0] rd_ptr_next = rd_en ? (rd_ptr + 1'b1) : rd_ptr;

    wire empty_next = (wr_ptr_next == rd_ptr_next);
    wire full_next  = (wr_ptr_next[ADDR_WIDTH]     != rd_ptr_next[ADDR_WIDTH]) &&
                      (wr_ptr_next[ADDR_WIDTH-1:0] == rd_ptr_next[ADDR_WIDTH-1:0]);

    // 寫入記憶體
    always @(posedge clk) begin
        if (rst_n && wr_en) begin
            mem_ram[wr_ptr[ADDR_WIDTH-1:0]] <= din;
        end
    end

    // 更新讀寫指標
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wr_ptr <= {(ADDR_WIDTH+1){1'b0}};
            rd_ptr <= {(ADDR_WIDTH+1){1'b0}};
        end
        else begin
            wr_ptr <= wr_ptr_next;
            rd_ptr <= rd_ptr_next;
        end
    end

    // 更新暫存器輸出 dout、full、empty
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout  <= {DATA_WIDTH{1'b0}};
            full  <= 1'b0;
            empty <= 1'b1;
        end
        else begin
            if (rd_en) begin
                
                if (empty && wr_en)
                    dout <= din;
                else
                    dout <= mem_ram[rd_ptr[ADDR_WIDTH-1:0]];
            end
            full  <= full_next;
            empty <= empty_next;
        end
    end

endmodule