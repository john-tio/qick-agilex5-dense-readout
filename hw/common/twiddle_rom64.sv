// Q1.15 twiddles W_64^k = cos(2*pi*k/64) - j*sin(2*pi*k/64), k=0..63
module twiddle_rom64 (
  input  logic        [5:0]         k,
  output logic signed [15:0]        cos_o,
  output logic signed [15:0]        sin_o
);
  // sin(2*pi*k/64) table; cos(k)=sin(k+16)
  localparam logic signed [15:0] S [0:63] = '{
     16'sd0,      16'sd3212,   16'sd6393,   16'sd9512,
     16'sd12540,  16'sd15447,  16'sd18205,  16'sd20788,
     16'sd23170,  16'sd25330,  16'sd27246,  16'sd28899,
     16'sd30274,  16'sd31357,  16'sd32138,  16'sd32610,
     16'sd32767,  16'sd32610,  16'sd32138,  16'sd31357,
     16'sd30274,  16'sd28899,  16'sd27246,  16'sd25330,
     16'sd23170,  16'sd20788,  16'sd18205,  16'sd15447,
     16'sd12540,  16'sd9512,   16'sd6393,   16'sd3212,
     16'sd0,     -16'sd3212,  -16'sd6393,  -16'sd9512,
    -16'sd12540, -16'sd15447, -16'sd18205, -16'sd20788,
    -16'sd23170, -16'sd25330, -16'sd27246, -16'sd28899,
    -16'sd30274, -16'sd31357, -16'sd32138, -16'sd32610,
    -16'sd32767, -16'sd32610, -16'sd32138, -16'sd31357,
    -16'sd30274, -16'sd28899, -16'sd27246, -16'sd25330,
    -16'sd23170, -16'sd20788, -16'sd18205, -16'sd15447,
    -16'sd12540, -16'sd9512,  -16'sd6393,  -16'sd3212
  };
  logic [5:0] ks, kc;
  assign ks = k;
  assign kc = k + 6'd16;
  // W = cos - j*sin  => cos_o = S[k+16], sin_o = -S[k] for e^{-j}
  assign cos_o = S[kc];
  assign sin_o = -S[ks];
endmodule
