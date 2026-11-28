class tx_responder;

    virtual seq_side_if.driver vsif;

    function new(virtual seq_side_if.driver vsif);
        this.vsif = vsif;
    endfunction

    task run_responder();
        forever begin
            @(vsif.drv_cb);
            // Same timing as tx_mac: msg_done pulses while busy_tx is still high,
            // busy_tx drops one cycle later
            if (vsif.drv_cb.seq_start) begin
                vsif.drv_cb.busy_tx  <= 1'b1;
                repeat (20) @(vsif.drv_cb);
                vsif.drv_cb.msg_done <= 1'b1;
                @(vsif.drv_cb);
                vsif.drv_cb.msg_done <= '0;
                vsif.drv_cb.busy_tx  <= '0;
            end
        end
    endtask

endclass