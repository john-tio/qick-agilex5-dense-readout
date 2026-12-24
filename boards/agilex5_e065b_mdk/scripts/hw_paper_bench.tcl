# Paper HW bench: Module phy only; VEC_LEN from env QICK_VECLEN (default 8)
# Optional SNR dump: QICK_SNR=1 → tone stimulus, capture_full, result dump to QICK_SNR_OUT
fconfigure stdout -buffering line
set veclen 8
if {[info exists ::env(QICK_VECLEN)] && $::env(QICK_VECLEN) ne ""} {
  set veclen $::env(QICK_VECLEN)
}
set snr_mode 0
if {[info exists ::env(QICK_SNR)] && $::env(QICK_SNR) eq "1"} {
  set snr_mode 1
}
puts "BENCH_START VEC_LEN=$veclen SNR=$snr_mode"
after 15000

proc pick_master {} {
  set mod ""
  set any ""
  foreach x [get_service_paths master] {
    puts "M=$x"
    if {[string match "*nios2*" $x]} { continue }
    if {![string match "*phy_0*" $x]} { continue }
    set any $x
    if {[string match "*Module*" $x] || [string match "*3-7.1*" $x]} {
      set mod $x
    }
  }
  if {$mod ne ""} { return $mod }
  return $any
}

set m ""
for {set t 0} {$t < 25} {incr t} {
  if {[catch {set m [pick_master]} err]} {
    puts "try$t ERR=$err"
    set m ""
  } else {
    puts "try$t pick=$m"
  }
  if {$m ne ""} { break }
  after 2000
}
puts "PICK=$m"
if {$m eq ""} { puts "NO_PHY_MASTER"; exit 1 }

if {[catch {open_service master $m} err]} {
  puts "OPEN_FAIL=$err"
  if {[catch {set m [claim_service master $m qick {{0 0x80000 READWRITE}}]} err2]} {
    puts "CLAIM_FAIL=$err2"; exit 1
  }
  puts "CLAIMED=$m"
} else {
  puts "OPENED"
}

proc rd {m a} { return [master_read_32 $m $a 1] }
proc wr {m a d} { master_write_32 $m $a $d }

# CTRL: [0]start [1]soft_reset [2]capture_full [3]compare_en
# Keep compare_en=1 for smoke; SNR uses capture_full=1 compare_en=0
if {$snr_mode} {
  set ctrl_idle 0x4
  set ctrl_sr   0x6
  set ctrl_go   0x5
} else {
  set ctrl_idle 0x8
  set ctrl_sr   0xA
  set ctrl_go   0x9
}

if {[catch {set diag [rd $m 0x40000]} err]} { puts "DIAG_FAIL=$err"; exit 1 }
set locked [expr {$diag & 1}]
set ninit [expr {($diag >> 1) & 1}]
set rst100 [expr {($diag >> 2) & 1}]
set resetn [expr {($diag >> 3) & 1}]
puts [format "DIAG=0x%08X locked=%d ninit=%d rst100=%d resetn=%d" $diag $locked $ninit $rst100 $resetn]

wr $m 0x0 $ctrl_sr
wr $m 0x0 $ctrl_idle
wr $m 0x8 $veclen
# Programmable MF weights (word addrs 0x10..0x24 → byte 0x40..0x90).
# SNR forces int16 taps so A is golden and B/C truncate consistently.
set mf_scale ""
if {$snr_mode} {
  set mf_scale "int16"
} elseif {[info exists ::env(QICK_MF_SCALE)] && $::env(QICK_MF_SCALE) ne ""} {
  set mf_scale $::env(QICK_MF_SCALE)
}
if {$mf_scale ne ""} {
  if {$mf_scale eq "int9"} {
    set wi {22 20 17 12 8 4 2 1 1 0}
    set wq {0 1 1 2 4 8 12 17 20 22}
  } else {
    set wi {1400 1300 1100 800 500 250 120 50 20 10}
    set wq {10 20 50 120 250 500 800 1100 1300 1400}
  }
  for {set i 0} {$i < 10} {incr i} {
    wr $m [expr {0x40 + $i*4}] [lindex $wi $i]
    wr $m [expr {0x68 + $i*4}] [lindex $wq $i]
  }
  puts "MF_WEIGHTS_HOST scale=$mf_scale"
}
wr $m 0x90 0x1
puts "MF_WEIGHTS_LOAD"
# Front-end DDC (word 0x25..0x27 → byte 0x94..0x9C). Default on for paper path;
# set QICK_DDC=0 to keep CSR bypass (enable=0) for regression.
set ddc_on 1
if {[info exists ::env(QICK_DDC)] && $::env(QICK_DDC) eq "0"} {
  set ddc_on 0
}
if {$ddc_on} {
  set pinc 0x04000000
  set poff 0x00000000
  if {[info exists ::env(QICK_DDC_PINC)] && $::env(QICK_DDC_PINC) ne ""} {
    set pinc $::env(QICK_DDC_PINC)
  }
  if {[info exists ::env(QICK_DDC_POFF)] && $::env(QICK_DDC_POFF) ne ""} {
    set poff $::env(QICK_DDC_POFF)
  }
  wr $m 0x98 $pinc
  wr $m 0x9C $poff
  wr $m 0x94 0x1
  puts "DDC_ENABLE pinc=$pinc poff=$poff"
} else {
  puts "DDC_BYPASS"
}
# Pre-avg probe: bypass avg-hold so dump is full-scale MF INT16 (word 0x28 → byte 0xA0)
if {$snr_mode} {
  wr $m 0xA0 0x1
  puts "AVG_BYPASS_ON"
} elseif {[info exists ::env(QICK_AVG_BYPASS)] && $::env(QICK_AVG_BYPASS) eq "1"} {
  wr $m 0xA0 0x1
  puts "AVG_BYPASS_ON"
} else {
  wr $m 0xA0 0x0
}

