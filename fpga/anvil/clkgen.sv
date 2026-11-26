///////////////////////////////////////////////////////////////////////
// clkgen
//
// Purpose: SoC clock generator for the Nexys A7. Turns the 100 MHz board
//          oscillator into a 50 MHz clock with a PLL (Xilinx 7-series
//          clock manager), so the clock the SoC really runs at is the
//          one the timing constraint describes.
//            VCO     = 100 MHz * CLKFBOUT_MULT / DIVCLK_DIVIDE = 1000 MHz
//                      (legal range 800..1600 MHz, speed grade -1)
//            ClkOut  = VCO / CLKOUT0_DIVIDE = 50 MHz
//          Locked goes high once the PLL output is stable. The SoC is
//          held in reset until then.
//          Board primitives only, so it cannot be simulated. top.sv
//          leaves it out when NO_CLKGEN is defined.
//          A PLL, not an MMCM: the F4PGA architecture for the xc7a100t
//          has no MMCME2_ADV_VPR model, so packing an MMCM fails for the
//          Nexys A7-100T. PLLE2_ADV is modelled for both the 100T and
//          the 50T. The unused dynamic reconfiguration ports are tied
//          off, and CLKINSEL selects CLKIN1. The feedback goes straight
//          from CLKFBOUT to CLKFBIN.
// Author:  Ratko Pilipovic
// Date:    24 November 2026
///////////////////////////////////////////////////////////////////////

module clkgen (
  input  logic ClkIn,      // 100 MHz board clock
  output logic ClkOut,     // 50 MHz SoC clock
  output logic Locked);    // PLL output is stable

  logic ClkRaw, ClkFb;

  PLLE2_ADV #(
    .CLKIN1_PERIOD  (10.0),       // 100 MHz input
    .DIVCLK_DIVIDE  (1),
    .CLKFBOUT_MULT  (10),         // VCO = 1000 MHz
    .CLKOUT0_DIVIDE (20)          // 1000 / 20 = 50 MHz
  ) pll (
    .CLKIN1   (ClkIn),
    .CLKIN2   (1'b0),
    .CLKINSEL (1'b1),
    .CLKFBIN  (ClkFb),
    .CLKFBOUT (ClkFb),
    .CLKOUT0  (ClkRaw),
    .LOCKED   (Locked),
    .RST      (1'b0),
    .PWRDWN   (1'b0),
    .DADDR    (7'b0), .DCLK(1'b0), .DEN(1'b0), .DI(16'b0), .DWE(1'b0));

  // global clock buffer for the SoC clock
  BUFG clkbuf(.I(ClkRaw), .O(ClkOut));

endmodule
