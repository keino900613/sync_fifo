`timescale 1ns/1ps
interface fifo_if(input bit clk);
    localparam int DATA_DEPTH = 64;

    logic       rst_n;
    logic       wr;
    logic       rd;
    logic [7:0] din;
    logic [7:0] dout;
    logic       full;
    logic       empty;

    clocking drv_cb @(posedge clk);
        default input #1 output #1;
        output wr, rd, din;
        input  rst_n, dout, full, empty;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1 output #1;
        input rst_n, wr, rd, din, dout, full, empty;
    endclocking

    modport TB(clocking drv_cb, clocking mon_cb, output rst_n);
endinterface