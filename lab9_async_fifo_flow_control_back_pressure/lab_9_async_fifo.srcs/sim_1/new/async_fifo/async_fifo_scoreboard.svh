class async_fifo_scoreboard;

    mailbox #(async_fifo_wtxn) wmb;
    mailbox #(async_fifo_rtxn) rmb;
    async_fifo_coverage coverage;

    logic [FIFO_WIDTH-1:0] fifo[$];
    int clear_cnt;
    int clear_pulse_cnt;

    function new(mailbox #(async_fifo_wtxn) wmb, mailbox #(async_fifo_rtxn) rmb, async_fifo_coverage coverage);
        this.wmb = wmb;
        this.rmb = rmb;
        this.coverage = coverage;
        this.clear_cnt = 0;
        this.clear_pulse_cnt = 0;
    endfunction

    task run_sb_write();
        async_fifo_wtxn wtxn;
        int size_before;
        $info("[%t] A_FIFO.SB_W: Starting Write scoreboard...", $time);
        forever begin
            wmb.get(wtxn);
            // 1. clear_pulse empty fifo
            if (wtxn.fw_out.clear_pulse) begin
                $info("[%t] A_FIFO.SB_W: Clearing fifo...", $time);
                size_before = fifo.size();
                fifo.delete();
                this.clear_pulse_cnt++;
            end else if (wtxn.fw_in.push) begin
                if (!wtxn.fw_out.w_flags.full) begin
                    if (fifo.size() == FIFO_DEPTH) $error("[%t] A_FIFO.SB_W: ERROR: Fifo full signal is 0 when fifo already full", $time);
                    $info("[%t] A_FIFO.SB_W: Pushing new data into fifo | data=%h", $time, wtxn.fw_in.wdata);
                    fifo.push_back(wtxn.fw_in.wdata);
                end else $warning("[%t] A_FIFO.SB_W: WARNING: Trying to push data into a full fifo", $time);
            end
            coverage.sample_w(fifo.size(), size_before, wtxn);
        end
    endtask

    task run_sb_read();
        async_fifo_rtxn rtxn;
        logic [FIFO_WIDTH-1:0] curr_rdata;
        $info("[%t] A_FIFO.SB_R: Starting Read scoreboard...", $time);
        forever begin
            rmb.get(rtxn);
                if (rtxn.fr_in.clear) begin
                    $info("[%t] A_FIFO.SB_R: Fifo started clear handshake on read side", $time);
                    this.clear_cnt++;    
                end else if (rtxn.fr_in.pop && !rtxn.fr_out.clear_busy) begin
                   if (!rtxn.fr_out.r_flags.empty) begin
                        if (fifo.size() == 0) $error("[%t] A_FIFO.SB_R: ERROR: Fifo empty flag 0 when actual size is 0", $time);
                        else begin
                            $info("[%t] A_FIFO.SB_R: Popping from fifo | data_popped=%h", $time, rtxn.fr_out.rdata);
                            curr_rdata = fifo.pop_front();
                            assert(rtxn.fr_out.rdata === curr_rdata) else $error("[%t] A_FIFO.SB_R: ERROR: Fifo pop data is incorrect | expected=%h | actual=%h", $time, curr_rdata, rtxn.fr_out.rdata);
                        end
                   end 
                end
            coverage.sample_r(fifo.size(), rtxn);
        end
    endtask

    function void clear_check();
        $info("[%t] A_FIFO.SB: Clear check...", $time);
        if (clear_cnt === clear_pulse_cnt) $info("[%t] A_FIFO.SB: Clear check pass | clear_cnt=%d | clear_pulse_cnt=%d", $time, this.clear_cnt, this.clear_pulse_cnt);
        else $error("[%t] A_FIFO.SB: Clear check fail | clear_cnt=%d | clear_pulse_cnt=%d", $time, this.clear_cnt, this.clear_pulse_cnt);
    endfunction


endclass
