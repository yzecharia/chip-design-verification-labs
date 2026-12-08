import lab9_pkg::*;

module pulse_sync_TB;

    bit fclk = '0;
    always #5 fclk = ~fclk;

    bit lclk = '0;
    always #12 lclk = ~lclk;

    logic f_reset_n = '0;
    logic l_reset_n = '0;

    // DUT 1: fast source to slow destination
    logic p1_in = '0;
    logic p1_out;

    pulse_sync DUT1 (
        .sclk(fclk),
        .s_reset_n(f_reset_n),
        .s_pulse(p1_in),
        .dclk(lclk),
        .d_reset_n(l_reset_n),
        .d_pulse(p1_out)
    );

    // DUT 2: slow source to fast destination
    logic p2_in = '0;
    logic p2_out;

    pulse_sync DUT2 (
        .sclk(lclk),
        .s_reset_n(l_reset_n),
        .s_pulse(p2_in),
        .dclk(fclk),
        .d_reset_n(f_reset_n),
        .d_pulse(p2_out)
    );

    int errors = 0;
    int cnt1 = 0;
    int cnt2 = 0;

    // each counter samples on the clock of its own destination
    always @(posedge lclk) if (l_reset_n && p1_out) cnt1++;
    always @(posedge fclk) if (f_reset_n && p2_out) cnt2++;

    task automatic reset_all();
        $display("[%0t] TASK: reset both domains", $time);
        f_reset_n = '0;
        l_reset_n = '0;
        repeat (3) @(posedge lclk);
        @(posedge fclk);
        f_reset_n <= '1;
        @(posedge lclk);
        l_reset_n <= '1;
        @(posedge lclk);
    endtask

    task automatic pulse_fast();
        @(posedge fclk);
        p1_in <= '1;
        @(posedge fclk);
        p1_in <= '0;
    endtask

    task automatic pulse_slow();
        @(posedge lclk);
        p2_in <= '1;
        @(posedge lclk);
        p2_in <= '0;
    endtask

    task automatic check_count(input string name, input int got, input int exp);
        if (got != exp) begin
            $error("[%0t] %s: got %0d pulses, expected %0d", $time, name, got, exp);
            errors++;
        end else
            $display("[%0t] PASS: %s - %0d pulses", $time, name, got);
    endtask

    initial begin
        reset_all();
        // Scenario 1: no pulse comes out of reset
        $display("[%0t] Scenario 1 - no pulse after reset", $time);
        repeat (10) @(posedge lclk);
        check_count("Scenario 1 - fast to slow", cnt1, 0);
        check_count("Scenario 1 - slow to fast", cnt2, 0);

        // Scenario 2: one fast pulse gives exactly one slow pulse
        $display("[%0t] Scenario 2 - one pulse, fast to slow", $time);
        cnt1 = 0;
        pulse_fast();
        repeat (6) @(posedge lclk);
        check_count("Scenario 2 - one pulse, fast to slow", cnt1, 1);

        // Scenario 3: two fast pulses with a gap give two slow pulses
        $display("[%0t] Scenario 3 - two pulses, fast to slow", $time);
        cnt1 = 0;
        pulse_fast();
        repeat (4) @(posedge lclk); // the gap is measured on the destination clock, so it sees the first toggle
        pulse_fast();
        repeat (6) @(posedge lclk);
        check_count("Scenario 3 - two pulses, fast to slow", cnt1, 2);

        // Scenario 4: one slow pulse gives exactly one fast pulse
        $display("[%0t] Scenario 4 - one pulse, slow to fast", $time);
        cnt2 = 0;
        pulse_slow();
        repeat (10) @(posedge fclk);
        check_count("Scenario 4 - one pulse, slow to fast", cnt2, 1);

        // Scenario 5: two slow pulses with a gap give two fast pulses
        $display("[%0t] Scenario 5 - two pulses, slow to fast", $time);
        cnt2 = 0;
        pulse_slow();
        repeat (2) @(posedge lclk);
        pulse_slow();
        repeat (10) @(posedge fclk);
        check_count("Scenario 5 - two pulses, slow to fast", cnt2, 2);

        repeat (5) @(posedge lclk);
        if (errors == 0) $display("TEST PASSED");
        else $display("TEST FAILED - %0d errors", errors);
        $finish;
    end

    property p_p1_one_cycle;
        @(posedge lclk) disable iff (!l_reset_n)
        p1_out |=> !p1_out;
    endproperty

    property p_p2_one_cycle;
        @(posedge fclk) disable iff (!f_reset_n)
        p2_out |=> !p2_out;
    endproperty

    assert property (p_p1_one_cycle)
        else begin $error("[%0t] ASSERT p_p1_one_cycle: p1_out high for more than one lclk cycle", $time);
        errors++;
    end

    assert property (p_p2_one_cycle)
        else begin $error("[%0t] ASSERT p_p2_one_cycle: p2_out high for more than one fclk cycle", $time);
        errors++;
    end

    C_p1_pulse: cover property (@(posedge lclk) disable iff (!l_reset_n) p1_out);
    C_p2_pulse: cover property (@(posedge fclk) disable iff (!f_reset_n) p2_out);

    //Watchdog: stop a stuck test
    initial begin
        #10us;
        $error("[%0t] WATCHDOG: test did not finish", $time);
        $finish;
    end

endmodule