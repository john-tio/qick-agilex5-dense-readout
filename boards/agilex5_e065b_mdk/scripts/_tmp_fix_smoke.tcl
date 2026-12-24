fconfigure stdout -buffering line
after 8000
puts "GO"
set masters [get_service_paths master]
puts "N=[llength $masters]"
foreach x $masters { puts "M=$x" }
set m ""
foreach x $masters { if {[string match "*phy_*" $x]} { set m $x } }
if {$m eq ""} { puts "NO_PHY"; exit 1 }
puts "PICK=$m"
if {[catch {set c [claim_service master $m qick {{0 0x40000 READWRITE}}]} err]} {
  puts "CLAIM_FAIL=$err"; exit 1
}
puts "CLAIMED"
# critical: back-to-back reads that used to hang
foreach a {0x0 0x4 0x8 0x0 0x4} {
  if {[catch {set v [master_read_32 $c $a 1]} err]} {
    puts "FAIL@$a=$err"; catch {close_service master $c}; exit 1
  }
  puts "RD[format 0x%X $a]=[format 0x%08X $v]"
}
close_service master $c
puts "HW_OK"
exit 0
