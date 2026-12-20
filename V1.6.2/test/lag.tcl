# audio/video sync on a slow machine: how far is the picture behind the clock at the moment it appears? (JIFFY clock, no sound)
set throttle off
catch {set z80_freq_locked false}
set z80_freq 3579545
source /home/claude/mvplay/addr.tcl
proc sym {n} { set f [open /home/claude/mvplay/x86mv.sym]; set d [read $f]; close $f
  foreach l [split $d "\n"] { set p [lsearch -all -inline -not [split [string map {"\t" " "} $l] " "] ""]
    if {[lindex $p 0] eq $n} { return [expr 0x[string trimright [lindex $p 2] H]] } } ; error "no $n" }
proc w16 {a} { return [expr {[debug read memory $a] + 256*[debug read memory [expr {$a+1}]]}] }
set ::lags {}
set a_lu [sym lead_upd]; set a_t0 [sym t0]; set a_cur [sym cur]; set a_lead [sym lead]
debug set_bp $a_lu {} {
  set j [w16 0xFC9E]; set t0 [w16 $::a_t0]; set cur [w16 $::a_cur]
  if {$cur != 65535} { lappend ::lags [expr {1000.0*(($j-$t0)/60.0 - $cur/15.0)}] }
}
after time $::env(PTIME) {
  set l [lrange $::lags 8 end]; set s 0.0; foreach v $l { set s [expr {$s+$v}] }
  set f [open /home/claude/mvplay/out/lag.txt w]
  puts $f "frames [llength $l]  mean lag [format %.0f [expr {$s/[llength $l]}]] ms  (picture behind the clock); lead now [debug read memory $::a_lead]"
  close $f; exit }
