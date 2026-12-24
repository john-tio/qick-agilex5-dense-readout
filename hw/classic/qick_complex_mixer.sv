// Real×complex mixer (QICK down_conversion style): din * (cos + j sin).
// Maps to standard Agilex DSP multipliers via inferred *.
module qick_complex_mixer #(
  parameter int W = 16
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    valid_i,
  input  logic signed [W-1:0]     din,
  input  logic signed [W-1:0]     cos_i,
  input  logic signed [W-1:0]     sin_i,
  output logic                    valid_o,
  output logic signed [W-1:0]     i_o,
  output logic signed [W-1:0]     q_o
);
  logic signed [2*W-1:0] pi, pq;
  logic signed [2*W-1:0] pi_r, pq_r;
  logic                  v1, v2;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pi_r <= '0; pq_r <= '0; v1 <= 1'b0; v2 <= 1'b0;
      i_o <= '0; q_o <= '0; valid_o <= 1'b0;
    end else begin
      // Pipeline stage 1: multiply (infer DSP)
      pi  = din * cos_i;
      pq  = din * sin_i;
      pi_r <= pi;
      pq_r <= pq;
      v1   <= valid_i;
      // Pipeline stage 2: round >> (W-1)
      i_o     <= pi_r[2*W-2 -: W];
      q_o     <= pq_r[2*W-2 -: W];
      v2      <= v1;
      valid_o <= v2;
    end
  end
endmodule
