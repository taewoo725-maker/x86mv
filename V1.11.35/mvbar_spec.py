# X86MV V1.11.34: THE one source of the bottom bar's numbers and icons (design D, 256 x 20 dots).
# Everything that draws or describes the bar is made from here:
#   gen31.py      -> bar31.inc, bar31t.inc   (Z80 module X86MVM.OVL)
#   mkbar6.py     -> bar6ic.inc              (the same icons as bytes)
#   python3 mvbar_spec.py --emu FILE         -> mmbar_layout.h  (the emulator's mmbar.c: numbers and icons)
# Change a number or an icon here, run build.py (and --emu for the emulator), and both sides agree.
import sys

LAYOUT = dict(cvr=64, cvsh=6, xprev=3, xpill=16, pillw=24, xpicon=22, xnext=44, xcur=60, xtrk=93, trkw=63, xrem=159, xvol=198, xstep=212, xset=239,
              bdgrx=4, bdgtx=8, pauw=32, pauiw=28, pauib1=9, pauib2=20, paubw=4)

# 12 x 6 icons: '#' = dot.  Names without the prefix: prev, next, pause, play, vol, set.
ICONS = {
    'prev':  ['##....#....#', '##...##...##', '##.####.####', '##.####.####', '##...##...##', '##....#....#'],
    'next':  ['#....#....##', '##...##...##', '####.####.##', '####.####.##', '##...##...##', '#....#....##'],
    'pause': ['..###..###..'] * 6,
    'play':  ['...#........', '...###......', '...######...', '...######...', '...###......', '...#........'],
    'vol':   ['...#........', '..##..#.....', '####...#....', '####...#....', '..##..#.....', '...#........'],
    'set':   ['...##.......', '############', '...##.......', '........##..', '############', '........##..'],
}
for _n, _rows in ICONS.items():
    assert len(_rows) == 6 and all(len(r) == 12 for r in _rows), _n


def emulator_header():
    o = ['/* mmbar_layout.h - made by X86MV/mvbar_spec.py (--emu).  Do not edit: change mvbar_spec.py. */',
         '#ifndef MMBAR_LAYOUT_H', '#define MMBAR_LAYOUT_H']
    names = ['xprev', 'xpill', 'pillw', 'xpicon', 'xnext', 'xcur', 'xtrk', 'trkw', 'xrem', 'xvol', 'xstep', 'xset']
    o.append('enum { ' + ', '.join('%s = %d' % (n.upper(), LAYOUT[n]) for n in names) + ',')
    o.append('       H1 = (TRKW + 1) / 2, H2 = TRKW - H1, CLW = (TRKW + 10) / 2 };')
    for n, rows in ICONS.items():
        o.append('static const char *const IC_%s[6] = { %s };' % (n.upper().ljust(5), ', '.join('"%s"' % r for r in rows)))
    o.append('#endif')
    return '\n'.join(o) + '\n'


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] == '--emu':
        open(sys.argv[2], 'w').write(emulator_header())
    else:
        print(__doc__)
