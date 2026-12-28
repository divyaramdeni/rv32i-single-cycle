"""Plant one bug at a time in a copy of the RTL and check the tests catch it.

Usage: python3 verif/run_bugs.py
"""
import shutil
import subprocess
import sys

from coverage import Coverage
from gen import Generator
from run_random import BLOCKS, ROOT, run_model, run_rtl

PROGRAMS = 100
OUT = ROOT / "build" / "bugs"

# (what is wrong, file, correct code, broken code)
BUGS = [
    ("sra shifts in zeros", "alu", "$signed(a) >>> shamt", "a >> shamt"),
    ("slt compares unsigned", "alu", "$signed(a) < $signed(b)", "a < b"),
    ("shift uses only 4 bits", "alu", "shamt = b[4:0]", "shamt = {1'b0, b[3:0]}"),
    ("x0 not forced to 0", "regfile", "(rs1 == 5'd0) ? 32'b0 : regs[rs1]", "regs[rs1]"),
    ("write enable ignored", "regfile", "we && rd != 5'd0", "rd != 5'd0"),
    ("store offset not signed", "immgen", "imm_s = {{20{instr[31]}}", "imm_s = {20'b0"),
    ("branch loses distance bit 11", "immgen", "instr[31], instr[7],", "instr[31], instr[31],"),
    ("jal loses distance bit 11", "immgen", "instr[20], instr[30:21]", "1'b0, instr[30:21]"),
    ("negative addi subtracts", "control", "funct7b5 && (funct3 == 3'b101)", "funct7b5"),
    ("bltu compares signed", "control", "alu_op = SLTU;", "alu_op = SLT;"),
    ("lb not sign-extended", "dmem", "{{24{sign_b}}, b0}", "{24'b0, b0}"),
    ("sh writes only one byte", "dmem", "if (funct3 != 3'b000)", "if (funct3 == 3'b010)"),
    ("sh writes a whole word", "dmem", "if (funct3 == 3'b010) begin", "if (funct3 != 3'b000) begin"),
    ("blt and bge swapped", "cpu", "zero ^ instr[12] ^ instr[14]", "zero ^ instr[12]"),
    ("jalr keeps the last bit", "cpu", "{alu_y[31:1], 1'b0}", "alu_y"),
    ("jal saves pc, not pc + 4", "cpu", "? pc_plus4   :", "? pc         :"),
]


def build(folder):
    sim = folder / "sim"
    subprocess.run(["iverilog", "-g2012", "-s", "trace_tb", "-o", str(sim),
                    *[str(folder / f"{b}.sv") for b in BLOCKS],
                    "tb/checks.sv", "tb/trace_tb.sv"], cwd=ROOT, check=True)
    return sim


def first_failure(sim, programs):
    """Return (seed, how it was caught), or None if every program passes."""
    for seed, hexfile, expected in programs:
        got = run_rtl(sim, hexfile)
        if got != expected:
            wrong = next((g for g, e in zip(got, expected) if g != e), "")
            how = "assertion" if wrong.startswith("ASSERT") else "model"
            return seed, how
    return None


def main():
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)

    programs = []
    for seed in range(1, PROGRAMS + 1):
        words = Generator(seed).program()
        hexfile = OUT / f"seed{seed}.hex"
        hexfile.write_text("@0\n" + "\n".join(f"{w:08x}" for w in words) + "\n")
        lines = [line for _, line in run_model(words, Coverage())]
        programs.append((seed, hexfile, lines))

    # The correct design must pass, or catching bugs means nothing
    shutil.copytree(ROOT / "rtl", OUT / "good")
    if first_failure(build(OUT / "good"), programs):
        sys.exit("The correct design fails, so fix that first")
    print(f"Correct design passes all {PROGRAMS} programs\n")

    caught = 0
    for n, (what, block, good, bad) in enumerate(BUGS, 1):
        folder = OUT / f"bug{n}"
        shutil.copytree(ROOT / "rtl", folder)
        file = folder / f"{block}.sv"
        text = file.read_text()
        if text.count(good) != 1:
            sys.exit(f"Bug {n}: cannot find this code once in {block}.sv: {good}")
        file.write_text(text.replace(good, bad))

        found = first_failure(build(folder), programs)
        caught += found is not None
        note = f"CAUGHT by {found[1]}, seed {found[0]}" if found else "MISSED"
        print(f"{n:2}. {what:30} {note}")

    print(f"\nBUGS CAUGHT: {caught} of {len(BUGS)}")
    sys.exit(caught != len(BUGS))


if __name__ == "__main__":
    main()
