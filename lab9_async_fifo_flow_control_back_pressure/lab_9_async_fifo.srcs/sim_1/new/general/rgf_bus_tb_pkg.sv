package rgf_bus_tb_pkg;
    import lab9_pkg::*;
    
    typedef enum logic { RGF_BUS_WRITE, RGF_BUS_READ } rgf_bus_kind_t;


    `include "rgf_bus_txn.svh"
    `include "rgf_bus_driver.svh"
    `include "rgf_bus_monitor.svh"
endpackage
