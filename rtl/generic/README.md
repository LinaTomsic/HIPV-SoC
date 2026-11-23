## Standard (generic) modules for HIPV

Reusable, parameterized leaf cells written in behavioral style. Datapath modules
instantiate these structurally, per `NamingConvention.md` (section 10). This file is
updated whenever a module is added or a new user of a module appears.

### Module inventory

| Module    | File         | Parameters  | Description                                    |
|-----------|--------------|-------------|------------------------------------------------|
| `flopenr` | `flopenr.sv` | `WIDTH = 8` | Flip-flop with synchronous reset and enable    |
| `mux2`    | `mux2.sv`    | `WIDTH = 8` | 2-to-1 multiplexer                             |
| `mux3`    | `mux3.sv`    | `WIDTH = 8` | 3-to-1 multiplexer, 2-bit select               |
| `adder`   | `adder.sv`   | `WIDTH = 8` | Adder, `Y = A + B`                             |
| `counter` | `counter.sv` | `WIDTH = 8` | Up-counter with synchronous reset and enable, built from `flopenr` + `adder` |

### Port reference

- `flopenr #(WIDTH)` — `clk`, `reset`, `en`, `D[WIDTH-1:0]` → `Q[WIDTH-1:0]`.
  Reset is synchronous, active-high, clears `Q` to 0. `en` gates the update.
- `mux2 #(WIDTH)` — `D0`, `D1`, `S` → `Y`. `Y = S ? D1 : D0`.
- `mux3 #(WIDTH)` — `D0`, `D1`, `D2`, `S[1:0]` → `Y`. `S = 11` falls back to `D0`.
- `adder #(WIDTH)` — `A`, `B` → `Y`. Plain combinational add, no carry out.
- `counter #(WIDTH)` — `clk`, `reset`, `en` → `Count[WIDTH-1:0]`. Synchronous active-high
  reset to 0; `Count` increments by one each cycle `en` is high and wraps at 2^WIDTH.

### Used by

| Module    | Instantiated in         | Instance name | Purpose                          |
|-----------|-------------------------|---------------|----------------------------------|
| `flopenr` | `rtl/core/ifu/ifu.sv`   | `pcreg`       | PC register, advanced by `PCEnF` |
| `flopenr` | `rtl/core/ifu/ifu.sv`   | `instrreg`    | Fetched instruction register (`InstrF`) |
| `mux2`    | `rtl/core/ifu/ifu.sv`   | `pcmux`       | Next-PC select (PC+4 vs. branch target) |
| `adder`   | `rtl/core/ifu/ifu.sv`   | `pcadd4`      | Sequential PC+4                  |
| `flopenr` | `rtl/core/idu/idu.sv`   | `instrreg`    | F/D instruction register (`InstrD`) |
| `flopenr` | `rtl/core/idu/idu.sv`   | `pcreg`       | F/D PC register (`PCD`)          |
| `flopenr` | `rtl/core/idu/idu.sv`   | `pcplus4reg`  | F/D PC+4 register (`PCPlus4D`)   |
| `flopenr` | `rtl/core/ieu/ieu.sv`   | `rd1reg`, `rd2reg`, `immreg`, `pcreg`, `pcplus4reg`, `regsreg`, `funct3reg`, `ctrlreg` | D/E pipeline registers |
| `mux3`    | `rtl/core/ieu/ieu.sv`   | `fwdamux`, `fwdbmux` | Forwarding muxes (RF / ResultW / ALUResultM) |
| `mux3`    | `rtl/core/ieu/ieu.sv`   | `srcamux`     | ALU operand A (rs1 / PC / zero)  |
| `mux2`    | `rtl/core/ieu/ieu.sv`   | `srcbmux`     | ALU operand B (rs2 / immediate)  |
| `mux2`    | `rtl/core/ieu/ieu.sv`   | `rd1mux`, `rd2mux` | D/E operand load vs. refresh with forwarded value while E stalls |
| `mux2`    | `rtl/core/ieu/ieu.sv`   | `targetmux`   | Target select (PC+imm / jalr)    |
| `adder`   | `rtl/core/ieu/ieu.sv`   | `targetadd`   | Branch/jal target `PCE + ImmExtE` |
| `flopenr` | `rtl/core/lsu/lsu.sv`   | `alureg`, `wdreg`, `pcplus4reg`, `rdreg`, `funct3reg`, `ctrlreg` | E/M pipeline registers |
| `flopenr` | `rtl/core/lsu/lsu.sv`   | `rawreg`      | Raw OBI read data register       |
| `flopenr` | `rtl/core/wbu/wbu.sv`   | `alureg`, `rdatareg`, `pcplus4reg`, `ctrlreg` | M/W pipeline registers |
| `mux3`    | `rtl/core/wbu/wbu.sv`   | `resultmux`   | Writeback select (ALU / MEM / PC+4) |
| `flopenr` | `rtl/periph/gpio.sv`    | `validreg`, `wereg`, `addrreg`, `gporeg`, `gpireg` | OBI response state, GPO and GPI registers |
| `flopenr` | `rtl/periph/timer.sv`   | `validreg`, `wereg`, `addrreg`, `confreg`, `cmploreg`, `cmphireg` | OBI response state, CONF and compare registers |
| `flopenr` | `rtl/periph/uart.sv`    | `validreg`, `wereg`, `addrreg`, `confreg`, `speedreg`, `txstartreg` | OBI response state, CONF and SPEED registers, delayed `tx_start` |
| `flopenr` | `rtl/periph/uart_system.sv` | `one_word_buffer` | TX/RX one-word buffer in `interface_circuit` |
| `counter` | `rtl/periph/timer.sv`   | `cnt`         | 64-bit timer counter |
| `adder`   | `rtl/generic/counter.sv` | `incr`       | Counter increment |
| `flopenr` | `rtl/generic/counter.sv` | `cntreg`     | Counter register |

### Conventions for adding a module

- One module per file, file name equals module name.
- Behavioral style, parameterized width, synchronous reset where applicable.
- Add the module to the inventory and port reference tables above.
- Add every new instantiation to the "Used by" table.
- Add the file to `VERILOG_SOURCES` of any testbench whose DUT uses it.
