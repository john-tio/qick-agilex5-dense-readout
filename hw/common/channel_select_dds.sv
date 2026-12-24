// Post-FFT: select NUM_CH lanes, per-channel NCO + complex mix (standard DSP).
// Streaming 1:1 with ready/valid.
module channel_select_dds #(
  parameter int NUM_CH = 4
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  input  logic [2:0]   sel  [0:NUM_CH-1],
  input  logic [31:0]  pinc [0:NUM_CH-1],
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  import qick_pkg::*;

  assign in_ready = out_ready || !out_valid;

  logic signed [15:0] lane_i [0:LANES-1];
  logic signed [15:0] lane_q [0:LANES-1];
  logic signed [15:0] pick_i [0:NUM_CH-1];
  logic signed [15:0] pick_q [0:NUM_CH-1];
  logic signed [15:0] cos_w  [0:NUM_CH-1];
  logic signed [15:0] sin_w  [0:NUM_CH-1];
  logic signed [15:0] mix_i  [0:NUM_CH-1];
  logic signed [15:0] mix_q  [0:NUM_CH-1];
  logic               mix_v  [0:NUM_CH-1];
  logic               nco_valid_unused [0:NUM_CH-1];
  logic               fire;

  integer L, c;
  assign fire = in_valid && in_ready;

  always_comb begin
    for (L = 0; L < LANES; L++) begin
      lane_i[L] = in_data[L*32 +: 16];
      lane_q[L] = in_data[L*32+16 +: 16];
    end
    for (c = 0; c < NUM_CH; c++) begin
      pick_i[c] = lane_i[sel[c]];
      pick_q[c] = lane_q[sel[c]];
    end
  end

  // Register picks with NCO (1 cycle) then complex MAC (2 cycles)
  logic signed [15:0] pick_i_r [0:NUM_CH-1];
  logic signed [15:0] pick_q_r [0:NUM_CH-1];
  logic               nco_fire;

  genvar g;
  generate
    for (g = 0; g < NUM_CH; g++) begin : g_ch
      qick_nco #(.PHASE_W(32), .OUT_W(16)) u_nco (
        .clk(clk), .rst_n(rst_n),
        .enable(fire),
        .pinc(pinc[g]), .poff(32'd0),
        .cos_o(cos_w[g]), .sin_o(sin_w[g]), .valid_o(nco_valid_unused[g])
      );
      dsp_complex_mac #(.W(16)) u_dds (
        .clk(clk), .rst_n(rst_n),
        .valid_i(nco_fire),
        .ar(pick_i_r[g]), .ai(pick_q_r[g]),
        .br(cos_w[g]), .bi(sin_w[g]),
        .cr(16'sd0), .ci(16'sd0),
        .valid_o(mix_v[g]), .yr(mix_i[g]), .yi(mix_q[g])
      );
    end
  endgenerate

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      nco_fire <= 1'b0;
      for (c = 0; c < NUM_CH; c++) begin
        pick_i_r[c] <= '0; pick_q_r[c] <= '0;
      end
      out_valid <= 1'b0;
      out_data  <= '0;
    end else if (in_ready) begin
      nco_fire <= fire;
      for (c = 0; c < NUM_CH; c++) begin
        pick_i_r[c] <= pick_i[c];
        pick_q_r[c] <= pick_q[c];
      end
      out_valid <= mix_v[0];
      if (mix_v[0]) begin
        out_data <= '0;
        for (c = 0; c < NUM_CH; c++) begin
          out_data[c*32 +: 16]    <= mix_i[c];
          out_data[c*32+16 +: 16] <= mix_q[c];
        end
      end
    end
  end
endmodule
