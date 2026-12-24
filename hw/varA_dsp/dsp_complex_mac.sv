// Complex MAC: (ar+j ai)*(br+j bi) + (cr+j ci) using inferred DSP multipliers.
// Input capture regs + product regs + sum regs (3-stage) for Fmax / DSP packing.
module dsp_complex_mac #(
  parameter int W = 16
) (
  input  logic                 clk,
  input  logic                 rst_n,
  input  logic                 valid_i,
  input  logic signed [W-1:0]  ar, ai, br, bi, cr, ci,
  output logic                 valid_o,
  output logic signed [W-1:0]  yr, yi
);
  logic signed [W-1:0]   ar_r, ai_r, br_r, bi_r, cr_r, ci_r;
  logic signed [2*W-1:0] p_ac, p_bd, p_ad, p_bc;
  logic signed [2*W:0]   sum_r, sum_i;
  logic                  v0, v1, v2;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_r <= '0; ai_r <= '0; br_r <= '0; bi_r <= '0; cr_r <= '0; ci_r <= '0;
      p_ac <= '0; p_bd <= '0; p_ad <= '0; p_bc <= '0;
      sum_r <= '0; sum_i <= '0;
      v0 <= 1'b0; v1 <= 1'b0; v2 <= 1'b0; valid_o <= 1'b0;
      yr <= '0; yi <= '0;
    end else begin
      // Stage 0: capture DSP operands
      if (valid_i) begin
        ar_r <= ar; ai_r <= ai; br_r <= br; bi_r <= bi;
        cr_r <= cr; ci_r <= ci;
      end
      v0 <= valid_i;

      // Stage 1: products
      p_ac <= ar_r * br_r;
      p_bd <= ai_r * bi_r;
      p_ad <= ar_r * bi_r;
      p_bc <= ai_r * br_r;
      v1   <= v0;

      // Stage 2: sum + truncate
      sum_r <= (p_ac - p_bd) + {{(W+1){cr_r[W-1]}}, cr_r};
      sum_i <= (p_ad + p_bc) + {{(W+1){ci_r[W-1]}}, ci_r};
      v2    <= v1;

      yr      <= sum_r[2*W-2 -: W];
      yi      <= sum_i[2*W-2 -: W];
      valid_o <= v2;
    end
  end
endmodule
