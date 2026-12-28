module control (
  input  logic [6:0] opcode,
  input  logic [2:0] funct3,
  input  logic       funct7b5,    // instr[30]
  output logic       reg_write,   // 1 = write rd
  output logic       mem_write,   // 1 = write data memory
  output logic       alu_src_a,   // 0 = rs1, 1 = PC
  output logic       alu_src_b,   // 0 = rs2, 1 = immediate
  output logic [1:0] result_src,  // 0 = ALU, 1 = memory, 2 = PC+4, 3 = immediate
  output logic       branch,      // conditional branch
  output logic       jal,
  output logic       jalr,
  output logic [3:0] alu_op
);
  localparam ADD = 4'b0000, SUB = 4'b1000, SLT = 4'b0010, SLTU = 4'b0011;

  always_comb begin
    // Safe defaults: change nothing
    reg_write  = 0;
    mem_write  = 0;
    alu_src_a  = 0;
    alu_src_b  = 0;
    result_src = 2'd0;
    branch     = 0;
    jal        = 0;
    jalr       = 0;
    alu_op     = ADD;

    case (opcode)
      7'b0110011: begin                       // R-type
        reg_write = 1;
        alu_op    = {funct7b5, funct3};
      end
      7'b0010011: begin                       // I-type ALU
        reg_write = 1;
        alu_src_b = 1;
        // Only srli/srai use instr[30]; for addi it is part of the constant
        alu_op    = {funct7b5 && (funct3 == 3'b101), funct3};
      end
      7'b0000011: begin                       // loads
        reg_write  = 1;
        alu_src_b  = 1;
        result_src = 2'd1;
      end
      7'b0100011: begin                       // stores
        mem_write = 1;
        alu_src_b = 1;
      end
      7'b1100011: begin                       // branches
        branch = 1;
        case (funct3)
          3'b100, 3'b101: alu_op = SLT;       // blt, bge
          3'b110, 3'b111: alu_op = SLTU;      // bltu, bgeu
          default:        alu_op = SUB;       // beq, bne
        endcase
      end
      7'b1101111: begin                       // jal
        reg_write  = 1;
        jal        = 1;
        result_src = 2'd2;
      end
      7'b1100111: begin                       // jalr
        reg_write  = 1;
        jalr       = 1;
        alu_src_b  = 1;
        result_src = 2'd2;
      end
      7'b0110111: begin                       // lui
        reg_write  = 1;
        result_src = 2'd3;
      end
      7'b0010111: begin                       // auipc
        reg_write = 1;
        alu_src_a = 1;
        alu_src_b = 1;
      end
      default: ;                              // fence, ecall, unknown: do nothing
    endcase
  end
endmodule
