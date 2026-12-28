// Minimal test environment for a CPU without CSRs or traps.
// Each test ends with ecall. gp = 1 means pass; anything else means fail.
#ifndef RISCV_TEST_H
#define RISCV_TEST_H

#define RVTEST_RV32U
#define RVTEST_RV64U
#define TESTNUM gp

#define RVTEST_CODE_BEGIN  .section .text.init; .globl _start; _start: li TESTNUM, 0;
#define RVTEST_CODE_END
#define RVTEST_PASS        li TESTNUM, 1; ecall;
#define RVTEST_FAIL        sll TESTNUM, TESTNUM, 1; or TESTNUM, TESTNUM, 1; ecall;

#define EXTRA_DATA
#define RVTEST_DATA_BEGIN  .align 4;
#define RVTEST_DATA_END

#endif
