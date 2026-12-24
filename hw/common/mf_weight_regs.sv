// Avalon-MM programmable MF weights (QICK axis_weighted_buffer style).
// Word addresses (relative; caller maps absolute):
//   0x00..0x09  WI[0]..WI[9]  (signed 16-bit in low half of writedata)
//   0x0A..0x13  WQ[0]..WQ[9]
//   0x14        WEIGHT_CTRL: write [0]=1 → load_pulse; read [0]=weights_ready
// Defaults are parameters so A/B/C can preload their current hardcoded taps.
module mf_weight_regs #(
  parameter logic signed [15:0] DEF_WI [0:9] = '{
    16'sd1400, 16'sd1300, 16'sd1100, 16'sd800, 16'sd500,
    16'sd250, 16'sd120, 16'sd50, 16'sd20, 16'sd10
  },
  parameter logic signed [15:0] DEF_WQ [0:9] = '{
    16'sd10, 16'sd20, 16'sd50, 16'sd120, 16'sd250,
    16'sd500, 16'sd800, 16'sd1100, 16'sd1300, 16'sd1400
  }
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         soft_reset,
  // Avalon decode (hit when address in this bank)
  input  logic         avs_write,
  input  logic         avs_read,
  input  logic [7:0]   avs_address,   // absolute word addr; bank uses 0x10..0x24
  input  logic [31:0]  avs_writedata,
  output logic [31:0]  avs_readdata,
  output logic         avs_hit,       // this module claims the address
  // To matched filter
  output logic signed [10*16-1:0] wi16_pack,
  output logic signed [10*16-1:0] wq16_pack,
  output logic         load_pulse,
  output logic         weights_ready
);
  localparam logic [7:0] BASE = 8'h10;

  logic signed [15:0] wi_r [0:9];
  logic signed [15:0] wq_r [0:9];
  logic               ready_r;
  logic               load_r;
  integer             i;

  assign avs_hit = (avs_address >= BASE) && (avs_address <= (BASE + 8'h14));
  assign load_pulse = load_r;
  assign weights_ready = ready_r;

  always_comb begin
    for (i = 0; i < 10; i++) begin
      wi16_pack[i*16 +: 16] = wi_r[i];
      wq16_pack[i*16 +: 16] = wq_r[i];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (i = 0; i < 10; i++) begin
        wi_r[i] <= DEF_WI[i];
        wq_r[i] <= DEF_WQ[i];
      end
      ready_r <= 1'b1;
      load_r  <= 1'b0;
    end else if (soft_reset) begin
      for (i = 0; i < 10; i++) begin
        wi_r[i] <= DEF_WI[i];
        wq_r[i] <= DEF_WQ[i];
      end
      ready_r <= 1'b1;
      load_r  <= 1'b1; // pulse so tensor path reloads banks
    end else begin
      load_r <= 1'b0;
      if (avs_write && avs_hit) begin
        if (avs_address <= (BASE + 8'h09))
          wi_r[avs_address - BASE] <= avs_writedata[15:0];
        else if (avs_address <= (BASE + 8'h13))
          wq_r[avs_address - (BASE + 8'h0A)] <= avs_writedata[15:0];
        else if (avs_address == (BASE + 8'h14)) begin
          if (avs_writedata[0]) begin
            load_r  <= 1'b1;
            ready_r <= 1'b1;
          end
        end
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      avs_readdata <= '0;
    end else if (avs_read && avs_hit) begin
      if (avs_address <= (BASE + 8'h09))
        avs_readdata <= {{16{wi_r[avs_address - BASE][15]}}, wi_r[avs_address - BASE]};
      else if (avs_address <= (BASE + 8'h13))
        avs_readdata <= {{16{wq_r[avs_address - (BASE + 8'h0A)][15]}},
                         wq_r[avs_address - (BASE + 8'h0A)]};
      else
        avs_readdata <= {31'd0, ready_r};
    end
  end
endmodule
