#!/usr/bin/env python3
# Build the harness ROM: bank0 = shim, bank1 = MV2 header, bank2.. = frames A..A+N-1
import sys, subprocess, os
src, first, count = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
mva = sys.argv[4] if len(sys.argv) > 4 else None
here = os.path.dirname(os.path.abspath(__file__))
d = open(src, 'rb').read()
import struct
hdr = bytearray(d[:0x4000])
hdr[0x18:0x1c] = struct.pack('<I', 0 if os.environ.get('ZEROCNT') else int(os.environ.get('NFR', count)))   # the ROM holds only `count` frames: the movie ends there
MV8F = os.environ.get('MV8F')          # test: an MV8 movie (frames of 54272 bytes) instead of the MV2: count = number of frames, stored as 16 KB blocks
if MV8F:
    d = open(MV8F, 'rb').read()
    hdr = bytearray(d[:0x4000])
    hdr[0x18:0x1c] = struct.pack('<I', count)
    FSZ = 0x7400 if chr(hdr[0x11]) in '56' else 0xD400              # MV5 / MV6 : 0x7400, the others 0xD400
    body = d[0x4000 + first * FSZ: 0x4000 + (first + count) * FSZ]
    nblk = (len(body) + 0x3FFF) // 0x4000
    frames = [body[n * 0x4000:(n + 1) * 0x4000].ljust(0x4000, b'\x55') for n in range(nblk)]
    nbanks = 2 + nblk
else:
    frames = [d[0x4000 + n * 0x4000: 0x4000 + (n + 1) * 0x4000] for n in range(first, first + count)]
    nbanks = 2 + count
