fconfigure stdout -buffering line
after 8000
puts "GO"
set m ""
foreach x [get_service_paths master] {
  puts "M=$x"
  if {[string match "*Module*phy_*" $x] || ([string match "*Module*" $x] && [string match "*phy_*" $x])} { set m $x }
}
if {$m eq ""} {
  foreach x [get_service_paths master] { if {[string match "*phy_*" $x]} { set m $x } }
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_PHY"; exit 1 }
# Prefer open_service
catch {close_service master $m}
if {[catch {open_service master $m} err]} {
  puts "OPEN_FAIL=$err"
  if {[catch {set m [claim_service master $m qick {{0 0x50000 READWRITE}}]} err2]} {
    puts "CLAIM_FAIL=$err2"; exit 1
  }
  puts "CLAIMED=$m"
} else { puts "OPENED" }
if {[catch {set v [master_read_32 $m 0x40000 1]} err]} { puts "DIAG_FAIL=$err"; exit 1 }
puts "DIAG=[format 0x%08X $v]"
if {[catch {set v [master_read_32 $m 0x0 1]} err]} { puts "CTRL_FAIL=$err"; exit 1 }
puts "CTRL=[format 0x%08X $v]"
if {[catch {set v [master_read_32 $m 0x4 1]} err]} { puts "STATUS_FAIL=$err"; exit 1 }
puts "STATUS=[format 0x%08X $v]"
catch {close_service master $m}
puts "HW_OK"
exit 0
