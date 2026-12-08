`define cb rgf_vif.mon_cb
class rgf_bus_monitor;

    mailbox #(rgf_bus_txn) mb;
    virtual rgf_bus_if.monitor rgf_vif;

    function new(virtual rgf_bus_if.monitor vif, mailbox #(rgf_bus_txn) mb);
        rgf_vif = vif;
        this.mb = mb;
    endfunction

    task run_monitor();
        rgf_bus_txn temp;
        forever begin
            $display("[%t] RGF_MON: Waiting for new CMD", $time);
            do @(`cb); while (!(`cb.cs && (`cb.wen || `cb.ren)));
            if (`cb.wen && `cb.ren) $error("[%t] RGF_MON: Error: Imposible combitantion of wen and ren | wen=%b | ren=%b", $time, `cb.wen, `cb.ren);
            else if (`cb.wen) begin
                $display("[%t] RGF_MON: WRITE_CMD", $time);
                temp = new(RGF_BUS_WRITE, `cb.addr, `cb.wdata);
                mb.put(temp);   
            end else begin
                $display("[%t] RGF_MON: READ_CMD", $time);
                temp = new(RGF_BUS_READ, `cb.addr, `cb.rdata);
                mb.put(temp);
            end
        end 
    endtask


endclass
`undef cb
