// Avalon-MM (32-bit) → Agilex 5 HVIO IOPLL core_avl (9-bit addr, 8-bit data).
// No waitrequest; reads return via readdatavalid after 2 cycles.
module iopll_reconfig_slave (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        sel,
  input  logic [31:0] m_address,
  input  logic        m_read,
  input  logic        m_write,
  input  logic [31:0] m_writedata,
  output logic [31:0] m_readdata,
  output logic        m_readdatavalid,
  output logic        m_waitrequest,
  output logic [8:0]  core_avl_address,
  output logic        core_avl_read,
  output logic        core_avl_write,
  output logic [7:0]  core_avl_writedata,
  input  logic [7:0]  core_avl_readdata
);
  typedef enum logic [1:0] { IDLE, RD1, RD2 } st_t;
  st_t st;

  assign m_waitrequest = 1'b0;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st                 <= IDLE;
      core_avl_write     <= 1'b0;
      core_avl_read      <= 1'b0;
      core_avl_address   <= '0;
      core_avl_writedata <= '0;
      m_readdata         <= '0;
      m_readdatavalid    <= 1'b0;
    end else begin
      core_avl_write  <= 1'b0;
      core_avl_read   <= 1'b0;
      m_readdatavalid <= 1'b0;
      unique case (st)
        IDLE: begin
          if (sel && m_write) begin
            core_avl_write     <= 1'b1;
            core_avl_address   <= m_address[8:0];
            core_avl_writedata <= m_writedata[7:0];
          end else if (sel && m_read) begin
            core_avl_read    <= 1'b1;
            core_avl_address <= m_address[8:0];
            st <= RD1;
          end
        end
        RD1: st <= RD2;
        RD2: begin
          m_readdata      <= {24'd0, core_avl_readdata};
          m_readdatavalid <= 1'b1;
          st              <= IDLE;
        end
        default: st <= IDLE;
      endcase
    end
  end
endmodule
