# Single-Cycle RV32I Processor: RTL Design and Verification

A program is a list of simple instructions, such as "add these two numbers" or "load this value from memory". A processor is the hardware that reads them one by one and carries them out. This project builds a small 32-bit processor in SystemVerilog, then proves that it follows the rules.

**RISC-V** is an open set of those rules, and **RV32I** is its basic 32-bit version. **Single-cycle** means that every instruction starts and finishes in one clock cycle.

| Type | Instructions | What they do |
|---|---|---|
| **R** | `add` `sub` `sll` `slt` `sltu` `xor` `srl` `sra` `or` `and` | Calculate with two registers |
| **I** | `addi` `slti` `sltiu` `xori` `ori` `andi` `slli` `srli` `srai` | Calculate with a register and a constant |
| **Load** | `lb` `lh` `lw` `lbu` `lhu` | Copy memory into a register |
| **Store** | `sb` `sh` `sw` | Copy a register into memory |
| **Branch** | `beq` `bne` `blt` `bge` `bltu` `bgeu` | Jump only if a comparison is true |
| **Jump** | `jal` `jalr` | Always jump, and save the return address |
| **Upper** | `lui` `auipc` | Build large constants and addresses |

## About this project

The processor was built in small stages, with a test for each one before moving on. The official RISC-V tests are downloaded separately and aren't part of this repository.

## How it was built, stage by stage

### Stage 1: The ALU (alu.sv)

The ALU is the calculator. A 4-bit code picks one of 10 operations.

| Shift | Fills the empty bits with | `80000000` shifted by 4 |
|---|---|---|
| `srl` | 0 | `08000000` |
| `sra` | The sign bit | `F8000000` |

### Stage 2: The register file (regfile.sv)

This is the processor's own small, fast storage: 32 registers of 32 bits.

1. Two registers can be read at any time, without waiting for the clock.
2. One register can be written on each clock edge.
3. Register `x0` is always 0, even if something writes to it.

### Stage 3: The immediate generator (immgen.sv)

An immediate is a constant stored inside an instruction, like the 5 in `addi x1, x0, 5`. This block pulls it out and stretches it to 32 bits.

| Format | Used by | Range |
|---|---|---|
| I | Constants, loads, `jalr` | -2048 to 2047 |
| S | Stores | -2048 to 2047 |
| B | Branches | -4096 to 4094, even only |
| U | `lui`, `auipc` | Upper 20 bits |
| J | `jal` | About 1 MB either way, even only |

### Stage 4: The control unit (control.sv)

This block looks at the instruction and sets the switches for all the others. If it doesn't know an instruction, it changes nothing.

### Stage 5: The PC and memories (pc.sv, imem.sv, dmem.sv)

| Part | Its job |
|---|---|
| PC | Holds the address of the current instruction |
| Instruction memory | Gives the instruction at that address |
| Data memory | Handles loads and stores of 1, 2 or 4 bytes |

The lowest byte goes to the lowest address (little-endian). Storing `8899AABB` at address 100 gives:

| Address | 100 | 101 | 102 | 103 |
|---|---|---|---|---|
| Byte | `BB` | `AA` | `99` | `88` |

### Stage 6: Connecting it (cpu.sv)

What happens in each clock cycle:

1. Fetch: the PC picks an instruction.
2. Decode: read the registers, the constant and the control signals.
3. Execute: the ALU calculates.
4. Memory: a load reads, or a store writes.
5. Write back: the answer goes into the destination register.

### Stage 7: Loads and stores

The ALU adds a register and a constant to get the address. For a load, the memory's data goes into the register instead of the ALU's answer.

### Stage 8: Branches and jumps

| Instruction | Next PC |
|---|---|
| Normal, or branch not taken | PC + 4 |
| `jal`, or branch taken | PC + constant |
| `jalr` | Register + constant, with the last bit cleared |

A small program shows the whole design working:

| Step | Result |
|---|---|
| Loop: 10 + 9 + ... + 1 | 55 |
| Function call: double it | 110 |
| Try all six branches with -1 and 1 | `beq`, `bge` and `bltu` not taken, the other three taken |

The design is finished here. The remaining stages prove that it's correct.

### Stage 9: The official tests (run_official.sh)

The RISC-V community publishes test programs that check their own answers. Each one ends with `ecall`, and register `x3` holds 1 if it passed.

Result: 42 of 43 passed. The other one, `fence_i`, was skipped, because it changes its own code while running and this design keeps instructions and data in separate memories.

