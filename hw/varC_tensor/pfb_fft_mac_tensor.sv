// QICK PFB readout — VarC: DDC (std DSP) + FIR/MF TENSOR_FXP; FFT/DDS std DSP.
module pfb_fft_mac_tensor #(
  parameter bit USE_NATIVE_IP = 1
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic signed [10*16-1:0] mf_wi16_pack,
  input  logic signed [10*16-1:0] mf_wq16_pack,
  input  logic         mf_load_pulse,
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

  // Full-scale matched INT8 of FIR_COEFF16 (round(A*127/1400))
  logic signed [79:0] coeff_pack;
  assign coeff_pack = {
    FIR_COEFF8[9], FIR_COEFF8[8], FIR_COEFF8[7], FIR_COEFF8[6], FIR_COEFF8[5],
    FIR_COEFF8[4], FIR_COEFF8[3], FIR_COEFF8[2], FIR_COEFF8[1], FIR_COEFF8[0]
  };

  logic signed [15:0] din_i [0:LANES-1];
  logic signed [15:0] din_q [0:LANES-1];
  logic signed [7:0]  hist_i [0:LANES-1][0:9];
  logic signed [7:0]  hist_q [0:LANES-1][0:9];
  logic signed [79:0] act_i_pack [0:LANES-1];
  logic signed [79:0] act_q_pack [0:LANES-1];
  logic signed [31:0] fir_i32 [0:LANES-1];
  logic signed [31:0] fir_q32 [0:LANES-1];
  logic signed [31:0] unused_dot1_i [0:LANES-1];
  logic signed [31:0] unused_dot1_q [0:LANES-1];
  logic signed [15:0] fir_i [0:LANES-1];
  logic signed [15:0] fir_q [0:LANES-1];
  logic               fir_v [0:LANES-1];
  logic               fir_vq [0:LANES-1];
  logic [255:0]       fir_bus;
  logic               fir_ready;
  logic               weights_loaded;
  logic               load_pulse;
  logic               load_bank;
  logic [1:0]         load_state;
  logic               ddc_v, ddc_r;
  logic [255:0]       ddc_d;
  logic               dds_v, dds_r, mf_v, mf_r;
  logic [255:0]       dds_d, mf_d;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      weights_loaded <= 1'b0;
      load_pulse     <= 1'b0;
      load_bank      <= 1'b0;
      load_state     <= 2'd0;
    end else begin
      load_pulse <= 1'b0;
      unique case (load_state)
        2'd0: begin load_pulse <= 1'b1; load_bank <= 1'b0; load_state <= 2'd1; end
        2'd1: begin load_pulse <= 1'b1; load_bank <= 1'b1; load_state <= 2'd2; end
        default: begin weights_loaded <= 1'b1; load_bank <= 1'b0; end
      endcase
    end
  end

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

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (int t = 0; t < 10; t++) begin
            hist_i[g][t] <= '0;
            hist_q[g][t] <= '0;
          end
        end else if (ddc_v && ddc_r) begin
          for (int t = 9; t > 0; t--) begin
            hist_i[g][t] <= hist_i[g][t-1];
            hist_q[g][t] <= hist_q[g][t-1];
          end
          hist_i[g][0] <= din_i[g][15:8];
          hist_q[g][0] <= din_q[g][15:8];
        end
      end

      always_comb begin
        for (int t = 0; t < 10; t++) begin
          act_i_pack[g][t*8 +: 8] = hist_i[g][t];
          act_q_pack[g][t*8 +: 8] = hist_q[g][t];
        end
      end

      tensor_fxp_dot10 #(.USE_NATIVE_IP(USE_NATIVE_IP)) u_dot_i (
        .clk(clk), .rst_n(rst_n),
        .valid_i(ddc_v && ddc_r && weights_loaded),
        .act_pack(act_i_pack[g]),
        .load_w(load_pulse), .load_bank(load_bank),
        .w0_pack(coeff_pack), .w1_pack(coeff_pack), .buf_sel(1'b0),
        .valid_o(fir_v[g]), .dot0(fir_i32[g]), .dot1(unused_dot1_i[g])
      );
      tensor_fxp_dot10 #(.USE_NATIVE_IP(USE_NATIVE_IP)) u_dot_q (
        .clk(clk), .rst_n(rst_n),
        .valid_i(ddc_v && ddc_r && weights_loaded),
        .act_pack(act_q_pack[g]),
        .load_w(load_pulse), .load_bank(load_bank),
        .w0_pack(coeff_pack), .w1_pack(coeff_pack), .buf_sel(1'b0),
        .valid_o(fir_vq[g]), .dot0(fir_q32[g]), .dot1(unused_dot1_q[g])
      );

      // Full-scale INT8 coeffs ≈11.6× VarA FIR out; ASR by 5 → A-like INT16.
      assign fir_i[g] = fir_i32[g] >>> 5;
      assign fir_q[g] = fir_q32[g] >>> 5;
      assign fir_bus[g*32 +: 16]    = fir_i[g];
      assign fir_bus[g*32+16 +: 16] = fir_q[g];
    end
  endgenerate

  assign ddc_r = fir_ready && weights_loaded;

  qick_pfb_postchain u_post (
    .clk(clk), .rst_n(rst_n),
    .fir_valid(fir_v[0]), .fir_ready(fir_ready), .fir_data(fir_bus),
    .dds_valid(dds_v), .dds_ready(dds_r), .dds_data(dds_d)
  );

  matched_filter_bus_tensor #(.NUM_CH(4), .USE_NATIVE_IP(USE_NATIVE_IP)) u_mf (
    .clk(clk), .rst_n(rst_n),
    .wi16_pack(mf_wi16_pack), .wq16_pack(mf_wq16_pack), .load_req(mf_load_pulse),
    .in_valid(dds_v), .in_ready(dds_r), .in_data(dds_d),
    .out_valid(mf_v), .out_ready(mf_r), .out_data(mf_d)
  );

  avg_hold_bus #(.NUM_CH(4), .LEN(8)) u_avg (
    .clk(clk), .rst_n(rst_n), .clear(1'b0), .bypass(avg_bypass),
    .in_valid(mf_v), .in_ready(mf_r), .in_data(mf_d),
    .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data)
  );
endmodule
