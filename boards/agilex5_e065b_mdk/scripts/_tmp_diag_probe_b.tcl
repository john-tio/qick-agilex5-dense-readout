fconfigure stdout -buffering line
puts "PROBE_B"
after 5000
set m ""
foreach x [get_service_paths master] {
  puts "M=$x"
  if {[string match "*Module*phy_0*" $x]} { set m $x }
  if {[string match "*3-7.1*phy_0*" $x]} { set m $x }
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_MASTER"; exit 1 }
if {[catch {set p [claim_service master $m qick {{0 0x80000 READWRITE}}]} err]} {
  puts "CLAIM_FAIL=$err"
  if {[catch {open_service master $m} err2]} { puts "OPEN_FAIL=$err2"; exit 1 }
  set p $m
  puts "OPENED"
} else {
  puts "CLAIMED=$p"
}
set m $p
foreach a {0x40000 0x0 0x4} {
  if {[catch {set v [master_read_32 $m $a 1]} e]} {
    puts [format "FAIL_0x%X=%s" $a $e]
  } else {
    puts [format "OK_0x%X=0x%08X" $a $v]
  }
}
catch {close_service master $m}
puts "PROBE_DONE"
exit 0
