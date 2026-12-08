import lab9_pkg::*;
module tb_grey2bin;

    localparam WIDTH = $clog2(FIFO_WIDTH);

    bit clk = '0; always #5 clk = !clk;

    logic [WIDTH-1:0] grey_in = '0;
    logic [WIDTH-1:0] bin_out;

    grey2bin #(.WIDTH(WIDTH)) dut (.grey_in(grey_in), .bin_out(bin_out));

    function logic [WIDTH-1:0] gen_grey(input int i);
        return i ^ (i >> 1);
    endfunction

    function logic [WIDTH-1:0] calc_bin(input logic [WIDTH-1:0] g);
        return (g == '0) ? '0 : g ^ calc_bin((g >> 1));
    endfunction

    task check(input int i);
        assert(bin_out === calc_bin(gen_grey(i))) else $error("[%t] ERROR: Grey to binary conversion failed | actual=%b | exp=%b", $time, bin_out, calc_bin(gen_grey(i)));
    endtask

    initial begin
        for(int i=0; i<2**WIDTH; i++) begin
            grey_in = gen_grey(i);
            @(posedge clk);
            check(i);
            $display("[%t] grey_in=%b | bin_out=%b", $time, grey_in, bin_out);
        end
        $finish;
    end

endmodule
