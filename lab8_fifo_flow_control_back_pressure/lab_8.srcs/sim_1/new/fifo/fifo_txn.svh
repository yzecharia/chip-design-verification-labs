class fifo_txn;


    fifo_op_t op;
    fifo_out_t res;
    fifo_levels_t levels;

    function new(input fifo_op_t op, input fifo_out_t res, input fifo_levels_t levels);
        this.op = op;
        this.res = res;
        this.levels = levels;
    endfunction

endclass
