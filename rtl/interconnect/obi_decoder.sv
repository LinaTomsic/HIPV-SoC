///////////////////////////////////////////////////////////////////////
// obi_decoder
//
// Purpose: Address decoder for the HIPV SoC crossbar. Maps a master
//          address to a one-hot slave select using the address map in
//          hipv_soc_pkg. DecErr is asserted when the address falls
//          outside every mapped region; the crossbar then answers the
//          access from its internal error responder instead of
//          hanging the bus.
//          Purely combinational, one instance per master port.
// Author:  Ratko Pilipovic
// Date:    12 August 2026
///////////////////////////////////////////////////////////////////////

// The package import sits in the header so the port width can follow
// NUM_SLAVES: adding a slave to hipv_soc_pkg resizes SlaveSel here and
// in the crossbar automatically.
// The low 12 address bits are the offset inside a region and are not decoded.
/* verilator lint_off UNUSEDSIGNAL */
module obi_decoder
  import hipv_soc_pkg::*;
  (input  logic [31:0]           Addr,
   output logic [NUM_SLAVES-1:0] SlaveSel,
   output logic                  DecErr);
/* verilator lint_on UNUSEDSIGNAL */

  // A region is selected by the top address bits. The bits below them are
  // the offset inside the region, so they are not compared. This is why
  // regions must be power-of-two sized and aligned to their size.
  localparam int unsigned MEM_LSB    = 16;  // memories are 64 KiB: compare Addr[31:16]
  localparam int unsigned PERIPH_LSB = 12;  // peripherals are 4 KiB: compare Addr[31:12]

  always_comb begin
    SlaveSel = '0;
    SlaveSel[SLAVE_IMEM]  = (Addr[31:MEM_LSB]    == IMEM_BASE[31:MEM_LSB]);
    SlaveSel[SLAVE_DMEM]  = (Addr[31:MEM_LSB]    == DMEM_BASE[31:MEM_LSB]);
    SlaveSel[SLAVE_UART]  = (Addr[31:PERIPH_LSB] == UART_BASE[31:PERIPH_LSB]);
    SlaveSel[SLAVE_TIMER] = (Addr[31:PERIPH_LSB] == TIMER_BASE[31:PERIPH_LSB]);
    SlaveSel[SLAVE_GPIO]  = (Addr[31:PERIPH_LSB] == GPIO_BASE[31:PERIPH_LSB]);
  end

  assign DecErr = ~|SlaveSel;

  // Elaboration-time check, no hardware: the region sizes in hipv_soc_pkg
  // must match the number of bits compared above.
  if (IMEM_SIZE != 32'd1 << MEM_LSB || DMEM_SIZE != 32'd1 << MEM_LSB) begin : gen_check_mem
    $error("memory region size does not match MEM_LSB");
  end
  if (UART_SIZE  != 32'd1 << PERIPH_LSB || TIMER_SIZE != 32'd1 << PERIPH_LSB ||
      GPIO_SIZE  != 32'd1 << PERIPH_LSB) begin : gen_check_periph
    $error("peripheral region size does not match PERIPH_LSB");
  end

endmodule
