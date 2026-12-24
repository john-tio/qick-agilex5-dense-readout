// One polyphase FIR lane (standard DSP inferred MACs). TAPS defaults to 10.
// Pipeline: delay → operand capture → products → pairwise sums → fold → out.
// Pairwise stage breaks prod→ps0 Fmax path (~5-add tree).
module pfb_fir_lane_dsp #(
  parameter int W    = 16,
  parameter int TAPS = 10
) (
  input  logic                      clk,
  input  logic                      rst_n,
  input  logic                      valid_i,
  input  logic signed [W-1:0]       din,
  input  logic signed [TAPS*W-1:0]  coeff_pack,
  output logic                      valid_o,
  output logic signed [W-1:0]       dout
);
  logic signed [W-1:0] z [0:TAPS-1];
  logic signed [W-1:0] c [0:TAPS-1];
  logic signed [W-1:0] za [0:TAPS-1], ca [0:TAPS-1];
  logic signed [2*W-1:0] prod [0:TAPS-1];
  logic signed [2*W:0]   pair [0:4];
  logic signed [2*W+2:0] fold0, fold1;
  logic signed [2*W+3:0] acc;
  logic                  v_z, v_op, v_prod, v_pair, v_fold;
  integer k;

  always_comb begin
    for (k = 0; k < TAPS; k++)
      c[k] = coeff_pack[k*W +: W];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (k = 0; k < TAPS; k++) begin
        z[k]    <= '0;
        za[k]   <= '0;
        ca[k]   <= '0;
        prod[k] <= '0;
      end
      for (k = 0; k < 5; k++) pair[k] <= '0;
      fold0   <= '0;
      fold1   <= '0;
      acc     <= '0;
      v_z     <= 1'b0;
      v_op    <= 1'b0;
      v_prod  <= 1'b0;
      v_pair  <= 1'b0;
      v_fold  <= 1'b0;
      dout    <= '0;
      valid_o <= 1'b0;
    end else begin
      if (valid_i) begin
        for (k = TAPS-1; k > 0; k--) z[k] <= z[k-1];
        z[0] <= din;
      end
      v_z <= valid_i;

      if (v_z) begin
        for (k = 0; k < TAPS; k++) begin
          za[k] <= z[k];
          ca[k] <= c[k];
        end
      end
      v_op <= v_z;

      if (v_op) begin
        for (k = 0; k < TAPS; k++)
          prod[k] <= za[k] * ca[k];
      end
      v_prod <= v_op;

      // Pairwise: 5 pairs (last is prod[8]+prod[9])
      if (v_prod) begin
        pair[0] <= prod[0] + prod[1];
        pair[1] <= prod[2] + prod[3];
        pair[2] <= prod[4] + prod[5];
        pair[3] <= prod[6] + prod[7];
        pair[4] <= prod[8] + prod[9];
      end
      v_pair <= v_prod;

      if (v_pair) begin
        fold0 <= pair[0] + pair[1] + pair[2];
        fold1 <= pair[3] + pair[4];
      end
      v_fold <= v_pair;

      valid_o <= v_fold;
      if (v_fold) begin
        acc = fold0 + fold1;
        dout <= acc[2*W-2 -: W];
      end
    end
  end
endmodule
