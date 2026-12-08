import lab9_pkg::*;
module rclk_block #(
    parameter ADDR_WIDTH = $clog2(FIFO_DEPTH)
) (
    // from r domain
    input logic clk, reset_n,
    input logic r_inc, 
    input logic [ADDR_WIDTH:0] ae_level,
    output logic [ADDR_WIDTH-1:0] r_ptr,
    output logic [ADDR_WIDTH:0] r_ptr_grey,
    output logic empty, almost_empty, r_internal_err,
    input logic clear,
    input logic clear_busy,
    // from w domain
    input logic [ADDR_WIDTH:0] w_ptr_grey
);

    logic [ADDR_WIDTH:0] r_ptr_bin, r_ptr_comb, r_ptr_grey_comb;

    logic [ADDR_WIDTH:0] w_ptr_bin;
    grey2bin #(.WIDTH(ADDR_WIDTH+1)) g2b_r_i (
        .grey_in(w_ptr_grey),
        .bin_out(w_ptr_bin)
    );

    assign empty = (w_ptr_bin == r_ptr_bin);
    assign almost_empty = ((w_ptr_bin - r_ptr_bin) <= ae_level);
    assign r_ptr_comb = r_ptr_bin + 1;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            r_ptr_bin <= '0;
            r_ptr_grey <= '0;
        end else if (clear) begin
            r_ptr_bin <= '0;
            r_ptr_grey <= '0;
        end else if (r_inc && !empty && !clear_busy) begin
            r_ptr_bin <= r_ptr_comb;
            r_ptr_grey <= r_ptr_grey_comb;
        end
    end

    bin2grey #(.WIDTH(ADDR_WIDTH+1)) b2g (
        .bin_in(r_ptr_comb),
        .grey_out(r_ptr_grey_comb)
    );

    assign r_ptr = r_ptr_bin[ADDR_WIDTH-1:0];
    assign r_internal_err = r_inc && empty;

endmodule
