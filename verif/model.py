"""RV32I reference model, written from the RISC-V spec (not from the RTL)."""

MASK = 0xFFFFFFFF


def signed(v, bits=32):
    """Read the low `bits` bits of v as a signed number."""
    v &= (1 << bits) - 1
    return v - (1 << bits) if v >> (bits - 1) else v


def alu(name, a, b):
    sh = b & 31
    return {
        "add":  a + b,
        "sub":  a - b,
        "sll":  a << sh,
        "slt":  int(signed(a) < signed(b)),
        "sltu": int(a < b),
        "xor":  a ^ b,
        "srl":  a >> sh,
        "sra":  signed(a) >> sh,
        "or":   a | b,
        "and":  a & b,
    }[name] & MASK


ALU_NAMES = ["add", "sll", "slt", "sltu", "xor", "srl", "or", "and"]
BRANCHES = {
    0: ("beq",  lambda a, b: a == b),
    1: ("bne",  lambda a, b: a != b),
    4: ("blt",  lambda a, b: signed(a) < signed(b)),
    5: ("bge",  lambda a, b: signed(a) >= signed(b)),
    6: ("bltu", lambda a, b: a < b),
    7: ("bgeu", lambda a, b: a >= b),
}
LOADS = {0: ("lb", 1, True), 1: ("lh", 2, True), 2: ("lw", 4, False),
         4: ("lbu", 1, False), 5: ("lhu", 2, False)}
STORES = {0: ("sb", 1), 1: ("sh", 2), 2: ("sw", 4)}


class Model:
    def __init__(self, words):
        self.code = words
        self.pc = 0
        self.x = [0] * 32
        self.mem = {}                      # address -> byte, empty = 0

    def step(self):
        """Run one instruction. Return (name, trace line), or None at ecall."""
        pc, i = self.pc, self.code[self.pc // 4]
        op, f3 = i & 0x7F, (i >> 12) & 7
        rd, rs1, rs2 = (i >> 7) & 31, (i >> 15) & 31, (i >> 20) & 31
        a, b = self.x[rs1], self.x[rs2]
        bit30 = (i >> 30) & 1

        imm_i = signed(i >> 20, 12)
        imm_s = signed((i >> 25) << 5 | rd, 12)
        imm_b = signed((i >> 31) << 12 | ((i >> 7) & 1) << 11 |
                       ((i >> 25) & 0x3F) << 5 | ((i >> 8) & 0xF) << 1, 13)
        imm_j = signed((i >> 31) << 20 | ((i >> 12) & 0xFF) << 12 |
                       ((i >> 20) & 1) << 11 | ((i >> 21) & 0x3FF) << 1, 21)
        imm_u = i & 0xFFFFF000

        result, store, next_pc = None, "", pc + 4

        if op == 0x33:                                   # R-type
            name = ALU_NAMES[f3]
            if bit30:
                name = {"add": "sub", "srl": "sra"}[name]
            result = alu(name, a, b)
        elif op == 0x13:                                 # I-type ALU
            base = "sra" if f3 == 5 and bit30 else ALU_NAMES[f3]
            name = "sltiu" if base == "sltu" else base + "i"
            result = alu(base, a, imm_i & MASK)
        elif op == 0x03:                                 # loads
            name, size, sext = LOADS[f3]
            addr = (a + imm_i) & MASK
            result = sum(self.mem.get(addr + k, 0) << (8 * k)
                         for k in range(size))
            if sext:
                result = signed(result, 8 * size) & MASK
        elif op == 0x23:                                 # stores
            name, size = STORES[f3]
            addr = (a + imm_s) & MASK
            data = b & ((1 << (8 * size)) - 1)
            for k in range(size):
                self.mem[addr + k] = (data >> (8 * k)) & 0xFF
            store = f" mem{size}[{addr:08x}]={data:08x}"
        elif op == 0x63:                                 # branches
            name, cond = BRANCHES[f3]
            if cond(a, b):
                next_pc = pc + imm_b
        elif op == 0x6F:
            name, result, next_pc = "jal", pc + 4, pc + imm_j
        elif op == 0x67:
            name, result, next_pc = "jalr", pc + 4, (a + imm_i) & ~1
        elif op == 0x37:
            name, result = "lui", imm_u
        elif op == 0x17:
            name, result = "auipc", (pc + imm_u) & MASK
        elif i == 0x73:                                  # ecall = stop
            return None
        else:
            raise ValueError(f"unknown instruction {i:08x} at pc={pc:08x}")

        line = f"{pc:08x} {i:08x}"
        if result is not None and rd != 0:
            self.x[rd] = result
            line += f" x{rd}={result:08x}"
        self.pc = next_pc & MASK
        return name, line + store
