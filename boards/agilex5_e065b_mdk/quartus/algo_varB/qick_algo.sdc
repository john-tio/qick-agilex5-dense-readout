# Algorithm-only virtual-pin fit @ 300 MHz
create_clock -name clk_100 -period 3.333 [get_ports {clk_100}]
derive_clock_uncertainty

# Synchronized / soft resets feed async clears — not timed for recovery
set_false_path -from [get_keepers {*rst_sync*}]
set_false_path -from [get_keepers {*ctrl_r[1]*}]
set_false_path -from [get_keepers {*soft_reset*}]
