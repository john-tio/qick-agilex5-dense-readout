# One-shot HW smoke for agent / CLI System Console
after 2000
puts "masters_raw=[get_service_paths master]"
puts "types=[get_service_types]"
source [file join [file dirname [info script]] hw_bench_sysconsole.tcl]
if {[catch {qick_open} err]} {
  puts "QICK_OPEN_FAIL: $err"
  exit 1
}
if {[catch {qick_status} err]} {
  puts "QICK_STATUS_FAIL: $err"
  catch {qick_close}
  exit 1
}
if {[catch {qick_run 64} err]} {
  puts "QICK_RUN_FAIL: $err"
  catch {qick_close}
  exit 1
}
catch {qick_close}
puts "HW_BENCH_DONE"
exit 0
