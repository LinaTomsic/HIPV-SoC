///////////////////////////////////////////////////////////////////////
// idudec
//
// Purpose: Control decoder for the Decode stage. The main decoder
//          maps the opcode to a control word; the ALU decoder refines
//          ALUControlD from funct3/funct7 for R-type and I-type ALU
//          instructions. jalr computes its target on the ALU
//          (rs1 + imm); branch and jal targets use the dedicated
//          PC + imm adder in Execute.
//          Unimplemented opcodes (fence, system, ...) decode to an
//          all-zero control word and pass through as a nop.
// Author:  Ratko Pilipovic
// Date:    10 August 2026
///////////////////////////////////////////////////////////////////////

module idudec (input  logic [6:0] OpD,
                input logic [4:0] Rs2D,
               input  logic [2:0] Funct3D,
               // HW1 Task 1: funct7[5] alone cannot tell the new instructions
               // apart. Which instruction bits does the decoder need?
               input  logic   [6:0]    Funct7D,
               output logic       RegWriteD,
               output logic [2:0] ImmSrcD,
               output logic [1:0] ALUSrcAD,
               output logic       ALUSrcBD,
               output logic       MemWriteD,
               output logic [1:0] ResultSrcD,
               // HW1 Task 2: a control output that marks a multiply
               output logic MulD,
               output logic       BranchD, JumpD, JalrD,
               output logic [4:0] ALUControlD);

  import hipv_pkg::*;

  logic [14:0] ControlsD;
  logic [1:0]  ALUOpD;
  logic        RtypeSubD;

  assign {RegWriteD, ImmSrcD, ALUSrcAD, ALUSrcBD, MemWriteD, ResultSrcD,
          BranchD, JumpD, JalrD, ALUOpD} = ControlsD;
  assign RtypeSubD = Funct7D[5] & OpD[5];
  assign MulD = (OpD == OP_RTYPE) && (Funct7D == 7'b0000001) && (Funct3D[2] == 0);

  // main decoder
  // HW1 Task 2: mul* must reach the multiplier; div/divu/rem/remu (also
  // OP_RTYPE) must not write a register.
  //                            RegWrite ImmSrc SrcA       SrcB  MemWrite ResultSrc   Branch Jump  Jalr  ALUOp
  always_comb
      case (OpD)
        OP_RTYPE: begin
                    if ((Funct7D == 7'b0000001) && Funct3D[2])
                      ControlsD = 15'd0; // nop
                    else
                      ControlsD = {1'b1, IMM_I, SRCA_RF,   1'b0, 1'b0, RESULT_ALU, 1'b0, 1'b0, 1'b0, (MulD ? 2'b00 : 2'b10)};
                  end
        OP_IALU:      ControlsD = {1'b1, IMM_I, SRCA_RF,   1'b1, 1'b0, RESULT_ALU, 1'b0, 1'b0, 1'b0, 2'b10};
        OP_LOAD:      ControlsD = {1'b1, IMM_I, SRCA_RF,   1'b1, 1'b0, RESULT_MEM, 1'b0, 1'b0, 1'b0, 2'b00};
        OP_STORE:     ControlsD = {1'b0, IMM_S, SRCA_RF,   1'b1, 1'b1, RESULT_ALU, 1'b0, 1'b0, 1'b0, 2'b00};
        OP_BRANCH:    ControlsD = {1'b0, IMM_B, SRCA_RF,   1'b0, 1'b0, RESULT_ALU, 1'b1, 1'b0, 1'b0, 2'b01};
        OP_JAL:       ControlsD = {1'b1, IMM_J, SRCA_RF,   1'b0, 1'b0, RESULT_PC4, 1'b0, 1'b1, 1'b0, 2'b00};
        OP_JALR:      ControlsD = {1'b1, IMM_I, SRCA_RF,   1'b1, 1'b0, RESULT_PC4, 1'b0, 1'b0, 1'b1, 2'b00};
        OP_LUI:       ControlsD = {1'b1, IMM_U, SRCA_ZERO, 1'b1, 1'b0, RESULT_ALU, 1'b0, 1'b0, 1'b0, 2'b00};
        OP_AUIPC:     ControlsD = {1'b1, IMM_U, SRCA_PC,   1'b1, 1'b0, RESULT_ALU, 1'b0, 1'b0, 1'b0, 2'b00};
        default:      ControlsD = 15'b0;  // unimplemented opcode: nop
      endcase
  // ALU decoder
    always_comb
      if (ALUOpD == 2'b10) begin
        ALUControlD = ALU_ADD;
        case (Funct3D)
          3'b000: begin
            if (RtypeSubD) ALUControlD = ALU_SUB;
            else           ALUControlD = ALU_ADD;
          end
          3'b001: begin
            if (OpD == OP_IALU && Funct7D == 7'b0110000 && Rs2D == 5'b00000)      ALUControlD = ALU_CLZ;
              else if (OpD == OP_IALU && Funct7D == 7'b0110000 && Rs2D == 5'b00001) ALUControlD = ALU_CPOP;
            else                                                                  ALUControlD = ALU_SLL;
          end
          3'b010: begin
            if (OpD == OP_RTYPE && Funct7D == 7'b0010000) ALUControlD = ALU_SH1ADD;
            else                                          ALUControlD = ALU_SLT;
          end
          3'b011: ALUControlD = ALU_SLTU;
          3'b100: begin
            if (OpD == OP_RTYPE && Funct7D == 7'b0100000)      ALUControlD = ALU_XNOR;
            else if (OpD == OP_RTYPE && Funct7D == 7'b0000101) ALUControlD = ALU_MIN;
            else if (OpD == OP_RTYPE && Funct7D == 7'b0010000) ALUControlD = ALU_SH2ADD;
            else                                              ALUControlD = ALU_XOR;
          end
          3'b101: begin
            if (OpD == OP_RTYPE && Funct7D == 7'b0000101)      ALUControlD = ALU_MINU;
            else if (Funct7D[5])                              ALUControlD = ALU_SRA;
            else                                              ALUControlD = ALU_SRL;
          end
          3'b110: begin
            if (OpD == OP_RTYPE && Funct7D == 7'b0100000)      ALUControlD = ALU_ORN;
            else if (OpD == OP_RTYPE && Funct7D == 7'b0000101) ALUControlD = ALU_MAX;
            else if (OpD == OP_RTYPE && Funct7D == 7'b0010000) ALUControlD = ALU_SH3ADD;
            else                                              ALUControlD = ALU_OR;
          end
          3'b111: begin
            if (OpD == OP_RTYPE && Funct7D == 7'b0100000)      ALUControlD = ALU_ANDN;
            else if (OpD == OP_RTYPE && Funct7D == 7'b0000101) ALUControlD = ALU_MAXU;
            else                                              ALUControlD = ALU_AND;
          end
          default: ALUControlD = ALU_ADD;
        endcase
      end else begin
        ALUControlD = ALU_ADD;  // address / target computation
      end

endmodule
