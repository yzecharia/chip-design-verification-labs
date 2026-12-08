import lab9_pkg::*;
module tb_bin2grey;

    bit clk = 1'b0; always #5 clk = !clk;
    
    localparam WIDTH = $clog2(FIFO_WIDTH);

    logic [WIDTH-1:0] bin_in = '0;
    logic [WIDTH-1:0] grey_out;

    bin2grey #(.WIDTH(WIDTH)) dut(.bin_in(bin_in), .grey_out(grey_out));

    task check(input logic [WIDTH-1:0] in, res);
        logic [WIDTH-1:0] exp;
        exp = in ^ (in >> 1);
        assert(exp === res) else $error("[%t] ERROR: Binary to grey code conversion failed | actual=%b | exp=%b", $time, res, exp);
    endtask

    initial begin
        @(posedge clk);
        for (int i=0; i< 2**WIDTH; i++) begin
            bin_in = i;
            @(posedge clk);
            $display("[%t] bin_in=%b | grey_out=%b", $time, bin_in, grey_out);
            check(i, grey_out);
        end
        $finish;
    end
    

endmodule
