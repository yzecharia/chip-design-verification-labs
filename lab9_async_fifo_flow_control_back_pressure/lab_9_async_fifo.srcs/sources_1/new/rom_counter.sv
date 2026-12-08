import lab9_pkg::*;

module rom_counter (
    input logic clk, reset_n,
    input logic start_pulse,
    input logic rom_inc,
    output logic [ROM_ADDR_WIDTH-1:0] rom_addr,
    output logic rom_rdy
);

    // ROM counter for buffer controll and the roms;
    // Rom ready are syncrounus, so that mean after address changes their is a clk cycle edlay until rom_rdy should go up
    logic rom_cnt_max; assign rom_cnt_max = (rom_addr == ROM_DEPTH);
    // reset_n is sampled in a flop without reset, so no async-reset register drives the ROM address logic (DRC REQP-1839)
    logic reset_n_q;
    always_ff @(posedge clk) reset_n_q <= reset_n;

    always_ff @(posedge clk) begin // YUVAL: Removed aysnc reset because of  DRC REQP-1839 Warning - rom address with async reset can corrupt the ROM data
        if (!reset_n_q) begin
            rom_addr <= '0;
            rom_rdy <= '0;
        end else if (start_pulse) begin
            rom_addr <= '0;
            rom_rdy <= '0;
        end else if (rom_inc) begin
            rom_addr <= rom_addr + 1;
            rom_rdy <= '0;
        end else rom_rdy <= '1;
    end

    endmodule

