import lab9_pkg::*;
module tx_mac(
    input logic clk, reset_n,
    input tx_mac_msg_t msg,
    input logic seq_start,
    input logic phy_done,
    input logic cts,
    output logic msg_done,
    output logic busy_tx,
    output tx_phy_msg_t phy_msg
);

    tx_mac_state_t state, next;
    tx_mac_msg_t msg_in;
    localparam COUNT_WIDTH = $clog2(MSG_BYTES);

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) msg_in <= '0;
        else if ((state == TX_MAC_IDLE) && seq_start) msg_in <= msg;
    end

    logic [COUNT_WIDTH-1:0] byte_cnt;
    assign msg_done = (byte_cnt == MSG_BYTES-1) && phy_done;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) byte_cnt <= '0;
        else if ((state == TX_MAC_IDLE) && seq_start) byte_cnt <= '0;
        else if ((state == TX_MAC_TRANSMIT) && phy_done) byte_cnt <= byte_cnt + 1;
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) state <= TX_MAC_IDLE;
        else state <= next;
    end

    always_comb begin
        next = state;
        unique case(state)
            TX_MAC_IDLE: begin
                if (seq_start) 
                    next = (cts) ? TX_MAC_WAIT : TX_MAC_TRANSMIT;
                else next = TX_MAC_IDLE;
            end
            TX_MAC_TRANSMIT: begin
                if (!phy_done) next = TX_MAC_TRANSMIT;
                else begin
                    if (cts & !msg_done) next = TX_MAC_WAIT;
                    else if (msg_done) next = TX_MAC_IDLE;
                end
            end
            TX_MAC_WAIT: next = (cts) ? TX_MAC_WAIT : TX_MAC_TRANSMIT;
            default: next = TX_MAC_IDLE;
        endcase
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) phy_msg.start <= '0;
        else phy_msg.start <= ((((state == TX_MAC_IDLE) && seq_start) || ((state == TX_MAC_TRANSMIT) && !msg_done)) && !cts);
    end

    assign phy_msg.data = msg_in[byte_cnt];
    assign busy_tx = (state != TX_MAC_IDLE);
endmodule
