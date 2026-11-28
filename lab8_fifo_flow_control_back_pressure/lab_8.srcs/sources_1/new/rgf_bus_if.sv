interface rgf_bus_if import lab8_pkg::*; (input logic clk);

    logic cs, wen, ren;
    rgf_addr addr;
    rgf_data wdata, rdata;

    clocking drv_cb @(posedge clk);
        default input #1step output #0;
        input rdata;
        output cs, wen, ren, addr, wdata;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step output #0;
        input cs, wen, ren, addr, wdata, rdata;
    endclocking

    modport driver (clocking drv_cb);
    modport monitor (clocking mon_cb);

    modport master (
        output cs, wen, ren, addr, wdata,
        input rdata
    );
    modport slave (
        input cs, wen, ren, addr, wdata,
        output rdata
    );

endinterface
