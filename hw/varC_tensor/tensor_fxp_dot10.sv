// TENSOR_FXP 10-element INT8 dual-dot wrapper.
// USE_NATIVE_IP=1 instantiates qsys-generated native_tensor_fxp
// (Native AI Optimized DSP Agilex FPGA IP, dsp_mode=TENSOR_FXP).
module tensor_fxp_dot10 #(
  parameter bit USE_NATIVE_IP = 0
) (
  input  logic               clk,
  input  logic               rst_n,
  input  logic               valid_i,
  input  logic signed [79:0] act_pack,   // act[0] in [7:0] ... act[9] in [79:72]
  input  logic               load_w,
  input  logic               load_bank,  // 0 -> load_bb_one, 1 -> load_bb_two
  input  logic signed [79:0] w0_pack,
  input  logic signed [79:0] w1_pack,
  input  logic               buf_sel,
  output logic               valid_o,
  output logic signed [31:0] dot0,
  output logic signed [31:0] dot1
);
  logic signed [7:0] act [0:9];
  logic signed [7:0] w0  [0:9];
  logic signed [7:0] w1  [0:9];
  logic signed [7:0] bank0_a [0:9];
  logic signed [7:0] bank0_b [0:9];
  logic signed [7:0] bank1_a [0:9];
  logic signed [7:0] bank1_b [0:9];

  always_comb begin
    for (int i = 0; i < 10; i++) begin
      act[i] = act_pack[i*8 +: 8];
      w0[i]  = w0_pack[i*8 +: 8];
      w1[i]  = w1_pack[i*8 +: 8];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < 10; i++) begin
        bank0_a[i] <= '0; bank0_b[i] <= '0;
        bank1_a[i] <= '0; bank1_b[i] <= '0;
      end
    end else if (load_w) begin
      if (!load_bank) begin
        for (int i = 0; i < 10; i++) begin
          bank0_a[i] <= w0[i];
          bank0_b[i] <= w1[i];
        end
      end else begin
        for (int i = 0; i < 10; i++) begin
          bank1_a[i] <= w0[i];
          bank1_b[i] <= w1[i];
        end
      end
    end
  end

  generate
    if (USE_NATIVE_IP) begin : g_ip
      // Mux data_in: weights during load, activations during compute.
      // Col1 weights = w0, col2 weights = w1 (same data_in vector per load pulse;
      // sequential load_bb_one then load_bb_two if banks differ — here both banks
      // get the same FIR coeffs via two load pulses from the parent).
      logic signed [7:0] din [1:10];
      logic              load_one, load_two;

      always_comb begin
        load_one = load_w && !load_bank;
        load_two = load_w &&  load_bank;
        if (load_w) begin
          // Preload weight vector on data_in (FIR coeffs for both columns).
          for (int i = 0; i < 10; i++)
            din[i+1] = w0[i];
        end else begin
          for (int i = 0; i < 10; i++)
            din[i+1] = act[i];
        end
      end

      native_tensor_fxp u_dsp (
        .clk          (clk),
        .clr0         (~rst_n),
        .clr1         (~rst_n),
        .load_bb_one  (load_one),
        .load_bb_two  (load_two),
        .load_buf_sel (buf_sel),
        .data_in_1    (din[1]),
        .data_in_2    (din[2]),
        .data_in_3    (din[3]),
        .data_in_4    (din[4]),
        .data_in_5    (din[5]),
        .data_in_6    (din[6]),
        .data_in_7    (din[7]),
        .data_in_8    (din[8]),
        .data_in_9    (din[9]),
        .data_in_10   (din[10]),
        .fxp32_col_1  (dot0),
        .fxp32_col_2  (dot1)
      );

      // Typical tensor pipeline depth; adjust after STA if needed.
      logic [4:0] vpipe;
      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) vpipe <= '0;
        else        vpipe <= {vpipe[3:0], valid_i && !load_w};
      end
      assign valid_o = vpipe[4];
    end else begin : g_beh
      logic signed [31:0] acc0, acc1;
      logic               v1, v2;
      always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          acc0 <= '0; acc1 <= '0; dot0 <= '0; dot1 <= '0;
          v1 <= 1'b0; v2 <= 1'b0; valid_o <= 1'b0;
        end else begin
          acc0 = 32'sd0;
          acc1 = 32'sd0;
          if (valid_i) begin
            for (int i = 0; i < 10; i++) begin
              if (!buf_sel) begin
                acc0 += 32'(act[i]) * 32'(bank0_a[i]);
                acc1 += 32'(act[i]) * 32'(bank0_b[i]);
              end else begin
                acc0 += 32'(act[i]) * 32'(bank1_a[i]);
                acc1 += 32'(act[i]) * 32'(bank1_b[i]);
              end
            end
          end
          dot0    <= acc0;
          dot1    <= acc1;
          v1      <= valid_i;
          v2      <= v1;
          valid_o <= v2;
        end
      end
    end
  endgenerate
endmodule
