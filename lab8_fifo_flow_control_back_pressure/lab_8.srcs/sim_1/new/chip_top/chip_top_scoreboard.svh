class chip_top_scoreboard;

    mailbox #(chip_top_txn) mb_rx;
    mailbox #(chip_top_txn) mb_tx;

    int pix_cnt;
    int non_pic_msg;

    typedef logic [2:0][7:0] pic_t [0:IMG_HEIGHT-1][0:IMG_WIDTH-1];
    typedef int pic_data_t [0:IMG_HEIGHT-1][0:IMG_WIDTH-1];

    pic_data_t pic_data;
    pic_t exp_pic;

    localparam MAX_ROM_DEPTH = ((IMG_HEIGHT * IMG_WIDTH)) / PX_PER_WORD;

    logic [0:31] r_ch [0:MAX_ROM_DEPTH-1];
    logic [0:31] g_ch [0:MAX_ROM_DEPTH-1];
    logic [0:31] b_ch [0:MAX_ROM_DEPTH-1];
    /*
            0         1         2           3
        0   p(0,0)    p(0,1)    p(0,2)      p(0,3)
        1   p(1,0)    p(1,1) ....
        .
        .
        3
    
    
    */
    /*
        To calculate the conversion: (in a 5x5)
            pix (1,1) -> Rom: row=1, col=2
            pix (2,3) -> Rom: row=3, col=1

        1. need to calculate how many pixels are until pix(x,y)
            to do that: row*IMG_WIDTH + col; so (2,3)= 2*5+3 13.

        2. to find row and col in the rom we use mod and //
            row = 13 // (ROM_WIDTH) = 3
            col = 13 % (ROM_WIDTH) = 1
    */
    function pic_t gen_exp_pic(input logic [0:31] r_ch [0:MAX_ROM_DEPTH-1], logic [0:31] g_ch [0:MAX_ROM_DEPTH-1], logic [0:31] b_ch [0:MAX_ROM_DEPTH-1]);
        int pix_num;
        int rom_row, rom_col;
        for (int row=0; row<IMG_HEIGHT; row++) begin
            for (int col=0; col<IMG_WIDTH; col++) begin
                pix_num = row*IMG_WIDTH + col;
                rom_row = pix_num / PX_PER_WORD;
                rom_col = pix_num % PX_PER_WORD;
                gen_exp_pic[row][col][2] = r_ch[rom_row][rom_col*DATA_WIDTH+:DATA_WIDTH];
                gen_exp_pic[row][col][1] = g_ch[rom_row][rom_col*DATA_WIDTH+:DATA_WIDTH];
                gen_exp_pic[row][col][0] = b_ch[rom_row][rom_col*DATA_WIDTH+:DATA_WIDTH];
            end
        end
    endfunction


    function new(mailbox #(chip_top_txn) mb_rx, mb_tx);
        this.mb_rx = mb_rx;
        this.mb_tx = mb_tx;
        this.pix_cnt = 0;
        $readmemh(`RED_MEM_FILE, r_ch);
        $readmemh(`GREEN_MEM_FILE, g_ch);
        $readmemh(`BLUE_MEM_FILE, b_ch);
        this.exp_pic = gen_exp_pic(r_ch, g_ch, b_ch);
        this.pic_data = '{default: 0};
        this.non_pic_msg = 0;
    endfunction
    
    task run_scoreboard();
        chip_top_txn tx_txn;
        int row, col;
        logic [7:0] red, green, blue;
        $display("[%t] CHIP_TOP_SB: Starting scoreboard...", $time);
        forever begin
            mb_tx.get(tx_txn); // Always wait for a command from pc to start anythin
            if (is_pixel(tx_txn)) begin
                get_values(tx_txn, row, col, red, green, blue);
                if (check_values(row, col, red, green, blue)) pix_cnt += 1;
            end
        end
    endtask

    function bit check_values(input int row, col, logic [7:0] red, green, blue);
        bit r_check, g_check, b_check, row_check, col_check;
        row_check = (row >= 0 && row <= IMG_HEIGHT-1); assert(row_check) else $error("[%t] CHIP_TOP_SB.CHECK_VALUES: row index out of scope | row=%d | min=0 | max=%d", $time, row, IMG_HEIGHT-1);
        col_check = (col >= 0 && col <= IMG_WIDTH-1); assert(col_check) else $error("[%t] CHIP_TOP_SB.CHECK_VALUES: col index out of scope | col=%d | min=0 | max=%d", $time, col, IMG_WIDTH-1);
        r_check = (exp_pic[row][col][2] === red); assert(r_check) else $error("[%t] CHIP_TOP_SB.CHECK_VALUES: red pixel recived not equal to rom value | acutal=%h | expected=%h", $time, red, exp_pic[row][col][2]);
        g_check = (exp_pic[row][col][1] === green); assert(g_check) else $error("[%t] CHIP_TOP_SB.CHECK_VALUES: green pixel recived not equal to rom value | acutal=%h | expected=%h", $time, green, exp_pic[row][col][1]);
        b_check = (exp_pic[row][col][0] === blue); assert(b_check) else $error("[%t] CHIP_TOP_SB.CHECK_VALUES: blue pixel recived not equal to rom value | acutal=%h | expected=%h", $time, blue, exp_pic[row][col][0]);
        if (r_check && g_check && b_check && row_check && col_check) begin
            pic_data[row][col] += 1;
            return 1;
        end else return 0;
    endfunction

    function void get_values(input chip_top_txn t, output int row, col, logic[7:0] red, green, blue);
        pix_msg_t msg;
        msg = t.txn;
        row = msg.row;
        col = msg.col;
        red = msg.pix.r;
        green = msg.pix.g;
        blue = msg.pix.b;
    endfunction

    function bit is_pixel(input chip_top_txn t);
        pix_msg_t msg;
        msg = t.txn;
        if ((msg.op_row == R_VAL || msg.op_row == R_SMALL_VAL) && (msg.op_col == C_VAL || msg.op_col == C_SMALL_VAL) && (msg.op_pix == P_VAL || msg.op_pix == P_SMALL_VAL))
            return 1;
        else begin 
            non_pic_msg += 1;
            return 0;
        end
    endfunction

    function bit check_and_reset();
        bit res;
        res = 1;
        foreach(pic_data[i,j]) begin
            assert(pic_data[i][j] == 1) else begin
                $error("[%t] CHIP_TOP_SB.CHECK_AND_RESET: pic_data[%d][%d] was not recieved once | amount recived=%d", $time, i, j, pic_data[i][j]);
                res = 0;
            end
        end
        assert(pix_cnt == (IMG_HEIGHT * IMG_WIDTH)) else begin
            res = 0;
            $error("[%t] CHIP_TOP_SB.CHECK_AND_RESET: Invalid pixel count | actual=%d | expected=%d", $time, pix_cnt, (IMG_HEIGHT * IMG_WIDTH));
        end
        pic_data = '{default:0};
        pix_cnt = 0;
        non_pic_msg = 0;
        return res;
    endfunction

endclass
