import lab9_pkg::*;
module async_fifo_top #(
    parameter WIDTH = FIFO_WIDTH,
    parameter DEPTH = FIFO_DEPTH,
    localparam DEPTH_WIDTH = $clog2(DEPTH)
) (
    // w domain
    input logic wclk, w_reset_n,
    input logic push, 
    input logic [WIDTH-1:0] wdata,
    input logic [$clog2(DEPTH+1)-1:0] af_thresh,
    output logic full, almost_full, half_full, w_internal_err,
    output logic clear_pulse,
    // r domain
    input logic rclk, r_reset_n,
    input logic pop, clear,
    input logic [$clog2(DEPTH+1)-1:0] ae_level,
    output logic [WIDTH-1:0] rdata,
    output logic clear_busy, 
    output logic empty, almost_empty, r_internal_err
);

    function bit is_pow2(int depth);
        if (depth <= 1) return 0;
        else return !(depth & (depth-1));
    endfunction
    initial begin
        if (!is_pow2(DEPTH))
            $fatal(1, "[%t] FATAL: Fifo depth is not power of 2 or is in [1:0] | DEPTH=%d", $time, DEPTH);
    end

    logic w_n;
    logic [DEPTH_WIDTH-1:0] w_ptr, r_ptr;
    logic [DEPTH_WIDTH:0] w_ptr_grey, w_ptr_grey_sync, r_ptr_grey, r_ptr_grey_sync;
    logic hs_clear_busy;

    // Mem is on W domain, but shares a port with r domain
    mem_1r1w #(.MEM_WIDTH(WIDTH), .MEM_DEPTH(DEPTH)) fifo_mem_i (
        .clk(wclk),
        .cs_n(1'b0),
        .w_n(w_n),
        .w_addr(w_ptr),
        .r_addr(r_ptr),
        .w_data(wdata),
        .r_data(rdata)
    );

    handshake handshake_i(
        .src_clk(rclk),
        .src_reset_n(r_reset_n),
        .src_send(clear),
        .src_busy(hs_clear_busy),
        .dst_clk(wclk),
        .dst_reset_n(w_reset_n),
        .dst_pulse(clear_pulse)
    );
    assign clear_busy = hs_clear_busy;

    // W Domain:
    // wclk_block, r_ptr_grey synchronizer
    wclk_block #(.ADDR_WIDTH(DEPTH_WIDTH)) wclk_block_i (
        .clk(wclk),
        .reset_n(w_reset_n),
        .w_inc(push),
        .af_thresh(af_thresh),
        .w_ptr(w_ptr),
        .w_ptr_grey(w_ptr_grey),
        .w_n(w_n),
        .full(full),
        .almost_full(almost_full),
        .half_full(half_full),
        .clear_pulse(clear_pulse),
        .w_internal_err(w_internal_err),
        .r_ptr_grey(r_ptr_grey_sync)
    );

    synchronizer #(.WIDTH(DEPTH_WIDTH+1), .RESET_VAL((DEPTH_WIDTH+1)'(0))) r_ptr_grey_sync_i (
        .clk(wclk),
        .reset_n(w_reset_n),
        .data_in(r_ptr_grey),
        .sync_out(r_ptr_grey_sync)
    );

    //R Domain
    rclk_block #(.ADDR_WIDTH(DEPTH_WIDTH)) rclk_block_i (
        .clk(rclk),
        .reset_n(r_reset_n),
        .r_inc(pop),
        .ae_level(ae_level),
        .r_ptr(r_ptr),
        .r_ptr_grey(r_ptr_grey),
        .empty(empty),
        .almost_empty(almost_empty),
        .r_internal_err(r_internal_err),
        .clear(clear),
        .clear_busy(hs_clear_busy),
        .w_ptr_grey(w_ptr_grey_sync)
    );

    synchronizer #(.WIDTH(DEPTH_WIDTH+1), .RESET_VAL((DEPTH_WIDTH+1)'(0))) w_ptr_grey_sync_i (
        .clk(rclk),
        .reset_n(r_reset_n),
        .data_in(w_ptr_grey),
        .sync_out(w_ptr_grey_sync)
    );

endmodule
