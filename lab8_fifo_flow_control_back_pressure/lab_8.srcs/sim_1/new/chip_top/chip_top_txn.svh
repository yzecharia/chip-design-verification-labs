class chip_top_txn;


    logic [15:0][7:0] txn;

    function new(logic [15:0][7:0] txn);
        this.txn = txn;
    endfunction



endclass
