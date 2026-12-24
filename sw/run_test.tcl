# System Console / JTAG-to-Avalon smoke script (paths are placeholders).
# Usage: source run_test.tcl after programming SOF and opening master service.

proc qick_write {master addr data} {
  master_write_32 $master $addr $data
}

proc qick_read {master addr} {
  return [master_read_32 $master $addr 1]
}

# Example register map (byte addresses if bridge maps 1:1 with word*4):
# 0x00 CTRL, 0x04 STATUS, 0x08 VEC_LEN, 0x0C ERROR, 0x10 LAT_LO, 0x14 LAT_HI

proc run_benchmark {master {veclen 64}} {
  qick_write $master 0x08 $veclen
  qick_write $master 0x00 0x1
  after 100
  set status [qick_read $master 0x04]
  set err    [qick_read $master 0x0C]
  set lat_lo [qick_read $master 0x10]
  set lat_hi [qick_read $master 0x14]
  puts "STATUS=$status ERROR=$err LATENCY=[expr {($lat_hi << 32) + $lat_lo}]"
}

puts "Loaded qick-agilex5/sw/run_test.tcl — call: run_benchmark \$master"
