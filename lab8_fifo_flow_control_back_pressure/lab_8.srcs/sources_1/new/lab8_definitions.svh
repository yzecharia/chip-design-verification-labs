`ifndef LAB8_DEFINITIONS_SVH
`define LAB8_DEFINITIONS_SVH

`ifdef SIM
    `define BAUD_RATE 10000000
    `define IMG_WIDTH 4
    `define IMG_HEIGHT 4
    `define RED_MEM_FILE "red_hex_sim.mem"
    `define GREEN_MEM_FILE "green_hex_sim.mem"
    `define BLUE_MEM_FILE "blue_hex_sim.mem"
`else
    `define BAUD_RATE 1000000
    `define IMG_WIDTH 256
    `define IMG_HEIGHT 256
    `define RED_MEM_FILE "red_hex.mem"
    `define GREEN_MEM_FILE "green_hex.mem"
    `define BLUE_MEM_FILE "blue_hex.mem"
`endif 

`endif 
