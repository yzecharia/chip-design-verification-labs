`include "lab9_definitions.svh"
package lab9_pkg;

    // General
    localparam CLK_PERIOD = 10; // In ns
    localparam CLK_FREQ = 100000000; // 100MHz
    localparam BAUD_RATE = `BAUD_RATE; // 1Mbps
    localparam SAMPLE_SLOTS = 16;
    localparam DATA_WIDTH = 8;
    localparam DIGITS = 3; // bytes in one value group of a message

    //IMG & ROM
    localparam IMG_WIDTH = `IMG_WIDTH;
    localparam IMG_HEIGHT = `IMG_HEIGHT;
    localparam CH_WIDTH = 8; //bits per color channel
    localparam NUM_CH = 3; //R, G, B
    localparam PX_PER_WORD = 4; // Pixels in one ROM word

    // Pixel: one pixel, 3 channels (red at MSB)
    typedef struct packed {
        logic [CH_WIDTH-1:0] r; // [23:16]
        logic [CH_WIDTH-1:0] g; // [15:8]
        logic [CH_WIDTH-1:0] b; // [7:0]
    } pixel_t;

    // TX pixel message: {R rrr , C ccc , P rgb}  (16 bytes, byte 0 at MSB)
    typedef struct packed {
        logic [DATA_WIDTH-1:0] msg_start; // byte 0:  '{'
        logic [DATA_WIDTH-1:0] op_row; // byte 1:  'R'
        logic [DIGITS-1:0][DATA_WIDTH-1:0] row; // bytes 2-4
        logic [DATA_WIDTH-1:0] comma0; // byte 5:  ','
        logic [DATA_WIDTH-1:0] op_col; // byte 6:  'C'
        logic [DIGITS-1:0][DATA_WIDTH-1:0] col; // bytes 7-9
        logic [DATA_WIDTH-1:0] comma1; // byte 10: ','
        logic [DATA_WIDTH-1:0] op_pix; // byte 11: 'P'
        pixel_t pix; // bytes 12-14: R, G, B
        logic [DATA_WIDTH-1:0] msg_close;  // byte 15: '}'
    } pix_msg_t;
    
    // CALCS
    localparam ROM_WORD_WIDTH = PX_PER_WORD * CH_WIDTH; //32
    localparam ROM_DEPTH = (IMG_WIDTH * IMG_HEIGHT) / PX_PER_WORD; //16,384 words in each ROM
    localparam ROM_ADDR_WIDTH = $clog2(ROM_DEPTH+1); //15
    localparam PX_IDX_WIDTH = $clog2(PX_PER_WORD); // 2

    // FIFO
    localparam FIFO_WIDTH = NUM_CH * CH_WIDTH; //24
    localparam FIFO_DEPTH = 8;
    
    // MSG CONTROL
    typedef logic [NUM_CH-1:0][CH_WIDTH-1:0] fifo_data_t;

    // TX_MAC
    localparam MSG_BYTES = 16;
    
    typedef enum logic [1:0] { TX_MAC_IDLE, TX_MAC_TRANSMIT, TX_MAC_WAIT } tx_mac_state_t;
    typedef logic [0:MSG_BYTES-1][DATA_WIDTH-1:0] tx_mac_msg_t;

    // TX_PHY
    typedef struct packed {
        logic start;
        logic [DATA_WIDTH-1:0] data;
    } tx_phy_msg_t;

    // UART frame (tx_phy)
    localparam START_BIT_SIZE = 1;
    localparam STOP_BIT_SIZE = 1;
    localparam FRAME_WIDTH = START_BIT_SIZE + DATA_WIDTH + STOP_BIT_SIZE;

    // RX message (rx_mac -> parser)
    localparam PACKET_SIZE = 16;
    localparam MAX_GROUPS = 3;
    localparam NUM_OF_VALUES = 3;
    typedef struct packed {
        logic [DATA_WIDTH-1:0] msg_start;
        logic [DATA_WIDTH-1:0] op_2;
        logic [DIGITS-1:0][DATA_WIDTH-1:0] value_2;
        logic [DATA_WIDTH-1:0] comma0;
        logic [DATA_WIDTH-1:0] op_1;
        logic [DIGITS-1:0][DATA_WIDTH-1:0] value_1;
        logic [DATA_WIDTH-1:0] comma1;
        logic [DATA_WIDTH-1:0] op_0;
        logic [DIGITS-1:0][DATA_WIDTH-1:0] value_0;
        logic [DATA_WIDTH-1:0] msg_close;
    } packet_cfg_t;

    localparam [DATA_WIDTH-1:0] MSG_START_VAL = 8'h7B;
    localparam [DATA_WIDTH-1:0] R_VAL = 8'h52;
    localparam [DATA_WIDTH-1:0] R_SMALL_VAL = 8'h72;
    localparam [DATA_WIDTH-1:0] COMMA_VAL = 8'h2C;
    localparam [DATA_WIDTH-1:0] G_VAL = 8'h47;
    localparam [DATA_WIDTH-1:0] G_SMALL_VAL = 8'h67;
    localparam [DATA_WIDTH-1:0] B_VAL = 8'h42;
    localparam [DATA_WIDTH-1:0] B_SMALL_VAL = 8'h62;
    localparam [DATA_WIDTH-1:0] MSG_CLOSE_VAL = 8'h7D;
    localparam [DATA_WIDTH-1:0] L_VAL = 8'h4C;
    localparam [DATA_WIDTH-1:0] L_SMALL_VAL = 8'h6C;
    localparam [DATA_WIDTH-1:0] W_VAL = 8'h57;
    localparam [DATA_WIDTH-1:0] W_VAL_SMALL = 8'h77;
    localparam [DATA_WIDTH-1:0] V_VAL = 8'h56;
    localparam [DATA_WIDTH-1:0] V_VAL_SMALL = 8'h76;
    localparam [DATA_WIDTH-1:0] P_VAL = 8'h50;
    localparam [DATA_WIDTH-1:0] P_SMALL_VAL = 8'h70;
    localparam [DATA_WIDTH-1:0] C_VAL = 8'h43;
    localparam [DATA_WIDTH-1:0] C_SMALL_VAL = 8'h63;

    // RX result (parser -> sequencer)
    localparam ADDR_BYTES = 3;
    localparam DATA_BYTES = 6;
    typedef enum logic [1:0] { WRITE_CMD, READ_CMD, RGB_CMD, LED_CMD } msg_type_t;
    typedef struct packed {
        logic[ADDR_BYTES-1:0][DATA_WIDTH-1:0] addr;
        logic[DATA_BYTES-1:0][DATA_WIDTH-1:0] data;
    } msg_data_t;
    typedef struct packed {
        logic msg_valid;
        msg_type_t msg_type;
        msg_data_t msg_data;
    } parsed_msg_t;

    // Register files: offset inside one RGF, and the data bus
    localparam RGF_ADDR_WIDTH = 16;
    localparam RGF_DATA_WIDTH = 32;
    // RGF select: the top byte of the 24-bit address from the PC
    localparam RGF_SEL_WIDTH = 8;
    localparam [RGF_SEL_WIDTH-1:0] IMG_RGF_SEL = 8'd0;
    localparam [RGF_SEL_WIDTH-1:0] FIFO_RGF_SEL = 8'd1;
    typedef logic [RGF_ADDR_WIDTH-1:0] rgf_addr;
    typedef logic [RGF_DATA_WIDTH-1:0] rgf_data;
    typedef struct packed {
        logic cs, wen, ren;
        rgf_addr addr;
        rgf_data wdata, rdata;
    } rgf_bus_t;
    
    // FSM states
    typedef enum logic { TX_IDLE, TX_TRANSMIT } tx_state_t;
    typedef enum logic [1:0] { RX_PHY_IDLE, RX_PHY_START, RX_PHY_DATA, RX_PHY_STOP } rx_phy_state_t;
    typedef enum logic [1:0] { RX_MAC_IDLE, RX_MAC_OPCODE, RX_MAC_VALUE, RX_MAC_DONE_NEXT } rx_mac_state_t;
    typedef enum logic { BUFF_IDLE, BUFF_PUSH } buffer_ctrl_state_t;
    typedef enum logic { BUFF_LOAD, BUFF_WAIT } buffer_contorl_load_state_t;
    typedef enum logic [1:0] { SRC_IDLE, SRC_REQ, SRC_WAIT } handshake_src_state_t;
    typedef enum logic { DST_IDLE, DST_ACK } handshake_dst_state_t;
endpackage
