module regfile (
  input  logic        clk,
  input  logic        we,         // write enable
  input  logic [4:0]  rs1, rs2,   // registers to read
  input  logic [4:0]  rd,         // register to write
  input  logic [31:0] wd,         // data to write
  output logic [31:0] rd1, rd2    // data read out
);
  logic [31:0] regs [0:31];

  // Write on the clock edge, but never to x0
  always_ff @(posedge clk)
    if (we && rd != 5'd0) regs[rd] <= wd;

  // Read immediately (no clock); x0 always gives 0
  assign rd1 = (rs1 == 5'd0) ? 32'b0 : regs[rs1];
  assign rd2 = (rs2 == 5'd0) ? 32'b0 : regs[rs2];
endmodule
