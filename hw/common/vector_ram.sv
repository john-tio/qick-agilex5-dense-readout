// Simple dual-port RAM for test vectors / results (infer M20K).
module vector_ram #(
  parameter int DATA_W = 256,
  parameter int DEPTH  = 4096,
  parameter int ADDR_W = $clog2(DEPTH)
) (
  input  logic               clk,
  // Port A: host load / capture
  input  logic               a_we,
  input  logic [ADDR_W-1:0]  a_addr,
  input  logic [DATA_W-1:0]  a_wdata,
  output logic [DATA_W-1:0]  a_rdata,
  // Port B: streaming engine
  input  logic               b_we,
  input  logic [ADDR_W-1:0]  b_addr,
  input  logic [DATA_W-1:0]  b_wdata,
  output logic [DATA_W-1:0]  b_rdata
);
  logic [DATA_W-1:0] mem [0:DEPTH-1];

  always_ff @(posedge clk) begin
    if (a_we) mem[a_addr] <= a_wdata;
    a_rdata <= mem[a_addr];
  end

  always_ff @(posedge clk) begin
    if (b_we) mem[b_addr] <= b_wdata;
    b_rdata <= mem[b_addr];
  end
endmodule
