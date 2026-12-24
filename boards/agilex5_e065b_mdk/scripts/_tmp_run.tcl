fconfigure stdout -buffering line
after 12000
set m ""
foreach x [get_service_paths master] {
  puts "M=$x"
  if {[string match "*phy_*" $x]} { set m $x }
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_PHY"; exit 1 }
catch {close_service master $m}
open_service master $m
puts "DIAG=[format 0x%08X [master_read_32 $m 0x40000 1]]"
master_write_32 $m 0x0 0x2
master_write_32 $m 0x0 0x0
master_write_32 $m 0x8 8
for {set b 0} {$b < 8} {incr b} {
  for {set i 0} {$i < 8} {incr i} {
    master_write_32 $m [expr {0x10000 + $b*32 + $i*4}] 0
    master_write_32 $m [expr {0x20000 + $b*32 + $i*4}] 0
  }
}
puts "START"
master_write_32 $m 0x0 0x1
set t0 [clock milliseconds]
while {1} {
  set st [master_read_32 $m 0x4 1]
  if {($st & 0x2) != 0} { break }
  if {([clock milliseconds]-$t0) > 10000} {
    puts "TIMEOUT STATUS=[format 0x%08X $st]"; close_service master $m; exit 1
  }
  after 20
}
puts "DONE STATUS=[format 0x%08X $st] ERR=[master_read_32 $m 0xC 1] LAT=[master_read_32 $m 0x10 1] CYC=[master_read_32 $m 0x1C 1]"
close_service master $m
puts "HW_BENCH_DONE"
exit 0
