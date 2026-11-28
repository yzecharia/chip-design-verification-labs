import lab8_pkg::*;
import img_rgf_pkg::*;
module msg_control (
    input rgf_data rdata_in,
    input fifo_data_t fifo_data,
    input logic busy,
    input logic [IMG_CNT_WIDTH-1:0] col_cnt, row_cnt,
    input logic [ADDR_BYTES-1:0][DATA_WIDTH-1:0] read_addr, // 3 bytes = 24 bits
    output packet_cfg_t tx_msg
);
    /*
        2 msg types:
        1. Read command (not busy): {Rxxx,Vxxx,Vxxx}
        2. pixel: {Rxxx,Cxxx,Pxxx}
    */

    localparam VAL_WIDTH = DIGITS * DATA_WIDTH;

    assign tx_msg.msg_start = MSG_START_VAL;
    assign tx_msg.op_2 = R_VAL;
    assign tx_msg.value_2 = busy ? VAL_WIDTH'(row_cnt) : VAL_WIDTH'(read_addr);
    assign tx_msg.comma0 = COMMA_VAL;
    assign tx_msg.op_1 = busy ? C_VAL : V_VAL;
    assign tx_msg.value_1 = busy ? VAL_WIDTH'(col_cnt) : VAL_WIDTH'(rdata_in[(DATA_WIDTH*2)+:(DATA_WIDTH*2)]);
    assign tx_msg.comma1 = COMMA_VAL;
    assign tx_msg.op_0 = busy ? P_VAL : V_VAL;
    assign tx_msg.value_0 = busy ? VAL_WIDTH'(fifo_data) : VAL_WIDTH'(rdata_in[0+:(DATA_WIDTH*2)]);
    assign tx_msg.msg_close = MSG_CLOSE_VAL;
endmodule
