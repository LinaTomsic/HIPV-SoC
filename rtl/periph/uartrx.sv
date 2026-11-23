///////////////////////////////////////////////////////////////////////
// uartrx.sv
//
// UART receiver, 8N1, with a programmable baud rate, written in the
// style of uarttx.sv. One file, hierarchy:
//   uartrx
//     baudgen      sample tick, 16 per bit (baudgen is in uarttx.sv)
//     shiftin      serial-in parallel-out data register
//     uartrxctrl   frame FSM (start, data, stop)
///////////////////////////////////////////////////////////////////////

///////////////////////////////////////////////////////////////////////
// uartrx
//
// Purpose: UART receiver, 8N1 (8 data bits, no parity, 1 stop bit).
//          The line is sampled 16 times per bit period. Done pulses
//          for one cycle at the end of the stop bit, and Data holds
//          the received byte from then until the next frame. Limit is
//          the number of clock cycles per bit, the same value that
//          drives uarttx, and can change at run time while no frame
//          is being received. Structural: sample tick generator,
//          shift register and control FSM.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module uartrx (
  input  logic        clk, reset,
  input  logic        Rx,
  input  logic [31:0] Limit,
  output logic [7:0]  Data,
  output logic        Done);

  logic [31:0] SampleLimit;
  logic        Tick, BaudClear, Shift;

  // 16 sample ticks per bit: a sample tick every Limit/16 clock cycles
  assign SampleLimit = Limit >> 4;

  // one Tick per sample period
  baudgen #(32)    sampler(.clk(clk), .reset(reset), .Clear(BaudClear),
                           .Limit(SampleLimit), .Tick(Tick));

  // collects the bits as they arrive, LSB first
  shiftin #(8)     datareg(.clk(clk), .reset(reset), .Shift(Shift),
                           .SerialIn(Rx), .Q(Data));

  // frame sequencing
  uartrxctrl #(8)  ctrl(.clk(clk), .reset(reset), .Rx(Rx), .Tick(Tick),
                        .Shift(Shift), .BaudClear(BaudClear), .Done(Done));

endmodule

///////////////////////////////////////////////////////////////////////
// shiftin
//
// Purpose: Serial-in, parallel-out shift register. Shift moves the
//          contents one place towards bit 0 and takes SerialIn into
//          the top bit. After WIDTH shifts the first bit received
//          sits in Q[0], so a frame sent LSB first ends up as the
//          original byte. Built structurally from the generic flopenr
//          cell.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module shiftin #(parameter WIDTH = 8) (
  input  logic             clk, reset,
  input  logic             Shift,
  input  logic             SerialIn,
  output logic [WIDTH-1:0] Q);

  logic [WIDTH-1:0] ShiftedQ;

  // Q shifted right by one, SerialIn enters at the top
  assign ShiftedQ = {SerialIn, Q[WIDTH-1:1]};

  // the register updates only when shifting
  flopenr #(WIDTH) datareg(.clk(clk), .reset(reset), .en(Shift),
                           .D(ShiftedQ), .Q(Q));

endmodule

///////////////////////////////////////////////////////////////////////
// uartrxctrl
//
// Purpose: Control FSM of the UART receiver (8N1, no parity).
//          IDLE waits for the falling edge of the start bit. Tick
//          comes from baudgen, 16 times per bit. START waits 8 ticks,
//          to the middle of the start bit. DATA samples Rx every 16
//          ticks, so in the middle of each data bit, for DATA_BITS
//          bits. STOP waits 16 ticks for the whole stop bit.
//          The baud generator is held cleared while IDLE, so its
//          ticks line up with the start bit.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module uartrxctrl #(parameter DATA_BITS = 8) (
  input  logic clk, reset,
  input  logic Rx, Tick,
  output logic Shift, BaudClear,
  output logic Done);

  localparam CNT_WIDTH = $clog2(DATA_BITS);
  localparam logic [CNT_WIDTH-1:0] LAST_BIT = CNT_WIDTH'(DATA_BITS - 1);

  localparam OVERSAMPLE = 16;
  localparam SMP_WIDTH  = $clog2(OVERSAMPLE);
  localparam logic [SMP_WIDTH-1:0] MID_BIT = SMP_WIDTH'(OVERSAMPLE / 2 - 1);
  localparam logic [SMP_WIDTH-1:0] END_BIT = SMP_WIDTH'(OVERSAMPLE - 1);

  typedef enum logic [1:0] {IDLE, START, DATA, STOP} statetype;

  statetype             State, NextState;
  logic [SMP_WIDTH-1:0] SampleCount;
  logic [CNT_WIDTH-1:0] BitCount;
  logic                 MidBit, EndBit, LastBit;

  // state register
  always_ff @(posedge clk)
    if (reset) State <= IDLE;
    else       State <= NextState;

  // sample counter: cleared on every state change, counts Ticks within
  // a state. In DATA it wraps from 15 to 0 at the end of each bit.
  always_ff @(posedge clk)
    if (reset | (NextState != State)) SampleCount <= '0;
    else if (Tick)                    SampleCount <= SampleCount + 1'b1;

  // bit counter: cleared during START, advanced at the end of every data bit
  always_ff @(posedge clk)
    if (reset | (State == START))              BitCount <= '0;
    else if ((State == DATA) & Tick & EndBit)  BitCount <= BitCount + 1'b1;

  assign MidBit  = (SampleCount == MID_BIT);
  assign EndBit  = (SampleCount == END_BIT);
  assign LastBit = (BitCount == LAST_BIT);

  // next state logic
  always_comb begin
    NextState = State;  // default: hold
    case (State)
      IDLE:    if (~Rx) NextState = START;
      START:   if (Tick & MidBit) NextState = DATA;
      DATA:    if (Tick & EndBit & LastBit) NextState = STOP;
      STOP:    if (Tick & EndBit) NextState = IDLE;
      default: NextState = IDLE;
    endcase
  end

  // outputs
  assign Shift     = (State == DATA) & Tick & EndBit;
  assign BaudClear = (State == IDLE);
  assign Done      = (State == STOP) & Tick & EndBit;

endmodule
