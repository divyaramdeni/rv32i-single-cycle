module alu_tb;
  logic [31:0] a, b, y;
  logic [3:0]  op;
  logic        zero;
  int          errors = 0;

  alu dut (.a(a), .b(b), .op(op), .y(y), .zero(zero));

  task check(input [3:0] t_op, input [31:0] t_a, t_b, exp);
    op = t_op; a = t_a; b = t_b; #1;
    if (y !== exp || zero !== (exp == 0)) begin
      errors++;
      $display("FAIL op=%b a=%h b=%h got=%h exp=%h", op, a, b, y, exp);
    end
  endtask

  initial begin
    check(4'b0000, 32'd5,        32'd7,        32'd12);        // ADD
    check(4'b0000, 32'hFFFFFFFF, 32'd1,        32'd0);         // ADD wraps
    check(4'b1000, 32'd5,        32'd7,        32'hFFFFFFFE);  // SUB
    check(4'b0001, 32'd1,        32'd31,       32'h80000000);  // SLL
    check(4'b0001, 32'd1,        32'd33,       32'd2);         // SLL by 33 = by 1
    check(4'b0010, 32'hFFFFFFFF, 32'd1,        32'd1);         // SLT:  -1 < 1
    check(4'b0011, 32'hFFFFFFFF, 32'd1,        32'd0);         // SLTU: max > 1
    check(4'b0100, 32'hF0F0F0F0, 32'hFFFFFFFF, 32'h0F0F0F0F);  // XOR
    check(4'b0101, 32'h80000000, 32'd4,        32'h08000000);  // SRL
    check(4'b1101, 32'h80000000, 32'd4,        32'hF8000000);  // SRA
    check(4'b0110, 32'h0000FF00, 32'h000000FF, 32'h0000FFFF);  // OR
    check(4'b0111, 32'h0000FF0F, 32'h000000FF, 32'h0000000F);  // AND
    if (errors == 0) $display("ALL ALU TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
