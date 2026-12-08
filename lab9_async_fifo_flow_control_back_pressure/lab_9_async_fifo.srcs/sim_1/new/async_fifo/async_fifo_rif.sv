import lab9_pkg::*;
interface async_fifo_rif (input logic clk);
    logic pop, clear;
    logic [$clog2(FIFO_DEPTH+1)-1:0] ae_level;
    logic [FIFO_WIDTH-1:0] rdata;
    logic clear_busy, empty, almost_empty, r_internal_err;

    clocking drv @(posedge clk);
        default input #1step output #1step;
        output pop, clear, ae_level;
        input rdata, clear_busy, empty, almost_empty, r_internal_err;
    endclocking

    clocking mon @(posedge clk);
        default input #1step output #1step;
        input pop, clear, ae_level, rdata, clear_busy, empty, almost_empty, r_internal_err;
    endclocking

    modport driver(clocking drv);
    modport monitor(clocking mon);

endinterface //async_fifo_rif
