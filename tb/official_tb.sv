module official_tb;
  logic        clk = 0, rst_n = 0;
  logic [31:0] imem_addr, instr;
  logic        dmem_we;
  logic [2:0]  dmem_funct3;
  logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
  logic [31:0] gp;
  int          cycles = 0;
  string       hexfile;

  cpu  dut    (.*);
  imem u_imem (.addr(imem_addr), .instr(instr));
  dmem u_dmem (.clk(clk), .we(dmem_we), .funct3(dmem_funct3),
               .addr(dmem_addr), .wd(dmem_wdata), .rd(dmem_rdata));

  always #5 clk = ~clk;
  assign gp = dut.u_regfile.regs[3];

  initial begin
    if (!$value$plusargs("hex=%s", hexfile)) begin
      $display("FAIL no +hex=<file> given");
      $finish;
    end

    // Load the program into both memories
    for (int i = 0; i < 16384; i++) u_dmem.mem[i] = 8'h00;
    $readmemh(hexfile, u_dmem.mem);
    for (int i = 0; i < 4096; i++)
      u_imem.mem[i] = {u_dmem.mem[4*i+3], u_dmem.mem[4*i+2],
                       u_dmem.mem[4*i+1], u_dmem.mem[4*i]};

    @(negedge clk);
    @(negedge clk) rst_n = 1;

    // Run until ecall (or give up)
    #1;
    while (instr !== 32'h00000073 && cycles < 10000) begin
      @(negedge clk);
      #1 cycles++;
    end

    if (cycles == 10000)   $display("FAIL never finished, pc=%h", imem_addr);
    else if (gp === 32'd1) $display("PASS (%0d instructions)", cycles);
    else                   $display("FAIL at test case %0d", gp >> 1);
    $finish;
  end
endmodule
