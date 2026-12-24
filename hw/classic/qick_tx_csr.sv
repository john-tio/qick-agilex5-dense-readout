// Avalon-MM CSR bank for classic TX (signal_gen). Word addresses:
//  0x30 TX_CTRL   [0]=phrst pulse on write, [1]=reserved
//  0x31 TX_PINC
//  0x32 TX_POFF
//  0x33 TX_GAIN   INT16
//  0x34 TX_OUTSEL [1:0]
//  0x35 TX_ENV_BASE
//  0x36 TX_ENV_WADDR  (sets write pointer)
//  0x37 TX_ENV_WDATA  (write {q[31:16], i[15:0]}, auto-increment waddr)
module qick_tx_csr #(
  parameter int ADDR_W = 10,
  parameter logic [31:0] DEF_PINC = 32'h0400_0000,
  parameter logic [31:0] DEF_POFF = 32'h0000_0000,
  parameter logic signed [15:0] DEF_GAIN = 16'sd32767
) (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        soft_reset,
  input  logic        avs_write,
  input  logic        avs_read,
  input  logic [7:0]  avs_address,
  input  logic [31:0] avs_writedata,
  output logic [31:0] avs_readdata,
  output logic        avs_hit,
  output logic [31:0] pinc,
  output logic [31:0] poff,
  output logic signed [15:0] gain,
  output logic [1:0]  outsel,
  output logic        phrst,
  output logic [ADDR_W-1:0] env_base,
  output logic        env_we,
  output logic [ADDR_W-1:0] env_waddr,
  output logic signed [15:0] env_wi,
  output logic signed [15:0] env_wq
);
  logic [31:0] pinc_r, poff_r;
  logic signed [15:0] gain_r;
  logic [1:0]  outsel_r;
  logic [ADDR_W-1:0] env_base_r, waddr_r;
  logic        phrst_r;
  logic        env_we_r;
  logic signed [15:0] env_wi_r, env_wq_r;
  logic [ADDR_W-1:0] env_waddr_r;

  assign pinc     = pinc_r;
  assign poff     = poff_r;
  assign gain     = gain_r;
  assign outsel   = outsel_r;
  assign phrst    = phrst_r;
  assign env_base = env_base_r;
  assign env_we   = env_we_r;
  assign env_waddr = env_waddr_r;
  assign env_wi   = env_wi_r;
  assign env_wq   = env_wq_r;

  assign avs_hit = (avs_address >= 8'h30) && (avs_address <= 8'h37);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pinc_r     <= DEF_PINC;
      poff_r     <= DEF_POFF;
      gain_r     <= DEF_GAIN;
      outsel_r   <= 2'd0;
      env_base_r <= '0;
      waddr_r    <= '0;
      phrst_r    <= 1'b0;
      env_we_r   <= 1'b0;
      env_wi_r   <= '0;
      env_wq_r   <= '0;
      env_waddr_r <= '0;
    end else if (soft_reset) begin
      phrst_r  <= 1'b0;
      env_we_r <= 1'b0;
    end else begin
      phrst_r  <= 1'b0;
      env_we_r <= 1'b0;
      if (avs_write && avs_hit) begin
        unique case (avs_address)
          8'h30: phrst_r    <= avs_writedata[0];
          8'h31: pinc_r     <= avs_writedata;
          8'h32: poff_r     <= avs_writedata;
          8'h33: gain_r     <= avs_writedata[15:0];
          8'h34: outsel_r   <= avs_writedata[1:0];
          8'h35: env_base_r <= avs_writedata[ADDR_W-1:0];
          8'h36: waddr_r    <= avs_writedata[ADDR_W-1:0];
          8'h37: begin
            env_wi_r    <= avs_writedata[15:0];
            env_wq_r    <= avs_writedata[31:16];
            env_waddr_r <= waddr_r;
            env_we_r    <= 1'b1;
            waddr_r     <= waddr_r + 1'b1;
          end
          default: ;
        endcase
      end
    end
  end

  always_comb begin
    unique case (avs_address)
      8'h30: avs_readdata = 32'h0;
      8'h31: avs_readdata = pinc_r;
      8'h32: avs_readdata = poff_r;
      8'h33: avs_readdata = {16'h0, gain_r};
      8'h34: avs_readdata = {30'h0, outsel_r};
      8'h35: avs_readdata = {{(32-ADDR_W){1'b0}}, env_base_r};
      8'h36: avs_readdata = {{(32-ADDR_W){1'b0}}, waddr_r};
      8'h37: avs_readdata = 32'h0;
      default: avs_readdata = 32'h0;
    endcase
  end
endmodule
