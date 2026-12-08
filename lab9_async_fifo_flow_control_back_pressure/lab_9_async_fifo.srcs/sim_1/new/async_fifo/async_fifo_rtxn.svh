class async_fifo_rtxn;

    fifo_r_in_t fr_in;
    fifo_r_out_t fr_out;

    function new(fifo_r_in_t fr_in, fifo_r_out_t fr_out);
        this.fr_in = fr_in;
        this.fr_out = fr_out;
    endfunction

endclass
