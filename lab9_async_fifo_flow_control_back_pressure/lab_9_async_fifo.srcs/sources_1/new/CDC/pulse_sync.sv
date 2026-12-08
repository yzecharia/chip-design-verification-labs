module pulse_sync #(
    parameter RESET_VAL = 0
)(
    input logic sclk, s_reset_n,
    input logic s_pulse,
    input logic dclk, d_reset_n,
    output logic d_pulse
);

    logic s_toggle;
    always_ff @(posedge sclk or negedge s_reset_n) begin
        if (!s_reset_n) s_toggle <= '0;
        else if (s_pulse) s_toggle <= !s_toggle; 
    end

    logic d_toggle_sync;
    synchronizer #(.WIDTH(1), .RESET_VAL(RESET_VAL)) toggle_sync_i (
        .clk(dclk),
        .reset_n(d_reset_n),
        .data_in(s_toggle),
        .sync_out(d_toggle_sync)
    );

    logic d_toggle_reg;
    always_ff @(posedge dclk or negedge d_reset_n) begin
        if (!d_reset_n) d_toggle_reg <= '0;
        else d_toggle_reg <= d_toggle_sync;
    end

    assign d_pulse = d_toggle_reg ^ d_toggle_sync;



endmodule
