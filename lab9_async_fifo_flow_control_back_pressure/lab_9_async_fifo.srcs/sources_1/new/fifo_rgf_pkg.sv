package fifo_rgf_pkg;
    import lab9_pkg::*;

    // Field widths and constants
    localparam FIFO_LEVEL_WIDTH = 4; // af_thresh, ae_level: same width as mem_cnt = $clog2(FIFO_DEPTH + 1)
    localparam FIFO_BATCH_SIZE = 4;  // pushes in one batch (pixels in one ROM word)

    // fifo_flags (0x0000) - R, live from the FIFO
    typedef struct packed {
        logic empty;        // [3]
        logic full;         // [2]
        logic almost_empty; // [1]
        logic almost_full;  // [0]
    } fifo_flags_t;

    // fifo_levels (0x0004) - RW
    typedef struct packed {
        logic [FIFO_LEVEL_WIDTH-1:0] af_thresh; // [7:4]
        logic [FIFO_LEVEL_WIDTH-1:0] ae_level;  // [3:0]
    } fifo_levels_t;

    // fifo_err (0x000C) - R0C
    typedef struct packed {
        logic w_internal_err; // [2]
        logic r_internal_err; // [1]
        logic addr_err;       // [0]
    } fifo_err_t;

    localparam [RGF_ADDR_WIDTH-1:0] FIFO_FLAGS_ADDR = RGF_ADDR_WIDTH'(0);
    localparam [RGF_ADDR_WIDTH-1:0] FIFO_LEVELS_ADDR = RGF_ADDR_WIDTH'(4);
    localparam [RGF_ADDR_WIDTH-1:0] FIFO_ERR_ADDR = RGF_ADDR_WIDTH'(12);

    localparam FIFO_EMPTY_STOP_BIT = 3;
    localparam FIFO_EMPTY_START_BIT = 3;
    localparam FIFO_FULL_STOP_BIT = 2;
    localparam FIFO_FULL_START_BIT = 2;
    localparam FIFO_ALMOST_EMPTY_STOP_BIT = 1;
    localparam FIFO_ALMOST_EMPTY_START_BIT = 1;
    localparam FIFO_ALMOST_FULL_STOP_BIT = 0;
    localparam FIFO_ALMOST_FULL_START_BIT = 0;
    localparam FIFO_FLAGS_STOP_BIT = 3;
    localparam FIFO_FLAGS_START_BIT = 0;

    localparam FIFO_AF_THRESH_STOP_BIT = 7;
    localparam FIFO_AF_THRESH_START_BIT = 4;
    localparam FIFO_AE_LEVEL_STOP_BIT = 3;
    localparam FIFO_AE_LEVEL_START_BIT = 0;
    localparam FIFO_LEVELS_STOP_BIT = 7;
    localparam FIFO_LEVELS_START_BIT = 0;

    localparam FIFO_W_INTERNAL_ERR_STOP_BIT = 2;
    localparam FIFO_W_INTERNAL_ERR_START_BIT = 2;
    localparam FIFO_R_INTERNAL_ERR_STOP_BIT = 1;
    localparam FIFO_R_INTERNAL_ERR_START_BIT = 1;
    localparam FIFO_ADDR_ERR_STOP_BIT = 0;
    localparam FIFO_ADDR_ERR_START_BIT = 0;
    localparam FIFO_ERR_STOP_BIT = 2;
    localparam FIFO_ERR_START_BIT = 0;

    // empty = 1, almost_empty = 1 (the flags are live, this is what an empty FIFO shows)
    localparam FIFO_FLAGS_RESET_VAL = RGF_DATA_WIDTH'(4'b1010);
    // af_thresh = 5, ae_level = 3
    localparam FIFO_LEVELS_RESET_VAL = RGF_DATA_WIDTH'({4'd5, 4'd3});
    localparam FIFO_ERR_RESET_VAL = RGF_DATA_WIDTH'(0);

endpackage : fifo_rgf_pkg
