// Per-frame latency + run cycle counter.
// cycle_count increments only while `run_enable` (harness busy); clears on `clear`.
// last_latency = cycles from first accepted input beat to first result valid.
module latency_counter (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        clear,
  input  logic        run_enable,  // count while harness busy
  input  logic        in_accept,   // first beat of a frame accepted
  input  logic        out_valid,   // result valid for that frame
  output logic [63:0] cycle_count,
  output logic [63:0] last_latency,
  output logic        latency_valid
);
  logic [63:0] start_snap;
  logic        armed;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cycle_count   <= '0;
      last_latency  <= '0;
      latency_valid <= 1'b0;
      start_snap    <= '0;
      armed         <= 1'b0;
    end else if (clear) begin
      cycle_count   <= '0;
      last_latency  <= '0;
      latency_valid <= 1'b0;
      armed         <= 1'b0;
    end else begin
      if (run_enable)
        cycle_count <= cycle_count + 64'd1;
      latency_valid <= 1'b0;
      if (in_accept && !armed) begin
        start_snap <= cycle_count;
        armed      <= 1'b1;
      end
      if (out_valid && armed) begin
        last_latency  <= cycle_count - start_snap;
        latency_valid <= 1'b1;
        armed         <= 1'b0;
      end
    end
  end
endmodule
