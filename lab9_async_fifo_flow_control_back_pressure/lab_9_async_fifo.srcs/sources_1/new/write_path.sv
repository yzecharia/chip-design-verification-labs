import lab9_pkg::*;

module write_path (
    input logic clk, reset_n,
    input logic clear_pulse, // from fifo hanshake (is essentially start pulse from img_rgf)
    input logic almost_empty, almost_full,
    output logic rom_cnt_max,
    output logic push,
    output pixel_t pixel
);

    logic [ROM_ADDR_WIDTH-1:0] rom_addr;
    logic rom_rdy, rom_inc;
    assign rom_cnt_max = (rom_addr == ROM_DEPTH);
    rom_counter rom_counter_i (
        .clk(clk),
        .reset_n(reset_n),
        .start_pulse(clear_pulse),
        .rom_inc(rom_inc),
        .rom_addr(rom_addr),
        .rom_rdy(rom_rdy)
    );

    // Buffer controler
    logic load;
    logic [PX_IDX_WIDTH-1:0] col_sel;
    buffer_control buffer_ctrl_i (
        .clk(clk),
        .reset_n(reset_n),
        .almost_empty(almost_empty),
        .almost_full(almost_full),
        .clear_pulse(clear_pulse),
        .rom_rdy(rom_rdy), //TODO: Implement rom counter (each inc rom rdy pulse)
        .rom_cnt_max(rom_cnt_max), //TODO: From rom counter (when reached last line)
        .push(push),
        .load(load),
        .col_sel(col_sel),
        .rom_inc(rom_inc) //TODO: when implementing the rom counter inc with this pulse
    );

    //rgb_rom
    logic [NUM_CH-1:0][ROM_WORD_WIDTH-1:0] rom_data;
    rgb_rom rgb_rom_i(
        .clk(clk),
        .addr(rom_addr),
        .rom_data(rom_data)
    );

    //pixel_buffer
    pixel_buffer pixel_buffer_i(
        .clk(clk),
        .reset_n(reset_n),
        .rom_data(rom_data),
        .load(load),
        .col_sel(col_sel),
        .pixel_out(pixel)
    );

endmodule
