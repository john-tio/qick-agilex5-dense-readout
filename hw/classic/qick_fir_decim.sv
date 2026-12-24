// Symmetric FIR + decimate-by-DECIM using inferred DSP MACs (standard DSP path).
module qick_fir_decim #(
  parameter int W      = 16,
  parameter int TAPS   = 16,
  parameter int DECIM  = 8
) (
  input  logic                 clk,
  input  logic                 rst_n,
  input  logic                 valid_i,
  input  logic signed [W-1:0]  i_i,
  input  logic signed [W-1:0]  q_i,
  output logic                 valid_o,
  output logic signed [W-1:0]  i_o,
  output logic signed [W-1:0]  q_o
);
  // Simple lowpass coeffs (Q1.15). Replace with designed FIR as needed.
  localparam logic signed [W-1:0] COEFF [0:TAPS-1] = '{
    16'sd100, 16'sd200, 16'sd400, 16'sd700, 16'sd1100, 16'sd1600, 16'sd2000, 16'sd2200,
    16'sd2200, 16'sd2000, 16'sd1600, 16'sd1100, 16'sd700, 16'sd400, 16'sd200, 16'sd100
  };

  logic signed [W-1:0] zi [0:TAPS-1];
  logic signed [W-1:0] zq [0:TAPS-1];
  logic signed [2*W+4:0] acc_i, acc_q;
  logic [$clog2(DECIM)-1:0] dec_cnt;
  logic v_r;

  integer k;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (k = 0; k < TAPS; k++) begin
        zi[k] <= '0;
        zq[k] <= '0;
      end
      dec_cnt <= '0;
      valid_o <= 1'b0;
      i_o     <= '0;
      q_o     <= '0;
      v_r     <= 1'b0;
    end else begin
      valid_o <= 1'b0;
      if (valid_i) begin
        // Shift delay line
        for (k = TAPS-1; k > 0; k--) begin
          zi[k] <= zi[k-1];
          zq[k] <= zq[k-1];
        end
        zi[0] <= i_i;
        zq[0] <= q_i;

        acc_i = '0;
        acc_q = '0;
        for (k = 0; k < TAPS; k++) begin
          acc_i += zi[k] * COEFF[k];
          acc_q += zq[k] * COEFF[k];
        end

        if (dec_cnt == DECIM-1) begin
          dec_cnt <= '0;
          i_o     <= acc_i[2*W-2 -: W];
          q_o     <= acc_q[2*W-2 -: W];
          valid_o <= 1'b1;
        end else begin
          dec_cnt <= dec_cnt + 1'b1;
        end
      end
    end
  end
endmodule
