# openMSX test script: run harness until the player terminates, then dump state
set throttle off
# the fake DOS copies ROM data in several steps, so run the Z80 twice as fast (VDP-driven timing is unchanged)
catch {set z80_freq_locked false}
set z80_freq [expr {[info exists ::env(HZ)] ? $::env(HZ) : 7159090}]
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
set ::toff 0
if {[info exists ::env(TOFF)]} {set ::toff $::env(TOFF)}
if {[info exists ::env(TLIMIT)]} {set ::t_limit [expr {$::env(TLIMIT) + $::toff}]}
# V1.2.4: two table sets (A: 0000h/2000h, B: 4000h/6000h); return the one on screen laid out like set A
proc vramshown {} {
    set pb [expr {([debug read "VDP regs" 4] & 8) ? 0x4000 : 0}]
    set cb [expr {([debug read "VDP regs" 10] & 1) ? 0x6000 : 0x2000}]
    return "[debug read_block VRAM $pb 6144][debug read_block VRAM 0x1800 0x800][debug read_block VRAM $cb 6144]"
}
proc dump {} {
    set d /home/claude/mvplay/out
    file mkdir $d
    foreach {name addr size} {vram 0 14336} {
        set data [vramshown]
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
    set s ""
    for {set i 0} {$i < 15} {incr i} { set c [peek [expr {$::A_r_oname + $i}]]; if {$c == 0} break; append s [format %c $c] }
    puts $f "opened [peek $::A_r_onc]"
    puts $f "vol [peek $::A_vol_lv] muted [peek $::A_muted]"
    puts $f "vmask [peek $::A_vmask] vdplv [peek $::A_vdplv] gen [peek $::A_gen]"
    catch { set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs; if {[regexp {ui_ok\s+EQU\s+0([0-9A-F]+)H} $sd m ua]} { puts $f "ui_ok [peek 0x$ua]" } }
    puts $f "vec38 [format %02X%02X%02X [peek 0x38] [peek 0x39] [peek 0x3A]]"
    set s ""
    for {set i 0} {$i < 80} {incr i} { set c [peek [expr {0xF100 + $i}]]; if {$c == 0} break; append s [format %c $c] }
    puts $f "log   $s"
    for {set r 0} {$r < 28} {incr r} { catch {puts $f "R#$r [debug read "VDP regs" $r]"} }
    close $f
    if {[llength $::psglog] > 0} { set pf [open /home/claude/mvplay/out/psg.log w]; puts $pf [join $::psglog "\n"]; close $pf }
    if {[info exists ::curlog]} { set cf [open /home/claude/mvplay/out/cur.log w]; puts $cf [join $::curlog "\n"]; close $cf }
    set data [debug read_block "memory" 0xE800 1536]
    set f [open $d/fklog.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [binary format c [peek $::A_fk_logn]]; puts -nonewline $f $data; close $f
    set data [debug read_block "memory" 0xF000 864]
    set f [open $d/fkvlog.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [binary format c [peek $::A_fkv_logn]]; puts -nonewline $f $data; close $f
    set data [debug read_block "memory" 0xEE00 512]
    set f [open $d/opens.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $data; close $f
    if {[info exists ::m8log]} { set lf [open /home/claude/mvplay/out/m8show.log w]; puts $lf [join $::m8log "\n"]; close $lf }
    screenshot /home/claude/mvplay/out/screen.png
}
proc snap {tag} {
    set d /home/claude/mvplay/out
    file mkdir $d
    set data [vramshown]
    set f [open $d/snap_$tag.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $data; close $f
    if {[catch {set pal [debug read_block "VDP palette" 0 32]}]} {set pal [string repeat "\x00" 32]}
    set f [open $d/snap_pal_$tag.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $pal; close $f
    set f [open $d/tab_$tag.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block "memory" 0x5000 0x1000]; close $f
    set f [open $d/snap_$tag.txt w]
    puts $f "rep [peek $::A_rep] fps [peek $::A_show_fps] menu [peek $::A_menu_open] paused [peek $::A_paused] cur [peek16 $::A_cur] sel [peek16 $::A_br_sel] depth [peek $::A_br_depth] top [peek16 $::A_br_top] fpsv [peek $::A_fps_v]"
    close $f
}
if {[info exists ::env(RELKEYS)]} {
    set ::rk_armed 0
    debug set_bp $::A_br_loop {[machine_info time] > 3} {
        if {!$::rk_armed} {
            set ::rk_armed 1
            foreach {t0 t1 row mask} $::env(RELKEYS) {
                after time [expr {$t0 + $::toff}] [list keymatrixdown $row $mask]
                after time [expr {$t1 + $::toff}] [list keymatrixup $row $mask]
            }
            foreach d $::env(RELDUMP) { after time [expr {$d + $::toff}] [list snap $d] }
        }
    }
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
    set data [vramshown]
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
if {[info exists ::env(DUMP8T)]} { after time $::env(DUMP8T) dump8 }
if {[info exists ::env(POKEVMASK)]} {
    debug set_bp $::A_playfile {} {debug write memory $::A_vmask $::env(POKEVMASK)}
}
proc dump8 {} {
    set d /home/claude/mvplay/out
    file mkdir $d
    set f [open $d/vram8.bin wb]; fconfigure $f -translation binary
    puts -nonewline $f [debug read_block VRAM 0 131072]; close $f
    set f [open $d/info8.txt w]
    puts $f "cur [peek16 $::A_cur]"
    puts $f "fpos [peek16 $::A_fpos]"
    if {[catch {set pal [debug read_block "VDP palette" 0 32]}]} {set pal [string repeat "\x00" 32]}
    set pf [open $d/pal8.bin wb]; fconfigure $pf -translation binary; puts -nonewline $pf $pal; close $pf
    for {set r 0} {$r < 28} {incr r} { catch {puts $f "R#$r [debug read "VDP regs" $r]"} }
    close $f
}
if {[info exists ::env(MV8CHK)] && [info exists ::A_m8_end]} {
    set ::m8seen 0
    set ::m8log {}
    debug set_bp $::A_m8_show {} {lappend ::m8log "[machine_info time] [reg BC]"}
    debug set_bp $::A_m8_end {$::m8seen == 0} {set ::m8seen 1; dump8; set lf [open /home/claude/mvplay/out/m8show.log w]; puts $lf [join $::m8log "\n"]; close $lf}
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
    set ::armed 0
    # SPACE=row8 0x01 LEFT=0x10 UP=0x20 DOWN=0x40 RIGHT=0x80 ; M = row4 0x04.  Times are relative to the first frame shown.
    set ::sched {4.8 5.55 8 0x80  5.9 6.65 8 0x40  6.9 7.65 4 0x04  7.9 8.65 4 0x04  8.9 9.65 8 0x01  10.0 10.3 8 0x10  11.2 11.5 8 0x01}
    set ::pdump 9.9
    if {[info exists ::env(SLOWKEYS)]} {      ;# cartridge harness is slow (one loop ~0.8 s): longer key presses
        set ::sched {4.8 5.8 8 0x80  6.0 7.0 8 0x40  7.5 8.5 4 0x04  9.0 10.0 4 0x04  10.5 11.5 8 0x01  12.0 13.0 8 0x10  13.5 14.5 8 0x01}
        set ::pdump 12.3
    }
    debug set_bp $::A_showframe {[machine_info time] > 3} {
        lappend ::curlog "[machine_info time] [peek16 $::A_cur] [peek $::A_vol_lv]"
        if {!$::armed} {
            set ::armed 1
            foreach {t0 t1 row mask} $::sched {
                after time [expr {$t0 - 4.3}] [list keymatrixdown $row $mask]
                after time [expr {$t1 - 4.3}] [list keymatrixup $row $mask]
            }
            after time [expr {$::pdump - 4.3}] {
                set data [vramshown]
                set f [open /home/claude/mvplay/out/pause_vram.bin wb]; fconfigure $f -translation binary; puts -nonewline $f $data; close $f
                set f [open /home/claude/mvplay/out/pause_info.txt w]; puts $f "cur [peek16 $::A_cur] paused [peek $::A_paused] vis [peek $::A_ui_vis]"; close $f
            }
        }
    }
}
if {[info exists ::env(MEAS)]} {
    # time the browser needs per key: from br_show entry until the loop polls the keys again
    set ::mt0 0
    debug set_bp $::A_br_show {} { set ::mt0 [machine_info time] }
    debug set_bp $::A_br_mv {} { set ::mt0 [machine_info time]; set ::mt1 0; set ::mt2 0 }
    debug set_bp $::A_br_footer {$::mt0 > 0} { set ::mt1 [expr {[machine_info time] - $::mt0}] }
    debug set_bp $::A_br_send {$::mt0 > 0} { set ::mt2 [expr {[machine_info time] - $::mt0}] }
    debug set_bp $::A_showframe {$::mt0 > 0} { set ::mt1 [expr {[machine_info time] - $::mt0}] }
    debug set_bp $::A_br_loop {$::mt0 > 0} {
        set f [open /home/claude/mvplay/out/meas.txt a]
        puts $f "[format %.3f [expr {[machine_info time] - $::mt0}]] footer@ [format %.3f $::mt1] send@ [format %.3f $::mt2] sel [peek16 $::A_br_sel] top [peek16 $::A_br_top]"
        close $f
        set ::mt0 0
    }
}
if {[info exists ::env(VDUMP)]} {
    foreach t $::env(VDUMP) {
        after time [expr {$t + $::toff}] [list apply {{t} { set f [open /home/claude/mvplay/out/vd_$t.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [vramshown]; close $f; set g [open /home/claude/mvplay/out/vd_$t.r4 w]; puts $g [debug read "VDP regs" 4]; close $g }} $t]
    }
}
if {[info exists ::env(VDUMP6)]} {
    foreach t $::env(VDUMP6) {
        after time [expr {$t + $::toff}] [list apply {{t} { set f [open /home/claude/mvplay/out/vs_$t.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block VRAM 0 27136]; close $f; set g [open /home/claude/mvplay/out/vs_$t.pal wb]; fconfigure $g -translation binary; puts -nonewline $g [debug read_block "VDP palette" 0 32]; close $g; set g [open /home/claude/mvplay/out/vs_$t.r w]; puts $g [debug read "VDP regs" 0]; close $g }} $t]
    }
}
if {[info exists ::env(SNAPT)]} {
    foreach t $::env(SNAPT) { after time [expr {$t + $::toff}] [list snap $t] }
}
if {[info exists ::env(MEMT)]} {
    foreach {tm addr len} $::env(MEMT) {
        after time [expr {$tm + $::toff}] [list apply {{tm addr len} { set f [open /home/claude/mvplay/out/mem_$tm.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block memory $addr $len]; close $f }} $tm $addr $len]
    }
}
if {[info exists ::env(ERRDUMP)]} {
    set ::err_n 0
    debug set_bp $::A_err {} {
        incr ::err_n
        set p [reg DE]
        set f [open /home/claude/mvplay/out/err_$::err_n.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block memory $p 64]; close $f
    }
}
if {[info exists ::env(NOTET)]} {
    foreach tm $::env(NOTET) {
        after time [expr {$tm + $::toff}] [list apply {{tm} { set p [expr {[peek $::A_br_note] + 256 * [peek [expr {$::A_br_note + 1}]]}]; set f [open /home/claude/mvplay/out/note_$tm.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block memory $p 64]; close $f }} $tm]
    }
}
if {[info exists ::env(MDUMP)]} {
    foreach t $::env(MDUMP) {
        after time [expr {$t + $::toff}] [list apply {{t} { set f [open /home/claude/mvplay/out/ov_$t.bin wb]; fconfigure $f -translation binary; puts -nonewline $f [debug read_block memory 0xC000 4096]; close $f }} $t]
    }
}
if {[info exists ::env(BTEST)]} {
    # browser key schedule (t0 t1 row mask): DOWN=8/0x40 UP=8/0x20 RET=7/0x80 BS=7/0x20 ESC=7/0x04 S=5/0x01 SPACE=8/0x01 LEFT=8/0x10
    foreach {t0 t1 row mask} $::env(BTEST) {
        after time [expr {$t0 + $::toff}] [list keymatrixdown $row $mask]
        after time [expr {$t1 + $::toff}] [list keymatrixup $row $mask]
    }
}
if {[info exists ::env(SNAPS)]} {
    # tear test: snapshot the VRAM set that is on screen at many instants while the movie plays
    proc snapshot {i} {
        set f [open /home/claude/mvplay/out/snap$i.bin wb]; fconfigure $f -translation binary
        puts -nonewline $f [vramshown]; close $f
    }
    file mkdir /home/claude/mvplay/out
    for {set i 0} {$i < $::env(SNAPS)} {incr i} { after time [expr {4.0 + $i * 0.23}] [list snapshot $i] }
}
after time 4 poll

if {[info exists ::env(TRACE)]} {
    set ::tr_f [open /home/claude/mvplay/out/trace.txt w]
    proc tr_tick {} {
        set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs
        regexp {ui_ok\s+EQU\s+0([0-9A-F]+)H} $sd m ua
        puts $::tr_f "[format %.1f [machine_info time]] ui_ok [peek 0x$ua] R0 [debug read {VDP regs} 0] pc [format %04x [reg pc]]"
        flush $::tr_f
        after time [expr {[info exists ::env(TRDT)] ? $::env(TRDT) : 0.5}] tr_tick
    }
    after time [expr {[info exists ::env(TRDT)] ? $::env(TRDT) : 0.5}] tr_tick
}

if {[info exists ::env(BPS)]} {
    set ::bp_f [open /home/claude/mvplay/out/bps.txt w]
    set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs
    set fs [open /home/claude/mvplay/rt.sym r]; append sd [read $fs]; close $fs
    foreach nm $::env(BPS) {
        if {[regexp "\\n${nm}\\s+EQU\\s+0(\[0-9A-F\]+)H" $sd m ua]} {
            debug set_bp 0x$ua {} [list apply {{nm} { puts $::bp_f "[format %.2f [machine_info time]] $nm a=[format %02x [reg A]] hl=[format %04x [reg HL]] de=[format %04x [reg DE]] bc=[format %04x [reg BC]]"; flush $::bp_f }} $nm]
        }
    }
}

if {[info exists ::env(WPUI)]} {
    set ::wp_f [open /home/claude/mvplay/out/wps.txt w]
    set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs
    regexp {ui_ok\s+EQU\s+0([0-9A-F]+)H} $sd m ua
    debug set_watchpoint write_mem 0x$ua {} {puts $::wp_f "[format %.2f [machine_info time]] ui_ok written pc=[format %04x [reg pc]] a=[format %02x [reg A]]"; flush $::wp_f}
}

if {[info exists ::env(BPA)]} {
    if {![info exists ::bp_f]} { set ::bp_f [open /home/claude/mvplay/out/bps.txt w] }
    foreach ad $::env(BPA) {
        debug set_bp $ad {} [list apply {{ad} { puts $::bp_f "[format %.2f [machine_info time]] bp $ad a=[format %02x [reg A]] f=[format %02x [reg F]] hl=[format %04x [reg HL]] bc=[format %04x [reg BC]] de=[format %04x [reg DE]] str=[binary encode hex [debug read_block memory [reg DE] 8]] sp=[format %04x [reg SP]] stk=[binary encode hex [debug read_block memory [reg SP] 8]] code=[binary encode hex [debug read_block memory 0xDE80 24]]"; flush $::bp_f }} $ad]
    }
}

if {[info exists ::env(WPA)]} {
    set ::wpa_f [open /home/claude/mvplay/out/wpa.txt w]
    foreach ad $::env(WPA) {
        debug set_watchpoint write_mem $ad {} {puts $::wpa_f "[format %.3f [machine_info time]] write pc=[format %04x [reg pc]] a=[format %02x [reg A]] hl=[format %04x [reg HL]] de=[format %04x [reg DE]] bc=[format %04x [reg BC]]"; flush $::wpa_f}
    }
}

if {[info exists ::env(RPA)]} {
    set ::rpa_f [open /home/claude/mvplay/out/rpa.txt w]
    foreach ad $::env(RPA) {
        debug set_watchpoint read_mem $ad {} {puts $::rpa_f "[format %.3f [machine_info time]] read pc=[format %04x [reg pc]] hl=[format %04x [reg HL]] de=[format %04x [reg DE]]"; flush $::rpa_f}
    }
}

# V1.8.1: SLOWPOKE=1 simulates a slow start (the JIFFY clock runs 10 s before the first picture): the overlay must still show for its 3 s
if {[info exists ::env(SLOWPOKE)]} {
    set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs
    if {[regexp {\ncart_start\s+EQU\s+0([0-9A-F]+)H} $sd m ua]} {
        debug set_bp 0x$ua {} {set j [expr {[peek 0xFC9E] + 256 * [peek 0xFC9F] + 240}]; poke 0xFC9E [expr {$j & 255}]; poke 0xFC9F [expr {($j >> 8) & 255}]}
    }
}

if {[info exists ::env(UIV)]} {
    set ::uiv_f [open /home/claude/mvplay/out/uiv.txt w]
    proc uiv_tick {} {
        set fs [open /home/claude/mvplay/x86mv.sym r]; set sd [read $fs]; close $fs
        regexp {\nui_vis\s+EQU\s+0([0-9A-F]+)H} $sd m ua
        puts $::uiv_f "[format %.1f [machine_info time]] ui_vis [peek 0x$ua]"
        flush $::uiv_f
        after time 0.5 uiv_tick
    }
    after time 0.5 uiv_tick
}

if {[info exists ::env(TERMBP)]} {
    set ::tb_f [open /home/claude/mvplay/out/termbp.txt w]
    debug set_bp 0xD000 {[reg C] == 0 || [reg C] == 0x62} {puts $::tb_f "[format %.2f [machine_info time]] BDOS c=[format %02x [reg C]] sp=[format %04x [reg SP]] ret=[format %04x [expr {[peek16 [reg SP]]}]] ret2=[format %04x [expr {[peek16 [expr {[reg SP]+2}]]}]] ret3=[format %04x [expr {[peek16 [expr {[reg SP]+4}]]}]]"; flush $::tb_f}
}

if {[info exists ::env(BDOSLOG)]} {
    set ::bl_f [open /home/claude/mvplay/out/bdoslog.txt w]
    debug set_bp 0xD000 {} {puts $::bl_f "[format %.2f [machine_info time]] c=[format %02x [reg C]] de=[format %04x [reg DE]] hl=[format %04x [reg HL]] b=[format %02x [reg B]]"; flush $::bl_f}
}

if {[info exists ::env(VARS)]} {
    set ::va_f [open /home/claude/mvplay/out/vars.txt w]
    set fs [open /home/claude/mvplay/x86mv.sym r]; set ::va_sd [read $fs]; close $fs
    proc va_get {n} { if {[regexp "\\n${n}\\s+EQU\\s+0(\[0-9A-F\]+)H" $::va_sd m a]} { set ad [scan $a %x]; return [format %04x [expr {[peek $ad] + 256*[peek [expr {$ad+1}]]}]] } else { return ? } }
    proc va_tick {} {
        set s "[format %.2f [machine_info time]] pc=[format %04x [reg pc]] sp=[format %04x [reg SP]]"
        foreach n {nframes cur fpos lead t0 ui_last fname handle} { append s " $n=[va_get $n]" }
        append s " jiffy=[format %04x [expr {[peek 0xFC9E] + 256*[peek 0xFC9F]}]]"
        puts $::va_f $s; flush $::va_f
        after time 0.1 va_tick
    }
    after time 8.0 va_tick
}
