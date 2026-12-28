module cpu (
  input  logic        clk,
  input  logic        rst_n,
  output logic [31:0] imem_addr,
  input  logic [31:0] instr,
  output logic        dmem_we,
  output logic [2:0]  dmem_funct3,
  output logic [31:0] dmem_addr,
  output logic [31:0] dmem_wdata,
  input  logic [31:0] dmem_rdata
);
  logic [31:0] pc, pc_next, pc_plus4, pc_target;
  logic        taken;
  logic [31:0] rd1, rd2, imm, alu_a, alu_b, alu_y, result;
  logic        reg_write, mem_write, alu_src_a, alu_src_b;
  logic        branch, jal, jalr, zero;
  logic [1:0]  result_src;
  logic [3:0]  alu_op;

  // 1. Fetch: which instruction?
  assign pc_plus4  = pc + 32'd4;
  assign pc_target = pc + imm;

  // beq/bge/bgeu jump when zero = 1; bne/blt/bltu jump when zero = 0
  assign taken = branch && (zero ^ instr[12] ^ instr[14]);

  assign pc_next = jalr         ? {alu_y[31:1], 1'b0} :
                   jal || taken ? pc_target :
                                  pc_plus4;
  assign imem_addr = pc;

  pc u_pc (.clk(clk), .rst_n(rst_n), .pc_next(pc_next), .pc(pc));

  // 2. Decode: what does it do, and with which values?
  control u_control (
    .opcode(instr[6:0]), .funct3(instr[14:12]), .funct7b5(instr[30]),
    .reg_write(reg_write), .mem_write(mem_write),
    .alu_src_a(alu_src_a), .alu_src_b(alu_src_b),
    .result_src(result_src), .branch(branch),
    .jal(jal), .jalr(jalr), .alu_op(alu_op)
  );

  regfile u_regfile (
    .clk(clk), .we(reg_write && rst_n),
    .rs1(instr[19:15]), .rs2(instr[24:20]), .rd(instr[11:7]),
    .wd(result), .rd1(rd1), .rd2(rd2)
  );

  immgen u_immgen (.instr(instr), .imm(imm));

  // 3. Execute: do the calculation
  assign alu_a = alu_src_a ? pc  : rd1;
  assign alu_b = alu_src_b ? imm : rd2;

  alu u_alu (.a(alu_a), .b(alu_b), .op(alu_op), .y(alu_y), .zero(zero));

  // 4. Write back: what goes into rd?
  // 4. Memory: the ALU has already worked out the address
  assign dmem_we     = mem_write && rst_n;
  assign dmem_funct3 = instr[14:12];
  assign dmem_addr   = alu_y;
  assign dmem_wdata  = rd2;

  // 5. Write back: what goes into rd?
  assign result = (result_src == 2'd1) ? dmem_rdata :
                  (result_src == 2'd2) ? pc_plus4   :   // jal, jalr
                  (result_src == 2'd3) ? imm        :   // lui
                                         alu_y;
endmodule
