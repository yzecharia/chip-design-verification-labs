module cdc_r2w_cluster (
    input logic rclk, r_reset_n,
    input logic wclk, w_reset_n,
    input logic almost_empty,
    output logic almost_empty_sync
);

    // 1. almost_empty - Combinational single level, Needs comb Syncronizer
    comb_synchronizer #(.RESET_VAL(1)) almost_empty_sync_i (
        .sclk(rclk),
        .s_reset_n(r_reset_n),
        .dclk(wclk),
        .d_reset_n(w_reset_n),
        .s_signal_in(almost_empty),
        .d_singal_sync(almost_empty_sync)
    );

endmodule
