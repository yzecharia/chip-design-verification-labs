import lab9_pkg::*;
module grey2bin #(
    parameter WIDTH = $clog2(FIFO_WIDTH)
) (
    input logic [WIDTH-1:0] grey_in,
    output logic [WIDTH-1:0] bin_out
);

    genvar i;
    generate
        assign bin_out[WIDTH-1] = grey_in[WIDTH-1];
        for (i = WIDTH-2; i >= 0; i--) begin
            assign bin_out[i] = bin_out[i+1] ^ grey_in[i];
        end
    endgenerate

    /*
        For verification can use: gray ^ (gray >> 1) ^ (gray >> 2) ...
    */

endmodule
