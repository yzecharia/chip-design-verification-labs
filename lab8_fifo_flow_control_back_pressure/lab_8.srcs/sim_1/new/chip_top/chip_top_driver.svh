`include "lab8_definitions.svh"
class chip_top_driver;

    virtual uart_tb_if.pc uif;

    localparam CYCLES_PER_BIT = CLK_FREQ / `BAUD_RATE;

    function new(virtual uart_tb_if.pc uif);
        this.uif = uif;
    endfunction

    
    task reset();
        uif.drv.rx <= '1;
        uif.drv.cts <= '0;
    endtask


    // 1. send_cmd task
    task send_cmd(input msg_type_t cmd_type, input logic[23:0] addr, input logic [3:0][7:0] data = '0);
        case(cmd_type)
            WRITE_CMD: begin
                logic [15:0][7:0] cmd;
                cmd = {"{", "W", addr, ",", "V", 8'b0, data[3:2], ",", "V", 8'b0, data[1:0], "}"};
                $display("[%t] CHIP_TOP_DRV.SEND_CMD: Sending write cmd to fpga | addr=%h | data=%h", $time, addr, data);
                send(cmd, 16);
            end
            READ_CMD: begin
                logic[5:0][7:0] cmd;
                cmd = {"{", "R", addr, "}"};
                $display("[%t] CHIP_TOP_DRV.SEND_CMD: Sending read cmd to fpga | addr=%h", $time, addr);
                send(cmd, 6);
            end
            default:;
        endcase
    endtask

    task write_start();
        logic [15:0][7:0] cmd;
        $display("[%t] CHIP_TOP_DRV.WRITE_START: Sending start command to fpga..", $time);
        cmd = {"{", "W", 24'(IMG_CTRL_ADDR), ",", "V", 24'h0, ",", "V", 24'(IMG_START_WRITE_VAL), "}"};
        send(cmd, 16);
    endtask


    task send(input logic [15:0][7:0] cmd, input int cmd_size);
        logic [9:0] frame;
        @(uif.drv);
        uif.drv.rx <= '1;
        foreach(cmd[i]) begin
            if (i < cmd_size) begin
                while(uif.drv.rts) @(uif.drv); //if rts is 1 wait until its 0 else send the byte
                frame = {1'b1, cmd[i], 1'b0};
                foreach(frame[j]) begin
                    uif.drv.rx <= frame[9-j];
                    repeat(CYCLES_PER_BIT) @(uif.drv);
                end
            end
        end
        uif.drv.rx <= '1;
    endtask 
    
    task set_cts(input bit val);
        @(uif.drv);
        $display("[%t] CHIP_TOP_DRV.SET_CTS: Setting cts_n to: %s (%b)", $time, val?"ON":"OFF", val);
        uif.drv.cts <= val;
    endtask


endclass
