// Decode JTAG Avalon-MM master into:
//   0x0000_0000..0x0000_00FF  control/status (byte addr → word addr for avalon_mm_regs)
//   0x0001_0000..0x0001_7FFF  host vector RAM (8×32-bit words → one 256-bit beat)
//   0x0002_0000..0x0002_7FFF  expected-result RAM (same packing)
//   0x0005_0000..0x0005_7FFF  result RAM readback (same packing; 1-cycle latency)
//
// Host/exp packing: write words 0..7 at beat base+0x00..0x1C; commit on word 7.
module avalon_host_bridge (
  input  logic         clk,
  input  logic         rst_n,
  input  logic [31:0]  m_address,
  input  logic         m_read,
  input  logic         m_write,
  input  logic [31:0]  m_writedata,
  input  logic [3:0]   m_byteenable,
  output logic [31:0]  m_readdata,
  output logic         m_readdatavalid,
  output logic         m_waitrequest,
  output logic         avs_write,
  output logic         avs_read,
  output logic [7:0]   avs_address,
  output logic [31:0]  avs_writedata,
  input  logic [31:0]  avs_readdata,
  input  logic         avs_readdatavalid,
  output logic         host_we,
  output logic [11:0]  host_addr,
  output logic [255:0] host_wdata,
  output logic         exp_we,
  output logic [11:0]  exp_addr,
  output logic [255:0] exp_wdata,
  output logic [11:0]  res_addr,
  input  logic [255:0] res_rdata
);
  logic [15:0] base;
  logic [2:0]  word_sel;
  logic [11:0] beat_addr;
  logic        sel_regs, sel_host, sel_exp, sel_res;
  logic [255:0] host_acc, exp_acc;
  logic        res_pending;
  logic [2:0]  res_word_hold;

  assign base      = m_address[31:16];
  assign word_sel  = m_address[4:2];
  assign beat_addr = {1'b0, m_address[15:5]}; // 32 B/beat within 64 KB window
  assign sel_regs  = (base == 16'h0000);
  assign sel_host  = (base == 16'h0001);
  assign sel_exp   = (base == 16'h0002);
  assign sel_res   = (base == 16'h0005);

  assign m_waitrequest = 1'b0;
  assign avs_write     = m_write && sel_regs;
  assign avs_read      = m_read  && sel_regs;
  assign avs_address   = m_address[9:2];
  assign avs_writedata = m_writedata;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      m_readdata      <= '0;
      m_readdatavalid <= 1'b0;
      res_addr        <= '0;
      res_pending     <= 1'b0;
      res_word_hold   <= '0;
    end else begin
      m_readdatavalid <= 1'b0;

      // Result RAM: issue addr on read, return word next cycle (vector_ram latency).
      if (res_pending) begin
        m_readdata      <= res_rdata[32*res_word_hold +: 32];
        m_readdatavalid <= 1'b1;
        res_pending     <= 1'b0;
      end else if (m_read && sel_res) begin
        res_addr      <= beat_addr;
        res_word_hold <= word_sel;
        res_pending   <= 1'b1;
      end else if (avs_readdatavalid) begin
        m_readdata      <= avs_readdata;
        m_readdatavalid <= 1'b1;
      end else if (m_read && (sel_host || sel_exp)) begin
        m_readdata      <= 32'h0;
        m_readdatavalid <= 1'b1;
      end else if (m_read && !(sel_regs || sel_host || sel_exp || sel_res)) begin
        m_readdata      <= 32'hDEAD_BEEF;
        m_readdatavalid <= 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      host_acc   <= '0;
      exp_acc    <= '0;
      host_we    <= 1'b0;
      exp_we     <= 1'b0;
      host_addr  <= '0;
      exp_addr   <= '0;
      host_wdata <= '0;
      exp_wdata  <= '0;
    end else begin
      host_we <= 1'b0;
      exp_we  <= 1'b0;

      if (m_write && sel_host) begin
        host_acc[32*word_sel +: 32] <= m_writedata;
        if (word_sel == 3'd7) begin
          host_we    <= 1'b1;
          host_addr  <= beat_addr;
          host_wdata <= host_acc;
          host_wdata[255:224] <= m_writedata;
        end
      end

      if (m_write && sel_exp) begin
        exp_acc[32*word_sel +: 32] <= m_writedata;
        if (word_sel == 3'd7) begin
          exp_we    <= 1'b1;
          exp_addr  <= beat_addr;
          exp_wdata <= exp_acc;
          exp_wdata[255:224] <= m_writedata;
        end
      end
    end
  end
endmodule
