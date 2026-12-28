module immgen (
  input  logic [31:0] instr,
  output logic [31:0] imm
);
  logic [6:0]  opcode;
  logic [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;

  assign opcode = instr[6:0];

  // Build all five formats; instr[31] is always the sign bit
  assign imm_i = {{20{instr[31]}}, instr[31:20]};
  assign imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
  assign imm_b = {{19{instr[31]}}, instr[31], instr[7],
                  instr[30:25], instr[11:8], 1'b0};
  assign imm_u = {instr[31:12], 12'b0};
  assign imm_j = {{11{instr[31]}}, instr[31], instr[19:12],
                  instr[20], instr[30:21], 1'b0};

  // Pick the one this instruction uses
  always_comb begin
    case (opcode)
      7'b0010011,                    // addi, andi, slli ...
      7'b0000011,                    // loads
      7'b1100111: imm = imm_i;       // jalr
      7'b0100011: imm = imm_s;       // stores
      7'b1100011: imm = imm_b;       // branches
      7'b0110111,                    // lui
      7'b0010111: imm = imm_u;       // auipc
      7'b1101111: imm = imm_j;       // jal
      default:    imm = 32'b0;       // R-type has no immediate
    endcase
  end
endmodule
