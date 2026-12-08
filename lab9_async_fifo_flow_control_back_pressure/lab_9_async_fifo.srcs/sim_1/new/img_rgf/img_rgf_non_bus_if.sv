import img_rgf_tb_pkg::*;
interface img_rgf_non_bus_if (input logic clk);
    
    img_rgf_non_bus_in_t dut_in;
    img_rgf_non_bus_out_t dut_out;

    clocking drv @(posedge clk);
        output dut_in;
        input dut_out;
    endclocking 

    clocking mon @(posedge clk);
        input dut_in, dut_out;
    endclocking

    modport driver(clocking drv);
    modport monitor(clocking mon);

endinterface
