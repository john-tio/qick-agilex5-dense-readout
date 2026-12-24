fconfigure stdout -buffering line
after 10000
source [file join [file dirname [info script]] hw_bench_sysconsole.tcl]
if {[catch {qick_open} err]} { puts "OPEN_FAIL=$err"; exit 1 }
if {[catch {qick_diag} err]} { puts "DIAG_FAIL=$err"; exit 1 }
if {[catch {qick_status} err]} { puts "STATUS_FAIL=$err"; exit 1 }
if {[catch {qick_run 8 15000} err]} { puts "RUN_FAIL=$err"; catch {qick_close}; exit 1 }
qick_close
puts "HW_BENCH_DONE"
exit 0
