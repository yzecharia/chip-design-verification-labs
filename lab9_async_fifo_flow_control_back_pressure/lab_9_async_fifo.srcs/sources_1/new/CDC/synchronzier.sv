import lab9_pkg::*;
module synchronizer #(
    parameter WIDTH = $clog2(FIFO_WIDTH),
    parameter [WIDTH-1:0] RESET_VAL = WIDTH'(0)
)(
    input logic clk, reset_n,
    input logic [WIDTH-1:0] data_in, 
    output logic [WIDTH-1:0] sync_out
);

    (* ASYNC_REG = "TRUE" *) logic [WIDTH-1:0] prev, sync;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) {sync, prev} <= {2{RESET_VAL}};
        else {sync, prev} <= {prev, data_in};
    end
    assign sync_out = sync;

endmodule
