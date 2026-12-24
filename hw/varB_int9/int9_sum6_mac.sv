// Wrapper around Native Fixed Point DSP in m9x9_sumof6 (INT9 vector) mode.
// Computes sum of six signed 9x9 products: ax*ay + bx*by + ... + fx*fy.
module int9_sum6_mac (
  input  logic               clk,
  input  logic               rst_n,
  input  logic               valid_i,
  input  logic signed [8:0]  ax, ay, bx, by, cx, cy, dx, dy, ex, ey, fx, fy,
  output logic               valid_o,
  output logic signed [31:0] sum_o
);
  logic [63:0] resulta;
  logic [2:0]  vpipe;

  native_int9_sum6 u_dsp (
    .clk     (clk),
    .clr0    (~rst_n),
    .clr1    (~rst_n),
    .ena     (3'b111),
    .ax(ax), .ay(ay),
    .bx(bx), .by(by),
    .cx(cx), .cy(cy),
    .dx(dx), .dy(dy),
    .ex(ex), .ey(ey),
    .fx(fx), .fy(fy),
    .resulta (resulta)
  );

  // Input + output regs enabled in IP → ~2 cycle latency; pad to 3 for margin.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      vpipe  <= '0;
      valid_o <= 1'b0;
      sum_o   <= '0;
    end else begin
      vpipe   <= {vpipe[1:0], valid_i};
      valid_o <= vpipe[2];
      sum_o   <= resulta[31:0];
    end
  end
endmodule
