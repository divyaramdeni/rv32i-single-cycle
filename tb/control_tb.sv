module control_tb;
  logic [6:0] opcode;
  logic [2:0] funct3;
  logic       funct7b5;
  logic       reg_write, mem_write, alu_src_a, alu_src_b, branch, jal, jalr;
  logic [1:0] result_src;
  logic [3:0] alu_op;
  int         errors = 0;

  control dut (.*);

  // All outputs side by side, so one compare checks everything
  logic [12:0] got;
  assign got = {reg_write, mem_write, alu_src_a, alu_src_b,
                result_src, branch, jal, jalr, alu_op};

  task check(input [6:0] op, input [2:0] f3, input f7, input [12:0] exp);
    opcode = op; funct3 = f3; funct7b5 = f7; #1;
    if (got !== exp) begin
      errors++;
      $display("FAIL opcode=%b funct3=%b bit30=%b got=%b exp=%b",
               op, f3, f7, got, exp);
    end
  endtask

  initial begin
    // Expected order: rw_mw_a_b_result_br_jal_jalr_aluop

    // R-type: every operation
    check(7'b0110011, 3'b000, 0, 13'b1_0_0_0_00_0_0_0_0000);  // add
    check(7'b0110011, 3'b000, 1, 13'b1_0_0_0_00_0_0_0_1000);  // sub
    check(7'b0110011, 3'b001, 0, 13'b1_0_0_0_00_0_0_0_0001);  // sll
    check(7'b0110011, 3'b010, 0, 13'b1_0_0_0_00_0_0_0_0010);  // slt
    check(7'b0110011, 3'b011, 0, 13'b1_0_0_0_00_0_0_0_0011);  // sltu
    check(7'b0110011, 3'b100, 0, 13'b1_0_0_0_00_0_0_0_0100);  // xor
    check(7'b0110011, 3'b101, 0, 13'b1_0_0_0_00_0_0_0_0101);  // srl
    check(7'b0110011, 3'b101, 1, 13'b1_0_0_0_00_0_0_0_1101);  // sra
    check(7'b0110011, 3'b110, 0, 13'b1_0_0_0_00_0_0_0_0110);  // or
    check(7'b0110011, 3'b111, 0, 13'b1_0_0_0_00_0_0_0_0111);  // and

    // I-type ALU
    check(7'b0010011, 3'b000, 0, 13'b1_0_0_1_00_0_0_0_0000);  // addi, positive
    check(7'b0010011, 3'b000, 1, 13'b1_0_0_1_00_0_0_0_0000);  // addi, negative
    check(7'b0010011, 3'b111, 1, 13'b1_0_0_1_00_0_0_0_0111);  // andi, negative
    check(7'b0010011, 3'b001, 0, 13'b1_0_0_1_00_0_0_0_0001);  // slli
    check(7'b0010011, 3'b101, 0, 13'b1_0_0_1_00_0_0_0_0101);  // srli
    check(7'b0010011, 3'b101, 1, 13'b1_0_0_1_00_0_0_0_1101);  // srai

    // Memory
    check(7'b0000011, 3'b010, 0, 13'b1_0_0_1_01_0_0_0_0000);  // lw
    check(7'b0000011, 3'b100, 1, 13'b1_0_0_1_01_0_0_0_0000);  // lbu
    check(7'b0100011, 3'b010, 0, 13'b0_1_0_1_00_0_0_0_0000);  // sw
    check(7'b0100011, 3'b000, 1, 13'b0_1_0_1_00_0_0_0_0000);  // sb

    // Branches
    check(7'b1100011, 3'b000, 0, 13'b0_0_0_0_00_1_0_0_1000);  // beq
    check(7'b1100011, 3'b001, 0, 13'b0_0_0_0_00_1_0_0_1000);  // bne
    check(7'b1100011, 3'b100, 0, 13'b0_0_0_0_00_1_0_0_0010);  // blt
    check(7'b1100011, 3'b101, 0, 13'b0_0_0_0_00_1_0_0_0010);  // bge
    check(7'b1100011, 3'b110, 0, 13'b0_0_0_0_00_1_0_0_0011);  // bltu
    check(7'b1100011, 3'b111, 0, 13'b0_0_0_0_00_1_0_0_0011);  // bgeu

    // Jumps and upper immediates
    check(7'b1101111, 3'b000, 0, 13'b1_0_0_0_10_0_1_0_0000);  // jal
    check(7'b1100111, 3'b000, 0, 13'b1_0_0_1_10_0_0_1_0000);  // jalr
    check(7'b0110111, 3'b000, 0, 13'b1_0_0_0_11_0_0_0_0000);  // lui
    check(7'b0010111, 3'b000, 0, 13'b1_0_1_1_00_0_0_0_0000);  // auipc

    // These must change nothing
    check(7'b0001111, 3'b000, 0, 13'b0);                      // fence
    check(7'b1110011, 3'b000, 0, 13'b0);                      // ecall
    check(7'b1111111, 3'b111, 1, 13'b0);                      // unknown

    if (errors == 0) $display("ALL CONTROL TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
