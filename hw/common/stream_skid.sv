// Registered ready/valid slice (decouples producer/consumer by 1 beat).
module stream_skid #(
  parameter int W = 256
) (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [W-1:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [W-1:0] out_data
);
  logic         full;
  logic [W-1:0] mem;

  assign in_ready  = !full || out_ready;
  assign out_valid = full;
  assign out_data  = mem;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      full <= 1'b0;
      mem  <= '0;
    end else if (in_valid && in_ready) begin
      mem  <= in_data;
      full <= 1'b1;
    end else if (out_ready && full) begin
      full <= 1'b0;
    end
  end
endmodule
