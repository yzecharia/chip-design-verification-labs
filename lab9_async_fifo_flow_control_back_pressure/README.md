# Lab 9 – Async FIFO with flow control back pressure

Lab 8 again: a 256 × 256 RGB image in three Block RAM ROMs is sent to the PC over UART, one pixel per 16-byte
message. This time the FIFO between the ROM and the TX is asynchronous, so the write side (`wclk`) and the read side
(`rclk`) can run on two different clocks. Every signal that crosses between them goes through a synchronizer, the
FIFO `clear` goes through a 4-phase handshake, and each domain has its own reset synchronizer. The UART receiver
went back to an older version that splits every bit into 16 slots.

* **UART** (1 Mbps, 8N1, RTS/CTS): the same four messages as Lab 8 – write, read request, read reply and the pixel
  message `{R<R2,R1,R0>,C<C2,C1,C0>,P<R,G,B>}`.
* **Register files**: `A2` selects one of two, `A1,A0` is the offset inside it. Three changes from Lab 8: the FIFO
  error is split into two bits, `parser_err` is new, and `ae_level` resets to 3.

  | `A2` | Register file | Registers (offset) |
  |---|---|---|
  | `0x00` | `img_rgf` | `img_status` (0x0, R): `ready`, width, height; `img_tx_monitor` (0x4): `busy`, `error` and `complete` (read-to-clear), `col_cnt`, `row_cnt`; `img_ctrl` (0x8, WO): `start`; `img_err` (0xC): `parser_err`, `addr_err` |
  | `0x01` | `fifo_rgf` | `fifo_flags` (0x0, R): `empty`, `full`, `almost_empty`, `almost_full`; `fifo_levels` (0x4, RW): `af_thresh` = 5, `ae_level` = 3; `fifo_err` (0xC): `w_internal_err`, `r_internal_err`, `addr_err` |

  The full map with fields, types and reset values is in [`lab9_rgf.xlsx`](lab9_rgf.xlsx).
* **Flow**: the PC writes `start`, the board sends 65,536 pixel messages, and at the end `complete` = 1 and
  `row_cnt` = 256.

The design is lint-clean, synthesized, placed, routed and tested on the board. On the board both clocks come from the
same 100 MHz pin; the FIFO testbench runs them at 10 ns and 40 ns.

![chip_top_2clk block diagram](docs/chip_top.png)

## Architecture

`chip_top` only ties `clk` to the two clock inputs of `chip_top_2clk`, which holds the whole design:

* write domain (`wclk`): `write_path` = `rom_counter → rgb_rom → pixel_buffer`, with `buffer_control` deciding when
  to load a word and push four pixels
* read domain (`rclk`): `uart_top`, `parser_cluster`, `sequencer`, `img_rgf`, `fifo_rgf`
* between them: `async_fifo_top` and two synchronizer clusters, `cdc_w2r_cluster` and `cdc_r2w_cluster`

![data path from the ROM to the TX line](docs/pipe_flow.png)

The async FIFO is 8 words of 24 bits:

1. Each side keeps its pointer twice, in binary and in Gray. The pointer is 4 bits: 3 address bits and one more to
   tell full from empty.
2. The Gray copy is a register loaded from the next binary value, so what enters the synchronizer comes straight
   from a flip-flop. Only the Gray copy crosses.
3. On the other side it goes through 2 flip-flops with `ASYNC_REG`, back to binary, and every flag is computed in
   binary: `full` and `empty` by comparing, the thresholds by subtracting the two pointers at full width.
4. The memory is LUT RAM with a write on `wclk` and a combinational read (4 `RAM32M`, 16 LUTs).
5. A push into a full FIFO sets `w_internal_err`, a pop from an empty FIFO sets `r_internal_err`. They are born in
   different domains, so they stay two bits.

The signals that cross:

