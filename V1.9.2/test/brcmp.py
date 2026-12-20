#!/usr/bin/env python3
# browser: the page built by incremental updates (before key F) must be identical to the full redraw (after key F)
import sys
a = open(sys.argv[1], 'rb').read(); b = open(sys.argv[2], 'rb').read()
pa, ca = a[:6144], a[8192:8192 + 6144]; pb, cb = b[:6144], b[8192:8192 + 6144]
bad = []
for r in range(24):
    if pa[r*256:(r+1)*256] != pb[r*256:(r+1)*256] or ca[r*256:(r+1)*256] != cb[r*256:(r+1)*256]: bad.append(r)
print('rows that differ:', bad if bad else 'none'); print('RESULT:', 'PASS' if not bad else 'FAIL')
