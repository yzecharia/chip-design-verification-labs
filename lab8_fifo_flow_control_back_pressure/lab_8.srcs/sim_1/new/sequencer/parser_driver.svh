class parser_driver;

    virtual seq_side_if.driver vsif;

    function new(virtual seq_side_if.driver vif);
        vsif = vif;
    endfunction

    task send_cmd (input msg_type_t cmd_type,
                    input logic[ADDR_BYTES-1:0][DATA_WIDTH-1:0] addr,
                    input logic[DATA_BYTES-1:0][DATA_WIDTH-1:0] data);

        parsed_msg_t msg;
        msg.msg_valid = 1'b1;
        msg.msg_type = cmd_type;
        msg.msg_data.addr = addr;
        msg.msg_data.data = data;

        @(vsif.drv_cb); // align to the clocking event, so the msg_valid pulse lasts one full cycle
        $display("[%t] PARSER_DRV | %s | addr=%h | data=%h", $time, cmd_type.name(), addr, data);
        vsif.drv_cb.parsed_msg <= msg;
        @(vsif.drv_cb);
        vsif.drv_cb.parsed_msg <= '0;
    endtask
endclass