// Envelope table for signal_gen (INT16 I/Q per entry). Host preload via port A;
// play engine reads port B.
module qick_env_mem #(
  parameter int DEPTH  = 1024,
  parameter int ADDR_W = $clog2(DEPTH)
) (
  input  logic                 clk,
  // Host write / optional readback
  input  logic                 a_we,
  input  logic [ADDR_W-1:0]    a_addr,
  input  logic signed [15:0]   a_wi,
  input  logic signed [15:0]   a_wq,
  output logic signed [15:0]   a_ri,
  output logic signed [15:0]   a_rq,
  // Play read
  input  logic [ADDR_W-1:0]    b_addr,
  output logic signed [15:0]   b_ri,
  output logic signed [15:0]   b_rq
);
  logic signed [15:0] mem_i [0:DEPTH-1];
  logic signed [15:0] mem_q [0:DEPTH-1];

  integer k;
  initial begin
    for (k = 0; k < DEPTH; k++) begin
      mem_i[k] = 16'sd0;
      mem_q[k] = 16'sd0;
    end
    // Default constant full-scale real envelope at addr 0 for smoke
    mem_i[0] = 16'sd32767;
    mem_q[0] = 16'sd0;
  end

  always_ff @(posedge clk) begin
    if (a_we) begin
      mem_i[a_addr] <= a_wi;
      mem_q[a_addr] <= a_wq;
    end
    a_ri <= mem_i[a_addr];
    a_rq <= mem_q[a_addr];
    b_ri <= mem_i[b_addr];
    b_rq <= mem_q[b_addr];
  end
endmodule
