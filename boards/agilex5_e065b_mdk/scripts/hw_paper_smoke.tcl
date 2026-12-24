# Paper HW smoke: Module phy master -> DIAG + 8-beat zero run
fconfigure stdout -buffering line
puts "SMOKE_START"
after 8000

proc pick_master {} {
  # Module cable only — Carrier shares the same SLD and causes Channel-is-opened races.
  set mod ""
  foreach x [get_service_paths master] {
    puts "M=$x"
    if {[string match "*nios2*" $x]} { continue }
    if {![string match "*phy_0*" $x]} { continue }
    if {[string match "*Module*" $x] || [string match "*3-7.1*" $x]} {
      set mod $x
    }
  }
  return $mod
}

set m ""
for {set t 0} {$t < 20} {incr t} {
  set m [pick_master]
  puts "try$t pick=$m"
  if {$m ne ""} { break }
  after 2000
}
puts "PICK=$m"
if {$m eq ""} {
  puts "NO_PHY_MASTER"
  exit 1
}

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
}
set m $path

proc rd {m a} { return [master_read_32 $m $a 1] }
proc wr {m a d} { master_write_32 $m $a $d }

if {[catch {set diag [rd $m 0x40000]} err]} { puts "DIAG_FAIL=$err"; exit 1 }
set locked [expr {$diag & 1}]
set ninit  [expr {($diag >> 1) & 1}]
set rst100 [expr {($diag >> 2) & 1}]
set resetn [expr {($diag >> 3) & 1}]
puts [format "DIAG=0x%08X locked=%d ninit=%d rst100=%d resetn=%d" $diag $locked $ninit $rst100 $resetn]

if {[catch {
  set ctrl [rd $m 0x0]
  set st0  [rd $m 0x4]
  set vlen [rd $m 0x8]
} err]} { puts "REG_FAIL=$err"; exit 1 }
puts [format "PRE CTRL=0x%08X STATUS=0x%08X VECLEN=%d" $ctrl $st0 $vlen]

wr $m 0x0 0x2
wr $m 0x0 0x0
wr $m 0x8 8
for {set b 0} {$b < 8} {incr b} {
  for {set i 0} {$i < 8} {incr i} {
    wr $m [expr {0x10000 + $b*32 + $i*4}] 0
    wr $m [expr {0x20000 + $b*32 + $i*4}] 0
  }
}
puts "START"
wr $m 0x0 0x1
set t0 [clock milliseconds]
set st 0
while {1} {
  set st [rd $m 0x4]
  if {($st & 0x2) != 0} { break }
  if {([clock milliseconds] - $t0) > 15000} {
    puts [format "TIMEOUT STATUS=0x%08X" $st]
    catch {close_service master $m}
    exit 1
  }
  after 20
}
set errc [rd $m 0xC]
set lat  [rd $m 0x10]
set lath [rd $m 0x14]
set resc [rd $m 0x18]
set cyc  [rd $m 0x1C]
set cych [rd $m 0x20]
set busy [expr {$st & 1}]
set done [expr {($st >> 1) & 1}]
set errb [expr {($st >> 2) & 1}]
puts [format "DONE STATUS=0x%08X busy=%d done=%d err=%d" $st $busy $done $errb]
set latency [expr {($lath << 32) | $lat}]
set cycle   [expr {($cych << 32) | $cyc}]
puts [format "ERR_COUNT=%d RESULT_COUNT=%d LATENCY=%u CYCLE=%u" $errc $resc $latency $cycle]
catch {close_service master $m}
puts "HW_BENCH_DONE"
exit 0
