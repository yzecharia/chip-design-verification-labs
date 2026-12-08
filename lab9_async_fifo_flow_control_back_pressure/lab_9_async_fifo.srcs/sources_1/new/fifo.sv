module fifo import lab9_pkg::*; #(
    parameter int DEPTH = FIFO_DEPTH,
    parameter int WIDTH = FIFO_WIDTH
)(
    input logic clk, reset_n,
    input logic push, pop, clear,
    input logic [WIDTH-1:0] wr_data,
    input logic [$clog2(DEPTH+1)-1:0] af_thresh,
    input logic [$clog2(DEPTH+1)-1:0] ae_level,

    output logic [WIDTH-1:0] rd_data,
    output logic empty, full, almost_empty, almost_full, half_full, internal_err
); 

localparam int PTR_W = $clog2(DEPTH);       
localparam int CNT_W = $clog2(DEPTH + 1);   

logic [WIDTH-1:0] mem_fifo [0:DEPTH-1];
logic [PTR_W-1:0] wr_ptr, rd_ptr;
logic [CNT_W-1:0] mem_cnt;

logic push_ok, pop_ok;

assign push_ok = push && !full;
assign pop_ok = pop && !empty;

//write pointer counter
always_ff @(posedge clk or negedge reset_n) begin
    if(!reset_n) 
        wr_ptr <= '0;
    else if (clear)
        wr_ptr <= '0;
    else if (push_ok)
        wr_ptr <= wr_ptr + 1'b1;
end

//read pointer counter
always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n)
        rd_ptr <= '0;
    else if (clear)
        rd_ptr <= '0;
    else if (pop_ok)
        rd_ptr <= rd_ptr + 1'b1;
end

//mem counter - how many pixels there inside of the FIFO
always_ff @(posedge clk or negedge reset_n) begin
    if (!reset_n) 
        mem_cnt <= '0;
    else if (clear)
        mem_cnt <= '0;
    else begin 
        case ({push_ok, pop_ok})
            2'b10: mem_cnt <= mem_cnt +1'b1;
            2'b01: mem_cnt <= mem_cnt - 1'b1;
            default: mem_cnt <= mem_cnt;
        endcase 
    end
end

//write to mem FIFO
always_ff @(posedge clk) begin
    if (push_ok) mem_fifo[wr_ptr] <= wr_data;
end

//read from mem FIFO
assign rd_data = mem_fifo[rd_ptr];


assign empty = mem_cnt == 0;
assign full = mem_cnt == DEPTH;
assign almost_empty = mem_cnt <= ae_level;
assign almost_full = mem_cnt >= af_thresh;
assign half_full = mem_cnt >= DEPTH/2;
assign internal_err = (push && full) || (pop && empty);

endmodule