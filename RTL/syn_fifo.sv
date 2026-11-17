`timescale 1ns/1ps ;


module syn_fifo (
    syn_fifo_intf.DUT io 
);

    localparam DATA_WIDTH = io.DATA_WIDTH;
    localparam DATA_DEPTH = io.DATA_DEPTH;

    function integer clogb2(input logic data);
        for (clogb2 = 0 ; data > 0 ; clogb2 = clogb2 + 1 ) begin
            data = data >> 1 ;
        end
    endfunction

    //mem
    logic [DATA_WIDTH-1:0] mem_ram [ 0 : DATA_DEPTH-1] ;

    //ptr
    logic [clogb2(DATA_DEPTH-1)-1:0]  r_wr_ptr ;
    logic [clogb2(DATA_DEPTH-1)-1:0]  r_rd_ptr ;

    //fifo number
    logic [clogb2(DATA_DEPTH-1):0]    r_fifo_number ;

    // write ptr address
    always_ff @(posedge io.clk or negedge io.rst) begin
        if(!io.rst) begin
            r_wr_ptr <= '0 ;
        end
        else if(io.wr && !io.full) begin
            r_wr_ptr <= r_wr_ptr + 1'd1 ;
        end
        else begin
            r_wr_ptr <= r_wr_ptr ;
        end
    end

    // read ptr address 
    always_ff @(posedge io.clk or negedge io.rst) begin
        if(!io.rst) begin
            r_rd_ptr <= '0 ;
        end
        else if(io.rd && !io.empty) begin
            r_rd_ptr <= r_rd_ptr + 1'd1 ;
        end
        else begin
            r_rd_ptr <= r_rd_ptr ;
        end
    end

    // write data 
    always_ff @(posedge io.clk or negedge io.rst) begin
        if(!io.rst) begin
            for(int i = 0 ; i < DATA_DEPTH ; i++) begin 
                mem_ram[i] <= '0 ;
            end
        end
        else if (io.wr && !io.full) begin 
            mem_ram[r_wr_ptr] <= io.din ;
        end
    end

    // read data
    logic [DATA_WIDTH-1:0] r_data ; 
    always_ff @(posedge io.clk or negedge io.rst) begin
        if(!io.rst) begin
            r_data <= '0 ;
        end
        else begin
            r_data <= mem_ram[r_rd_ptr] ;
        end
    end


    //fifo number cnt 
    always_ff @(posedge io.clk or negedge io.rst) begin 
        if(!io.rst) begin 
            r_fifo_number <= '0 ;
        end
        else if (io.wr && io.rd && !io.full && !io.empty) begin 
            r_fifo_number <= r_fifo_number ;
        end
        else if (io.wr && !io.rd && !io.full) begin 
            r_fifo_number <= r_fifo_number + 1'd1  ;
        end
        else if(!io.wr && io.rd && !io.empty) begin 
            r_fifo_number <= r_fifo_number - 1'd1  ;
        end
        else begin 
            r_fifo_number <= r_fifo_number ;
        end
    end

    assign io.dout  = r_data ;
    assign io.full = (r_fifo_number == DATA_DEPTH) ;
    assign io.empty = (r_fifo_number == '0) ;
    
endmodule