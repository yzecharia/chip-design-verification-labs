class tx_monitor;

    virtual seq_side_if.monitor vsif;
    mailbox #(tx_mac_msg_t) mailb;

    function new(virtual seq_side_if.monitor vsif, mailbox #(tx_mac_msg_t) mailb);
        this.vsif = vsif;
        this.mailb = mailb;
    endfunction

    task run_monitor();
        forever begin
            @(vsif.mon_cb);
            if (vsif.mon_cb.seq_start && !vsif.mon_cb.busy_tx) begin
                $display("[%t] | TX_MON, captured msg = %h", $time, vsif.mon_cb.tx_msg);
                mailb.put(vsif.mon_cb.tx_msg);
            end
        end
    endtask
endclass