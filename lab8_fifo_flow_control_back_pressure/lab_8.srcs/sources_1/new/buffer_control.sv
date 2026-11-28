import lab8_pkg::*;
module buffer_control(
    input logic clk, reset_n,
    input logic almost_empty, // from fifo,
    input logic almost_full,
    input logic busy, // from img_rgf,
    input logic rom_rdy, //Signal from rom counter says that we incremented
    input logic rom_cnt_max, // Rom counter in seq is at max value
    output logic push, // fifo push signal,
    output logic load, // buffer load signal,
    output logic [PX_IDX_WIDTH-1:0] col_sel, // column number in the buffer
    output logic rom_inc // signal to inc the rom countert
);

    buffer_ctrl_state_t state, next;


    assign load = almost_empty && !almost_full && !rom_cnt_max && busy && rom_rdy && (state == BUFF_IDLE);

    assign rom_inc = (col_sel == 2'd3);
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) col_sel <= '0;
        else if (state == BUFF_PUSH) col_sel <= col_sel + 1;
    end 

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) state <= BUFF_IDLE;
        else state <= next;
    end

    always_comb begin
        next = state;
        unique case(state)
            BUFF_IDLE: next = load ? BUFF_PUSH : BUFF_IDLE;
            BUFF_PUSH: next = rom_inc ? BUFF_IDLE : BUFF_PUSH;
        endcase
    end

    assign push = state == BUFF_PUSH;


endmodule
