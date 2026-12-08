import lab9_pkg::*;
`include "lab9_definitions.svh"

module rx_phy #(
    parameter BAUD_RATE = `BAUD_RATE
) (
    input logic clk, reset_n,
    input logic rx,
    output logic [DATA_WIDTH-1:0] data,
    output logic done
);

    localparam MID_BIT_SLOT = SAMPLE_SLOTS / 2; 
    localparam START_CHECK_SLOT_6 = MID_BIT_SLOT - 1;
    localparam START_CHECK_SLOT_8 = MID_BIT_SLOT + 1;
    localparam DATA_BIT_WIDTH = $clog2(DATA_WIDTH);
    localparam SLOTS_WIDTH = $clog2(SAMPLE_SLOTS);

    rx_phy_state_t state, next;

    // 1. Sync RX
    logic rx_meta, rx_sync, rx_prev, rx_fall;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) {rx_prev, rx_sync, rx_meta} <= '0;
        else {rx_prev, rx_sync, rx_meta} <= {rx_sync, rx_meta, rx};
    end
    assign rx_fall = !rx_sync && rx_prev; 

    logic baud_tick;
    baud_gen #(.BAUD_RATE(BAUD_RATE * SAMPLE_SLOTS)) rx_baud_gen_i (
        .clk(clk),
        .reset_n(reset_n),
        .en(state != RX_PHY_IDLE),
        .baud_tick(baud_tick)
    );

    logic [SLOTS_WIDTH-1:0] slots_cnt;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) slots_cnt <= '0;
        else if (state != next) slots_cnt <= '0;
        else if (baud_tick) slots_cnt <= slots_cnt + 1;
    end
    logic mid_bit; assign mid_bit = (slots_cnt == MID_BIT_SLOT-1) && baud_tick;
    logic end_bit; assign end_bit = (slots_cnt == SAMPLE_SLOTS-1) && baud_tick;
    logic start_fail_slot_6; assign start_fail_slot_6 = (state == RX_PHY_START) && (slots_cnt == START_CHECK_SLOT_6-1) && rx_sync && baud_tick;
    logic start_fail_slot_7; assign start_fail_slot_7 = (state == RX_PHY_START) && (slots_cnt == MID_BIT_SLOT-1) && rx_sync && baud_tick;
    logic start_fail_slot_8; assign start_fail_slot_8 = (state == RX_PHY_START) && (slots_cnt == START_CHECK_SLOT_8-1) && rx_sync && baud_tick;

    logic [DATA_BIT_WIDTH-1:0] data_cnt;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) data_cnt <= '0;
        else if ((state == RX_PHY_START) && (next == RX_PHY_DATA)) data_cnt <= '0;
        else if (end_bit && (state == RX_PHY_DATA)) data_cnt <= data_cnt + 1;
    end
    logic last_data_bit; assign last_data_bit = (data_cnt == DATA_WIDTH-1);

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) state <= RX_PHY_IDLE;
        else state <= next;
    end

    always_comb begin 
        next = state;
        unique case(state)
            RX_PHY_IDLE: next = (rx_fall) ? RX_PHY_START : RX_PHY_IDLE;
            RX_PHY_START: next = (start_fail_slot_6 || start_fail_slot_7 || start_fail_slot_8) ? RX_PHY_IDLE : (end_bit ? RX_PHY_DATA : RX_PHY_START);
            RX_PHY_DATA: next = (last_data_bit && end_bit) ? RX_PHY_STOP : RX_PHY_DATA;
            RX_PHY_STOP: next = (mid_bit) ? RX_PHY_IDLE : RX_PHY_STOP;
            default: next = RX_PHY_IDLE;
        endcase
    end

    assign done = (state == RX_PHY_STOP) && mid_bit && rx_sync;

    always_ff @(posedge clk or negedge reset_n) begin
        if(!reset_n) data <= '0;
        else if ((state == RX_PHY_DATA) && mid_bit) data <= {rx_sync, data[DATA_WIDTH-1:1]};
    end

endmodule
