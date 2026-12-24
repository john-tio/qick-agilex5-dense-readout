// SSR-style 64-point radix-2 DIF FFT, 8-parallel streaming I/O.
// Buffer is banked [bank=addr[5:3]][lo=addr[2:0]] so sample fetch and
// writeback never see a flat 64:1 fabric mux. Write is split ST_WRA/ST_WRB
// (ia then ib) to cut concurrent CE fanout. Index/twiddle pipelined:
// ST_IDX -> ST_TW -> ST_ROW -> ST_SAMP -> ST_FIRE -> ST_WAITMAC -> ST_WRA/B.
module ssr_fft_8x64 (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         in_valid,
  output logic         in_ready,
  input  logic [255:0] in_data,
  output logic         out_valid,
  input  logic         out_ready,
  output logic [255:0] out_data
);
  import qick_pkg::*;

  typedef enum logic [3:0] {
    ST_COLLECT = 4'd0,
    ST_IDX     = 4'd1,
    ST_TW      = 4'd2,
    ST_ROW     = 4'd3,
    ST_SAMP    = 4'd4,
    ST_FIRE    = 4'd5,
    ST_WAITMAC = 4'd6,
    ST_WRA     = 4'd7,
    ST_WRB     = 4'd8,
    ST_EMIT    = 4'd9
  } state_t;

  state_t state;

  // banked sample memory: [addr[5:3]][addr[2:0]]
  logic signed [15:0] bank_r [0:7][0:7];
  logic signed [15:0] bank_i [0:7][0:7];
  logic [2:0]         collect_cnt, emit_cnt, stage, micro;
  logic [2:0]         stage_q, micro_q;

  logic               mac_vi;
  logic signed [15:0] mac_yr [0:3], mac_yi [0:3];
  logic               mac_vo [0:3];

  logic [5:0]         idx_a [0:3], idx_b [0:3], tw_k [0:3];
  logic [5:0]         tw_k_r [0:3];
  logic signed [15:0] tw_c [0:3], tw_s [0:3];

  logic signed [15:0] ar_r [0:3], ai_r [0:3], br_r [0:3], bi_r [0:3];
  logic signed [15:0] twc_r [0:3], tws_r [0:3];
  logic [5:0]         ia_r [0:3], ib_r [0:3];
  logic [2:0]         ia_lo [0:3], ib_lo [0:3], ia_bk [0:3], ib_bk [0:3];
  logic [2:0]         ia_bk2 [0:3], ib_bk2 [0:3];

  logic signed [15:0] row_ar [0:3][0:7], row_ai [0:3][0:7];
  logic signed [15:0] row_br [0:3][0:7], row_bi [0:3][0:7];

  logic signed [15:0] a_r0 [0:3], a_i0 [0:3], a_r1 [0:3], a_i1 [0:3], a_r2 [0:3], a_i2 [0:3];
  logic [5:0]         ia0 [0:3], ib0 [0:3], ia1 [0:3], ib1 [0:3], ia2 [0:3], ib2 [0:3];

  logic [2:0]         wr_ia_bk [0:3], wr_ia_lo [0:3], wr_ib_bk [0:3], wr_ib_lo [0:3];
  logic signed [15:0] wr_ar [0:3], wr_ai [0:3], wr_br [0:3], wr_bi [0:3];

  logic [5:0] span, pair, block, j, base;
  integer u, bi, bk;

  assign in_ready = (state == ST_COLLECT);

  genvar g;
  generate
    for (g = 0; g < 4; g++) begin : g_bf
      twiddle_rom64 u_tw (.k(tw_k_r[g]), .cos_o(tw_c[g]), .sin_o(tw_s[g]));
      dsp_complex_mac #(.W(16)) u_mac (
        .clk(clk), .rst_n(rst_n), .valid_i(mac_vi),
        .ar(br_r[g]), .ai(bi_r[g]),
        .br(twc_r[g]), .bi(tws_r[g]),
        .cr(16'sd0), .ci(16'sd0),
        .valid_o(mac_vo[g]), .yr(mac_yr[g]), .yi(mac_yi[g])
      );
    end
  endgenerate

  always_comb begin
    span = 6'd32 >> stage_q;
    for (u = 0; u < 4; u++) begin
      pair  = {micro_q, u[1:0]};
      j     = pair & (span - 6'd1);
      block = pair >> (5 - stage_q);
      base  = block << (6 - stage_q);
      idx_a[u] = base + j;
      idx_b[u] = base + j + span;
      tw_k[u]  = j << stage_q;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (u = 0; u < 4; u++) begin
        a_r0[u] <= '0; a_i0[u] <= '0;
        a_r1[u] <= '0; a_i1[u] <= '0;
        a_r2[u] <= '0; a_i2[u] <= '0;
        ia0[u] <= '0; ib0[u] <= '0;
        ia1[u] <= '0; ib1[u] <= '0;
        ia2[u] <= '0; ib2[u] <= '0;
      end
    end else begin
      for (u = 0; u < 4; u++) begin
        a_r2[u] <= a_r1[u];
        a_i2[u] <= a_i1[u];
        ia2[u]  <= ia1[u];
        ib2[u]  <= ib1[u];
        a_r1[u] <= a_r0[u];
        a_i1[u] <= a_i0[u];
        ia1[u]  <= ia0[u];
        ib1[u]  <= ib0[u];
        if (mac_vi) begin
          a_r0[u] <= ar_r[u];
          a_i0[u] <= ai_r[u];
          ia0[u]  <= ia_r[u];
          ib0[u]  <= ib_r[u];
        end
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state       <= ST_COLLECT;
      collect_cnt <= '0;
      emit_cnt    <= '0;
      stage       <= '0;
      micro       <= '0;
      stage_q     <= '0;
      micro_q     <= '0;
      mac_vi      <= 1'b0;
      out_valid   <= 1'b0;
      out_data    <= '0;
      for (u = 0; u < 4; u++) begin
        ar_r[u] <= '0; ai_r[u] <= '0; br_r[u] <= '0; bi_r[u] <= '0;
        twc_r[u] <= '0; tws_r[u] <= '0; tw_k_r[u] <= '0;
        ia_r[u] <= '0; ib_r[u] <= '0;
        ia_lo[u] <= '0; ib_lo[u] <= '0; ia_bk[u] <= '0; ib_bk[u] <= '0;
        ia_bk2[u] <= '0; ib_bk2[u] <= '0;
        wr_ia_bk[u] <= '0; wr_ia_lo[u] <= '0;
        wr_ib_bk[u] <= '0; wr_ib_lo[u] <= '0;
        wr_ar[u] <= '0; wr_ai[u] <= '0; wr_br[u] <= '0; wr_bi[u] <= '0;
        for (bk = 0; bk < 8; bk++) begin
          row_ar[u][bk] <= '0; row_ai[u][bk] <= '0;
          row_br[u][bk] <= '0; row_bi[u][bk] <= '0;
        end
      end
      for (bk = 0; bk < 8; bk++)
        for (bi = 0; bi < 8; bi++) begin
          bank_r[bk][bi] <= '0;
          bank_i[bk][bi] <= '0;
        end
    end else begin
      mac_vi <= 1'b0;
      unique case (state)
        ST_COLLECT: begin
          out_valid <= 1'b0;
          if (in_valid) begin
            for (bi = 0; bi < LANES; bi++) begin
              // addr = {collect_cnt, lane} → bank=collect_cnt, lo=lane
              bank_r[collect_cnt][bi[2:0]] <= in_data[bi*32 +: 16];
              bank_i[collect_cnt][bi[2:0]] <= in_data[bi*32+16 +: 16];
            end
            if (collect_cnt == 3'd7) begin
              collect_cnt <= '0;
              stage       <= '0;
              micro       <= '0;
              stage_q     <= '0;
              micro_q     <= '0;
              state       <= ST_IDX;
            end else
              collect_cnt <= collect_cnt + 1'b1;
          end
        end

        ST_IDX: begin
          for (u = 0; u < 4; u++) begin
            ia_r[u]   <= idx_a[u];
            ib_r[u]   <= idx_b[u];
            ia_lo[u]  <= idx_a[u][2:0];
            ib_lo[u]  <= idx_b[u][2:0];
            ia_bk[u]  <= idx_a[u][5:3];
            ib_bk[u]  <= idx_b[u][5:3];
            tw_k_r[u] <= tw_k[u];
          end
          state <= ST_TW;
        end

        ST_TW: begin
          for (u = 0; u < 4; u++) begin
            twc_r[u] <= tw_c[u];
            tws_r[u] <= tw_s[u];
          end
          state <= ST_ROW;
        end

        ST_ROW: begin
          for (u = 0; u < 4; u++) begin
            ia_bk2[u] <= ia_bk[u];
            ib_bk2[u] <= ib_bk[u];
            for (bk = 0; bk < 8; bk++) begin
              row_ar[u][bk] <= bank_r[bk][ia_lo[u]];
              row_ai[u][bk] <= bank_i[bk][ia_lo[u]];
              row_br[u][bk] <= bank_r[bk][ib_lo[u]];
              row_bi[u][bk] <= bank_i[bk][ib_lo[u]];
            end
          end
          state <= ST_SAMP;
        end

        ST_SAMP: begin
          for (u = 0; u < 4; u++) begin
            ar_r[u] <= row_ar[u][ia_bk2[u]];
            ai_r[u] <= row_ai[u][ia_bk2[u]];
            br_r[u] <= row_br[u][ib_bk2[u]];
            bi_r[u] <= row_bi[u][ib_bk2[u]];
          end
          state <= ST_FIRE;
        end

        ST_FIRE: begin
          mac_vi <= 1'b1;
          state  <= ST_WAITMAC;
        end

        ST_WAITMAC: begin
          if (mac_vo[0]) begin
            for (u = 0; u < 4; u++) begin
              wr_ia_bk[u] <= ia2[u][5:3];
              wr_ia_lo[u] <= ia2[u][2:0];
              wr_ib_bk[u] <= ib2[u][5:3];
              wr_ib_lo[u] <= ib2[u][2:0];
              wr_ar[u]    <= a_r2[u] + mac_yr[u];
              wr_ai[u]    <= a_i2[u] + mac_yi[u];
              wr_br[u]    <= a_r2[u] - mac_yr[u];
              wr_bi[u]    <= a_i2[u] - mac_yi[u];
            end
            state <= ST_WRA;
          end
        end

        ST_WRA: begin
          for (u = 0; u < 4; u++) begin
            bank_r[wr_ia_bk[u]][wr_ia_lo[u]] <= wr_ar[u];
            bank_i[wr_ia_bk[u]][wr_ia_lo[u]] <= wr_ai[u];
          end
          state <= ST_WRB;
        end

        ST_WRB: begin
          for (u = 0; u < 4; u++) begin
            bank_r[wr_ib_bk[u]][wr_ib_lo[u]] <= wr_br[u];
            bank_i[wr_ib_bk[u]][wr_ib_lo[u]] <= wr_bi[u];
          end
          if (micro == 3'd7) begin
            micro <= '0;
            if (stage == 3'd5) begin
              emit_cnt <= '0;
              state    <= ST_EMIT;
            end else begin
              stage   <= stage + 1'b1;
              stage_q <= stage + 1'b1;
              micro_q <= '0;
              state   <= ST_IDX;
            end
          end else begin
            micro   <= micro + 1'b1;
            micro_q <= micro + 1'b1;
            stage_q <= stage;
            state   <= ST_IDX;
          end
        end

        ST_EMIT: begin
          if (out_ready || !out_valid) begin
            out_valid <= 1'b1;
            for (bi = 0; bi < LANES; bi++) begin
              out_data[bi*32 +: 16]    <= bank_r[emit_cnt][bi[2:0]];
              out_data[bi*32+16 +: 16] <= bank_i[emit_cnt][bi[2:0]];
            end
            if (emit_cnt == 3'd7) begin
              emit_cnt <= '0;
              state    <= ST_COLLECT;
            end else
              emit_cnt <= emit_cnt + 1'b1;
          end
        end

        default: state <= ST_COLLECT;
      endcase
    end
  end
endmodule
