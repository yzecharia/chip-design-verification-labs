class async_fifo_wdriver;

    virtual async_fifo_wif.driver vif;

    function new(virtual async_fifo_wif.driver vif);
        this.vif = vif;
    endfunction 

    task reset();
        $info("[%t] A_FIFO_W_DRV.RESET: Resetting push and af_thresh to default values...", $time);
        vif.drv.push <= '0; vif.drv.af_thresh <= FIFO_LEVELS_RESET_VAL[FIFO_AF_THRESH_STOP_BIT:FIFO_AF_THRESH_START_BIT];
    endtask

    task set_af_thersh(input int af_thresh);
        @(vif.drv);
        $info("[%t] A_FIFO_W_DRV.SET_AF: Setting af_thresh to: %d", $time, af_thresh);
        vif.drv.af_thresh <= af_thresh;
    endtask

    task push(input async_fifo_wtxn wtxn);
        vif.drv.push <= '0;
        @(vif.drv);
        vif.drv.wdata <= wtxn.fw_in.wdata;
        vif.drv.push <= '1;
        @(vif.drv); // dut loads
        $info("[%t] A_FIFO_W_DRV.PUSH: Pushing %h into the fifo", $time, wtxn.fw_in.wdata);
        vif.drv.push <= '0;
    endtask

    task burst_push(input async_fifo_wtxn txns[$]);
        async_fifo_wtxn temp;
        $info("[%t] A_FIFO_W_DRV.BURST_PUSH: Burst pushing: %p", $time, txns);
        vif.drv.push <= '0;
        @(vif.drv);
        vif.drv.push <= '1;
        while (txns.size() > 0) begin
            temp = txns.pop_front();
            vif.drv.wdata <= temp.fw_in.wdata;
            @(vif.drv);
        end
        vif.drv.push <= '0;
    endtask

    task push_when_ready(int time_out, async_fifo_wtxn wtxn);
        fork 
            begin
            fork
                do @(vif.drv); while(vif.drv.full);
                begin
                    repeat(time_out) @(vif.drv);
                    $fatal(1, "[%t] A_FIFO_W_DRV.PUSH_READY: Hit timeout on push while full", $time);
                end
            join_any
            disable fork;
            end
        join
        push(wtxn);
    endtask


endclass
