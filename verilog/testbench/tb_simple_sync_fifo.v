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

    // Watchdog 逾時保護，避免迴圈異常卡死
    initial begin
        #200000;
        $display("[FATAL @ %0t] Simulation timeout!", $time);
        $finish;
    end

    task reset_dut;
        input integer cycles;
        begin
            @(negedge clk);
            rst_n <= 1'b0;
            wr    <= 1'b0;
            rd    <= 1'b0;
            din   <= {DATA_WIDTH{1'b0}};
            ref_model.ref_reset();


            #1;
            ref_model.check_reset_state;

            repeat (cycles) @(negedge clk);
            rst_n <= 1'b1;
        end
    endtask

    // 在隨機延遲下觸發非同步 reset
    task async_reset_random_edge;
        input integer min_delay;
        input integer max_delay;
        input integer hold_cycles;
        integer rand_delay;
        begin
            rand_delay = $urandom_range(min_delay, max_delay);
            #(rand_delay);

            rst_n <= 1'b0;
            wr    <= 1'b0;
            rd    <= 1'b0;
            din   <= {DATA_WIDTH{1'b0}};
            ref_model.ref_reset();

            #1;
            ref_model.check_reset_state;

            repeat (hold_cycles) @(negedge clk);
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

    // 寫一筆讀一筆
    task write_then_read_burst;
        input integer cycles;
        input [DATA_WIDTH-1:0] start_data;
        integer k;
        begin
            for (k = 0; k < cycles; k = k + 1) begin
                write_data(start_data + k[DATA_WIDTH-1:0]);
                read_data();
            end
        end
    endtask

    // 讀一筆寫一筆
    task read_then_write_burst;
        input integer cycles;
        input [DATA_WIDTH-1:0] start_data;
        integer k;
        begin
            for (k = 0; k < cycles; k = k + 1) begin
                read_data();
                write_data(start_data + k[DATA_WIDTH-1:0]);
            end
        end
    endtask

    localparam [DATA_WIDTH-1:0] BASE_NUM = 8'h01;

    // 在每個 posedge clk 之後比對：rst_n==0 檢查 reset 狀態，rst_n==1 走正常 set/check
    always @(posedge clk) begin
        #1; // 等待 DUT 非阻塞賦值更新完成

        if (rst_n === 1'b0) begin
            ref_model.check_reset_state;
        end
        else if (rst_n === 1'b1) begin
            ref_model.set(wr, rd, din);
            ref_model.check(dout, empty, full);
            ref_model.print_fifo();
        end
    end

    initial begin
        // 初始化控制訊號
        rst_n = 1'b0;
        wr    = 1'b0;
        rd    = 1'b0;
        din   = {DATA_WIDTH{1'b0}};

        // 1. 初始 Reset + Idle
        reset_dut(2);
        idle_cycles(2);

        // 2. 空載 Underflow 測試（empty=1 時讀）
        $display("[%0t] TC1: Read when Empty (Underflow)******************", $time);
        read_burst(2);
        idle_cycles(1);

        // 3. 寫入至滿載並測試 Overflow（寫 DATA_DEPTH + 2 筆）
        $display("[%0t] TC2: Write Burst & Full Overflow******************", $time);
        write_burst(DATA_DEPTH + 2, BASE_NUM);
        idle_cycles(2);

        // 4. 滿載狀態下同時讀寫（wr=1, rd=1 when full=1）
        $display("[%0t] TC3: Simultaneous Write/Read when Full******************", $time);
        write_read_burst(3, 8'h20);
        idle_cycles(1);

        // 5. 寫入中/滿載中打入隨機相位非同步 Reset
        $display("[%0t] TC4: Async Reset (Random Edge)******************", $time);
        async_reset_random_edge(1, 13, 2);
        idle_cycles(1);

        // 6. 空狀態下同時讀寫 Bypass 測試（wr=1, rd=1 when empty=1）
        $display("[%0t] TC5: Simultaneous Write/Read when Empty******************", $time);
        write_read_burst(3, 8'h50);
        idle_cycles(1);

        // 7. 先累積部分資料，再測「非空狀態同時讀寫」
        $display("[%0t] TC6: Partial Fill + Simultaneous Write/Read******************", $time);
        write_burst(4, 8'h70);
        write_read_burst(5, 8'h90);
        idle_cycles(1);

        // 8. 讀出所有剩餘資料並測試 Empty Underflow
        $display("[%0t] TC7: Drain FIFO & Empty Underflow******************", $time);
        read_burst(DATA_DEPTH + 3);
        idle_cycles(2);

        // 9. 寫一筆讀一筆（Write -> Read）
        $display("[%0t] TC8: Write then Read******************", $time);
        write_then_read_burst(4, 8'hA0);
        idle_cycles(1);

        // 10. 讀一筆寫一筆（Read -> Write）：先預寫 1 筆讓首筆讀取有資料可讀
        $display("[%0t] TC9: Read then Write******************", $time);
        write_data(8'hB0);
        read_then_write_burst(4, 8'hC0);
        idle_cycles(2);

        // 11. 結束前印出總錯誤數
        if (ref_model.err_cnt == 0)
            $display("[PASS @ %0t] All testcases passed! err_cnt=0", $time);
        else
            $display("[FAIL @ %0t] Total errors = %0d", $time, ref_model.err_cnt);

        $finish;
    end

endmodule