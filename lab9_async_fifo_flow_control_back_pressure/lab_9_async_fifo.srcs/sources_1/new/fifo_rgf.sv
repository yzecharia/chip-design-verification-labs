import lab9_pkg::*;
import fifo_rgf_pkg::*;
module fifo_rgf (
    input logic clk, reset_n,
    rgf_bus_if.slave fifo_if,
    input fifo_flags_t flags_in,
    input logic w_internal_err, r_internal_err,
    output logic [FIFO_LEVEL_WIDTH-1:0] ae_level, af_thresh
);

    fifo_flags_t fifo_flags;
    fifo_levels_t fifo_levels;
    fifo_err_t fifo_err;

    // ==================================================================
    // Address decoder
    // ==================================================================
    logic addr_err_comb;
    logic flags_sel, levels_sel, err_sel;

    always_comb begin : addr_dec
        addr_err_comb = '0;
        flags_sel = '0;
        levels_sel = '0;
        err_sel = '0;
        unique case(fifo_if.addr)
            FIFO_FLAGS_ADDR: flags_sel = '1;
            FIFO_LEVELS_ADDR: levels_sel = '1;
            FIFO_ERR_ADDR: err_sel = '1;
            default: addr_err_comb = '1;
        endcase
    end

    logic read_comb; assign read_comb = fifo_if.cs && fifo_if.ren;
    logic write_comb; assign write_comb = fifo_if.cs && fifo_if.wen;
    // ==================================================================
    // R registers
    // ==================================================================
    assign fifo_flags = flags_in;

    // ==================================================================
    // RW registers
    // ==================================================================
    logic [FIFO_LEVEL_WIDTH-1:0] ae_comb, af_comb;
    logic levels_check;
    always_comb begin
        levels_check = '0;
        ae_comb = fifo_if.wdata[FIFO_AE_LEVEL_STOP_BIT:FIFO_AE_LEVEL_START_BIT];
        af_comb = fifo_if.wdata[FIFO_AF_THRESH_STOP_BIT:FIFO_AF_THRESH_START_BIT];
        if ((af_comb > ae_comb) && (ae_comb >= (10+4-1)/4) && (af_comb <= FIFO_DEPTH - 4 + 1))
            levels_check = '1;
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) fifo_levels <= FIFO_LEVELS_RESET_VAL[FIFO_LEVELS_STOP_BIT:FIFO_LEVELS_START_BIT];
        else if (write_comb && levels_sel && levels_check) begin
            fifo_levels.af_thresh <= fifo_if.wdata[FIFO_AF_THRESH_STOP_BIT:FIFO_AF_THRESH_START_BIT];
            fifo_levels.ae_level <= fifo_if.wdata[FIFO_AE_LEVEL_STOP_BIT:FIFO_AE_LEVEL_START_BIT];
        end
    end
    // ==================================================================
    // R0C registers
    // ==================================================================
    logic fifo_err_clr; assign fifo_err_clr = read_comb && err_sel;
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) fifo_err.w_internal_err <= FIFO_ERR_RESET_VAL[FIFO_W_INTERNAL_ERR_STOP_BIT:FIFO_W_INTERNAL_ERR_START_BIT];
        else if (w_internal_err) fifo_err.w_internal_err <= '1;
        else if (fifo_err_clr) fifo_err.w_internal_err <= '0;
    end
        always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) fifo_err.r_internal_err <= FIFO_ERR_RESET_VAL[FIFO_R_INTERNAL_ERR_STOP_BIT:FIFO_R_INTERNAL_ERR_START_BIT];
        else if (r_internal_err) fifo_err.r_internal_err <= '1;
        else if (fifo_err_clr) fifo_err.r_internal_err <= '0;
    end
    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) fifo_err.addr_err <= FIFO_ERR_RESET_VAL[FIFO_ADDR_ERR_STOP_BIT:FIFO_ADDR_ERR_START_BIT];
        else if (addr_err_comb && (write_comb || read_comb)) fifo_err.addr_err <= '1;
        else if (fifo_err_clr) fifo_err.addr_err <= '0;
    end

    // ==================================================================
    // Read mux
    // ==================================================================
    always_comb begin
        fifo_if.rdata = '0;
        if (read_comb) begin
            unique case(1'b1)
                flags_sel: fifo_if.rdata = fifo_flags;
                levels_sel: fifo_if.rdata = fifo_levels;
                err_sel: fifo_if.rdata = fifo_err;
                default: fifo_if.rdata = '0;
            endcase
        end
    end

    assign {af_thresh, ae_level} = fifo_levels;

endmodule : fifo_rgf
