///////////////////////////////////////////////////////////////////////
// alu
//
// Purpose: Arithmetic-logic unit for the HIPV core. Implements the
//          ten RV32I integer operations selected by ALUControl
//          (encoding in hipv_pkg). Shift amount is B[4:0].
// Author:  Ratko Pilipovic
// Date:    10 August 2026
///////////////////////////////////////////////////////////////////////

module alu (input  logic [31:0] A, B,
            input  logic [4:0]  ALUControl,
            output logic [31:0] Y);

  import hipv_pkg::*;

  // HW1 Task 1: add the Zba/Zbb operations. Look for hardware you can
  // reuse (adder, comparator, logic ops) before adding new blocks.
 

  always_comb
    case (ALUControl)
      ALU_ADD:    Y = A + B;
      ALU_SUB:    Y = A - B;
      ALU_SLL:    Y = A << B[4:0];
      ALU_SLT:    Y = {31'b0, $signed(A) < $signed(B)};
      ALU_SLTU:   Y = {31'b0, A < B};
      ALU_XOR:    Y = A ^ B;
      ALU_SRL:    Y = A >> B[4:0];
      ALU_SRA:    Y = $unsigned($signed(A) >>> B[4:0]);
      ALU_OR:     Y = A | B;
      ALU_AND:    Y = A & B;
      ALU_SH1ADD: Y = {A[30:0], 1'b0} + B;
      ALU_SH2ADD: Y = {A[29:0], 2'b00} + B;
      ALU_SH3ADD: Y = {A[28:0], 3'b000} + B;
      ALU_ANDN:   Y = A & ~B;
      ALU_ORN:    Y = A | ~B;
      ALU_XNOR:   Y = ~(A ^ B);
      ALU_MIN:    Y = ($signed(A) < $signed(B)) ? A : B;
      ALU_MINU:   Y = (A < B) ? A : B;
      ALU_MAX:    Y = ($signed(A) > $signed(B)) ? A : B;
      ALU_MAXU:   Y = (A > B) ? A : B;
      ALU_CLZ: begin
        Y = 32'd32;
        for (int i = 31; i >= 0; i--) begin
          if (A[i]) begin
            Y = 32'(31 - i);
            break;
          end
        end
      end
      ALU_CPOP: begin
        Y = 32'b0;
        for (int i = 0; i < 32; i++) begin
          Y = Y + {31'b0, A[i]};
        end
      end
      default:    Y = 32'b0;
    endcase

endmodule

