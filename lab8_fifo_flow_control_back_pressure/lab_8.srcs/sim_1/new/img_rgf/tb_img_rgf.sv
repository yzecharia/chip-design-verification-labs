import lab8_pkg::*;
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
        .fifo_internal_error(side_bus.dut_in.fifo_internal_error),
        .fifo_empty(side_bus.dut_in.fifo_empty),
        .rom_cnt_max(side_bus.dut_in.rom_cnt_max),
        .busy_tx(side_bus.dut_in.busy_tx),
        .row_cnt(side_bus.dut_out.row_cnt),
        .col_cnt(side_bus.dut_out.col_cnt),
        .start_pulse(side_bus.dut_out.start_pulse),
        .complete(side_bus.dut_out.complete),
        .error(side_bus.dut_out.error),
        .busy(side_bus.dut_out.busy)
    );

    rgf_bus_txn data_out;
    mailbox #(rgf_bus_txn) mb;
    rgf_bus_driver bus_drv;
    rgf_bus_monitor bus_mon;
    img_rgf_non_bus_driver side_drv;
    img_rgf_non_bus_monitor side_mon;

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

        // start the test
        // 1. reset dut
        reset_dut();

        // 2. Start a full cycle
        drive_start();
        mb.get(data_out);
        // pluse cnt for 256x256 times
        repeat(5*5) side_drv.drive_cnt_pulse();

        //read comlete to check it is 1;
        bus_drv.drive_read(rgf_addr'(IMG_TX_MONITOR_ADDR));
        mb.get(data_out);
        assert(data_out.data === rgf_data'(img_tx_monitor_t'{busy:1'b0, error:1'b0, complete:1'b1, col_cnt:'0, row_cnt:10'd5})) else $error("[%t] TB_IMG_RGF: ERROR: Invlaid values for img_tx_monitor reg after full cycle | img_tx_monitor=%p", $time, img_tx_monitor_t'(data_out.data));

        // 3. start and error
        drive_start();
        mb.get(data_out);
        repeat(5) side_drv.drive_cnt_pulse();
        side_drv.set_fifo_internal_error(1);
        side_drv.set_fifo_internal_error(0);
        bus_drv.drive_read(rgf_addr'(IMG_TX_MONITOR_ADDR));
        mb.get(data_out);
        assert(data_out.data === rgf_data'(img_tx_monitor_t'{busy:1'b0, error:1'b1, complete:1'b0, col_cnt:10'd0, row_cnt:10'd1})) else $error("[%t] TB_IMG_RGF: ERROR: Invalid values for img_tx_monitor reg after fifo_internal_error | img_tx_monitor=%p", $time, img_tx_monitor_t'(data_out.data));

        repeat(5) @(posedge clk);


        $finish;

    end

    //Simulator failing on properties?? why


    // property p_start_is_pulse;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     (side_bus.dut_out.start_pulse) |=> (!side_bus.dut_out.start_pulse);
    // endproperty

    // property p_start_on;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     ((bus.cs && bus.wen && (bus.addr==IMG_CTRL_ADDR) && (bus.wdata==rgf_data'(1))) && !side_bus.dut_out.busy && !side_bus.dut_out.complete && !side_bus.dut_out.error) |=> side_bus.dut_out.start_pulse;
    // endproperty

    // property p_start_off;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     ((bus.cs && bus.wen && (bus.addr==IMG_CTRL_ADDR) && (bus.wdata==rgf_data'(1))) && (side_bus.dut_out.busy || side_bus.dut_out.complete || side_bus.dut_out.error)) |=> !side_bus.dut_out.start_pulse;
    // endproperty

    // property p_start_col_row_zero;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     (side_bus.dut_out.start_pulse) |=> (side_bus.dut_out.col_cnt == '0) && (side_bus.dut_out.row_cnt == '0); 
    // endproperty

    // property p_busy_start;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     (side_bus.dut_out.start_pulse) |=> side_bus.dut_out.busy;
    // endproperty

    // property p_busy_off_complete_error;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     (side_bus.dut_out.complete || side_bus.dut_out.error) |=> !side_bus.dut_out.busy; 
    // endproperty

    // property p_busy_on;
    //     @(posedge clk)
    //     disable iff(!reset_n)
    //     (!side_bus.dut_out.complete && !side_bus.dut_out.error && side_bus.dut_out.busy) |=> side_bus.dut_out.busy; 
    // endproperty

    // // ROC regs
    // property p_error_r0c;
    //     @(posedge clk) disable iff(!reset_n)
    //     (side_bus.dut_out.error && (bus.cs && bus.ren && bus.addr==IMG_TX_MONITOR_ADDR)) |=> !side_bus.dut_out.error;
    // endproperty

    // property p_complete_r0c;
    //     @(posedge clk) disable iff(!reset_n)
    //     (side_bus.dut_out.complete && (bus.cs && bus.ren && bus.addr==IMG_TX_MONITOR_ADDR)) |=> !side_bus.dut_out.complete;
    // endproperty

    // assert property (p_start_is_pulse)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_start_is_pulse: start_pulse is high for more than one cycle", $time);
    // assert property (p_start_on)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_start_on: no start_pulse one cycle after an accepted start write", $time);
    // assert property (p_start_off)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_start_off: start_pulse after a start write while not ready", $time);
    // assert property (p_start_col_row_zero)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_start_col_row_zero: col_cnt / row_cnt are not 0 one cycle after start_pulse", $time);
    // assert property (p_busy_start)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_busy_start: busy is not 1 one cycle after start_pulse", $time);
    // assert property (p_busy_off_complete_error)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_busy_off_complete_error: busy is still 1 one cycle after complete or error", $time);
    // assert property (p_busy_on)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_busy_on: busy dropped without complete or error", $time);
    // assert property (p_error_r0c)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_error_r0c: error is not cleared after a read of img_tx_monitor", $time);
    // assert property (p_complete_r0c)
    //     else $error("[%t] TB_IMG_RGF: ASSERT p_complete_r0c: complete is not cleared after a read of img_tx_monitor", $time);

endmodule
