fconfigure stdout -buffering line
fconfigure stderr -buffering line
after 3000
puts "PROBE_START"
set masters [get_service_paths master]
puts "MASTERS=$masters"
set m ""
foreach x $masters {
  if {[string match "*phy_*" $x]} { set m $x; break }
}
if {$m eq ""} { set m [lindex $masters 0] }
puts "USING=$m"
if {$m eq ""} { puts "NO_MASTER"; exit 1 }
if {[catch {open_service master $m} err]} {
  puts "OPEN_FAIL=$err"
  exit 1
}
puts "OPENED"
if {[catch {set v [master_read_32 $m 0 1]} err]} {
  puts "READ_FAIL=$err"
  catch {close_service master $m}
  exit 1
}
puts "RD0=$v"
catch {close_service master $m}
puts "PROBE_DONE"
exit 0
