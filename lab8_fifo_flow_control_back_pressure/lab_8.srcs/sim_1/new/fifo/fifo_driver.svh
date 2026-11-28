class fifo_driver;

    virtual fifo_if.driver vif;

    function new(virtual fifo_if.driver vif);
        this.vif = vif;
    endfunction

    task reset();
        $display("[%t] FIFO_DRV.RESET: Reseting inputs", $time);
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
        vif.drv.wr_data <= '0;
        vif.drv.af_thresh <= FIFO_LEVELS_RESET_VAL[FIFO_AF_THRESH_STOP_BIT:FIFO_AF_THRESH_START_BIT];
        vif.drv.ae_level <= FIFO_LEVELS_RESET_VAL[FIFO_AE_LEVEL_STOP_BIT:FIFO_AE_LEVEL_START_BIT];
    endtask

    task push(input logic [FIFO_WIDTH-1:0] wr_data);
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        $display("[%t] FIFO_DRV.PUSH: Pushing fifo with: %h", $time, wr_data);
        vif.drv.push <= '1; vif.drv.wr_data <= wr_data;
        @(vif.drv); // loads into fifo
        vif.drv.push <= '0;
    endtask

    task pop();
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        $display("[%t] FIFO_DRV.POP: Poping fifo", $time);
        vif.drv.pop <= '1; 
        @(vif.drv); // loads into fifo
        vif.drv.pop <= '0;
    endtask

    task clear();
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        $display("[%t] FIFO_DRV.CLEAR: Clearing fifo", $time);
        vif.drv.clear <= '1; 
        @(vif.drv); // loads into fifo
        vif.drv.clear <= '0;
    endtask

    task drive(input logic push, pop, clear, input logic [FIFO_WIDTH-1:0] wr_data);
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
        @(vif.drv);
        $display("[%t] FIFO_DRV.DRIVE: Driving fifo with: push=%b, pop=%b, clear=%b, wr_data=%h", $time, push, pop, clear, wr_data);
        vif.drv.push <= push; vif.drv.pop <= pop; vif.drv.clear <= clear; vif.drv.wr_data <= wr_data;
        @(vif.drv);
        vif.drv.push <= '0; vif.drv.pop <= '0; vif.drv.clear <= '0;
    endtask
    
    task set_af_thresh(input logic [$clog2(FIFO_DEPTH+1)-1:0] level);
        @(vif.drv)
        $display("[%t] FIFO_DRV.SET_AF_THRESH: Set af_thresh to: %d", $time, level);
        vif.drv.af_thresh <= level;
    endtask

    task set_ae_level(input logic [$clog2(FIFO_DEPTH+1)-1:0] level);
        @(vif.drv)
        $display("[%t] FIFO_DRV.SET_AE_LEVLE: Set ae_level to: %d", $time, level);
        vif.drv.ae_level <= level;
    endtask

endclass
