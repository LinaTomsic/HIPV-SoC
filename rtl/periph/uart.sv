///////////////////////////////////////////////////////////////////////
// uart
//
// Purpose: UART peripheral, OBI slave. The serial engine is in
//          uart_system.sv.
//          Register map (byte offsets):
//            0x00 CONF
//            0x04 SPEED   baud limit in clk cycles per bit
//            0x08 TX      write starts transmission
//            0x0C RX      read pops the received byte
//            0x10 STATUS  {bit1: rx data available, bit0: tx empty}
//          Every access takes one cycle: Gnt is always high, Rvalid
//          follows an accepted request one cycle later.
// Author:  Ratko Pilipovic
// Date:    17 August 2026
///////////////////////////////////////////////////////////////////////

// ObiAddr/ObiWdata are only partly used: registers sit at word offsets below
// 0x80 and are narrower than 32 bits.
/* verilator lint_off UNUSEDSIGNAL */
module uart (input  logic        clk, reset,
             // OBI slave port
             input  logic        ObiReq,
             output logic        ObiGnt,
             input  logic [31:0] ObiAddr,
             input  logic        ObiWe,
             input  logic [3:0]  ObiBe,
             input  logic [31:0] ObiWdata,
             output logic        ObiRvalid,
             output logic [31:0] ObiRdata,
             // serial pins
             output logic        Tx,
             input  logic        Rx);
/* verilator lint_on UNUSEDSIGNAL */

  // register word indices (ObiAddr[6:2])
  localparam logic [4:0] CONF   = 5'd0;
  localparam logic [4:0] SPEED  = 5'd1;
  localparam logic [4:0] TXREG  = 5'd2;
  localparam logic [4:0] RXREG  = 5'd3;
  localparam logic [4:0] STATUS = 5'd4;

  logic        Accept, WeQ;
  logic [4:0]  AddrQ;
  logic [31:0] ByteMask, MaskedWdata;
  logic        WrConf, WrSpeed, WrTx, RdRx;
  logic [31:0] Conf, Speed, TxData, RxData, Status;
  logic        TxStartQ, TxDone, TxEmpty, RxDone, RxEmpty;
  logic [7:0]  RxByte;

  // ---------------------------------------------------------------
  // OBI slave interface
  // ---------------------------------------------------------------
  // Every access completes in one cycle, so a new request can always
  // be accepted. Gnt does not depend on Req.
  assign ObiGnt = 1'b1;
  assign Accept = ObiReq & ObiGnt;

  // the response follows the accepted request one cycle later
  flopenr #(1) validreg(.clk(clk), .reset(reset), .en(1'b1),
                        .D(Accept), .Q(ObiRvalid));
  flopenr #(1) wereg(.clk(clk), .reset(reset), .en(Accept),
                     .D(ObiWe), .Q(WeQ));
  flopenr #(5) addrreg(.clk(clk), .reset(reset), .en(Accept),
                       .D(ObiAddr[6:2]), .Q(AddrQ));

  // ---------------------------------------------------------------
  // write: decoded in the address phase
  // ---------------------------------------------------------------
  assign ByteMask    = {{8{ObiBe[3]}}, {8{ObiBe[2]}}, {8{ObiBe[1]}}, {8{ObiBe[0]}}};
  assign MaskedWdata = ObiWdata & ByteMask;

  assign WrConf  = Accept & ObiWe & (ObiAddr[6:2] == CONF);
  assign WrSpeed = Accept & ObiWe & (ObiAddr[6:2] == SPEED);
  assign WrTx    = Accept & ObiWe & (ObiAddr[6:2] == TXREG);

  flopenr #(32) confreg(.clk(clk), .reset(reset), .en(WrConf),
                        .D(MaskedWdata), .Q(Conf));
  flopenr #(32) speedreg(.clk(clk), .reset(reset), .en(WrSpeed),
                         .D(MaskedWdata), .Q(Speed));

  // TX buffer: loaded by a write, emptied when the transmitter is done
  interface_circuit #(.DATA_WIDTH(32)) txbuf(
    .clock(clk), .reset(reset), .r_input(ObiWdata),
    .write_req(WrTx), .read_req(TxDone),
    .rx_empty(TxEmpty), .r_out(TxData));

  // ---------------------------------------------------------------
  // read: selected in the response phase
  // ---------------------------------------------------------------
  // Reading RX pops the buffer. The pop is done in the response phase,
  // together with the data being returned, so a byte arriving in the
  // address-phase cycle cannot replace the byte being read.
  assign RdRx = ObiRvalid & ~WeQ & (AddrQ == RXREG);

  // RX buffer: loaded by the receiver, emptied by a read of RX
  interface_circuit #(.DATA_WIDTH(32)) rxbuf(
    .clock(clk), .reset(reset), .r_input({24'b0, RxByte}),
    .write_req(RxDone), .read_req(RdRx),
    .rx_empty(RxEmpty), .r_out(RxData));

  assign Status = {30'b0, ~RxEmpty, TxEmpty};

  always_comb begin
    ObiRdata = '0;
    if (ObiRvalid & ~WeQ)
      case (AddrQ)
        CONF:    ObiRdata = Conf;
        SPEED:   ObiRdata = Speed;
        TXREG:   ObiRdata = TxData;
        RXREG:   ObiRdata = RxData;
        STATUS:  ObiRdata = Status;
        default: ObiRdata = '0;
      endcase
  end

  // ---------------------------------------------------------------
  // serial engine
  // ---------------------------------------------------------------
  // HIPV FIX: tx_start is delayed by one cycle. The TX buffer and the
  // transmitter FSM's data latch both fire on the write edge, so with
  // tx_start = WrTx the FSM captures the buffer's PRE-write value and
  // every byte is transmitted one write late (first frame = 0x00).
  // Verified in tb/unit/uart: frames=['0x0','0xa3'] before the fix,
  // ['0xa3','0x5c'] after. Delaying tx_start lets the FSM sample the
  // buffer after it has updated.
  flopenr #(1) txstartreg(.clk(clk), .reset(reset), .en(1'b1),
                          .D(WrTx), .Q(TxStartQ));

  uart_system uart_inst(
    .clock(clk), .reset(reset), .limit(Speed),
    .tx_start(TxStartQ), .rx_start(1'b1),
    .data_in(TxData[7:0]), .tx(Tx), .tx_done(TxDone),
    .rx(Rx), .data_out(RxByte), .rx_done(RxDone));

endmodule
