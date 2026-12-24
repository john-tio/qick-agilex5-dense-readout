// Avalon-MM clock crossing: master domain (m_*) → slave domain (s_*).
// One outstanding transaction.
//
// Handshake: toggle-style req/ack with payload held stable while req!=ack
// (level compare in each domain after 2FF sync). Read data is captured in the
// slave domain and transferred back with the same ack edge so the master
// never samples stale rdata.
//
// Fix vs prior FSM: SWAIT used to set ack on s_readdatavalid then only return
// to SI inside that same branch. After the 1-cycle valid pulse, the slave
// stayed in SWAIT with ack stuck high → master never saw a new rising ack on
// the next beat (CTRL read "worked", STATUS hung). Observed on MDK HW.
module avalon_mm_cdc (
  input  logic        m_clk,
  input  logic        m_rst_n,
  input  logic [31:0] m_address,
  input  logic        m_read,
  input  logic        m_write,
  input  logic [31:0] m_writedata,
  input  logic [3:0]  m_byteenable,
  output logic [31:0] m_readdata,
  output logic        m_readdatavalid,
  output logic        m_waitrequest,

  input  logic        s_clk,
  input  logic        s_rst_n,
  output logic [31:0] s_address,
  output logic        s_read,
  output logic        s_write,
  output logic [31:0] s_writedata,
  output logic [3:0]  s_byteenable,
  input  logic [31:0] s_readdata,
  input  logic        s_readdatavalid,
  input  logic        s_waitrequest
);
  // ---- shared toggle handshake + payload (master-written, slave-read) ----
  logic        req_tog;       // master toggles to launch
  logic        ack_tog;       // slave toggles to complete
  logic        is_wr;
  logic [31:0] addr_h, wdata_h, rdata_h;
  logic [3:0]  be_h;

  // Master view of ack
  logic ack_meta, ack_sync, ack_sync_d;
  // Slave view of req
  logic req_meta, req_sync, req_sync_d;

  typedef enum logic [1:0] { M_IDLE, M_WAIT, M_RSP } mst_t;
  mst_t mst;

  typedef enum logic [1:0] { S_IDLE, S_ISSUE, S_WAIT } sst_t;
  sst_t sst;

  // ---------------- master domain ----------------
  always_ff @(posedge m_clk or negedge m_rst_n) begin
    if (!m_rst_n) begin
      mst           <= M_IDLE;
      req_tog       <= 1'b0;
      is_wr         <= 1'b0;
      addr_h        <= '0;
      wdata_h       <= '0;
      be_h          <= '0;
      rdata_h       <= '0;
      m_readdata    <= '0;
      m_readdatavalid <= 1'b0;
      ack_meta      <= 1'b0;
      ack_sync      <= 1'b0;
      ack_sync_d    <= 1'b0;
    end else begin
      ack_meta   <= ack_tog;
      ack_sync   <= ack_meta;
      ack_sync_d <= ack_sync;
      m_readdatavalid <= 1'b0;

      unique case (mst)
        M_IDLE: begin
          if (m_read || m_write) begin
            addr_h  <= m_address;
            wdata_h <= m_writedata;
            be_h    <= m_byteenable;
            is_wr   <= m_write;
            req_tog <= ~req_tog;
            mst     <= M_WAIT;
          end
        end
        M_WAIT: begin
          // Done when synced ack catches the toggled req
          if (ack_sync == req_tog && ack_sync_d != ack_sync) begin
            if (is_wr) begin
              mst <= M_IDLE;
            end else begin
              rdata_h <= rdata_s_q; // held stable from slave before ack toggle
              mst     <= M_RSP;
            end
          end
        end
        M_RSP: begin
          m_readdata      <= rdata_h;
          m_readdatavalid <= 1'b1;
          mst             <= M_IDLE;
        end
        default: mst <= M_IDLE;
      endcase
    end
  end

  assign m_waitrequest = (mst != M_IDLE);

  // Return data: slave updates rdata_s_q before toggling ack; master samples
  // after seeing ack toggle (2FF), so rdata_s_q has been stable for >=2 m_clk.
  logic [31:0] rdata_s_q;

  // ---------------- slave domain ----------------
  always_ff @(posedge s_clk or negedge s_rst_n) begin
    if (!s_rst_n) begin
      req_meta   <= 1'b0;
      req_sync   <= 1'b0;
      req_sync_d <= 1'b0;
      sst        <= S_IDLE;
      ack_tog    <= 1'b0;
      s_read     <= 1'b0;
      s_write    <= 1'b0;
      s_address  <= '0;
      s_writedata <= '0;
      s_byteenable <= '0;
      rdata_s_q  <= '0;
    end else begin
      req_meta   <= req_tog;
      req_sync   <= req_meta;
      req_sync_d <= req_sync;
      s_read     <= 1'b0;
      s_write    <= 1'b0;

      unique case (sst)
        S_IDLE: begin
          if (req_sync != ack_tog && req_sync != req_sync_d) begin
            // New request: payload (addr/wdata/is_wr/be) held by master
            s_address    <= addr_h;
            s_writedata  <= wdata_h;
            s_byteenable <= be_h;
            sst          <= S_ISSUE;
          end
        end
        S_ISSUE: begin
          if (!s_waitrequest) begin
            s_write <= is_wr;
            s_read  <= ~is_wr;
            sst     <= S_WAIT;
          end
        end
        S_WAIT: begin
          if (is_wr) begin
            // Write posted: complete handshake
            ack_tog <= req_sync;
            sst     <= S_IDLE;
          end else if (s_readdatavalid) begin
            // Capture data BEFORE ack so master samples stable rdata_s_q
            rdata_s_q <= s_readdata;
            ack_tog   <= req_sync;
            sst       <= S_IDLE;
          end
        end
        default: sst <= S_IDLE;
      endcase
    end
  end
endmodule
