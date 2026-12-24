// Common parameters and streaming helpers for QICK-on-Agilex5.
package qick_pkg;
  localparam int SAMPLE_W   = 16;
  localparam int IQ_W       = 32;   // {Q[15:0], I[15:0]} or {imag, real}
  localparam int LANES      = 8;    // parallel ADC/DAC lanes (QICK-like SSR)
  localparam int BUS_W      = LANES * IQ_W;
  localparam int FFT_N      = 64;   // full SSR FFT size (8-parallel, 6 radix-2 stages)
  localparam int FFT_STAGES = 6;    // log2(FFT_N)
  localparam int FIR_TAPS   = 16;   // legacy table size; active lanes use 10 taps
  localparam int TENSOR_K   = 10;   // INT8 elements per TENSOR_FXP dot product
  localparam int VEC_DEPTH  = 4096; // harness vector RAM depth (samples/frames)
  localparam int ADDR_W     = 12;

  // Shared 10-tap polyphase FIR prototype (varA INT16).
  // B/C packs are full-scale matched quantizations of the same shape:
  //   FIR_COEFF9[i] = round(FIR_COEFF16[i] * 255 / 1400)  // INT9
  //   FIR_COEFF8[i] = round(FIR_COEFF16[i] * 127 / 1400)  // INT8
  // FIR lanes ASR (B/C>>>5) toward VarA acc[30:15] level.
  // VarB MF: matched INT16→INT9 (×255/1400 mul-shift, registered).
  // VarC MF: matched INT16→INT8 (×127/1400 mul-shift @ load), sat(ASR6), out>>>4.
  localparam logic signed [15:0] FIR_COEFF16 [0:9] = '{
    16'sd50, 16'sd120, 16'sd250, 16'sd500, 16'sd800,
    16'sd1100, 16'sd1300, 16'sd1400, 16'sd1300, 16'sd1100
  };
  localparam logic signed [8:0] FIR_COEFF9 [0:9] = '{
    9'sd9, 9'sd22, 9'sd46, 9'sd91, 9'sd146,
    9'sd200, 9'sd237, 9'sd255, 9'sd237, 9'sd200
  };
  localparam logic signed [7:0] FIR_COEFF8 [0:9] = '{
    8'sd5, 8'sd11, 8'sd23, 8'sd45, 8'sd73,
    8'sd100, 8'sd118, 8'sd127, 8'sd118, 8'sd100
  };
endpackage
