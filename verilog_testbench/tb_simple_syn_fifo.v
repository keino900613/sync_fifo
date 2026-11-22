`timescale 1ns/1ps

module tb_simple_syn_fifo;

    parameter DATA_WIDTH = 8;
    parameter DATA_DEPTH = 8; 

    reg                   clk = 0;
    reg                   rst;
    reg                   wr;
    reg                   rd;
    reg  [DATA_WIDTH-1:0] din;
    wire [DATA_WIDTH-1:0] dout;
    wire                  full;
    wire                  empty;

    always #5 clk = ~clk; // 100MHz

    syn_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DATA_DEPTH(DATA_DEPTH)
    ) dut (
        .clk(clk), .rst(rst),
        .wr(wr), .rd(rd),
        .din(din), .dout(dout),
        .full(full), .empty(empty)
    );

    integer i;

    initial begin

        // 重置
        rst = 0 ; 
        wr = 0 ;
        rd = 0 ; 
        din = 0 ;
        #22;
        rst = 1;

        // 連續寫入（多寫 2 筆測 full 保護）
        $display("[%0t] Write Mode******************",$time) ;
        for (i = 0; i < DATA_DEPTH + 2; i = i + 1) begin
            @(negedge clk);
            wr = 1;
            din = 8'hA1 + i[7:0];
        end
        @(negedge clk);
        wr = 0;

        // 同時讀寫幾拍
        $display("[%0t] Write Read Mode******************",$time) ;
        for (i = 0; i < 3; i = i + 1) begin
            @(negedge clk);
            wr = 1; rd = 1;
            din = 8'h50 + i[7:0];
        end
        @(negedge clk);
        wr = 0; rd = 0;



        // 連續讀出（多讀 2 筆測 empty 保護）
        $display("[%0t] Read Mode******************",$time) ;
        for (i = 0; i < DATA_DEPTH + 2; i = i + 1) begin
            @(negedge clk);
            rd = 1;
        end
        @(negedge clk);
        rd = 0;


        // 同時讀寫幾拍
        $display("[%0t] Write Read Mode******************",$time) ;
        for (i = 0; i < 3; i = i + 1) begin
            @(negedge clk);
            wr = 1; rd = 1;
            din = 8'h50 + i[7:0];
        end
        @(negedge clk);
        wr = 0; rd = 0;

        #30;
        $finish;
    end

    initial begin
        $monitor("t=%0t ns | rst=%b wr=%b rd=%b din=0x%0h dout=0x%0h full=%b empty=%b count=%0d",
                $time, rst, wr, rd, din, dout, full, empty, dut.r_fifo_number);
    end


endmodule