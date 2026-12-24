// Integrate I/Q over LEN samples (axis_avg_buffer style).
module qick_avg #(
  parameter int W = 16
) (
  input  logic                 clk,
  input  logic                 rst_n,
  input  logic                 clear,
  input  logic [15:0]          len,
  input  logic                 valid_i,
  input  logic signed [W-1:0]  i_i,
  input  logic signed [W-1:0]  q_i,
  output logic                 valid_o,
  output logic signed [31:0]   i_o,
  output logic signed [31:0]   q_o
);
  logic signed [31:0] acc_i, acc_q;
  logic [15:0]        cnt;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      acc_i <= '0; acc_q <= '0; cnt <= '0; valid_o <= 1'b0;
      i_o <= '0; q_o <= '0;
    end else if (clear) begin
      acc_i <= '0; acc_q <= '0; cnt <= '0; valid_o <= 1'b0;
    end else begin
      valid_o <= 1'b0;
      if (valid_i) begin
        if (cnt == 0) begin
          acc_i <= i_i;
          acc_q <= q_i;
          cnt   <= 16'd1;
        end else if (cnt >= len) begin
          i_o     <= acc_i + i_i;
          q_o     <= acc_q + q_i;
          valid_o <= 1'b1;
          acc_i   <= '0;
          acc_q   <= '0;
          cnt     <= '0;
        end else begin
          acc_i <= acc_i + i_i;
          acc_q <= acc_q + q_i;
          cnt   <= cnt + 1'b1;
        end
      end
    end
  end
endmodule
