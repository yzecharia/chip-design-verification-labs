class fifo_scoreboard;

    mailbox #(fifo_txn) mb;
    logic [FIFO_WIDTH-1:0] txn[$];

    function new(mailbox #(fifo_txn) mb);
        this.mb = mb;
    endfunction

    task scoreboard();
        fifo_txn tin;
        fifo_out_t exp;
        bit push_ok, pop_ok;
        $display("[%t] FIFO_SB.SB: Starting fifo scoreboard...", $time);
        forever begin
            mb.get(tin);
            push_ok = tin.op.push && (txn.size() != FIFO_DEPTH);
            pop_ok  = tin.op.pop  && (txn.size() != 0);

            // Calc the flags of this op (its comb)
            exp.flags.empty = (txn.size() == 0);
            exp.flags.almost_empty = (txn.size() <= tin.levels.ae_level);
            exp.half_full = (txn.size() >= (FIFO_DEPTH + 1) / 2);
            exp.flags.almost_full = (txn.size() >= tin.levels.af_thresh);
            exp.flags.full = (txn.size() == FIFO_DEPTH);
            exp.internal_err = (tin.op.push && txn.size() == FIFO_DEPTH) || (tin.op.pop && txn.size() == 0);

            assert (exp.flags === tin.res.flags && exp.half_full === tin.res.half_full && exp.internal_err === tin.res.internal_err)
                else $error("[%t] FIFO_SB.SB ERROR: flags expected: %p, actual: %p", $time, exp, tin.res);

            // Then update the fifp
            if (push_ok) txn.push_back(tin.op.wr_data);
            if (pop_ok) begin 
                assert(tin.res.rd_data === txn[0])
                    else $error("[%t] FIFO_SB.SB ERROR: rd_data expected: %h, actual: %h", $time, txn[0], tin.res.rd_data);
                txn.pop_front();
            end
            if (tin.op.clear) txn.delete();
        end
    endtask

endclass
