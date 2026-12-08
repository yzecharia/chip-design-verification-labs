import lab9_pkg::*;
import fifo_rgf_pkg::*; 
interface fifo_if (input logic clk);

    logic push, pop, clear;
    logic [FIFO_WIDTH-1:0] wr_data;
    logic [FIFO_LEVEL_WIDTH-1:0] af_thresh, ae_level;

    logic [FIFO_WIDTH-1:0] rd_data;
    logic empty, full, almost_empty, almost_full, half_full, internal_err;

    clocking drv @(posedge clk);
        default input #1step output #0;
        output push, pop, clear, wr_data, af_thresh, ae_level;
        input rd_data, empty, full, almost_empty, almost_full, half_full, internal_err;
    endclocking

    clocking mon @(posedge clk);
        default input #1step output #0;
        input push, pop, clear, wr_data, af_thresh, ae_level;
        input rd_data, empty, full, almost_empty, almost_full, half_full, internal_err;
    endclocking

    modport driver(clocking drv);
    modport monitor(clocking mon);

endinterface
