// Classical QICK-like RX chain: NCO → mixer → FIR/decim → optional avg.
// Streaming bus: one INT16 sample per beat on din; IQ_W result on dout.
module qick_classic_dut (
  input  logic         clk,
  input  logic         rst_n,
  input  logic [31:0]  pinc,
  input  logic [31:0]  poff,
  input  logic [15:0]  avg_len,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [15:0]  in_data,     // real ADC sample
  output logic         out_valid,
  input  logic         out_ready,
  output logic [31:0]  out_data     // {q[15:0], i[15:0]} after FIR, or avg as truncated
);
  logic signed [15:0] cos_w, sin_w;
  logic               nco_v, mix_v, fir_v, avg_v;
  logic signed [15:0] mi, mq, fi, fq;
  logic signed [31:0] ai, aq;

  assign in_ready = 1'b1; // backpressure not required for harness at 1:1

  qick_nco u_nco (
    .clk(clk), .rst_n(rst_n), .enable(in_valid),
    .pinc(pinc), .poff(poff),
    .cos_o(cos_w), .sin_o(sin_w), .valid_o(nco_v)
  );

  qick_complex_mixer u_mix (
    .clk(clk), .rst_n(rst_n),
    .valid_i(in_valid && nco_v), .din($signed(in_data)),
    .cos_i(cos_w), .sin_i(sin_w),
    .valid_o(mix_v), .i_o(mi), .q_o(mq)
  );

  qick_fir_decim #(.DECIM(8)) u_fir (
    .clk(clk), .rst_n(rst_n),
    .valid_i(mix_v), .i_i(mi), .q_i(mq),
    .valid_o(fir_v), .i_o(fi), .q_o(fq)
  );

  qick_avg u_avg (
    .clk(clk), .rst_n(rst_n), .clear(~rst_n),
    .len(avg_len), .valid_i(fir_v), .i_i(fi), .q_i(fq),
    .valid_o(avg_v), .i_o(ai), .q_o(aq)
  );

  // Present FIR IQ continuously; assert out_valid on avg completion for latency mark.
  // For streaming benchmark without avg windowing, expose FIR beats when avg_len==0.
  always_comb begin
    if (avg_len == 16'd0) begin
      out_valid = fir_v;
      out_data  = {fq, fi};
    end else begin
      out_valid = avg_v;
      out_data  = {aq[15:0], ai[15:0]};
    end
  end
endmodule
