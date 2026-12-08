interface uart_if;
    logic tx, rx, rts, cts;

    

    modport fpga (
        output tx, rts,
        input rx, cts
    );

    modport pc (
        input tx, rts,
        output rx, cts
    );

endinterface : uart_if
