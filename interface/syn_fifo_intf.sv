interface syn_fifo_intf #(
    parameter int DATA_WIDTH = 8,
    parameter int DATA_DEPTH = 64
) (input logic clk);

    logic [DATA_WIDTH-1:0] din ;
    logic                  wr ;
    logic                  rd ;
    logic                  rst ;
    logic                  full ;
    logic                  empty ;
    logic [DATA_WIDTH-1:0] dout ;

    modport DUT (
        input clk ,
        input din ,
        input wr ,
        input rd ,
        input rst ,
        input full ,
        input empty ,
        input dout
    );

endinterface // syn_fifo_intf