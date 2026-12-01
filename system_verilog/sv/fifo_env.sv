class fifo_env;
    virtual fifo_if.TB fifo_io;

    mailbox #(fifo_transaction) gen2drv;
    mailbox #(fifo_transaction) mon2scb;

    fifo_generator  gen;
    fifo_driver     drv;
    fifo_monitor    mon;
    fifo_scoreboard scb;

    extern function new(virtual fifo_if.TB fifo_io, int num_txns = 500);
    extern virtual task run();
endclass

function fifo_env::new(virtual fifo_if.TB fifo_io, int num_txns = 500);
    this.fifo_io = fifo_io;
    this.gen2drv = new();
    this.mon2scb = new();

    this.gen = new(this.gen2drv, num_txns);
    this.drv = new(this.fifo_io, this.gen2drv);
    this.mon = new(this.fifo_io, this.mon2scb);
    this.scb = new(this.mon2scb);
endfunction

task fifo_env::run();
    fork
        this.gen.run();
        this.drv.run();
        this.mon.run();
        this.scb.run();
    join_none
endtask