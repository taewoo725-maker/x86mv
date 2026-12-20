# per-frame time profile of the movie player (openMSX, run with HZ=3579545)
set throttle off
catch {set z80_freq_locked false}
set z80_freq 3579545
set autoframeskip off
source /home/claude/mvplay/addr.tcl
proc sym {n} { set f [open /home/claude/mvplay/x86mv.sym]; set d [read $f]; close $f
  foreach l [split $d "\n"] { set p [split [string map {"\t" " "} $l] " "]; set p [lsearch -all -inline -not $p ""]
    if {[lindex $p 0] eq $n} { return [expr 0x[string trimright [lindex $p 2] H]] } }
  error "no $n" }
set a_rd [sym rd]; set a_show [sym showframe]; set a_vf [sym vflip]; set a_vfg [sym vf_go]; set a_ml [sym mloop]; set a_ui [sym ui_draw]
set ::t_rd0 0; set ::acc [dict create read 0 ui 0 write 0 vwait 0 n 0]
debug set_bp $a_rd {} { set ::t_rd0 [machine_info time] }
debug set_bp [expr {$a_rd+3}] {} { dict incr ::acc n; dict set ::acc read [expr {[dict get $::acc read] + [machine_info time]-$::t_rd0}] }
debug set_bp $a_ui {} { set ::t_ui0 [machine_info time] }
debug set_bp $a_show {} { dict set ::acc ui [expr {[dict get $::acc ui] + [machine_info time]-$::t_ui0}]; set ::t_sh0 [machine_info time] }
debug set_bp $a_vf {} { set ::t_vf0 [machine_info time] }
debug set_bp $a_vfg {} { dict set ::acc vwait [expr {[dict get $::acc vwait] + [machine_info time]-$::t_vf0}] }
debug set_bp $a_ml {[info exists ::t_sh0] && $::t_sh0 > 0} { dict set ::acc write [expr {[dict get $::acc write] + [machine_info time]-$::t_sh0}]; set ::t_sh0 0 }
after time $::env(PTIME) {
  set n [dict get $::acc n]
  set f [open /home/claude/mvplay/out/prof.txt w]
  puts $f "frames shown $n in $::env(PTIME) s"
  foreach k {read ui write vwait} { puts $f "$k [format %.1f [expr {1000.0*[dict get $::acc $k]/$n}]] ms/frame" }
  close $f
  exit
}