audb0, audn, ahdr, achunks = nbanks, 0, bytes(16), b''
if mva:
    a = open(mva, 'rb').read()
    ahdr = a[:16]
    spf = ahdr[13] | (ahdr[14] << 8)
    data = a[16 + first * spf: 16 + (first + count) * spf]
    data = data.ljust((len(data) + 511) // 512 * 512, b'\x80')
    achunks = data
    audn = len(data) // 512
MODB = audb0 + (len(achunks) + 0x3FFF) // 0x4000      # the MV8 module (X86MV8.BIN) lives in the bank behind the sound
open(os.path.join(here, 'nb.inc'), 'w').write('MODB equ %d\nMODU equ %d\nNBANKS equ %d\nAUDB0 equ %d\nAUDN equ %d\nFORCEVER equ %d\nCARTH equ %d\nCARTP equ %d\nNOARG equ %d\n' % (MODB, MODB + 1, nbanks, audb0, audn, int(os.environ.get('FORCEVER', '0')), int(os.environ.get('CART', '0')), int(os.environ.get('CART', '0')), int(os.environ.get('NOARG', '0'))))
open(os.path.join(here, 'nb.inc'), 'a').write('VCP equ %d\nVCLEN equ %d\nUSBT equ %d\nFKCHG equ %d\nDRVT equ %d\nLFNT equ %d\nMP4T equ %d\nKRF equ %d\nMP4F equ %d\nMVT equ %d\nMVC2 equ %d\nS6UIH equ %d\nINFOZ equ %d\nTXTCAP equ %d\nMSXD equ %d\nMSXDE equ %d\nMSXDRV equ %d\n' % (int(os.environ.get('VCP', '0')), int(os.environ.get('VCLEN', '300')), int(os.environ.get('USBT', '0')), int(os.environ.get('USBCHG', '0')), int(os.environ.get('DRVT', '0')), int(os.environ.get('LFNT', '0')), int(os.environ.get('MP4T', '0')), int(os.environ.get('KRF', '0')), int(os.environ.get('MP4F', '0')), int(os.environ.get('MVT', '0')) != 0, int(os.environ.get('MVT', '0')) == 2, 1 if os.environ.get('S6UI') else 0, int(os.environ.get('INFOZ', '0')), 40 if os.environ.get('LFNT') else 7, int(os.environ.get('MSXD', '0')), int(os.environ.get('MSXDE', '0')), int(os.environ.get('MSXDRV', '2' if os.environ.get('MSXD') else '0'))))
open(os.path.join(here, 'mvahdr.inc'), 'w').write('r_hdr: defb ' + ','.join(str(x) for x in ahdr) + '\n')
def _rec(name, attr):
    nm = name.encode()
    return 'defb ' + ','.join(str(b) for b in (nm + bytes(13 - len(nm)))) + ',%d,0,0' % attr + '\n'
_root = [('.',16),('..',16),('SUB',16),('ZED.MV2',0),('FLYHIGH.MV2',0),('README.TXT',0),('abc.mv2',0),('BIG.MV5',0),('NOTES',16),('V.DAT',0),('A2.MV2',0)]
_big = int(os.environ.get('BIGDIR', '0'))
if _big:
    _root = [('.',16),('..',16)] + [('F%02d.MV2' % i, 0) for i in range(_big)]   # measuring: a list longer than one screen
_bf = int(os.environ.get('BIGFOLD', '0'))
if _bf:
    _root = [('.',16),('..',16)] + [('D%02d' % i, 16) for i in range(_bf - 1)] + [('SUB',16)] + [('F%02d.MV2' % i, 0) for i in range(4)]   # folders in a long list: the folder we came from must be selected
if os.environ.get('MP4DISK'): _root = _root + [('D.MP4',0)] + ([('E.M4V',0),('F.MOV',0),('G.AVI',0)] if os.environ.get('MP4DISK') == '2' else [])
if os.environ.get('ONLYMV8'): _root = [('.',16),('..',16),('S.MV8',0)]      # MV8 browser test: one movie in the root
_sub = [] if _big else [('.',16),('..',16),('X.MV2',0),('Y.MV2',0)]
with open(os.path.join(here, 'fakedir.inc'), 'w') as f:
    f.write('FK_ROOTN equ %d\nFK_SUBN equ %d\nfk_root:\n' % (len(_root), len(_sub)) + ''.join(_rec(*e) for e in _root) + 'fk_sub:\n' + ''.join(_rec(*e) for e in _sub))
def run(*a): subprocess.check_call(a, cwd=here)
run('pasmo', '--bin', 'rt.asm', 'rt.bin', 'rt.sym')
_ct = 'CARTTEST equ %d\n' % (0 if os.environ.get('PROD') else 1)
_ct += 'S6UION equ %d\n' % (1 if os.environ.get('S6UI') else 0)
_ct += 'DIAG equ %d\n' % (1 if os.environ.get('DG') else 0)
for line in open(os.path.join(here, 'rt.sym')):
    p = line.split()
    if not os.environ.get('PROD') and len(p) == 3 and p[0] in ('fk_detect', 'fk_cmd', 'fk_status', 'fk_pos', 'fk_send'):
        _ct += 'FK_%s equ 0%sH\n' % (p[0][3:].upper(), p[2].rstrip('Hh').lstrip('0'))
    if not os.environ.get('PROD') and len(p) == 3 and p[0] in ('fkl_cmd', 'fkl_wr', 'fkl_rd'):
        _ct += 'FKL_%s equ 0%sH\n' % (p[0][4:].upper(), p[2].rstrip('Hh').lstrip('0'))
    if not os.environ.get('PROD') and len(p) == 3 and p[0] in ('fkv_detect', 'fkv_cmd', 'fkv_status', 'fkv_par', 'fkv_read', 'fkv_pos', 'fkv_ovl'):
        _ct += 'FKV_%s equ 0%sH\n' % (p[0][4:].upper(), p[2].rstrip('Hh').lstrip('0'))
open(os.path.join(here, 'carttest.inc'), 'w').write(_ct)
def build_player():
    # x86mv.com carries two modules behind the font: vc.asm (X86 Video client, assembled at B560h) and vk.asm (Korean names, 7600h).
    # Assemble the main program once with empty modules to get its symbols, then the modules against them, then the main program again.
    BMLEN, VKLEN = 0xAA0, 0x780
    open(os.path.join(here, 'vc.bin'), 'wb').write(bytes(BMLEN))
    open(os.path.join(here, 'vk.bin'), 'wb').write(bytes(VKLEN))
    run('pasmo', '--bin', 'x86mv.asm', 'x86mv.com', 'x86mv.sym')
    want = ('fitm ext_cls dp_hook ui_ok br_ins br_cnt br_sel br_top br_entaddr br_host br_prev br_note err br_poll slot18 br_dm fillk gtext gtextf br_send br_depth br_scan br_findprev br_again br_filt BR_ENT BR_TMP playfile play_reset fname e_open '
            'mloop gotidx vmode vsc vcpres nframes cur ui_draw ov_ok ov_on ov_sg vol_lv paused pal JIFFY vdp_init bl_y bl_ty gt_x m_open br_on show_fps vmask').split()
    out = ''
    for line in open(os.path.join(here, 'x86mv.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in want:
            out += '%s equ 0%s\n' % (p[0], p[2])
    open(os.path.join(here, 'mainsyms.inc'), 'w').write(out)
    run('pasmo', '--bin', 'vc.asm', 'vc.bin', 'vc.sym')
    assert os.path.getsize(os.path.join(here, 'vc.bin')) == BMLEN, os.path.getsize(os.path.join(here, 'vc.bin'))
    out = ''
    for line in open(os.path.join(here, 'vc.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in ('vx_cmd', 'vx_par', 'vx_rd', 'vx_st', 'vc_nc'):
            out += '%s equ 0%s\n' % (p[0], p[2])
    open(os.path.join(here, 'vcsyms.inc'), 'w').write(out)
    run('pasmo', '--bin', 'vk.asm', 'vk.bin', 'vk.sym')
    assert os.path.getsize(os.path.join(here, 'vk.bin')) == VKLEN, os.path.getsize(os.path.join(here, 'vk.bin'))
    run('pasmo', '--bin', 'x86mv.asm', 'x86mv.com', 'x86mv.sym')
    # the MV8 module (m8.asm at 5000h) against the final main symbols
    wm = ('c_cmd c_status c_pos c_send cart_detect cart_on h2 handle done err stop_play msg_nosnd e_fmt nframes cur t0 pstart paused redraw kprev8 kprev4 khold kd ke '
          'ui_vis ui_last vol_lv muted tbuf key_up key_down key_mute vdplv pal vmask fname rep br_on br_nextfile playfile vdp_init e_ufmt e_gen sp0 div16 tgt lead c_next c_eof cart_tail c_wpos c_wtick').split()
    out = ''
    for line in open(os.path.join(here, 'x86mv.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in wm:
            out += '%s equ 0%s\n' % (p[0], p[2])
    open(os.path.join(here, 'm8syms.inc'), 'w').write(out)
    run('pasmo', '--bin', 'm8.asm', 'm8.bin', 'm8.sym')
    # the SCREEN 6 list look (s6/s6ui.asm -> s6/X86MVUI.BIN) against the final main symbols
    ws = 'fitm s_fit s_fitl s_vsc s_off s_on s_rep vsc show_fps rep set_sel br_cnt br_sel br_top br_host br_note br_depth br_entaddr utoa br_upath br_calc_th bl_th br_osel br_otop br_all'.split()
    out = ''
    for line in open(os.path.join(here, 'x86mv.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in ws:
            out += '%s equ 0%s\n' % (p[0], p[2])
    ws2 = 'bl_ty'.split()
    for line in open(os.path.join(here, 'x86mv.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in ws2:
            out += '%s equ 0%s\n' % (p[0], p[2])
    for line in open(os.path.join(here, 'vc.sym')):
        p = line.split()
        if len(p) == 3 and p[1] == 'EQU' and p[0] in ('vx_cmd', 'vx_par', 'vx_rd', 'vx_st', 'vc_nc'):
            out += '%s equ 0%s\n' % (p[0], p[2])
    open(os.path.join(here, 's6', 's6syms.inc'), 'w').write(out)
    subprocess.check_call(['pasmo', '--bin', 's6ui.asm', 'X86MVUI.BIN', 's6ui.sym'], cwd=os.path.join(here, 's6'))
    assert os.path.getsize(os.path.join(here, 's6', 'X86MVUI.BIN')) <= 0x1000, os.path.getsize(os.path.join(here, 's6', 'X86MVUI.BIN'))
    assert os.path.getsize(os.path.join(here, 'm8.bin')) <= 0x1000, os.path.getsize(os.path.join(here, 'm8.bin'))
build_player()
_inc = ''
for line in open(os.path.join(here, 'rt.sym')):
    p = line.split()
    if len(p) == 3 and p[0] in ('r_ver', 'r_fb'):
        _inc += '%s equ 0%sH\n' % ('R_VER' if p[0] == 'r_ver' else 'R_FB', p[2].rstrip('Hh').lstrip('0'))
open(os.path.join(here, 'rtsym.inc'), 'w').write(_inc)
PK = os.environ['PKGDIR']
_com = open(os.path.join(PK, 'X86MV.COM'), 'rb').read()
_comb0 = MODB + 2
_l1, _l2 = min(len(_com), 0x4000), max(len(_com) - 0x4000, 0)
_t1 = max(0, _l1 - 0x3F00)                      # COM bytes of the first bank that land at 4000h or above
open(os.path.join(here, 'com.inc'), 'w').write('COMB0 equ %d\nCOM_LEN1 equ %d\nCOM_LEN2 equ %d\nCOM_T1 equ %d\nCOM_TAIL equ %d\n' % (_comb0, _l1, _l2, _t1, _t1 + _l2))
run('pasmo', '--bin', 'shim.asm', 'shim.bin', 'shim.sym')
shim = open(os.path.join(here, 'shim.bin'), 'rb').read()
assert len(shim) <= 0x4000, len(shim)
rom = shim.ljust(0x4000, b'\xff') + bytes(hdr) + b''.join(frames) + achunks
rom = rom.ljust(MODB * 0x4000, b'\xff') + open(os.path.join(PK, 'X86MV8.BIN'), 'rb').read()
rom = rom.ljust((MODB + 1) * 0x4000, b'\xff') + open(os.path.join(PK, 'X86MVUI.BIN'), 'rb').read()
rom = rom.ljust(_comb0 * 0x4000, b'\xff') + _com
rom = rom.ljust((len(rom) + 0x3FFF) // 0x4000 * 0x4000, b'\xff')
size = 1 << (len(rom) - 1).bit_length()
rom = rom.ljust(max(size, 0x20000), b'\xff')
open(os.path.join(here, 'harness.rom'), 'wb').write(rom)
print('ROM', len(rom), 'banks used', nbanks, 'com', os.path.getsize(os.path.join(here, 'x86mv.com')))

# export symbol addresses for the Tcl test script
syms = {}
for line in open(os.path.join(here, 'x86mv.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU':
        syms[p[0]] = int(p[2].rstrip('Hh'), 16)
rts = {}
for line in open(os.path.join(here, 'rt.sym')):
    p = line.split()
    if len(p) == 3 and p[1] == 'EQU':
        rts[p[0]] = int(p[2].rstrip('Hh'), 16)
with open(os.path.join(here, 'addr.tcl'), 'w') as f:
    for k in ('dbg_shown', 'dbg_last', 'fpos', 'mloop', 'cur', 'showframe', 'vol_lv', 'paused', 'ui_vis', 'muted', 'rep', 'show_fps', 'menu_open', 'br_sel', 'br_depth', 'fps_v', 'br_show', 'br_loop', 'br_top', 'br_mv', 'br_footer', 'br_send', 'br_calc_th', 'vmask', 'vdplv', 'gen', 'playfile', 'br_note', 'err'):
        f.write('set ::A_%s 0x%04X\n' % (k, syms.get(k, 0)))
    if os.path.exists(os.path.join(here, 'm8.sym')):
        for line in open(os.path.join(here, 'm8.sym')):
            p = line.split()
            if len(p) == 3 and p[1] == 'EQU' and p[0] in ('m8_end', 'm8_loop', 'm8_show'):
                f.write('set ::A_%s 0x%s\n' % (p[0], p[2].rstrip('Hh').zfill(4)))
    f.write('set ::A_done 0x%04X\n' % rts['r_done'])
    f.write('set ::A_fk_logn 0x%04X\n' % rts['fk_logn'])
    f.write('set ::A_fkv_logn 0x%04X\n' % rts['fkv_logn'])
    f.write('set ::A_r_oname 0x%04X\nset ::A_r_onc 0x%04X\n' % (rts['r_oname'], rts['r_onc']))