| Signal | From → to | Block | FF |
|---|---|---|---|
| `w_ptr_grey[3:0]` | write → read | `synchronizer` (2 FF per bit) | 8 |
| `r_ptr_grey[3:0]` | read → write | `synchronizer` (2 FF per bit) | 8 |
| `clear` (start of an image) | read → write | `handshake`, 4 phases | 8 |
| `almost_empty` | read → write | `comb_synchronizer`: source FF + 2 FF | 3 |
| `full`, `almost_full`, `rom_cnt_max` | write → read | `comb_synchronizer` ×3 | 9 |
| `w_internal_err` | write → read | source FF + synchronizer | 3 |
| `cpu_reset` | pin → each domain | `reset_sync` ×2 | 4 |

All the source files are in [`lab_9_async_fifo.srcs/sources_1/new/`](lab_9_async_fifo.srcs/sources_1/new/), the FIFO
in `async_fifo/` and the crossing blocks in `CDC/`.

| Module | Function | Flip-flops (RTL) |
|---|---|---|
| `chip_top`, `chip_top_2clk` | `clk` to both domains; two `reset_sync`, one per domain | 4 |
| `lab9_pkg`, `img_rgf_pkg`, `fifo_rgf_pkg` | baud rate, image and ROM size, FIFO width, message structs, FSM enums, register addresses and structs | – |
| `uart_top` | the UART modules and a 2-FF synchronizer for `cts` with reset value 1 | 2 |
| `rx_phy` (+ `baud_gen`) | 16 slots per bit, start bit checked in slots 6, 7 and 8, data sampled in slot 7, `done` in the middle of the stop bit | 23 |
| `rx_mac` | message FSM, shifts each byte into a 128-bit register | 135 |
| `parser_cluster` (`parser` + `classifier`) | checks the letters, gives `msg` with the type, the 24-bit address and the data | 75 |
| `tx_mac` | `IDLE` / `TRANSMIT` / `WAIT`, sends 16 bytes, stops between bytes when `cts` rises | 135 |
| `tx_phy` (+ `baud_gen`) | bit-level 8N1 transmitter | 22 |
| `sequencer` (+ `msg_control`) | register decode, read reply, `pop`, `rts`, the pixel message | 57 |
| `img_rgf` | image registers, the `busy` FSM, `col_cnt` and `row_cnt` | 26 |
| `fifo_rgf` | flags, thresholds with a validity check, `fifo_err` | 11 |
| `write_path` | `rom_counter`, `buffer_control` (load FSM and push FSM), `rgb_rom`, `pixel_buffer` | 118 |
| `async_fifo_top` | `wclk_block`, `rclk_block`, `mem_1r1w`, `bin2grey` / `grey2bin`, the pointer synchronizers and the `clear` handshake | 42 |
| `cdc_w2r_cluster`, `cdc_r2w_cluster` | `comb_synchronizer` for the four write → read flags and for `almost_empty` | 15 |

The flip-flop column is what I counted in the RTL before synthesis. The rows add up to 665.

State diagrams of the state machines that are new or changed:
[`fsm_hs_src`](docs/fsm_hs_src.png), [`fsm_hs_dst`](docs/fsm_hs_dst.png), [`fsm_buf_load`](docs/fsm_buf_load.png),
[`fsm_buf_push`](docs/fsm_buf_push.png), and [`fsm_rx_phy`](docs/fsm_rx_phy.png) with the 16 slots. The other four
did not change from Lab 8: [`fsm_tx_mac`](docs/fsm_tx_mac.png), [`fsm_rx_mac`](docs/fsm_rx_mac.png),
[`fsm_tx_phy`](docs/fsm_tx_phy.png), [`fsm_img_busy`](docs/fsm_img_busy.png).

![handshake, source side](docs/fsm_hs_src.png)

The simulation defines `SIM`, which gives short values:

| Value | Hardware | `SIM` |
|---|---|---|
| `BAUD_RATE` | 1,000,000 (100 clocks per bit) | 3,125,000 (32 clocks per bit) |
| Image | 256 × 256, `*_hex.mem` | 4 × 4, `*_hex_sim.mem` |

