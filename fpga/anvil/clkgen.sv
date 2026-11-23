///////////////////////////////////////////////////////////////////////
// clkgen
//
// Purpose: SoC clock generator for the Nexys A7. Turns the 100 MHz board
//          oscillator into a 50 MHz clock with an MMCM (Xilinx 7-series
//          clock manager), so the clock the SoC really runs at is the
//          one the timing constraint describes.
//            VCO     = 100 MHz * CLKFBOUT_MULT_F / DIVCLK_DIVIDE = 1000 MHz
//                      (legal range 600..1200 MHz, speed grade -1)
//            ClkOut  = VCO / CLKOUT0_DIVIDE_F = 50 MHz
//          Locked goes high once the MMCM output is stable. The SoC is
//          held in reset until then.
//          Board primitives only, so it cannot be simulated. top.sv
//          leaves it out when NO_CLKGEN is defined.
//          MMCME2_ADV is instantiated directly. The simplified
//          MMCME2_BASE wrapper does not work in the Anvil flow: Yosys
//          does not lower it to the MMCME2_ADV primitive that the VPR
//          architecture models, and packing fails. The ports this design
//          does not use (dynamic reconfiguration, phase shift) are tied
//          off, and CLKINSEL selects CLKIN1. The feedback goes straight
//          from CLKFBOUT to CLKFBIN, as in the hw1 branch version that
//          was confirmed on hardware.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module clkgen (
  input  logic ClkIn,      // 100 MHz board clock
  output logic ClkOut,     // 50 MHz SoC clock
  output logic Locked);    // MMCM output is stable

  logic ClkRaw, ClkFb;

  MMCME2_ADV #(
    .CLKIN1_PERIOD    (10.0),     // 100 MHz input
    .DIVCLK_DIVIDE    (1),
    .CLKFBOUT_MULT_F  (10.0),     // VCO = 1000 MHz
    .CLKOUT0_DIVIDE_F (20.0)      // 1000 / 20 = 50 MHz
  ) mmcm (
    .CLKIN1   (ClkIn),
    .CLKIN2   (1'b0),
    .CLKINSEL (1'b1),
    .CLKFBIN  (ClkFb),
    .CLKFBOUT (ClkFb),
    .CLKOUT0  (ClkRaw),
    .LOCKED   (Locked),
    .RST      (1'b0),
    .PWRDWN   (1'b0),
    .DADDR    (7'b0), .DCLK(1'b0), .DEN(1'b0), .DI(16'b0), .DWE(1'b0),
    .PSCLK    (1'b0), .PSEN(1'b0), .PSINCDEC(1'b0));

  // global clock buffer for the SoC clock
  BUFG clkbuf(.I(ClkRaw), .O(ClkOut));

endmodule
