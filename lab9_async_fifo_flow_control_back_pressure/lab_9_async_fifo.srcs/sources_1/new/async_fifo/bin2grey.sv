import lab9_pkg::*;
module bin2grey #(
    parameter WIDTH = $clog2(FIFO_WIDTH)
)(
    input logic [WIDTH-1:0] bin_in,
    output logic [WIDTH-1:0] grey_out
);

    genvar i;
    generate
        assign grey_out[WIDTH-1] = bin_in[WIDTH-1];
        for (i = WIDTH-2; i >= 0; i--) begin
            assign grey_out[i] = bin_in[i+1] ^ bin_in[i]; 
        end
    endgenerate

    /*
        For verification can use: bin_in ^(bin_in >> 1)
    */


endmodule
