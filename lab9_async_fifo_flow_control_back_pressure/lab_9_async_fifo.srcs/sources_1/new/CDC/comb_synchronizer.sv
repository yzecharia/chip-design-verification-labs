import lab9_pkg::*;
module comb_synchronizer #(
    parameter RESET_VAL = 0
)(
    input logic sclk, s_reset_n,
    input logic dclk, d_reset_n,
    input logic s_signal_in,
    output logic d_singal_sync
);

    logic s_signal_reg;
    always_ff @(posedge sclk or negedge s_reset_n) begin
        if (!s_reset_n) s_signal_reg <= RESET_VAL;
        else s_signal_reg <= s_signal_in;
    end

    synchronizer #(.WIDTH(1), .RESET_VAL(RESET_VAL)) comb_synchronizer_i (
        .clk(dclk),
        .reset_n(d_reset_n),
        .data_in(s_signal_reg),
        .sync_out(d_singal_sync)
    );

endmodule
