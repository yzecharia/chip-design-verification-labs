`include "lab8_definitions.svh"
class chip_top_monitor;

    virtual uart_tb_if.monitor uif;
    mailbox #(chip_top_txn) mb_rx;
    mailbox #(chip_top_txn) mb_tx;

    localparam CYCLES_PER_BIT = CLK_FREQ / `BAUD_RATE;
    localparam MID_WAIT_CYCLES = CYCLES_PER_BIT / 2;

    function new(virtual uart_tb_if.monitor uif, mailbox #(chip_top_txn) mb_rx, mb_tx);
        this.uif = uif;
        this.mb_rx = mb_rx;
        this.mb_tx = mb_tx;
    endfunction

    /*
        Need to distinct between long write message and short read message:
            1. W: {WXXX,VXXX,VXXX}
            2. R: {RXXX}
                  012345
                  The difference I want to catch for the size is in byte 4.
                    (Because in byte 2 can maybe get a op that is not r or w then i dont know the size)
                    checking byte 5 tells me if the msg is over or i need to check 10 more bytes after it.
                    if ("}") msg_done 
                    else catch 10 more bytes  
    */

    task rx_mon();
        logic [15:0][7:0] msg;    
        chip_top_txn txn;
        forever begin 
            msg = '0;   
            foreach(msg[i]) begin
                @(negedge uif.mon.rx);
                repeat(MID_WAIT_CYCLES) @(uif.mon);
                get_byte_rx(msg[i]);
                if ((i==10) && (msg[i] === MSG_CLOSE_VAL)) break;
            end
            $display("[%t] CHIP_TOP_MON.RX_MON: New cmd sent to fpga...", $time);
            txn = new(msg);
            mb_rx.put(txn);
        end
    endtask

    task get_byte_rx(output logic[7:0] data);
        logic [9:0] frame;
        foreach(frame[i]) begin
            frame[9-i] = uif.mon.rx;
            if (!(i==0)) repeat(CYCLES_PER_BIT) @(uif.mon);
        end
        assert(frame[9] === 1'b1) else $error("[%t] CHIP_TOP_MON.GET_BYTE: Stop bit is not 1", $time);
        assert(frame[0] === 1'b0) else $error("[%t] CHIP_TOP_MON.GET_BYTE: Start bit is not 0", $time);
        data = frame[8:1];
    endtask

    task tx_mon();
        logic [15:0][7:0] msg;
        chip_top_txn txn;
        forever begin
            msg = '0;
            foreach(msg[i]) begin
                @(negedge uif.mon.tx);
                repeat(MID_WAIT_CYCLES) @(uif.mon);
                get_byte_tx(msg[i]);
            end
            $display("[%t] CHIP_TOP_MON.TX_MON: New msg being sent from fpga...", $time);
            txn = new(msg);
            mb_tx.put(txn);
        end
    endtask

    task get_byte_tx(output logic[7:0] data);
        logic [9:0] frame;
        foreach(frame[i]) begin
            frame[9-i] = uif.mon.tx;
            if (!(i==0)) repeat(CYCLES_PER_BIT) @(uif.mon);
        end
        assert(frame[9] === 1'b1) else $error("[%t] CHIP_TOP_MON.GET_BYTE: Stop bit is not 1", $time);
        assert(frame[0] === 1'b0) else $error("[%t] CHIP_TOP_MON.GET_BYTE: Start bit is not 0", $time);
        data = frame[8:1];
    endtask

    task run_monitor();
        $display("[%t] CHIP_TOP_MON: Starting monitor...", $time);
        fork
            rx_mon();
            tx_mon();
        join
    endtask

endclass
