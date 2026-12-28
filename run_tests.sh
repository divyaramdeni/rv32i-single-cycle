#!/bin/bash
# Build and run every testbench
mkdir -p build
for t in alu regfile immgen control mem cpu ls jump; do
  iverilog -g2012 -s ${t}_tb -o build/$t rtl/*.sv tb/${t}_tb.sv &&
    vvp build/$t | grep -E "PASSED|FAIL"
done
