# MK-A5E065BB32AEA — board + IOPLL clock domains
# IP SDC creates (instance u_iopll):
#   *|sys_iopll*_refclk   (100 MHz on clk_hvio_6a_100m)
#   *|sys_iopll*_clk_fab  (variant fabric rate: A=125, B=200, C=200 MHz)

set_clock_groups -asynchronous \
  -group [get_clocks {*sys_iopll*_refclk *tennm_ph2_iopll|ref_clk0}] \
  -group [get_clocks {*sys_iopll*_clk_fab}]

set_false_path -from [get_ports {fpga_resetn}]
set_false_path -to   [get_ports {gpio_led}]

set_false_path -to [get_keepers {*u_cdc|*_meta*}]
set_false_path -to [get_keepers {*u_cdc|*_sync*}]
set_false_path -to [get_keepers {*rst100_sync*}]
set_false_path -to [get_keepers {*rstfab_sync*}]

set_false_path -from [get_keepers {*rstfab_sync*}]
set_false_path -from [get_keepers {*rst100_sync*}]
set_false_path -from [get_keepers {*u_iopll*|*locked*}]

set_false_path -from [get_keepers {*ctrl_r[1]*}]
set_false_path -from [get_keepers {*soft_reset*}]
set_false_path -from [get_keepers {*rst_sync*}]
set_false_path -from [get_keepers {*u_bench|rst_n*}]

derive_clock_uncertainty
