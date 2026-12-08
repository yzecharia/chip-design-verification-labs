# Chip Design and Verification – course labs

Lab work from the **Google & Reichman Tech School Chip Design & Verification program** (Verilog + Verification track).
Every lab goes through the full FPGA flow: RTL in Verilog (SystemVerilog from Lab 5), testbenches, lint, synthesis,
place-and-route, bitstream, and a test on a real **Digilent Nexys A7-100T** (Artix-7 `xc7a100tcsg324-1`).

| Lab | Design | What it covers | Verification | On the board |
|---|---|---|---|---|
| [Lab 1 – UART stub](lab1_uart_stub/) | `chip_top` with `uart_rx` / `uart_tx` stubs | Top-down architecture: block diagram, I/O tables, module stubs, hierarchical integration, lint | lint only (stubs) | – |
| [Lab 2 – 8-bit adder](lab2_adder_8bit/) | Behavioral vs. flat structural ripple-carry adder | Two coding styles for the same function, shared testbench, schematic comparison, resource usage | `$monitor` testbench, both adders side by side | switches → LEDs ✔ |
| [Lab 3 – 7-segment controller](lab3_seven_segment/) | 16-bit value latched by a 1 s button press, shown in decimal or hex on the 8-digit display | Clock dividing, button synchronizing and hold detection, serial double-dabble binary→BCD, display multiplexing | 7 testbenches, one per module; every case checked in the annotated waveforms (34 cases) | ✔ (photos) |
| [Lab 4 – TX UART controller](lab4_tx_uart_controller/) | A switch-selected byte sent to the PC as an N×N square over UART (57600 bps, 8N1), configuration and row count on the display | Debounce and 1 s hold, byte-level FSM with an inter-byte WAIT state and registered outputs, bit-level UART PHY with a start/done handshake, state diagrams and transition tables for the three FSMs | 9 testbenches, one per module; every case checked in the annotated waveforms (59 cases) | ✔ (photos + terminal log) |
| [Lab 5 – UART TRX controller](lab5_trx_controller/) | Lab 4's transmitter plus a UART receiver: a 16-byte `{R<ddd>,C<ddd>,V<ddd>}` message from the PC is parsed and its row, column and value shown on the display; `SW[15]` selects TX or RX | Rewrite in SystemVerilog (package, one defines file for the simulation and synthesis values), RX PHY with 16× oversampling and a 3-sample start-bit check, message FSM and parser, flip-flops counted from the RTL and compared with synthesis | 15 testbenches, one per module; 63 immediate assertions + 15 SVA properties, 0 errors; the three without assertions checked in the annotated waveforms | ✔ (photos; TX cases and terminal log from Lab 4) |
| [Lab 6 – PWM controller for an RGB LED](lab6_pwm_rgb_led_controller/) | An sRGB pixel from the PC (`{Rddd,Gddd,Bddd}` over UART) or edited with the buttons lights `LED16` or `LED17` through gamma correction, CIE scaling and three 1024-slot PWM channels; the board sends the PWM values back to the PC | Gamma table mapped to Block RAM, Rec.601 CIE weights normalised to red as shifts and adds, the PWM size as a `chip_top` parameter (512 to 8192 slots), sequential binary→BCD for the 19-byte reply, flip-flops counted from the RTL and compared with synthesis | 17 testbenches, one per module; 91 immediate assertions + 10 SVA properties, 0 errors; `tb_seven_segment` checked in the annotated waveforms | ✔ (photos with the terminal lines) |
| [Lab 7 – Control register files and a DDS for PWM](lab7_register_files_dds_pwm/) | Lab 6's LED controller controlled from the PC through four register files (`led_rgf`, `pwm_rgf`, `cnt_rgf`, `sys_rgf`): `{W…}` writes a register and `{R…}` reads it back over UART, and a DDS runs breath and rainbow patterns on `LED16` and `LED17` | Register files with a 24-bit address and 32-bit data, the register map kept in an Excel file, one interconnect that routes write, read and chip-select to each register file, DDS with a 512-entry sine table, software reset and enable, parameters and `generate` | 25 testbenches, one per module; 126 immediate assertions + 20 SVA properties, 0 errors | ✔ (photos; every write read back over UART, 0 problems in the log) |
| [Lab 8 – FIFO with flow control back pressure](lab8_fifo_flow_control_back_pressure/) | A 256 × 256 RGB image in three Block RAM ROMs sent to the PC over UART at 1 Mbps, one pixel per 16-byte message, through an 8-deep FIFO; the PC starts the transfer and reads the status through two register files (`img_rgf`, `fifo_rgf`) | FIFO with almost-empty and almost-full thresholds set from a register, back pressure from the PC to the ROM counter with RTS and CTS, a `WAIT` state in `tx_mac`, a sequencer that pushes batches of four pixels, synchronous-read Block RAM, flip-flops counted from the RTL and compared with the routed netlist | 6 class-based testbenches (driver, monitor, mailbox, scoreboard) + 5 SVA properties, 0 errors, run on SPV TraceSim | ✔ (the received image matches the `.mem` files, 0 wrong pixels; runs from 1 to 12 Mbps) |
| [Lab 9 – Async FIFO with flow control back pressure](lab9_async_fifo_flow_control_back_pressure/) | Lab 8's image transfer with an asynchronous FIFO between the ROM side (`wclk`) and the UART side (`rclk`): the 256 × 256 image goes to the PC at 1 Mbps, and the receiver splits every bit into 16 slots again | 8-deep FIFO with Gray pointers and 2-FF synchronizers, flags computed in binary, depth and thresholds from the round trip between the domains (`ae_level` = 3, `af_thresh` = 5), `clear` through a 4-phase handshake, a reset synchronizer per domain, flip-flops counted from the RTL and compared with the routed netlist | 18 testbenches (2 per-domain environments with covergroups for the FIFO) + SVA, 0 errors, run on SPV TraceSim | ✔ (the received image matches the `.mem` files, 0 wrong pixels, 10.5 s) |

## Tools

* **Vivado 2025.2** – xsim behavioral simulation, lint, elaboration, synthesis, implementation, bitstream
* **SPV TraceSim and TraceWave** – behavioral simulation and waveforms, from Lab 8
* **tio** – serial terminal on macOS for the UART board tests
* **CoolTerm** – serial terminal on macOS that sends the Lab 5 and Lab 6 RX messages to the board

## Layout of each lab

```
labN_<name>/
├── README.md        what was built, how it works, results
├── rtl/             synthesizable Verilog / SystemVerilog, one module per file
├── tb/              testbenches
├── constraints/     the Nexys A7-100T .xdc with the pins this lab uses enabled
├── docs/            block diagram, report
├── reports/ or results/   lint, synthesis, implementation and utilization reports from Vivado
└── board_test/      photos of the design running on the board (Labs 4 and 5: also the terminal log)
```

The Vivado project files, build directories and bitstreams are not committed; the `.xdc`, sources and
reports are everything needed to recreate the project.

Labs 7, 8 and 9 are the exception: they are kept as Vivado projects (`.xpr` + `.srcs/`), together with the scripts that
write the Lab 7 sine table and run the board tests.
