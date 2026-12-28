module immgen_tb;
  logic [31:0] instr, imm;
  int          errors = 0;

  immgen dut (.instr(instr), .imm(imm));

  task check(input [31:0] t_instr, exp);
    instr = t_instr; #1;
    if (imm !== exp) begin
      errors++;
      $display("FAIL instr=%h got=%h exp=%h", instr, imm, exp);
    end
  endtask

  initial begin
    // I-type
    check(32'h00500093, 32'd5);          // addi x1, x0, 5
    check(32'hFFF00093, 32'hFFFFFFFF);   // addi x1, x0, -1
    check(32'h80000093, 32'hFFFFF800);   // addi x1, x0, -2048
    check(32'h00812283, 32'd8);          // lw   x5, 8(x2)
    check(32'hFFC08067, 32'hFFFFFFFC);   // jalr x0, -4(x1)
    // S-type
    check(32'h00512623, 32'd12);         // sw   x5, 12(x2)
    check(32'hFE512E23, 32'hFFFFFFFC);   // sw   x5, -4(x2)
    // B-type
    check(32'h00208863, 32'd16);         // beq  x1, x2, +16
    check(32'hFE208CE3, 32'hFFFFFFF8);   // beq  x1, x2, -8
    check(32'h002090E3, 32'd2048);       // bne  x1, x2, +2048
    // U-type
    check(32'h123452B7, 32'h12345000);   // lui   x5, 0x12345
    check(32'hFFFFF297, 32'hFFFFF000);   // auipc x5, 0xFFFFF
    // J-type
    check(32'h001000EF, 32'd2048);       // jal  x1, +2048
    check(32'hFFDFF06F, 32'hFFFFFFFC);   // jal  x0, -4
    check(32'h000010EF, 32'd4096);       // jal  x1, +4096
    // R-type: no immediate
    check(32'h002081B3, 32'd0);          // add  x3, x1, x2

    if (errors == 0) $display("ALL IMMGEN TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
