# System Console / quartus_stp helper for QICK MDK board harness.
# Usage (from System Console after programming SOF):
#   source hw_bench_sysconsole.tcl
#   qick_open
#   qick_status
#   qick_run 64
#
# Avalon map (byte addresses):
#   0x0000_0000  CTRL/STATUS (word addr 0..8)
#   0x0001_0000  host vector
#   0x0002_0000  expected vector
#   0x0003_0000  IOPLL HVIO reconfig
#   0x0004_0000  bring-up diag (100 MHz): [0]pll_locked [1]ninit_done [2]rst100_n [3]fpga_resetn
#
# MDK tip: program + open the Module cable phy_0/master (not Carrier VTAP/nios2).

namespace eval ::qick {
  variable master ""
  variable base 0
}

proc qick_open {} {
  after 2000
  set masters [get_service_paths master]
  if {[llength $masters] == 0} {
    error "No JTAG Avalon master found — program SOF and check cable"
  }
  # Prefer Module phy_0 JTAG-Avalon bridge (never VTAP/nios2)
  set ::qick::master ""
  foreach m $masters {
    if {[string match "*Module*" $m] && [string match "*phy_*" $m]} {
      set ::qick::master $m
      break
    }
  }
  if {$::qick::master eq ""} {
    foreach m $masters {
      if {[string match "*phy_*" $m]} {
        set ::qick::master $m
        break
      }
    }
  }
  if {$::qick::master eq "" || [string match "*nios2*" $::qick::master]} {
    error "No phy_* Avalon master (got: $masters)"
  }
  catch {close_service master $::qick::master}
  open_service master $::qick::master
  puts "Opened master: $::qick::master"
}

proc qick_diag {} {
  set d [qick_rd 0x40000]
  puts [format "DIAG=0x%08X pll_locked=%d ninit_done=%d rst100_n=%d fpga_resetn=%d" \
    $d [expr {$d & 1}] [expr {($d>>1)&1}] [expr {($d>>2)&1}] [expr {($d>>3)&1}]]
  return $d
}

proc qick_close {} {
  if {$::qick::master ne ""} {
    close_service master $::qick::master
    set ::qick::master ""
  }
}

proc qick_wr {addr data} {
  master_write_32 $::qick::master [expr {$::qick::base + $addr}] $data
}

proc qick_rd {addr} {
  return [master_read_32 $::qick::master [expr {$::qick::base + $addr}] 1]
}

proc qick_status {} {
  set ctrl   [qick_rd 0x00]
  set status [qick_rd 0x04]
  set veclen [qick_rd 0x08]
  set errcnt [qick_rd 0x0C]
  set latlo  [qick_rd 0x10]
  set lathi  [qick_rd 0x14]
  set rescnt [qick_rd 0x18]
  set cyclo  [qick_rd 0x1C]
  set cychi  [qick_rd 0x20]
  puts [format "CTRL=0x%08X STATUS=0x%08X (busy=%d done=%d err=%d)" \
    $ctrl $status [expr {$status & 1}] [expr {($status>>1)&1}] [expr {($status>>2)&1}]]
  puts [format "VEC_LEN=%d ERR=%d RES=%d LATENCY=%u CYCLE=%u" \
    $veclen $errcnt $rescnt [expr {($lathi<<32)|$latlo}] [expr {($cychi<<32)|$cyclo}]]
}

proc qick_soft_reset {} {
  qick_wr 0x00 0x2
  qick_wr 0x00 0x0
}

proc qick_set_veclen {n} {
  qick_wr 0x08 $n
}

# Pack one 256-bit beat as 8 little-endian 32-bit words at host base + beat*32
proc qick_write_host_beat {beat words8} {
  if {[llength $words8] != 8} { error "need 8 words" }
  set base [expr {0x00010000 + $beat * 32}]
  for {set i 0} {$i < 8} {incr i} {
    qick_wr [expr {$base + $i*4}] [lindex $words8 $i]
  }
}

proc qick_write_exp_beat {beat words8} {
  if {[llength $words8] != 8} { error "need 8 words" }
  set base [expr {0x00020000 + $beat * 32}]
  for {set i 0} {$i < 8} {incr i} {
    qick_wr [expr {$base + $i*4}] [lindex $words8 $i]
  }
}

# Minimal smoke: zero vectors, start, poll done
proc qick_run {{veclen 64} {timeout_ms 5000}} {
  qick_soft_reset
  qick_set_veclen $veclen
  for {set b 0} {$b < $veclen} {incr b} {
    qick_write_host_beat $b {0 0 0 0 0 0 0 0}
    qick_write_exp_beat  $b {0 0 0 0 0 0 0 0}
  }
  qick_wr 0x00 0x1
  set t0 [clock milliseconds]
  while {1} {
    set st [qick_rd 0x04]
    if {($st & 0x2) != 0} { break }
    if {([clock milliseconds] - $t0) > $timeout_ms} {
      error "timeout waiting for done; STATUS=[format 0x%08X $st]"
    }
    after 10
  }
  qick_status
}

puts "qick helpers loaded: qick_open qick_status qick_run qick_close"
