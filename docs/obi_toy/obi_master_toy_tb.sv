// =============================================================
//  obi_master_toy_tb.sv
//  Testbench for obi_master_toy.
//
//  Slave behaviour:
//    - Normally grants immediately (gnt=1 same cycle as req)
//    - Stalls the write transaction for 1 cycle (gnt goes low)
//    - Returns rvalid 2 cycles after gnt
//    - Returns incrementing read data: 0xA000_0001, _0002, _0003
// =============================================================

`timescale 1ns/1ps
`include "./obi_master_toy.sv"
module obi_master_toy_tb;

    // -------------------------
    //  Clock & reset
    // -------------------------
    localparam int CLK_PERIOD = 10; // ns

    logic clk, rst_n;

    initial clk = 0;
    always #(CLK_PERIOD/2) clk = ~clk;

    initial begin
        rst_n = 0;
        repeat(3) @(posedge clk);
        #1;
        rst_n = 1;
    end

    // -------------------------
    //  DUT signals
    // -------------------------
    logic        req, gnt, we, rvalid, rready, err, done;
    logic [31:0] addr, wdata, rdata;
    logic [ 3:0] be;

    obi_master_toy dut (
        .clk_i       (clk),
        .rst_ni      (rst_n),
        .obi_req_o   (req),
        .obi_gnt_i   (gnt),
        .obi_addr_o  (addr),
        .obi_we_o    (we),
        .obi_be_o    (be),
        .obi_wdata_o (wdata),
        .obi_rvalid_i(rvalid),
        .obi_rready_o(rready),
        .obi_rdata_i (rdata),
        .obi_err_i   (err),
        .done_o      (done)
    );

    // -------------------------
    //  Simple slave model
    // -------------------------
    // Queue: records cycle at which each txn was granted
    // so we can fire rvalid 2 cycles later.

    localparam int RSP_LATENCY = 2;   // cycles after gnt
    localparam int STALL_TXN   = 1;   // stall the 2nd request (index 1 = read)
    localparam int MAX_QUEUE   = 8;

    int  grant_time_q  [MAX_QUEUE]; // absolute cycle number of grant
    int  queue_head = 0, queue_tail = 0;
    int  txn_count  = 0;            // how many grants have been given
    int  cycle_cnt  = 0;

    // Cycle counter
    always_ff @(posedge clk) cycle_cnt++;

    // Grant logic
    always_comb begin
        gnt = 1'b0;
        if (req) begin
            // Stall cycle: deassert gnt for the write transaction on its FIRST cycle
            if (cycle_cnt % 2 == 0) // simple odd/even stall
                gnt = 1'b0;
            else
                gnt = 1'b1;
        end
    end

    // Capture grant cycles and schedule responses
    always_ff @(posedge clk) begin
        rvalid <= 1'b0;
        rdata  <= '0;
        err    <= 1'b0;

        // Record grants
        if (req && gnt) begin
            grant_time_q[queue_tail % MAX_QUEUE] = cycle_cnt;
            queue_tail++;
            txn_count++;
        end

        // Fire responses after RSP_LATENCY
        if (queue_head < queue_tail) begin
            if (cycle_cnt >= grant_time_q[queue_head % MAX_QUEUE] + RSP_LATENCY) begin
                rvalid <= 1'b1;
                rdata  <= 32'hA000_0000 + queue_head + 1; // dummy read data
                err    <= 1'b0;
                if (rready) queue_head++;
            end
        end
    end

    // -------------------------
    //  Simulation control
    // -------------------------
    initial begin
        $dumpfile("obi_wave.vcd");
        $dumpvars(0, obi_master_toy_tb);

        wait(done);
        repeat(4) @(posedge clk);

        $display("[TB] All transactions complete. Simulation done.");
        $finish;
    end

    // Timeout guard
    initial begin
        #5000;
        $display("[TB] TIMEOUT");
        $finish;
    end

endmodule