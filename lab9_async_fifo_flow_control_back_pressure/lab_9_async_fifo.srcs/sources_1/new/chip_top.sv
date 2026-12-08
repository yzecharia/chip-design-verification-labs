import lab9_pkg::*;
import img_rgf_pkg::*;
import fifo_rgf_pkg::*; 

module chip_top (
    input logic clk, cpu_reset,
    input logic rx, cts,
    output logic tx, rts
); 


    chip_top_2clk chip_top_2clk_i (
        .wclk(clk),
        .rclk(clk),
        .cpu_reset(cpu_reset),
        .rx(rx),
        .cts(cts),
        .tx(tx),
        .rts(rts)
    );

endmodule
