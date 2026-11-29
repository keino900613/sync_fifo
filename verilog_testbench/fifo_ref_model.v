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
    reg  [ADDR_WIDTH-1:0] ref_wr_ptr;
    reg  [ADDR_WIDTH-1:0] ref_rd_ptr;
    reg  [DATA_WIDTH-1:0] ref_dout;
    reg                   ref_empty;
    reg                   ref_full;
    integer               ref_fifo_number;
    integer               err_cnt;

    task ref_reset;
        integer i;
        begin
            for (i = 0; i < DATA_DEPTH; i = i + 1) begin
                ref_mem[i] = {DATA_WIDTH{1'b0}};
            end
            ref_wr_ptr      = {ADDR_WIDTH{1'b0}};
            ref_rd_ptr      = {ADDR_WIDTH{1'b0}};
            ref_fifo_number = 0;
            ref_dout        = {DATA_WIDTH{1'b0}};
            ref_empty       = 1'b1;
            ref_full        = 1'b0;
            err_cnt         = 0;
        end
    endtask

    // 1. 更新 Reference Model 狀態（記憶體、讀寫指標、元素數量與預期旗標）
    task set;
        input                  in_write;
        input                  in_read;
        input [DATA_WIDTH-1:0] in_din;

        reg do_write;
        reg do_read;
        begin
            do_write = in_write && !ref_full;
            do_read  = in_read  && !ref_empty;

            // Read
            if (do_read) begin
                ref_dout   = ref_mem[ref_rd_ptr];
                ref_rd_ptr = (ref_rd_ptr + 1'b1) % DATA_DEPTH;
            end

            // Write
            if (do_write) begin
                ref_mem[ref_wr_ptr] = in_din;
                ref_wr_ptr          = (ref_wr_ptr + 1'b1) % DATA_DEPTH;
            end

            // Update ref_fifo_number
            case ({do_write, do_read})
                2'b10:   ref_fifo_number = ref_fifo_number + 1;
                2'b01:   ref_fifo_number = ref_fifo_number - 1;
                default: ref_fifo_number = ref_fifo_number;
            endcase

            // Update expected empty and full
            ref_empty = (ref_fifo_number == 0);
            ref_full  = (ref_fifo_number == DATA_DEPTH);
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
            $display("[FIFO PRINT @ %0t] REF: dout=%h, empty=%b, full=%b (cnt=%0d) | DUT: dout=%h, empty=%b, full=%b",
                     $time,
                     ref_dout, ref_empty, ref_full, ref_fifo_number,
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

            $display("[FIFO %s @ %0t] REF: dout=%h, empty=%b, full=%b (cnt=%0d) | DUT: dout=%h, empty=%b, full=%b",
                     (mismatch ? "FAIL" : "OK  "),
                     $time,
                     ref_dout, ref_empty, ref_full, ref_fifo_number,
                     in_dut_dout, in_dut_empty, in_dut_full);
        end
    endtask

endmodule