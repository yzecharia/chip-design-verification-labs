# Lab 8 – FIFO with flow control back pressure

A 256 × 256 RGB image stored in three Block RAM ROMs inside the FPGA is sent to the PC over UART, one pixel per
16-byte message. The ROM gives a word every clock and the UART takes about 16,000 clocks per pixel, so an 8-deep FIFO
sits between them, and every stage stops on a flag of the stage after it. The PC stops the board with CTS, and the
board stops the PC with RTS.

* **UART** (1 Mbps, 8N1, RTS/CTS), four messages:
  * write: `{W<A2,A1,A0>,V<0,DH1,DH0>,V<0,DL1,DL0>}`, 16 bytes with a 24-bit address and 32-bit data in binary
  * read request: `{R<A2,A1,A0>}`, 6 bytes
  * read reply from the board: the write format with `R` in place of `W`
  * pixel from the board: `{R<R2,R1,R0>,C<C2,C1,C0>,P<R,G,B>}`, row, column and the three colour bytes
* **Register files**: `A2` selects one of two, and `A1,A0` are the offset inside it.

  | `A2` | Register file | Registers (offset) |
  |---|---|---|
  | `0x00` | `img_rgf` | `img_status` (0x0000, R): `ready`, width, height; `img_tx_monitor` (0x0004): `busy`, `error` and `complete` (read-to-clear), `col_cnt`, `row_cnt`; `img_ctrl` (0x0008, WO): `start`; `img_err` (0x000C): `addr_err` |
  | `0x01` | `fifo_rgf` | `fifo_flags` (0x0000, R): `empty`, `full`, `almost_empty`, `almost_full`; `fifo_levels` (0x0004, RW): `af_thresh` = 5, `ae_level` = 2; `fifo_err` (0x000C): `internal_err`, `addr_err` |

  An access to an offset with no register changes nothing, returns 0 and sets `addr_err` of that register file. The
  full map with fields, types and reset values is in [`lab8_rgf.xlsx`](lab8_rgf.xlsx), one sheet per register file.
* **Flow**: the PC writes `start`, the board sends 65,536 pixel messages, and at the end `complete` = 1 and
  `row_cnt` = 256. `rts` is 1 for the whole transfer, so the link is half duplex.

The design has six testbenches, is lint-clean, synthesized, placed, routed and tested on the board.

![chip_top architecture](docs/chip_top.png)

## Architecture

Everything runs on one 100 MHz clock. There are two paths:

* command: `rx_phy → rx_mac → parser → sequencer → img_rgf / fifo_rgf`
* image: `rgb_rom → pixel_buffer → fifo → msg_control (in sequencer) → tx_mac → tx_phy`

`parser` gives one `msg` with a type, an address and data. `sequencer` decodes it into an access on `rgf_bus_if`:
`wen` or `ren`, `addr`, `wdata` and a `cs` per register file. On a read it samples `rdata` and sends it back as a
read reply.

For the image, `sequencer` holds the ROM address counter, `buffer_control` that pushes a batch of four pixels (one
32-bit ROM word per colour), the pop condition and `msg_control`, which builds the pixel message.

* `pop` = `busy & !busy_tx & !empty & !error`
* `seq_start` = `pop | (rd_reply & !busy)`
* `rts` = `busy | rd_reply`
* `cnt_pulse` = `busy & msg_done & !rd_reply`, counts a pixel in `img_rgf`

All the source files are in [`lab_8.srcs/sources_1/new/`](lab_8.srcs/sources_1/new/).

