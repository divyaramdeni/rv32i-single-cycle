module dmem #(
  parameter int AW = 14           // 2^14 bytes = 16 KB
) (
  input  logic        clk,
  input  logic        we,
  input  logic [2:0]  funct3,     // size and sign of the access
  input  logic [31:0] addr,
  input  logic [31:0] wd,
  output logic [31:0] rd
);
  logic [7:0] mem [0:(1 << AW) - 1];   // one entry per byte

  logic [AW-1:0] a;
  logic [7:0]    b0, b1, b2, b3;

  assign a  = addr[AW-1:0];
  assign b0 = mem[a];                  // lowest address = lowest byte
  assign b1 = mem[a + 2'd1];
  assign b2 = mem[a + 2'd2];
  assign b3 = mem[a + 2'd3];

  // Loads: read immediately
  logic sign_b, sign_h;
  assign sign_b = b0[7];
  assign sign_h = b1[7];

  always_comb begin
    case (funct3)
      3'b000:  rd = {{24{sign_b}}, b0};       // lb
      3'b001:  rd = {{16{sign_h}}, b1, b0};   // lh
      3'b100:  rd = {24'b0, b0};              // lbu
      3'b101:  rd = {16'b0, b1, b0};          // lhu
      default: rd = {b3, b2, b1, b0};         // lw
    endcase
  end

  // Stores: write on the clock edge
  always_ff @(posedge clk)
    if (we) begin
      mem[a] <= wd[7:0];                      // sb, sh, sw
      if (funct3 != 3'b000)
        mem[a + 2'd1] <= wd[15:8];            // sh, sw
      if (funct3 == 3'b010) begin
        mem[a + 2'd2] <= wd[23:16];           // sw only
        mem[a + 2'd3] <= wd[31:24];
      end
    end
endmodule
