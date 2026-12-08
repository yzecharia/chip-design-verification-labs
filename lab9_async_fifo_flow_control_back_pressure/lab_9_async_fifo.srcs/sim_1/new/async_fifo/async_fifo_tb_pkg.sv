package async_fifo_tb_pkg;
    import lab9_pkg::*;
    import img_rgf_pkg::*;
    import fifo_rgf_pkg::*;

    typedef struct packed {
        logic push;
        logic [FIFO_WIDTH-1:0] wdata;
        logic [$clog2(FIFO_DEPTH+1)-1:0] af_thresh;
    } fifo_w_in_t;

    typedef struct packed {
        logic full, almost_full, half_full;
    } fifo_w_flags_t;

    typedef struct packed {
        logic clear_pulse;
        logic w_internal_err;
        fifo_w_flags_t w_flags;
    } fifo_w_out_t;

    typedef struct packed {
        logic pop, clear;
        logic [$clog2(FIFO_DEPTH+1)-1:0] ae_level;
    } fifo_r_in_t;

    typedef struct packed {
        logic empty, almost_empty;
    } fifo_r_flags_t;

    typedef struct packed {
        logic [FIFO_WIDTH-1:0] rdata;
        logic clear_busy;
        logic r_internal_err;
        fifo_r_flags_t r_flags;
    } fifo_r_out_t;

    `include "async_fifo_wtxn.svh"
    `include "async_fifo_rtxn.svh"
    `include "async_fifo_wdriver.svh"
    `include "async_fifo_wmonitor.svh"
    `include "async_fifo_rdriver.svh"
    `include "async_fifo_rmonitor.svh"
    `include "async_fifo_coverage.svh"
    `include "async_fifo_scoreboard.svh"
endpackage
