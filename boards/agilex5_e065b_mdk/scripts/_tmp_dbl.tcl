fconfigure stdout -buffering line
after 4000
set m ""
foreach x [get_service_paths master] { if {[string match "*phy_*" $x]} { set m $x } }
puts "PICK=$m"
set c [claim_service master $m qick {{0 0x40000 READWRITE}}]
puts "C1"
puts "R1=[format 0x%08X [master_read_32 $c 0x0 1]]"
puts "R2=[format 0x%08X [master_read_32 $c 0x0 1]]"
puts "R3=[format 0x%08X [master_read_32 $c 0x0 1]]"
close_service master $c
puts "OK"
exit 0
