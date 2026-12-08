import lab9_pkg::*;

module synchronizer_TB;

    bit dclk = '0;
    always #5 dclk = ~dclk;

    bit sclk = '0;
    always #6 sclk = ~ sclk;

    logic d_reset_n = '0;
    logic s_reset_n = '0;

    logic d1_in = '0;
    logic d1_out;

    // DUT 1: one bit, reset value 0
    synchronizer #(
        .WIDTH(1),
        .RESET_VAL(1'b0)
    ) DUT1 (
        .clk(dclk),
        .reset_n(d_reset_n),
        .data_in(d1_in),
        .sync_out(d1_out)
    );

    // DUT 2: source flop + 2-flop sync, reset value 1
    logic c_in = '0;
    logic c_out;

    comb_synchronizer #(
        .RESET_VAL(1)
    ) DUT2 (
        .sclk(sclk),
        .s_reset_n(s_reset_n),
        .dclk(dclk),
        .d_reset_n(d_reset_n),
        .s_signal_in(c_in),
        .d_singal_sync(c_out)
    );
    logic d1_out_v, c_out_v; // copies for the ref argument of check_latency
    always @* begin d1_out_v = d1_out; c_out_v = c_out; end

    int errors = 0;
    
    task automatic reset_all();
        $display("[%0t] TASK: reset both domains", $time);
        d_reset_n = 0;
        s_reset_n = 0;
        repeat (3) @(posedge dclk);
        d_reset_n <= '1;
        @(posedge sclk);
        s_reset_n <= '1;
        @(posedge dclk);
    endtask

    task automatic check_latency (ref logic sig, input logic exp, input int exp_cycles, input string name);
        int cnt = 0;
        while ((sig !== exp) && (cnt < 10)) begin 
            @(posedge dclk);
            #1;
            cnt++;
        end
        if (cnt != exp_cycles) begin 
            $error("[%0t] %s: output reached %b after %0d dclk cycles, expected %0d", $time, name, exp, cnt, exp_cycles);
            errors++;
        end else 
            $display("[%0t] PASS: %s - %0d dclk cycles", $time, name, cnt);
    endtask

    initial begin
        reset_all();
        // Scenario 1: reset is asynchronous and loads RESET_VAL into every output
        $display("[%0t] Scenario 1 - reset values", $time);
        d1_in <= 1'b1; // move every output away from its reset value
        repeat (6) @(posedge dclk);
        #2; // between clock edges
        d_reset_n = '0;
        s_reset_n = '0;
        #1; // no clock edge here: the change must come from the reset itself
        if ((d1_out !== 1'b0) || (c_out !== 1'b1)) begin
            $error("[%0t] Scenario 1: d1_out=%b c_out=%b, expected 0 1", $time, d1_out, c_out);
            errors++;
        end else $display("[%0t] PASS: Scenario 1 - reset values", $time);
        reset_all();

        // Scenario 2: a 0 to 1 change reaches the output after 2 dclk cycles
        $display("[%0t] Scenario 2 - 0 to 1", $time);
        d1_in <= 1'b0;
        repeat (4) @(posedge dclk);
        d1_in <= 1'b1;
        check_latency(d1_out_v, 1'b1, 2, "Scenario 2 - 0 to 1");

        // Scenario 3: a 1 to 0 change reaches the output after 2 dclk cycles
        $display("[%0t] Scenario 3 - 1 to 0", $time);
        @(posedge dclk);
        d1_in <= 1'b0;
        check_latency(d1_out_v, 1'b0, 2, "Scenario 3 - 1 to 0");

        // Scenario 4: comb_synchronizer adds one source flop before the 2 destination flops
        $display("[%0t] Scenario 4 - source flop", $time);
        c_in <= 1'b1;
        repeat (6) @(posedge dclk); // let c_out settle at 1
        @(posedge sclk);
        c_in <= 1'b0;
        @(posedge sclk); // the source flop takes the new value here
        check_latency(c_out_v, 1'b0, 2, "Scenario 4 - 1 sclk edge + 2 dclk cycles");

        // Scenario 5: a glitch shorter than one sclk period never reaches the output
        $display("[%0t] Scenario 5 - glitch filtered by the source flop", $time);
        c_in <= 1'b1;
        repeat (6) @(posedge dclk); // let c_out settle at 1
        @(posedge sclk);
        #2 c_in = 1'b0; // glitch between two sclk edges
        #2 c_in = 1'b1;
        begin
            int bad;
            bad = 0;
            repeat (5) begin
                @(posedge dclk); #1;
                if (c_out !== 1'b1) bad++;
            end
            if (bad != 0) begin
                $error("[%0t] Scenario 5: the glitch reached c_out", $time);
                errors++;
            end else $display("[%0t] PASS: Scenario 5 - glitch filtered", $time);
        end

        repeat (5) @(posedge dclk);
        if (errors == 0) $display("TEST PASSED");
        else $display("TEST FAILED - %0d errors", errors);
        $finish;
    end

    property p_two_cycle_delay;
        @(posedge dclk) disable iff (!d_reset_n)
        ($past(d_reset_n, 1) && $past (d_reset_n, 2)) |-> (d1_out == $past(d1_in, 2));
    endproperty

    assert property (p_two_cycle_delay)
        else begin $error("[%0t] ASSERT p_two_cycle_delay: d1_out=%b", $time, d1_out);
        errors++;
    end

    // coverage: the important situations really happened in the run
    C_d1_rise: cover property (
        @(posedge dclk) disable iff (!d_reset_n)
        $rose(d1_out)
    );
    C_d1_fall: cover property (
        @(posedge dclk) disable iff (!d_reset_n)
        $fell(d1_out)
    );
    C_c_fall: cover property (
        @(posedge dclk) disable iff (!d_reset_n)
        $fell(c_out)
    );

    //Watchdog: stop a stuck test
    initial begin 
        #10us;
        $error("[%0t] WATCHDOG: test did not finish", $time);
        $finish;
    end

endmodule