| Module | Function | Flip-flops (RTL) |
|---|---|---|
| `chip_top` | instantiates everything; 2-FF synchronizer for `cpu_reset` | 2 |
| `lab8_pkg`, `img_rgf_pkg`, `fifo_rgf_pkg` | baud rate, FIFO depth and width, ROM size, the message structs, the FSM enums, and per register file its addresses and register structs | – |
| `uart_top` | the five UART modules and a 2-FF synchronizer for `cts` with reset value 1, so the TX waits after reset | 2 |
| `rx_phy` | 3 flip-flops on `rx`, a counter of the clocks inside a bit, start bit checked at 3 points, `done` only if the stop bit is 1 | 25 |
| `rx_mac` | message FSM: checks the structure byte by byte and shifts each byte into a 128-bit register | 135 |
| `parser` | checks the letters of each message type, gives `msg` with the type, the 24-bit address and the data | 75 |
| `tx_mac` | FSM `IDLE` / `TRANSMIT` / `WAIT` that sends 16 bytes; when `cts` rises the current byte ends and it waits in `WAIT` with `busy_tx` = 1 | 135 |
| `tx_phy` (+ `baud_gen`) | bit-level 8N1 transmitter | 22 |
| `sequencer` (+ `buffer_control`, `msg_control`) | register decode, read register, ROM address counter `rom_addr[14:0]` with `rom_rdy`, batch FSM `IDLE` / `PUSH`, `pop`, `rts` | 76 |
| `img_rgf` | the image registers, the `busy` FSM, `col_cnt` and `row_cnt` | 25 |
| `fifo_rgf` | flags, thresholds with a validity check, `fifo_err` | 10 |
| `fifo` | depth 8, width 24, memory with asynchronous read, `wr_ptr`, `rd_ptr`, `mem_cnt`, flags from the two thresholds | 10 |
| `pixel_buffer` | samples the three ROM words at `load`, column mux by `col_sel` | 96 |
| `rgb_rom`, `ROM` ×3 | 16,384 × 32 synchronous-read ROM per colour, loaded from the given `.mem` files | 0 |

The flip-flop column is what I counted in the RTL before synthesis. The rows add up to 613.

State diagrams of the six state machines:
[`fsm_tx_mac`](docs/fsm_tx_mac.png), [`fsm_buffer_control`](docs/fsm_buffer_control.png),
[`fsm_img_busy`](docs/fsm_img_busy.png), [`fsm_rx_phy`](docs/fsm_rx_phy.png), [`fsm_rx_mac`](docs/fsm_rx_mac.png),
[`fsm_tx_phy`](docs/fsm_tx_phy.png). The last three did not change from Lab 7.

![tx_mac state diagram](docs/fsm_tx_mac.png)

The simulation defines `SIM`, which gives short values:

| Value | Hardware | `SIM` |
|---|---|---|
| `BAUD_RATE` | 1,000,000 (100 clocks per bit) | 10,000,000 (10 clocks per bit) |
| Image | 256 × 256, `*_hex.mem` | 4 × 4, `*_hex_sim.mem` |

Design notes that came up while doing it:

* Bit time: 100,000,000 / 1,000,000 = 100 clocks, a whole number, so the FPGA side has no rate error.
* Message time: 16 bytes · 10 bits · 100 clocks = 16,000 clocks = 160 μs. A whole image is
  65,536 · 16 · 10 / 1,000,000 = 10.49 s.
* ROM size: 256 · 256 / 4 = 16,384 words per colour. The address counter has 15 bits, one more than the address, so
  it can reach 16,384 and raise `rom_cnt_max`.
* FIFO depth: depth ≥ B · (1 − f_rd / f_wr). A batch is B = 4 words, one word is written per clock and one word is
  read per 16,000 clocks, so 4 · (1 − 1 / 16,000) = 3.99975 → 4. Almost nothing is read during a batch, and the four
  words come on top of the words that are already in the FIFO. The depth is 8, the smallest power of two above the
  highest fill of 6, which also leaves a safety margin of two words below `full`.
* FIFO thresholds: a batch is four pushes and starts only when `almost_empty` is on, so the highest fill is
  `ae_level` + 4 = 6 ≤ 8. A batch can start at any fill below `af_thresh`, so `af_thresh` − 1 + 4 ≤ 8, which gives
  `af_thresh` ≤ 5. `fifo_rgf` drops a write that breaks these limits. `full` is never reached and stays as a guard.
