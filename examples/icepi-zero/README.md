# IcePi Zero blinky with TG68K in 68020 mode

All five LEDs blink together about once per second. The CPU runs the
[program in blinky.hex](blinky.hex) from one 2 KiB ECP5 block RAM. It
alternates word writes of `$FFFF` and `$0000` to `$1000`. Two nested
`DBRA` loops set the delay. The program uses no stack, interrupts or RAM.

## Build and run

Run these commands from `examples/icepi-zero`.

```sh
make sim                     # Icarus Verilog smoke test
make                         # build/abc-lut4.bit
make load                    # optional SRAM load with openFPGALoader
make MODE=abc9-lut4          # build an alternative bitstream
make -j2 compare             # build, route and compare all six modes
```

The build uses GNU Make 4.3 or newer, Python 3, GHDL, Yosys, nextpnr-ecp5,
ecppll and ecppack. Make calls [synth-kernel.py](../../synth-kernel.py)
to regenerate the two Verilog files in the repository root when either
is missing or a VHDL input or the script changes. The grouped Make rule
runs the exporter once during a parallel build. Use `make clean` before
changing the seed. The default build never programs the board.

The LPF uses the clock and LED constraints from the IcePi Zero USB HID host
example. The 50 MHz clock on M1 feeds a 12.5 MHz PLL. The kernel is set to
`CPU=2'b11` with a 16-bit bus and `long_ack=0`. It advances every other
PLL clock so the synchronous ROM has a full cycle to return each word.
The LED register accepts the low five data bits on an enabled low-byte
write. Reads use the low ten word address bits and mirror the ROM.

`make sim` shortens the inner software loop and checks four alternating LED
writes. The hardware always uses the original ROM. A full-delay Verilator run measured
6,291,566 clock cycles (0.503 seconds) between LED updates. Synthesis requires
exactly one `DP16KD`. The comparison checks the initialized words in each
mapped block against the hex file, including the reset vectors.

## Mapper choices

| MODE | Mapping |
| --- | --- |
| `abc-lut4` (default) | Classic ABC with `abc -lut 4` |
| `abc-wide` | Classic ABC with `abc -lut 4:7` |
| `abc9-lut4` | ECP5 ABC9 with `-nowidelut` |
| `abc9-wide` | ECP5 ABC9 with the default wide LUT library |
| `cpu-abc` | Classic ABC with LUT4s in the CPU and up to 7 inputs elsewhere |
| `cpu-lut4` | ABC9 with `-nowidelut` confined to the CPU |

The four flat runs use the same RTLIL checkpoint before LUT mapping.
[prepare.ys](prepare.ys) suppresses automatic FSM extraction only inside
the kernel. The classic runs replace the `map_luts` stage of `synth_ecp5`
and resume at `map_cells`. [resume.ys](resume.ys) reloads the parameterized
ECP5 library models for ABC9 after reading the checkpoint.

### Using TG68K in another ECP5 project

Run [synth-kernel.py](../../synth-kernel.py) and add both generated Verilog
files to your project. Instantiate `TG68KdotC_Kernel` and copy
[tg68k-ecp5.ys](tg68k-ecp5.ys) into your build directory.

After reading your RTL, replace your `synth_ecp5` command with the following.
Use your own top module and output filename.

```yosys
hierarchy -top my_top
script tg68k-ecp5.ys
write_json my_top.json
```

The script preserves TG68K’s state encoding and uses classic ABC with LUT4s
for the CPU. The rest of the design uses ABC9 with wide LUTs enabled.

## Routed measurements and LUT cost

Yosys 0.70, nextpnr-ecp5 0.11.1, LFE5U-25F-6CABGA256, seed 1, standalone
Verilog exports. COMB is the packed TRELLIS_COMB count, including carry
and distributed memory resources. Each run used one DP16KD for the ROM
and four MULT18X18D cells. All six met the 12.5 MHz constraint.

| Mode | LUT4 | PFUMX | L6MUX21 | FF | COMB | Routed Fmax (MHz) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| abc-lut4 | 5937 | 0 | 0 | 940 | 7019 | 24.42 |
| abc-wide | 8898 | 2517 | 1070 | 940 | 9980 | 24.15 |
| abc9-lut4 | 6284 | 0 | 0 | 940 | 7288 | 26.39 |
| abc9-wide | 8188 | 2051 | 775 | 940 | 9180 | 27.42 |
| cpu-abc | 6102 | 1 | 0 | 945 | 7184 | 26.30 |
| cpu-lut4 | 6362 | 4 | 1 | 945 | 7366 | 27.04 |

The ALU sign-extends or zero-extends its operands to 33 bits and uses the
low 64 bits of a signed product. The earlier design used ten MULT18X18D
cells. The new design uses four and takes the same number of CPU cycles.

### Why limiting LUT width saves area

The ECP5 implements wider functions with LUT4s and dedicated muxes.
Tracing the mux trees in `build/abc-wide.json` gives the following counts.

| LUT4s per function | Functions | Physical LUT4s |
| ---: | ---: | ---: |
| 1 | 3864 | 3864 |
| 2 | 905 | 1810 |
| 4 | 278 | 1112 |
| 8 | 264 | 2112 |
| Total | 5311 | 8898 |

Those 264 largest functions alone account for 2112 LUT4s. Limiting ABC to
four inputs lets it decompose the logic differently, using 5937 LUT4s
overall. With ABC9, wide mapping reduced the reported logic depth from
31 to 23 levels, at a cost of 1904 extra LUT4s. The timing benefit depends
on placement and routing. Compare the routed results on your full design.
