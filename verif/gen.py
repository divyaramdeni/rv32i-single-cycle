"""Random RV32I program generator. Every program is guaranteed to finish."""
import random

COUNTER, BASE = 29, 30        # reserved: loop counter, data memory address
CORNERS = [0, 1, 2, 31, 32, 0x7FF, 0x800, 0x7FFFFFFF, 0x80000000,
           0xFFFFF800, 0xFFFFFFFE, 0xFFFFFFFF]


# --- Encoders: turn fields into machine code ---
def r_type(f7, rs2, rs1, f3, rd):
    return f7 << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 | rd << 7 | 0x33

def i_type(imm, rs1, f3, rd, op):
    return (imm & 0xFFF) << 20 | rs1 << 15 | f3 << 12 | rd << 7 | op

def s_type(imm, rs2, rs1, f3):
    return (((imm >> 5) & 0x7F) << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 |
            (imm & 31) << 7 | 0x23)

def b_type(imm, rs2, rs1, f3):
    return (((imm >> 12) & 1) << 31 | ((imm >> 5) & 0x3F) << 25 |
            rs2 << 20 | rs1 << 15 | f3 << 12 |
            ((imm >> 1) & 0xF) << 8 | ((imm >> 11) & 1) << 7 | 0x63)

def u_type(imm20, rd, op):
    return (imm20 & 0xFFFFF) << 12 | rd << 7 | op

def j_type(imm, rd):
    return (((imm >> 20) & 1) << 31 | ((imm >> 1) & 0x3FF) << 21 |
            ((imm >> 11) & 1) << 20 | ((imm >> 12) & 0xFF) << 12 |
            rd << 7 | 0x6F)

def load_const(rd, value):
    """lui + addi, which together can make any 32-bit value."""
    return [u_type((value + 0x800) >> 12, rd, 0x37),
            i_type(value, rd, 0, rd, 0x13)]


class Generator:
    def __init__(self, seed):
        self.r = random.Random(seed)

    def reg(self):
        return self.r.randrange(32)

    def dest(self):
        return self.r.choice([n for n in range(32) if n not in (COUNTER, BASE)])

    def simple(self):
        """One instruction that does not jump."""
        r, kind = self.r, self.r.choice(["r", "r", "i", "i", "load", "store", "u"])
        if kind == "r":
            f3 = r.randrange(8)
            f7 = r.choice([0, 0x20]) if f3 in (0, 5) else 0
            return r_type(f7, self.reg(), self.reg(), f3, self.dest())
        if kind == "i":
            f3 = r.randrange(8)
            if f3 == 1:
                imm = r.randrange(32)
            elif f3 == 5:
                imm = r.randrange(32) | r.choice([0, 0x400])
            else:
                imm = r.choice([r.randrange(-2048, 2048), -2048, -1, 0, 1, 2047])
            return i_type(imm, self.reg(), f3, self.dest(), 0x13)
        if kind == "u":
            return u_type(r.randrange(1 << 20), self.dest(), r.choice([0x37, 0x17]))
        # Loads and stores: few addresses, so loads often hit earlier stores
        f3 = r.choice([0, 1, 2, 4, 5] if kind == "load" else [0, 1, 2])
        size = 1 << (f3 & 3)
        offset = r.choice([r.randrange(-32, 32), r.randrange(-2048, 2045)])
        offset -= offset % size
        if kind == "load":
            return i_type(offset, BASE, f3, self.dest(), 0x03)
        return s_type(offset, self.reg(), BASE, f3)

    def block(self, n):
        """n items. Jumps only go forward and never leave the block."""
        r = self.r
        kinds = [r.choice(["simple"] * 7 + ["branch", "branch", "jal", "jalr"])
                 for _ in range(n)]
        sizes = [2 if k == "jalr" else 1 for k in kinds]
        start = [sum(sizes[:k]) for k in range(n + 1)]
        words = []
        for k, kind in enumerate(kinds):
            target = start[r.randrange(k + 1, min(k + 6, n) + 1)]
            distance = 4 * (target - start[k])
            if kind == "simple":
                words.append(self.simple())
            elif kind == "branch":
                rs1 = self.reg()
                rs2 = r.choice([rs1, self.reg(), self.reg()])
                f3 = r.choice([0, 1, 4, 5, 6, 7])
                words.append(b_type(distance, rs2, rs1, f3))
            elif kind == "jal":
                words.append(j_type(distance, self.dest()))
            else:                          # auipc + jalr
                link = r.randrange(1, COUNTER)
                odd = r.randrange(2)       # jalr must clear the last bit
                words.append(u_type(0, link, 0x17))
                words.append(i_type(distance + odd, link, 0, self.dest(), 0x67))
        return words

    def far_jump(self):
        """A jal or taken branch over 2048 bytes or more of skipped code."""
        if self.r.random() < 0.5:
            n = self.r.randrange(511, 1000)
            jump = b_type(4 * (n + 1), 0, 0, 0)          # beq x0, x0
        else:
            n = self.r.randrange(511, 1500)
            jump = j_type(4 * (n + 1), self.dest())
        return [jump] + [self.simple() for _ in range(n)]

    def program(self):
        r, words = self.r, []
        for n in range(1, 32):             # give every register a value
            value = r.choice([r.getrandbits(32), r.choice(CORNERS)])
            words += load_const(n, 0x2000 if n == BASE else value)
        for offset in range(-32, 32, 4):   # put data where loads will look
            words.append(s_type(offset, self.reg(), BASE, 2))
        for _ in range(r.randrange(4, 9)):
            if r.random() < 0.4:           # a loop that runs 2 to 5 times
                body = self.block(r.randrange(4, 15))
                words.append(i_type(r.randrange(2, 6), 0, 0, COUNTER, 0x13))
                words += body
                words.append(i_type(-1, COUNTER, 0, COUNTER, 0x13))
                words.append(b_type(-4 * (len(body) + 1), 0, COUNTER, 1))
            else:
                words += self.block(r.randrange(10, 40))
        if r.random() < 0.3:
            words += self.far_jump() + self.block(10)
        return words + [0x00000073]        # ecall = stop
