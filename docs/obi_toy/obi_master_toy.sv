// =============================================================
//  obi_master_toy.sv
//  Toy OBI master for waveform demonstration.
//
//  Transaction sequence (hardcoded):
//    T0: READ  @ 0x0000_0004
//    T1: READ  @ 0x0000_0008  (back-to-back with T0 → shows pipelining)
//    T2: WRITE @ 0x0000_000C, data=0xDEAD_BEEF (slave stalls with gnt=0 for 1 cycle)
//    T3: READ  @ 0x0000_0010  (after write completes)
//
// =============================================================

module obi_master_toy (
    input  logic        clk_i,
    input  logic        rst_ni,

    // A channel
    output logic        obi_req_o,
    input  logic        obi_gnt_i,
    output logic [31:0] obi_addr_o,
    output logic        obi_we_o,
    output logic [ 3:0] obi_be_o,
    output logic [31:0] obi_wdata_o,

    // R channel
    input  logic        obi_rvalid_i,
    output logic        obi_rready_o,
    input  logic [31:0] obi_rdata_i,
    input  logic        obi_err_i,

    // Status
    output logic        done_o
);

    // ---------------------------------------------------------
    //  Transaction table (ROM)
    // ---------------------------------------------------------
    localparam N_TXNS = 4;

    // Transaction lookup table (ROM) – separate arrays for IVerilog compatibility
    logic [31:0] txn_addr  [0:N_TXNS-1];
    logic        txn_we    [0:N_TXNS-1];
    logic [ 3:0] txn_be    [0:N_TXNS-1];
    logic [31:0] txn_wdata [0:N_TXNS-1];

    initial begin
        txn_addr[0] = 32'h0000_0004; txn_we[0] = 1'b0; txn_be[0] = 4'hF; txn_wdata[0] = 32'h0000_0000;
        txn_addr[1] = 32'h0000_0008; txn_we[1] = 1'b0; txn_be[1] = 4'hF; txn_wdata[1] = 32'h0000_0000;
        txn_addr[2] = 32'h0000_000C; txn_we[2] = 1'b1; txn_be[2] = 4'hF; txn_wdata[2] = 32'hDEAD_BEEF;
        txn_addr[3] = 32'h0000_0010; txn_we[3] = 1'b0; txn_be[3] = 4'hF; txn_wdata[3] = 32'h0000_0000;
    end

    // ---------------------------------------------------------
    //  State machine
    // ---------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE    = 2'd0,
        REQUEST = 2'd1,
        WAIT    = 2'd2,   // all requests sent, draining responses
        DONE    = 2'd3
    } state_e;


    // ---------------------------------------------------------
    //  Registers
    // ---------------------------------------------------------
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            state     <= IDLE;
            req_ptr   <= '0;
            rsp_ptr   <= '0;
            in_flight <= '0;
        end else begin
            state     <= state_next;
            req_ptr   <= req_ptr_next;
            rsp_ptr   <= rsp_ptr_next;
            in_flight <= in_flight_next;
        end
    end

    state_e state, state_next;

    // Pointers: req_ptr tracks next txn to issue; rsp_ptr tracks responses received
    logic [$clog2(N_TXNS):0] req_ptr, req_ptr_next;
    logic [$clog2(N_TXNS):0] rsp_ptr, rsp_ptr_next;

    // Number of in-flight (accepted) transactions
    logic [$clog2(N_TXNS):0] in_flight, in_flight_next;

    localparam MAX_OUTSTANDING = 2; // show pipeline depth

    // A-channel handshake: request accepted this cycle?
    logic req_accepted;
    assign req_accepted = obi_req_o & obi_gnt_i;

    // R-channel handshake: response received this cycle?
    logic rsp_received;
    assign rsp_received = obi_rvalid_i & obi_rready_o;

    // rready: this simple master always accepts responses
    assign obi_rready_o = 1'b1;

    // ---------------------------------------------------------
    //  Next-state logic
    // ---------------------------------------------------------
    always_comb begin
        state_next    = state;
        req_ptr_next  = req_ptr;
        rsp_ptr_next  = rsp_ptr;
        in_flight_next = in_flight;

        // Track in-flight count
        case ({req_accepted, rsp_received})
            2'b10:   in_flight_next = in_flight + 1; // request accepted
            2'b01:   in_flight_next = in_flight - 1; // response received
            2'b11:   in_flight_next = in_flight;     // both same cycle → net zero
            default: in_flight_next = in_flight;
        endcase

        if (req_accepted) req_ptr_next = req_ptr + 1;
        if (rsp_received) rsp_ptr_next = rsp_ptr + 1;

        case (state)
            IDLE: begin
                state_next = REQUEST;
            end

            REQUEST: begin
                // Move to WAIT when all requests have been accepted
                if (req_accepted && (req_ptr == N_TXNS - 1))
                    state_next = WAIT;
            end

            WAIT: begin
                // Stay until all responses received
                if (rsp_received && (rsp_ptr == N_TXNS - 1))
                    state_next = DONE;
            end

            DONE: state_next = DONE;

            default: state_next = IDLE;
        endcase
    end

    // ---------------------------------------------------------
    //  Output logic (A channel)
    // ---------------------------------------------------------
    always_comb begin
        obi_req_o   = 1'b0;
        obi_addr_o  = '0;
        obi_we_o    = 1'b0;
        obi_be_o    = 4'hF;
        obi_wdata_o = '0;

        if (state == REQUEST) begin
            // Issue next request if:
            //   (a) there are still transactions to send, AND
            //   (b) we haven't exceeded MAX_OUTSTANDING in-flight
            if ((req_ptr < N_TXNS) && (in_flight < MAX_OUTSTANDING)) begin
                obi_req_o   = 1'b1;
                obi_addr_o  = txn_addr[req_ptr];
                obi_we_o    = txn_we[req_ptr];
                obi_be_o    = txn_be[req_ptr];
                obi_wdata_o = txn_wdata[req_ptr];
            end
        end
    end

    assign done_o = (state == DONE);

endmodule
