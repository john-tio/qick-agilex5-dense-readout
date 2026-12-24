// Minimal Avalon-MM slave for harness control/status + MF weight CSR + DDC CSR.
// Word addresses (byte addr >> 2):
//  0  CTRL: [0]=start [1]=soft_reset [2]=capture_full [3]=compare_en (default 1)
//  1  STATUS: [0]=busy [1]=done [2]=error
//  2  VEC_LEN
//  3  ERROR_COUNT
//  4  LATENCY_LO
//  5  LATENCY_HI
//  6  RESULT_COUNT
//  7  CYCLE_LO
//  8  CYCLE_HI
//  0x10..0x19  MF WI[0..9]
//  0x1A..0x23  MF WQ[0..9]
//  0x24        MF WEIGHT_CTRL (write [0]=LOAD; read [0]=ready)
//  0x25        DDC_CTRL [0]=enable (default 0 = bypass)
//  0x26        DDC_PINC
//  0x27        DDC_POFF
//  0x28        PROBE_CTRL [0]=avg_bypass (pass MF IQ for SNR; default 0)
module avalon_mm_regs #(
  parameter logic signed [15:0] DEF_WI [0:9] = '{
    16'sd1400, 16'sd1300, 16'sd1100, 16'sd800, 16'sd500,
    16'sd250, 16'sd120, 16'sd50, 16'sd20, 16'sd10
  },
  parameter logic signed [15:0] DEF_WQ [0:9] = '{
    16'sd10, 16'sd20, 16'sd50, 16'sd120, 16'sd250,
    16'sd500, 16'sd800, 16'sd1100, 16'sd1300, 16'sd1400
  },
  // Default LO when DDC enabled: ~1/64 of sample rate (phase_w=32)
  parameter logic [31:0] DEF_DDC_PINC = 32'h0400_0000,
  parameter logic [31:0] DEF_DDC_POFF = 32'h0000_0000
) (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        avs_write,
  input  logic        avs_read,
  input  logic [7:0]  avs_address,
  input  logic [31:0] avs_writedata,
  output logic [31:0] avs_readdata,
  output logic        avs_readdatavalid,
  output logic        soft_reset,
  output logic        start_pulse,
  output logic        capture_full,
  output logic        compare_en,
  input  logic        busy,
  input  logic        done,
  input  logic        err_flag,
  output logic [31:0] vec_len,
  input  logic [31:0] error_count,
  input  logic [63:0] last_latency,
  input  logic [31:0] result_count,
  input  logic [63:0] cycle_count,
  output logic signed [10*16-1:0] mf_wi16_pack,
  output logic signed [10*16-1:0] mf_wq16_pack,
  output logic        mf_load_pulse,
  output logic        mf_weights_ready,
  output logic        ddc_enable,
  output logic [31:0] ddc_pinc,
  output logic [31:0] ddc_poff,
  output logic        avg_bypass
);
  logic [31:0] ctrl_r;
  logic [31:0] vec_len_r;
  logic        start_r;
  logic [31:0] w_rdata;
  logic        w_hit;
  logic [31:0] csr_rdata;
  logic        ddc_en_r;
  logic [31:0] ddc_pinc_r;
  logic [31:0] ddc_poff_r;
  logic        avg_bypass_r;

  assign soft_reset   = ctrl_r[1];
  assign capture_full = ctrl_r[2];
  assign compare_en   = ctrl_r[3];
  assign start_pulse  = start_r;
  assign vec_len      = vec_len_r;
  assign ddc_enable   = ddc_en_r;
  assign ddc_pinc     = ddc_pinc_r;
  assign ddc_poff     = ddc_poff_r;
  assign avg_bypass   = avg_bypass_r;

  mf_weight_regs #(
    .DEF_WI(DEF_WI),
    .DEF_WQ(DEF_WQ)
  ) u_mf_w (
    .clk(clk), .rst_n(rst_n), .soft_reset(soft_reset),
    .avs_write(avs_write), .avs_read(avs_read),
    .avs_address(avs_address), .avs_writedata(avs_writedata),
    .avs_readdata(w_rdata), .avs_hit(w_hit),
    .wi16_pack(mf_wi16_pack), .wq16_pack(mf_wq16_pack),
    .load_pulse(mf_load_pulse), .weights_ready(mf_weights_ready)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      // compare_en=1 by default (bit3); capture_full=0
      ctrl_r     <= 32'h8;
      vec_len_r  <= 32'd64;
      start_r    <= 1'b0;
      ddc_en_r     <= 1'b0;
      ddc_pinc_r   <= DEF_DDC_PINC;
      ddc_poff_r   <= DEF_DDC_POFF;
      avg_bypass_r <= 1'b0;
    end else begin
      start_r <= 1'b0;
      if (avs_write && !w_hit) begin
        unique case (avs_address[7:0])
          8'h00: begin
            ctrl_r  <= avs_writedata;
            start_r <= avs_writedata[0];
          end
          8'h02: vec_len_r <= avs_writedata;
          8'h25: ddc_en_r     <= avs_writedata[0];
          8'h26: ddc_pinc_r   <= avs_writedata;
          8'h27: ddc_poff_r   <= avs_writedata;
          8'h28: avg_bypass_r <= avs_writedata[0];
          default: ;
        endcase
      end
    end
  end

  always_comb begin
    unique case (avs_address[7:0])
      8'h00: csr_rdata = ctrl_r;
      8'h01: csr_rdata = {29'd0, err_flag, done, busy};
      8'h02: csr_rdata = vec_len_r;
      8'h03: csr_rdata = error_count;
      8'h04: csr_rdata = last_latency[31:0];
      8'h05: csr_rdata = last_latency[63:32];
      8'h06: csr_rdata = result_count;
      8'h07: csr_rdata = cycle_count[31:0];
      8'h08: csr_rdata = cycle_count[63:32];
      8'h25: csr_rdata = {31'd0, ddc_en_r};
      8'h26: csr_rdata = ddc_pinc_r;
      8'h27: csr_rdata = ddc_poff_r;
      8'h28: csr_rdata = {31'd0, avg_bypass_r};
      default: csr_rdata = 32'hDEAD_BEEF;
    endcase
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      avs_readdata      <= '0;
      avs_readdatavalid <= 1'b0;
    end else begin
      avs_readdatavalid <= avs_read;
      if (avs_read)
        avs_readdata <= w_hit ? w_rdata : csr_rdata;
    end
  end
endmodule
