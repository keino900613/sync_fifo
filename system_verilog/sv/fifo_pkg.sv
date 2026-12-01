`ifndef INC_FIFO_PKG_SV
`define INC_FIFO_PKG_SV

package fifo_pkg;
    `include "fifo_transaction.sv"
    `include "fifo_generator.sv"
    `include "fifo_driver.sv"
    `include "fifo_monitor.sv"
    `include "fifo_scoreboard.sv"
    `include "fifo_env.sv"
endpackage : fifo_pkg

`endif