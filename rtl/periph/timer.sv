///////////////////////////////////////////////////////////////////////
// timer
//
// Purpose: 64-bit timer with compare match, OBI slave.
//          Register map (byte offsets):
//            0x00 CONF  {bit1: reset counter, bit0: enable counting}
//            0x04 COUNT_LO   (read-only)
//            0x08 COUNT_HI   (read-only)
//            0x0C CMP_LO
//            0x10 CMP_HI
//          Overflow is a level: Overflow = count >= {CMP_HI, CMP_LO}.
//          Both compare registers reset to 0, so Overflow is asserted
//          out of reset - software must program the compare value
//          before (or together with) enabling the counter.
//          Overflow is the future machine-timer interrupt source; it is
//          brought to the SoC boundary until traps exist.
//          Every access takes one cycle: Gnt is always high, Rvalid
//          follows an accepted request one cycle later.
// Author:  Ratko Pilipovic
// Date:    18 August 2026
///////////////////////////////////////////////////////////////////////

// ObiAddr/ObiWdata are only partly used: registers sit at word offsets below
// 0x80 and are narrower than 32 bits.
/* verilator lint_off UNUSEDSIGNAL */
module timer (input  logic        clk, reset,
              // OBI slave port
              input  logic        ObiReq,
              output logic        ObiGnt,
              input  logic [31:0] ObiAddr,
              input  logic        ObiWe,
              input  logic [3:0]  ObiBe,
              input  logic [31:0] ObiWdata,
              output logic        ObiRvalid,
              output logic [31:0] ObiRdata,
              // compare match (machine timer interrupt source)
              output logic        Overflow);
/* verilator lint_on UNUSEDSIGNAL */

  // register word indices (ObiAddr[6:2])
  localparam logic [4:0] CONF    = 5'd0;
  localparam logic [4:0] COUNTLO = 5'd1;
  localparam logic [4:0] COUNTHI = 5'd2;
  localparam logic [4:0] CMPLO   = 5'd3;
  localparam logic [4:0] CMPHI   = 5'd4;

  logic        Accept, WeQ;
  logic [4:0]  AddrQ;
  logic [31:0] ByteMask, MaskedWdata;
  logic        WrConf, WrCmpLo, WrCmpHi;
  logic [31:0] Conf, CmpLo, CmpHi;
  logic [63:0] Count;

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
  assign WrCmpLo = Accept & ObiWe & (ObiAddr[6:2] == CMPLO);
  assign WrCmpHi = Accept & ObiWe & (ObiAddr[6:2] == CMPHI);

  flopenr #(32) confreg(.clk(clk), .reset(reset), .en(WrConf),
                        .D(MaskedWdata), .Q(Conf));
  flopenr #(32) cmploreg(.clk(clk), .reset(reset), .en(WrCmpLo),
                          .D(MaskedWdata), .Q(CmpLo));
  flopenr #(32) cmphireg(.clk(clk), .reset(reset), .en(WrCmpHi),
                         .D(MaskedWdata), .Q(CmpHi));

  // ---------------------------------------------------------------
  // counter and compare
  // ---------------------------------------------------------------
  // Conf[0] enables counting, Conf[1] holds the counter in reset
  counter #(64) cnt(.clk(clk), .reset(reset | Conf[1]), .en(Conf[0]),
                    .Count(Count));

  assign Overflow = (Count >= {CmpHi, CmpLo});

  // ---------------------------------------------------------------
  // read: selected in the response phase
  // ---------------------------------------------------------------
  always_comb begin
    ObiRdata = '0;
    if (ObiRvalid & ~WeQ)
      case (AddrQ)
        CONF:    ObiRdata = Conf;
        COUNTLO: ObiRdata = Count[31:0];
        COUNTHI: ObiRdata = Count[63:32];
        CMPLO:   ObiRdata = CmpLo;
        CMPHI:   ObiRdata = CmpHi;
        default: ObiRdata = '0;
      endcase
  end

endmodule
