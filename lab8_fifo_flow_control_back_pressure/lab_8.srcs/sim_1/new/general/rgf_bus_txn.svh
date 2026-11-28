class rgf_bus_txn;
    
    rgf_bus_kind_t kind;
    rgf_addr addr;
    rgf_data data;

    function new(input rgf_bus_kind_t kind, input rgf_addr addr, input rgf_data data);
        this.kind = kind;
        this.addr = addr;
        this.data = data;
    endfunction

endclass