# Stimulus: zeros (smoke) or real cosine tone on all lanes (SNR)
# QICK_STIM_AMP (default 2000), QICK_STIM_PERIOD (default 32 beats/cycle) for multi-tone SNR
set amp 2000
if {[info exists ::env(QICK_STIM_AMP)] && $::env(QICK_STIM_AMP) ne ""} {
  set amp $::env(QICK_STIM_AMP)
}
set period 32
if {[info exists ::env(QICK_STIM_PERIOD)] && $::env(QICK_STIM_PERIOD) ne ""} {
  set period $::env(QICK_STIM_PERIOD)
}
if {$period < 2} { set period 2 }
for {set b 0} {$b < $veclen} {incr b} {
  if {$snr_mode} {
    # phase step ~2π/period per beat; I = amp*cos, Q = 0 (DDC uses real I half)
    set phase [expr {6.283185307179586 * double($b) / double($period)}]
    set i_s [expr {int($amp * cos($phase))}]
    if {$i_s < 0} {
      set word [expr {(0x10000 + $i_s) & 0xFFFF}]
    } else {
      set word [expr {$i_s & 0xFFFF}]
    }
  } else {
    set word 0
  }
  for {set i 0} {$i < 8} {incr i} {
    wr $m [expr {0x10000 + $b*32 + $i*4}] $word
    wr $m [expr {0x20000 + $b*32 + $i*4}] 0
  }
}
if {$snr_mode} {
  puts "STIM_TONE amp=$amp period=$period"
} else {
  puts "STIM_ZERO"
}

puts "START ctrl=0x[format %X $ctrl_go]"
set tw0 [clock microseconds]
wr $m 0x0 $ctrl_go
set t0 [clock milliseconds]
set st 0
while {1} {
  set st [rd $m 0x4]
  if {($st & 0x2) != 0} { break }
  if {([clock milliseconds] - $t0) > 120000} {
    puts [format "TIMEOUT STATUS=0x%08X" $st]
    catch {close_service master $m}
    exit 1
  }
  after 20
}
set tw1 [clock microseconds]
set errc [rd $m 0xC]
set lat [rd $m 0x10]
set lath [rd $m 0x14]
set resc [rd $m 0x18]
set cyc [rd $m 0x1C]
set cych [rd $m 0x20]
set busy [expr {$st & 1}]
set done [expr {($st >> 1) & 1}]
set errb [expr {($st >> 2) & 1}]
puts [format "DONE STATUS=0x%08X busy=%d done=%d err=%d" $st $busy $done $errb]
puts [format "ERR_COUNT=%d RESULT_COUNT=%d LATENCY_LO=%u LATENCY_HI=%u" $errc $resc $lat $lath]
puts [format "CYCLE_LO=%u CYCLE_HI=%u HOST_US=%d" $cyc $cych [expr {$tw1 - $tw0}]]
set latency [expr {wide($lath) << 32 | wide($lat)}]
set cycle [expr {wide($cych) << 32 | wide($cyc)}]
puts [format "LATENCY=%u CYCLE=%u" $latency $cycle]

if {$snr_mode} {
  set outpath "snr_dump.bin"
  if {[info exists ::env(QICK_SNR_OUT)] && $::env(QICK_SNR_OUT) ne ""} {
    set outpath $::env(QICK_SNR_OUT)
  }
  set nbeat $resc
  if {$nbeat > $veclen} { set nbeat $veclen }
  set fh [open $outpath wb]
  puts "SNR_DUMP path=$outpath beats=$nbeat"
  for {set b 0} {$b < $nbeat} {incr b} {
    for {set i 0} {$i < 8} {incr i} {
      set w [rd $m [expr {0x50000 + $b*32 + $i*4}]]
      # little-endian u32
      set bytes [binary format i $w]
      puts -nonewline $fh $bytes
    }
  }
  close $fh
  puts "SNR_DUMP_DONE bytes=[expr {$nbeat * 32}]"
}

catch {close_service master $m}
puts "HW_BENCH_DONE"
exit 0
