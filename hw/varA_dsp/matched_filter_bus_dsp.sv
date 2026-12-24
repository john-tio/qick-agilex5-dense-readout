// Per-channel weighted matched filter (QICK axis_weighted_buffer style).
// For each of NUM_CH IQ lanes: yi = FIR(I,wi)+FIR(Q,wq), yq = FIR(Q,wi)-FIR(I,wq).
// Weights come from host CSR (wi16_pack / wq16_pack).
module matched_filter_bus_dsp #(
  parameter int NUM_CH = 4
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic signed [10*16-1:0] wi16_pack,
  input  logic signed [10*16-1:0] wq16_pack,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  assign in_ready = out_ready || !out_valid;

  logic signed [15:0] ii_wi [0:NUM_CH-1], ii_wq [0:NUM_CH-1];
  logic signed [15:0] qq_wi [0:NUM_CH-1], qq_wq [0:NUM_CH-1];
  logic               v_ii_wi [0:NUM_CH-1];
  logic signed [15:0] yi [0:NUM_CH-1], yq [0:NUM_CH-1];
  integer c;

  genvar g;
  generate
    for (g = 0; g < NUM_CH; g++) begin : g_ch
      logic signed [15:0] din_i, din_q;
      logic v_ii_wq, v_qq_wi, v_qq_wq;
      assign din_i = in_data[g*32 +: 16];
      assign din_q = in_data[g*32+16 +: 16];

      pfb_fir_lane_dsp #(.W(16), .TAPS(10)) u_i_wi (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_i), .coeff_pack(wi16_pack), .valid_o(v_ii_wi[g]), .dout(ii_wi[g])
      );
      pfb_fir_lane_dsp #(.W(16), .TAPS(10)) u_i_wq (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_i), .coeff_pack(wq16_pack), .valid_o(v_ii_wq), .dout(ii_wq[g])
      );
      pfb_fir_lane_dsp #(.W(16), .TAPS(10)) u_q_wi (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_q), .coeff_pack(wi16_pack), .valid_o(v_qq_wi), .dout(qq_wi[g])
      );
      pfb_fir_lane_dsp #(.W(16), .TAPS(10)) u_q_wq (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_q), .coeff_pack(wq16_pack), .valid_o(v_qq_wq), .dout(qq_wq[g])
      );

      assign yi[g] = ii_wi[g] + qq_wq[g];
      assign yq[g] = qq_wi[g] - ii_wq[g];
    end
  endgenerate

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_data  <= '0;
    end else if (in_ready) begin
      out_valid <= v_ii_wi[0];
      if (v_ii_wi[0]) begin
        out_data <= '0;
        for (c = 0; c < NUM_CH; c++) begin
          out_data[c*32 +: 16]    <= yi[c];
          out_data[c*32+16 +: 16] <= yq[c];
        end
      end
    end
  end
endmodule
