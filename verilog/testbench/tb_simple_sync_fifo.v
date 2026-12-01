`timescale 1ns/1ps

module tb_simple_sync_fifo;

    parameter DATA_WIDTH = 8;
    parameter DATA_DEPTH = 8;

    reg                   clk = 0;
    reg                   rst_n;
    reg                   wr;
    reg                   rd;
    reg  [DATA_WIDTH-1:0] din;
    wire [DATA_WIDTH-1:0] dout;
    wire                  full;
    wire                  empty;

    always #5 clk = ~clk;

    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DATA_DEPTH(DATA_DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .wr(wr),
        .rd(rd),
        .din(din),
        .dout(dout),
        .full(full),
        .empty(empty)
    );


    fifo_ref_model #(
        .DATA_WIDTH(DATA_WIDTH),
        .DATA_DEPTH(DATA_DEPTH)
    ) ref_model (
        .write(wr),
        .read(rd),
        .din(din),
        .dut_dout(dout),
        .dut_empty(empty),
        .dut_full(full)
    );

    task reset_dut;
        input integer cycles;
        begin
            @(negedge clk);
            rst_n <= 1'b0;
            wr  <= 1'b0;
            rd  <= 1'b0;
            din <= {DATA_WIDTH{1'b0}};
            ref_model.ref_reset(); // 同步重置 reference model

            repeat (cycles) @(negedge clk);
            rst_n <= 1'b1;
        end
    endtask

    task idle_cycles;
        input integer cycles;
        begin
            repeat (cycles) begin
                @(negedge clk);
                wr <= 1'b0;
                rd <= 1'b0;
            end
        end
    endtask

    task write_data;
        input [DATA_WIDTH-1:0] data_in;
        begin
            @(negedge clk);

            wr  <= 1'b1;
            rd  <= 1'b0;
            din <= data_in;
        end
    endtask

    task read_data;
        begin
            @(negedge clk);

            wr <= 1'b0;
            rd <= 1'b1;
        end
    endtask

    task write_read_data;
        input [DATA_WIDTH-1:0] data_in;
        begin
            @(negedge clk);

            wr  <= 1'b1;
            rd  <= 1'b1;
            din <= data_in;
        end
    endtask

    task write_burst;
        input integer cycles;
        input [DATA_WIDTH-1:0] start_data;
        integer k;
        begin
            for (k = 0; k < cycles; k = k + 1) begin
                write_data(start_data + k[DATA_WIDTH-1:0]);
            end
        end
    endtask

    task read_burst;
        input integer cycles;
        integer k;
        begin
            for (k = 0; k < cycles; k = k + 1) begin
                read_data();
            end
        end
    endtask

    task write_read_burst;
        input integer cycles;
        input [DATA_WIDTH-1:0] start_data;
        integer k;
        begin
            for (k = 0; k < cycles; k = k + 1) begin
                write_read_data(start_data + k[DATA_WIDTH-1:0]);
            end
        end
    endtask

    localparam [DATA_WIDTH-1:0] BASE_NUM = 8'h01;

    // 2. 獨立比對迴圈：在每個 posedge clk 之後，先 set 再 check
    always @(posedge clk) begin
        if (rst_n === 1'b1) begin
            #1; // 等待 DUT 非阻塞賦值更新完成
            ref_model.set(wr, rd, din);
            ref_model.check(dout, empty, full);
            ref_model.print_fifo() ;
        end
    end

    initial begin
        // 初始化控制訊號，避免 reset 前出現 x
        rst_n = 1'b1;
        wr  = 1'b0;
        rd  = 1'b0;
        din = {DATA_WIDTH{1'b0}};

        // reset
        reset_dut(2);

        // idle
        idle_cycles(1);

        // WW
        $display("[%0t] Write Mode******************", $time);
        write_burst(DATA_DEPTH + 2, BASE_NUM);

        // 讓最後一筆 write_data 經過一個 posedge clk 被採樣
        idle_cycles(1);

        write_read_burst(DATA_DEPTH+2 , 8'h50) ;

        // RR
        $display("[%0t] Read Mode******************", $time);
        read_burst(DATA_DEPTH + 2);

        // 讓最後一筆 read_data 經過一個 posedge clk 被採樣
        idle_cycles(1);

        // 3. 結束前印出總錯誤數
        if (ref_model.err_cnt == 0)
            $display("[PASS @ %0t] All checks passed! err_cnt=0", $time);
        else
            $display("[FAIL @ %0t] Total errors = %0d", $time, ref_model.err_cnt);

        $finish;
    end

    // initial begin
    //     $monitor("t=%0t ns | rst_n=%b wr=%b rd=%b din=0x%0h dout=0x%0h full=%b empty=%b count=%0d",
    //              $time, rst_n, wr, rd, din, dout, full, empty, dut.fifo_number);
    // end

endmodule