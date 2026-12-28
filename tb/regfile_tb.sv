module regfile_tb;
  logic        clk = 0;
  logic        we;
  logic [4:0]  rs1, rs2, rd;
  logic [31:0] wd, rd1, rd2;
  int          errors = 0;

  regfile dut (.clk(clk), .we(we), .rs1(rs1), .rs2(rs2),
               .rd(rd), .wd(wd), .rd1(rd1), .rd2(rd2));

  always #5 clk = ~clk;

  task write(input en, input [4:0] r, input [31:0] d);
    @(negedge clk); we = en; rd = r; wd = d;
    @(negedge clk); we = 0;
  endtask

  task check(input [4:0] r1, r2, input [31:0] e1, e2);
    rs1 = r1; rs2 = r2; #1;
    if (rd1 !== e1 || rd2 !== e2) begin
      errors++;
      $display("FAIL x%0d=%h (exp %h)  x%0d=%h (exp %h)",
               r1, rd1, e1, r2, rd2, e2);
    end
  endtask

  initial begin
    we = 0; rs1 = 0; rs2 = 0; rd = 0; wd = 0;

    // 1. Give every register a different value, then read them all
    for (int i = 0; i < 32; i++) write(1, i, 32'hA0000000 + i);
    for (int i = 1; i < 32; i++)
      check(i, 32 - i, 32'hA0000000 + i, 32'hA0000000 + (32 - i));

    // 2. x0 is still 0 on both ports, even though we wrote to it
    check(0, 0, 32'd0, 32'd0);

    // 3. Nothing is written when we = 0
    write(0, 5, 32'hDEADBEEF);
    check(5, 5, 32'hA0000005, 32'hA0000005);

    // 4. New data appears only after the clock edge
    @(negedge clk); we = 1; rd = 7; wd = 32'h12345678;
    check(7, 7, 32'hA0000007, 32'hA0000007);   // before the edge: old
    @(posedge clk); #1;
    check(7, 7, 32'h12345678, 32'h12345678);   // after the edge: new
    we = 0;

    if (errors == 0) $display("ALL REGFILE TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
