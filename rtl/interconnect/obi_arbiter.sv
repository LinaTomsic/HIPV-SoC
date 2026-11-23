///////////////////////////////////////////////////////////////////////
// obi_arbiter
//
// Purpose: Fixed-priority request arbiter for one crossbar slave port.
//          Drives a one-hot grant to the lowest-indexed requesting
//          master (priority encoder). Purely combinational.
// Author:  Ratko Pilipovic
// Date:    12 August 2026
///////////////////////////////////////////////////////////////////////

module obi_arbiter #(parameter NUM_MASTERS = 2) (
  input  logic [NUM_MASTERS-1:0] Req,
  output logic [NUM_MASTERS-1:0] Grant);

  // scan from the highest index down so the lowest set bit wins last
  always_comb begin
    Grant = '0;
    for (int i = NUM_MASTERS - 1; i >= 0; i--)
      if (Req[i]) begin
        Grant    = '0;
        Grant[i] = 1'b1;
      end
  end

endmodule
