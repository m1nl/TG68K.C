# IcePi Zero (LFE5U-25F-6CABGA256)
.DEFAULT_GOAL := all
.DELETE_ON_ERROR:
.SECONDARY:

ROOT := ../..
BUILD := build
MODES := abc-lut4 abc-wide abc9-lut4 abc9-wide cpu-abc cpu-lut4
MODE ?= abc-lut4
SEED ?= 1
NETLISTS := $(addprefix $(BUILD)/,$(addsuffix .json,$(MODES)))
ABC9 := $(filter $(BUILD)/abc9-% $(BUILD)/cpu-lut4.json,$(NETLISTS))

CPU := $(ROOT)/TG68K_ALU.v $(ROOT)/TG68KdotC_Kernel.v
VHDL := $(ROOT)/TG68K_Pack.vhd $(ROOT)/TG68K_ALU.vhd $(ROOT)/TG68KdotC_Kernel.vhd
RTL := $(CPU) $(BUILD)/pll.v top.v

.PHONY: all build sim compare clean load
all: build
build: $(BUILD)/$(MODE).bit

$(BUILD)/.dir:
	mkdir -p $(BUILD)
	touch $@

# One GHDL export creates both files, even for parallel builds.
$(CPU) &: $(VHDL) $(ROOT)/synth-kernel.py
	python3 $(ROOT)/synth-kernel.py

$(BUILD)/pll.v: | $(BUILD)/.dir
	ecppll -i 50 -o 12.5 -n pll -f $@

sim: $(BUILD)/tb blinky.hex
	vvp $<

$(BUILD)/tb: tb.v top.v $(CPU) | $(BUILD)/.dir
	iverilog -g2012 -s tb -o $@ $^

# Reuse the same design up to LUT mapping for all four flat runs.
$(BUILD)/split.il: KEEP = setattr -mod -set keep_hierarchy 1 cpu68020;
$(BUILD)/flat.il $(BUILD)/split.il: $(RTL) blinky.hex prepare.ys | $(BUILD)/.dir
	yosys -Q -q -l $@.log -p 'read_verilog $(RTL); $(KEEP) script prepare.ys; write_rtlil $@'

# Yosys 0.70 uses ABC9 in synth_ecp5. Replace just map_luts for classic ABC.
$(BUILD)/abc9-lut4.json: MAP = synth_ecp5 -top top -nowidelut -run map_luts:
$(BUILD)/abc9-wide.json: MAP = synth_ecp5 -top top -run map_luts:
$(BUILD)/abc-lut4.json: MAP = abc -lut 4; clean; synth_ecp5 -top top -run map_cells:
$(BUILD)/abc-wide.json: MAP = abc -lut 4:7; clean; synth_ecp5 -top top -run map_cells:
$(BUILD)/cpu-abc.json: MAP = script cpu-abc.ys
$(BUILD)/cpu-abc.json: $(BUILD)/split.il cpu-abc.ys
$(BUILD)/cpu-lut4.json: MAP = script cpu-lut4.ys
$(BUILD)/cpu-lut4.json: $(BUILD)/split.il cpu-lut4.ys
$(filter-out $(BUILD)/cpu-%,$(NETLISTS)): $(BUILD)/flat.il
$(ABC9): resume.ys
$(ABC9): RESTORE = script resume.ys;
$(NETLISTS): finish.ys
	yosys -Q -q -l $@.log -p 'read_rtlil $(filter %.il,$^); $(RESTORE) $(MAP); script finish.ys; write_json $@'

$(BUILD)/%.config: $(BUILD)/%.json icepi-zero.lpf
	nextpnr-ecp5 --25k --package CABGA256 --speed 6 --seed $(SEED) --lpf icepi-zero.lpf \
	  --json $< --textcfg $@ --report $(BUILD)/$*.report.json --log $@.log --quiet

$(BUILD)/%.bit: $(BUILD)/%.config
	ecppack --compress $< $@

compare: $(addprefix $(BUILD)/,$(addsuffix .bit,$(MODES)))
	python3 compare.py $(MODES)

load: $(BUILD)/$(MODE).bit
	openFPGALoader -b icepi-zero $<

clean:
	rm -rf -- build
