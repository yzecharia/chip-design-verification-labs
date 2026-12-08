import lab9_pkg::*;
module async_fifo_w_sva #(
    parameter int ADDR_WIDTH = $clog2(FIFO_DEPTH)
) (
    input logic clk, reset_n, 
    input logic [ADDR_WIDTH:0] w_ptr_grey, w_ptr_bin,
    input logic w_inc, full, clear_pulse
);

    sequence s_push_on_full;
        w_inc && full & !clear_pulse;
    endsequence

    property p_wptr_grey_ones;
        @(posedge clk) 
        disable iff (!reset_n)
        !$past(clear_pulse) |-> $countones(w_ptr_grey ^ $past(w_ptr_grey)) <= 1;
    endproperty

    property p_no_wptr_move_on_full;
        @(posedge clk)
        disable iff (!reset_n )
        (s_push_on_full) |=> (w_ptr_bin === $past(w_ptr_bin));
    endproperty

    // A_wptr_grey: assert property(p_wptr_grey_ones) 
    //     else $error("[%t] A_wptr_grey: w_ptr_grey changed more then 1 bit", $time);

    A_no_wptr_move_on_full: assert property(p_no_wptr_move_on_full)
        else $error("[%t] A_no_wptr_move_on_full: w_ptr changed in a no change situation (push and full)", $time);


    C_wptr_grey: cover property(
        @(posedge clk)
        disable iff (!reset_n)
        w_ptr_grey != $past(w_ptr_grey)
    );

    C_no_wptr_move_on_full: cover property(
        @(posedge clk)
        disable iff (!reset_n)
        (s_push_on_full)
    );

endmodule
