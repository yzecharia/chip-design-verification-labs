import lab9_pkg::*;
module wclk_block #(
    parameter ADDR_WIDTH = $clog2(FIFO_DEPTH)
) (
    // from w domain
    input logic clk, reset_n,
    input logic w_inc, 
    input logic [ADDR_WIDTH:0] af_thresh,
    output logic [ADDR_WIDTH-1:0] w_ptr, // Binary address to the memory
    output logic [ADDR_WIDTH:0] w_ptr_grey, // The w_ptr in grey code form to sync
    output logic w_n,
    output logic full, almost_full, half_full,
    input logic clear_pulse,
    output logic w_internal_err,
    // from r domain
    input logic [ADDR_WIDTH:0] r_ptr_grey // The read pointer from r domain in grey code
);


    /*
        1. convert r_ptr to bin
        2. flags
        3. wr_ptr register
        4. b2g register
    */
    logic [ADDR_WIDTH:0] w_ptr_bin, w_ptr_comb;
    logic [ADDR_WIDTH:0] w_ptr_grey_comb;


    logic [ADDR_WIDTH:0] r_ptr_bin;
    grey2bin #(.WIDTH(ADDR_WIDTH+1)) g2b_w_i (
        .grey_in(r_ptr_grey),
        .bin_out(r_ptr_bin)
    );

    logic [ADDR_WIDTH:0] curr_size; assign curr_size = w_ptr_bin - r_ptr_bin;
    assign full = (w_ptr_bin[ADDR_WIDTH] != r_ptr_bin[ADDR_WIDTH]) && (w_ptr_bin[ADDR_WIDTH-1:0] == r_ptr_bin[ADDR_WIDTH-1:0]);
    assign almost_full = (curr_size >= (af_thresh));
    assign half_full = (curr_size >= 2**(ADDR_WIDTH-1));

    assign w_ptr_comb = w_ptr_bin + 1;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            w_ptr_bin <= '0;
            w_ptr_grey <= '0;
        end
        else if (clear_pulse) begin
            w_ptr_bin <= '0;
            w_ptr_grey <= '0;
        end
        else if (w_inc & !full) begin 
            w_ptr_bin <= w_ptr_comb;
            w_ptr_grey <= w_ptr_grey_comb;
        end
    end

    bin2grey #(.WIDTH(ADDR_WIDTH+1)) b2g_w_i (
        .bin_in(w_ptr_comb),
        .grey_out(w_ptr_grey_comb)
    );

    assign w_ptr = w_ptr_bin[ADDR_WIDTH-1:0];
    assign w_n = !w_inc || full;
    logic w_internal_err_comb;
    assign w_internal_err_comb = w_inc && full;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) w_internal_err <= '0;
        else if (w_internal_err_comb) w_internal_err <= '1;
        else if (clear_pulse) w_internal_err <= '0;
    end
endmodule
