// Per-channel integrate-and-hold (axis_avg_buffer style) on NUM_CH IQ lanes
// in a 256-bit beat. Still 1:1 beat rate: after each LEN samples, held average
// is driven on the bus until the next average completes. Creates periodic
// backpressure-friendly load on downstream compare.
// bypass=1: pass MF IQ through (full INT16) for higher-res SNR vs A golden.
module avg_hold_bus #(
  parameter int NUM_CH = 4,
  parameter int LEN    = 8
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         clear,
  input  logic         bypass,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  assign in_ready = out_ready || !out_valid;

  logic               avg_v [0:NUM_CH-1];
  logic signed [31:0] avg_i [0:NUM_CH-1];
  logic signed [31:0] avg_q [0:NUM_CH-1];
  logic signed [15:0] hold_i [0:NUM_CH-1];
  logic signed [15:0] hold_q [0:NUM_CH-1];

  integer c;

  genvar g;
  generate
    for (g = 0; g < NUM_CH; g++) begin : g_avg
      qick_avg #(.W(16)) u_avg (
        .clk(clk), .rst_n(rst_n), .clear(clear || bypass),
        .len(LEN[15:0]),
        .valid_i(in_valid && in_ready && !bypass),
        .i_i(in_data[g*32 +: 16]),
        .q_i(in_data[g*32+16 +: 16]),
        .valid_o(avg_v[g]),
        .i_o(avg_i[g]), .q_o(avg_q[g])
      );
    end
  endgenerate

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_data  <= '0;
      for (c = 0; c < NUM_CH; c++) begin
        hold_i[c] <= '0; hold_q[c] <= '0;
      end
    end else if (in_ready) begin
      if (bypass) begin
        out_valid <= in_valid;
        out_data  <= in_valid ? in_data : out_data;
      end else begin
        out_valid <= in_valid;
        if (avg_v[0]) begin
          for (c = 0; c < NUM_CH; c++) begin
            hold_i[c] <= avg_i[c][30:15]; // keep Q1.15-ish
            hold_q[c] <= avg_q[c][30:15];
          end
        end
        if (in_valid) begin
          out_data <= '0;
          for (c = 0; c < NUM_CH; c++) begin
            out_data[c*32 +: 16]    <= avg_v[0] ? avg_i[c][30:15] : hold_i[c];
            out_data[c*32+16 +: 16] <= avg_v[0] ? avg_q[c][30:15] : hold_q[c];
          end
        end
      end
    end
  end
endmodule
