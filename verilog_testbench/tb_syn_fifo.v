`timescale 1ns/1ps

module tb_syn_fifo;

    // 參數設定（使用較小深度方便完整測試 full/empty 與 wrap-around，也可改回 64）
    localparam DATA_WIDTH = 8;
    localparam DATA_DEPTH = 8;
    localparam CLK_PERIOD = 10; // 100MHz

    // DUT 訊號
    reg                   clk;
    reg                   rst;
    reg                   wr;
    reg                   rd;
    reg  [DATA_WIDTH-1:0] din;
    wire [DATA_WIDTH-1:0] dout;
    wire                  full;
    wire                  empty;

    // 行為級參考模型（FIFO Queue）與錯誤計數
    reg  [DATA_WIDTH-1:0] ref_queue [0:1023];
    integer               wr_idx;
    integer               rd_idx;
    integer               ref_count;
    integer               err_cnt;

    // 延遲一拍對齊同步輸出的 dout
    reg                   rd_valid_d1;
    reg  [DATA_WIDTH-1:0] exp_dout_d1;
    reg                   has_exp_d1;

    // 例化待測模組 (DUT)
    syn_fifo #(
        .DATA_WIDTH (DATA_WIDTH),
        .DATA_DEPTH (DATA_DEPTH)
    ) dut (
        .clk   (clk),
        .rst   (rst),
        .wr    (wr),
        .rd    (rd),
        .din   (din),
        .dout  (dout),
        .full  (full),
        .empty (empty)
    );

    // 時脈產生器 (100MHz)
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // 重置參考模型狀態
    task reset_ref_model;
        begin
            wr_idx      = 0;
            rd_idx      = 0;
            ref_count   = 0;
            rd_valid_d1 = 1'b0;
            exp_dout_d1 = {DATA_WIDTH{1'b0}};
            has_exp_d1  = 1'b0;
        end
    endtask

    // 執行單筆寫入
    task do_write(input [DATA_WIDTH-1:0] data);
        begin
            @(negedge clk);
            wr  = 1'b1;
            rd  = 1'b0;
            din = data;
            @(posedge clk);
            #1;
            if (!full) begin
                ref_queue[wr_idx] = data;
                wr_idx = wr_idx + 1;
                ref_count = ref_count + 1;
            end
            @(negedge clk);
            wr = 1'b0;
        end
    endtask

    // 執行單筆讀取
    task do_read;
        begin
            @(negedge clk);
            wr = 1'b0;
            rd = 1'b1;
            @(posedge clk);
            #1;
            @(negedge clk);
            rd = 1'b0;
        end
    endtask

    // 自動比對：在每個 clk posedge 後檢查同步輸出的 dout 與旗標
    always @(posedge clk) begin
        if (!rst) begin
            rd_valid_d1 <= 1'b0;
            has_exp_d1  <= 1'b0;
        end
        else begin
            // 檢查上一拍有效讀取所產生的 dout
            if (rd_valid_d1 && has_exp_d1) begin
                #1;
                if (dout !== exp_dout_d1) begin
                    $display("[ERROR] t=%0t ns | dout mismatch! got=0x%0h, expected=0x%0h",
                             $time, dout, exp_dout_d1);
                    err_cnt = err_cnt + 1;
                end
            end

            // 登記本拍是否發生合法讀取，下一拍 dout 將更新
            if (rd && !empty && ref_count > 0) begin
                rd_valid_d1 <= 1'b1;
                exp_dout_d1 <= ref_queue[rd_idx];
                has_exp_d1  <= 1'b1;
                rd_idx       = rd_idx + 1;
                ref_count    = ref_count - 1;
            end
            else begin
                rd_valid_d1 <= 1'b0;
                has_exp_d1  <= 1'b0;
            end
        end
    end

    // 檢查 full / empty 旗標一致性
    always @(posedge clk) begin
        if (rst) begin
            #1;
            if ((ref_count == DATA_DEPTH) && (full !== 1'b1)) begin
                $display("[ERROR] t=%0t ns | Expected full=1 when count=%0d, got full=%b",
                         $time, ref_count, full);
                err_cnt = err_cnt + 1;
            end
            if ((ref_count == 0) && (empty !== 1'b1)) begin
                $display("[ERROR] t=%0t ns | Expected empty=1 when count=0, got empty=%b",
                         $time, empty);
                err_cnt = err_cnt + 1;
            end
        end
    end

    // 主測試流程
    integer i;
    integer rand_val;
    reg [DATA_WIDTH-1:0] rand_data;

    initial begin
        // 初始化訊號
        rst     = 1'b0;
        wr      = 1'b0;
        rd      = 1'b0;
        din     = {DATA_WIDTH{1'b0}};
        err_cnt = 0;
        reset_ref_model();

        // 1. 重置測試
        $display("=== [Test 1] Reset Test ===");
        #(CLK_PERIOD * 2);
        #1;
        if (empty !== 1'b1 || full !== 1'b0 || dout !== {DATA_WIDTH{1'b0}}) begin
            $display("[ERROR] Reset state incorrect: empty=%b, full=%b, dout=0x%0h", empty, full, dout);
            err_cnt = err_cnt + 1;
        end

        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);

        // 2. 欠讀測試（空 FIFO 下嘗試讀取）
        $display("=== [Test 2] Underflow / Empty Read Test ===");
        do_read();
        do_read();

        // 3. 寫滿與溢寫測試（寫入 DATA_DEPTH + 2 筆，多出的應被忽略）
        $display("=== [Test 3] Fill to Full & Overflow Protection Test ===");
        for (i = 0; i < DATA_DEPTH + 2; i = i + 1) begin
            do_write(8'h10 + i[7:0]);
        end

        // 4. 全部讀出並驗證 FIFO 順序
        $display("=== [Test 4] Drain All & Check FIFO Order ===");
        for (i = 0; i < DATA_DEPTH + 2; i = i + 1) begin
            do_read();
        end
        #(CLK_PERIOD * 2);

        // 5. 同時讀寫測試 (Simultaneous Read & Write)
        $display("=== [Test 5] Simultaneous Read & Write Test ===");
        for (i = 0; i < 4; i = i + 1) begin
            do_write(8'hA0 + i[7:0]);
        end

        for (i = 0; i < 6; i = i + 1) begin
            @(negedge clk);
            wr  = 1'b1;
            rd  = 1'b1;
            din = 8'hB0 + i[7:0];
            @(posedge clk);
            #1;
            if (!full) begin
                ref_queue[wr_idx] = din;
                wr_idx = wr_idx + 1;
                ref_count = ref_count + 1;
            end
        end

        @(negedge clk);
        wr = 1'b0;
        rd = 1'b0;

        // 清空剩餘資料
        while (ref_count > 0) begin
            do_read();
        end
        #(CLK_PERIOD * 2);

        // 6. 隨機壓力測試（含指標多次環繞）
        $display("=== [Test 6] Randomized Stress & Wrap-Around Test ===");
        rand_val = 32'h2026_1120;
        for (i = 0; i < 200; i = i + 1) begin
            rand_val = $random(rand_val);
            rand_data = rand_val[DATA_WIDTH-1:0];

            @(negedge clk);
            wr  = rand_val[1];
            rd  = rand_val[2];
            din = rand_data;

            @(posedge clk);
            #1;
            if (wr && !full) begin
                ref_queue[wr_idx] = din;
                wr_idx = wr_idx + 1;
                ref_count = ref_count + 1;
            end
        end

        @(negedge clk);
        wr = 1'b0;
        rd = 1'b0;

        // 把剩餘資料讀完
        while (ref_count > 0) begin
            do_read();
        end
        #(CLK_PERIOD * 3);

        // 7. 測試中途非同步重置
        $display("=== [Test 7] Mid-Operation Async Reset Test ===");
        for (i = 0; i < 3; i = i + 1) begin
            do_write(8'hC0 + i[7:0]);
        end
        #3;
        rst = 1'b0;
        reset_ref_model();
        #(CLK_PERIOD * 2);
        rst = 1'b1;
        #(CLK_PERIOD * 2);

        // 輸出最終結果
        $display("==========================================");
        if (err_cnt == 0)
            $display("TEST PASSED! Total errors: %0d", err_cnt);
        else
            $display("TEST FAILED! Total errors: %0d", err_cnt);
        $display("==========================================");
        $finish;
    end

    // 波形輸出（支援 Icarus Verilog / GTKWave 與主流模擬器）
    initial begin
        $dumpfile("tb_syn_fifo.vcd");
        $dumpvars(0, tb_syn_fifo);
    end

endmodule