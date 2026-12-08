class async_fifo_rdriver;

    virtual async_fifo_rif.driver vif;

    function new(virtual async_fifo_rif.driver vif);
        this.vif = vif;
    endfunction

    task reset();
        $info("[%t] A_FIFO_R_DRV.RESET: Resetting pop, clear and ae_level to default values...", $time);
        vif.drv.pop <= '0; vif.drv.clear <= '0; vif.drv.ae_level <= FIFO_LEVELS_RESET_VAL[FIFO_AE_LEVEL_STOP_BIT:FIFO_AE_LEVEL_START_BIT];
    endtask

    task set_ae_level(input int val);
        @(vif.drv);
        $info("[%t] A_FIFO_R_DRV.SET_AE: Setting ae_level to: %d", $time, val);
        vif.drv.ae_level <= val;
    endtask

    task pop();
        vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        vif.drv.pop <= '1;
        @(vif.drv);
        $info("[%t] A_FIFO_R_DRV.POP: Popping fifo", $time);
        vif.drv.pop <= '0;
    endtask

    task pop_n(input int n);
        $info("[%t] A_FIFO_R_DRV.POPN: Popping fifo %d times", $time, n);
        vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        vif.drv.pop <= '1;
        repeat (n) @(vif.drv);
        vif.drv.pop <= '0;
    endtask

    task clear();
        vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        vif.drv.clear <= '1;
        @(vif.drv);
        $info("[%t] A_FIFO_R_DRV.CLEAR: Clearing fifo", $time);
        vif.drv.clear <= '0;
        do @(vif.drv); while (vif.drv.clear_busy);
    endtask

    task pop_when_ready(int time_out);
        fork begin
            fork
                do @(vif.drv); while(vif.drv.empty || vif.drv.clear_busy);
                begin
                    repeat(time_out) @(vif.drv);
                    $fatal(1, "[%t] A_FIFO_R_DRV.POP_READY: FATAL: Hit timeout on pop while empty", $time);
                end
            join_any
            disable fork;
        end join
        pop();
    endtask

endclass
