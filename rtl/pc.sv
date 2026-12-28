module pc (
  input  logic        clk,
  input  logic        rst_n,      // 0 = go back to address 0
  input  logic [31:0] pc_next,
  output logic [31:0] pc
);
  always_ff @(posedge clk)
    if (!rst_n) pc <= 32'b0;
    else        pc <= pc_next;
endmodule
