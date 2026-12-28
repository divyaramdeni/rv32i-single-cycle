module imem #(
  parameter int AW = 14           // 2^14 bytes = 16 KB
) (
  input  logic [31:0] addr,
  output logic [31:0] instr
);
  logic [31:0] mem [0:(1 << (AW-2)) - 1];

  // One instruction is 4 bytes, so drop the lowest 2 address bits
  assign instr = mem[addr[AW-1:2]];
endmodule
