class fifo_driver;
    virtual fifo_if.TB fifo_io;
    mailbox #(fifo_transaction) gen2drv;

    extern function new(virtual fifo_if.TB fifo_io, mailbox #(fifo_transaction) gen2drv);
    extern virtual task reset_signals();
    extern virtual task run();
endclass

function fifo_driver::new(virtual fifo_if.TB fifo_io, mailbox #(fifo_transaction) gen2drv);
    this.fifo_io = fifo_io;
    this.gen2drv = gen2drv;
endfunction

task fifo_driver::reset_signals();
    this.fifo_io.drv_cb.wr  <= 1'b0;
    this.fifo_io.drv_cb.rd  <= 1'b0;
    this.fifo_io.drv_cb.din <= 8'h00;
endtask

task fifo_driver::run();
    fifo_transaction tr;
    this.reset_signals();

    forever begin
        this.gen2drv.get(tr);

        while (!this.fifo_io.drv_cb.rst_n) begin
            this.reset_signals();
            @(this.fifo_io.drv_cb);
        end

        @(this.fifo_io.drv_cb);
        this.fifo_io.drv_cb.wr  <= tr.wr;
        this.fifo_io.drv_cb.rd  <= tr.rd;
        this.fifo_io.drv_cb.din <= tr.wr ? tr.din : 8'h00;
    end
endtask