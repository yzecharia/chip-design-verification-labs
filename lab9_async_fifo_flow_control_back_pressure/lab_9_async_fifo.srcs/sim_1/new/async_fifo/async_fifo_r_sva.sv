import lab9_pkg::*;
module async_fifo_r_sva #(
    parameter int ADDR_WIDTH = $clog2(FIFO_DEPTH)
) (
    input logic clk, reset_n,
    input logic [ADDR_WIDTH:0] r_ptr_grey, r_ptr_bin,
    input logic empty, r_inc, clear
);

    sequence s_pop_on_empty;
        r_inc && empty && !clear;
    endsequence

    property p_no_rptr_move_on_empty;
        @(posedge clk)
        disable iff(!reset_n)
        s_pop_on_empty |=> (r_ptr_bin === $past(r_ptr_bin));
    endproperty

    A_no_rptr_move_on_empty: assert property(p_no_rptr_move_on_empty) 
        else $error("[%t] A_no_rptr_move_on_empty: r_ptr changes in a no change situation (pop and empty)", $time);

    C_no_rptr_move_on_empty: cover property(
        @(posedge clk)
        disable iff(!reset_n)
        (s_pop_on_empty)
    );

    property p_rptr_grey_ones;
        @(posedge clk) 
        disable iff (!reset_n)
        !$past(clear) |-> $countones(r_ptr_grey ^ $past(r_ptr_grey)) <= 1;
    endproperty

    // A_rptr_grey: assert property(p_rptr_grey_ones)
    //     else $error("[%t] A_rptr_grey: r_ptr_grey changed more then 1 bit", $time);

    C_rptr_grey: cover property(
        @(posedge clk)
        disable iff(!reset_n)
        r_ptr_grey != $past(r_ptr_grey)
    );

endmodule
