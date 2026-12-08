import lab9_pkg::*;
module mem_1r1w #(
    parameter MEM_WIDTH = FIFO_WIDTH,
    parameter MEM_DEPTH = FIFO_DEPTH,
    localparam ADDR_WIDTH = $clog2(MEM_DEPTH)
) (
    input logic clk,
    input logic cs_n, w_n,
    input logic [ADDR_WIDTH-1:0] w_addr, r_addr,
    input logic [MEM_WIDTH-1:0] w_data,
    output logic [MEM_WIDTH-1:0] r_data
);

/*
    The Fifo MEMORY is coupled to the Write domain -> Uses its clock
        Thats because The read and write are independent and only the write needs a clk.
        On the read side there is always data on the bus

    This memory will be a LUT RAM, No need to wate FIFO_WIDTH*FIFO_DEPTH FF's for this + A mux tree for the output
    While the lut memory is the MUX tree.

    no reset on the memory (Have to write once before read anything)

    Can read and write to same address -> The read will show the value before the write then it will update after the right is finished

*/

    logic [MEM_WIDTH-1:0] mem [0:MEM_DEPTH-1];

    always_ff @(posedge clk) begin
        if (!cs_n && !w_n) mem[w_addr] <= w_data;
    end

    assign r_data = cs_n ? '0 : mem[r_addr];


endmodule
