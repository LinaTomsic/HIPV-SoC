# Peripherals

OBI slaves for the HIPV SoC: `uart.sv`, `gpio.sv`, `timer.sv`. `uart_system.sv` is the
UART serial engine: the transmitter is `uarttx.sv` and the receiver is
`uartrx.sv`. `uart_system.sv` keeps the one-word buffer `interface_circuit` (from
https://github.com/RatkoFri/obi_uart, lint-waived in `config/periph.vlt`).

`uarttx.sv` is the 06_lab transmitter merged into one file with the same hierarchy
(`uarttx` > `baudgen`, `shiftreg`, `uarttxctrl`). The baud rate is programmable:
`Limit` (clock cycles per bit, the UART `SPEED` register) is an input of `baudgen`
instead of a parameter. Change it only while no frame is being sent.

`uartrx.sv` is written in the same style (`uartrx` > `baudgen`, `shiftin`, `uartrxctrl`)
and reuses `baudgen` from `uarttx.sv`. It samples 16 times per bit, so its `baudgen` gets
`Limit >> 4`. The baud generator is held cleared while the FSM is in IDLE, which aligns
the sample ticks with the start bit without a separate reset pulse.

## OBI slave interface

All three peripherals use the same short block, with no state machine:

- `ObiGnt = 1'b1`. Every register access completes in one cycle, so a request can always
  be accepted. Grant does not depend on `ObiReq`. A peripheral that needs wait states
  would drive its own ready signal here instead.
- `Accept = ObiReq & ObiGnt` is the address phase. It captures `ObiWe` and the register
  word index `ObiAddr[6:2]` (`WeQ`, `AddrQ`).
- `ObiRvalid` is `Accept` delayed by one cycle, so there is exactly one response per
  accepted request, for writes too.
- Writes are decoded in the address phase (`Accept & ObiWe & index match`). Byte enables
  mask the written data: bytes that are not enabled are written as zero.
- Reads are selected in the response phase from `AddrQ`, and `ObiRdata` is zero when
  there is no read response. Read side effects (the UART RX pop) also happen in the
  response phase.
- `rready` and `rerr` are not part of this project's OBI subset.

State uses `flopenr` and the new `counter` from `rtl/generic/`, with active-high
synchronous reset.

## Fixes carried over from the standalone repos (worth pushing back)

### timer: counter clear

The old std-lib `cntr` had a `clear` input that was left unconnected and floated. The
generic `counter` has no `clear`. The timer clears it through `reset | Conf[1]`.

### uart: tx_start timing

`tx_start` is registered one cycle after the TX write (marked `HIPV FIX` in `uart.sv`).
The original drove the transmitter FSM's `tx_start` combinationally from the write
enable, so the FSM latched the TX buffer's *pre-write* value on the same edge the buffer
updated: every byte transmitted one write late and the first frame was 0x00. Verified in
`tb/unit/uart`: `frames = ['0x0', '0xa3']` before, `['0xa3', '0x5c']` after.

## Register maps

UART (`0x2000_0000`): 0x00 CONF, 0x04 SPEED (baud limit in clk cycles/bit), 0x08 TX
(write starts transmission), 0x0C RX, 0x10 STATUS {bit1: rx available, bit0: tx empty}.

TIMER (`0x2000_1000`): 0x00 CONF {bit1: reset counter, bit0: enable}, 0x04 COUNT_LO
(ro), 0x08 COUNT_HI (ro), 0x0C CMP_LO, 0x10 CMP_HI. `Overflow` is a *level*
(`count >= {CMP_HI, CMP_LO}`), not a sticky flag, and both compare registers reset to
0 — so it is asserted out of reset. Software must program the compare before enabling
the counter. It is the future machine-timer interrupt source.

GPIO (`0x2000_2000`): 0x00 GPO (write drives pins; note byte-enable masks to zero,
always write with be=0xF), 0x04 GPI (registered input pins).
