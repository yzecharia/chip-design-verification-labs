package chip_top_tb_pkg;
    import lab8_pkg::*;
    import img_rgf_pkg::*;
    import fifo_rgf_pkg::*;


    typedef struct packed {
        logic rx, cts;
    } uart_in_t;

    typedef struct packed {
        logic tx, rts;
    } uart_out_t;

    `include "chip_top_txn.svh"
    `include "chip_top_driver.svh"
    `include "chip_top_monitor.svh"
    `include "chip_top_scoreboard.svh"
endpackage
