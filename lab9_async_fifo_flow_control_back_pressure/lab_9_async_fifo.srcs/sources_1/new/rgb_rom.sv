`include "lab9_definitions.svh"
import lab9_pkg::*;

module rgb_rom #(
    parameter int WIDTH = ROM_WORD_WIDTH,
    parameter int DEPTH = ROM_DEPTH,
    parameter int ADDR_W = ROM_ADDR_WIDTH,
    parameter string R_MEM_FILE = `RED_MEM_FILE,
    parameter string G_MEM_FILE = `GREEN_MEM_FILE,
    parameter string B_MEM_FILE = `BLUE_MEM_FILE
)(
    input logic clk,
    input logic [ADDR_W-1:0] addr, 
    output logic [NUM_CH-1:0][WIDTH-1:0] rom_data
);

    genvar i;
    generate 
        for (i = 0; i < NUM_CH; i++) begin : g_rom
            localparam string FILE = (i == 2) ? R_MEM_FILE : 
                                     (i == 1) ? G_MEM_FILE : B_MEM_FILE;
            ROM #(
                .WIDTH(WIDTH),
                .DEPTH(DEPTH),
                .ADDR_W(ADDR_W),
                .MEM_FILE(FILE)
            ) u_rom (
                .clk(clk),
                .addr(addr),
                .data_o(rom_data[i])
            );
        end 
    endgenerate

endmodule