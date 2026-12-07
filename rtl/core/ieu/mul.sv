///////////////////////////////////////////////////////////////////////
// mul
//
// Purpose: Multi-cycle multiplier for the Zmmul extension (mul, mulh,
//          mulhsu, mulhu), built around a single 16x16 unsigned
//          multiplier that computes one partial product per cycle.
//          Datapath only; the sequencing lives in mulctrl.
//
//          Interface contract (checked by tb/unit/mul):
//          - Start is a one-cycle pulse, asserted only while Busy = 0.
//            A, B and Funct3 are valid ONLY in the Start cycle; the
//            unit must capture whatever it needs from them.
//          - Busy is 1 from the cycle after Start until the result
//            has been acknowledged.
//          - Done = 1 means Result holds the final value. Done and
//            Result stay stable until Ack.
//          - Ack is asserted together with Done in the cycle the
//            result is consumed; the unit is idle again (Busy = 0)
//            in the next cycle.
//          - Done must rise at most 8 cycles after Start.
//
//          HW1 Task 2: replace the placeholder below with your
//          implementation. See docs/LectureNotes/HW1.md.
// Author:  <your name>
// Date:    <date>
///////////////////////////////////////////////////////////////////////

module mul (input  logic        clk, reset,
            input  logic        Start, Ack,
            input  logic [31:0] A, B,
            input  logic [2:0]  Funct3,
            output logic        Busy, Done,
            output logic [31:0] Result);

  logic AccEnable, HighWord;
  logic [1:0] Step;
  logic [15:0] A16, B16;
  logic [31:0] P;
  logic [31:0] AReg, BReg;
  logic [31:0] Correction;
  logic [63:0] Acc, AccInit, PShifted;

  mulctrl ctrl (
    .clk(clk), .reset(reset),
    .Start(Start), .Ack(Ack),
    .Busy(Busy), .Done(Done), .AccEnable(AccEnable),
    .Step(Step)
  );

  assign A16 = Step[1] ? AReg[31:16] : AReg[15:0];
  assign B16 = Step[0] ? BReg[31:16] : BReg[15:0];
  assign P = A16 * B16;

  assign AccInit = {Correction, 32'd0};
  assign Correction = 32'd0 - ((A[31] && ((Funct3 == 3'b001) || (Funct3 == 3'b010))) ? B : 32'd0) // mulh, mulhsu
                            - ((B[31] && (Funct3 == 3'b001)) ? A : 32'd0); // mulh

  always_comb begin
    case (Step)
      2'b00: PShifted = {32'd0, P};
      2'b01: PShifted = {16'd0, P, 16'd0};
      2'b10: PShifted = {16'd0, P, 16'd0};
      2'b11: PShifted = {P, 32'd0};
      default: PShifted = 64'd0;
    endcase
  end

  always_ff @(posedge clk) begin
    if (reset) begin
      AReg <= 32'd0;
      BReg <= 32'd0;
      HighWord <= 1'd0;
      Acc <= 64'd0;
    end else if (Start) begin
      AReg <= A;
      BReg <= B;
      HighWord <= (Funct3 != 3'b000);
      Acc <= AccInit;
    end else if (AccEnable) begin
      Acc <= Acc + PShifted;
    end
  end


  assign Result = HighWord ? Acc[63:32] : Acc[31:0];

endmodule
