package img_rgf_pkg;
    import lab9_pkg::*;

    // Field widths and constants
    localparam IMG_CNT_WIDTH = 10; // width, height, col_cnt, row_cnt
    localparam [IMG_CNT_WIDTH-1:0] IMG_WIDTH_VAL  = IMG_CNT_WIDTH'(IMG_WIDTH);
    localparam [IMG_CNT_WIDTH-1:0] IMG_HEIGHT_VAL = IMG_CNT_WIDTH'(IMG_HEIGHT);
    localparam [IMG_CNT_WIDTH-1:0] IMG_LAST_COL = IMG_WIDTH_VAL - 1'b1;   // 255
    localparam [IMG_CNT_WIDTH-1:0] IMG_LAST_ROW = IMG_HEIGHT_VAL - 1'b1;  // 255

    // img_status (0x0000) - R
    typedef struct packed {
        logic ready;                        // [20]
        logic [IMG_CNT_WIDTH-1:0] width;    // [19:10]
        logic [IMG_CNT_WIDTH-1:0] height;   // [9:0]
    } img_status_t;

    // img_tx_monitor (0x0004) - busy R, error R0C, complete R0C, counters R
    typedef struct packed {
        logic busy;                         // [22]
        logic error;                        // [21]
        logic complete;                     // [20]
        logic [IMG_CNT_WIDTH-1:0] col_cnt;  // [19:10]
        logic [IMG_CNT_WIDTH-1:0] row_cnt;  // [9:0]
    } img_tx_monitor_t;

    // img_ctrl (0x0008) - WO
    typedef struct packed {
        logic start;                        // [0]
    } img_ctrl_t;

    // img_err (0x000C) - R0C
    typedef struct packed {
        logic parser_err;                   // [1]
        logic addr_err;                     // [0]
    } img_err_t;

    localparam [RGF_ADDR_WIDTH-1:0] IMG_STATUS_ADDR = RGF_ADDR_WIDTH'(0);
    localparam [RGF_ADDR_WIDTH-1:0] IMG_TX_MONITOR_ADDR = RGF_ADDR_WIDTH'(4);
    localparam [RGF_ADDR_WIDTH-1:0] IMG_CTRL_ADDR = RGF_ADDR_WIDTH'(8);
    localparam [RGF_ADDR_WIDTH-1:0] IMG_ERR_ADDR = RGF_ADDR_WIDTH'(12);

    localparam IMG_READY_STOP_BIT = 20;
    localparam IMG_READY_START_BIT = 20;
    localparam IMG_WIDTH_STOP_BIT = 19;
    localparam IMG_WIDTH_START_BIT = 10;
    localparam IMG_HEIGHT_STOP_BIT = 9;
    localparam IMG_HEIGHT_START_BIT = 0;
    localparam IMG_STATUS_STOP_BIT = 20;
    localparam IMG_STATUS_START_BIT = 0;

    localparam IMG_BUSY_STOP_BIT = 22;
    localparam IMG_BUSY_START_BIT = 22;
    localparam IMG_ERROR_STOP_BIT = 21;
    localparam IMG_ERROR_START_BIT = 21;
    localparam IMG_COMPLETE_STOP_BIT = 20;
    localparam IMG_COMPLETE_START_BIT = 20;
    localparam IMG_COL_CNT_STOP_BIT = 19;
    localparam IMG_COL_CNT_START_BIT = 10;
    localparam IMG_ROW_CNT_STOP_BIT = 9;
    localparam IMG_ROW_CNT_START_BIT = 0;
    localparam IMG_TX_MONITOR_STOP_BIT = 22;
    localparam IMG_TX_MONITOR_START_BIT = 0;

    localparam IMG_START_STOP_BIT = 0;
    localparam IMG_START_START_BIT = 0;
    localparam IMG_CTRL_STOP_BIT = 0;
    localparam IMG_CTRL_START_BIT = 0;
    localparam IMG_START_WRITE_VAL = 1'b1; // value the PC writes to img_ctrl.start

    localparam IMG_PARSER_ERR_STOP_BIT = 1;
    localparam IMG_PARSER_ERR_START_BIT = 1;
    localparam IMG_ADDR_ERR_STOP_BIT = 0;
    localparam IMG_ADDR_ERR_START_BIT = 0;
    localparam IMG_ERR_STOP_BIT = 1;
    localparam IMG_ERR_START_BIT = 0;

    // ready = 1, width = 256, height = 256
    localparam IMG_STATUS_RESET_VAL = RGF_DATA_WIDTH'({1'b1, IMG_WIDTH_VAL, IMG_HEIGHT_VAL});
    localparam IMG_TX_MONITOR_RESET_VAL = RGF_DATA_WIDTH'(0);
    localparam IMG_CTRL_RESET_VAL = RGF_DATA_WIDTH'(0);
    localparam IMG_ERR_RESET_VAL = RGF_DATA_WIDTH'(0);

endpackage : img_rgf_pkg
