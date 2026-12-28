module trace_tb;
  logic        clk = 0, rst_n = 0;
  logic [31:0] imem_addr, instr;
  logic        dmem_we;
  logic [2:0]  dmem_funct3;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  int          cycles = 0;
  string       hexfile;

  cpu  dut    (.*);
  imem u_imem (.addr(imem_addr), .instr(instr));
  dmem u_dmem (.clk(clk), .we(dmem_we), .funct3(dmem_funct3),
               .addr(dmem_addr), .wd(dmem_wdata), .rd(dmem_rdata));
  checks u_checks (
    .clk(clk), .rst_n(rst_n), .pc(dut.pc), .pc_next(dut.pc_next),
    .instr(instr), .rd1(dut.rd1), .rd2(dut.rd2), .result(dut.result),
    .reg_write(dut.reg_write), .mem_write(dut.mem_write),
    .branch(dut.branch), .jal(dut.jal), .jalr(dut.jalr), .taken(dut.taken)
  );

  always #5 clk = ~clk;

  // Print one line for each instruction: what did it change?
  task trace;
    $write("T %h %h", imem_addr, instr);
    if (dut.reg_write && instr[11:7] != 0)
      $write(" x%0d=%h", instr[11:7], dut.result);
    if (dmem_we)
      case (dmem_funct3)
        3'b000:  $write(" mem1[%h]=%h", dmem_addr, dmem_wdata & 32'hFF);
        3'b001:  $write(" mem2[%h]=%h", dmem_addr, dmem_wdata & 32'hFFFF);
        default: $write(" mem4[%h]=%h", dmem_addr, dmem_wdata);
      endcase
    $write("\n");
  endtask

  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) $finish;
    for (int i = 0; i < 16384; i++) u_dmem.mem[i] = 8'h00;
    $readmemh(hexfile, u_imem.mem);

    @(negedge clk);
    @(negedge clk) rst_n = 1;
    #1;
    while (instr !== 32'h00000073 && cycles < 20000) begin
      trace();
      @(negedge clk);
      #1 cycles++;
    end
    $finish;
  end
endmodule
