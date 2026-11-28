interface uart_tb_if (input logic clk);
    logic tx, rx, rts, cts;

    clocking drv @(posedge clk);
        default input #1step output #1step;
        output rx, cts;
        input tx, rts;
    endclocking

    clocking mon @(posedge clk);
        default input #1step output #1step;
        input rx, cts, tx, rts;
    endclocking

    modport pc (clocking drv);
    modport monitor(clocking mon);

endinterface : uart_tb_if
