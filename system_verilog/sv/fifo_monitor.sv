class fifo_monitor;
    virtual fifo_if.TB fifo_io;
    mailbox #(fifo_transaction) mon2scb;

    extern function new(virtual fifo_if.TB fifo_io, mailbox #(fifo_transaction) mon2scb);
    extern virtual task run();
endclass

function fifo_monitor::new(virtual fifo_if.TB fifo_io, mailbox #(fifo_transaction) mon2scb);
    this.fifo_io = fifo_io;
    this.mon2scb = mon2scb;
endfunction

task fifo_monitor::run();
    fifo_transaction tr;

    forever begin
        @(this.fifo_io.mon_cb);
        tr       = new();
        tr.wr    = this.fifo_io.mon_cb.wr;
        tr.rd    = this.fifo_io.mon_cb.rd;
        tr.din   = this.fifo_io.mon_cb.din;
        tr.dout  = this.fifo_io.mon_cb.dout;
        tr.full  = this.fifo_io.mon_cb.full;
        tr.empty = this.fifo_io.mon_cb.empty;
        this.mon2scb.put(tr);
    end
endtask