module cpu_tb;
  logic        clk = 0, rst_n = 0;
  logic [31:0] imem_addr, instr;
  int          errors = 0;

  cpu  dut    (.clk(clk), .rst_n(rst_n), .imem_addr(imem_addr), .instr(instr));
  imem u_imem (.addr(imem_addr), .instr(instr));

  always #5 clk = ~clk;

  task check(input int r, input [31:0] exp);
    if (dut.u_regfile.regs[r] !== exp) begin
      errors++;
      $display("FAIL x%0d = %h (exp %h)", r, dut.u_regfile.regs[r], exp);
    end
  endtask

  initial begin
    $readmemh("programs/alu.hex", u_imem.mem, 0, 14);
    @(negedge clk);
    @(negedge clk) rst_n = 1;

    // Run 15 instructions, printing each one
    repeat (15) begin
      #1 $display("pc=%h instr=%h  x%0d <= %h",
                  imem_addr, instr, instr[11:7], dut.result);
      @(negedge clk);
    end

    check(1,  32'd5);
    check(2,  32'd7);
    check(3,  32'd12);         // 5 + 7
    check(4,  32'hFFFFFFFE);   // 5 - 7 = -2
    check(5,  32'd1);          // -2 < 5, signed
    check(6,  32'd0);          // but not unsigned
    check(7,  32'hFFFFFFFF);   // -2 >>> 1 = -1
    check(8,  32'd15);
    check(9,  32'd80);         // 5 << 4
    check(10, 32'hFFFFFFF3);   // not 12
    check(11, 32'd4);          // 12 & 7
    check(12, 32'd7);          // 5 | 7
    check(13, 32'd7);          // 12 - 5
    check(14, 32'd0);          // x0 stayed 0

    if (errors == 0) $display("ALL CPU TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
