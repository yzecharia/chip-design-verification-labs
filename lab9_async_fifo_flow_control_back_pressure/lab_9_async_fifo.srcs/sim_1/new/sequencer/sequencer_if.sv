interface seq_side_if import lab9_pkg::*, img_rgf_pkg::*; (input logic clk);

//TB2DUT - input in the Sequencer module 
parsed_msg_t parsed_msg;
logic start_pulse, busy;
logic error;
logic [IMG_CNT_WIDTH-1:0] col_cnt, row_cnt;
logic [FIFO_WIDTH-1:0] rd_data;
logic empty, almost_empty, almost_full, full;
logic busy_tx, msg_done;
logic clear_busy;

//DUT2TB - output in the Sequencer module
logic rts;
logic [ROM_ADDR_WIDTH-1:0] rom_addr;
logic cnt_pulse, rom_cnt_max;
logic [PX_IDX_WIDTH-1:0] col_sel;
logic load;
logic push, pop, clear;
tx_mac_msg_t tx_msg;
logic seq_start; 

// drv: signals driven by TB classes (outputs) and signals they wait on (inputs)
clocking drv_cb @(posedge clk);
    default input #1step output #0;
    output parsed_msg, busy_tx, msg_done;
    input seq_start;
endclocking

// mon: every signal the monitor, test and assertions need to observe
clocking mon_cb @(posedge clk);
    default input #1step;
    input parsed_msg, start_pulse, busy, error, rts, cnt_pulse, load, push, pop, clear, col_sel, rom_addr, empty, almost_full, seq_start, tx_msg, msg_done, busy_tx;
endclocking

modport driver (clocking drv_cb);
modport monitor (clocking mon_cb);

endinterface