Design notes that came up while doing it:

* The synchronized pointer is 2 to 3 clocks late. I don't compensate for it: it only makes the flags pessimistic.
  The write side sees less free space than there is, the read side sees fewer words.
* `ae_level` counts time, not words. It has to cover the reads during the round trip from `almost_empty` rising
  to a new word reaching the read side:
  `L_rd` = 1 + 2 + 1 + 1 + 1 + 2 = 8 clocks (flag FF, sync, load, push, Gray register, sync), and
  `L_max` = 8 + 2 = 10 because each of the two synchronizers can take a third clock.
  At one read per 4 clocks, `ae_level` ≥ ⌈10 / 4⌉ = 3.
  ![almost_empty round trip](docs/lrd_path.png)
* `af_thresh` counts words. A batch of 4 that starts one word below the threshold has to fit:
  `af_thresh` ≤ 8 − 4 + 1 = 5.
* Depth: words gathered in one batch 4 · (1 − 1/4) = 3, plus `ae_level` = 3 already inside, plus 2 for the pointer
  synchronizer → 8, which is also a power of two. Gray changes one bit at the wrap only for a power of two, and an
  `initial` block stops elaboration with `$fatal` for any other depth.
* Highest fill: `af_thresh` − 1 + 4 = 8 at the start of an image, when two batches come one after the other. In the
  steady state a batch starts at 3 and the fill goes up to 7. `full` is not reached in either.
* `fifo_rgf` drops a threshold write that breaks these limits. The legal pairs are (`ae_level`, `af_thresh`) =
  (3, 4), (3, 5) and (4, 5).
* `clear` comes out of the `sequencer` as a one-clock pulse at the start of every image. A single pulse can be lost
  on a slower clock, so it goes through the handshake. While it runs `clear_busy` = 1 and nothing is popped. The read
  side clears at once, the write side on `clear_pulse`. Bound on `clear_busy`, in source clocks:
  `N_busy` ≤ 6 + ⌈6 · T_dst / T_src⌉.
* `rx_phy` slot length: 100,000,000 / 16,000,000 = 6.25 → 6 clocks, so the receiver bit is 96 clocks and not 100,
  4 % fast. Sample point of bit k: 96k + 48. Stop bit (k = 9): 912, inside 900–1000. A slow sender is still sampled
  correctly up to 912 / 9 = 101.3 clocks per bit (1.3 %), a fast one down to 912 / 10 = 91.2 (8.8 %).
* `SIM` rate 3,125,000: `baud_gen` needs a divider of at least 2. At 10,000,000 the slot divider
  100,000,000 / (16 · 10,000,000) is 0, at 3,125,000 it is 2, and every division is whole (32 clocks per bit).
* Clocks from `start` to the first `pop`: 3 + 2 + 1 + 3 + 4 = 13 (handshake, ROM read, load, push, `empty` falls,
  `clear_busy` falls). One pixel is 16 · (10 · 100 + 1) + 1 = 16,017 clocks, so a whole image is
  13 + 65,536 · 16,017 − 1 = 1,049,690,124 clocks = 10.497 s. In simulation the same formula gave 77,067 clocks to the
  end of message 15, and I measured exactly 77,067.
* Sustained rate: 100,000,000 / 16,017 = 6243 pixels/s. The write side can push 4 pixels every 6 clocks, about
  10,700 times faster, so the UART sets the rate. The FIFO does not raise it, it decouples the two sides.
* The three asynchronous inputs (`rx`, `cts`, `cpu_reset`) and the two outputs are `set_false_path` in the XDC.
* The synchronizers keep an asynchronous reset, like every other flip-flop of the domain. The DRC warnings that come
  from it are explained under Implementation.
