#!/usr/bin/env python3
# MV8 from the file browser: RET on S.MV8 -> the module is read and plays -> back in the list looking exactly as before
raw = open('out/opens.bin', 'rb').read()
names = [raw[i * 16:i * 16 + 16].split(b'\0')[0].decode('latin1') for i in range(32) if raw[i * 16] not in (0, 255)]
print('opened:', ' '.join(names))
ok = True
def chk(t, c):
    global ok
    print('%-70s %s' % (t, 'OK' if c else 'FAIL')); ok &= bool(c)
chk('S.MV8 opened (twice: movie + sound handle)', sum(1 for n in names if n.upper() == 'S.MV8') >= 2)
chk('module opened by path A:\\TOOLS\\X86MV8.BIN', any(n.upper().startswith('A:\\TOOLS\\X86MV8') for n in names))
a = open('out/vd_4.5.bin', 'rb').read(); b = open('out/vd_17.0.bin', 'rb').read()
chk('list before play is not blank', any(a[0:768]))
nm = lambda d: d[6144:6144 + 768]                       # names; the scroll bar / footer pixels vary with when the first snapshot was taken
diff = sum(1 for i in list(range(6144)) + list(range(8192, 14336)) if a[i] != b[i])
chk('list after play = list before play (same names, < 3%% of the pattern/color bytes differ: %d)' % diff, nm(a) == nm(b) and diff < 400)
chk('R#0 back to the SCREEN 6 list (R#0 = 8)', open('out/info.txt').read().count('R#0 8') >= 1)
info = open('out/info.txt').read()
chk('back in the browser (player not terminated)', 'done 0' in info or 'done 255' in info)
print('RESULT:', 'PASS' if ok else 'FAIL')
