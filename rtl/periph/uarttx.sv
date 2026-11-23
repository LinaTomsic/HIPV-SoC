///////////////////////////////////////////////////////////////////////
// uarttx.sv
//
// UART transmitter, 8N1, with a programmable baud rate. One file, same
// hierarchy as the lab design:
//   uarttx
//     baudgen      bit-period tick, Limit cycles per bit
//     shiftreg     parallel-in serial-out data register
//     uarttxctrl   frame FSM (start, data, stop)
// shiftreg uses the generic mux2 and flopenr cells (rtl/generic).
///////////////////////////////////////////////////////////////////////

///////////////////////////////////////////////////////////////////////
// uarttx
//
// Purpose: UART transmitter, 8N1 (8 data bits, no parity, 1 stop
//          bit). A one-cycle pulse on Start sends the byte on Data.
//          Busy is high while a frame is on the line. Done pulses for
//          one cycle at the end of the stop bit. Structural: baud rate
//          generator, shift register and control FSM.
//          Limit is the number of clock cycles per bit and can change
//          at run time (e.g. 868 for 100 MHz and 115200 baud). Change
//          it only while Busy is low.
// Author:  Ratko Pilipovic
// Date:    16 November 2026
///////////////////////////////////////////////////////////////////////

module uarttx (
  input  logic        clk, reset,
  input  logic        Start,
  input  logic [7:0]  Data,
  input  logic [31:0] Limit,
  output logic        Tx,
  output logic        Busy, Done);

  logic Tick, BaudClear;
  logic Load, Shift, SerialBit;

  // one Tick per bit period
  baudgen #(32)    baud(.clk(clk), .reset(reset), .Clear(BaudClear), .Limit(Limit),
                        .Tick(Tick));

  // holds the byte and presents it LSB first
  shiftreg #(8)    datareg(.clk(clk), .reset(reset), .Load(Load), .Shift(Shift),
                           .D(Data), .SerialOut(SerialBit));

  // frame sequencing
  uarttxctrl #(8)  ctrl(.clk(clk), .reset(reset), .Start(Start), .Tick(Tick),
                        .SerialBit(SerialBit), .Load(Load), .Shift(Shift),
                        .BaudClear(BaudClear), .Busy(Busy), .Done(Done), .Tx(Tx));

endmodule

///////////////////////////////////////////////////////////////////////
// baudgen
//
// Purpose: Baud rate generator. Counts clock cycles from 0 to Limit-1
//          and raises Tick for one cycle at Limit-1, so Tick fires
//          once per bit period. Clear holds the counter at 0, which
//          lets the transmitter start every frame with a full bit.
// Author:  Ratko Pilipovic
// Date:    16 November 2026
///////////////////////////////////////////////////////////////////////

module baudgen #(parameter WIDTH = 32) (
  input  logic             clk, reset,
  input  logic             Clear,
  input  logic [WIDTH-1:0] Limit,
  output logic             Tick);

  logic [WIDTH-1:0] Count, LastCount;

  // Count value at which the bit period ends
  assign LastCount = Limit - 1'b1;

  always_ff @(posedge clk)
    if (reset | Clear | Tick) Count <= '0;
    else                      Count <= Count + 1'b1;

  assign Tick = (Count == LastCount);

endmodule

///////////////////////////////////////////////////////////////////////
// shiftreg
//
// Purpose: Parallel-in, serial-out shift register. Load captures D,
//          Shift moves the contents one place towards bit 0. The bit
//          on SerialOut is always Q[0], so the LSB goes out first, as
//          the UART frame requires. Built structurally from the
//          generic mux2 and flopenr cells.
// Author:  Ratko Pilipovic
// Date:    16 November 2026
///////////////////////////////////////////////////////////////////////

module shiftreg #(parameter WIDTH = 8) (
  input  logic             clk, reset,
  input  logic             Load, Shift,
  input  logic [WIDTH-1:0] D,
  output logic             SerialOut);

  logic [WIDTH-1:0] Q, ShiftedQ, NextQ;
  logic             En;

  // Q shifted right by one, a 0 enters at the top
  assign ShiftedQ = {1'b0, Q[WIDTH-1:1]};

  // Load has priority over Shift
  mux2 #(WIDTH)    loadmux(.D0(ShiftedQ), .D1(D), .S(Load), .Y(NextQ));

  // the register updates only when loading or shifting
  assign En = Load | Shift;
  flopenr #(WIDTH) datareg(.clk(clk), .reset(reset), .en(En), .D(NextQ), .Q(Q));

  assign SerialOut = Q[0];

endmodule

///////////////////////////////////////////////////////////////////////
// uarttxctrl
//
// Purpose: Control FSM of the UART transmitter (8N1, no parity).
//          IDLE waits for Start and loads the shift register. START,
//          DATA and STOP each last one bit period, measured by Tick
//          from baudgen. DATA repeats for DATA_BITS bits, shifting
//          the register after every bit except the last.
//          Tx is registered, so the serial line never glitches. It
//          resets to 1, the idle level of a UART line.
// Author:  Ratko Pilipovic
// Date:    16 November 2026
///////////////////////////////////////////////////////////////////////

module uarttxctrl #(parameter DATA_BITS = 8) (
  input  logic clk, reset,
  input  logic Start, Tick, SerialBit,
  output logic Load, Shift, BaudClear,
  output logic Busy, Done,
  output logic Tx);

  localparam CNT_WIDTH = $clog2(DATA_BITS);
  localparam logic [CNT_WIDTH-1:0] LAST_BIT = CNT_WIDTH'(DATA_BITS - 1);

  typedef enum logic [1:0] {IDLE, START, DATA, STOP} statetype;

  statetype             State, NextState;
  logic [CNT_WIDTH-1:0] BitCount;
  logic                 LastBit, TxNext;

  // state register
  always_ff @(posedge clk)
    if (reset) State <= IDLE;
    else       State <= NextState;

  // bit counter: cleared during START, advanced at the end of every data bit
  always_ff @(posedge clk)
    if (reset | (State == START))    BitCount <= '0;
    else if ((State == DATA) & Tick) BitCount <= BitCount + 1'b1;

  assign LastBit = (BitCount == LAST_BIT);

  // next state logic
  always_comb begin
    NextState = State;  // default: hold
    case (State)
      IDLE:    if (Start) NextState = START;
      START:   if (Tick) NextState = DATA;
      DATA:    if (Tick & LastBit) NextState = STOP;
      STOP:    if (Tick) NextState = IDLE;
      default: NextState = IDLE;
    endcase
  end

  // serial line level for each state
  always_comb
    case (State)
      START:   TxNext = 1'b0;
      DATA:    TxNext = SerialBit;
      default: TxNext = 1'b1;  // IDLE and STOP
    endcase

  // output register on the serial line
  always_ff @(posedge clk)
    if (reset) Tx <= 1'b1;
    else       Tx <= TxNext;

  // outputs
  assign Load      = (State == IDLE) & Start;
  assign Shift     = (State == DATA) & Tick & ~LastBit;
  assign BaudClear = (State == IDLE);
  assign Busy      = (State != IDLE);
  assign Done      = (State == STOP) & Tick;

endmodule
