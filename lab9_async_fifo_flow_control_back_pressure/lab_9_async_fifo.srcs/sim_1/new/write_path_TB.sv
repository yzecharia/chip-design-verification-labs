import lab9_pkg::*;

module write_path_TB;

    bit clk = '0;
    always #5 clk = ~clk;

    logic reset_n = '0;
    logic clear_pulse;
    logic almost_empty;
    logic almost_full;
    logic rom_cnt_max;
    logic push;
    pixel_t pixel;

    write_path DUT (
        .clk(clk),
        .reset_n(reset_n),
        .clear_pulse(clear_pulse),
        .almost_empty(almost_empty),
        .almost_full(almost_full),
        .rom_cnt_max(rom_cnt_max),
        .push(push),
        .pixel(pixel)
    );

    localparam int MODEL_DEPTH = FIFO_DEPTH;
    localparam int MODEL_AF = 5;
    localparam int MODEL_AE = 3;

    int level;
    int pop_every;
    int pop_cnt;
    logic pop;

    // reader model: pop when active, its turn has come, and the FIFO is not empty
    assign pop = (pop_every > 0) && (pop_cnt == 0) && (level > 0);

    // reader pace: pop once every pop_every cycles
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n)  
            pop_cnt <= '0;
    else if (pop_cnt == 0) 
        pop_cnt <= (pop_every > 0) ? pop_every-1 : 0;
    else
        pop_cnt <= pop_cnt - 1;
    end

    // FIFO level: push adds, pop removes, clear_pulse empties
    always_ff @(posedge clk or negedge reset_n) begin
        if(!reset_n) 
            level <= '0;
        else if (clear_pulse)
            level <= '0;
        else 
            level <= level + int'(push) - int'(pop);            
        end

    
    assign almost_full = level >= MODEL_AF;
    assign almost_empty = level <= MODEL_AE;

    function automatic pixel_t exp_pixel(input int k);
        pixel_t p;
        p.r = 8'h10 + k;
        p.g = 8'hA0 + k;
        p.b = 8'hE0 + k;
        return p;
    endfunction

    int errors;
    int px_idx;

    // scoreboard: every push must carry the next pixel of the image
    always @(posedge clk) begin
        if (!reset_n)
            px_idx = 0;
        else if (clear_pulse)
            px_idx = 0;  // the FIFO is cleared on this edge, the push of this cycle is dropped
        else if (push) begin
            if (px_idx >= IMG_WIDTH * IMG_HEIGHT) begin
                $error("[%0t] push after the last pixel | px_idx=%0d", $time, px_idx);
                errors++;
            end else if (pixel !== exp_pixel(px_idx)) begin
                $error("[%0t] pixel %0d | got=%h | exp=%h", $time, px_idx, pixel, exp_pixel(px_idx));
                errors++;
            end
            px_idx++;
        end
    end

    task reset_dut();
        $display ("Time: %0t | TASK: Reset DUT", $time);
        clear_pulse = '0;
        pop_every = '0;
        reset_n = '0;
        repeat (3) @(posedge clk);
        assert ((push === '0) && (rom_cnt_max === '0)) else begin 
            $error ("push = %b, rom_cnt_max = %b after reset", push, rom_cnt_max);
            errors++;
        end
        reset_n <= '1;
        @(posedge clk);
    endtask

    task start_image();
        @(posedge clk);
        clear_pulse <= '1;
        @(posedge clk);
        clear_pulse <= '0;
        @(posedge clk); // let rom_cnt_max drop before anyone checks it
    endtask

    task automatic wait_done(input int max_cycles);
        int cnt = 0;
        while (!(rom_cnt_max && !push) && (cnt < max_cycles)) begin 
            @(posedge clk);
            cnt++;
        end
        if (cnt >= max_cycles) begin 
             $error("[%0t] wait_done: image not done after %0d cycles", $time, max_cycles);
            errors++;
        end
    endtask

    task check_count (input string name);
        if (px_idx !== IMG_HEIGHT * IMG_WIDTH) begin
            $error("[%0t] %s: got %0d pixels, expected %0d", $time, name, px_idx, IMG_WIDTH * IMG_HEIGHT);
            errors++;
        end else 
            $display ("[%0t] PASS : %s", $time, name);
    endtask

    initial begin
        reset_dut();

        // Scenario 1: without clear_pulse nothing is pushed, even though the FIFO is empty
        $display("[%0t] Scenario 1 - idle after reset", $time);
        repeat (20) @(posedge clk);
        if (px_idx != 0) begin
            $error("[%0t] Scenario 1: %0d pushes without clear_pulse", $time, px_idx);
            errors++;
        end else $display("[%0t] PASS: Scenario 1", $time);

        // Scenario 2: fast reader, the full image comes out in order
        $display("[%0t] Scenario 2 - fast reader", $time);
        pop_every <= 1;
        start_image();
        wait_done(2000);
        check_count("Scenario 2 - fast reader");

        // Scenario 3: slow reader, the FIFO fills to almost_full and refills from almost_empty
        $display("[%0t] Scenario 3 - slow reader", $time);
        pop_every <= 8;
        start_image();
        wait_done(4000);
        check_count("Scenario 3 - slow reader");

        // Scenario 4: the reader stops, the pushes stop at the threshold, and resume when it reads again
        $display("[%0t] Scenario 4 - reader stops in the middle", $time);
        pop_every <= 0;
        start_image();
        repeat (50) @(posedge clk);
        begin
            int px_before;
            px_before = px_idx;
            repeat (50) @(posedge clk);
            if ((px_idx != px_before) || (level < MODEL_AF) || (level > MODEL_DEPTH)) begin
                $error("[%0t] Scenario 4: pushes did not stop at the threshold | px %0d -> %0d | level=%0d", $time, px_before, px_idx, level);
                errors++;
            end else $display("[%0t] PASS: Scenario 4 - stopped with level=%0d", $time, level);
        end
        pop_every <= 1;
        wait_done(2000);
        check_count("Scenario 4 - image complete after the reader resumed");

        // Scenario 5: clear_pulse in the middle of an image restarts it from pixel 0
        $display("[%0t] Scenario 5 - clear in the middle of an image", $time);
        pop_every <= 1;
        start_image();
        wait (px_idx >= 6);
        start_image();
        wait_done(2000);
        check_count("Scenario 5 - full image after a restart");

        repeat (10) @(posedge clk);
        if (errors == 0) $display("TEST PASSED");
        else $display("TEST FAILED - %0d errors", errors);
        $finish;
    end

    // helper for the threshold check: set at almost_full, cleared at almost_empty
    logic seen_af;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n)
            seen_af <= '0;
        else if (clear_pulse)
            seen_af <= '0;
        else if (almost_full)
            seen_af <= '1;
        else if (almost_empty)
            seen_af <= '0;
    end

    // every burst is exactly one ROM word: 4 pushes in a row
    property p_burst_of_4;
        @(posedge clk) disable iff (!reset_n || clear_pulse)
        $rose(push) |-> push[*4] ##1 !push;
    endproperty

    // the FIFO model never overflows or goes below zero
    property p_no_overflow;
        @(posedge clk) disable iff (!reset_n || clear_pulse)
        (level >= 0) && (level <= MODEL_DEPTH);
    endproperty

    // no new burst after almost_full until almost_empty was seen
    property p_wait_until_almost_empty;
        @(posedge clk) disable iff (!reset_n || clear_pulse)
        $rose(push) |-> !seen_af;
    endproperty

    assert property (p_burst_of_4)
        else begin $error("[%0t] ASSERT p_burst_of_4: a burst is not exactly 4 pushes", $time); errors++; end
    assert property (p_no_overflow)
        else begin $error("[%0t] ASSERT p_no_overflow: level=%0d is out of 0..%0d", $time, level, MODEL_DEPTH); errors++; end
    assert property (p_wait_until_almost_empty)
        else begin $error("[%0t] ASSERT p_wait_until_almost_empty: new burst after almost_full before almost_empty", $time); errors++; end
    
    // coverage
    C_af_then_refill: cover property (
        @(posedge clk) disable iff (!reset_n || clear_pulse)
        almost_full ##[1:$] almost_empty ##[1:$] $rose(push)
    );

    C_fifo_full: cover property (
        @(posedge clk) disable iff (!reset_n)
        level == MODEL_DEPTH
    );

    C_clear_mid_burst: cover property (
        @(posedge clk) disable iff (!reset_n)
        push && clear_pulse
    );

    C_image_done: cover property (
        @(posedge clk) disable iff (!reset_n)
        $rose(rom_cnt_max)
    );

    // watchdog: stop a stuck test
    initial begin
        #100us;
        $error("[%0t] WATCHDOG: test did not finish", $time);
        $finish;
    end

endmodule