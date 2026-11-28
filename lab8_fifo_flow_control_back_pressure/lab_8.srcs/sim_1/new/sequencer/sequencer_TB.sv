import lab8_pkg::*;
import img_rgf_pkg::*;
import rgf_bus_tb_pkg::*;
import sequencer_pkg_TB::*;

module sequencer_TB;

    bit clk = '0; 
    logic reset_n = '0;
    always #5 clk = ! clk;

    localparam int IMG_W = 4;

    rgf_bus_if img_bus (.clk(clk));
    rgf_bus_if fifo_bus (.clk(clk));
    seq_side_if side (.clk(clk));

    sequencer dut (
        .clk(clk),
        .reset_n(reset_n),
        .img_if(img_bus.master),
        .fifo_if(fifo_bus.master),
        .parsed_msg(side.parsed_msg),
        .start_pulse(side.start_pulse),
        .busy(side.busy),
        .error(side.error),
        .col_cnt(side.col_cnt),
        .row_cnt(side.row_cnt),
        .rd_data(side.rd_data),
        .empty(side.empty),
        .almost_empty(side.almost_empty),
        .almost_full(side.almost_full),
        .full(side.full),
        .busy_tx(side.busy_tx),
        .msg_done(side.msg_done),
        .rts(side.rts),
        .cnt_pulse(side.cnt_pulse),
        .rom_cnt_max(side.rom_cnt_max),
        .rom_addr(side.rom_addr),
        .col_sel(side.col_sel),
        .load(side.load),
        .push(side.push),
        .pop(side.pop),
        .clear(side.clear),
        .tx_msg(side.tx_msg),
        .seq_start(side.seq_start)
    );

    assign img_bus.rdata = (img_bus.cs && img_bus.ren) ? 32'hAAAA_0000 : '0;
    assign fifo_bus.rdata = (fifo_bus.cs && fifo_bus.ren) ? 32'hBBBB_0000 : '0;

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            side.col_cnt <= '0;
            side.row_cnt <= '0;
        end else if (side.start_pulse) begin
            side.col_cnt <= '0;
            side.row_cnt <= '0;
        end else if (side.cnt_pulse) 
            if (side.col_cnt == IMG_W-1) begin 
                side.col_cnt <= '0;
                side.row_cnt <= side.row_cnt + 1'b1;
            end else 
                side.col_cnt <= side.col_cnt + 1'b1;
    end

    logic [FIFO_WIDTH-1:0] fifo_queue[$];
    int pix_val = 0;

    /* FIFO model (behavioral, queue based).
    // clear empties the queue. push adds pix_val (0,1,2...) to the back,
    pop removes from the front. push and pop can happen in the same cycle.*/
    always @(posedge clk) begin
        if (side.clear) begin
            fifo_queue.delete();
            pix_val = '0;
        end else begin
            if (side.push) begin
                fifo_queue.push_back(pix_val);
                pix_val ++;
            end
            if(side.pop && fifo_queue.size() > 0) begin
                    fifo_queue.pop_front;
            end
        end 
    end

    // FIFO flags and next pixel, from the queue size (thresholds = FIFO RGF reset values)
    always_comb begin
        side.empty = (fifo_queue.size() == 0);
        side.almost_empty = (fifo_queue.size() <= 2);
        side.almost_full = (fifo_queue.size() >= 5);
        side.full = (fifo_queue.size() == 8);
        side.rd_data = (fifo_queue.size() > 0) ? fifo_queue[0] : '0;
    end

    mailbox #(rgf_bus_txn) fifo_mb;
    mailbox #(rgf_bus_txn) img_mb;
    mailbox #(tx_mac_msg_t) tx_mb;

    rgf_bus_monitor fifo_mon;
    rgf_bus_monitor img_mon;

    parser_driver prs_drv;
    tx_monitor tx_mon;
    tx_responder tx_rsp;

    task reset_dut ();
        $display ("reset begin");
        reset_n = '0;
        side.start_pulse = '0;
        side.parsed_msg = '0;
        side.busy = '0;
        side.error = '0;
        side.busy_tx = '0;
        side.msg_done = '0;
        repeat (3) @(posedge clk);
        reset_n <= 1'b1;
    endtask

    function void check_msg (tx_mac_msg_t got, tx_mac_msg_t exp, string name);
        if(got !== exp) begin
             $error ("[%t] %s FAIL | got=%h | exp=%h", $time, name, got, exp);
        end else 
            $display ("[%t] %s PASS", $time, name);
    endfunction

    initial begin 
        rgf_bus_txn txn;
        tx_mac_msg_t got, exp;

        fifo_mb = new();
        img_mb = new();
        tx_mb = new();

        img_mon = new(img_bus.monitor, img_mb);
        fifo_mon = new (fifo_bus.monitor, fifo_mb);

        prs_drv = new(side.driver);
        tx_mon = new(side.monitor, tx_mb);
        tx_rsp = new(side.driver);

        fork
        img_mon.run_monitor();
        fifo_mon.run_monitor();
        tx_mon.run_monitor();
        tx_rsp.run_responder();
        join_none

        reset_dut();

        /* T1: write goes only to the selected RGF addr byte 2 selects the RGF: 0 = IMG, 1 = FIFO. Bytes 1:0 are the offset.*/
        prs_drv.send_cmd(WRITE_CMD, 24'h000008, 48'h1234);
        img_mb.get(txn);
        if (txn.kind !== RGF_BUS_WRITE || txn.addr !== 16'h0008 || txn.data !== 32'h0000_1234)
            $error("[%t] T1 IMG write FAIL | kind=%s addr=%h data=%h", $time, txn.kind.name(), txn.addr, txn.data);
        else
            $display("[%t] T1 IMG write PASS", $time);

        prs_drv.send_cmd(WRITE_CMD, 24'h010004, 48'h5678);
        fifo_mb.get(txn);
        if (txn.kind !== RGF_BUS_WRITE || txn.addr !== 16'h0004 || txn.data !== 32'h0000_5678)
            $error("[%t] T1 FIFO write FAIL | kind=%s addr=%h data=%h", $time, txn.kind.name(), txn.addr, txn.data);
        else
            $display("[%t] T1 FIFO write PASS", $time);

        repeat (2) @(posedge clk);
        if (img_mb.num() != 0 || fifo_mb.num() != 0)
            $error("[%t] T1 FAIL | a write reached the wrong RGF", $time);

        // T2: read -> reply message to TX, rts high then low 
        prs_drv.send_cmd(READ_CMD, 24'h000004, '0);
        img_mb.get(txn);
        if (txn.kind !== RGF_BUS_READ || txn.data !== 32'hAAAA_0000)
            $error("[%t] T2 bus read FAIL | kind=%s data=%h", $time, txn.kind.name(), txn.data);

        tx_mb.get(got);
        if (side.rts !== 1'b1) $error("[%t] T2 FAIL | rts is low while the reply is sent", $time);
        // {R 00 00 04 , V 00 AA AA , V 00 00 00}
        exp = {MSG_START_VAL, R_VAL, 24'h000004, COMMA_VAL,
            V_VAL, 8'h00, 16'hAAAA, COMMA_VAL,
            V_VAL, 8'h00, 16'h0000, MSG_CLOSE_VAL};
        check_msg(got, exp, "T2 read reply");

        repeat (30) @(posedge clk);
        if (side.rts !== 1'b0) $error("[%t] T2 FAIL | rts still high after the reply", $time);
        else                   $display("[%t] T2 rts PASS", $time);

        //T3: short image, 8 pixels start_pulse first (clears FIFO and counters), busy one cycle later, like img_rgf
        @(posedge clk);
        side.start_pulse <= 1'b1;
        @(posedge clk);
        side.start_pulse <= 1'b0;
        side.busy        <= 1'b1;

        for (int i = 0; i < 8; i++) begin
            tx_mb.get(got);
            // {R row , C col , P pixel}, pixel = value pushed by the FIFO model
            exp = {MSG_START_VAL, R_VAL, 24'(i / IMG_W), COMMA_VAL,
                C_VAL, 24'(i % IMG_W), COMMA_VAL,
                P_VAL, 24'(i), MSG_CLOSE_VAL};
            check_msg(got, exp, $sformatf("T3 pixel %0d", i));
        end
        side.busy <= 1'b0;

        repeat (30) @(posedge clk);
        $display("[%t] TEST DONE", $time);
        $finish;
    end

    // Watchdog: stop if a mailbox get() waits forever
    initial begin
        #1ms;
        $fatal(1, "[%t] TIMEOUT", $time);
    end

    // Back-pressure: no new ROM word is loaded while the FIFO is almost full
    property p_no_load_when_af;
        @(posedge clk) disable iff (!reset_n)
        side.load |-> !side.almost_full;
    endproperty

    // Never pop an empty FIFO
    property p_no_pop_when_empty;
        @(posedge clk) disable iff (!reset_n)
        side.pop |-> !side.empty;
    endproperty

    // While an image is sent, rts tells the PC to stop sending commands
    property p_rts_when_busy;
        @(posedge clk) disable iff (!reset_n)
        side.busy |-> side.rts;
    endproperty

    a_no_load_when_af: assert property (p_no_load_when_af)
        else $error("[%t] ASSERT: load while almost_full", $time);
    a_no_pop_when_empty: assert property (p_no_pop_when_empty)
        else $error("[%t] ASSERT: pop while FIFO is empty", $time);
    a_rts_when_busy: assert property (p_rts_when_busy)
        else $error("[%t] ASSERT: busy is high but rts is low", $time);

    endmodule

