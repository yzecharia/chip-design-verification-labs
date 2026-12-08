import lab9_pkg::*;
import chip_top_tb_pkg::*;
module tb_chip_top;

    bit clk = '0; always #5 clk = !clk;
    logic reset_n = '0;

    uart_tb_if uif (.clk(clk));

    chip_top dut(
        .clk(clk),
        .cpu_reset(reset_n),
        .rx(uif.rx),
        .cts(uif.cts),
        .tx(uif.tx),
        .rts(uif.rts)
    );

    mailbox #(chip_top_txn) mb_rx, mb_tx;
    chip_top_driver drv;
    chip_top_monitor mon;
    chip_top_scoreboard sb;

    task reset();
        reset_n = '0; drv.reset(); @(posedge clk); reset_n <= '1;
        repeat(5) @(posedge clk);
    endtask

    task picture_test(output bit result);
        bit res;
        drv.write_start();
        do @(posedge clk); while (sb.pix_cnt != (IMG_HEIGHT * IMG_WIDTH));
        res = sb.check_and_reset();
        if (res) begin
            $display("[%t] TB_CHIP_TOP.PIC_TEST: Picture TEST PASS", $time);
            result = 1;
        end
        else begin
            $display("[%t] TB_CHIP_TOP.PIC_TEST: Picture TEST FAIL", $time);
            result = 0;
        end
    endtask

    task test_rts(output bit result);
        int msg_cnt_prv;
        result = 1;
        reset();
        repeat(10) begin
            msg_cnt_prv = sb.non_pic_msg;
            drv.send_cmd(READ_CMD, 24'b0);
            repeat(10) @(posedge clk); // Let the new command get to seq
            while (sb.non_pic_msg === msg_cnt_prv) begin 
                assert(uif.rts === '1) else begin
                    $error("[%t] TB_CHIP_TOP.RTS_TEST: RTS not 1 when fpga busy with cmd", $time);
                    result = 0;
                end
                @(posedge clk);
            end
            repeat(CLK_FREQ / BAUD_RATE) @(posedge clk); // Wait for rts to come down again
            assert(uif.rts === '0) else begin
                $error("[%t] TB_CHIP_TOP.RTS_TEST: RTS not 0 when fpga isnt busy", $time);
                result = 0;
            end
        end
        if (result) $display("[%t] TB_CHIP_TOP.RTS_TEST: TEST PASS", $time);
        else $display("[%t] TB_CHIP_TOP.RTS_TEST: TEST FAIL", $time);
    endtask

    task test_cts(output bit result);
        bit res, cts_check;
        int pix_cnt_prev;
        cts_check = 1;
        drv.write_start();
        repeat(5000) @(posedge clk);
        drv.set_cts(1);
        repeat(2000) @(posedge clk);
        pix_cnt_prev = sb.pix_cnt;
        repeat(2000) @(posedge clk);
        assert(pix_cnt_prev === sb.pix_cnt) else begin
            $error("[%t] TB_CHIP_TOP.CTS_TEST: Pixeles sent changed while cts is 1 | before=%d | after=%d", $time, pix_cnt_prev, sb.pix_cnt);
            cts_check = 0;
        end
        drv.set_cts(0);
        do @(posedge clk); while (sb.pix_cnt != (IMG_HEIGHT * IMG_WIDTH));
        res = sb.check_and_reset();
        if (res && cts_check) begin
            $display("[%t] TB_CHIP_TOP.CTS_TEST: CTS TEST PASS", $time);
            result = 1;
        end
        else begin
            $display("[%t] TB_CHIP_TOP.CTS_TEST: CTS TEST FAIL", $time);
            result = 0;
        end
    endtask

    initial begin
        bit results [string];
        mb_rx = new();
        mb_tx = new();
        drv = new(uif.pc);
        mon = new(uif.monitor, mb_rx, mb_tx);
        sb = new(mb_rx, mb_tx);

        fork 
            mon.run_monitor(); 
            sb.run_scoreboard();
        join_none

        reset();
        picture_test(results["pic_test"]);
        reset();
        test_cts(results["cts_test"]);
        test_rts(results["rts_test"]);
        foreach(results[key]) begin
            if (results[key] == 0) $fatal(1, "[%t] TB_CHIP_TOP: TEST FAIL | Test %s fail", $time, key);
        end
        $display("[%t] TB_CHIP_TOP: TEST PASS", $time);
        $finish;
    end

    initial begin
        repeat(300000) @(posedge clk);
        $error("[%t] TB_CHIP_TOP: Timout Error", $time);
        $finish;
    end



endmodule
