# Simulation with Icarus Verilog (iverilog 11 or newer)
#   make test    run the self-checking testbench
#   make clean   remove simulation output

RTL := rtl/vga_timing.v rtl/test_pattern.v rtl/vga_top.v
TB  := sim/vga_top_tb.v
OUT := build

.PHONY: test clean

test: $(OUT)/vga_tb
	cd $(OUT) && vvp -n vga_tb

$(OUT)/vga_tb: $(RTL) $(TB)
	mkdir -p $(OUT)
	iverilog -g2005 -Wall -o $@ $(TB) $(RTL)

clean:
	rm -rf $(OUT)
