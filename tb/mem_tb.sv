module mem_tb;
  logic        clk = 0, rst_n = 0, we = 0;
  logic [31:0] pc_next, pc, instr;
  logic [2:0]  funct3 = 3'b010;
  logic [31:0] addr = 0, wd = 0, rd;
  int          errors = 0;

  localparam B = 3'b000, H = 3'b001, W = 3'b010, BU = 3'b100, HU = 3'b101;

  pc   u_pc   (.clk(clk), .rst_n(rst_n), .pc_next(pc_next), .pc(pc));
  imem u_imem (.addr(pc), .instr(instr));
  dmem u_dmem (.clk(clk), .we(we), .funct3(funct3),
               .addr(addr), .wd(wd), .rd(rd));

  assign pc_next = pc + 32'd4;
  always #5 clk = ~clk;

  task check(input [31:0] got, exp, input int id);
    if (got !== exp) begin
      errors++;
      $display("FAIL check %0d: got=%h exp=%h", id, got, exp);
    end
  endtask

  task store(input [2:0] f3, input [31:0] a, d);
    @(negedge clk); we = 1; funct3 = f3; addr = a; wd = d;
    @(negedge clk); we = 0;
  endtask

  task load(input [2:0] f3, input [31:0] a, exp, input int id);
    funct3 = f3; addr = a; #1;
    check(rd, exp, id);
  endtask

  initial begin
    // PC and instruction memory
    u_imem.mem[0] = 32'h00500093;
    u_imem.mem[1] = 32'h00700113;
    u_imem.mem[2] = 32'h002081B3;
    @(negedge clk); check(pc, 32'd0, 1); check(instr, 32'h00500093, 2);
    rst_n = 1;
    @(negedge clk); check(pc, 32'd4, 3); check(instr, 32'h00700113, 4);
    @(negedge clk); check(pc, 32'd8, 5); check(instr, 32'h002081B3, 6);

    // Store a word, then read it in every size
    store(W, 32'h100, 32'h8899AABB);
    load(W,  32'h100, 32'h8899AABB, 10);
    load(BU, 32'h100, 32'h000000BB, 11);   // lowest byte comes first
    load(BU, 32'h103, 32'h00000088, 12);
    load(B,  32'h100, 32'hFFFFFFBB, 13);   // sign-extended
    load(H,  32'h100, 32'hFFFFAABB, 14);
    load(HU, 32'h102, 32'h00008899, 15);

    // Positive values stay positive
    store(W, 32'h104, 32'h00007F12);
    load(B,  32'h105, 32'h0000007F, 20);
    load(H,  32'h104, 32'h00007F12, 21);

    // Small stores must leave the neighbouring bytes alone
    store(B, 32'h101, 32'hFFFFFF11);
    load(W,  32'h100, 32'h889911BB, 30);
    store(H, 32'h102, 32'hFFFF2233);
    load(W,  32'h100, 32'h223311BB, 31);

    // Nothing is written when we = 0
    @(negedge clk); funct3 = W; addr = 32'h100; wd = 32'hDEADBEEF;
    @(negedge clk);
    load(W,  32'h100, 32'h223311BB, 40);

    if (errors == 0) $display("ALL MEMORY TESTS PASSED");
    else             $display("%0d TESTS FAILED", errors);
    $finish;
  end
endmodule
