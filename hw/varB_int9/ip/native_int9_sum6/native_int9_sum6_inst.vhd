	component native_int9_sum6 is
		port (
			ay      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- ay
			by      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- by
			ax      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- ax
			bx      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- bx
			cx      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- cx
			dx      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- dx
			cy      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- cy
			dy      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- dy
			ex      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- ex
			ey      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- ey
			fx      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- fx
			fy      : in  std_logic_vector(8 downto 0)  := (others => 'X'); -- fy
			clr0    : in  std_logic                     := 'X';             -- reset
			clr1    : in  std_logic                     := 'X';             -- reset
			clk     : in  std_logic                     := 'X';             -- clk
			ena     : in  std_logic_vector(2 downto 0)  := (others => 'X'); -- ena
			resulta : out std_logic_vector(63 downto 0)                     -- resulta
		);
	end component native_int9_sum6;

	u0 : component native_int9_sum6
		port map (
			ay      => CONNECTED_TO_ay,      --      ay.ay
			by      => CONNECTED_TO_by,      --      by.by
			ax      => CONNECTED_TO_ax,      --      ax.ax
			bx      => CONNECTED_TO_bx,      --      bx.bx
			cx      => CONNECTED_TO_cx,      --      cx.cx
			dx      => CONNECTED_TO_dx,      --      dx.dx
			cy      => CONNECTED_TO_cy,      --      cy.cy
			dy      => CONNECTED_TO_dy,      --      dy.dy
			ex      => CONNECTED_TO_ex,      --      ex.ex
			ey      => CONNECTED_TO_ey,      --      ey.ey
			fx      => CONNECTED_TO_fx,      --      fx.fx
			fy      => CONNECTED_TO_fy,      --      fy.fy
			clr0    => CONNECTED_TO_clr0,    --    clr0.reset
			clr1    => CONNECTED_TO_clr1,    --    clr1.reset
			clk     => CONNECTED_TO_clk,     --     clk.clk
			ena     => CONNECTED_TO_ena,     --     ena.ena
			resulta => CONNECTED_TO_resulta  -- resulta.resulta
		);

