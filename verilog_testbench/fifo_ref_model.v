module fifo_ref_model #(
    parameter DATA_WIDTH = 8,
    parameter DATA_DEPTH = 64
)(
    input  wire                  write,
    input  wire                  read,
    input  wire [DATA_WIDTH-1:0] din,
    input  wire [DATA_WIDTH-1:0] dut_dout,
    input  wire                  dut_empty,
    input  wire                  dut_full
);

    localparam ADDR_WIDTH = (DATA_DEPTH > 1) ? $clog2(DATA_DEPTH) : 1;

    reg  [DATA_WIDTH-1:0] ref_mem [0:DATA_DEPTH-1];
    reg  [ADDR_WIDTH:0]   ref_wr_ptr;
    reg  [ADDR_WIDTH:0]   ref_rd_ptr;
    reg  [DATA_WIDTH-1:0] ref_dout;
    reg                   ref_empty;
    reg                   ref_full;
    integer               err_cnt;

    function [ADDR_WIDTH:0] inc_ptr;
        input [ADDR_WIDTH:0] ptr;
        begin
            if ((1 << ADDR_WIDTH) == DATA_DEPTH) begin
                inc_ptr = ptr + {{ADDR_WIDTH{1'b0}}, 1'b1};
            end else begin
                inc_ptr = (ptr + {{ADDR_WIDTH{1'b0}}, 1'b1}) % (2 * DATA_DEPTH);
            end
        end
    endfunction

    task update_flags;
        begin
            ref_empty = (ref_wr_ptr == ref_rd_ptr);
            ref_full  = (ref_wr_ptr[ADDR_WIDTH] != ref_rd_ptr[ADDR_WIDTH]) &&
                        (ref_wr_ptr[ADDR_WIDTH-1:0] == ref_rd_ptr[ADDR_WIDTH-1:0]);
        end
    endtask

    task ref_reset;
        integer i;
        begin
            for (i = 0; i < DATA_DEPTH; i = i + 1) begin
                ref_mem[i] = {DATA_WIDTH{1'b0}};
            end
            ref_wr_ptr = {(ADDR_WIDTH+1){1'b0}};
            ref_rd_ptr = {(ADDR_WIDTH+1){1'b0}};
            ref_dout   = {DATA_WIDTH{1'b0}};
            err_cnt    = 0;
            update_flags();
        end
    endtask

    // 1. 更新 Reference Model 狀態（支援 full 時同時讀寫、empty 時同時讀寫 bypass）
    task set;
        input                  in_write;
        input                  in_read;
        input [DATA_WIDTH-1:0] in_din;

        reg wr_en;
        reg rd_en;
        begin
            wr_en = in_write && (!ref_full  || in_read);
            rd_en = in_read  && (!ref_empty || in_write);

            // Read
            if (rd_en) begin
                if (ref_empty && wr_en)
                    ref_dout = in_din;
                else
                    ref_dout = ref_mem[ref_rd_ptr[ADDR_WIDTH-1:0]];
                ref_rd_ptr = inc_ptr(ref_rd_ptr);
            end

            // Write
            if (wr_en) begin
                ref_mem[ref_wr_ptr[ADDR_WIDTH-1:0]] = in_din;
                ref_wr_ptr                            = inc_ptr(ref_wr_ptr);
            end

            // Update expected empty and full using extra MSB wrap bit
            update_flags();
        end
    endtask

    // 2. 比對 DUT 的 dout、empty、full 是否符合 Reference Model
    task check;
        input [DATA_WIDTH-1:0] in_dut_dout;
        input                  in_dut_empty;
        input                  in_dut_full;
        begin
            if (in_dut_dout !== ref_dout) begin
                err_cnt = err_cnt + 1;
                $display("[CHECK FAIL @ %0t] dout mismatch! expected=%h, actual=%h",
                         $time, ref_dout, in_dut_dout);
            end
            if (in_dut_empty !== ref_empty) begin
                err_cnt = err_cnt + 1;
                $display("[CHECK FAIL @ %0t] empty mismatch! expected=%b, actual=%b",
                         $time, ref_empty, in_dut_empty);
            end
            if (in_dut_full !== ref_full) begin
                err_cnt = err_cnt + 1;
                $display("[CHECK FAIL @ %0t] full mismatch! expected=%b, actual=%b",
                         $time, ref_full, in_dut_full);
            end
        end
    endtask

    // 3. 印出目前 Reference Model（與 DUT）的 dout、empty、full 狀態
    task print_fifo;
        begin
            $display("[FIFO PRINT @ %0t] REF: dout=%h, empty=%b, full=%b (wr_ptr=%h, rd_ptr=%h) | DUT: dout=%h, empty=%b, full=%b",
                     $time,
                     ref_dout, ref_empty, ref_full, ref_wr_ptr, ref_rd_ptr,
                     dut_dout, dut_empty, dut_full);
        end
    endtask

    // 2 & 3. 比對 DUT 狀態並印出 Reference Model 與 DUT 的詳細資訊
    task check_print_fifo;
        input [DATA_WIDTH-1:0] in_dut_dout;
        input                  in_dut_empty;
        input                  in_dut_full;
        reg                    mismatch;
        begin
            mismatch = 1'b0;

            if (in_dut_dout !== ref_dout) begin
                err_cnt  = err_cnt + 1;
                mismatch = 1'b1;
                $display("[CHECK FAIL @ %0t] dout mismatch! expected=%h, actual=%h",
                         $time, ref_dout, in_dut_dout);
            end
            if (in_dut_empty !== ref_empty) begin
                err_cnt  = err_cnt + 1;
                mismatch = 1'b1;
                $display("[CHECK FAIL @ %0t] empty mismatch! expected=%b, actual=%b",
                         $time, ref_empty, in_dut_empty);
            end
            if (in_dut_full !== ref_full) begin
                err_cnt  = err_cnt + 1;
                mismatch = 1'b1;
                $display("[CHECK FAIL @ %0t] full mismatch! expected=%b, actual=%b",
                         $time, ref_full, in_dut_full);
            end

            $display("[FIFO %s @ %0t] REF: dout=%h, empty=%b, full=%b (wr_ptr=%h, rd_ptr=%h) | DUT: dout=%h, empty=%b, full=%b",
                     (mismatch ? "FAIL" : "OK  "),
                     $time,
                     ref_dout, ref_empty, ref_full, ref_wr_ptr, ref_rd_ptr,
                     in_dut_dout, in_dut_empty, in_dut_full);
        end
    endtask

endmodule