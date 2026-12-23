#!/usr/bin/env python3
# X86MV V1.13.0 build: pasmo (https://pasmo.speccy.org/) is needed.
#   python3 build.py          -> X86MV.COM, X86MV8.OVL (the MV8 module) and X86MVUI.OVL (the SCREEN 6 look of the list): copy X86MV.COM and the single X86MV.OVL (V1.13.0: UI + ST + M in one file) into one folder
# X86MV.COM carries the X86 Video client module (vc.asm, assembled at B560h) behind the font.  The module needs the main
# program's labels and the main program needs the module image, so: main (empty module) -> symbols -> vc.asm -> main again.
import os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
BMLEN = 0xAA0
VKLEN = 0x780
def run(*a): subprocess.check_call(a, cwd=here)

# V1.11.21: the build stamp: modules (X86MV8.OVL, X86MVUI.OVL) carry it in their last two bytes, X86MV.COM compares it when it loads one.
# It is a CRC16 of all symbol addresses of the main program and the video module, so a module made for another build is refused.
import binascii
def stamp_of(here):
    items = []
    for f in ('x86mv.sym', 'vc.sym'):
        for line in open(os.path.join(here, f)):
            p = line.split()
            if len(p) == 3 and p[1] == 'EQU' and p[0].upper() != 'BSTAMP':
                items.append(p[0] + p[2])
    return binascii.crc_hqx(('V1.13.0' + ''.join(sorted(items))).encode(), 0)
def write_stamp(here, main_value, module_value):
    for name, v in (('stamp.inc', main_value), ('stampm.inc', module_value), (os.path.join('s6', 'stampm.inc'), module_value)):
        open(os.path.join(here, name), 'w').write('BSTAMP equ 0%04XH\n' % v)
write_stamp(here, 0, 0)
open(os.path.join(here, 'vc.bin'), 'wb').write(bytes(BMLEN))
open(os.path.join(here, 'vk.bin'), 'wb').write(bytes(VKLEN))
run('pasmo', '--bin', 'X86MV.ASM', 'X86MV.COM', 'x86mv.sym')
want = ('fitm dp_hook ui_ok br_ins br_cnt br_sel br_top br_entaddr br_host br_prev br_note err br_poll slot18 br_dm fillk gtext gtextf br_send br_depth bl_y bl_ty gt_x m_open br_on show_fps vmask br_scan br_findprev br_again br_filt BR_ENT BR_TMP playfile play_reset fname e_open '
        'sl0 vdplv br_loop br_fit DEFER_ON DD_PRE DD_NODISK br_part br_fmt br_tot dg_mk mloop gotidx vmode vsc vcpres nframes cur ui_draw ov_ok ov_on ov_sg vol_lv paused pal JIFFY vdp_init mn_big mn_dec vx_si vx_pf').split()
out = ''
for line in open(os.path.join(here, 'x86mv.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in want:
        out += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 'mainsyms.inc'), 'w').write(out)
# vk.asm needs the main labels and the vx_* stubs of vc.asm (vcsyms.inc)
run('pasmo', '--bin', 'vc.asm', 'vc.bin', 'vc.sym')
vc = ''
for line in open(os.path.join(here, 'vc.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in ('vx_cmd','vx_par','vx_rd','vx_st','vc_nc','vc_x'):
        vc += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 'vcsyms.inc'), 'w').write(vc)
run('pasmo', '--bin', 'vk.asm', 'vk.bin', 'vk.sym')
assert os.path.getsize(os.path.join(here, 'vk.bin')) <= VKLEN, 'vk.asm outgrew VKLEN'
open(os.path.join(here, 'vk.bin'), 'ab').write(bytes(VKLEN - os.path.getsize(os.path.join(here, 'vk.bin'))))
assert os.path.getsize(os.path.join(here, 'vc.bin')) == BMLEN, 'vc.asm outgrew BMLEN'
run('pasmo', '--bin', 'X86MV.ASM', 'X86MV.COM', 'x86mv.sym')
print('X86MV.COM', os.path.getsize(os.path.join(here, 'X86MV.COM')), 'bytes')
STAMP = stamp_of(here)
write_stamp(here, STAMP, STAMP)
# the MV8 module (m8.asm at 5000h) against the final symbols of the main program
wm = ('c_cmd c_status c_pos c_send cart_detect cart_on h2 handle done err stop_play msg_nosnd e_fmt nframes cur t0 pstart paused redraw kprev8 kprev4 khold kd ke '
      'ui_vis ui_last vol_lv muted tbuf key_up key_down key_mute vdplv pal vmask fname rep br_on br_nextfile playfile vdp_init e_ufmt e_gen sp0 div16 tgt lead c_next c_eof cart_tail c_wpos c_wtick ui_draw ov_ok ov_on ov_sg vmode').split()