* Synchronous ROM read: the word comes out one clock after the address, so `rom_rdy` goes low for one clock after
  every address change and there is no `load` in that clock.
* Back pressure chain: the PC raises `cts` → `tx_mac` ends the byte and goes to `WAIT` → `busy_tx` stays 1 → no
  `pop` → the FIFO does not empty → `almost_empty` stays off → `buffer_control` does not push → the ROM counter
  stops. No pixel is lost.
* Baud rates that do not divide 100 MHz: at 8 Mbps the board gets 12 clocks per bit, 8.33 Mbps, an error of 4.17 %.
  The receiver resynchronizes only on the start bit, so the limit is 0.5 / 9.5 = 5.26 %. The margin at the stop bit
  is 10 · 120 − 9.5 · 125 = 12.5 ns.
* `seq_start` is combinational. Registering it needs 128 more flip-flops for the message, 13.5 % of the design, and
  the path is not the critical one.
* `cpu_reset` has a synchronizer and no debounce: a bounce only repeats the reset.
* Bugs:
  1. Asynchronous reset next to Block RAM. The first build had DRC `REQP-1839` (a BRAM address register with an
     asynchronous reset), `RBOR-1` and `SYNTH-6` (the output register was not packed into the BRAM). I made the
     reset of `rom_addr`, `rom_rdy` and `data_reg` synchronous. The DRC and methodology reports are now clean, and
     the 96 flip-flops of `data_reg` moved into the BRAM output register.
  2. Found on the board: at 5 and 8 Mbps the image on the PC broke after a few rows while the FPGA reported
     `complete`. `rtscts` was off in the script, so `cts` never rose. The script cuts the stream every 16 bytes,
     and after the first lost byte every cut is shifted.
  3. The first try at 12 Mbps returned 0 bytes: the script was still set to 8,000,000. The baud rate is set in two
     places, the package and the script.
  4. `sequencer_TB` stopped on a timeout: `send_cmd` drove `parsed_msg` through the clocking block and set it back
     to 0 in the same time step, so the `msg_valid` pulse had zero width. One wait for the clocking block event at
     the start of the task fixed it.
* Known limits: `tb_chip_top` does not check `complete` or the error cases, and a wrong byte inside a value of a
  command is not detected by the receiver.

## Verification

The testbenches have the same structure: a driver that drives the DUT through the clocking block of an interface, a
monitor that samples the same interface and sends a transaction through a mailbox, and a scoreboard that predicts
the expected result and compares. The small testbenches have only part of it.

![testbench structure](docs/tb_uml.png)

All six ran on SPV TraceSim with `SIM` defined and ended with no error. For every testbench the report also has one
deliberate break of the DUT that shows the checks fail when the code is wrong.
Results summary: [`results/1_simulation/simulation_summary.txt`](results/1_simulation/simulation_summary.txt),
TraceSim logs in `results/1_simulation/simulation_logs/`, the annotated TraceWave waveforms and their session files
next to them. The testbenches are in [`lab_8.srcs/sim_1/new/`](lab_8.srcs/sim_1/new/).

| Testbench | DUT | Environment | Sim time | What the waveforms show |
|---|---|---|---|---|
| `tb_fifo` | `fifo` | driver, monitor, mailbox, scoreboard with a queue model | 975 ns | filling to full and a push into a full FIFO; new thresholds, `clear` and a pop from an empty FIFO |
| `fifo_rgf_TB` | `fifo_rgf` | bus driver and monitor, directed checks, 1 SVA | 365 ns | a legal write and two rejected ones; the read-to-clear fields of `fifo_err` |
| `tb_img_rgf` | `img_rgf` | bus driver and monitor, side driver and monitor | 765 ns | `start` and the first counts; `complete` at the last pixel; a FIFO error in the middle of a transfer |
| `tx_mac_TB` | `tx_mac` | `tx_phy` model, queue of sent bytes, 1 SVA | 4,785 ns | a second `seq_start` while busy; `cts` in the middle of a message; a start while `cts` = 1; the last byte |
| `sequencer_TB` | `sequencer` | parser driver, TX responder, FIFO model, 3 SVA | 2,295 ns | two writes, a read and its reply; the first batch and the first pixel |
| `tb_chip_top` | full system (`SIM` values) | UART driver, monitor, 2 mailboxes, scoreboard built from the `.mem` files | 811,485 ns | `start` to the first pixel; a pop and a new batch; the last ROM word; `cts` rising in the middle of a byte and the whole stall; a read command and `rts` along the reply |

