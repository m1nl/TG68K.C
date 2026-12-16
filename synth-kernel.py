#!/usr/bin/env python3
"""Generate matching Verilog modules for the TG68K kernel and its external ALU."""

import argparse
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def synth(unit, *options):
    return subprocess.check_output(
        ["ghdl", "--synth", "-fsynopsys", "--std=08", "--out=verilog",
         *options, "TG68K_Pack.vhd", f"{unit}.vhd", "-e", unit],
        cwd=ROOT, text=True,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kernel-only", action="store_true",
                        help="leave TG68K_ALU.v untouched and skip ALU synthesis")
    args = parser.parse_args()

    kernel = synth("TG68KdotC_Kernel")
    # GHDL specializes a standalone ALU at synthesis time. Pass the kernel's
    # actual generic values to GHDL and remove them from the Verilog instance.
    instance = re.search(
        r"\bTG68K_ALU\s*#\s*\(\s*"
        r"\.MUL_Mode\((?P<MUL_Mode>\d+)\),\s*"
        r"\.MUL_Hardware\((?P<MUL_Hardware>\d+)\),\s*"
        r"\.DIV_Mode\((?P<DIV_Mode>\d+)\),\s*"
        r"\.BarrelShifter\((?P<BarrelShifter>\d+)\)\s*\)\s*alu\s*\(",
        kernel,
    )
    if not instance:
        raise SystemExit("Expected the TG68K_ALU instance with four generic values")

    kernel = kernel[:instance.start()] + "TG68K_ALU alu (" + kernel[instance.end():]
    if not args.kernel_only:
        options = [f"-g{k}={v}" for k, v in instance.groupdict().items()]
        alu = synth("TG68K_ALU", *options)
        (ROOT / "TG68K_ALU.v").write_text(alu)
    (ROOT / "TG68KdotC_Kernel.v").write_text(kernel)


if __name__ == "__main__":
    main()
