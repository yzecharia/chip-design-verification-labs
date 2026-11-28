import lab8_pkg::*;
import img_rgf_pkg::*;
module sequencer (
    input logic clk, reset_n,
    // parser
    input parsed_msg_t parsed_msg,
    output logic rts,
    // RGF buses
    rgf_bus_if.master img_if,
    rgf_bus_if.master fifo_if,
    // IMG RGF side signals
    input logic start_pulse,
    input logic busy,
    input logic error,
    input logic [IMG_CNT_WIDTH-1:0] row_cnt, col_cnt,
    output logic cnt_pulse,
    output logic rom_cnt_max,
    // ROM and buffer
    output logic [ROM_ADDR_WIDTH-1:0] rom_addr,
    output logic [PX_IDX_WIDTH-1:0] col_sel,
    output logic load,
    // FIFO
    output logic push, pop, clear,
    input logic [FIFO_WIDTH-1:0] rd_data,
    input logic empty, almost_empty, almost_full, full,
    // TX MAC
    output tx_mac_msg_t tx_msg,
    output logic seq_start,
    input logic busy_tx, msg_done
);

    // RGF decoder
    // Adder 00xxx = img_rgf
    // adder 01xxx = fifo rgf
    rgf_bus_t temp_bus;
    logic [1:0] cs_vec;
    always_comb begin
        cs_vec = '0;
        temp_bus = '0;
        if (parsed_msg.msg_valid & !busy) begin //For half duplex can write dureing transmition either so read and write commands only when no busy
            cs_vec = (1 << parsed_msg.msg_data.addr[2]);
            case (parsed_msg.msg_type)
                WRITE_CMD: begin
                    temp_bus.wen = '1;
                    temp_bus.ren = '0;
                    temp_bus.addr = parsed_msg.msg_data.addr[1:0];
                    temp_bus.wdata = parsed_msg.msg_data.data;
                end 
                READ_CMD: begin
                    temp_bus.wen = '0;
                    temp_bus.ren = '1;
                    temp_bus.addr = parsed_msg.msg_data.addr[1:0];
                    temp_bus.wdata = 'x;
                end
                default : ;
            endcase
        end

        img_if.cs = cs_vec[0];
        fifo_if.cs = cs_vec[1];
        {img_if.wen, fifo_if.wen} = {2{temp_bus.wen}};
        {img_if.ren, fifo_if.ren} = {2{temp_bus.ren}};
        {img_if.addr, fifo_if.addr} = {2{temp_bus.addr}};
        {img_if.wdata, fifo_if.wdata} = {2{temp_bus.wdata}};
    end

    rgf_data rdata_in;
    logic[ADDR_BYTES-1:0][DATA_WIDTH-1:0] rdata_addr;
    logic rd_reply;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rdata_in <= '0;
            rdata_addr <= '0;
            rd_reply <= '0;
        end
        else if (temp_bus.ren && cs_vec != '0) begin
            rdata_addr <= parsed_msg.msg_data.addr;
            rd_reply <= '1;
            case(1'b1)
                cs_vec[0]: rdata_in <= img_if.rdata;
                cs_vec[1]: rdata_in <= fifo_if.rdata;
                default: rdata_in <= rdata_in;
            endcase
        end
        else if (msg_done) rd_reply <= '0;
    end

    // ROM counter for buffer controll and the roms;
    // Rom ready are syncrounus, so that mean after address changes their is a clk cycle edlay until rom_rdy should go up
    logic rom_rdy, rom_inc;
    assign rom_cnt_max = (rom_addr == ROM_DEPTH);
    always_ff @(posedge clk) begin // YUVAL: Removed aysnc reset because of  DRC REQP-1839 Warning - rom address with async reset can corrupt the ROM data
        if (!reset_n) begin
            rom_addr <= '0;
            rom_rdy <= '0;
        end
        else if (start_pulse) begin
            rom_addr <= '0;
            rom_rdy <= '0;
        end
        else if (rom_inc) begin
            rom_addr <= rom_addr + 1;
            rom_rdy <= '0;
        end
        else rom_rdy <= '1;
    end

    // Buffer controler
    buffer_control buf_ctrl_i (
        .clk(clk),
        .reset_n(reset_n),
        .almost_empty(almost_empty),
        .almost_full(almost_full),
        .busy(busy),
        .rom_rdy(rom_rdy), //TODO: Implement rom counter (each inc rom rdy pulse)
        .rom_cnt_max(rom_cnt_max), //TODO: From rom counter (when reached last line)
        .push(push),
        .load(load),
        .col_sel(col_sel),
        .rom_inc(rom_inc) //TODO: when implementing the rom counter inc with this pulse
    );

    // For fifo controller all is left is the pop so No different module
    // push is already taken care of from the buffer controller, because it knows when a new row from the rom is loaded
    assign pop = !empty && !error && busy && !busy_tx;
    assign clear = start_pulse;


    // Message controller
    // Create the correct message to send to uart_tx
    msg_control msg_ctrl_i (
        .rdata_in(rdata_in),
        .fifo_data(rd_data),
        .busy(busy),
        .col_cnt(col_cnt),
        .row_cnt(row_cnt),
        .read_addr(rdata_addr),
        .tx_msg(tx_msg)
    );

    // Count pulse for img_rgf. every time their is a pop
    // increment when we finish sending the pixel and get validation from tx while we are in a run (busy)
    assign cnt_pulse = busy && msg_done && !rd_reply;
    
    assign seq_start = pop || (rd_reply && !busy);

    assign rts = busy || rd_reply;

endmodule : sequencer
