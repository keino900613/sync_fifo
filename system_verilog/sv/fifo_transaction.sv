class fifo_transaction;
    rand bit       wr;
    rand bit       rd;
    rand bit [7:0] din;

    bit [7:0]      dout;
    bit            full;
    bit            empty;

    constraint c_op_dist {
        wr dist { 1 := 55, 0 := 45 };
        rd dist { 1 := 55, 0 := 45 };
    }

    extern function void display(string tag = "TXN");
endclass

function void fifo_transaction::display(string tag = "TXN");
    $display("[%0t] [%s] wr=%b rd=%b din=0x%0h | dout=0x%0h full=%b empty=%b",
             $time, tag, wr, rd, din, dout, full, empty);
endfunction