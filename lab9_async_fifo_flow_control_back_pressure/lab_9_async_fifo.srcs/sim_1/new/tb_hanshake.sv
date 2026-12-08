import lab9_pkg::*;

module tb_handshake;

    int src_period = 10;
    int dst_period = 10;

    task set_clocks(input int src, dest);
        src_period = src;
        dst_period = dest;

        reset();
    endtask

    bit src_clk = '0; initial forever #(src_period / 2) src_clk = !src_clk;
    bit dst_clk = '0; initial forever #(dst_period / 2) dst_clk = !dst_clk;

    logic src_reset_n, dst_reset_n;
    logic src_send, src_busy;
    logic dst_pulse;

    handshake dut (
        .src_clk(src_clk),
        .src_reset_n(src_reset_n),
        .src_send(src_send),
        .src_busy(src_busy),
        .dst_clk(dst_clk),
        .dst_reset_n(dst_reset_n),
        .dst_pulse(dst_pulse)
    );

    task reset_source();
        src_reset_n = '0;
        repeat(5) @(posedge src_clk);
        src_reset_n <= '1;
    endtask

    task reset_dest();
        dst_reset_n = '0;
        repeat(5) @(posedge dst_clk);
        dst_reset_n <= '1;
    endtask

    int send_cnt, pulse_cnt;
    task reset();
        src_send <= '0;
        send_cnt = 0;
        pulse_cnt = 0;
        fork
            reset_source();
            reset_dest();
        join
        assert(src_busy === '0) else $error("[%t] Invalid reset value for src_busy | exp=0 | actual=%b", $time, src_busy);
        assert(dst_pulse === '0) else $error("[%t] Invalid reset value for dst_pulse | exp=0 | acutal=%b", $time, dst_pulse);
    endtask


    bit pending;
    always @(posedge src_clk or negedge src_reset_n) begin
        if (!src_reset_n) pending <= '0;
        else if (src_send && !src_busy) begin
            send_cnt++;
            if (pending) $error("[%t] The previous send pulse was lost...", $time);
            else pending <= '1;
        end
    end
    always @(posedge dst_clk) begin
        if (dst_pulse) begin
            pulse_cnt++;
            if (!pending) $error("[%t] A pulse without a send, or a secound pulse", $time);
            else pending <= '0;
        end
    end

    task send();
        src_send <= '0;
        @(posedge src_clk);
        src_send <= '1;
        @(posedge src_clk);
        src_send <= '0;
    endtask


    task wait_idle(input int timeout, input bit exact = 1'b1);
        automatic int src_clk_cnt;
        automatic int busy_max;
        fork
            begin
                fork 
                    begin
                        do begin 
                            @(posedge src_clk); 
                            src_clk_cnt++;
                            if (exact && src_period == dst_period && dst_pulse) begin
                                assert(src_clk_cnt === 3) else $error("[%t] Latency error on the for dst_pulse, should be 3clks | actual=%0d", $time, src_clk_cnt);
                            end
                        end while(src_busy);
                        if (exact && src_period == dst_period) begin
                            assert(src_clk_cnt - 1 === 12) else $error("[%t] Latency error on busy. Should be set for 12 clks | actual=%0d", $time, src_clk_cnt - 1);
                        end else if (exact) begin
                            busy_max = 6 + (6 * dst_period + src_period - 1) / src_period;
                            assert(src_clk_cnt - 1 <= busy_max) else $error("[%t] Latency error on busy. Should be set for at most %0d clks | actual=%0d", $time, busy_max, src_clk_cnt - 1);
                        end
                    end
                    begin
                        repeat(timeout) @(posedge src_clk);
                        $fatal(1, "[%t] Timeout while waiting on src_busy...", $time);
                    end
                join_any
                disable fork;
            end 
        join
    endtask

    always @(posedge dst_clk) begin
        if (dst_pulse) assert(src_busy) else $error("[%t] Destination pulse arriaved with no stimules" ,$time);
    end

    task send_and_wait(input int timeout);
        send();
        wait_idle(timeout);
    endtask

    task final_check();
        assert(pulse_cnt === send_cnt) else $error("[%t] Amount of sends not equal to amount of pulses | sends=%0d | pulses=%0d", $time, send_cnt, pulse_cnt);
        assert(pending === 1'b0) else $error("[%t] Test ended with a send still pending", $time);
    endtask



    property p_pulse_one_cycle;
        @(posedge dst_clk)
        disable iff(!dst_reset_n)
        dst_pulse |=> !dst_pulse;
    endproperty
    a_pulse_one_cycle: assert property(p_pulse_one_cycle);

    property p_busy_rise_after_accepted_send;
        @(posedge src_clk)
        disable iff (!src_reset_n)
        (src_send && !src_busy) |=> src_busy;
    endproperty
    a_busy_rise_after_accepted_send: assert property(p_busy_rise_after_accepted_send);


    c_dst_pulse: cover property (
        @(posedge dst_clk) 
        disable iff (!dst_reset_n)
        (dst_pulse)
    );

    c_accepted_send: cover property (
        @(posedge src_clk)
        disable iff (!src_reset_n)
        (src_send && !src_busy)
    );

    c_send_while_busy: cover property (
        @(posedge src_clk)
        disable iff(!src_reset_n)
        (src_send && src_busy)
    );

    task run_basic_tests(input int timeout);
        int wait_cycles;

        send_and_wait(timeout);
        final_check();

        send_and_wait(timeout);
        repeat(10) @(posedge src_clk);
        send_and_wait(timeout);
        final_check();

        send_and_wait(timeout);
        send();
        wait_idle(timeout);
        final_check();

        send();
        repeat(2) @(posedge src_clk);
        send();
        wait_idle(timeout, 0);
        final_check();

        repeat(20) begin
            send();
            wait_idle(timeout);
            wait_cycles = $urandom_range(7,0);
            repeat(wait_cycles) @(posedge src_clk);
        end
        final_check();
    endtask

    task test_reset_in_the_middle(input int timeout);
        send();
        repeat(4) @(posedge src_clk);
        reset();
        repeat(30) @(posedge src_clk);
        final_check();
        send_and_wait(timeout);
        final_check();
    endtask

    initial begin
        set_clocks(10, 10);
        run_basic_tests(50);

        for(int i = 3; i<=9; i++) begin
            send();
            repeat(i) @(posedge src_clk);
            send();
            wait_idle(50, 0);
            final_check();
        end

        test_reset_in_the_middle(50);

        set_clocks(10, 36);
        run_basic_tests(50);

        set_clocks(36, 10);
        run_basic_tests(50);

        set_clocks(20, 22);
        run_basic_tests(50);
        test_reset_in_the_middle(50);

        $finish;
    end



endmodule
