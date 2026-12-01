class fifo_scoreboard;
    localparam int DATA_DEPTH = 64;

    mailbox #(fifo_transaction) mon2scb;

    bit [7:0] ref_mem[$];
    bit [7:0] exp_dout;
    bit       exp_full;
    bit       exp_empty;
    bit       prev_rst_n;

    int pass_cnt = 0;
    int err_cnt  = 0;

    extern function new(mailbox #(fifo_transaction) mon2scb);
    extern virtual task run();
    extern virtual task apply_reset();
    extern virtual task check_outputs(fifo_transaction tr);
    extern virtual function void report();
endclass

function fifo_scoreboard::new(mailbox #(fifo_transaction) mon2scb);
    this.mon2scb    = mon2scb;
    this.exp_dout   = 8'h00;
    this.exp_full   = 1'b0;
    this.exp_empty  = 1'b1;
    this.prev_rst_n = 1'b0;
endfunction

task fifo_scoreboard::run();
    fifo_transaction tr;
    bit wr_en;
    bit rd_en;
    bit was_empty;

    forever begin
        this.mon2scb.get(tr);

        if (this.prev_rst_n == 1'b1) begin
            this.check_outputs(tr);
        end

        wr_en     = tr.wr && (!this.exp_full  || tr.rd);
        rd_en     = tr.rd && (!this.exp_empty || tr.wr);
        was_empty = this.exp_empty;

        if (rd_en) begin
            if (was_empty && wr_en) begin
                this.exp_dout = tr.din;
            end else if (this.ref_mem.size() > 0) begin
                this.exp_dout = this.ref_mem.pop_front();
            end
        end

        if (wr_en && !(was_empty && rd_en)) begin
            if (this.ref_mem.size() < DATA_DEPTH) begin
                this.ref_mem.push_back(tr.din);
            end
        end

        this.exp_empty  = (this.ref_mem.size() == 0);
        this.exp_full   = (this.ref_mem.size() == DATA_DEPTH);
        this.prev_rst_n = 1'b1;
    end
endtask

task fifo_scoreboard::apply_reset();
    this.ref_mem.delete();
    this.exp_dout   = 8'h00;
    this.exp_full   = 1'b0;
    this.exp_empty  = 1'b1;
    this.prev_rst_n = 1'b0;
endtask

task fifo_scoreboard::check_outputs(fifo_transaction tr);
    bit mismatch = 1'b0;

    if (tr.dout !== this.exp_dout) begin
        $error("[%0t] DOUT MISMATCH: actual=0x%0h, expected=0x%0h", $time, tr.dout, this.exp_dout);
        mismatch = 1'b1;
    end
    if (tr.full !== this.exp_full) begin
        $error("[%0t] FULL MISMATCH: actual=%b, expected=%b (q_size=%0d)",
               $time, tr.full, this.exp_full, this.ref_mem.size());
        mismatch = 1'b1;
    end
    if (tr.empty !== this.exp_empty) begin
        $error("[%0t] EMPTY MISMATCH: actual=%b, expected=%b (q_size=%0d)",
               $time, tr.empty, this.exp_empty, this.ref_mem.size());
        mismatch = 1'b1;
    end

    if (mismatch) begin
        this.err_cnt++;
    end else begin
        this.pass_cnt++;
    end
endtask

function void fifo_scoreboard::report();
    $display("============================================================");
    $display("FIFO SCOREBOARD SUMMARY");
    $display("  PASS cycles : %0d", this.pass_cnt);
    $display("  ERROR cycles: %0d", this.err_cnt);
    $display("============================================================");
endfunction