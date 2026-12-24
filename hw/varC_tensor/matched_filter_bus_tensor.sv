// Per-channel weighted matched filter — TENSOR_FXP dual-dot (wi/wq columns).
// Host CSR supplies INT16 packs; RTL converts to matched INT8 at load time:
//   w8 ≈ sat(round(w16 * 127 / 1400)) via mul-shift (no comb divider).
// Samples: sat(ASR6) into INT8. Outputs: full 32-bit complex combine then ASR.
module matched_filter_bus_tensor #(
  parameter int NUM_CH        = 4,
  parameter bit USE_NATIVE_IP = 1,
  parameter int SAMP_SHR      = 6,  // INT16 → INT8 headroom for DDS-scale IQ
  parameter int OUT_SHR       = 4   // renormalize INT8·INT8 dots to INT16
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic signed [10*16-1:0] wi16_pack,
  input  logic signed [10*16-1:0] wq16_pack,
  input  logic         load_req,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  // Approx round(w*127/1400): (w*5948 + rnd) >>> 16; 5948/65536 ≈ 0.0908.
  // Two-stage: mul → sat (avoids CSR→wi8 single-cycle Fmax path).
  function automatic logic signed [7:0] sat_q_to_i8(input logic signed [31:0] num_in);
    logic signed [31:0] q;
    q = num_in >>> 16;
    if (q > 32'sd127)  return 8'sd127;
    if (q < -32'sd128) return -8'sd128;
    return 8'(q);
  endfunction

  function automatic logic signed [7:0] sat_asr_i16(input logic signed [15:0] x);
    logic signed [15:0] y;
    y = x >>> SAMP_SHR;
    if (y > 16'sd127)  return 8'sd127;
    if (y < -16'sd128) return -8'sd128;
    return 8'(y);
  endfunction

  logic signed [79:0] wi_pack, wq_pack;
  // 4-stage scale: CSR → loc → mul → round/num → sat
  logic signed [15:0] wi_loc_r [0:9], wq_loc_r [0:9];
  logic signed [15:0] wi_sgn_r [0:9], wq_sgn_r [0:9];
  logic signed [31:0] wi_mul_r [0:9], wq_mul_r [0:9];
  logic signed [31:0] wi_num_r [0:9], wq_num_r [0:9];
  logic signed [7:0]  wi8_r [0:9], wq8_r [0:9];
  integer t;

  always_comb begin
    for (t = 0; t < 10; t++) begin
      wi_pack[t*8 +: 8] = wi8_r[t];
      wq_pack[t*8 +: 8] = wq8_r[t];
    end
  end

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
        wi8_r[t] <= '0;
        wq8_r[t] <= '0;
      end
    end else begin
      for (t = 0; t < 10; t++) begin
        wi_loc_r[t] <= wi16_pack[t*16 +: 16];
        wq_loc_r[t] <= wq16_pack[t*16 +: 16];
        wi_mul_r[t] <= wi_loc_r[t] * 32'sd5948;
        wq_mul_r[t] <= wq_loc_r[t] * 32'sd5948;
        wi_sgn_r[t] <= wi_loc_r[t];
        wq_sgn_r[t] <= wq_loc_r[t];
        if (wi_sgn_r[t] >= 0) wi_num_r[t] <= wi_mul_r[t] + 32'sd32768;
        else                  wi_num_r[t] <= wi_mul_r[t] - 32'sd32768;
        if (wq_sgn_r[t] >= 0) wq_num_r[t] <= wq_mul_r[t] + 32'sd32768;
        else                  wq_num_r[t] <= wq_mul_r[t] - 32'sd32768;
        wi8_r[t] <= sat_q_to_i8(wi_num_r[t]);
        wq8_r[t] <= sat_q_to_i8(wq_num_r[t]);
      end
    end
  end

  logic               weights_loaded;
  logic               load_pulse;
  logic               load_bank;
  logic [1:0]         load_state;
  // Wait for 4-stage scale pipe to settle after load_req / cold start
  logic [2:0]         scale_wait;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      weights_loaded <= 1'b0;
      load_pulse     <= 1'b0;
      load_bank      <= 1'b0;
      load_state     <= 2'd0;
      scale_wait     <= 3'd0;
    end else if (load_req) begin
      weights_loaded <= 1'b0;
      load_pulse     <= 1'b0;
      load_bank      <= 1'b0;
      load_state     <= 2'd0;
      scale_wait     <= 3'd4;  // loc → mul → num → sat
    end else begin
      load_pulse <= 1'b0;
      if (scale_wait != 3'd0) begin
        scale_wait <= scale_wait - 3'd1;
        if (scale_wait == 3'd1) begin
          load_pulse <= 1'b1;
          load_bank  <= 1'b0;
          load_state <= 2'd1;
        end
      end else unique case (load_state)
        2'd0: if (!weights_loaded) begin
          scale_wait <= 3'd4;
        end
        2'd1: begin
          load_pulse <= 1'b1;
          load_bank  <= 1'b1;
          load_state <= 2'd2;
        end
        default: begin
          weights_loaded <= 1'b1;
          load_bank      <= 1'b0;
        end
      endcase
    end
  end

  assign in_ready = (out_ready || !out_valid) && weights_loaded;

  logic signed [7:0]  hist_i [0:NUM_CH-1][0:9];
  logic signed [7:0]  hist_q [0:NUM_CH-1][0:9];
  logic signed [79:0] act_i_pack [0:NUM_CH-1];
  logic signed [79:0] act_q_pack [0:NUM_CH-1];
  logic signed [31:0] i_dot_wi [0:NUM_CH-1], i_dot_wq [0:NUM_CH-1];
  logic signed [31:0] q_dot_wi [0:NUM_CH-1], q_dot_wq [0:NUM_CH-1];
  logic               v_i [0:NUM_CH-1], v_q [0:NUM_CH-1];
  logic signed [31:0] yi32 [0:NUM_CH-1], yq32 [0:NUM_CH-1];
  logic signed [15:0] yi [0:NUM_CH-1], yq [0:NUM_CH-1];
  integer c;

  genvar g;
  generate
    for (g = 0; g < NUM_CH; g++) begin : g_ch
      logic signed [15:0] din_i, din_q;
      assign din_i = in_data[g*32 +: 16];
      assign din_q = in_data[g*32+16 +: 16];

      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          for (t = 0; t < 10; t++) begin
            hist_i[g][t] <= '0;
            hist_q[g][t] <= '0;
          end
        end else if (in_valid && in_ready) begin
          for (t = 9; t > 0; t--) begin
            hist_i[g][t] <= hist_i[g][t-1];
            hist_q[g][t] <= hist_q[g][t-1];
          end
          hist_i[g][0] <= sat_asr_i16(din_i);
          hist_q[g][0] <= sat_asr_i16(din_q);
        end
      end

      always_comb begin
        for (t = 0; t < 10; t++) begin
          act_i_pack[g][t*8 +: 8] = hist_i[g][t];
          act_q_pack[g][t*8 +: 8] = hist_q[g][t];
        end
      end

      tensor_fxp_dot10 #(.USE_NATIVE_IP(USE_NATIVE_IP)) u_dot_i (
        .clk(clk), .rst_n(rst_n),
        .valid_i(in_valid && in_ready && weights_loaded),
        .act_pack(act_i_pack[g]),
        .load_w(load_pulse), .load_bank(load_bank),
        .w0_pack(wi_pack), .w1_pack(wq_pack), .buf_sel(1'b0),
        .valid_o(v_i[g]), .dot0(i_dot_wi[g]), .dot1(i_dot_wq[g])
      );
      tensor_fxp_dot10 #(.USE_NATIVE_IP(USE_NATIVE_IP)) u_dot_q (
        .clk(clk), .rst_n(rst_n),
        .valid_i(in_valid && in_ready && weights_loaded),
        .act_pack(act_q_pack[g]),
        .load_w(load_pulse), .load_bank(load_bank),
        .w0_pack(wi_pack), .w1_pack(wq_pack), .buf_sel(1'b0),
        .valid_o(v_q[g]), .dot0(q_dot_wi[g]), .dot1(q_dot_wq[g])
      );

      assign yi32[g] = i_dot_wi[g] + q_dot_wq[g];
      assign yq32[g] = q_dot_wi[g] - i_dot_wq[g];
      assign yi[g]   = yi32[g] >>> OUT_SHR;
      assign yq[g]   = yq32[g] >>> OUT_SHR;
    end
  endgenerate

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_data  <= '0;
    end else if (in_ready) begin
      out_valid <= v_i[0];
      if (v_i[0]) begin
        out_data <= '0;
        for (c = 0; c < NUM_CH; c++) begin
          out_data[c*32 +: 16]    <= yi[c];
          out_data[c*32+16 +: 16] <= yq[c];
        end
      end
    end
  end
endmodule
