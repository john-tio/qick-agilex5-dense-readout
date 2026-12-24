fconfigure stdout -buffering line
after 3000
puts "GO"
foreach x [get_service_paths master] { puts "M=$x" }
set m ""
foreach x [get_service_paths master] {
  if {[string match "*Carrier*" $x] && [string match "*phy_*" $x]} { set m $x; break }
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_CARRIER_PHY"; exit 1 }
set c [claim_service master $m qick {{0 0x40000 READWRITE}}]
puts "CLAIMED=$c"
set v [master_read_32 $c 0x0 1]
puts "CTRL=[format 0x%08X $v]"
set v [master_read_32 $c 0x30000 1]
puts "PLL0=[format 0x%08X $v]"
set v [master_read_32 $c 0x4 1]
puts "STATUS=[format 0x%08X $v]"
close_service master $c
puts "OK"
exit 0
