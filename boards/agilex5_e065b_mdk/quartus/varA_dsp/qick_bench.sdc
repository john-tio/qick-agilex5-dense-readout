# 300 MHz DUT clock (virtual) — ~3.333 ns period
create_clock -name clk_100 -period 3.333 [get_ports {clk_100}]
derive_clock_uncertainty
