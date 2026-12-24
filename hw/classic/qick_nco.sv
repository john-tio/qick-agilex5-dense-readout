// Phase-accumulator NCO with a compact 64-entry sine LUT (synthesis-friendly).
// Index is registered before the LUT so CSR poff → cos/sin is never a
// single-cycle add+ROM path (was Fmax-critical at 300 MHz).
module qick_nco #(
  parameter int PHASE_W = 32,
  parameter int OUT_W   = 16
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    enable,
  input  logic [PHASE_W-1:0]      pinc,
  input  logic [PHASE_W-1:0]      poff,
  output logic signed [OUT_W-1:0] cos_o,
  output logic signed [OUT_W-1:0] sin_o,
  output logic                    valid_o
);
  localparam logic signed [15:0] SINE [0:63] = '{
     16'sd0,      16'sd3212,   16'sd6393,   16'sd9512,   16'sd12540,  16'sd15447,  16'sd18205,  16'sd20788,
     16'sd23170,  16'sd25330,  16'sd27246,  16'sd28899,  16'sd30274,  16'sd31357,  16'sd32138,  16'sd32610,
     16'sd32767,  16'sd32610,  16'sd32138,  16'sd31357,  16'sd30274,  16'sd28899,  16'sd27246,  16'sd25330,
     16'sd23170,  16'sd20788,  16'sd18205,  16'sd15447,  16'sd12540,  16'sd9512,   16'sd6393,   16'sd3212,
     16'sd0,     -16'sd3212,  -16'sd6393,  -16'sd9512,  -16'sd12540, -16'sd15447, -16'sd18205, -16'sd20788,
    -16'sd23170, -16'sd25330, -16'sd27246, -16'sd28899, -16'sd30274, -16'sd31357, -16'sd32138, -16'sd32610,
    -16'sd32767, -16'sd32610, -16'sd32138, -16'sd31357, -16'sd30274, -16'sd28899, -16'sd27246, -16'sd25330,
    -16'sd23170, -16'sd20788, -16'sd18205, -16'sd15447, -16'sd12540, -16'sd9512,  -16'sd6393,  -16'sd3212
  };

  logic [PHASE_W-1:0] phase_r;
  logic [5:0]         idx_s_r, idx_c_r;
  logic               v0, v1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      phase_r <= '0;
      idx_s_r <= '0;
      idx_c_r <= '0;
      cos_o   <= '0;
      sin_o   <= '0;
      v0      <= 1'b0;
      v1      <= 1'b0;
      valid_o <= 1'b0;
    end else begin
      v0 <= enable;
      if (enable)
        phase_r <= phase_r + pinc;

      // Stage 1: register LUT addresses (phase + poff)
      idx_s_r <= (phase_r + poff) >> (PHASE_W - 6);
      idx_c_r <= ((phase_r + poff) >> (PHASE_W - 6)) + 6'd16;
      v1      <= v0;

      // Stage 2: LUT
      sin_o   <= SINE[idx_s_r];
      cos_o   <= SINE[idx_c_r];
      valid_o <= v1;
    end
  end
endmodule
