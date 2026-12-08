/*
    Signals needed sync from write domain to read domain:
        1. rom_cnt_max
        2. full
        3. almost_full
        4. w_internal_err

*/
module cdc_w2r_cluster (
    input logic wclk, w_reset_n,
    input logic rclk, r_reset_n,
    input logic rom_cnt_max, full, almost_full, w_internal_err,
    output logic rom_cnt_max_sync, full_sync, almost_full_sync, w_internal_err_sync
);


    // 1. rom_cnt_max: A combinational single level hence needed a comb sync
    comb_synchronizer #(.RESET_VAL(1'b0)) rom_cnt_mac_sync_i (
        .sclk(wclk),
        .s_reset_n(w_reset_n),
        .dclk(rclk),
        .d_reset_n(r_reset_n),
        .s_signal_in(rom_cnt_max),
        .d_singal_sync(rom_cnt_max_sync)
    );

    // 2: full: A combinational single level hence needed a comb sync
    comb_synchronizer #(.RESET_VAL(1'b0)) full_sync_i (
        .sclk(wclk),
        .s_reset_n(w_reset_n),
        .dclk(rclk),
        .d_reset_n(r_reset_n),
        .s_signal_in(full),
        .d_singal_sync(full_sync)
    );

    // 3: almost_full A combinational single level hence needed a comb sync
    comb_synchronizer #(.RESET_VAL(1'b0)) almost_full_sync_i (
        .sclk(wclk),
        .s_reset_n(w_reset_n),
        .dclk(rclk),
        .d_reset_n(r_reset_n),
        .s_signal_in(almost_full),
        .d_singal_sync(almost_full_sync)
    );

    // 4: w_internal_err: Is a sticky level, hence can be 1 for more then 1 cycle or 1 cycle.
    // w_internal_err is flag in rgf's. and is a sticky their already.
    // So need to convert it to a pulse only when it rises from 0 -> 1 so that rgf can sample it and sticky it
    logic w_internal_err_sync_level;
    synchronizer #(.WIDTH(1), .RESET_VAL(0)) w_internal_err_sync_i (
        .clk(rclk),
        .reset_n(r_reset_n),
        .data_in(w_internal_err),
        .sync_out(w_internal_err_sync_level)
    );
    logic w_internal_err_sync_reg;
    always_ff @(posedge rclk or negedge r_reset_n) begin
        if (!r_reset_n) w_internal_err_sync_reg <= '0;
        else w_internal_err_sync_reg <= w_internal_err_sync_level;
    end
    assign w_internal_err_sync = !w_internal_err_sync_reg && w_internal_err_sync_level;



endmodule
