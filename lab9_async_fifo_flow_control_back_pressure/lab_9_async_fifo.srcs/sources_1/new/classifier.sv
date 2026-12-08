import lab9_pkg::*;

module classifer (
    input logic clk, reset_n,
    input parsed_msg_t msg_in,
    input logic error,
    output parsed_msg_t msg
);

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) msg <= '0;
        else if (!error && msg_in.msg_valid) msg <= msg_in;
        else msg.msg_valid <= '0;
    end

endmodule
