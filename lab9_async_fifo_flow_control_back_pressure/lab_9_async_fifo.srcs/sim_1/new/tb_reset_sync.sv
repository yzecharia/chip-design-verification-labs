module tb_reset_sync;

    bit clk = '0; initial forever #5 clk = !clk;

    logic cpu_reset_n = '0;
    logic reset_n_sync;

    reset_sync dut(
        .clk(clk),
        .cpu_reset_n(cpu_reset_n),
        .reset_n_sync(reset_n_sync)  
    );


    initial begin
        cpu_reset_n = '0; repeat(2) @(posedge clk); cpu_reset_n <= '1;

        repeat(5) @(posedge clk);
        $finish;
    end

    sequence s_reset_resleased;
        $rose(cpu_reset_n);
    endsequence

    sequence s_sync_after_2_clk;
        (reset_n_sync === '0) ##1 (reset_n_sync === '0) ##1 (reset_n_sync === '1);
    endsequence

    property p_reset_n_sync_set_after_2_clk;
        @(posedge clk)
        s_reset_resleased |-> s_sync_after_2_clk;
    endproperty

    assert property(p_reset_n_sync_set_after_2_clk);
    
    property p_reset_released;
        @(posedge clk)
        s_reset_resleased;
    endproperty

    cover property(p_reset_released);

endmodule
