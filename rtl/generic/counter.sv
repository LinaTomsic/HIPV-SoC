///////////////////////////////////////////////////////////////////////
// counter
//
// Purpose: Parameterized up-counter with synchronous reset and enable.
//          Count increments by one every cycle En is high and wraps
//          at 2^WIDTH. Built from flopenr and adder.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module counter #(parameter WIDTH = 8) (
  input  logic             clk, reset, en,
  output logic [WIDTH-1:0] Count);

  logic [WIDTH-1:0] Next;

  adder   #(WIDTH) incr(.A(Count), .B(WIDTH'(1)), .Y(Next));
  flopenr #(WIDTH) cntreg(.clk(clk), .reset(reset), .en(en),
                          .D(Next), .Q(Count));

endmodule
