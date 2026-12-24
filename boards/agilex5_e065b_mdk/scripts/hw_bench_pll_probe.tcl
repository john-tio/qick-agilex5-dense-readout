fconfigure stdout -buffering line
after 4000
puts "PLL_PROBE"
set masters [get_service_paths master]
set m ""
foreach x $masters { if {[string match "*phy_*" $x]} { set m $x; break } }
puts "USING=$m"
if {$m eq ""} { puts "NO_PHY"; exit 1 }
set cpath [claim_service master $m qick {{0 0x40000 READWRITE}}]
puts "CLAIMED"
# IOPLL reconfig window @ 0x30000 — same 100 MHz domain as JTAG (no fabric CDC)
foreach off {0x0 0x4 0x8 0x100} {
  set a [expr {0x30000 + $off}]
  puts "RD [format 0x%X $a]..."
  if {[catch {set v [master_read_32 $cpath $a 1]} err]} {
    puts "FAIL $err"; catch {close_service master $cpath}; exit 1
  }
  puts "VAL=[format 0x%08X $v]"
}
# Also retry fabric regs with short expectations
puts "FABRIC_CTRL..."
if {[catch {set v [master_read_32 $cpath 0x0 1]} err]} { puts "CTRL_FAIL $err" } else { puts "CTRL=[format 0x%08X $v]" }
puts "FABRIC_STATUS..."
# Use a timeout via after + bg? master_read blocks — just try once
if {[catch {set v [master_read_32 $cpath 0x4 1]} err]} { puts "STATUS_FAIL $err" } else { puts "STATUS=[format 0x%08X $v]" }
catch {close_service master $cpath}
puts "PLL_PROBE_DONE"
exit 0
