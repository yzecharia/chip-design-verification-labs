import lab9_pkg::*;

module parser_cluster(
    input logic clk, reset_n,
    input packet_cfg_t pkt_data,
    input logic pkt_valid,
    output parsed_msg_t msg,
    output logic error
);

    parsed_msg_t parsed_msg;
    parser parser_i (
        .pkt_data(pkt_data),
        .pkt_valid(pkt_valid),
        .msg(parsed_msg),
        .error(error)
    );

    classifer classifer_i (
        .clk(clk),
        .reset_n(reset_n),
        .msg_in(parsed_msg),
        .error(error),
        .msg(msg)
    );

endmodule
