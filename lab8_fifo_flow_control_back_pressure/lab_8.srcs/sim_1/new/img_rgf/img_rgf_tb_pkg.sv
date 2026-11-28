package img_rgf_tb_pkg;
    import lab8_pkg::*;
    import img_rgf_pkg::*;

    // IMG_RGF_NON_BUS_MONITOR
    typedef struct packed{
        logic cnt_pulse;
        logic fifo_internal_error, fifo_empty;
        logic rom_cnt_max;
        logic busy_tx;
    } img_rgf_non_bus_in_t;

    typedef struct packed {
        logic [IMG_CNT_WIDTH-1:0] row_cnt, col_cnt;
        logic start_pulse;
        logic complete, error, busy;
    } img_rgf_non_bus_out_t;

    typedef struct packed {
        img_rgf_non_bus_in_t dut_in;
        img_rgf_non_bus_out_t dut_out;
    } img_rgf_non_bus_t;

    `include "img_rgf_non_bus_driver.svh"
    `include "img_rgf_non_bus_monitor.svh"
endpackage
