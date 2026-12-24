fconfigure stdout -buffering line
puts "PROBE_START"
after 5000
set m ""
foreach x [get_service_paths master] {
  puts "M=$x"
  if {[string match "*Module*phy_*" $x] || [string match "*3-7.1*phy_*" $x]} {
    set m $x
  }
}
if {$m eq ""} {
  foreach x [get_service_paths master] {
    if {[string match "*phy_*" $x] && ![string match "*nios2*" $x]} { set m $x }
  }
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_MASTER"; exit 1 }

# Prefer open_service; fall back to claim with wide map
set path $m
if {[catch {open_service master $m} err]} {
  puts "OPEN_FAIL=$err"
  if {[catch {set path [claim_service master $m qick {{0 0x80000 READWRITE}}]} err2]} {
    puts "CLAIM_FAIL=$err2"
    exit 1
  }
  puts "CLAIMED=$path"
} else {
  puts "OPENED"
  set path $m
}
set m $path

foreach a {0x40000 0x0 0x4 0x8 0x30000} {
  puts [format "READ 0x%X ..." $a]
  if {[catch {set v [master_read_32 $m $a 1]} err]} {
    puts [format "  FAIL=$err"]
  } else {
    puts [format "  VAL=0x%08X" $v]
  }
}
catch {close_service master $m}
puts "PROBE_DONE"
exit 0