* Bugs:
  1. `L_rd` on paper was 7, the waveform showed 8. The missing clock was the Gray pointer register, loaded one clock
     after the push. `ae_level` went from 2 to 3.
  2. `REQP-1839`: the routed DRC had 20 warnings on the BRAM address pins. A synchronous reset on `rom_addr` was not
     enough, because synthesis absorbs `rom_addr` into the BRAM address register and the warning moves to the logic
     that feeds it. I fixed three sources (the destination state of the handshake and `col_sel` got a synchronous
     reset, and the reset of the address counter is sampled in a local flip-flop with no reset). `dont_touch` only
     moved the warning to another BRAM pin. The fourth source stays, see Implementation.
  3. `done` in `rx_phy` became combinational and now comes one clock earlier. `tb_rx_phy` failed four checks that
     sampled it one clock late; I shortened the wait from 3 clocks to 2.
  4. `tb_chip_top` waited a fixed 10 clocks for `rts` to fall. At 32 clocks per bit that is too short, because the
     monitor finishes in the middle of the stop bit. The wait is now one bit time, and the timeout is longer.
* Known limits: `tb_chip_top` runs with one clock and does not check `complete` or the error cases. An illegal
  threshold write is dropped with no error flag. A `src_send` that comes while `src_busy` = 1 is dropped silently.

## Verification

The large testbenches use a driver on the clocking block of an interface, a monitor that sends transactions
through a mailbox, and a scoreboard with a model. `tb_async_fifo` has an interface, driver and monitor per domain
(a clocking block has one clock) and one scoreboard that takes both mailboxes. The small blocks have one module
with tasks and SVA.

![testbench structure](docs/tb_uml.png)

All of them ran on SPV TraceSim with `SIM` defined and ended with no error. For each new testbench the report also
has one deliberate break of the DUT that the checks catch.
Results summary: [`results/1_simulation/simulation_summary.txt`](results/1_simulation/simulation_summary.txt),
TraceSim logs in `results/1_simulation/simulation_logs/`, the annotated TraceWave waveforms and their session files
next to them. The testbenches are in [`lab_9_async_fifo.srcs/sim_1/new/`](lab_9_async_fifo.srcs/sim_1/new/).

| Testbench | DUT | Environment | Sim time | What the waveforms show |
|---|---|---|---|---|
| `tb_async_fifo` | `async_fifo_top` | 2 interfaces, 2 drivers, 2 monitors, scoreboard with a queue, 2 covergroups, 2 bound SVA modules | 14,580 ns | fill to full; the thresholds; overflow and `clear`; underflow |
| `tb_handshake` | `handshake` | tasks, counters, 2 SVA, 4 clock ratios | 34,684 ns | equal clocks; slow destination; fast destination; a send while busy |
| `tb_reset_sync` | `reset_sync` | directed checks, 1 SVA | 65 ns | assert at once, release after 2 edges |
| `synchronizer_TB` | `synchronizer`, `comb_synchronizer` | directed latency checks, 1 SVA | 485 ns | latency; a glitch filtered by the source FF |
| `pulse_sync_TB` | `pulse_sync` | pulse counters, 2 SVA | 1,212 ns | pulses from fast to slow |
| `tb_bin2grey`, `tb_grey2bin` | converters | all 32 codes against a reference function | 325 / 315 ns | every code |
| `write_path_TB` | `write_path` | FIFO level model, expected pixels from the `.mem` files, 3 SVA | 3,005 ns | a load and four pushes up to `almost_full`; no pops, the level stays at 8 |
| `tb_rx_phy` | `rx_phy` | frame tasks, 2 SVA | 19,970 ns | start bit; stop bit and `done`; bad stop bit; a glitch on `rx` |
| `tb_chip_top` | full system (`SIM` values) | UART driver, monitor, 2 mailboxes, scoreboard built from the `.mem` files | 2,491,095 ns | `start` to the first pixel; the `almost_empty` round trip; the last ROM word; `cts` rising and the stall; a read and `rts` |

