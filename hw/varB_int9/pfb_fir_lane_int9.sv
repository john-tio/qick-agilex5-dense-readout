// 10-tap FIR using two m9x9_sumof6 blocks (6 + 4 taps). Samples/coeffs INT9.
module pfb_fir_lane_int9 (
  input  logic                clk,
  input  logic                rst_n,
  input  logic                valid_i,
  input  logic signed [15:0]  din,
  input  logic signed [89:0]  coeff9_pack, // 10 x INT9
  output logic                valid_o,
  output logic signed [15:0]  dout
);
  logic signed [8:0] c [0:9];
  logic signed [8:0] z [0:9];
  logic signed [31:0] s0, s1;
  logic               v0, v1;

  always_comb begin
    for (int i = 0; i < 10; i++)
      c[i] = coeff9_pack[i*9 +: 9];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < 10; i++) z[i] <= '0;
    end else if (valid_i) begin
      for (int i = 9; i > 0; i--) z[i] <= z[i-1];
      // Quantize INT16 → INT9 (arithmetic shift keep sign)
      z[0] <= din[15:7];
    end
  end

  // Block 0: taps 0..5
  int9_sum6_mac u_mac0 (
    .clk(clk), .rst_n(rst_n), .valid_i(valid_i),
    .ax(z[0]), .ay(c[0]),
    .bx(z[1]), .by(c[1]),
    .cx(z[2]), .cy(c[2]),
    .dx(z[3]), .dy(c[3]),
    .ex(z[4]), .ey(c[4]),
    .fx(z[5]), .fy(c[5]),
    .valid_o(v0), .sum_o(s0)
  );

  // Block 1: taps 6..9 (+ two zero products)
  int9_sum6_mac u_mac1 (
    .clk(clk), .rst_n(rst_n), .valid_i(valid_i),
    .ax(z[6]), .ay(c[6]),
    .bx(z[7]), .by(c[7]),
    .cx(z[8]), .cy(c[8]),
    .dx(z[9]), .dy(c[9]),
    .ex(9'sd0), .ey(9'sd0),
    .fx(9'sd0), .fy(9'sd0),
    .valid_o(v1), .sum_o(s1)
  );

  // Full-scale INT9 coeffs (round(A*255/1400)) make |s0+s1| ~46× VarA's
  // acc[30:15] for the same tone. ASR by 5 renormalizes into INT16 headroom
  // so FFT/MF see A-like levels (LS scale-norm then isolates packing error).
  localparam int OUT_SHR = 5;
  logic signed [31:0] acc_sum;
  assign acc_sum = s0 + s1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      dout    <= '0;
      valid_o <= 1'b0;
    end else begin
      valid_o <= v0 & v1;
      dout    <= acc_sum >>> OUT_SHR;
    end
  end
endmodule
