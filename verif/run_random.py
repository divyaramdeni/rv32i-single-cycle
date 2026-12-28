"""Run random programs on the RTL and the model, and compare every instruction.

Usage: python3 verif/run_random.py [--count N] [--seed S] [--rtl FOLDER]
"""
import argparse
import subprocess
import sys
from collections import Counter
from pathlib import Path

from coverage import Coverage
from gen import Generator
from model import Model

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "random"
BLOCKS = ["cpu", "pc", "imem", "dmem", "control", "regfile", "immgen", "alu"]


def run_rtl(sim, hexfile):
    out = subprocess.run(["vvp", str(sim), f"+hex={hexfile}"],
                         capture_output=True, text=True, check=True).stdout
    return [line[2:] for line in out.splitlines() if line.startswith("T ")]


def run_model(words, cov):
    model, steps = Model(words), []
    while True:
        pc = model.pc
        instr = words[pc // 4]
        a, b = model.x[(instr >> 15) & 31], model.x[(instr >> 20) & 31]
        stored = set(model.mem)
        step = model.step()
        if step is None:
            return steps
        steps.append(step)
        result = model.x[(instr >> 7) & 31]
        cov.sample(step[0], instr, a, b, pc, model.pc, result, stored)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--count", type=int, default=200)
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--rtl", default="rtl")
    args = p.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    sim = OUT / "sim"
    subprocess.run(["iverilog", "-g2012", "-s", "trace_tb", "-o", str(sim),
                    *[f"{args.rtl}/{b}.sv" for b in BLOCKS],
                    "tb/checks.sv", "tb/trace_tb.sv"], cwd=ROOT, check=True)

    failures, seen, cov = 0, Counter(), Coverage()
    for seed in range(args.seed, args.seed + args.count):
        words = Generator(seed).program()
        hexfile = OUT / f"seed{seed}.hex"
        hexfile.write_text("@0\n" + "\n".join(f"{w:08x}" for w in words) + "\n")

        expected, got = run_model(words, cov), run_rtl(sim, hexfile)
        for n in range(max(len(expected), len(got))):
            name, want = expected[n] if n < len(expected) else ("-", "stopped")
            have = got[n] if n < len(got) else "stopped"
            if want != have:
                failures += 1
                print(f"FAIL seed {seed}, instruction {n} ({name})")
                print(f"  model: {want}")
                print(f"  rtl:   {have}")
                break
            seen[name] += 1

    print(f"{args.count} programs, {sum(seen.values())} instructions compared, "
          f"{len(seen)} of 37 instruction types used")
    cov.report()
    print("ALL RANDOM TESTS PASSED" if failures == 0
          else f"{failures} PROGRAMS FAILED")
    sys.exit(failures != 0)


if __name__ == "__main__":
    main()
