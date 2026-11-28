import lab8_pkg::*;
import img_rgf_pkg::*;
import fifo_rgf_pkg::*; 

module chip_top (
    input logic clk, cpu_reset,
    input logic rx, cts,
    output logic tx, rts
); 

logic rst_meta, reset_n;

//reset synchonizer
always_ff @(posedge clk) begin // YUVAL: WARNING DRC REQP-1839, RAMB36 async control check
    {reset_n, rst_meta} <= {rst_meta, cpu_reset};
end

//interfaces
uart_if uart();
rgf_bus_if img_bus (.clk(clk));
rgf_bus_if fifo_bus (.clk(clk));

//uart_ if2board pins 
assign uart.rx = rx;
assign uart.cts = cts;
assign tx = uart.tx;
assign rts = uart.rts;

//uart_top
parsed_msg_t parsed_msg;
    tx_mac_msg_t tx_msg;
    logic seq_start, seq_rts;
    logic busy_tx, msg_done;
    uart_top uart_top_i(
        .clk(clk),
        .reset_n(reset_n),
        .seq_start(seq_start),
        .rts(seq_rts),
        .tx_msg(tx_msg),
        .uart(uart.fpga),
        .parsed_msg(parsed_msg),
        .busy_tx(busy_tx),
        .msg_done(msg_done)
    );

    //sequencer
    logic start_pulse, busy, error;
    logic [IMG_CNT_WIDTH-1:0] row_cnt, col_cnt;
    logic cnt_pulse, rom_cnt_max;
    logic [ROM_ADDR_WIDTH-1:0] rom_addr;
    logic [PX_IDX_WIDTH-1:0] col_sel;
    logic load;
    logic push, pop, clear;
    logic [FIFO_WIDTH-1:0] fifo_rd_data;
    logic empty, full, almost_empty, almost_full;
    sequencer sequencer_i(
        .clk(clk),
        .reset_n(reset_n),
        .parsed_msg(parsed_msg),
        .rts(seq_rts),
        .img_if(img_bus.master),
        .fifo_if(fifo_bus.master),
        .start_pulse(start_pulse),
        .busy(busy),
        .error(error),
        .row_cnt(row_cnt),
        .col_cnt(col_cnt),
        .cnt_pulse(cnt_pulse),
        .rom_cnt_max(rom_cnt_max),
        .rom_addr(rom_addr),
        .col_sel(col_sel),
        .load(load),
        .push(push),
        .pop(pop),
        .clear(clear),
        .rd_data(fifo_rd_data),
        .empty(empty),
        .almost_empty(almost_empty),
        .almost_full(almost_full),
        .full(full),
        .tx_msg(tx_msg),
        .seq_start(seq_start),
        .busy_tx(busy_tx),
        .msg_done(msg_done)
    );

    //img_rgf
    logic complete;   // not used by other blocks, kept for waveforms
    logic fifo_err;
    img_rgf img_rgf_i(
        .clk(clk),
        .reset_n(reset_n),
        .img_if(img_bus.slave),
        .cnt_pulse(cnt_pulse),
        .fifo_internal_error(fifo_err),
        .fifo_empty(empty),
        .rom_cnt_max(rom_cnt_max),
        .busy_tx(busy_tx),
        .row_cnt(row_cnt),
        .col_cnt(col_cnt),
        .start_pulse(start_pulse),
        .complete(complete),
        .error(error),
        .busy(busy)
    );

    //fifo_rgf
    fifo_flags_t fifo_flags;
    assign fifo_flags = '{empty:        empty,
                          full:         full,
                          almost_empty: almost_empty,
                          almost_full:  almost_full};
    logic [FIFO_LEVEL_WIDTH-1:0] ae_level, af_thresh;
    fifo_rgf fifo_rgf_i(
        .clk(clk),
        .reset_n(reset_n),
        .fifo_if(fifo_bus.slave),
        .flags_in(fifo_flags),
        .fifo_internal_error(fifo_err),
        .ae_level(ae_level),
        .af_thresh(af_thresh)
    );

    //rgb_rom
    logic [NUM_CH-1:0][ROM_WORD_WIDTH-1:0] rom_data;
    rgb_rom rgb_rom_i(
        .clk(clk),
        .addr(rom_addr),
        .rom_data(rom_data)
    );

    //pixel_buffer
    pixel_t pixel;
    pixel_buffer pixel_buffer_i(
        .clk(clk),
        .reset_n(reset_n),
        .rom_data(rom_data),
        .load(load),
        .col_sel(col_sel),
        .pixel_out(pixel)
    );

    //fifo
    logic half_full;  // not used by other blocks
    fifo fifo_i(
        .clk(clk),
        .reset_n(reset_n),
        .push(push),
        .pop(pop),
        .clear(clear),
        .wr_data(pixel),
        .af_thresh(af_thresh),
        .ae_level(ae_level),
        .rd_data(fifo_rd_data),
        .empty(empty),
        .full(full),
        .almost_empty(almost_empty),
        .almost_full(almost_full),
        .half_full(half_full),
        .internal_err(fifo_err)
    );

endmodule
