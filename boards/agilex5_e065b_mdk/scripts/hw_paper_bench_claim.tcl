# Variant of hw_paper_bench.tcl: exclusive claim_service on Module phy_0
fconfigure stdout -buffering line
set veclen 8
if {[info exists ::env(QICK_VECLEN)] && $::env(QICK_VECLEN) ne ""} {
  set veclen $::env(QICK_VECLEN)
}
puts "BENCH_START VEC_LEN=$veclen"
after 20000

proc pick_master {} {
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

set path ""
for {set t 0} {$t < 30} {incr t} {
  if {[catch {set path [pick_master]} err]} {
    puts "try$t ERR=$err"; set path ""
  } else {
    puts "try$t pick=$path"
  }
  if {$path ne ""} { break }
  after 2000
}
puts "PICK=$path"
if {$path eq ""} { puts "NO_PHY_MASTER"; exit 1 }

# Prefer exclusive claim; fall back to open
set m ""
if {[catch {set m [claim_service master $path qick {{0 0x80000 READWRITE}}]} err]} {
  puts "CLAIM_FAIL=$err"
  if {[catch {open_service master $path} err2]} {
    puts "OPEN_FAIL=$err2"; exit 1
  }
  set m $path
  puts "OPENED"
} else {
  puts "CLAIMED=$m"
}

proc rd {m a} { return [master_read_32 $m $a 1] }
proc wr {m a d} { master_write_32 $m $a $d }

if {[catch {set diag [rd $m 0x40000]} err]} { puts "DIAG_FAIL=$err"; exit 1 }
set locked [expr {$diag & 1}]
set ninit [expr {($diag >> 1) & 1}]
set rst100 [expr {($diag >> 2) & 1}]
set resetn [expr {($diag >> 3) & 1}]
puts [format "DIAG=0x%08X locked=%d ninit=%d rst100=%d resetn=%d" $diag $locked $ninit $rst100 $resetn]

wr $m 0x0 0x2
wr $m 0x0 0x0
wr $m 0x8 $veclen
wr $m 0x90 0x1
puts "MF_LOAD pulsed (defaults)"
wr $m 0x0 0x1

set tw0 [clock microseconds]
set t0 [clock milliseconds]
while {1} {
  set st [rd $m 0x4]
  set busy [expr {$st & 1}]
  set done [expr {($st >> 1) & 1}]
  set errf [expr {($st >> 2) & 1}]
  if {$done || $errf} { break }
  if {([clock milliseconds] - $t0) > 60000} {
    puts "TIMEOUT STATUS=[format 0x%08X $st]"; exit 1
  }
  after 50
}
set tw1 [clock microseconds]
puts [format "DONE STATUS=0x%08X busy=%d done=%d err=%d" $st $busy $done $errf]
puts "ERR_COUNT=[rd $m 0xC] RESULT_COUNT=[rd $m 0x1C] LATENCY_LO=[rd $m 0x10] LATENCY_HI=[rd $m 0x14]"
puts "CYCLE_LO=[rd $m 0x20] CYCLE_HI=[rd $m 0x24] HOST_US=[expr {($tw1-$tw0)/1000}]"
set lat [expr {[rd $m 0x10] + ([rd $m 0x14] << 32)}]
set cyc [expr {[rd $m 0x20] + ([rd $m 0x24] << 32)}]
puts "LATENCY=$lat CYCLE=$cyc"
puts "HW_BENCH_DONE"
catch {close_service master $m}
exit 0
