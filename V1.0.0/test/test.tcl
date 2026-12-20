# openMSX test script: run harness until the player terminates, then dump state
set throttle off
set ::midn 5
if {[info exists ::env(MIDN)]} {set ::midn $::env(MIDN)}
set autoframeskip off
set frameskip 0
source /home/claude/mvplay/addr.tcl
set ::psglog {}
if {[info exists ::env(PSGLOG)]} {
  debug set_watchpoint write_io 0xA0 {} {lappend ::psglog "[machine_info time] A0 $::wp_last_value"}
  debug set_watchpoint write_io 0xA1 {} {lappend ::psglog "[machine_info time] A1 $::wp_last_value"}
  debug set_watchpoint write_io 0xA4 {} {lappend ::psglog "[machine_info time] A4 $::wp_last_value"}
  debug set_watchpoint write_io 0xA5 {} {lappend ::psglog "[machine_info time] A5 $::wp_last_value"}
}
set ::done_addr $::A_done
set ::t_limit 40
proc dump {} {
    set d /home/claude/mvplay/out
    file mkdir $d
    foreach {name addr size} {vram 0 14336} {
        set data [debug read_block "VRAM" $addr $size]
        set f [open $d/$name.bin wb]; fconfigure $f -translation binary
        puts -nonewline $f $data; close $f
    }
    if {[catch {set pal [debug read_block "VDP palette" 0 32]}]} {set pal [string repeat "\x00" 32]}
    set f [open $d/pal.bin wb]; fconfigure $f -translation binary
    puts -nonewline $f $pal; close $f
    set f [open $d/info.txt w]
    puts $f "done [peek $::A_done]"
    puts $f "shown [peek16 $::A_dbg_shown]"
    puts $f "last  [peek16 $::A_dbg_last]"
    puts $f "fpos  [peek16 $::A_fpos]"
    puts $f "jiffy [peek16 0xFC9E]"
    puts $f "vec38 [format %02X%02X%02X [peek 0x38] [peek 0x39] [peek 0x3A]]"
    set s ""
    for {set i 0} {$i < 80} {incr i} { set c [peek [expr {0xCE00 + $i}]]; if {$c == 0} break; append s [format %c $c] }
    puts $f "log   $s"
    for {set r 0} {$r < 28} {incr r} { catch {puts $f "R#$r [debug read "VDP regs" $r]"} }
    close $f
    if {[llength $::psglog] > 0} { set pf [open /home/claude/mvplay/out/psg.log w]; puts $pf [join $::psglog "\n"]; close $pf }
    if {[info exists ::curlog]} { set cf [open /home/claude/mvplay/out/cur.log w]; puts $cf [join $::curlog "\n"]; close $cf }
    screenshot /home/claude/mvplay/out/screen.png
}
proc poll {} {
    if {([peek $::done_addr] == 255 && [peek 0xD000] == 195) || [machine_info time] > $::t_limit} {
        dump
        after realtime 1 exit
        return
    }
    after time 0.05 poll
}
proc midnow {} {
    set d /home/claude/mvplay/out
    file mkdir $d
    set data [debug read_block "VRAM" 0 14336]
    set f [open $d/mid_vram.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $data; close $f
    if {[catch {set pal [debug read_block "VDP palette" 0 32]}]} {set pal [string repeat "\x00" 32]}
    set f [open $d/mid_pal.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $pal; close $f
    set f [open $d/mid_info.txt w]
    puts $f "shown [peek16 $::A_dbg_shown]"
    puts $f "last  [peek16 $::A_dbg_last]"
    puts $f "R1 [debug read "VDP regs" 1]"
    close $f
    screenshot /home/claude/mvplay/out/mid_screen.png
}
debug set_bp $::A_mloop {[peek16 $::A_dbg_shown] == $::midn} {midnow}
if {[info exists ::env(PAUSETEST)]} {
    after time 4.6 { keymatrixdown 8 0x01 }
    after time 5.2 { keymatrixup 8 0x01 }
    after time 7.0 { keymatrixdown 8 0x01 }
    after time 7.6 { keymatrixup 8 0x01 }
}
if {[info exists ::env(KEYTEST)]} {
    set ::curlog {}
    debug set_bp $::A_showframe {} {lappend ::curlog "[machine_info time] [peek16 $::A_cur] [peek $::A_vol_lv]"}
    after time 9.9 {
        set data [debug read_block "VRAM" 0 14336]
        set f [open /home/claude/mvplay/out/pause_vram.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $data; close $f
        set f [open /home/claude/mvplay/out/pause_info.txt w]; puts $f "cur [peek16 $::A_cur] paused [peek $::A_paused] vis [peek $::A_ui_vis]"; close $f
    }
    # SPACE=row8 0x01 LEFT=0x10 UP=0x20 DOWN=0x40 RIGHT=0x80 ; M = row4 0x04
    foreach {t0 t1 row mask} {4.8 5.55 8 0x80  5.9 6.65 8 0x40  6.9 7.65 4 0x04  7.9 8.65 4 0x04  8.9 9.65 8 0x01  10.0 10.3 8 0x10  11.2 11.5 8 0x01} {
        after time $t0 [list keymatrixdown $row $mask]
        after time $t1 [list keymatrixup $row $mask]
    }
}
after time 4 poll
