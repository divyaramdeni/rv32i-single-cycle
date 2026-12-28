"""Functional coverage: a checklist of situations the tests must reach."""

ALU_R = ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]
ALU_I = ["addi", "slli", "slti", "sltiu", "xori", "srli", "srai", "ori", "andi"]
BRANCH = ["beq", "bne", "blt", "bge", "bltu", "bgeu"]
LOAD = ["lb", "lh", "lw", "lbu", "lhu"]
STORE = ["sb", "sh", "sw"]
SHIFT = ["sll", "srl", "sra", "slli", "srli", "srai"]
OTHER = ["lui", "auipc", "jal", "jalr"]
SIZE = {"b": 1, "h": 2, "w": 4}

BINS = (
    [f"instr {n}" for n in ALU_R + ALU_I + BRANCH + LOAD + STORE + OTHER]
    + [f"{n} {t}" for n in BRANCH for t in ("taken", "not taken", "equal inputs")]
    + [f"{n} by {s}" for n in SHIFT for s in (0, 31)]
    + [f"{n} at byte {k}" for n in LOAD + STORE for k in range(0, 4, SIZE[n[1]])]
    + [f"{n} {s}" for n in ("lb", "lh") for s in ("negative", "positive")]
    + [f"{use} x{r}" for use in ("read rs1", "read rs2", "write") for r in range(32)]
    + ["slt and sltu would differ", "load after store to same address",
       "jalr odd address", "branch backward",
       "branch distance 2048 or more", "jal distance 2048 or more"]
)


class Coverage:
    def __init__(self):
        self.hits = dict.fromkeys(BINS, 0)

    def hit(self, name):
        self.hits[name] += 1          # KeyError here means a typo in a bin name

    def sample(self, name, instr, a, b, pc, next_pc, result, stored):
        """Record one instruction. a and b are the rs1 and rs2 values."""
        rd, rs1, rs2 = (instr >> 7) & 31, (instr >> 15) & 31, (instr >> 20) & 31
        self.hit(f"instr {name}")

        if name not in ("lui", "auipc", "jal"):
            self.hit(f"read rs1 x{rs1}")
        if name in ALU_R + BRANCH + STORE:
            self.hit(f"read rs2 x{rs2}")
        if name not in BRANCH + STORE:
            self.hit(f"write x{rd}")

        if name in BRANCH:
            taken = next_pc != pc + 4
            # A taken branch to pc + 4 looks like "not taken", so skip those
            if (instr >> 7) & 0x1F != 4 or (instr >> 25) != 0:
                self.hit(f"{name} {'taken' if taken else 'not taken'}")
            if a == b:
                self.hit(f"{name} equal inputs")
            if next_pc < pc:
                self.hit("branch backward")
            if next_pc - pc >= 2048:
                self.hit("branch distance 2048 or more")
        if name == "jal" and next_pc - pc >= 2048:
            self.hit("jal distance 2048 or more")
        if name == "jalr" and (a + (instr >> 20)) & 1:
            self.hit("jalr odd address")

        if name in SHIFT:
            amount = (b if name in ALU_R else rs2) & 31
            if amount in (0, 31):
                self.hit(f"{name} by {amount}")
        if name in ("slt", "sltu") and (a ^ b) >> 31:
            self.hit("slt and sltu would differ")

        if name in LOAD + STORE:
            low = instr >> 20 if name in LOAD else (instr >> 25) << 5 | rd
            offset = low - 4096 if low >> 11 else low
            address = (a + offset) & 0xFFFFFFFF
            self.hit(f"{name} at byte {address % 4}")
            if name in LOAD and address in stored:
                self.hit("load after store to same address")
            if name in ("lb", "lh") and rd != 0:
                self.hit(f"{name} {'negative' if result >> 31 else 'positive'}")

    def report(self):
        missed = [name for name, count in self.hits.items() if count == 0]
        done = len(BINS) - len(missed)
        print(f"COVERAGE: {done} of {len(BINS)} bins ({100 * done / len(BINS):.1f}%)")
        for name in missed:
            print(f"  missed: {name}")
        return not missed
