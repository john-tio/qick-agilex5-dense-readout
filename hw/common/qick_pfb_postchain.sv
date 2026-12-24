// Shared post-FIR QICK chain (standard DSP): skid -> SSR FFT 8x64 -> 4-ch DDS.
// Weighted matched filter + avg-hold are variant-owned (packing comparison).
module qick_pfb_postchain (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         fir_valid,
  output logic         fir_ready,
  input  logic [255:0] fir_data,
  output logic         dds_valid,
  input  logic         dds_ready,
  output logic [255:0] dds_data
);
  logic         s_ov, s_or, f_ov, f_or;
  logic [255:0] s_od, f_od;

  logic [2:0]  ch_sel  [0:3];
  logic [31:0] ch_pinc [0:3];
  assign ch_sel  = '{3'd0, 3'd1, 3'd2, 3'd3};
  assign ch_pinc = '{32'h0100_0000, 32'h0200_0000, 32'h0400_0000, 32'h0800_0000};

  stream_skid #(.W(256)) u_skid (
    .clk(clk), .rst_n(rst_n),
    .in_valid(fir_valid), .in_ready(fir_ready), .in_data(fir_data),
    .out_valid(s_ov), .out_ready(s_or), .out_data(s_od)
  );

  ssr_fft_8x64 u_fft (
    .clk(clk), .rst_n(rst_n),
    .in_valid(s_ov), .in_ready(s_or), .in_data(s_od),
    .out_valid(f_ov), .out_ready(f_or), .out_data(f_od)
  );

  channel_select_dds #(.NUM_CH(4)) u_dds (
    .clk(clk), .rst_n(rst_n),
    .in_valid(f_ov), .in_ready(f_or), .in_data(f_od),
    .sel(ch_sel), .pinc(ch_pinc),
    .out_valid(dds_valid), .out_ready(dds_ready), .out_data(dds_data)
  );
endmodule
