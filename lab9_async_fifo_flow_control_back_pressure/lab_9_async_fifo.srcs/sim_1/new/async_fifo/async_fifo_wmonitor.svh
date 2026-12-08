class async_fifo_wmonitor;

    mailbox #(async_fifo_wtxn) mb;
    virtual async_fifo_wif.monitor vif;

    function new(mailbox #(async_fifo_wtxn) mb, virtual async_fifo_wif.monitor vif);
        this.mb = mb;
        this.vif = vif;
    endfunction


    task run_w_monitor();
        fifo_w_in_t temp_in;
        fifo_w_out_t temp_out;
        async_fifo_wtxn temp;
        $info("[%t] A_FIFO.W_MON: Starting write domain monitor...", $time);
        forever begin
            do @(vif.mon); while (!(vif.mon.push || vif.mon.clear_pulse));
            temp_in = '{push: vif.mon.push, wdata: vif.mon.wdata, af_thresh:vif.mon.af_thresh};
            temp_out = '{clear_pulse: vif.mon.clear_pulse, w_internal_err: vif.mon.w_internal_err, w_flags: '{full: vif.mon.full, almost_full: vif.mon.almost_full, half_full: vif.mon.half_full}};
            temp = new(temp_in, temp_out);
            mb.put(temp);
        end
    endtask

endclass
