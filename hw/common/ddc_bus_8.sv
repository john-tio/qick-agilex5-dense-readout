// QICK-style front-end DDC: shared NCO + 8× real×complex mixers (standard DSP).
// enable=0: I/Q bypass with the same 3-cycle latency as the mixer path.
// Ready/valid matches channel_select_dds (stall-all on !in_ready).
module ddc_bus_8 #(
  parameter int LANES = 8
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         enable,
  input  logic [31:0]  pinc,
  input  logic [31:0]  poff,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  logic               fire;
  logic               nco_v;
  logic signed [15:0] cos_w, sin_w;
  logic signed [15:0] real_r [0:LANES-1];
  logic               mix_fire;
  logic               mix_v [0:LANES-1];
  logic signed [15:0] mix_i [0:LANES-1];
  logic signed [15:0] mix_q [0:LANES-1];
  logic [255:0]       byp0, byp1, byp2;
  logic               bv0, bv1, bv2;
  logic [255:0]       mix_bus;
  integer             g;

  assign in_ready = out_ready || !out_valid;
  assign fire     = in_valid && in_ready;

  qick_nco u_nco (
    .clk(clk), .rst_n(rst_n),
    .enable(fire && enable),
    .pinc(pinc), .poff(poff),
    .cos_o(cos_w), .sin_o(sin_w), .valid_o(nco_v)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mix_fire <= 1'b0;
      for (g = 0; g < LANES; g++) real_r[g] <= '0;
    end else if (in_ready) begin
      mix_fire <= fire && enable;
      if (fire) begin
        for (g = 0; g < LANES; g++)
          real_r[g] <= in_data[g*32 +: 16];
      end
    end
  end

  genvar gi;
  generate
    for (gi = 0; gi < LANES; gi++) begin : g_mix
      qick_complex_mixer u_mix (
        .clk(clk), .rst_n(rst_n),
        .valid_i(mix_fire && in_ready),
        .din(real_r[gi]),
        .cos_i(cos_w), .sin_i(sin_w),
        .valid_o(mix_v[gi]),
        .i_o(mix_i[gi]), .q_o(mix_q[gi])
      );
      assign mix_bus[gi*32 +: 16]    = mix_i[gi];
      assign mix_bus[gi*32+16 +: 16] = mix_q[gi];
    end
  endgenerate

  // Bypass: 3-cycle delay (NCO capture + mixer 2 stages).
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bv0 <= 1'b0; bv1 <= 1'b0; bv2 <= 1'b0;
      byp0 <= '0; byp1 <= '0; byp2 <= '0;
    end else if (in_ready) begin
      bv0  <= fire && !enable;
      byp0 <= in_data;
      bv1  <= bv0;
      byp1 <= byp0;
      bv2  <= bv1;
      byp2 <= byp1;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_data  <= '0;
    end else if (in_ready) begin
      if (enable) begin
        out_valid <= mix_v[0];
        if (mix_v[0]) out_data <= mix_bus;
      end else begin
        out_valid <= bv2;
        out_data  <= byp2;
      end
    end
  end
endmodule
