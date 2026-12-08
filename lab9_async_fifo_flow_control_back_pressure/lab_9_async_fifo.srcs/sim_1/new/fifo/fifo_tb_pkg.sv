package fifo_tb_pkg;
    import lab9_pkg::*;
    import fifo_rgf_pkg::*;


    typedef struct packed {
        logic push, pop, clear;
        logic[FIFO_WIDTH-1:0] wr_data;
    } fifo_op_t;

    typedef struct packed {
        logic [FIFO_WIDTH-1:0] rd_data;
        fifo_flags_t flags;
        logic half_full;
        logic internal_err;
    } fifo_out_t;

    `include "fifo_txn.svh"
    `include "fifo_driver.svh"
    `include "fifo_monitor.svh"
    `include "fifo_scoreboard.svh"
endpackage