### Stage 10: Random tests, coverage and planted bugs (verif/)

Reference model: a simple Python version of the processor, written from the RISC-V rules. Every random program runs on both, and they're compared after every instruction:

1. The hardware says `x3` became 12.
2. The model says 12 too. It matches, so that's fine.
3. If the hardware had said 10, the test would fail and show both values.

Coverage: a checklist of 193 situations. The first 200 programs passed but reached only 191 of them, because no program ever jumped 2048 bytes or more. We added far jumps and reached 193.

Planted bugs: we broke the design on purpose to see if the tests would notice.

| Bug | What we broke | Block | How it was first caught |
|---|---|---|---|
| 1 | `sra` fills with zeros | ALU | Reference model |
| 2 | `slt` ignores the sign | ALU | Reference model |
| 3 | Shifts use 4 bits, not 5 | ALU | Reference model |
| 4 | `x0` isn't forced to 0 | Register file | Assertion |
| 5 | Write enable ignored | Register file | Reference model |
| 6 | Negative store offsets are wrong | Immediate generator | Reference model |
| 7 | Branch distance loses a bit | Immediate generator | Reference model |
| 8 | `jal` distance loses a bit | Immediate generator | Reference model |
| 9 | Negative `addi` subtracts | Control unit | Reference model |
| 10 | `bltu` compares as signed | Control unit | Reference model |
| 11 | `lb` loses the sign | Data memory | Reference model |
| 12 | `sh` writes only one byte | Data memory | Reference model |
| 13 | `sh` writes a whole word | Data memory | Reference model |
| 14 | `blt` and `bge` are swapped | CPU | Reference model |
| 15 | `jalr` keeps the last bit | CPU | Reference model |
| 16 | `jal` saves the wrong return address | CPU | Reference model |

Result: 16/16 caught.

What the planted bugs taught us:

- **The official tests aren't enough.** All 42 still passed with bug 15 in the design.
- **One hit is not enough.** With 193 of 193 bins reached, only 1 of 200 random programs caught bug 11, because most loads read empty memory. We made each program store data first, and then 46 of 200 caught it.

## Features

**Design**
- 37 RV32I calculation, memory, branch and jump instructions
- One instruction per clock cycle
- 32 registers, with two read ports and one write port
- Separate instruction and data memories, 16 KB each
- Byte, half-word and word access, signed and unsigned

**Verification**
- 8 self-checking testbenches
- Official `rv32ui` tests
- Constrained-random programs, always guaranteed to finish
- Python reference model, compared after every instruction
- 193 functional coverage bins
- 8 assertions checked in every clock cycle of the random tests
- Fault injection with 16 planted bugs

## System architecture

```
          +----------------------- next PC ------------------------+
          |                                                        |
          v                                                        |
      +------+     +-------------+     +---------------+     +-----+-----+
      |  PC  +---->| Instruction +--+->| Register file +---->|           |
      +------+     |   memory    |  |  +-------+-------+     |    ALU    |
                   +-------------+  |          ^             |           |
                                    |  +-------+-------+     |           |
                                    +->|   Immediate   +---->|           |
                                    |  |   generator   |     +-----+-----+
                                    |  +---------------+           |
                                    |  +---------------+           v
                                    +->| Control unit  |     +-----------+
                                       +-------+-------+     |   Data    |
                                               |             |  memory   |
                                               v             +-----+-----+
                                      signals to all blocks        |
                                                                   v
                                       result goes back to the register file
```

### Control signals

| Signal | Meaning |
|---|---|
| `reg_write` | Write the destination register |
| `mem_write` | Write data memory |
| `alu_src_a` | ALU input A: register or PC |
| `alu_src_b` | ALU input B: register or constant |
| `result_src` | Register gets: ALU answer, memory data, PC + 4 or constant |
| `branch`, `jal`, `jalr` | The instruction may change the PC |
| `alu_op` | Which calculation to do |

### Instruction format (R-type)

| Bits | 31-25 | 24-20 | 19-15 | 14-12 | 11-7 | 6-0 |
|---|---|---|---|---|---|---|
| Field | funct7 | rs2 | rs1 | funct3 | rd | opcode |

## Verification architecture

```
                         +--> Design (RTL) -------> trace --+
                         |         |                        |
  Random program  -------+         +--> Assertions          +--> Compare every
  generator              |                                  |    instruction
                         +--> Reference model ----> trace --+
                                   |
                                   +--> Functional coverage
```

