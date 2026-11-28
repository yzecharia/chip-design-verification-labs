module pixel_buffer import lab8_pkg::*; (
    input logic clk, reset_n,
    input logic [NUM_CH-1:0][ROM_WORD_WIDTH-1:0] rom_data,
    input logic load,
    input logic [PX_IDX_WIDTH-1:0] col_sel,
    output pixel_t pixel_out
);
    //reg to Hold the 3 ROM words for the 4 push cycles
    logic [NUM_CH-1:0][ROM_WORD_WIDTH-1:0] data_reg;
    int start;

    always_ff @(posedge clk) begin // YUVAL: Removed async reset because of DRC RBOR-1 Warning, The rom has its own output registers, but they have sync reset and vivado wants to use them but can because we set a async reset so it creates new ffs instead of using the rom ones
        if (!reset_n) 
            data_reg <= '0;
        else if (load)
            data_reg <= rom_data;
    end

    always_comb begin
        start = (PX_PER_WORD - 1 - col_sel) * CH_WIDTH;
        pixel_out = '0;
        pixel_out.r = data_reg[2][start +: CH_WIDTH];
        pixel_out.g = data_reg[1][start +: CH_WIDTH];
        pixel_out.b = data_reg[0][start +: CH_WIDTH];
    end

    endmodule
