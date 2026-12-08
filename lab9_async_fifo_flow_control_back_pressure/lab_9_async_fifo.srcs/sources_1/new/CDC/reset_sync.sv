module reset_sync (
    input logic clk, cpu_reset_n,
    output logic reset_n_sync
);

    (* ASYNC_REG = "TRUE" *) logic sync, meta;
    always_ff @(posedge clk or negedge cpu_reset_n) begin
        if (!cpu_reset_n) {sync, meta} <= '0;
        else {sync, meta} <= {meta, 1'b1};
    end

    assign reset_n_sync = sync;

endmodule
