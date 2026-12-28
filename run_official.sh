#!/bin/bash
# Build and run the official rv32ui tests
# Usage: bash run_official.sh [cpu file]
CPU=${1:-rtl/cpu.sv}
TESTS=${RISCV_TESTS:-$HOME/riscv-tests}/isa
CROSS=riscv64-unknown-elf-
pass=0; fail=0
mkdir -p build/official

iverilog -g2012 -s official_tb -o build/official_tb "$CPU" \
  rtl/{pc,imem,dmem,control,regfile,immgen,alu}.sv tb/official_tb.sv || exit 1

for src in "$TESTS"/rv32ui/*.S; do
  t=$(basename "$src" .S)
  [ "$t" = fence_i ] && continue      # needs self-modifying code

  out=build/official/$t
  ${CROSS}gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -static \
    -Iofficial -I"$TESTS/macros/scalar" -Tofficial/link.ld \
    "$src" -o $out.elf 2> $out.log ||
    { echo "$t did not build, see $out.log"; fail=$((fail+1)); continue; }
  ${CROSS}objcopy -O verilog $out.elf $out.hex

  result=$(vvp build/official_tb +hex=$out.hex | grep -E "PASS|FAIL")
  printf "%-10s %s\n" "$t" "$result"
  if [[ $result == PASS* ]]; then pass=$((pass+1)); else fail=$((fail+1)); fi
done

echo "OFFICIAL TESTS: $pass passed, $fail failed"
