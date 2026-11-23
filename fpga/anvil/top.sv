///////////////////////////////////////////////////////////////////////
// top
//
// Purpose: FPGA wrapper for the HIPV SoC on the Digilent Nexys A7-100T,
//          built with Anvil (F4PGA). Board plumbing only — no design
//          logic lives here:
//            - the clock block (clkgen, an MMCM) turns the 100 MHz board
//              clock into the 50 MHz SoC clock. Define NO_CLKGEN to
//              leave it out and clock the SoC from the board clock
//              directly (100 MHz), see docs/FPGA.md
//            - converts the active-low CPU_RESETN button to the SoC's
//              synchronous active-high reset, through a synchroniser,
//              plus a power-on reset so the SoC starts without the
//              button being pressed
//            - maps GPIO to the LEDs and slide switches
//            - maps the UART to the USB-serial bridge
//            - shows the timer compare match on the top LED
//
//          Deliberately free of package imports and type parameters:
//          Anvil converts project sources with sv2v, and this file is
//          kept simple enough to survive any conversion path.
// Author:  Ratko Pilipovic
// Date:    20 August 2026
///////////////////////////////////////////////////////////////////////

module top #(parameter RAM_ADDR_WIDTH = 14,          // 2^14 words = 64 KiB
             parameter INIT_FILE      = "firmware.hex")
           (input  logic       clk,          // board clock, 100 MHz (see XDC)
            input  logic       cpu_resetn,   // active-low push button
            output logic       uart_tx,      // to the USB-serial RXD
            input  logic       uart_rx,      // from the USB-serial TXD
            input  logic [7:0] sw,           // slide switches -> GPIO in
            output logic [7:0] led,          // LEDs <- GPIO out
            output logic       led_timer);   // timer compare match

  // ---------------------------------------------------------------
  // SoC clock
  //
  // Default: clkgen makes the 50 MHz SoC clock from the 100 MHz board
  // clock and reports Locked when it is stable.
  // NO_CLKGEN: no clock block, the SoC runs from the board clock
  // (100 MHz) and Locked is tied high. Use it to look at timing without
  // the MMCM, and for simulation (Verilator has no MMCM model).
  // Software must be built with the matching CPU_HZ, see docs/FPGA.md.
  // ---------------------------------------------------------------
  logic SocClk, Locked;

`ifdef NO_CLKGEN
  assign SocClk = clk;
  assign Locked = 1'b1;
`else
  clkgen clkblock(.ClkIn(clk), .ClkOut(SocClk), .Locked(Locked));
`endif

  // ---------------------------------------------------------------
  // reset: active-low button -> synchronous active-high reset
  //
  // Two flops synchronise the release edge into the SoC clock domain.
  // The SoC resets synchronously, so the clock must be running while
  // reset is asserted. Reset is also held while the clock block is not
  // Locked, and Locked passes through the same two flops.
  //
  // PorCount additionally holds reset for the first 15 clocks after
  // configuration (and after every loss of lock), so the SoC starts
  // cleanly even if the button is never pressed.
  // ---------------------------------------------------------------
  logic       ResetSyncQ, ResetSync;
  logic [3:0] PorCount;
  logic       PorReset;
  logic       SocReset;

  initial begin
    PorCount   = 4'd0;
    ResetSyncQ = 1'b1;
    ResetSync  = 1'b1;
  end

  always_ff @(posedge SocClk) begin
    ResetSyncQ <= ~cpu_resetn | ~Locked;   // button pressed or clock not stable
    ResetSync  <= ResetSyncQ;
  end

  always_ff @(posedge SocClk)
    if (~Locked)               PorCount <= 4'd0;
    else if (PorCount != 4'hF) PorCount <= PorCount + 4'd1;

  assign PorReset = (PorCount != 4'hF);
  assign SocReset = ResetSync | PorReset;

  // ---------------------------------------------------------------
  // the SoC
  //
  // INIT_FILE is resolved by the synthesiser relative to the directory
  // the build runs in, so firmware.hex sits in the project root. Build
  // it from sw/ — see docs/FPGA.md.
  // ---------------------------------------------------------------
  hipv_soc #(.RAM_ADDR_WIDTH(RAM_ADDR_WIDTH),
             .INIT_FILE(INIT_FILE),
             .GPIO_WIDTH(8))
    soc(.clk(SocClk), .reset(SocReset),
        .Tx(uart_tx), .Rx(uart_rx),
        .GpioIn(sw), .GpioOut(led),
        .TimerOverflow(led_timer));

endmodule
