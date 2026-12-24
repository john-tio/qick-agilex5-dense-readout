fconfigure stdout -buffering line
after 10000
puts "GO"
foreach t {master jtag_debug sld device} {
  if {[catch {set p [get_service_paths $t]} err]} {
    puts "TYPE_$t=ERR $err"
  } else {
    puts "TYPE_$t=[llength $p]"
    foreach x $p { puts "  $x" }
  }
}
set m ""
foreach x [get_service_paths master] { if {[string match "*phy_*" $x]} { set m $x } }
if {$m eq ""} { puts "NO_PHY"; exit 1 }
if {[catch {set c [claim_service master $m qick {{0 0x40000 READWRITE}}]} err]} {
  puts "CLAIM_FAIL=$err"; exit 1
}
puts "CLAIMED"
# PLL first (no fabric CDC)
if {[catch {set v [master_read_32 $c 0x30000 1]} err]} { puts "PLL_FAIL=$err"; exit 1 }
puts "PLL0=[format 0x%08X $v]"
if {[catch {set v [master_read_32 $c 0x0 1]} err]} { puts "CTRL_FAIL=$err"; exit 1 }
puts "CTRL=[format 0x%08X $v]"
if {[catch {set v [master_read_32 $c 0x4 1]} err]} { puts "STATUS_FAIL=$err"; exit 1 }
puts "STATUS=[format 0x%08X $v]"
close_service master $c
puts "HW_OK"
exit 0
