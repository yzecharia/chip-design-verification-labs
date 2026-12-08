import lab9_pkg::*;
import img_rgf_pkg::*;
module img_rgf #(
    parameter IMG_WIDTH = lab9_pkg::IMG_WIDTH,
    parameter IMG_HEIGHT = lab9_pkg::IMG_HEIGHT
)(
    input logic clk, reset_n,
    rgf_bus_if.slave img_if,
    input logic cnt_pulse,
    input logic w_internal_err, r_internal_err,
    input logic fifo_empty,
    input logic rom_cnt_max,
    input logic busy_tx,
    input logic parser_error,
    // sequencer outputs
    output logic [IMG_CNT_WIDTH-1:0] row_cnt, col_cnt,
    output logic start_pulse,
    output logic complete, error,
    output logic busy,
    //input from fifo
    input logic clear_busy
);

    localparam [IMG_CNT_WIDTH-1:0] IMG_WIDTH_VAL = IMG_CNT_WIDTH'(IMG_WIDTH);
    localparam [IMG_CNT_WIDTH-1:0] IMG_HEIGHT_VAL = IMG_CNT_WIDTH'(IMG_HEIGHT);
    localparam [IMG_CNT_WIDTH-1:0] IMG_LAST_COL = IMG_WIDTH_VAL - 1'b1;
    localparam [IMG_CNT_WIDTH-1:0] IMG_LAST_ROW = IMG_HEIGHT_VAL - 1'b1;

    logic addr_err_comb;
    logic img_status_sel, img_tx_monitor_sel, img_ctrl_sel, img_err_sel;

    img_status_t img_status;
    img_tx_monitor_t img_tx_monitor;
    img_ctrl_t img_ctrl;
    img_err_t img_err;

    logic read_comb; assign read_comb = img_if.ren && img_if.cs;
    logic write_comb; assign write_comb = img_if.cs && img_if.wen;


    // ==================================================================
    // Address decoder
    // ==================================================================
    always_comb begin : addr_dec
        addr_err_comb = '0;
        img_status_sel = '0;
        img_tx_monitor_sel = '0;
        img_ctrl_sel = '0;
        img_err_sel = '0;
        unique case(img_if.addr)
            IMG_STATUS_ADDR: img_status_sel = '1;
            IMG_TX_MONITOR_ADDR: img_tx_monitor_sel = '1;
            IMG_CTRL_ADDR: img_ctrl_sel = '1;
            IMG_ERR_ADDR: img_err_sel = '1;
            default: addr_err_comb = '1;
        endcase
    end

    // ==================================================================
    // R registers
    // ==================================================================
        assign {img_status.width, img_status.height} = {IMG_WIDTH_VAL, IMG_HEIGHT_VAL};
        assign img_status.ready = !img_tx_monitor.complete && !img_tx_monitor.busy && !img_tx_monitor.error;

        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_tx_monitor.busy <= IMG_TX_MONITOR_RESET_VAL[IMG_BUSY_STOP_BIT:IMG_BUSY_START_BIT];
            else if (img_ctrl.start) img_tx_monitor.busy <= '1;
            else if (img_tx_monitor.complete || img_tx_monitor.error) img_tx_monitor.busy <= '0;
        end 

        logic col_cnt_wrap; assign col_cnt_wrap = (col_cnt == IMG_LAST_COL);
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) col_cnt <= IMG_TX_MONITOR_RESET_VAL[IMG_COL_CNT_STOP_BIT:IMG_COL_CNT_START_BIT];
            else if ((col_cnt_wrap && cnt_pulse) || img_ctrl.start) col_cnt <= '0;
            else if (cnt_pulse) col_cnt <= col_cnt + 1;
        end
        assign img_tx_monitor.col_cnt = col_cnt;

        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) row_cnt <= IMG_TX_MONITOR_RESET_VAL[IMG_ROW_CNT_STOP_BIT:IMG_ROW_CNT_START_BIT];
            else if (img_ctrl.start) row_cnt <= '0;
            else if (col_cnt_wrap && cnt_pulse) row_cnt <= row_cnt + 1;
        end
        assign img_tx_monitor.row_cnt = row_cnt;
    // ==================================================================
    // WO registers
    // ==================================================================
        logic write_start; assign write_start = write_comb && (img_ctrl_sel) && (img_if.wdata[IMG_START_STOP_BIT:IMG_START_START_BIT] == IMG_START_WRITE_VAL) && img_status.ready;
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_ctrl.start <= IMG_CTRL_RESET_VAL[IMG_START_STOP_BIT:IMG_START_START_BIT];
            else if (write_start) img_ctrl.start <= '1;
            else img_ctrl.start <= '0;
        end

    // ==================================================================
    // R0C registers
    // ==================================================================
        logic img_tx_monitor_clr, img_err_clr;
        assign img_tx_monitor_clr = read_comb && img_tx_monitor_sel;
        assign img_err_clr = read_comb && img_err_sel;
        logic error_set_comb; assign error_set_comb = (((w_internal_err) || (r_internal_err) || (rom_cnt_max && fifo_empty && !busy_tx && (img_tx_monitor.row_cnt != IMG_HEIGHT_VAL) && !clear_busy)) && img_tx_monitor.busy);
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_tx_monitor.error <= IMG_TX_MONITOR_RESET_VAL[IMG_ERROR_STOP_BIT:IMG_ERROR_START_BIT];
            else if (error_set_comb) img_tx_monitor.error <= '1;
            else if (img_tx_monitor_clr) img_tx_monitor.error <= '0;
        end
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_tx_monitor.complete <= IMG_TX_MONITOR_RESET_VAL[IMG_COMPLETE_STOP_BIT:IMG_COMPLETE_START_BIT];
            else if ((img_tx_monitor.row_cnt == IMG_LAST_ROW) && (col_cnt_wrap && cnt_pulse)) img_tx_monitor.complete <= '1;
            else if (img_tx_monitor_clr) img_tx_monitor.complete <= '0;
        end 
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_err.addr_err <= IMG_ERR_RESET_VAL[IMG_ADDR_ERR_STOP_BIT:IMG_ADDR_ERR_START_BIT];
            else if ((write_comb  || read_comb) && addr_err_comb) img_err.addr_err <= '1;
            else if (img_err_clr) img_err.addr_err <= '0;
        end
        always_ff @(posedge clk or negedge reset_n) begin
            if (!reset_n) img_err.parser_err <= IMG_ERR_RESET_VAL[IMG_PARSER_ERR_STOP_BIT:IMG_PARSER_ERR_START_BIT];
            else if (parser_error) img_err.parser_err <= '1;
            else if (img_err_clr) img_err.parser_err <= '0;
        end
    // ==================================================================
    // Read mux
    // ==================================================================
    always_comb begin
        img_if.rdata = '0;
        if (read_comb) begin
            unique case(1'b1)
                img_status_sel: img_if.rdata = img_status;
                img_tx_monitor_sel: img_if.rdata = img_tx_monitor;
                img_ctrl_sel: img_if.rdata = img_ctrl;
                img_err_sel: img_if.rdata = img_err;
                default: img_if.rdata = '0;
            endcase
        end
    end

    assign start_pulse = img_ctrl.start;
    assign {busy, complete, error} = {img_tx_monitor.busy, img_tx_monitor.complete, img_tx_monitor.error};

endmodule : img_rgf
