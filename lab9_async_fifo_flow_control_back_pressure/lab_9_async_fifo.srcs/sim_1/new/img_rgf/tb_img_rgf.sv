import lab9_pkg::*;
import img_rgf_pkg::*;
import rgf_bus_tb_pkg::*;
import img_rgf_tb_pkg::*;
module tb_img_rgf;

    bit clk = '0; always #5 clk = !clk;
    logic reset_n;


    // rgf_bus
    rgf_bus_if bus (.clk(clk));
    img_rgf_non_bus_if side_bus (.clk(clk));

    img_rgf #(.IMG_WIDTH(5), .IMG_HEIGHT(5)) dut (
        .clk(clk),
        .reset_n(reset_n),
        .img_if(bus.slave),
        .cnt_pulse(side_bus.dut_in.cnt_pulse),
        .w_internal_err(side_bus.dut_in.w_internal_err),
        .r_internal_err(side_bus.dut_in.r_internal_err),
        .fifo_empty(side_bus.dut_in.fifo_empty),
        .rom_cnt_max(side_bus.dut_in.rom_cnt_max),
        .busy_tx(side_bus.dut_in.busy_tx),
        .parser_error(side_bus.dut_in.parser_error),
        .row_cnt(side_bus.dut_out.row_cnt),
        .col_cnt(side_bus.dut_out.col_cnt),
        .start_pulse(side_bus.dut_out.start_pulse),
        .complete(side_bus.dut_out.complete),
        .error(side_bus.dut_out.error),
        .busy(side_bus.dut_out.busy),
        .clear_busy(side_bus.dut_in.clear_busy)
    );

    rgf_bus_txn data_out;
    mailbox #(rgf_bus_txn) mb;
    rgf_bus_driver bus_drv;
    rgf_bus_monitor bus_mon;
    img_rgf_non_bus_driver side_drv;
    img_rgf_non_bus_monitor side_mon;

    int errors = 0;

    task reset_dut();
        $display("[%t] TB_IMG_RGF: TASK reset_dut ", $time);
        reset_n = 0;  side_bus.dut_in = '0; bus.cs = '0; bus.wen = '0; bus.ren = '0; bus.addr = '0; bus.wdata = '0;
        side_bus.dut_in.fifo_empty = '1;
        repeat(3) @(posedge clk);
        reset_n <= '1;
    endtask : reset_dut

    task drive_start();
        $display("[%t] TB_IMG_RGF: Driving start reg", $time);
        bus_drv.drive_write(rgf_addr'(IMG_CTRL_ADDR), rgf_data'(1));
        mb.get(data_out);
    endtask

    // read one register through the bus and compare with the expected value
    task read_check(input rgf_addr addr, input rgf_data exp, input string name);
        bus_drv.drive_read(addr);
        mb.get(data_out);
        if (data_out.data !== exp) begin
            $error("[%t] TB_IMG_RGF: FAIL %s | addr=%h | got=%h | exp=%h", $time, name, addr, data_out.data, exp);
            errors++;
        end else
            $display("[%t] TB_IMG_RGF: PASS %s", $time, name);
    endtask


    initial begin
        // env build
        mb = new();
        bus_drv = new(bus.driver);
        bus_mon = new(bus.monitor, mb);
        side_drv = new(side_bus.driver);
        side_mon = new(side_bus.monitor);

        fork
            bus_mon.run_monitor();
            side_mon.run_monitor();
        join_none

        // Scenario 1: reset, all registers start from their reset values
        reset_dut();
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(0), "Scenario 1 - img_err is 0 after reset");

        // Scenario 2: a full 5x5 cycle ends with complete = 1 and busy = 0
        drive_start();
        repeat(5*5) side_drv.drive_cnt_pulse();
        read_check(rgf_addr'(IMG_TX_MONITOR_ADDR),
                   rgf_data'(img_tx_monitor_t'{busy:1'b0, error:1'b0, complete:1'b1, col_cnt:'0, row_cnt:10'd5}),
                   "Scenario 2 - img_tx_monitor after a full cycle");

        // Scenario 3: a write-side FIFO error during a run sets error and stops busy
        drive_start();
        repeat(5) side_drv.drive_cnt_pulse();
        side_drv.set_w_internal_err(1);
        side_drv.set_w_internal_err(0);
        read_check(rgf_addr'(IMG_TX_MONITOR_ADDR),
                   rgf_data'(img_tx_monitor_t'{busy:1'b0, error:1'b1, complete:1'b0, col_cnt:10'd0, row_cnt:10'd1}),
                   "Scenario 3 - img_tx_monitor after w_internal_err");

        // Scenario 4: a read-side FIFO error during a run sets error the same way
        drive_start();
        repeat(2) side_drv.drive_cnt_pulse();
        side_drv.set_r_internal_err(1);
        side_drv.set_r_internal_err(0);
        read_check(rgf_addr'(IMG_TX_MONITOR_ADDR),
                   rgf_data'(img_tx_monitor_t'{busy:1'b0, error:1'b1, complete:1'b0, col_cnt:10'd2, row_cnt:10'd0}),
                   "Scenario 4 - img_tx_monitor after r_internal_err");

        // Scenario 5: a parser error pulse sets parser_err, it stays until read, and the read clears it
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(0), "Scenario 5 - img_err is 0 before the parser error");
        side_drv.drive_parser_error();
        repeat(10) @(posedge clk);
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(img_err_t'{parser_err:1'b1, addr_err:1'b0}), "Scenario 5 - parser_err set and held");
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(0), "Scenario 5 - parser_err cleared by the read");

        // Scenario 6: parser_err and addr_err are independent, both show in one read and both clear
        bus_drv.drive_read(rgf_addr'(16'h0010));
        mb.get(data_out);
        side_drv.drive_parser_error();
        repeat(2) @(posedge clk);
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(img_err_t'{parser_err:1'b1, addr_err:1'b1}), "Scenario 6 - parser_err and addr_err together");
        read_check(rgf_addr'(IMG_ERR_ADDR), rgf_data'(0), "Scenario 6 - both cleared by the read");

        repeat(5) @(posedge clk);

        if (errors == 0) $display("TEST PASSED");
        else $display("TEST FAILED - %0d errors", errors);
        $finish;

    end

    //Simulator failing on properties?? why


    property p_start_is_pulse;
        @(posedge clk)
        disable iff(!reset_n)
        (side_bus.dut_out.start_pulse) |=> (!side_bus.dut_out.start_pulse);
    endproperty

    property p_start_on;
        @(posedge clk)
        disable iff(!reset_n)
        ((bus.cs && bus.wen && (bus.addr==IMG_CTRL_ADDR) && (bus.wdata==rgf_data'(1))) && !side_bus.dut_out.busy && !side_bus.dut_out.complete && !side_bus.dut_out.error) |=> side_bus.dut_out.start_pulse;
    endproperty

    property p_start_off;
        @(posedge clk)
        disable iff(!reset_n)
        ((bus.cs && bus.wen && (bus.addr==IMG_CTRL_ADDR) && (bus.wdata==rgf_data'(1))) && (side_bus.dut_out.busy || side_bus.dut_out.complete || side_bus.dut_out.error)) |=> !side_bus.dut_out.start_pulse;
    endproperty

    property p_start_col_row_zero;
        @(posedge clk)
        disable iff(!reset_n)
        (side_bus.dut_out.start_pulse) |=> (side_bus.dut_out.col_cnt == '0) && (side_bus.dut_out.row_cnt == '0);
    endproperty

    property p_busy_start;
        @(posedge clk)
        disable iff(!reset_n)
        (side_bus.dut_out.start_pulse) |=> side_bus.dut_out.busy;
    endproperty

    property p_busy_off_complete_error;
        @(posedge clk)
        disable iff(!reset_n)
        (side_bus.dut_out.complete || side_bus.dut_out.error) |=> !side_bus.dut_out.busy;
    endproperty

    property p_busy_on;
        @(posedge clk)
        disable iff(!reset_n)
        (!side_bus.dut_out.complete && !side_bus.dut_out.error && side_bus.dut_out.busy) |=> side_bus.dut_out.busy;
    endproperty

    // ROC regs
    property p_error_r0c;
        @(posedge clk) disable iff(!reset_n)
        (side_bus.dut_out.error && (bus.cs && bus.ren && bus.addr==IMG_TX_MONITOR_ADDR)) |=> !side_bus.dut_out.error;
    endproperty

    property p_complete_r0c;
        @(posedge clk) disable iff(!reset_n)
        (side_bus.dut_out.complete && (bus.cs && bus.ren && bus.addr==IMG_TX_MONITOR_ADDR)) |=> !side_bus.dut_out.complete;
    endproperty

    // parser_err: set by the pulse, held until a read of img_err, cleared by that read
    // a parser error in the same clock as the read wins (set has priority in the RTL)
    property p_parser_err_set;
        @(posedge clk) disable iff(!reset_n)
        side_bus.dut_in.parser_error |=> dut.img_err.parser_err;
    endproperty

    property p_parser_err_held;
        @(posedge clk) disable iff(!reset_n)
        (dut.img_err.parser_err && !(bus.cs && bus.ren && bus.addr==IMG_ERR_ADDR)) |=> dut.img_err.parser_err;
    endproperty

    property p_parser_err_r0c;
        @(posedge clk) disable iff(!reset_n)
        ((bus.cs && bus.ren && bus.addr==IMG_ERR_ADDR) && !side_bus.dut_in.parser_error) |=> !dut.img_err.parser_err;
    endproperty

    assert property (p_start_is_pulse)
        else $error("[%t] TB_IMG_RGF: ASSERT p_start_is_pulse: start_pulse is high for more than one cycle", $time);
    assert property (p_start_on)
        else $error("[%t] TB_IMG_RGF: ASSERT p_start_on: no start_pulse one cycle after an accepted start write", $time);
    assert property (p_start_off)
        else $error("[%t] TB_IMG_RGF: ASSERT p_start_off: start_pulse after a start write while not ready", $time);
    assert property (p_start_col_row_zero)
        else $error("[%t] TB_IMG_RGF: ASSERT p_start_col_row_zero: col_cnt / row_cnt are not 0 one cycle after start_pulse", $time);
    assert property (p_busy_start)
        else $error("[%t] TB_IMG_RGF: ASSERT p_busy_start: busy is not 1 one cycle after start_pulse", $time);
    assert property (p_busy_off_complete_error)
        else $error("[%t] TB_IMG_RGF: ASSERT p_busy_off_complete_error: busy is still 1 one cycle after complete or error", $time);
    assert property (p_busy_on)
        else $error("[%t] TB_IMG_RGF: ASSERT p_busy_on: busy dropped without complete or error", $time);
    assert property (p_error_r0c)
        else $error("[%t] TB_IMG_RGF: ASSERT p_error_r0c: error is not cleared after a read of img_tx_monitor", $time);
    assert property (p_complete_r0c)
        else $error("[%t] TB_IMG_RGF: ASSERT p_complete_r0c: complete is not cleared after a read of img_tx_monitor", $time);
    assert property (p_parser_err_set)
        else begin $error("[%t] TB_IMG_RGF: ASSERT p_parser_err_set: parser_err not set one cycle after parser_error", $time); errors++; end
    assert property (p_parser_err_held)
        else begin $error("[%t] TB_IMG_RGF: ASSERT p_parser_err_held: parser_err dropped without a read of img_err", $time); errors++; end
    assert property (p_parser_err_r0c)
        else begin $error("[%t] TB_IMG_RGF: ASSERT p_parser_err_r0c: parser_err not cleared after a read of img_err", $time); errors++; end

endmodule