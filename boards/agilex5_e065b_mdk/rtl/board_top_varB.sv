// MK-A5E065BB32AEA PRQ — VarB with HVIO IOPLL (100→200) + dynamic reconfig.
// JTAG + PLL reconfig @ 100 MHz; QICK fabric @ IOPLL outclk (default 200 MHz; closed Fmax ~223).
module board_top_varB (
  input  logic clk_hvio_6a_100m,
  input  logic fpga_resetn,
  output logic gpio_led
);
  logic ninit_done;
  logic pll_rst, pll_locked, clk_fab;
  logic rst100_n_async, rst100_n;
  logic [2:0] rst100_sync;
  logic rstfab_n_async, rstfab_n;
  logic [2:0] rstfab_sync;

  logic [31:0] m_address, m_writedata, m_readdata;
  logic        m_read, m_write, m_readdatavalid, m_waitrequest;
  logic [3:0]  m_byteenable;
  logic        jtag_master_reset;

  logic [31:0] f_address, f_writedata, f_readdata;
  logic        f_read, f_write, f_readdatavalid, f_waitrequest;
  logic [3:0]  f_byteenable;

  logic        avs_write, avs_read, avs_readdatavalid;
  logic [7:0]  avs_address;
  logic [31:0] avs_writedata, avs_readdata;
  logic        host_we, exp_we;
  logic [11:0] host_addr, exp_addr, res_addr;
  logic [255:0] host_wdata, exp_wdata, res_rdata;
  logic [3:0]  user_led;

  logic        sel_pll, sel_diag, fab_gate;
  logic [31:0] pll_readdata, fab_m_readdata, diag_readdata;
  logic        pll_readdatavalid, pll_waitrequest;
  logic        fab_m_readdatavalid, fab_m_waitrequest;
  logic        diag_readdatavalid;
  logic [7:0]  core_avl_readdata, core_avl_writedata;
  logic [8:0]  core_avl_address;
  logic        core_avl_read, core_avl_write;

  reset_release u_reset_release (.ninit_done(ninit_done));

  // PLL stays held through Reset Release; JTAG/100 MHz host must NOT — otherwise
  // Avalon MM is dead until ninit_done clears and bring-up diag is unreachable.
  assign pll_rst        = (~fpga_resetn) | ninit_done;
  assign rst100_n_async = fpga_resetn;

  always_ff @(posedge clk_hvio_6a_100m or negedge rst100_n_async) begin
    if (!rst100_n_async) rst100_sync <= 3'b000;
    else                 rst100_sync <= {rst100_sync[1:0], 1'b1};
  end
  assign rst100_n = rst100_sync[2];

  sys_iopll u_iopll (
    .refclk             (clk_hvio_6a_100m),
    .rst                (pll_rst),
    .locked             (pll_locked),
    .outclk_0           (clk_fab),
    .core_avl_clk       (clk_hvio_6a_100m),
    .core_avl_address   (core_avl_address),
    .core_avl_read      (core_avl_read),
    .core_avl_readdata  (core_avl_readdata),
    .core_avl_write     (core_avl_write),
    .core_avl_writedata (core_avl_writedata)
  );

  assign rstfab_n_async = rst100_n & pll_locked;
  always_ff @(posedge clk_fab or negedge rstfab_n_async) begin
    if (!rstfab_n_async) rstfab_sync <= 3'b000;
    else                 rstfab_sync <= {rstfab_sync[1:0], 1'b1};
  end
  assign rstfab_n = rstfab_sync[2];

  jtag_avalon_master u_jtag (
    .clk_clk              (clk_hvio_6a_100m),
    .clk_reset_reset      (~rst100_n),
    .master_reset_reset   (jtag_master_reset),
    .master_address       (m_address),
    .master_readdata      (m_readdata),
    .master_read          (m_read),
    .master_write         (m_write),
    .master_writedata     (m_writedata),
    .master_waitrequest   (m_waitrequest),
    .master_readdatavalid (m_readdatavalid),
    .master_byteenable    (m_byteenable)
  );

  // 0x0003_xxxx = IOPLL reconfig (100 MHz)
  // 0x0004_xxxx = bring-up diag (100 MHz, no fabric CDC)
  assign sel_pll  = (m_address[31:16] == 16'h0003);
  assign sel_diag = (m_address[31:16] == 16'h0004);
  // Only cross to fabric when PLL is locked — otherwise CDC would hang forever
  // and stall the JTAG Avalon master (blocking even PLL/diag accesses).
  assign fab_gate = pll_locked & rst100_n & ~sel_pll & ~sel_diag;

  iopll_reconfig_slave u_pll_avs (
    .clk(clk_hvio_6a_100m), .rst_n(rst100_n), .sel(sel_pll),
    .m_address(m_address), .m_read(m_read), .m_write(m_write),
    .m_writedata(m_writedata),
    .m_readdata(pll_readdata), .m_readdatavalid(pll_readdatavalid),
    .m_waitrequest(pll_waitrequest),
    .core_avl_address(core_avl_address),
    .core_avl_read(core_avl_read), .core_avl_write(core_avl_write),
    .core_avl_writedata(core_avl_writedata),
    .core_avl_readdata(core_avl_readdata)
  );

  // Diag @ 0x40000: [0]=pll_locked [1]=ninit_done [2]=rst100_n [3]=fpga_resetn
  // Must ACK even if rst100_n is low — waitrequest=0 with no RVALID wedges JTAG.
  always_ff @(posedge clk_hvio_6a_100m) begin
    diag_readdatavalid <= 1'b0;
    if (sel_diag && m_read) begin
      diag_readdata <= {28'd0, fpga_resetn, rst100_n, ninit_done, pll_locked};
      diag_readdatavalid <= 1'b1;
    end
  end

  // When fabric gated off, complete MM reads locally so JTAG never wedges
  logic        ungated_rvalid;
  logic [31:0] ungated_rdata;
  always_ff @(posedge clk_hvio_6a_100m or negedge rst100_n) begin
    if (!rst100_n) begin
      ungated_rvalid <= 1'b0;
      ungated_rdata  <= '0;
    end else begin
      ungated_rvalid <= 1'b0;
      if (m_read && !sel_pll && !sel_diag && !pll_locked) begin
        ungated_rdata  <= 32'hDEAD_1000; // fabric not ready
        ungated_rvalid <= 1'b1;
      end
    end
  end

  avalon_mm_cdc u_cdc (
    .m_clk(clk_hvio_6a_100m), .m_rst_n(rst100_n),
    .m_address(m_address),
    .m_read(m_read && fab_gate),
    .m_write(m_write && fab_gate),
    .m_writedata(m_writedata), .m_byteenable(m_byteenable),
    .m_readdata(fab_m_readdata),
    .m_readdatavalid(fab_m_readdatavalid),
    .m_waitrequest(fab_m_waitrequest),
    .s_clk(clk_fab), .s_rst_n(rstfab_n),
    .s_address(f_address), .s_read(f_read), .s_write(f_write),
    .s_writedata(f_writedata), .s_byteenable(f_byteenable),
    .s_readdata(f_readdata), .s_readdatavalid(f_readdatavalid),
    .s_waitrequest(f_waitrequest)
  );

  assign m_waitrequest = sel_pll  ? pll_waitrequest :
                         sel_diag ? 1'b0 :
                         (!pll_locked) ? 1'b0 :
                         fab_m_waitrequest;
  assign m_readdata = sel_pll  ? pll_readdata :
                      sel_diag ? diag_readdata :
                      (!pll_locked) ? ungated_rdata :
                      fab_m_readdata;
  assign m_readdatavalid = sel_pll  ? pll_readdatavalid :
                           sel_diag ? diag_readdatavalid :
                           (!pll_locked) ? ungated_rvalid :
                           fab_m_readdatavalid;

  avalon_host_bridge u_bridge (
    .clk(clk_fab), .rst_n(rstfab_n),
    .m_address(f_address), .m_read(f_read), .m_write(f_write),
    .m_writedata(f_writedata), .m_byteenable(f_byteenable),
    .m_readdata(f_readdata), .m_readdatavalid(f_readdatavalid),
    .m_waitrequest(f_waitrequest),
    .avs_write(avs_write), .avs_read(avs_read), .avs_address(avs_address),
    .avs_writedata(avs_writedata), .avs_readdata(avs_readdata),
    .avs_readdatavalid(avs_readdatavalid),
    .host_we(host_we), .host_addr(host_addr), .host_wdata(host_wdata),
    .exp_we(exp_we), .exp_addr(exp_addr), .exp_wdata(exp_wdata),
    .res_addr(res_addr), .res_rdata(res_rdata)
  );

  bench_top_varB u_bench (
    .clk_100(clk_fab),
    .cpu_reset_n(rstfab_n),
    .user_led(user_led),
    .avs_write(avs_write), .avs_read(avs_read), .avs_address(avs_address),
    .avs_writedata(avs_writedata), .avs_readdata(avs_readdata),
    .avs_readdatavalid(avs_readdatavalid),
    .host_we(host_we), .host_addr(host_addr), .host_wdata(host_wdata),
    .exp_we(exp_we), .exp_addr(exp_addr), .exp_wdata(exp_wdata),
    .res_addr(res_addr), .res_rdata(res_rdata)
  );

  assign gpio_led = user_led[0] & pll_locked;
endmodule
