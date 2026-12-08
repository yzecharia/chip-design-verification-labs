import lab9_pkg ::*;

module tx_mac_TB;

    bit clk = '0;
    logic reset_n = '0;
    always #5 clk = !clk;

    tx_mac_msg_t msg;
    logic seq_start;
    logic phy_done;
    logic cts;
    logic msg_done;
    logic busy_tx;
    tx_phy_msg_t phy_msg;

    localparam int PHY_CYCLES = 5;

    tx_mac dut (
        .clk(clk),
        .reset_n(reset_n),
        .seq_start(seq_start),
        .msg(msg),
        .phy_done(phy_done),
        .cts(cts),
        .msg_done(msg_done),
        .busy_tx(busy_tx),
        .phy_msg(phy_msg)
    );

    int done_cnt = '0;
    logic [DATA_WIDTH-1:0] sent_q[$];

    initial begin
        phy_done = '0;
        forever begin 
            @(posedge clk);
            if(reset_n && phy_msg.start) begin 
                sent_q.push_back(phy_msg.data);
                repeat (PHY_CYCLES) @(posedge clk);
                phy_done <= 1;
                @(posedge clk);
                phy_done <= '0;
            end
        end
    end

    always @(posedge clk) begin
        if(msg_done)
            done_cnt <= done_cnt + 1'b1;
    end

    function tx_mac_msg_t make_msg(logic [7:0] base);
        for (int i = 0 ; i < MSG_BYTES ; i++) begin
            make_msg[i] = base + i;
        end
    endfunction

    task send_msg (tx_mac_msg_t m);
        @(posedge clk);
        msg <= m;
        seq_start <= 1'b1;
        @(posedge clk);
        seq_start <= '0;
    endtask

    task check_sent(tx_mac_msg_t exp, string name);
        static int err = 0;
        if(sent_q.size() !== MSG_BYTES) begin
            err ++;
        end else begin 
            for (int i = 0 ; i < MSG_BYTES ; i++)
                if(sent_q[i] !== exp[i])
                    err ++;
        end
        if(err !== 0) 
            $error ("[%t] %s FAIL | got %0d bytes: %p", $time, name, sent_q.size(), sent_q);
        else 
            $display ("[%t] %s PASS", $time, name);

        sent_q.delete();
    endtask

    initial begin 

        // reset
        msg = 0;
        seq_start = 0;
        cts = 0;
        repeat (3) @(posedge clk);
        reset_n <= 1;
        @(posedge clk);

        // T1 - normal message, ignore second message
        send_msg(make_msg(8'h10));
        repeat (10) @(posedge clk);
        send_msg(make_msg(8'hA0));
        wait (!busy_tx);
        check_sent(make_msg(8'h10), "T1 bytes in order");
        if (done_cnt != 1)
            $error ("[%t] T1 FAIL | msg_done pulses = %0d", $time, done_cnt);

        // T2 - cts in the middle of message
        send_msg(make_msg(8'h40));
        wait (sent_q.size() == 5); // waiting for 5 first bytes to be out
        cts <= 1'b1;
        repeat (60) @(posedge clk);
        if(sent_q.size() > 6 || !busy_tx) 
            $error ("[%t] T2 FAIL | bytes sent during CTS = %0d, busy_tx = %b", $time, sent_q.size(), busy_tx);
        cts <= '0;
        wait (!busy_tx);
        check_sent(make_msg(8'h40), "T2 complete after CTS");

        // T3 - CTS is high before message sent
        cts <= 1'b1;
        send_msg(make_msg(8'h70));
        repeat (70) @(posedge clk);
        if(sent_q.size() != 0) 
            $error ("[%t] T3 FAIL | %0d bytes sent while CTS was high", $time, sent_q.size());
        cts <= '0;
        wait(!busy_tx);
        check_sent(make_msg(8'h70), "T3 waits for CTS");

        repeat (5) @(posedge clk);

        $display(" [%t], TEST DONE", $time);
        $finish;
    end

    // Commented out: SPV TraceSim does not support |=> (Err 1107). The property passes in Vivado xsim.
    // property NO_START_ON_CTS;
    //     @(posedge clk) disable iff(!reset_n)
    //     cts |=> !phy_msg.start; //if CTS is high, next clk phy_msg.start will be low 
    // endproperty

    property DONE_WHILE_BUSY;
        @(posedge clk) disable iff(!reset_n)
        msg_done |-> busy_tx; //when msg_Done is high, busy_tx must be high also in the same clk
    endproperty

    // A_NO_START_ON_CTS: assert property (NO_START_ON_CTS)
    // else $error("[%t] Property FAIL | message has been sent while CTS was high", $time);
    
    A_DONE_WHILE_BUSY: assert property (DONE_WHILE_BUSY)
    else $error ("[%t] Property FAIL | msg_done while not busy", $time);

    initial begin
        #200us;
        $fatal (1, "[%t] TIMEOUT", $time);
    end



endmodule
