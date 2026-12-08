import lab9_pkg::*;
import fifo_rgf_pkg::*;
import rgf_bus_tb_pkg::*;

module fifo_rgf_TB;
    bit clk = '0;
    logic reset_n = '0;
    always #5 clk = !clk;

    rgf_bus_if bus (.clk(clk));
    fifo_flags_t flags_in;
    logic internal_err;
    logic [FIFO_LEVEL_WIDTH-1:0] af_thresh, ae_level;

    fifo_rgf DUT(
        .clk(clk),
        .reset_n(reset_n),
        .fifo_if(bus.slave),
        .flags_in(flags_in),
        .w_internal_err(1'b0),
        .r_internal_err(internal_err),
        .af_thresh(af_thresh),
        .ae_level(ae_level)
    );

    mailbox #(rgf_bus_txn) mb;
    rgf_bus_driver drv;
    rgf_bus_monitor mon;

// write a register and drop the monitor's write txn from the mailbox
    task write_reg (rgf_addr addr, rgf_data data);
        rgf_bus_txn txn;
        drv.drive_write(addr, data);
        mb.get(txn);
    endtask

    task read_check (rgf_addr addr, rgf_data exp, string name);
        rgf_bus_txn txn;
        drv.drive_read(addr);
        mb.get(txn);
        if(txn.data !== exp)
            $error ("[%t] %s FAIL | addr=%h, got=%h, exp=%h", $time, name, addr, txn.data, exp);
        else 
            $display ("[%t] %s Pass", $time, name);
    endtask

    initial begin

        mb = new();
        drv = new(bus.driver);
        mon = new(bus.monitor, mb);
        fork
            mon.run_monitor();
        join_none

        // reset
        flags_in = 0;
        internal_err = 0;
        bus.cs = 0;
        bus.wen = 0;
        bus.ren = 0;
        bus.addr = 0;
        bus.wdata = 0;
        repeat (3) @(posedge clk);
        reset_n <= 1'b1;
        @(posedge clk);

        // T1 - reset values (af_tresh = 5, ae_level = 3, no errors)
        read_check(FIFO_LEVELS_ADDR, 32'h53, "T1 levels reset");
        read_check(FIFO_ERR_ADDR, 32'h0, "T1 error reset");
        if(af_thresh != 5 || ae_level != 3)
            $error ("[%t] T1 FAIL | output af=%0d, ae=%0d", $time, af_thresh, ae_level);

        // T2 - fifo flags shows flags_in live
        flags_in <= '{empty:1'b0, full:1'b1, almost_empty:1'b1, almost_full:1'b0};
        @(posedge clk);
        read_check(FIFO_FLAGS_ADDR, 32'h6, "T2 flags");

        // T3 - valid writing
        write_reg(FIFO_LEVELS_ADDR, 32'h54);
        read_check(FIFO_LEVELS_ADDR, 32'h54, "T3 valid write");
        if(af_thresh != 5 || ae_level !=4)
            $error ("[%t] T3 FAIL | outputs af=%0d ae=%0d", $time, af_thresh, ae_level);

        // T4 - invalid write are rejected, the register keeps 0X54 from T3
        write_reg(FIFO_LEVELS_ADDR, 32'h33);
        read_check(FIFO_LEVELS_ADDR, 32'h54, "T4 reject af<=ae");
        write_reg(FIFO_LEVELS_ADDR, 32'h64);
        read_check(FIFO_LEVELS_ADDR, 32'h54, "T4 reject af too high");

        // T5 - internal_err is sticky and cleared on read (ROC)
        @(posedge clk) internal_err <= 1'b1;
        @(posedge clk) internal_err <= 1'b0;
        read_check(FIFO_ERR_ADDR, 32'h2, "T5 internal_err set");
        read_check(FIFO_ERR_ADDR, 32'h0, "T5 internal_err cleared");

        // T6 - unmapped address sets addr_err (bit 0), also R0C.
        read_check(16'h0008, 32'h0, "T6 unmapped read returns 0");
        read_check(FIFO_ERR_ADDR, 32'h1, "T6 addr_err set");
        read_check(FIFO_ERR_ADDR, 32'h0, "T6 addr_err cleared");

        repeat (5) @(posedge clk);

        $display(" [%t], TEST DONE", $time);
        $finish;

    end

    property LEVELS_VALID;
        @(posedge clk) disable iff(!reset_n)
        af_thresh > ae_level;
        endproperty

    A_LEVELS_VALID: assert property(LEVELS_VALID)
    else $error("[%t] Property FAIL | af_thresh=%0d is not above ae_level=%0d", $time, af_thresh, ae_level);

    initial begin
        #100us;
        $fatal (1, "[%t] TIMEOUT", $time);
    end
endmodule
