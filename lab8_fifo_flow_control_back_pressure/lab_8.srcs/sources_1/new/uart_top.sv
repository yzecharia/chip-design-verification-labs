/*responsible for communication with the PC
receive - getting bits from the PC on rx line, rx_phy collect them to bytes and rx_mac collect the bytes to full message.
transmit - the sequencer gives full message with 16 bytes, tx_mac sends byte after byte to the tx_phy, and th_phy send byte as bits on the tx line.
RTS - the sequencer tells the PC "wait i'm busy"
CTS - the PC tells the FPGA "wait, i'm not ready to receive", after it goes through synchonizer (because it comes from outside) and then stops tx_mac
*/ 

module uart_top import lab8_pkg::*; (
    input logic clk, reset_n,
    input logic seq_start,
    input logic rts,
    input tx_mac_msg_t tx_msg,
    uart_if.fpga uart,
    output parsed_msg_t parsed_msg,
    output logic busy_tx,
    output logic msg_done
);

logic [DATA_WIDTH-1:0] rx_data;
logic rx_done;
logic pkt_valid;
logic phy_done;
logic cts_meta, cts_sync; //CTS arrives from the PC so it's A-synchronic to the FPGA's clk, must sync before enter to tx_mac
packet_cfg_t pkt_data;
tx_phy_msg_t phy_msg;

always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) 
        {cts_sync, cts_meta} <= 2'b11;
    else 
        {cts_sync, cts_meta} <= {cts_meta, uart.cts};
end

assign uart.rts = rts;

rx_phy rx_phy_i (
    .clk(clk),
    .reset_n(reset_n),
    .rx(uart.rx),
    .data(rx_data),
    .done(rx_done)
);

rx_mac rx_mac_i (
    .clk(clk),
    .reset_n(reset_n),
    .done(rx_done),
    .data_in(rx_data),
    .pkt_data(pkt_data),
    .pkt_valid(pkt_valid)
);

parser parser_i (
    .clk(clk),
    .reset_n(reset_n),
    .pkt_data(pkt_data),
    .pkt_valid(pkt_valid),
    .msg(parsed_msg)
);

tx_phy tx_phy_i (
    .clk(clk),
    .reset_n(reset_n),
    .start(phy_msg.start),
    .data(phy_msg.data),
    .tx(uart.tx),
    .done(phy_done)
);

tx_mac tx_mac_i (
    .clk(clk),
    .reset_n(reset_n),
    .msg(tx_msg),
    .seq_start(seq_start),
    .phy_done(phy_done),
    .cts(cts_sync),
    .msg_done(msg_done),
    .busy_tx(busy_tx),
    .phy_msg(phy_msg)
);

endmodule

