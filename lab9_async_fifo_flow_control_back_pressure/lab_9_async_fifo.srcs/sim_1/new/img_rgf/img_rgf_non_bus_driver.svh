class img_rgf_non_bus_driver;

    virtual img_rgf_non_bus_if.driver vif;
    img_rgf_non_bus_in_t cur;

    function new(virtual img_rgf_non_bus_if.driver vif);
        this.vif = vif;
        cur = '0;
        cur.fifo_empty = 1'b1; // after reset the FIFO is empty
    endfunction

    task drive_cnt_pulse();
        cur.cnt_pulse = '0; vif.drv.dut_in <= cur;
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Drive cnt_pulse", $time);
        cur.cnt_pulse = '1; vif.drv.dut_in <= cur;
        @(vif.drv);
        cur.cnt_pulse = '0; vif.drv.dut_in <= cur;
    endtask

    task set_busy_tx(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set busy_tx to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.busy_tx = level; vif.drv.dut_in <= cur;
    endtask

    task set_fifo_empty(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set fifo_empty to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.fifo_empty = level; vif.drv.dut_in <= cur;
    endtask

    task set_rom_cnt_max(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set rom_cnt_max to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.rom_cnt_max = level; vif.drv.dut_in <= cur;
    endtask

    task set_w_internal_err(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set w_internal_err to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.w_internal_err = level; vif.drv.dut_in <= cur;
    endtask

    task set_r_internal_err(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set r_internal_err to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.r_internal_err = level; vif.drv.dut_in <= cur;
    endtask

    task set_clear_busy(input bit level);
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Set clear_busy to %s (%b)", $time, level ? "ON" : "OFF", level);
        cur.clear_busy = level; vif.drv.dut_in <= cur;
    endtask

    // the parser error from parser_cluster is a one-clock pulse
    task drive_parser_error();
        @(vif.drv);
        $display("[%t] IMG_RGF_DRV: Drive parser_error pulse", $time);
        cur.parser_error = '1; vif.drv.dut_in <= cur;
        @(vif.drv);
        cur.parser_error = '0; vif.drv.dut_in <= cur;
    endtask

endclass
