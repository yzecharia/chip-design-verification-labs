import lab8_pkg::*;
import fifo_rgf_pkg::*;
import fifo_tb_pkg::*;
module tb_fifo;

    bit clk = '0; always #5 clk = !clk;
    logic reset_n = '0;

    fifo_if fif (.clk(clk));

    fifo dut (
        .clk(clk),
        .reset_n(reset_n),
        .push(fif.push),
        .pop(fif.pop),
        .clear(fif.clear),
        .wr_data(fif.wr_data),
        .af_thresh(fif.af_thresh),
        .ae_level(fif.ae_level),
        .rd_data(fif.rd_data),
        .empty(fif.empty),
        .full(fif.full),
        .almost_empty(fif.almost_empty),
        .almost_full(fif.almost_full),
        .half_full(fif.half_full),
        .internal_err(fif.internal_err)
    );

    mailbox #(fifo_txn) mb;
    fifo_driver drv;
    fifo_monitor mon;
    fifo_scoreboard sb;

    initial begin
        mb = new();
        drv = new(fif.driver);
        mon = new(fif.monitor, mb);
        sb = new(mb);

        fork
            mon.run_monitor();
            sb.scoreboard();
        join_none

        reset_n = '0; drv.reset(); @(posedge clk);
        reset_n <= '1;

        for(int i=0; i<=FIFO_DEPTH; i++) begin
            drv.push(i);
        end

        repeat(FIFO_DEPTH) drv.pop();

        drv.set_ae_level(1); drv.set_af_thresh(6);
     
        for(int i=0; i<=FIFO_DEPTH; i++) begin
            drv.push(i);
        end
        drv.clear();
        repeat(3) drv.pop();


        for(int i=0; i<=FIFO_DEPTH; i++) begin
            drv.push(i);
        end
        repeat(FIFO_DEPTH) drv.pop();
        repeat(2) @(posedge clk);



        $finish;

    end

endmodule
