class async_fifo_rmonitor;

    mailbox #(async_fifo_rtxn) mb;
    virtual async_fifo_rif.monitor vif;

    function new(mailbox #(async_fifo_rtxn) mb, virtual async_fifo_rif.monitor vif);
        this.mb = mb;
        this.vif = vif;
    endfunction

    task run_r_mon();
        fifo_r_in_t temp_in;
        fifo_r_out_t temp_out;
        async_fifo_rtxn temp;
        $info("[%t] A_FIFO_R_MON.RUN_MON: Starting r domain monitor...", $time);
        forever begin
            do @(vif.mon); while(!(vif.mon.pop || vif.mon.clear));
            temp_in = '{pop: vif.mon.pop, clear: vif.mon.clear, ae_level: vif.mon.ae_level};
            temp_out = '{rdata: vif.mon.rdata, clear_busy: vif.mon.clear_busy, r_internal_err: vif.mon.r_internal_err, r_flags: '{empty: vif.mon.empty, almost_empty: vif.mon.almost_empty}};
            temp = new(temp_in, temp_out);
            mb.put(temp);
        end

    endtask


endclass
