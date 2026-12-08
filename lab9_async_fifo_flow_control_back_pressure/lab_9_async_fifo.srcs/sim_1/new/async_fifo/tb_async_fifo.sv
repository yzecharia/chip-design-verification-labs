import lab9_pkg::*;
import async_fifo_tb_pkg::*;

module tb_async_fifo;

    localparam realtime W_CLK_PERIOD = 10ns;
    localparam realtime R_CLK_PERIOD = 40ns;

    bit wclk = '0; initial forever #(W_CLK_PERIOD/2) wclk = !wclk;
    bit rclk = '0; initial forever #(R_CLK_PERIOD/2) rclk = !rclk;

    logic w_reset_n = '0;
    logic r_reset_n = '0;

    task w_reset();
        w_reset_n = '0; 
        repeat(5) @(posedge wclk);
        w_reset_n <= '1;
        repeat(5) @(posedge wclk);
    endtask

    task r_reset();
        r_reset_n = '0;
        repeat(5) @(posedge rclk);
        r_reset_n <= '1;
        repeat(5) @(posedge rclk);
    endtask

    task reset();
        $info("[%t] A_FIFO.TB: Resetting DUT", $time);
        fork
            w_reset();
            r_reset();
        join
    endtask

    async_fifo_wif wif (.clk(wclk));
    async_fifo_rif rif (.clk(rclk));

    async_fifo_top #(
        .WIDTH(FIFO_WIDTH),
        .DEPTH(FIFO_DEPTH)
    ) dut (
        .wclk(wclk),
        .w_reset_n(w_reset_n),
        .push(wif.push),
        .wdata(wif.wdata),
        .af_thresh(wif.af_thresh),
        .full(wif.full),
        .almost_full(wif.almost_full),
        .half_full(wif.half_full),
        .w_internal_err(wif.w_internal_err),
        .clear_pulse(wif.clear_pulse),
        .rclk(rclk),
        .r_reset_n(r_reset_n),
        .pop(rif.pop),
        .clear(rif.clear),
        .ae_level(rif.ae_level),
        .rdata(rif.rdata),
        .clear_busy(rif.clear_busy),
        .empty(rif.empty),
        .almost_empty(rif.almost_empty),
        .r_internal_err(rif.r_internal_err)
    );

    bind wclk_block async_fifo_w_sva #(.ADDR_WIDTH(ADDR_WIDTH)) w_sva_i (
        .clk(clk),
        .reset_n(reset_n),
        .w_ptr_grey(w_ptr_grey),
        .w_ptr_bin(w_ptr_bin),
        .w_inc(w_inc),
        .full(full),
        .clear_pulse(clear_pulse)
    );

    bind rclk_block async_fifo_r_sva #(.ADDR_WIDTH(ADDR_WIDTH)) r_sva_i (
        .clk(clk),
        .reset_n(reset_n),
        .r_ptr_grey(r_ptr_grey),
        .r_ptr_bin(r_ptr_bin),
        .empty(empty),
        .r_inc(r_inc),
        .clear(clear)
    );

    mailbox #(async_fifo_wtxn) wmb;
    mailbox #(async_fifo_rtxn) rmb;
    async_fifo_wdriver w_driver;
    async_fifo_wmonitor w_monitor;
    async_fifo_rdriver r_driver;
    async_fifo_rmonitor r_monitor;
    async_fifo_coverage coverage;
    async_fifo_scoreboard sb;

    async_fifo_wtxn wtxn;

    task test_fill_drain();
        $info("[%t] Starting test: test_fill_drain", $time);
        repeat(FIFO_DEPTH) begin
            if (!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: randomize failed", $time);
            w_driver.push(wtxn);
        end
        @(posedge wclk);
        assert(wif.full === '1)
            else $error("[%t] Fifo full (%0d words) and full flag not set", $time, FIFO_DEPTH);
        repeat(FIFO_DEPTH) begin
            r_driver.pop();
        end
        @(posedge rclk);
        assert(rif.empty === '1)
            else $error("[%t] Fifo empty and empty flag not set", $time);
    endtask

    task test_order_and_wrap();
        $info("[%t] Starting test: test_order_and_swap", $time);
        repeat(32) begin
            if(!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: randomize failed", $time);
            w_driver.push(wtxn);
            r_driver.pop_when_ready(10);
        end
    endtask

    task check_flags(input int size);
        assert(rif.empty === (size == 0))
            else $error("[%t] A_FIFO.TB: empty wrong at size=%0d | got=%b", $time, size, rif.empty);
        assert(rif.almost_empty === (size <= rif.ae_level))
            else $error("[%t] A_FIFO.TB: almost_empty wrong at size=%0d | got=%b", $time, size, rif.almost_empty);
        assert(wif.half_full === (size >= FIFO_DEPTH / 2))
            else $error("[%t] A_FIFO.TB: half_full wrong at size=%0d | got=%b", $time, size, wif.half_full);
        assert(wif.almost_full === (size >= wif.af_thresh))
            else $error("[%t] A_FIFO.TB: almost_full wrong at size=%0d | got=%b", $time, size, wif.almost_full);
        assert(wif.full === (size == FIFO_DEPTH))
            else $error("[%t] A_FIFO.TB: full wrong at size=%0d | got=%b", $time, size, wif.full);
    endtask

    task test_threshold();
        int size;

        r_driver.clear();
        repeat(10) @(posedge wclk);
        
        w_driver.set_af_thersh(5);
        r_driver.set_ae_level(3);

        for (int i=0; i<FIFO_DEPTH; i++) begin
            if (!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: radomize failed", $time);
            w_driver.push(wtxn);
            repeat(5) @(posedge rclk);
            size = i + 1;
            check_flags(size);
        end 

        for (int i=0; i<FIFO_DEPTH; i++) begin
            if (i == 0) begin
                r_driver.pop_when_ready(10);
            end else r_driver.pop();

            repeat(5) @(posedge wclk);
            size = FIFO_DEPTH - (i + 1);
            check_flags(size);
        end
        
    endtask

    task test_overflow();
        
        r_driver.clear();
        repeat(10) @(posedge wclk);

        for (int i=0; i<=FIFO_DEPTH; i++) begin
            if (!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: radomize failed", $time);
            w_driver.push(wtxn);
            if (i == FIFO_DEPTH - 1) check_flags(i+1);
        end 

    endtask

    typedef async_fifo_wtxn q_wtxn[$];
    function automatic q_wtxn fill_wtxn_queue(int size = 4);
        q_wtxn q;
        repeat(size) begin
            if (!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: randomize failed", $time);
            q.push_back(wtxn);
        end
        return q;
    endfunction

    function void rand_wtxn();
        if(!wtxn.randomize()) $fatal(1, "[%t] A_FIFO.TB: randomize failed", $time);
    endfunction
    
    task test_burst();

        r_driver.clear();
        repeat(10) @(posedge wclk);

        repeat(6) begin
            rand_wtxn();
            w_driver.push(wtxn);
        end

        w_driver.burst_push(fill_wtxn_queue(4));
    endtask

    task test_clear_and_underflow();

        r_driver.clear();
        repeat(10) @(posedge rclk);

        r_driver.pop();

        w_driver.burst_push(fill_wtxn_queue(3));
        repeat(5) @(posedge rclk);

        r_driver.clear();
        repeat(10) @(posedge rclk);

        w_driver.burst_push(fill_wtxn_queue(4));
        r_driver.pop_n(3);
        repeat(5) @(posedge rclk);

    endtask


    initial begin
        wmb = new();
        rmb = new();
        w_driver = new(wif.driver);
        w_monitor = new(wmb, wif.monitor);
        r_driver = new(rif.driver);
        r_monitor = new(rmb, rif.monitor);
        coverage = new();
        sb = new(wmb, rmb, coverage);
        wtxn = new();


        // RESET
        fork
            reset();
            w_driver.reset();
            r_driver.reset();
        join

        // STARTING MONITOR AND SCOREBOARD
        fork
            w_monitor.run_w_monitor();
            r_monitor.run_r_mon();
            sb.run_sb_read();
            sb.run_sb_write();
        join_none


        // Test 1: Sanity push 24'hA5A5A5A5, pop
        wtxn.fw_in.wdata = 24'hA5A5A5;
        w_driver.push(wtxn);
        r_driver.pop_when_ready(10);

        // Test 2: Fill and drain
        test_fill_drain();

        // Test 3: Order wrap
        test_order_and_wrap();

        // Test 4: Test Thresholds
        test_threshold();

        // Test 5: overflow
        test_overflow();

        test_burst();

        test_clear_and_underflow();

        repeat(10) @(posedge rclk);
        sb.clear_check();
        coverage.report();
        $finish;

    end



endmodule