TraceSim does not support the SVA `|=>` operator, so the property `NO_START_ON_CTS` in `tx_mac_TB` and the
properties in `tb_img_rgf` are commented out. With its property `tx_mac_TB` passes in Vivado xsim, and the same
thing is checked in its tests T2 and T3 by the number of bytes that went out.

![tb_chip_top: cts stops the transfer](results/1_simulation/tb_chip_top_5_cts_stall.png)

## Lint, synthesis, implementation

* **Lint**: linter on `chip_top` with all sub-modules – 0 violations.
* **Elaborated design**: DRC clean. The methodology report has two advisories: one `RFFH-1` on `reset_n_reg`, the
  output of the reset synchronizer that reaches every flip-flop with a reset, and six `RMIR-1` on the registers
  that feed the ×10 and ×100 multipliers in `parser`, which are built from LUTs (0 DSP blocks). RTL schematic of
  `chip_top` in `results/2_lint_and_rtl/`.
* **Synthesis**: 0 errors, 0 critical warnings, 104 warnings. 4 `[Synth 8-2898]`: the two clocking blocks in
  `rgf_bus_if.sv`, used only by the testbenches and ignored by synthesis. 100 `[Synth 8-7129]` (the log stops
  listing them after 100): ports with no load, for example `addr[14]` of the three ROMs, which need 14 bits, and the
  `wdata` bits above the fields of the registers. The log maps each ROM as `16384x32 | Block RAM`.
* **Implementation** (`results/4_implementation/`): 0 errors, 0 critical warnings, 0 warnings; all 1458 routable
  nets routed; DRC and methodology clean. Critical path: `rom_addr_reg[1]` → `rom_addr_reg[9]_rep__27` in
  `sequencer`, 8.718 ns, three CARRY4, 81.7 % of it routing, because the copies of the address sit next to the 48
  BRAM blocks.

| Resource | Used | Available |
|---|---|---|
| Slice LUTs | 497 (477 after synthesis), 16 of them distributed RAM (the FIFO memory) | 63 400 |
| Flip-flops | 947 (947 after synthesis, 613 in the RTL) | 126 800 |
| CARRY4 | 35 | |
| Block RAM | 48 RAMB36 (35.56 %) | 135 |
| DSP | 0 | 240 |
| I/O | 6 (4 inputs, 2 outputs) | 210 |
| BUFG | 1 | 32 |
| Worst setup slack @ 100 MHz | 1.072 ns | |
| Worst hold slack | 0.055 ns | |
| Power (estimate) | 0.195 W | |

I counted the flip-flops from the RTL before synthesis (613) and compared them with the out-of-context run of each
module and with the register names in the routed netlist (947). The differences:

1. `sequencer` (+534): synthesis copied `rom_addr`. The netlist has the 15 `rom_addr_reg` flip-flops and 544
   copies named `rom_addr_reg[n]_rep`, because the address feeds 48 RAMB36 blocks. `rdata_in` went from 32 to 22:
   the bits above the fields of the registers always read 0.
2. `pixel_buffer` (−96): in the full design `data_reg` is the output register inside the BRAM (`DOA_REG` = 1 on all
   48 blocks). Alone, with no BRAM before it, the module keeps its 96.
3. `tx_mac` (−67): part of the message bytes are constants (`{`, `R`, the commas, `}`, the zero padding), so 61 of
   the 128 `msg_in` flip-flops are left.
