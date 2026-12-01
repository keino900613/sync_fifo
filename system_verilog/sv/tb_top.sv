`timescale 1ns/1ps
module tb_top;
    import fifo_pkg::*;
    localparam int DATA_DEPTH = 64;

    bit clk;

    initial begin
        clk = 1'b0;
        forever #5ns clk = ~clk;
    end

    fifo_if top_io(clk);

    sync_fifo #(
        .DATA_WIDTH (8),
        .DATA_DEPTH (DATA_DEPTH)
    ) dut (
        .clk   (top_io.clk),
        .rst_n (top_io.rst_n),
        .wr    (top_io.wr),
        .rd    (top_io.rd),
        .din   (top_io.din),
        .dout  (top_io.dout),
        .full  (top_io.full),
        .empty (top_io.empty)
    );

    fifo_env env;

    initial begin
        env = new(top_io.TB, 1000);

        // 初始 Reset
        top_io.rst_n = 1'b0;
        top_io.wr    = 1'b0;
        top_io.rd    = 1'b0;
        top_io.din   = 8'h00;

        repeat (4) @(posedge clk);
        top_io.rst_n = 1'b1;
        env.scb.apply_reset();

        env.run();

        // 等待所有交易發送完畢並讓管線排空
        wait (env.gen2drv.num() == 0);
        repeat (DATA_DEPTH + 10) @(posedge clk);
        
        env.scb.report();
        if (env.scb.err_cnt == 0)
            $display("TEST PASSED!");
        else
            $display("TEST FAILED!");

        $finish;
    end
endmodule