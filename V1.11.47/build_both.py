#!/usr/bin/env python3
# X86MV V1.11.47: 사용자용과 점검용을 한 번에 만든다.  pasmo 필요 (공용: H:\공용\도구\pasmo 를 PATH 에).
#   python3 build_both.py   ->  out\사용자용\ (X86MV.COM, X86MV.OVL)   out\점검용\ (X86MV.COM, X86MV.OVL)
# 점검용 = diag.inc 의 DIAG = 1: 소스의 IF DIAG ... ENDIF 와 MARK 줄이 들어간다 (오류 점검용 표식: 화면 테두리 색 + dg_trail).
# 사용자용 = DIAG = 0: 그 줄들이 기계어에 한 바이트도 남지 않는다.  두 빌드는 심볼 주소가 달라 도장(스탬프)도 다르다 → 한 벌(COM+OVL)끼리만 쓸 것.
import os, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
DIAG_INC = '''; V1.11.47: DIAG = 0 사용자용 / 1 점검용. build_both.py 가 이 파일을 만들어 씀 (손으로 고치지 말 것).
; 점검용 소스는 전부 IF DIAG ... ENDIF 안이나 MARK 줄 하나라서, DIAG = 0 이면 기계어에 한 바이트도 남지 않는다.
DIAG    equ     %d
; MARK n : 점검용 표식. 지나간 곳의 번호(1..15)를 화면 테두리 색(VDP R#7)과 dg_trail 에 남김. 멈추면 마지막 색이 멈춘 곳.
MARK    macro   n
        if DIAG
        push    af
        ld      a,n
        call    dg_stage
        pop     af
        endif
        endm
'''
for name, flag in (('사용자용', 0), ('점검용', 1)):
    open(os.path.join(here, 'diag.inc'), 'w', encoding='utf-8', newline='\n').write(DIAG_INC % flag)
    subprocess.check_call([sys.executable, 'build.py'], cwd=here)
    out = os.path.join(here, 'out', name)
    os.makedirs(out, exist_ok=True)
    for f in ('X86MV.COM', 'X86MV.OVL'):
        shutil.copy(os.path.join(here, f), os.path.join(out, f))
    print('==> out\\%s' % name)
open(os.path.join(here, 'diag.inc'), 'w', encoding='utf-8', newline='\n').write(DIAG_INC % 0)   # the source tree keeps the user build as its default
