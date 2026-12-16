"""Summarize routed builds and verify the ECP5 ROM contents."""

from collections import Counter
import json
from pathlib import Path
import sys


def check_rom(cells):
    # DP16KD initializers hold 16 words each, padded to 20 bits per word.
    rom, = (cell for cell in cells if cell["type"] == "DP16KD")
    address = 0
    for line in Path("blinky.hex").read_text().splitlines():
        for word in line.partition("//")[0].split():
            if word.startswith("@"):
                address = int(word[1:], 16)
                continue
            block = rom["parameters"][f"INITVAL_{address // 16:02X}"]
            actual = (int(block, 2) >> (20 * (address % 16))) & 0xFFFF
            if actual != int(word, 16):
                raise SystemExit(f"BRAM mismatch at byte {address * 2:#x}: {actual:04x} != {word}")
            address += 1


print("Mode         LUT4  PFUMX  L6MUX21   FF  DSP  BRAM   COMB   MHz")
for mode in sys.argv[1:]:
    cells = json.loads(Path(f"build/{mode}.json").read_text())["modules"]["top"]["cells"].values()
    check_rom(cells)
    counts = Counter(cell["type"] for cell in cells)
    report = json.loads(Path(f"build/{mode}.report.json").read_text())
    clock, = report["fmax"].values()
    comb = report["utilization"]["TRELLIS_COMB"]["used"]
    print(f"{mode:11} {counts['LUT4']:5} {counts['PFUMX']:6} {counts['L6MUX21']:8}"
          f" {counts['TRELLIS_FF']:4} {counts['MULT18X18D']:4} {counts['DP16KD']:5}"
          f" {comb:6} {clock['achieved']:5.2f}")
