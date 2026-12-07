///////////////////////////////////////////////////////////////////////
// mulctrl
//
// Purpose: Control unit for mul: sequences the four partial products
//          (IDLE -> BUSY -> DONE) and drives the datapath enables
//          and the step counter.
//
//          HW1 Task 2: define the ports you need and implement the
//          state machine, then instantiate this module inside mul.
//          The file is already listed in every testbench Makefile and
//          in scripts/anvil_flow.py.
// Author:  Ida Zeljkovic
// Date:    5.12.2026
///////////////////////////////////////////////////////////////////////


module mulctrl (
    input logic clk, reset,
    input logic Start, Ack,
    output logic Busy, Done, AccEnable,
    output logic [1:0] Step
);

    typedef enum logic [1:0] {IDLE, BUSY, DONE} statetype;
    
    statetype State, NextState;
    logic [1:0] NextStep;

    // output signals
    assign Busy = (State != IDLE);
    assign Done = (State == DONE);
    assign AccEnable = (State == BUSY);


    always_ff @(posedge clk) begin
        if (reset) begin
            State <= IDLE;
            Step <= 2'b00;
        end else begin
            State <= NextState;
            Step <= NextStep;
        end
    end

    always_comb begin
        NextState = State;
        NextStep = Step;

        case (State)
            IDLE:   if (Start) begin
                        NextState = BUSY;
                        NextStep = 2'b00;
                    end
            
            BUSY:   if (Step == 2'b11)
                        NextState = DONE;
                    else
                        NextStep = Step + 1;

            DONE:   if (Ack)
                        NextState = IDLE;
            
            default: begin
                        NextState = IDLE;
                        NextStep = 2'b00;
                    end
        endcase
    end

endmodule
