import lab9_pkg::*;
interface async_fifo_wif (input logic clk);
    logic push;
    logic [FIFO_WIDTH-1:0] wdata;
    logic [$clog2(FIFO_DEPTH+1)-1:0] af_thresh;
    logic full, almost_full, half_full, w_internal_err, clear_pulse;

    clocking drv @(posedge clk);
        default input #1step output #1step;
        output push, wdata, af_thresh;
        input full, almost_full, half_full, w_internal_err, clear_pulse;
    endclocking

    clocking mon @(posedge clk);
        default input #1step output #1step;
        input push, wdata, af_thresh, full, almost_full, half_full, w_internal_err, clear_pulse;
    endclocking

    modport driver(clocking drv);
    modport monitor(clocking mon);

endinterface //async_fifo_if
