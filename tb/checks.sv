// Rules that must hold on every clock cycle, whatever the program does.
module checks (
  input logic        clk, rst_n,
  input logic [31:0] pc, pc_next, instr, rd1, rd2, result,
  input logic        reg_write, mem_write, branch, jal, jalr, taken
);
  logic [4:0] rs1, rs2;
  assign rs1 = instr[19:15];
  assign rs2 = instr[24:20];

  always @(posedge clk)
    if (rst_n) begin
      assert (pc[1:0] == 2'b00)
        else $display("T ASSERT pc is not a multiple of 4");
      assert (^instr !== 1'bx)
        else $display("T ASSERT instruction is unknown");
      assert (!(reg_write && mem_write))
        else $display("T ASSERT writes a register and memory together");
      assert (branch + jal + jalr <= 2'd1)
        else $display("T ASSERT more than one kind of jump");
      assert (rs1 != 5'd0 || rd1 === 32'd0)
        else $display("T ASSERT x0 is not 0 on read port 1");
      assert (rs2 != 5'd0 || rd2 === 32'd0)
        else $display("T ASSERT x0 is not 0 on read port 2");
      assert (jal || jalr || taken || pc_next === pc + 32'd4)
        else $display("T ASSERT no jump, but next pc is not pc + 4");
      assert (!reg_write || ^result !== 1'bx)
        else $display("T ASSERT unknown value written to a register");
    end
endmodule
