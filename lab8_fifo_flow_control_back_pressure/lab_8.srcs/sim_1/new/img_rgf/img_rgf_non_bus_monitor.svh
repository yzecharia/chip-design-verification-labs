class img_rgf_non_bus_monitor;

    virtual img_rgf_non_bus_if.monitor vif;
    img_rgf_non_bus_t txn[$];

    function new(virtual img_rgf_non_bus_if.monitor vif);
        this.vif = vif;
    endfunction

    task run_monitor();
        img_rgf_non_bus_t prev, curr;
        forever begin
            do begin
                prev = {vif.mon.dut_in, vif.mon.dut_out};
                @(vif.mon);
                curr = {vif.mon.dut_in, vif.mon.dut_out};
            end while ((curr === prev) && !vif.mon.dut_in.cnt_pulse);
            txn.push_back(curr);
            $display("[%t] IMG_RGF_NON_BUS_MON: Change in one of the signals detected..", $time);
        end
    endtask

endclass
