// Classical QICK-like TX (axis_signal_gen_v6 subset, single lane):
//   envelope[I/Q] × NCO → Re{·} → × gain → outsel mux → INT16 real sample.
// Each accepted in_valid beat is one play tick (harness drives ticks).
// outsel: 0=product, 1=DDS cos, 2=envelope I, 3=zero.
// No DAC PHY / tProc FIFO / multi-lane N_DDS.
module qick_tx_dut #(
  parameter int ENV_DEPTH = 1024,
  parameter int ADDR_W    = $clog2(ENV_DEPTH)
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic [31:0]  pinc,
  input  logic [31:0]  poff,
  input  logic signed [15:0] gain,
  input  logic [1:0]   outsel,
  input  logic         phrst,
  input  logic [ADDR_W-1:0] env_base,
  input  logic         env_we,
  input  logic [ADDR_W-1:0] env_waddr,
  input  logic signed [15:0] env_wi,
  input  logic signed [15:0] env_wq,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [31:0]  in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [31:0]  out_data
);
  logic tick;
  logic [ADDR_W-1:0] play_addr;
  logic signed [15:0] ei, eq, cos_w, sin_w;
  logic               nco_v;
  logic               mix_vi;
  logic signed [15:0] ei_m, eq_m, cos_m, sin_m;
  logic signed [15:0] prod;
  logic               prod_v;
  logic signed [31:0] gprod_r;
  logic signed [15:0] gscaled;
  logic               gv0, gv1;
  logic signed [15:0] cos_d0, cos_d1, cos_d2, cos_d3;
  logic signed [15:0] ei_d0, ei_d1, ei_d2, ei_d3;
  logic [1:0]         os_d0, os_d1, os_d2, os_d3;
  logic               tk_d0, tk_d1, tk_d2, tk_d3;
  logic signed [15:0] sample;

  assign in_ready = out_ready || !out_valid;
  assign tick     = in_valid && in_ready;

  // Keep in_data referenced so tools don't warn; play path ignores payload.
  logic unused_in;
  always_ff @(posedge clk) unused_in <= |in_data;

  qick_env_mem #(.DEPTH(ENV_DEPTH), .ADDR_W(ADDR_W)) u_env (
    .clk(clk),
    .a_we(env_we), .a_addr(env_waddr), .a_wi(env_wi), .a_wq(env_wq),
    .a_ri(), .a_rq(),
    .b_addr(play_addr), .b_ri(ei), .b_rq(eq)
  );

  qick_nco u_nco (
    .clk(clk), .rst_n(rst_n && !phrst),
    .enable(tick),
    .pinc(pinc), .poff(poff),
    .cos_o(cos_w), .sin_o(sin_w), .valid_o(nco_v)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      play_addr <= '0;
    end else if (phrst) begin
      play_addr <= env_base;
    end else if (tick) begin
      play_addr <= play_addr + 1'b1;
    end
  end

  // NCO + env mem latency = 1 from tick; register into cmult
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      mix_vi <= 1'b0;
      ei_m   <= '0;
      eq_m   <= '0;
      cos_m  <= '0;
      sin_m  <= '0;
    end else begin
      mix_vi <= nco_v;
      ei_m   <= ei;
      eq_m   <= eq;
      cos_m  <= cos_w;
      sin_m  <= sin_w;
    end
  end

  qick_cmult_re u_mix (
    .clk(clk), .rst_n(rst_n),
    .valid_i(mix_vi),
    .ai(ei_m), .aq(eq_m),
    .cos_i(cos_m), .sin_i(sin_m),
    .valid_o(prod_v), .re_o(prod)
  );

  // Gain: 2 cycles after prod_v (mul then slice)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      gprod_r <= '0;
      gscaled <= '0;
      gv0     <= 1'b0;
      gv1     <= 1'b0;
      cos_d0  <= '0; cos_d1 <= '0; cos_d2 <= '0; cos_d3 <= '0;
      ei_d0   <= '0; ei_d1  <= '0; ei_d2  <= '0; ei_d3  <= '0;
      os_d0   <= '0; os_d1  <= '0; os_d2  <= '0; os_d3  <= '0;
      tk_d0   <= 1'b0; tk_d1 <= 1'b0; tk_d2 <= 1'b0; tk_d3 <= 1'b0;
    end else begin
      gprod_r <= prod * gain;
      gv0     <= prod_v;
      gscaled <= gprod_r[30:15];
      gv1     <= gv0;

      // Sidebands from mix_vi: cmult(2)+gain(2)=4 → use *_d3 with gv1
      cos_d0 <= cos_m; cos_d1 <= cos_d0; cos_d2 <= cos_d1; cos_d3 <= cos_d2;
      ei_d0  <= ei_m;  ei_d1  <= ei_d0;  ei_d2  <= ei_d1;  ei_d3  <= ei_d2;
      os_d0  <= outsel; os_d1 <= os_d0;  os_d2  <= os_d1;  os_d3  <= os_d2;
      tk_d0  <= mix_vi; tk_d1 <= tk_d0;  tk_d2  <= tk_d1;  tk_d3  <= tk_d2;
    end
  end

  always_comb begin
    unique case (os_d3)
      2'd0: sample = gscaled;
      2'd1: sample = cos_d3;
      2'd2: sample = ei_d3;
      default: sample = 16'sd0;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_data  <= '0;
    end else if (out_ready || !out_valid) begin
      out_valid <= (os_d3 == 2'd0) ? gv1 : tk_d3;
      out_data  <= {16'h0, sample};
    end
  end
endmodule
