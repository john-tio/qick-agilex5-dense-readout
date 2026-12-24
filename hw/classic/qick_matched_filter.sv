// Complex matched filter: 4 real multiplies per cycle (QICK weighted buffer style).
module qick_matched_filter #(
  parameter int W = 16,
  parameter int N = 10  // address bits for weight BRAM
) (
  input  logic                 clk,
  input  logic                 rst_n,
  input  logic                 valid_i,
  input  logic signed [W-1:0]  din_i,
  input  logic signed [W-1:0]  din_q,
  input  logic signed [W-1:0]  w_i,
  input  logic signed [W-1:0]  w_q,
  output logic                 valid_o,
  output logic signed [W-1:0]  dout_i,
  output logic signed [W-1:0]  dout_q
);
  // (I+jQ)*(Wi-jWq) = (I*Wi + Q*Wq) + j(Q*Wi - I*Wq)
  logic signed [2*W-1:0] ac, bd, ad, bc;
  logic signed [2*W:0]   yi, yq;
  logic                  v1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ac <= '0; bd <= '0; ad <= '0; bc <= '0; v1 <= 1'b0;
      dout_i <= '0; dout_q <= '0; valid_o <= 1'b0;
    end else begin
      ac <= din_i * w_i;
      bd <= din_q * w_q;
      ad <= din_i * w_q;
      bc <= din_q * w_i;
      v1 <= valid_i;
      yi = ac + bd;
      yq = bc - ad;
      dout_i  <= yi[2*W-2 -: W];
      dout_q  <= yq[2*W-2 -: W];
      valid_o <= v1;
    end
  end
endmodule