out = ''
for line in open(os.path.join(here, 'x86mv.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in wm:
        out += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 'm8syms.inc'), 'w').write(out)
# V1.11.31: ONE module for the formats MV5-MVC (m8.asm + m8bar6.inc; the numbers of each format come from bar29.inc, made by gen31.py)
subprocess.check_call([sys.executable, 'gen31.py'], cwd=here)
run('pasmo', '--bin', 'm8.asm', 'm8full.bin', 'mM.sym')
sym = {}
for line in open(os.path.join(here, 'mM.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU': sym[p[0]] = int(p[2].rstrip('Hh'), 16)
full = open(os.path.join(here, 'm8full.bin'), 'rb').read()
part1 = full[:0x1000]
assert sym['m8_end_of_module'] <= 0x5000 + 0xFFE, 'the first piece of X86MVM.OVL outgrew 4094 bytes (%d)' % (sym['m8_end_of_module'] - 0x5000)
part2 = full[sym['PART2'] - 0x5000: sym['m8_end_part2'] - 0x5000]
assert sym['PART2'] + len(part2) <= 0xD000, 'the second piece outgrew CFFFh (%d bytes)' % len(part2)
open(os.path.join(here, 'X86MVM.OVL'), 'wb').write(part1 + part2)
print('X86MVM.OVL', len(part1), '+', len(part2), 'bytes; first piece', 0xFFE - (sym['m8_end_of_module'] - 0x5000), 'free; second piece', 0xD000 - sym['PART2'] - len(part2), 'free')

# the SCREEN 6 look of the list (s6/s6ui.asm at 5000h; the list itself stays in browser.inc) against the final symbols
ws = ('DEFER_ON br_loop s_ovl br_part br_fmt br_tot set_old fitm s_fit s_vsc s_off s_on s_rep vsc show_fps rep set_sel br_cnt br_sel br_top br_host br_note br_entaddr utoa br_upath br_osel br_otop bl_ty gen vdplv br_again quit VC_POP sl0 sl1 sl2 sc_cyc br_settings').split()
out = ''
for line in open(os.path.join(here, 'x86mv.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in ws:
        out += '%s equ 0%s\n' % (p[0], p[2])
for line in open(os.path.join(here, 'vc.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in ('vx_cmd', 'vx_par', 'vx_rd', 'vx_st', 'dp_build', 'dp_curid', 'dp_idof', 'dp_nmadr', 'dp_go', 'dp_save'):
        out += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 's6', 's6syms.inc'), 'w').write(out)
subprocess.check_call([sys.executable, 'mkhanfont.py'], cwd=os.path.join(here, 's6'))   # V1.11.27: the built-in Hangul dot fonts
subprocess.check_call(['pasmo', '--bin', 's6ui.asm', os.path.join('..', 'X86MVUI.OVL'), 's6ui.sym'], cwd=os.path.join(here, 's6'))
assert os.path.getsize(os.path.join(here, 'X86MVUI.OVL')) <= 0x1000, 's6ui.asm outgrew 4096 bytes'
print('X86MVUI.OVL', os.path.getsize(os.path.join(here, 'X86MVUI.OVL')), 'bytes')
# V1.13.0: the thumbnail module (s6/s6t.asm at 4000h) uses routines of the list module
out = ''
for line in open(os.path.join(here, 's6', 's6ui.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in ('s6_setrow', 's6_u8', 'div16', 'mulA', 's6_fill', 's6_rect', 's6_vwait', 'lb_draw', 's6_nm', 's6_info', 's6_path', 's6_l', 's_scn', 's6_lv', 's_dc', 's_md', 's6_kdn'):
        out += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 's6', 's6uisyms.inc'), 'w').write(out)
# V1.11.25: the settings page and its popups are a second module of the same source (s6core.asm with S6SET = 1): 5000h holds one of them at a time
subprocess.check_call(['pasmo', '--bin', 's6st.asm', os.path.join('..', 'X86MVST.OVL'), 's6st.sym'], cwd=os.path.join(here, 's6'))
assert os.path.getsize(os.path.join(here, 'X86MVST.OVL')) <= 0x1000, 's6st.asm outgrew 4096 bytes'
print('X86MVST.OVL', os.path.getsize(os.path.join(here, 'X86MVST.OVL')), 'bytes')
subprocess.check_call(['pasmo', '--bin', 's6t.asm', os.path.join('..', 'X86MVT.OVL'), 's6t.sym'], cwd=os.path.join(here, 's6'))
assert os.path.getsize(os.path.join(here, 'X86MVT.OVL')) == 0x1000, 's6t.asm must be exactly 4096 bytes (outgrew?)'
print('X86MVT.OVL', os.path.getsize(os.path.join(here, 'X86MVT.OVL')), 'bytes')
# V1.13.11: the cartridge thumbnail module (s6/s6c.asm at 9500h, 1 KB) uses routines and tables of the thumbnail module
out = ''
for line in open(os.path.join(here, 's6', 's6t.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU' and p[0] in ('zp_a', 'zp_b', 'zp_c', 'zp_d', 'zp_e', 'zp_f', 'zp_g', 'zp_h', 'zp_i', 'zp_j', 'zp_k', 'zp_l', 'zp_m', 'zp_n', 'th_ui', 'th_slot', 'tg_key', 'th_tag', 'th_want', 'th_row26', 'th_bay', 'th_bt', 'th_msk', 'sz_fmt', 't_tri', 'dd_buf', 'dd_tab', 'dv_o', 'dd_n', 'dd_sel', 'dd_one', 'dd_x', 'dd_y', 'dd_w', 'zs_ix', 'zs_it', 'zs_sel'):
        out += '%s equ 0%s\n' % (p[0], p[2])
open(os.path.join(here, 's6', 's6tsyms.inc'), 'w').write(out)
subprocess.check_call(['pasmo', '--bin', 's6c.asm', os.path.join('..', 'X86MVC.OVL'), 's6c.sym'], cwd=os.path.join(here, 's6'))
assert os.path.getsize(os.path.join(here, 'X86MVC.OVL')) == 0x400, 's6c.asm must be exactly 1024 bytes (outgrew?)'
assert not [l for l in open(os.path.join(here, 's6', 's6c.sym')) if l.startswith('zc_') and l.split()[0] not in ('zc_l', 'zc_1', 'zc_t') and l.split()[2][-3:-1] in ('00', 'FF')], 's6c.asm: an address of the table zc_t ends in 00: move it'
print('X86MVC.OVL', os.path.getsize(os.path.join(here, 'X86MVC.OVL')), 'bytes')
# V1.13.17: the list view module (s6/s6l.asm at 9900h, 1536 bytes) uses routines of the list module and the thumbnail module
subprocess.check_call(['pasmo', '--bin', 's6l.asm', os.path.join('..', 'X86MVL.OVL'), 's6l.sym'], cwd=os.path.join(here, 's6'))
assert os.path.getsize(os.path.join(here, 'X86MVL.OVL')) == 0x1400, 's6l.asm must be exactly 5120 bytes (outgrew?)'
print('X86MVL.OVL', os.path.getsize(os.path.join(here, 'X86MVL.OVL')), 'bytes')
# the main program again, now carrying the stamp (the stamp is a constant: no address moves)
run('pasmo', '--bin', 'X86MV.ASM', 'X86MV.COM', 'x86mv.sym')
assert stamp_of(here) == STAMP, 'the stamp changed: an address moved when the stamp was added'
print('X86MV.COM', os.path.getsize(os.path.join(here, 'X86MV.COM')), 'bytes, stamp %04X' % STAMP)

# V1.13.0: the three modules are ONE file X86MV.OVL: X86MVUI (offset 0000h) + X86MVST (1000h) + X86MVM (2000h; its second piece follows at 3000h).
# X86MV.COM seeks to the offset of the module it wants (mod_load, OFS_UI / OFS_ST / OFS_M); the stamp stays in the last two bytes of each 4096-byte first piece.
parts = []
for name in ('X86MVUI.OVL', 'X86MVST.OVL', 'X86MVM.OVL', 'X86MVT.OVL', 'X86MVC.OVL', 'X86MVL.OVL'):   # V1.13.11: + X86MVC at 5000h (1 KB)
    data = open(os.path.join(here, name), 'rb').read()
    parts.append(data)
    os.remove(os.path.join(here, name))
assert len(parts[0]) == 0x1000 and len(parts[1]) == 0x1000, 'UI / ST modules must be exactly 4096 bytes (the OFS_* offsets of X86MV.ASM)'
parts[2] = parts[2].ljust(0x2000, b'\0')   # X86MVM at 2000h (both pieces), X86MVT at 4000h
open(os.path.join(here, 'X86MV.OVL'), 'wb').write(b''.join(parts))
print('X86MV.OVL', sum(len(p) for p in parts), 'bytes (UI 0000h, ST 1000h, M 2000h, T 4000h, C 5000h, L 5400h)')