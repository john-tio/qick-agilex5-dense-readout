// Complex × complex mixer, real part only (QICK axis_signal_gen style):
//   Re = (ai*cos - aq*sin) >> (W-1)
// Distinct from qick_complex_mixer (real × complex RX DDC).
module qick_cmult_re #(
  parameter int W = 16
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    valid_i,
  input  logic signed [W-1:0]     ai,
  input  logic signed [W-1:0]     aq,
  input  logic signed [W-1:0]     cos_i,
  input  logic signed [W-1:0]     sin_i,
  output logic                    valid_o,
  output logic signed [W-1:0]     re_o
);
  logic signed [2*W-1:0] p_ac, p_qs;
  logic signed [2*W-1:0] p_ac_r, p_qs_r;
  logic signed [2*W-1:0] diff;
  logic                  v1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      p_ac_r  <= '0;
      p_qs_r  <= '0;
      v1      <= 1'b0;
      re_o    <= '0;
      valid_o <= 1'b0;
    end else begin
      p_ac   = ai * cos_i;
      p_qs   = aq * sin_i;
      p_ac_r <= p_ac;
      p_qs_r <= p_qs;
      v1     <= valid_i;
      diff    = p_ac_r - p_qs_r;
      re_o    <= diff[2*W-2 -: W]; // >> (W-1), same slice as RX mixer
      valid_o <= v1;
    end
  end
endmodule
