`timescale 1ns/1ps
// Smoke test: stream a few beats into varA and varC DUTs.
module tb_pfb_fft_mac;
  logic clk, rst_n;
  logic in_valid_a, in_ready_a, out_valid_a, out_ready_a;
  logic in_valid_c, in_ready_c, out_valid_c, out_ready_c;
  logic [255:0] in_data, out_a, out_c;
  int beats, outs_a, outs_c;

  initial clk = 0;
  always #1.666 clk = ~clk; // ~300 MHz

  logic signed [10*16-1:0] mf_wi = '0, mf_wq = '0;

  pfb_fft_mac_dsp u_a (
    .clk(clk), .rst_n(rst_n),
    .mf_wi16_pack(mf_wi), .mf_wq16_pack(mf_wq),
    .ddc_enable(1'b0), .ddc_pinc(32'h0), .ddc_poff(32'h0),
    .avg_bypass(1'b0),
    .in_valid(in_valid_a), .in_ready(in_ready_a), .in_data(in_data),
    .out_valid(out_valid_a), .out_ready(out_ready_a), .out_data(out_a)
  );

  pfb_fft_mac_tensor #(.USE_NATIVE_IP(0)) u_c (
    .clk(clk), .rst_n(rst_n),
    .mf_wi16_pack(mf_wi), .mf_wq16_pack(mf_wq), .mf_load_pulse(1'b0),
    .ddc_enable(1'b0), .ddc_pinc(32'h0), .ddc_poff(32'h0),
    .avg_bypass(1'b0),
    .in_valid(in_valid_c), .in_ready(in_ready_c), .in_data(in_data),
    .out_valid(out_valid_c), .out_ready(out_ready_c), .out_data(out_c)
  );

  assign out_ready_a = 1'b1;
  assign out_ready_c = 1'b1;

  initial begin
    rst_n = 0;
    in_valid_a = 0;
    in_valid_c = 0;
    in_data = '0;
    beats = 0; outs_a = 0; outs_c = 0;
    repeat (10) @(posedge clk);
    rst_n = 1;
    repeat (5) @(posedge clk);

    for (int i = 0; i < 32; i++) begin
      @(posedge clk);
      in_data = {8{32'(i * 16'sd100)}};
      in_valid_a = 1;
      in_valid_c = 1;
      beats++;
      while (!(in_ready_a && in_ready_c)) @(posedge clk);
    end
    @(posedge clk);
    in_valid_a = 0;
    in_valid_c = 0;

    repeat (100) begin
      @(posedge clk);
      if (out_valid_a) outs_a++;
      if (out_valid_c) outs_c++;
    end

    $display("TB done: beats=%0d outs_a=%0d outs_c=%0d", beats, outs_a, outs_c);
    if (outs_a == 0 || outs_c == 0) begin
      $display("FAIL: expected outputs from both DUTs");
      $finish(1);
    end
    $display("PASS");
    $finish(0);
  end
endmodule
