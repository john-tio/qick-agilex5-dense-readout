fconfigure stdout -buffering line
puts "LIST_START"
after 8000
puts "types=[get_service_types]"
foreach t {master bytestream sld device jtag_debug} {
  if {[catch {set paths [get_service_paths $t]} err]} {
    puts "TYPE_$t ERR=$err"
  } else {
    puts "TYPE_$t count=[llength $paths]"
    foreach x $paths { puts "  $t=$x" }
  }
}
puts "LIST_DONE"
exit 0
