///////////////////////////////////////////////////////////////////////
// gpio
//
// Purpose: General-purpose I/O peripheral, OBI slave.
//          Register map (byte offsets):
//            0x00 GPO  output register (read back)
//            0x04 GPI  input pins, registered once
//          Writes honour the byte enables by masking (bytes not enabled
//          are written as zero).
//          Every access takes one cycle: Gnt is always high, Rvalid
//          follows an accepted request one cycle later.
// Author:  Ratko Pilipovic
// Date:    17 August 2026
///////////////////////////////////////////////////////////////////////

// ObiAddr/ObiWdata are only partly used: registers sit at word offsets below
// 0x80 and are narrower than 32 bits.
/* verilator lint_off UNUSEDSIGNAL */
module gpio #(parameter NUM_IN = 8, parameter NUM_OUT = 8) (
  input  logic               clk, reset,
  // OBI slave port
  input  logic               ObiReq,
  output logic               ObiGnt,
  input  logic [31:0]        ObiAddr,
  input  logic               ObiWe,
  input  logic [3:0]         ObiBe,
  input  logic [31:0]        ObiWdata,
  output logic               ObiRvalid,
  output logic [31:0]        ObiRdata,
  // pins
  input  logic [NUM_IN-1:0]  GpioIn,
  output logic [NUM_OUT-1:0] GpioOut);
/* verilator lint_on UNUSEDSIGNAL */

  // register word indices (ObiAddr[6:2])
  localparam logic [4:0] GPO = 5'd0;
  localparam logic [4:0] GPI = 5'd1;

  logic        Accept, WeQ, WrGpo;
  logic [4:0]  AddrQ;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [31:0] ByteMask;   // only the low NUM_OUT bits are used
  /* verilator lint_on UNUSEDSIGNAL */
  logic [NUM_IN-1:0] GpioInQ;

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
  assign ByteMask = {{8{ObiBe[3]}}, {8{ObiBe[2]}}, {8{ObiBe[1]}}, {8{ObiBe[0]}}};
  assign WrGpo    = Accept & ObiWe & (ObiAddr[6:2] == GPO);

  flopenr #(NUM_OUT) gporeg(.clk(clk), .reset(reset), .en(WrGpo),
                            .D(ObiWdata[NUM_OUT-1:0] & ByteMask[NUM_OUT-1:0]),
                            .Q(GpioOut));

  // inputs are registered once before they can be read
  flopenr #(NUM_IN) gpireg(.clk(clk), .reset(reset), .en(1'b1),
                           .D(GpioIn), .Q(GpioInQ));

  // ---------------------------------------------------------------
  // read: selected in the response phase
  // ---------------------------------------------------------------
  always_comb begin
    ObiRdata = '0;
    if (ObiRvalid & ~WeQ)
      case (AddrQ)
        GPO:     ObiRdata = 32'(GpioOut);
        GPI:     ObiRdata = 32'(GpioInQ);
        default: ObiRdata = '0;
      endcase
  end

endmodule
