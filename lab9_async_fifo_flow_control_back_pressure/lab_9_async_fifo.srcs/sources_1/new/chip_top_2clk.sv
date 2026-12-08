import lab9_pkg::*;
import img_rgf_pkg::*;
import fifo_rgf_pkg::*; 

module chip_top_2clk (
    input logic wclk, rclk, cpu_reset,
    input logic rx, cts,
    output logic tx, rts
); 

logic w_reset_n, r_reset_n;
reset_sync w_domain_reset_sync_i (
    .clk(wclk),
    .cpu_reset_n(cpu_reset),
    .reset_n_sync(w_reset_n)
);
reset_sync r_domain_reset_sync_i (
    .clk(rclk),
    .cpu_reset_n(cpu_reset),
    .reset_n_sync(r_reset_n)
);


//interfaces
uart_if uart();
rgf_bus_if img_bus (.clk(rclk));
rgf_bus_if fifo_bus (.clk(rclk));

//uart_ if2board pins 
assign uart.rx = rx;
assign uart.cts = cts;
assign tx = uart.tx;
assign rts = uart.rts;

//uart_top (R DOMAIN)
    packet_cfg_t pkt_data;
    logic pkt_valid;
    tx_mac_msg_t tx_msg;
    logic seq_start, seq_rts;
    logic busy_tx, msg_done;
    uart_top uart_top_i(
        .clk(rclk),
        .reset_n(r_reset_n),
        .seq_start(seq_start),
        .rts(seq_rts),
        .tx_msg(tx_msg),
        .uart(uart.fpga),
        .pkt_data(pkt_data),
        .pkt_valid(pkt_valid),
        .busy_tx(busy_tx),
        .msg_done(msg_done)
    );

    //parser_cluster (R DOMAIN)
    parsed_msg_t parsed_msg;
    logic parser_error;
    parser_cluster parser_cluster_i (
        .clk(rclk),
        .reset_n(r_reset_n),
        .pkt_data(pkt_data),
        .pkt_valid(pkt_valid),
        .msg(parsed_msg),
        .error(parser_error)
    );

    //sequencer (R DOMAIN)
    logic start_pulse, busy, error;
    logic [IMG_CNT_WIDTH-1:0] row_cnt, col_cnt;
    logic cnt_pulse, rom_cnt_max;
    logic push, pop, clear;
    logic [FIFO_WIDTH-1:0] fifo_rd_data;
    logic empty, full, almost_empty, almost_full;
    logic clear_pulse, clear_busy;
    logic rom_cnt_max_sync, full_sync, almost_full_sync, w_internal_err_sync;
    logic almost_empty_sync;
    sequencer sequencer_i(
        .clk(rclk),
        .reset_n(r_reset_n),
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
        .pop(pop),
        .clear(clear),
        .rd_data(fifo_rd_data),
        .empty(empty),
        .full(full_sync),
        .clear_busy(clear_busy),
        .tx_msg(tx_msg),
        .seq_start(seq_start),
        .busy_tx(busy_tx),
        .msg_done(msg_done)
    );

    //img_rgf (R DOMAIN)
    logic complete;   // not used by other blocks, kept for waveforms
    logic w_internal_err, r_internal_err;
    img_rgf img_rgf_i(
        .clk(rclk),
        .reset_n(r_reset_n),
        .img_if(img_bus.slave),
        .cnt_pulse(cnt_pulse),
        .w_internal_err(w_internal_err_sync),
        .r_internal_err(r_internal_err),
        .fifo_empty(empty),
        .rom_cnt_max(rom_cnt_max_sync),
        .busy_tx(busy_tx),
        .parser_error(parser_error),
        .row_cnt(row_cnt),
        .col_cnt(col_cnt),
        .start_pulse(start_pulse),
        .complete(complete),
        .error(error),
        .busy(busy),
        .clear_busy(clear_busy)
    );

    //fifo_rgf (R DOMAIN)
    fifo_flags_t fifo_flags;
    assign fifo_flags = '{empty:        empty,
                          full:         full_sync,
                          almost_empty: almost_empty,
                          almost_full:  almost_full_sync};
    logic [FIFO_LEVEL_WIDTH-1:0] ae_level, af_thresh;
    fifo_rgf fifo_rgf_i(
        .clk(rclk),
        .reset_n(r_reset_n),
        .fifo_if(fifo_bus.slave),
        .flags_in(fifo_flags),
        .w_internal_err(w_internal_err_sync),
        .r_internal_err(r_internal_err),
        .ae_level(ae_level),
        .af_thresh(af_thresh)
    );

    //write_path (W DOMAIN)
    pixel_t pixel;
    write_path write_path_i(
        .clk(wclk),
        .reset_n(w_reset_n),
        .clear_pulse(clear_pulse),
        .almost_empty(almost_empty_sync),
        .almost_full(almost_full),
        .rom_cnt_max(rom_cnt_max),
        .push(push),
        .pixel(pixel)
    );

    //fifo
    logic half_full;  // not used by other blocks
    async_fifo_top async_fifo_i (
        .wclk(wclk),
        .w_reset_n(w_reset_n),
        .push(push),
        .wdata(pixel),
        .af_thresh(af_thresh),
        .full(full),
        .almost_full(almost_full),
        .half_full(half_full),
        .w_internal_err(w_internal_err),
        .clear_pulse(clear_pulse),
        .rclk(rclk),
        .r_reset_n(r_reset_n),
        .pop(pop),
        .clear(clear),
        .ae_level(ae_level),
        .rdata(fifo_rd_data),
        .clear_busy(clear_busy),
        .empty(empty),
        .almost_empty(almost_empty),
        .r_internal_err(r_internal_err)
    );

    //cdc_w2r_cluster (W -> R)
    cdc_w2r_cluster cdc_w2r_i (
        .wclk(wclk),
        .w_reset_n(w_reset_n),
        .rclk(rclk),
        .r_reset_n(r_reset_n),
        .rom_cnt_max(rom_cnt_max),
        .full(full),
        .almost_full(almost_full),
        .w_internal_err(w_internal_err),
        .rom_cnt_max_sync(rom_cnt_max_sync),
        .full_sync(full_sync),
        .almost_full_sync(almost_full_sync),
        .w_internal_err_sync(w_internal_err_sync)
    );

    //cdc_r2w_cluster (R -> W)
    cdc_r2w_cluster cdc_r2w_i (
        .rclk(rclk),
        .r_reset_n(r_reset_n),
        .wclk(wclk),
        .w_reset_n(w_reset_n),
        .almost_empty(almost_empty),
        .almost_empty_sync(almost_empty_sync)
    );

endmodule
