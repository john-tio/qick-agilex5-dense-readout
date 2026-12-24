// QICK PFB readout — VarB: DDC (std DSP) + FIR/MF INT9; FFT/DDS std DSP.
module pfb_fft_mac_int9 (
  input  logic         clk,
  input  logic         rst_n,
  input  logic signed [10*16-1:0] mf_wi16_pack,
  input  logic signed [10*16-1:0] mf_wq16_pack,
  input  logic         ddc_enable,
  input  logic [31:0]  ddc_pinc,
  input  logic [31:0]  ddc_poff,
  input  logic         avg_bypass,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  import qick_pkg::*;

  // Full-scale matched INT9 of FIR_COEFF16 (round(A*255/1400))
  logic signed [89:0] coeff9_pack;
  assign coeff9_pack = {
    FIR_COEFF9[9], FIR_COEFF9[8], FIR_COEFF9[7], FIR_COEFF9[6], FIR_COEFF9[5],
    FIR_COEFF9[4], FIR_COEFF9[3], FIR_COEFF9[2], FIR_COEFF9[1], FIR_COEFF9[0]
  };

  logic               ddc_v, ddc_r;
  logic [255:0]       ddc_d;
  logic signed [15:0] din_i [0:LANES-1], din_q [0:LANES-1];
  logic signed [15:0] fir_i [0:LANES-1], fir_q [0:LANES-1];
  logic               fir_v [0:LANES-1];
  logic [255:0]       fir_bus;
  logic               fir_ready;
  logic               dds_v, dds_r, mf_v, mf_r;
  logic [255:0]       dds_d, mf_d;

  ddc_bus_8 #(.LANES(LANES)) u_ddc (
    .clk(clk), .rst_n(rst_n),
    .enable(ddc_enable), .pinc(ddc_pinc), .poff(ddc_poff),
    .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
    .out_valid(ddc_v), .out_ready(ddc_r), .out_data(ddc_d)
  );

  genvar g;
  generate
    for (g = 0; g < LANES; g++) begin : g_lane
      assign din_i[g] = ddc_d[g*32 +: 16];
      assign din_q[g] = ddc_d[g*32+16 +: 16];
      logic fir_q_v_unused;
      pfb_fir_lane_int9 u_fir_i (
        .clk(clk), .rst_n(rst_n),
        .valid_i(ddc_v && ddc_r),
        .din(din_i[g]), .coeff9_pack(coeff9_pack),
        .valid_o(fir_v[g]), .dout(fir_i[g])
      );
      pfb_fir_lane_int9 u_fir_q (
        .clk(clk), .rst_n(rst_n),
        .valid_i(ddc_v && ddc_r),
        .din(din_q[g]), .coeff9_pack(coeff9_pack),
        .valid_o(fir_q_v_unused), .dout(fir_q[g])
      );
      assign fir_bus[g*32 +: 16]    = fir_i[g];
      assign fir_bus[g*32+16 +: 16] = fir_q[g];
    end
  endgenerate

  assign ddc_r = fir_ready;

  qick_pfb_postchain u_post (
    .clk(clk), .rst_n(rst_n),
    .fir_valid(fir_v[0]), .fir_ready(fir_ready), .fir_data(fir_bus),
    .dds_valid(dds_v), .dds_ready(dds_r), .dds_data(dds_d)
  );

  matched_filter_bus_int9 #(.NUM_CH(4)) u_mf (
    .clk(clk), .rst_n(rst_n),
    .wi16_pack(mf_wi16_pack), .wq16_pack(mf_wq16_pack),
    .in_valid(dds_v), .in_ready(dds_r), .in_data(dds_d),
    .out_valid(mf_v), .out_ready(mf_r), .out_data(mf_d)
  );

  avg_hold_bus #(.NUM_CH(4), .LEN(8)) u_avg (
    .clk(clk), .rst_n(rst_n), .clear(1'b0), .bypass(avg_bypass),
    .in_valid(mf_v), .in_ready(mf_r), .in_data(mf_d),
    .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data)
  );
endmodule