Each program has a **seed** number. The same seed always makes the same program, so any failure can be repeated exactly.

## Configuration

### Hardware parameters

| Parameter | Default | Meaning |
|---|---|---|
| `AW` in `imem.sv` | 14 | Instruction memory size: 2^14 bytes = 16 KB |
| `AW` in `dmem.sv` | 14 | Data memory size: 2^14 bytes = 16 KB |

### Run options (run_random.py)

| Option | Default | Meaning |
|---|---|---|
| `--count` | 200 | Number of random programs |
| `--seed` | 1 | Seed of the first program |
| `--rtl` | `rtl` | Folder with the design to test |

## Scenario coverage

### Tests

| Test | Scenario |
|---|---|
| `alu_tb` | All 10 operations, with signed and overflow cases |
| `regfile_tb` | All registers, `x0`, write enable and write timing |
| `immgen_tb` | All five formats, positive and negative |
| `control_tb` | Every instruction type, plus unknown ones |
| `mem_tb` | PC, all access sizes, and neighbouring bytes unchanged |
| `cpu_tb` | A program of calculations |
| `ls_tb` | A program of loads and stores |
| `jump_tb` | A loop, a function call and all six branches |
| `official_tb` | Runs the official `rv32ui` programs |
| `trace_tb` | Runs the random programs |

### Functional coverage

| Group | Bins | What must happen |
|---|---|---|
| Instructions | 37 | Every instruction runs |
| Registers | 96 | Every register is used as rs1, rs2 and rd |
| Branches | 18 | Each one taken, not taken, and with equal inputs |
| Shifts | 12 | Each one by 0 and by 31 |
| Memory | 20 | Each access size at every aligned byte position |
| Sign | 4 | `lb` and `lh` load negative and positive values |
| Special cases | 6 | See the last six rows below |

### Hits (seeds 1 to 1000)

| Event | Hits | Event | Hits |
|---|---|---|---|
| R-type | 20,325 | Load | 9,969 |
| I-type | 62,261 | Store | 25,947 |
| Branch | 28,592 | `jal` | 9,973 |
| `lui` | 36,313 | `jalr` | 9,892 |
| `auipc` | 14,640 | Write to `x0` tried | 2,592 |
| Signed and unsigned compare differ | 1,854 | Load from an address stored earlier | 5,072 |
| `jalr` to an odd address | 4,955 | Branch backward | 6,113 |
| Branch of 2048 bytes or more | 143 | `jal` of 2048 bytes or more | 140 |

## Results

| Metric | Result |
|---|---|
| Self-checking testbenches passed | 8/8 |
| Official tests passed | 42/43 (`fence_i` not supported) |
| Random programs passed | 1,000/1,000 |
| Instructions compared | 217,912 |
| Functional coverage | 193/193 bins |
| Planted bugs caught | 16/16 |

## Project structure

```
rtl/alu.sv            Calculations
rtl/regfile.sv        32 registers
rtl/immgen.sv         Constants from instructions
rtl/control.sv        Control signals
rtl/pc.sv             Program counter
rtl/imem.sv           Instruction memory
rtl/dmem.sv           Data memory
rtl/cpu.sv            Connects the blocks
tb/                   Testbenches and assertions (checks.sv)
verif/model.py        Reference model
verif/gen.py          Random program generator
verif/coverage.py     Functional coverage
verif/run_random.py   Random tests
verif/run_bugs.py     Fault injection
official/             Small setup for the official tests
programs/             Hand-written test programs
run_tests.sh          Runs the 8 testbenches
run_official.sh       Runs the official tests
```

## How to run

Tested on Ubuntu 24.04 with Icarus Verilog 12.0 and RISC-V GCC 13.2.0.

```bash
sudo apt install iverilog python3 gcc-riscv64-unknown-elf
git clone --depth 1 https://github.com/riscv-software-src/riscv-tests.git ~/riscv-tests

bash run_tests.sh                          # 8 testbenches
bash run_official.sh                       # official tests
python3 verif/run_random.py                # 200 random programs
python3 verif/run_random.py --count 1000   # the results above
python3 verif/run_bugs.py                  # fault injection
```

## Limitations and future work

- `fence`, `ecall` and `ebreak` do nothing, and there are no CSRs, traps or interrupts
- The clock must be slow enough for the longest instruction, a load
- Simulation only: not synthesized or run on an FPGA
- Possible next step: a 5-stage pipeline with forwarding and hazard detection
