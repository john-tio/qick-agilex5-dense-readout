// Algorithm/board top: harness + QICK-style signal_gen TX (envelope × DDS).
module bench_top_classic_tx (
  input  logic        clk_100,
  input  logic        cpu_reset_n,
  output logic [3:0]  user_led,
  input  logic        avs_write,
  input  logic        avs_read,
  input  logic [7:0]  avs_address,
  input  logic [31:0] avs_writedata,
  output logic [31:0] avs_readdata,
  output logic        avs_readdatavalid,
  input  logic        host_we,
  input  logic [11:0] host_addr,
  input  logic [31:0] host_wdata,
  input  logic        exp_we,
  input  logic [11:0] exp_addr,
  input  logic [31:0] exp_wdata
);
  logic        rst_n, soft_reset, start_pulse, busy, done, err_flag;
  logic        capture_full, compare_en;
  logic [31:0] vec_len, error_count, result_count;
  logic [63:0] last_latency, cycle_count;
  logic        dut_in_valid, dut_in_ready, dut_out_valid, dut_out_ready;
  logic [31:0] dut_in_data, dut_out_data;
  logic [2:0]  rst_sync;

  logic [31:0] reg_rdata, tx_rdata;
  logic        reg_rvalid, tx_hit;
  logic [31:0] pinc, poff;
  logic signed [15:0] gain;
  logic [1:0]  outsel;
  logic        phrst_csr, phrst;
  logic [9:0]  env_base, env_waddr;
  logic        env_we;
  logic signed [15:0] env_wi, env_wq;

  always_ff @(posedge clk_100 or negedge cpu_reset_n) begin
    if (!cpu_reset_n) rst_sync <= 3'b000;
    else              rst_sync <= {rst_sync[1:0], 1'b1};
  end
  assign rst_n = rst_sync[2];

  // Pulse phrst on CSR write or on harness start so play addr/NCO reset cleanly
  assign phrst = phrst_csr || start_pulse;

  avalon_mm_regs u_regs (
    .clk(clk_100), .rst_n(rst_n),
    .avs_write(avs_write), .avs_read(avs_read), .avs_address(avs_address),
    .avs_writedata(avs_writedata), .avs_readdata(reg_rdata),
    .avs_readdatavalid(reg_rvalid),
    .soft_reset(soft_reset), .start_pulse(start_pulse),
    .capture_full(capture_full), .compare_en(compare_en),
    .busy(busy), .done(done), .err_flag(err_flag),
    .vec_len(vec_len), .error_count(error_count),
    .last_latency(last_latency), .result_count(result_count),
    .cycle_count(cycle_count),
    .mf_wi16_pack(), .mf_wq16_pack(),
    .mf_load_pulse(), .mf_weights_ready(),
    .ddc_enable(), .ddc_pinc(), .ddc_poff(),
    .avg_bypass()
  );

  qick_tx_csr #(.ADDR_W(10)) u_tx_csr (
    .clk(clk_100), .rst_n(rst_n), .soft_reset(soft_reset),
    .avs_write(avs_write), .avs_read(avs_read),
    .avs_address(avs_address), .avs_writedata(avs_writedata),
    .avs_readdata(tx_rdata), .avs_hit(tx_hit),
    .pinc(pinc), .poff(poff), .gain(gain), .outsel(outsel),
    .phrst(phrst_csr), .env_base(env_base),
    .env_we(env_we), .env_waddr(env_waddr), .env_wi(env_wi), .env_wq(env_wq)
  );

  always_ff @(posedge clk_100 or negedge rst_n) begin
    if (!rst_n) begin
      avs_readdata      <= '0;
      avs_readdatavalid <= 1'b0;
    end else begin
      avs_readdatavalid <= avs_read;
      if (avs_read)
        avs_readdata <= tx_hit ? tx_rdata : reg_rdata;
    end
  end

  stream_harness #(.DATA_W(32), .DEPTH(4096)) u_harness (
    .clk(clk_100), .rst_n(rst_n),
    .soft_reset(soft_reset), .start(start_pulse), .vec_len(vec_len),
    .compare_en(compare_en), .capture_full(capture_full),
    .busy(busy), .done(done), .err_flag(err_flag),
    .error_count(error_count), .result_count(result_count),
    .last_latency(last_latency), .cycle_count(cycle_count),
    .host_we(host_we), .host_addr(host_addr), .host_wdata(host_wdata),
    .exp_we(exp_we), .exp_addr(exp_addr), .exp_wdata(exp_wdata),
    .res_addr('0), .res_rdata(),
    .dut_in_valid(dut_in_valid), .dut_in_ready(dut_in_ready), .dut_in_data(dut_in_data),
    .dut_out_valid(dut_out_valid), .dut_out_ready(dut_out_ready), .dut_out_data(dut_out_data)
  );

  qick_tx_dut #(.ENV_DEPTH(1024)) u_dut (
    .clk(clk_100), .rst_n(rst_n && !soft_reset),
    .pinc(pinc), .poff(poff), .gain(gain), .outsel(outsel),
    .phrst(phrst), .env_base(env_base),
    .env_we(env_we), .env_waddr(env_waddr), .env_wi(env_wi), .env_wq(env_wq),
    .in_valid(dut_in_valid), .in_ready(dut_in_ready), .in_data(dut_in_data),
    .out_valid(dut_out_valid), .out_ready(dut_out_ready), .out_data(dut_out_data)
  );

  logic [24:0] hb;
  always_ff @(posedge clk_100 or negedge rst_n) begin
    if (!rst_n) hb <= '0;
    else        hb <= hb + 1'b1;
  end
  assign user_led = {err_flag, done, busy, hb[24]};
endmodule
