// Agilex 5 E065B top: harness + PFB/FFT MAC (Tensor FIR path).
module bench_top_varC (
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
  input  logic [255:0] host_wdata,
  input  logic        exp_we,
  input  logic [11:0] exp_addr,
  input  logic [255:0] exp_wdata,
  input  logic [11:0] res_addr,
  output logic [255:0] res_rdata
);
  localparam logic signed [15:0] DEF_WI [0:9] = '{
    16'sd22, 16'sd20, 16'sd17, 16'sd12, 16'sd8,
    16'sd4, 16'sd2, 16'sd1, 16'sd1, 16'sd0
  };
  localparam logic signed [15:0] DEF_WQ [0:9] = '{
    16'sd0, 16'sd1, 16'sd1, 16'sd2, 16'sd4,
    16'sd8, 16'sd12, 16'sd17, 16'sd20, 16'sd22
  };

  logic        rst_n;
  logic        soft_reset, start_pulse, busy, done, err_flag;
  logic        capture_full, compare_en;
  logic [31:0] vec_len, error_count, result_count;
  logic [63:0] last_latency, cycle_count;
  logic signed [10*16-1:0] mf_wi16_pack, mf_wq16_pack;
  logic        mf_load_pulse, mf_weights_ready;
  logic        ddc_enable, avg_bypass;
  logic [31:0] ddc_pinc, ddc_poff;
  logic        dut_in_valid, dut_in_ready, dut_out_valid, dut_out_ready;
  logic [255:0] dut_in_data, dut_out_data;

  logic [2:0] rst_sync;
  always_ff @(posedge clk_100 or negedge cpu_reset_n) begin
    if (!cpu_reset_n) rst_sync <= 3'b000;
    else              rst_sync <= {rst_sync[1:0], 1'b1};
  end
  assign rst_n = rst_sync[2];

  avalon_mm_regs #(
    .DEF_WI(DEF_WI),
    .DEF_WQ(DEF_WQ)
  ) u_regs (
    .clk(clk_100), .rst_n(rst_n),
    .avs_write(avs_write), .avs_read(avs_read), .avs_address(avs_address),
    .avs_writedata(avs_writedata), .avs_readdata(avs_readdata),
    .avs_readdatavalid(avs_readdatavalid),
    .soft_reset(soft_reset), .start_pulse(start_pulse),
    .capture_full(capture_full), .compare_en(compare_en),
    .busy(busy), .done(done), .err_flag(err_flag),
    .vec_len(vec_len), .error_count(error_count),
    .last_latency(last_latency), .result_count(result_count),
    .cycle_count(cycle_count),
    .mf_wi16_pack(mf_wi16_pack), .mf_wq16_pack(mf_wq16_pack),
    .mf_load_pulse(mf_load_pulse), .mf_weights_ready(mf_weights_ready),
    .ddc_enable(ddc_enable), .ddc_pinc(ddc_pinc), .ddc_poff(ddc_poff),
    .avg_bypass(avg_bypass)
  );

  stream_harness #(.DATA_W(256), .DEPTH(4096)) u_harness (
    .clk(clk_100), .rst_n(rst_n),
    .soft_reset(soft_reset), .start(start_pulse), .vec_len(vec_len),
    .compare_en(compare_en), .capture_full(capture_full),
    .busy(busy), .done(done), .err_flag(err_flag),
    .error_count(error_count), .result_count(result_count),
    .last_latency(last_latency), .cycle_count(cycle_count),
    .host_we(host_we), .host_addr(host_addr), .host_wdata(host_wdata),
    .exp_we(exp_we), .exp_addr(exp_addr), .exp_wdata(exp_wdata),
    .res_addr(res_addr), .res_rdata(res_rdata),
    .dut_in_valid(dut_in_valid), .dut_in_ready(dut_in_ready), .dut_in_data(dut_in_data),
    .dut_out_valid(dut_out_valid), .dut_out_ready(dut_out_ready), .dut_out_data(dut_out_data)
  );

`ifdef USE_NATIVE_TENSOR_IP
  pfb_fft_mac_tensor #(.USE_NATIVE_IP(1)) u_dut (
`else
  pfb_fft_mac_tensor #(.USE_NATIVE_IP(0)) u_dut (
`endif
    .clk(clk_100), .rst_n(rst_n && !soft_reset),
    .mf_wi16_pack(mf_wi16_pack), .mf_wq16_pack(mf_wq16_pack),
    .mf_load_pulse(mf_load_pulse),
    .ddc_enable(ddc_enable), .ddc_pinc(ddc_pinc), .ddc_poff(ddc_poff),
    .avg_bypass(avg_bypass),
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
