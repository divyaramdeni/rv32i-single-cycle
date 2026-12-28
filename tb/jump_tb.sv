module jump_tb;
  logic        clk = 0, rst_n = 0;
  logic [31:0] imem_addr, instr;
  logic        dmem_we;
  logic [2:0]  dmem_funct3;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  int          errors = 0, cycles = 0;

  cpu  dut    (.*);
  imem u_imem (.addr(imem_addr), .instr(instr));
  dmem u_dmem (.clk(clk), .we(dmem_we), .funct3(dmem_funct3),
               .addr(dmem_addr), .wd(dmem_wdata), .rd(dmem_rdata));

  always #5 clk = ~clk;

  task check(input int r, input [31:0] exp);
    if (dut.u_regfile.regs[r] !== exp) begin
      errors++;
      $display("FAIL x%0d = %h (exp %h)", r, dut.u_regfile.regs[r], exp);
    end
  endtask

  initial begin
    $readmemh("programs/jump.hex", u_imem.mem, 0, 25);
    @(negedge clk);
    @(negedge clk) rst_n = 1;

    // Run until the program reaches "jump to myself" (or give up)
    #1;
    while (instr !== 32'h0000006F && cycles < 200) begin
      @(negedge clk);
      #1 cycles++;
    end
    $display("Stopped at pc=%h after %0d instructions", imem_addr, cycles);
    if (cycles == 200) begin
      errors++;
      $display("FAIL program never finished");
    end

    check(2, 32'd55);          // loop: 10 + 9 + ... + 1
    check(3, 32'd110);         // function call: double(55)
    check(1, 32'h00000018);    // return address
    check(4, 32'h12345000);    // lui
    check(5, 32'h0000101C);    // auipc: pc + 0x1000
    check(8, 32'h00000019);    // which branches were NOT taken

    if (errors == 0) $display("ALL JUMP TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
