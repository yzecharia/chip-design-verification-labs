import lab9_pkg::*;
module buffer_control(
    input logic clk, reset_n,
    input logic almost_empty, // from fifo,
    input logic almost_full,
    input logic clear_pulse, // from img_rgf,
    input logic rom_rdy, //Signal from rom counter says that we incremented
    input logic rom_cnt_max, // Rom counter in seq is at max value
    output logic push, // fifo push signal,
    output logic load, // buffer load signal,
    output logic [PX_IDX_WIDTH-1:0] col_sel, // column number in the buffer
    output logic rom_inc // signal to inc the rom countert
);

    logic busy;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) busy <= '0;
        else if (clear_pulse) busy <= '1;
        else if (rom_cnt_max) busy <= '0;
    end

    buffer_contorl_load_state_t load_state, load_next;
    buffer_ctrl_state_t buff_state, buff_next;

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) load_state <= BUFF_WAIT;
        else load_state <= load_next;
    end

    always_comb begin
        load_next = load_state;
        unique case(load_state)
            BUFF_WAIT: load_next = (almost_empty && !almost_full) ? BUFF_LOAD : BUFF_WAIT;
            BUFF_LOAD: load_next = (almost_full) ? BUFF_WAIT : BUFF_LOAD;
        endcase
    end

    assign load = (load_state == BUFF_LOAD) && !rom_cnt_max && busy && rom_rdy && (buff_state == BUFF_IDLE); 

     // assign load = almost_empty && !almost_full && !rom_cnt_max && busy && rom_rdy && (state == BUFF_IDLE);

    assign rom_inc = (col_sel == 2'd3);
    always_ff @(posedge clk) begin
        if (!reset_n) col_sel <= '0;
        else if (clear_pulse) col_sel <= '0;
        else if (buff_state == BUFF_PUSH) col_sel <= col_sel + 1;
    end 

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) buff_state <= BUFF_IDLE;
        else if (clear_pulse) buff_state <= BUFF_IDLE;
        else buff_state <= buff_next;
    end

    always_comb begin
        buff_next = buff_state;
        unique case(buff_state)
            BUFF_IDLE: buff_next = load ? BUFF_PUSH : BUFF_IDLE;
            BUFF_PUSH: buff_next = rom_inc ? BUFF_IDLE : BUFF_PUSH;
        endcase
    end

    assign push = buff_state == BUFF_PUSH;


endmodule
