class fifo_monitor;

    virtual fifo_if.monitor vif;
    mailbox #(fifo_txn) mb;

    fifo_txn cur;

    function new(virtual fifo_if.monitor vif, mailbox #(fifo_txn) mb);
        this.vif = vif;
        this.mb = mb;
    endfunction

    task run_monitor();
        fifo_op_t curr_op;
        fifo_out_t curr_res;
        fifo_levels_t curr_level;
        $display("[%t] FIFO_MON.RUN_MONITOR: Starting fifo_monitor...", $time);
        forever begin
            do @(vif.mon); while(!(vif.mon.push || vif.mon.pop || vif.mon.clear));
            curr_op = fifo_op_t'{push: vif.mon.push, pop: vif.mon.pop, clear: vif.mon.clear, wr_data: vif.mon.wr_data};
            // output on the same clk because rdata is comb in the fifo
            curr_res = fifo_out_t'{rd_data: vif.mon.rd_data, flags:fifo_flags_t'{empty: vif.mon.empty, full: vif.mon.full, almost_empty: vif.mon.almost_empty, almost_full: vif.mon.almost_full}, half_full: vif.mon.half_full, internal_err: vif.mon.internal_err};
            curr_level = fifo_levels_t'{af_thresh: vif.mon.af_thresh, ae_level: vif.mon.ae_level};
            cur = new(curr_op, curr_res, curr_level);
            mb.put(cur);
        end
    endtask

endclass
