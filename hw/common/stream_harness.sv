// Streaming harness: vector RAM → DUT → result RAM + latency + error count.
// DUT uses a simple valid/ready streaming contract (no Avalon-ST tlast required).
// CTRL: capture_full=1 waits for result_count>=vec_len (or flush timeout) before FINISH.
module stream_harness #(
  parameter int DATA_W   = 256,
  parameter int DEPTH    = 4096,
  parameter int ADDR_W   = $clog2(DEPTH),
  parameter int FLUSH_MAX = 4096
) (
  input  logic               clk,
  input  logic               rst_n,
  // Control
  input  logic               soft_reset,
  input  logic               start,
  input  logic [31:0]        vec_len,
  input  logic               compare_en,
  input  logic               capture_full,
  output logic               busy,
  output logic               done,
  output logic               err_flag,
  output logic [31:0]        error_count,
  output logic [31:0]        result_count,
  output logic [63:0]        last_latency,
  output logic [63:0]        cycle_count,
  // Host vector load (port A of input RAM)
  input  logic               host_we,
  input  logic [ADDR_W-1:0]  host_addr,
  input  logic [DATA_W-1:0]  host_wdata,
  // Optional expected-result compare RAM (port A)
  input  logic               exp_we,
  input  logic [ADDR_W-1:0]  exp_addr,
  input  logic [DATA_W-1:0]  exp_wdata,
  // Result RAM host readback (port A of output RAM)
  input  logic [ADDR_W-1:0]  res_addr,
  output logic [DATA_W-1:0]  res_rdata,
  // DUT streaming
  output logic               dut_in_valid,
  input  logic               dut_in_ready,
  output logic [DATA_W-1:0]  dut_in_data,
  input  logic               dut_out_valid,
  output logic               dut_out_ready,
  input  logic [DATA_W-1:0]  dut_out_data
);
  typedef enum logic [1:0] { IDLE, RUN, FINISH } state_t;
  state_t state;

  logic [ADDR_W-1:0] rd_addr, wr_addr;
  logic [31:0]       beats_left;
  logic [DATA_W-1:0] vec_rdata, exp_rdata;
  logic              clear_lat;
  logic              first_accept;
  logic              lat_valid;
  logic [31:0]       err_r, res_r;
  logic [31:0]       flush_cnt;
  logic              inputs_done;

  assign dut_out_ready = 1'b1;
  assign busy          = (state == RUN);
  assign done          = (state == FINISH);
  assign err_flag      = (err_r != 0);
  assign error_count   = err_r;
  assign result_count  = res_r;
  assign clear_lat     = soft_reset || (state == IDLE && start);
  assign first_accept  = dut_in_valid && dut_in_ready && (beats_left == vec_len);
  assign inputs_done   = !dut_in_valid && (beats_left == 0);

  vector_ram #(.DATA_W(DATA_W), .DEPTH(DEPTH), .ADDR_W(ADDR_W)) u_vin (
    .clk(clk),
    .a_we(host_we), .a_addr(host_addr), .a_wdata(host_wdata), .a_rdata(),
    .b_we(1'b0), .b_addr(rd_addr), .b_wdata('0), .b_rdata(vec_rdata)
  );

  vector_ram #(.DATA_W(DATA_W), .DEPTH(DEPTH), .ADDR_W(ADDR_W)) u_exp (
    .clk(clk),
    .a_we(exp_we), .a_addr(exp_addr), .a_wdata(exp_wdata), .a_rdata(),
    .b_we(1'b0), .b_addr(wr_addr), .b_wdata('0), .b_rdata(exp_rdata)
  );

  vector_ram #(.DATA_W(DATA_W), .DEPTH(DEPTH), .ADDR_W(ADDR_W)) u_vout (
    .clk(clk),
    .a_we(1'b0), .a_addr(res_addr), .a_wdata('0), .a_rdata(res_rdata),
    .b_we(dut_out_valid && (state == RUN)), .b_addr(wr_addr),
    .b_wdata(dut_out_data), .b_rdata()
  );

  latency_counter u_lat (
    .clk(clk), .rst_n(rst_n), .clear(clear_lat),
    .run_enable(busy),
    .in_accept(first_accept), .out_valid(dut_out_valid && (res_r == 0)),
    .cycle_count(cycle_count), .last_latency(last_latency), .latency_valid(lat_valid)
  );

  assign dut_in_data = vec_rdata;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state        <= IDLE;
      rd_addr      <= '0;
      wr_addr      <= '0;
      beats_left   <= '0;
      dut_in_valid <= 1'b0;
      err_r        <= '0;
      res_r        <= '0;
      flush_cnt    <= '0;
    end else if (soft_reset) begin
      state        <= IDLE;
      dut_in_valid <= 1'b0;
      err_r        <= '0;
      res_r        <= '0;
      flush_cnt    <= '0;
    end else begin
      unique case (state)
        IDLE: begin
          dut_in_valid <= 1'b0;
          flush_cnt    <= '0;
          if (start) begin
            state        <= RUN;
            rd_addr      <= '0;
            wr_addr      <= '0;
            beats_left   <= vec_len;
            err_r        <= '0;
            res_r        <= '0;
            flush_cnt    <= '0;
            dut_in_valid <= (vec_len != 0);
          end
        end
        RUN: begin
          if (dut_in_valid && dut_in_ready) begin
            if (beats_left <= 1) begin
              dut_in_valid <= 1'b0;
              beats_left   <= '0;
            end else begin
              beats_left <= beats_left - 1;
              rd_addr    <= rd_addr + 1'b1;
            end
          end
          if (dut_out_valid) begin
            if (compare_en && (dut_out_data !== exp_rdata))
              err_r <= err_r + 1;
            res_r   <= res_r + 1;
            wr_addr <= wr_addr + 1'b1;
          end
          if (inputs_done) begin
            if (capture_full) begin
              if (res_r >= vec_len)
                state <= FINISH;
              else begin
                flush_cnt <= flush_cnt + 1;
                if (flush_cnt >= 32'(FLUSH_MAX))
                  state <= FINISH;
              end
            end else begin
              // Legacy smoke: finish on first out after inputs drain, or if enough outs.
              if (dut_out_valid || (res_r >= vec_len))
                state <= FINISH;
            end
          end
        end
        FINISH: begin
          dut_in_valid <= 1'b0;
          if (start) state <= IDLE;
        end
        default: state <= IDLE;
      endcase
    end
  end
endmodule
