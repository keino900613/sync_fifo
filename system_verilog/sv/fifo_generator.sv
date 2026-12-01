class fifo_generator;
    mailbox #(fifo_transaction) gen2drv;
    int num_txns = 500;

    extern function new(mailbox #(fifo_transaction) gen2drv, int num_txns = 500);
    extern virtual task run();
    extern virtual task test_empty_simultaneous_rw();
    extern virtual task test_write_overflow();
    extern virtual task test_full_simultaneous_rw();
    extern virtual task test_read_underflow();
    extern virtual task test_random_stress();
endclass

function fifo_generator::new(mailbox #(fifo_transaction) gen2drv, int num_txns = 500);
    this.gen2drv  = gen2drv;
    this.num_txns = num_txns;
endfunction

task fifo_generator::run();
    // test_empty_simultaneous_rw();
    test_write_overflow();
    // test_full_simultaneous_rw();
    // test_read_underflow();
    // test_random_stress();
endtask

task fifo_generator::test_empty_simultaneous_rw();
    fifo_transaction tr;

    tr = new();
    assert(tr.randomize() with { wr == 1'b1; rd == 1'b1; din == 8'hA5; });
    gen2drv.put(tr);

    tr = new();
    assert(tr.randomize() with { wr == 1'b0; rd == 1'b0; });
    gen2drv.put(tr);
endtask

task fifo_generator::test_write_overflow();
    fifo_transaction tr;

    for (int i = 0; i < 70; i++) begin
        tr = new();
        assert(tr.randomize() with { wr == 1'b1; rd == 1'b0; din == i[7:0]; });
        gen2drv.put(tr);
    end
endtask

task fifo_generator::test_full_simultaneous_rw();
    fifo_transaction tr;

    for (int i = 0; i < 5; i++) begin
        tr = new();
        assert(tr.randomize() with { wr == 1'b1; rd == 1'b1; });
        gen2drv.put(tr);
    end
endtask

task fifo_generator::test_read_underflow();
    fifo_transaction tr;

    for (int i = 0; i < 75; i++) begin
        tr = new();
        assert(tr.randomize() with { wr == 1'b0; rd == 1'b1; });
        gen2drv.put(tr);
    end
endtask

task fifo_generator::test_random_stress();
    fifo_transaction tr;

    for (int i = 0; i < num_txns; i++) begin
        tr = new();
        assert(tr.randomize());
        gen2drv.put(tr);
    end
endtask