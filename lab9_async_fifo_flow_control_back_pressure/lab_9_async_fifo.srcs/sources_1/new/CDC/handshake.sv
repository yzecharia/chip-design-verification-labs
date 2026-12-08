import lab9_pkg::*;
module handshake #(
    parameter RESET_VAL = 0
)(
    // SRC PORTS:
    input logic src_clk, src_reset_n,
    input logic src_send,
    output logic src_busy,

    // DEST PORTS:
    input logic dst_clk, dst_reset_n,
    output logic dst_pulse
);

    logic src_req, src_ack;
    logic dst_req, dst_ack;

    /*
        Flow:
            src_send -> src_req -> dst_req -> dst_ack -> src_ack -> !src_req -> !dst_req -> !dst_ack -> !src_ack 
    src_busy    0           1           1       1           1           1           1           1           0   
    dst_pulse   0           0           1       0           0           0           0           0           0

        ######## NEED TO MAKE SURE INPUTS TO A SYNCRONIZER COME FROM A FF AND ARE NOT COMBINAIONAL BECAUSE COMBINATIONAL CAN CAUSE GLITCEHS BECAUES THEIR IS A SMALL DELAY BETWEEN THE LEGS OF THE GATES ####
    */

    synchronizer #(.WIDTH(1), .RESET_VAL(RESET_VAL)) src_2_dst_sync_i (
        .clk(dst_clk),
        .reset_n(dst_reset_n),
        .data_in(src_req),
        .sync_out(dst_req)
    );

    synchronizer #(.WIDTH(1), .RESET_VAL(RESET_VAL)) dst_2_src_sync_i (
        .clk(src_clk),
        .reset_n(src_reset_n),
        .data_in(dst_ack),
        .sync_out(src_ack)
    );

    // SRC FSM:
    handshake_src_state_t src_state, src_next;
    always_ff @(posedge src_clk or negedge src_reset_n) begin
        if (!src_reset_n) src_state <= SRC_IDLE;
        else src_state <= src_next;        
    end

    always_comb begin
        src_next = src_state;
        unique case(src_state)
            SRC_IDLE: src_next = src_send ? SRC_REQ : SRC_IDLE;
            SRC_REQ: src_next = src_ack ? SRC_WAIT : SRC_REQ;
            SRC_WAIT: src_next = src_ack ? SRC_WAIT : (src_send ? SRC_REQ : SRC_IDLE);
            default: src_next = SRC_IDLE; 
        endcase
    end
    assign src_busy = (src_state != SRC_IDLE);

    always_ff @(posedge src_clk or negedge src_reset_n) begin
        if (!src_reset_n) src_req <= '0;
        else src_req <= (src_next == SRC_REQ);
    end


    // DST FSM:
    handshake_dst_state_t dst_state, dst_next;
    always_ff @(posedge dst_clk) begin
        if (!dst_reset_n) dst_state <= DST_IDLE;
        else dst_state <= dst_next;        
    end

    always_comb begin
        dst_next = dst_state;
        unique case(dst_state)
            DST_IDLE: dst_next = dst_req ? DST_ACK : DST_IDLE;
            DST_ACK: dst_next = dst_req ? DST_ACK : DST_IDLE;
            default: dst_next = DST_IDLE;
        endcase
    end

    always_ff @(posedge dst_clk or negedge dst_reset_n) begin
        if (!dst_reset_n) dst_ack <= '0;
        else dst_ack <= (dst_next == DST_ACK);
    end


    assign dst_pulse = (dst_state == DST_IDLE) && dst_req; // The erliest dst can get the pulse

endmodule
