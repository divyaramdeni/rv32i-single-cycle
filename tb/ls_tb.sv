module ls_tb;
  logic        clk = 0, rst_n = 0;
  logic [31:0] imem_addr, instr;
  logic        dmem_we;
  logic [2:0]  dmem_funct3;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  int          errors = 0;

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
    $readmemh("programs/mem.hex", u_imem.mem, 0, 15);
    @(negedge clk);
    @(negedge clk) rst_n = 1;

    // Run 16 instructions, printing each one
    repeat (16) begin
      #1;
      if (dmem_we)
        $display("pc=%h instr=%h  mem[%h] <= %h",
                 imem_addr, instr, dmem_addr, dmem_wdata);
      else
        $display("pc=%h instr=%h  x%0d <= %h",
                 imem_addr, instr, instr[11:7], dut.result);
      @(negedge clk);
    end

    check(3,  32'hFFFFFFFE);   // lw
    check(4,  32'hFFFFFFFE);   // lb,  sign-extended
    check(5,  32'h000000FE);   // lbu, zero-extended
    check(6,  32'hFFFFFFFE);   // lh,  sign-extended
    check(7,  32'h0000FFFE);   // lhu, zero-extended
    check(9,  32'hFFFF55FE);   // sb changed only byte 1
    check(10, 32'h005555FE);   // sh changed only bytes 2 and 3
    check(11, 32'h005555FE);   // negative offset
    check(12, 32'h00555653);   // loaded value used straight away

    if (errors == 0) $display("ALL LOAD/STORE TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