4. `parser` (−40): 8 of the 48 data bits are left. `sequencer` passes on 32 bits and the writable registers use
   the low 8.
5. `rx_mac` (+2) is one-hot, 4 state flip-flops in place of 2. `rx_phy` (+2) keeps its state register twice.
   `tx_phy` (−1): the top bit of `sh_reg` is always 1.

48 RAMB36 = 3 · 16,384 · 32 / 32,768, as expected. The per-module numbers are in
[`results/5_resource_usage/per_module_out_of_context/summary.txt`](results/5_resource_usage/per_module_out_of_context/summary.txt).

## On the board

[`uart_img.py`](uart_img.py) reads `img_tx_monitor`, writes `start`, receives the 65,536 pixel messages, puts each
pixel at the row and column of its message, saves the image and reads `img_tx_monitor` again. It repeats the
transfer five times and prints the byte count and the time of each run. I compared the received image with the
three `.mem` files pixel by pixel: 0 wrong pixels out of 65,536. In every run the FPGA reported `complete` = 1 and
`row_cnt` = 256.

![image received on the PC](board_test/received_image.png)

A full image is 1,048,576 bytes. The higher rates were built by changing `BAUD_RATE` only. `ser.rtscts` in the script
is `False` in the runs with flow control off and `True` in the `rtscts` runs.

| Case | Baud (set / FPGA) | Flow control | Time (calculated / measured) | Result |
|---|---|---|---|---|
| 1 | 1M / 1M | off | 10.49 s / 10.498–10.499 s | 5 of 5 pass, 0 wrong pixels |
| 2 | 1M / 1M | `rtscts` | 10.49 s / 10.498–10.499 s | 5 of 5 pass, 0 wrong pixels |
| 3 | 5M / 5M | off | 2.10 s / 2.109 s | 4 of 5 pass, 442 bytes lost in run 1 |
| 4 | 5M / 5M | `rtscts` | 2.10 s / 2.109–2.171 s | 5 of 5 pass, 0 wrong pixels |
| 5 | 8M / 8.33M | off | 1.26 s / 1.270 s | 2 of 6 pass, 52–3,810 bytes lost |
| 6 | 8M / 8.33M | `rtscts` | 1.26 s / 1.270–1.274 s | 5 of 5 pass, 0 wrong pixels |
| 7 | 12M / 12.5M | `rtscts` | 0.84 s / 0.851–0.871 s | 5 of 5 pass, 0 wrong pixels |

At 1 Mbps, the rate the lab asks for, flow control changes nothing: the PC reads everything in time. At the higher
rates bytes were lost without flow control from 5 Mbps, while the FPGA reported a whole image in every run. With
`rtscts` every run passed up to 12 Mbps, the top rate of the USB chip on the board. So the bytes were lost because
the buffer of the PC filled up, not because of the sampling.

Submitted report (Hebrew, with every waveform, the register tables, the design decisions and the board runs):
[`docs/lab8_report.pdf`](docs/lab8_report.pdf).

## Files

This lab is kept as a Vivado project, like Lab 7.
File > Project > Open → `lab_8.xpr`, part `xc7a100tcsg324-1`.

```
lab_8.xpr                   project file
lab_8.srcs/sources_1/new/   the modules, one per file, the three packages, the two interfaces and the six .mem files
                            (the given image, and a 4 × 4 image for the simulation)
lab_8.srcs/sim_1/new/       six testbenches, one folder each, and general/ with the shared register-bus classes
lab_8.srcs/constrs_1/new/   NexysA7-100T_Master.xdc
docs/                       block diagram, testbench structure, the six FSM diagrams, lab8_report.pdf
results/                    1_simulation  2_lint_and_rtl  3_synthesis  4_implementation  5_resource_usage
                            bitstream_summary.txt
board_test/                 the image received on the PC
lab8_rgf.xlsx               the register map, one sheet per register file
uart_img.py                 the PC side of the board test
```
