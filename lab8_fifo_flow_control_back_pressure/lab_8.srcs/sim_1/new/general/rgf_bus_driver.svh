`define cb rgf_vif.drv_cb
class rgf_bus_driver;
    virtual rgf_bus_if.driver rgf_vif;

    function new(virtual rgf_bus_if.driver vif);
        rgf_vif = vif;
    endfunction 

    task drive_write(input rgf_addr addr, input rgf_data wdata);
        `cb.cs <= '0;
        @(`cb);
        $display("[%t] RGF_DRV: WRITE_CMD | addr=%h | wdata=%h", $time, addr, wdata);
        `cb.cs <= '1; `cb.wen <= '1; `cb.ren <= '0;
        `cb.addr <= addr; `cb.wdata <= wdata;
        @(`cb); // Data loads into the rgf; and can lower the cs, wen, ren
        `cb.cs <= '0; `cb.wen <= '0; `cb.ren <= '0;
    endtask

    task drive_read(input rgf_addr addr);
        `cb.cs <= '0;
        @(`cb);
        $display("[%t] RGF_DRV: READ_CMD | addr=%h", $time, addr);
        `cb.cs <= '1; `cb.ren <= '1; `cb.wen <= '0; `cb.addr <= addr;
        @(`cb); // new data loads
        `cb.cs <= '0; `cb.ren <= '0; `cb.wen <= '0;
        //rdata is combo so can sample it here. (`cb.rdata)
    endtask


endclass
`undef cb
