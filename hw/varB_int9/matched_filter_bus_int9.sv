// Per-channel weighted matched filter — INT9 m9x9_sumof6 FIR lanes.
// Host CSR supplies INT16 packs; RTL converts to matched INT9:
//   w9 ≈ sat(round(w16 * 255 / 1400)) via mul-shift (registered).
module matched_filter_bus_int9 #(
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
  // Approx round(w*255/1400): (w*11937 + rnd) >>> 16; 11937/65536 ≈ 0.1821.
  // Two-stage pipe: mul → round/sat (breaks CSR wi → wi9 Fmax path).
  function automatic logic signed [8:0] sat_q_to_i9(input logic signed [31:0] num_in);
    logic signed [31:0] q;
    q = num_in >>> 16;
    if (q > 32'sd255)  return 9'sd255;
    if (q < -32'sd256) return -9'sd256;
    return 9'(q);
  endfunction

  logic signed [89:0] wi_pack, wq_pack;
  // 4-stage scale: CSR → loc → mul → round/num → sat
  logic signed [15:0] wi_loc_r [0:9], wq_loc_r [0:9];
  logic signed [15:0] wi_sgn_r [0:9], wq_sgn_r [0:9];
  logic signed [31:0] wi_mul_r [0:9], wq_mul_r [0:9];
  logic signed [31:0] wi_num_r [0:9], wq_num_r [0:9];
  logic signed [8:0]  wi9_r [0:9], wq9_r [0:9];
  integer t;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (t = 0; t < 10; t++) begin
        wi_loc_r[t] <= '0;
        wq_loc_r[t] <= '0;
        wi_sgn_r[t] <= '0;
        wq_sgn_r[t] <= '0;
        wi_mul_r[t] <= '0;
        wq_mul_r[t] <= '0;
        wi_num_r[t] <= '0;
        wq_num_r[t] <= '0;
        wi9_r[t] <= '0;
        wq9_r[t] <= '0;
      end
    end else begin
      for (t = 0; t < 10; t++) begin
        wi_loc_r[t] <= wi16_pack[t*16 +: 16];
        wq_loc_r[t] <= wq16_pack[t*16 +: 16];
        wi_mul_r[t] <= wi_loc_r[t] * 32'sd11937;
        wq_mul_r[t] <= wq_loc_r[t] * 32'sd11937;
        wi_sgn_r[t] <= wi_loc_r[t];
        wq_sgn_r[t] <= wq_loc_r[t];
        if (wi_sgn_r[t] >= 0) wi_num_r[t] <= wi_mul_r[t] + 32'sd32768;
        else                  wi_num_r[t] <= wi_mul_r[t] - 32'sd32768;
        if (wq_sgn_r[t] >= 0) wq_num_r[t] <= wq_mul_r[t] + 32'sd32768;
        else                  wq_num_r[t] <= wq_mul_r[t] - 32'sd32768;
        wi9_r[t] <= sat_q_to_i9(wi_num_r[t]);
        wq9_r[t] <= sat_q_to_i9(wq_num_r[t]);
      end
    end
  end

  always_comb begin
    for (t = 0; t < 10; t++) begin
      wi_pack[t*9 +: 9] = wi9_r[t];
      wq_pack[t*9 +: 9] = wq9_r[t];
    end
  end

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

      pfb_fir_lane_int9 u_i_wi (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_i), .coeff9_pack(wi_pack), .valid_o(v_ii_wi[g]), .dout(ii_wi[g])
      );
      pfb_fir_lane_int9 u_i_wq (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_i), .coeff9_pack(wq_pack), .valid_o(v_ii_wq), .dout(ii_wq[g])
      );
      pfb_fir_lane_int9 u_q_wi (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_q), .coeff9_pack(wi_pack), .valid_o(v_qq_wi), .dout(qq_wi[g])
      );
      pfb_fir_lane_int9 u_q_wq (
        .clk(clk), .rst_n(rst_n), .valid_i(in_valid && in_ready),
        .din(din_q), .coeff9_pack(wq_pack), .valid_o(v_qq_wq), .dout(qq_wq[g])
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
