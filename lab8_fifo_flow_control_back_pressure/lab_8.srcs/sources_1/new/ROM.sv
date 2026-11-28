import lab8_pkg::*;

module ROM #(
    parameter int WIDTH = ROM_WORD_WIDTH,
    parameter int DEPTH = ROM_DEPTH,
    parameter int ADDR_W = ROM_ADDR_WIDTH,
    parameter string MEM_FILE = ""
)(
    input logic clk,
    input logic [ADDR_W-1:0] addr,
    output logic [WIDTH-1:0] data_o
);

    localparam int ROW_ADDR_W = $clog2(DEPTH);
    logic [WIDTH-1:0] mem [0:DEPTH-1];

    initial begin 
        $readmemh(MEM_FILE, mem, 0, DEPTH-1);
    end

    always_ff @(posedge clk) begin 
        data_o <= mem[addr[ROW_ADDR_W-1:0]];
    end

endmodule
