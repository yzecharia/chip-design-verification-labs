class async_fifo_coverage;
    async_fifo_rtxn rtxn; 
    int r_size;

    async_fifo_wtxn wtxn;
    int w_size;
    int w_size_before;

    localparam int ae_level = 3, af_thresh = 5;

    //1. write covetgroup
    covergroup CgWriteDomain;
        cp_size: coverpoint w_size {
            bins empty = {0};
            bins low = {[1: ae_level]};
            bins half = {(FIFO_DEPTH / 2)};
            bins high = {[af_thresh:FIFO_DEPTH-1]};
            bins full = {FIFO_DEPTH};
        }

        cp_full: coverpoint wtxn.fw_out.w_flags.full {
            bins full_rise = (0 => 1);
            bins full_fall = (1 => 0);
        }

        cp_almost_full: coverpoint wtxn.fw_out.w_flags.almost_full {
            bins af_rise = (0 => 1);
            bins af_fall = (1 => 0);
        }

        cp_w_err: coverpoint wtxn.fw_out.w_internal_err {
            bins set = {1};
            bins clear = {0};
        }

        cp_clear_size: coverpoint w_size_before iff (wtxn.fw_out.clear_pulse) {
            bins empty = {0};
            bins partial = {[1:FIFO_DEPTH-1]};
            bins full = {FIFO_DEPTH};
        }
    endgroup

    covergroup CgReadDomain;
        cp_size: coverpoint r_size {
            bins empty = {0};
            bins low = {[1: ae_level]};
            bins half = {(FIFO_DEPTH / 2)};
            bins high = {[af_thresh:FIFO_DEPTH-1]};
            bins full = {FIFO_DEPTH};
        }
        cp_empty: coverpoint rtxn.fr_out.r_flags.empty {
            bins rise = (0 => 1);
            bins fall = (1 => 0);
        }
        cp_almost_empty: coverpoint rtxn.fr_out.r_flags.almost_empty {
            bins rise = (0 => 1);
            bins fall = (1 => 0);
        }
        cp_r_err: coverpoint rtxn.fr_out.r_internal_err {
            bins set = {1};
            bins clear = {0};
        }
        cp_pop_busy: coverpoint rtxn.fr_in.pop iff (rtxn.fr_out.clear_busy) {
            bins blocked = {1};
        }
    endgroup

    function new();
        CgWriteDomain = new();
        CgReadDomain = new();
        this.r_size = 0;
        this.w_size = 0;
        this.w_size_before = 0;
    endfunction

    function void sample_w(input int w_size, w_size_before, async_fifo_wtxn wtxn);
        this.w_size = w_size;
        this.w_size_before = w_size_before;
        this.wtxn = wtxn;
        CgWriteDomain.sample();
    endfunction

    function void sample_r(input int r_size, async_fifo_rtxn rtxn);
        this.rtxn = rtxn;
        this.r_size = r_size;
        CgReadDomain.sample();
    endfunction

    function void report();
        $info("[%t] A_FIFO.COV: W total = %0.1f%%", $time, CgWriteDomain.get_coverage());
        $info("[%t] A_FIFO.COV: W cp_size = %0.1f%%", $time, CgWriteDomain.cp_size.get_coverage());
        $info("[%t] A_FIFO.COV: W cp_full = %0.1f%%", $time, CgWriteDomain.cp_full.get_coverage());
        $info("[%t] A_FIFO.COV: W cp_almost_full = %0.1f%%", $time, CgWriteDomain.cp_almost_full.get_coverage());
        $info("[%t] A_FIFO.COV: W cp_w_err = %0.1f%%", $time, CgWriteDomain.cp_w_err.get_coverage());
        $info("[%t] A_FIFO.COV: W cp_clear_size = %0.1f%%", $time, CgWriteDomain.cp_clear_size.get_coverage());
        $info("[%t] A_FIFO.COV: R total = %0.1f%%", $time, CgReadDomain.get_coverage());
        $info("[%t] A_FIFO.COV: R cp_size = %0.1f%%", $time, CgReadDomain.cp_size.get_coverage());
        $info("[%t] A_FIFO.COV: R cp_empty = %0.1f%%", $time, CgReadDomain.cp_empty.get_coverage());
        $info("[%t] A_FIFO.COV: R cp_almost_empty = %0.1f%%", $time, CgReadDomain.cp_almost_empty.get_coverage());
        $info("[%t] A_FIFO.COV: R cp_r_err = %0.1f%%", $time, CgReadDomain.cp_r_err.get_coverage());
        $info("[%t] A_FIFO.COV: R cp_pop_busy = %0.1f%%", $time, CgReadDomain.cp_pop_busy.get_coverage());
    endfunction

endclass
