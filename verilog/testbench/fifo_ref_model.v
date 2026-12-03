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

    localparam PTR_WIDTH = (DATA_DEPTH > 1) ? $clog2(DATA_DEPTH) : 1;
    localparam CNT_WIDTH = $clog2(DATA_DEPTH + 1);

    reg [DATA_WIDTH-1:0] fifo_buf [0:DATA_DEPTH-1];
    reg [PTR_WIDTH-1:0]  wr_ptr;
    reg [PTR_WIDTH-1:0]  rd_ptr;
    reg [CNT_WIDTH-1:0]  fifo_cnt;

    reg [DATA_WIDTH-1:0] ref_dout;
    reg                  ref_empty;
    reg                  ref_full;
    integer              err_cnt;

    task push;
        input [DATA_WIDTH-1:0] data_in;
        begin
            fifo_buf[wr_ptr] = data_in;
            if (wr_ptr == DATA_DEPTH - 1)
                wr_ptr = {PTR_WIDTH{1'b0}};
            else
                wr_ptr = wr_ptr + {{(PTR_WIDTH-1){1'b0}}, 1'b1};

            fifo_cnt = fifo_cnt + {{(CNT_WIDTH-1){1'b0}}, 1'b1};
        end
    endtask

    task pop;
        output [DATA_WIDTH-1:0] data_out;
        begin
            data_out = fifo_buf[rd_ptr];
            if (rd_ptr == DATA_DEPTH - 1)
                rd_ptr = {PTR_WIDTH{1'b0}};
            else
                rd_ptr = rd_ptr + {{(PTR_WIDTH-1){1'b0}}, 1'b1};

            fifo_cnt = fifo_cnt - {{(CNT_WIDTH-1){1'b0}}, 1'b1};
        end
    endtask

    task ref_reset;
        integer i;
        begin
            for (i = 0; i < DATA_DEPTH; i = i + 1) begin
                fifo_buf[i] = {DATA_WIDTH{1'b0}};
            end
            wr_ptr    = {PTR_WIDTH{1'b0}};
            rd_ptr    = {PTR_WIDTH{1'b0}};
            fifo_cnt  = {CNT_WIDTH{1'b0}};
            ref_dout  = {DATA_WIDTH{1'b0}};
            ref_empty = 1'b1;
            ref_full  = 1'b0;
            err_cnt   = 0;
        end
    endtask

    // 1. 依真值表更新 Reference Model 狀態
    task set;
        input                  in_write;
        input                  in_read;
        input [DATA_WIDTH-1:0] in_din;

        reg [DATA_WIDTH-1:0] popped_data;
        begin
            // rd=0, wr=0: Keep all
            if (!in_read && !in_write) begin
                // keep ref_dout, ref_empty, ref_full
            end
            // rd=0, wr=1
            else if (!in_read && in_write) begin
                if (fifo_cnt == DATA_DEPTH) begin
                    // full=1 -> Skip din, empty=0, full=1, dout=Keep
                    ref_empty = 1'b0;
                    ref_full  = 1'b1;
                end
                else begin
                    // full=0 -> store din, empty=0, full=(1 if full else 0), dout=Keep
                    push(in_din);
                    ref_empty = 1'b0;
                    ref_full  = (fifo_cnt == DATA_DEPTH);
                end
            end
            // rd=1, wr=0
            else if (in_read && !in_write) begin
                if (fifo_cnt == 0) begin
                    // empty=1 -> Keep early din, empty=1, full=0
                    ref_empty = 1'b1;
                    ref_full  = 1'b0;
                end
                else begin
                    // empty=0 -> Remove Din early, Dout(next)=popped data, full=0
                    pop(popped_data);
                    ref_dout  = popped_data;
                    ref_empty = (fifo_cnt == 0);
                    ref_full  = 1'b0;
                end
            end
            // rd=1, wr=1
            else if (in_read && in_write) begin
                if (fifo_cnt == 0) begin
                    // 空狀態同時讀寫：依先前 bypass 行為，dout=in_din，維持 empty=1, full=0
                    ref_dout  = in_din;
                    ref_empty = 1'b1;
                    ref_full  = 1'b0;
                end
                else if (fifo_cnt < DATA_DEPTH) begin
                    // full=0 -> Remove Din early + store din; empty/full Keep
                    pop(popped_data);
                    push(in_din);
                    ref_dout = popped_data;
                end
                else begin
                    // 若滿載時仍同時讀寫，依表 full=0 假設走 pop+push
                    pop(popped_data);
                    push(in_din);
                    ref_dout  = popped_data;
                    ref_empty = 1'b0;
                    ref_full  = (fifo_cnt == DATA_DEPTH);
                end
            end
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
            $display("[FIFO PRINT @ %0t] REF: dout=%h, empty=%b, full=%b | DUT: dout=%h, empty=%b, full=%b",
                     $time,
                     ref_dout, ref_empty, ref_full,
                     dut_dout, dut_empty, dut_full);
        end
    endtask


    // 4. 檢查 Reset 狀態
    task check_reset_state;
        begin
            if ((dut_empty !== 1'b1) || (dut_full !== 1'b0)) begin
                $display("[ERR @ %0t] Reset mismatch! empty=%b (exp 1), full=%b (exp 0), dout=0x%0h",
                         $time, dut_empty, dut_full, dut_dout);
                err_cnt = err_cnt + 1;
            end
            else begin
                $display("[FIFO PRINT @ %0t] Reset match! empty=%b (exp 1), full=%b (exp 0), dout=0x%0h",
                         $time, dut_empty, dut_full, dut_dout);
            end
        end
    endtask


endmodule