The other eight (`tb_baud_gen`, `tb_rx_mac`, `tb_tx_phy`, `tb_parser`, `tx_mac_TB`, `sequencer_TB`, `fifo_rgf_TB`,
`tb_fifo`) came from Lab 8 with small interface changes and ran again on this code with no error.

`tb_async_fifo` coverage, printed with `get_coverage()` because TraceSim writes no coverage file: write domain
100 %, read domain 80 %. The one bin not hit is `cp_pop_busy`, a pop while `clear_busy` = 1.

TraceSim limits I worked around: `$countones` inside a property is not supported, so the two "one Gray bit per step"
assertions are commented out (their covers stay); `timescale` has to be in every file or in none, so it is in none,
which goes against the lab sheet; a `ref` argument tied to a DUT output does not compile, so `synchronizer_TB`
copies the outputs to local signals.

![tb_chip_top: the almost_empty round trip](results/1_simulation/tb_chip_top_2_lrd.png)

## Lint, synthesis, implementation

* **Lint**: linter on `chip_top` with all sub-modules – 0 violations.
* **Elaborated design**: DRC clean. The methodology report has two advisories: one `RFFH-1` on `sync_reg` of the read
  domain reset synchronizer, which reaches every flip-flop of that domain, and six `RMIR-1` on the registers that feed
  the ×10 and ×100 multipliers in `parser`, built from LUTs (0 DSP blocks). RTL schematics of `chip_top` and
  `chip_top_2clk` in `results/2_lint_and_rtl/`.
* **Synthesis**: 0 errors, 0 critical warnings, 104 warnings. 4 `[Synth 8-2898]`: the clocking blocks in
  `rgf_bus_if.sv`, used only by the testbenches. 100 `[Synth 8-7129]` (the log stops at 100): ports with no load,
  such as `addr[14]` of the ROMs and the `wdata` bits above the register fields. `rx_mac` is encoded one-hot, the ROMs
  are 16,384 × 32 Block RAM and the FIFO memory is `RAM32M`. WNS 1.590 ns after synthesis.
* **Implementation** (`results/4_implementation/`): 0 errors, 0 critical warnings, 0 warnings; all 1146 routable
  nets routed; methodology clean. Critical path: `pkt_data_reg` in `rx_mac` → the enable of the message register in
  `classifier`, through the ASCII-to-number conversion of `parser`: 8.547 ns, 10 logic levels (5 CARRY4), 58 %
  routing.
* **DRC `REQP-1839`**: 20 warnings, + one `CHECK-3` that says the list stops at 20. 18 point at `sync_reg` of the
  handshake synchronizer (`dst_req`, which makes `clear_pulse`), and 2 at a BRAM enable net that implementation
  adds to save power. The warning is about an asynchronous reset during a BRAM access corrupting the contents or the
  read value. Here the BRAM is a ROM, so nothing can be corrupted, and a wrong word read at reset is thrown away: the
  same reset clears the FIFO, `pixel_buffer` and `busy`, and a new image starts only after a new `start`, which resets
  the address. So I kept them.

| Resource | Used | Available |
|---|---|---|
| Slice LUTs | 535 (543 after synthesis), 16 of them distributed RAM (the FIFO memory) | 63 400 |
| Flip-flops | 545 (545 after synthesis, 665 in the RTL) | 126 800 |
| CARRY4 | 39 | |
| Block RAM | 48 RAMB36 (35.56 %) | 135 |
| DSP | 0 | 240 |
| I/O | 6 (4 inputs, 2 outputs) | 210 |
| BUFG | 1 | 32 |
| Worst setup slack @ 100 MHz | 1.022 ns | |
| Worst hold slack | 0.035 ns | |
| Power (estimate) | 0.121 W (0.021 W dynamic, 0.016 W of it in the BRAMs) | |

I counted the flip-flops from the RTL before synthesis (665) and compared them with the out-of-context run of each
module and with the register names in the routed netlist (545). The differences:

1. `tx_mac` (−67): the constant bytes of the pixel message (`{`, the letters, the commas, `}`, the zero padding)
   are removed, 61 of the 128 `msg_in` flip-flops are left.
2. `parser_cluster` (−40): 8 of the 48 data bits are left. The writable registers use the low 8.
3. `sequencer` (−10): `rdata_in` went from 32 to 22, the bits above the register fields always read 0.
4. `async_fifo_top` (−3): the top bit of each Gray pointer equals the top bit of the binary pointer and was merged
   with it, and `src_req` of the handshake equals the `SRC_REQ` state bit.
5. `rx_mac` (+2) is one-hot, 4 state flip-flops in place of 2. `tx_phy` (−1): the top bit of `sh_reg` is always 1.
   `fifo_rgf` (−1): `r_internal_err` is gone, because the `sequencer` pops only when `empty` is low.
6. `write_path` (0): the 15 `rom_addr` flip-flops stay, and the copies of the address sit inside the 48 BRAM address
   registers.

All the crossing logic together, with the handshake and the reset synchronizers, is 43 flip-flops, about 8 % of the
design. Lab 8 had 947 flip-flops because synthesis copied `rom_addr` 544 times; here the address is copied inside the
BRAM, and the design is 402 flip-flops smaller.
48 RAMB36 = 3 · 16,384 · 32 / 32,768, as expected. The per-module numbers are in
[`results/5_resource_usage/per_module_out_of_context/summary.txt`](results/5_resource_usage/per_module_out_of_context/summary.txt).
Bitstream: 0 errors, 0 critical warnings, 0 warnings
([`results/bitstream_summary.txt`](results/bitstream_summary.txt)).

## On the board

[`uart_img.py`](uart_img.py) reads `img_tx_monitor`, writes `start`, receives the 65,536 pixel messages, puts each
pixel at the row and column of its message and saves the image. I compared the received image with the three
`.mem` files pixel by pixel: 0 wrong pixels out of 65,536 (196,608 colour values).

![image received on the PC](board_test/received_image.png)

| Item | Calculated | Measured |
|---|---|---|
| Bytes received | 65,536 · 16 = 1,048,576 | 1,048,576 |
| Transfer time | 10.497 s | 10.5 s |
| Wrong pixels | 0 | 0 of 65,536 |

The receiver with the 96-clock bit read every write and read command of the script, as the margin above predicts.
`rtscts` was off in the script: at 1 Mbps the PC reads every byte in time, as in Lab 8. The stop on `cts` was checked
in simulation only, and the board ran with one clock for both domains.

Submitted report (Hebrew, with every waveform, the register tables, the depth and threshold calculation, the CDC
analysis and the design decisions): [`docs/lab9_report.pdf`](docs/lab9_report.pdf).

## Files

This lab is kept as a Vivado project, like Labs 7 and 8.
File > Project > Open → `lab_9_async_fifo.xpr`, part `xc7a100tcsg324-1`.

```
lab_9_async_fifo.xpr                   project file
lab_9_async_fifo.srcs/sources_1/new/   the modules, async_fifo/ and CDC/, the three packages, the two interfaces
                                       and the six .mem files (the given image, and a 4 × 4 image for the simulation)
lab_9_async_fifo.srcs/sim_1/new/       the testbenches, one folder each for the class-based ones
lab_9_async_fifo.srcs/constrs_1/new/   NexysA7-100T_Master.xdc
docs/                                  block diagram, data path, almost_empty round trip, testbench structure,
                                       the nine FSM diagrams, lab9_report.pdf
results/                               1_simulation  2_lint_and_rtl  3_synthesis  4_implementation  5_resource_usage
                                       bitstream_summary.txt
board_test/                            the image received on the PC
lab9_rgf.xlsx                          the register map, one sheet per register file
uart_img.py                            the PC side of the board test
```
