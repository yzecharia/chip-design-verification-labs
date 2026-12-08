class async_fifo_wtxn;

    rand logic [FIFO_WIDTH-1:0] wdata;
    fifo_w_in_t fw_in;
    fifo_w_out_t fw_out;

    function new(input fifo_w_in_t fw_in = '0, fifo_w_out_t fw_out = '0);
        this.fw_in = fw_in;
        this.fw_out = fw_out;
    endfunction

    function void post_randomize();
        this.fw_in.wdata = this.wdata;
    endfunction

endclass
