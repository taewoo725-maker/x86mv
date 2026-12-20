; V1.11.44: DIAG = 0 사용자용 / 1 점검용. build_both.py 가 이 파일을 만들어 씀 (손으로 고치지 말 것).
; 점검용 소스는 전부 IF DIAG ... ENDIF 안이나 MARK 줄 하나라서, DIAG = 0 이면 기계어에 한 바이트도 남지 않는다.
DIAG    equ     0
; MARK n : 점검용 표식. 지나간 곳의 번호(1..15)를 화면 테두리 색(VDP R#7)과 dg_trail 에 남김. 멈추면 마지막 색이 멈춘 곳.
MARK    macro   n
        if DIAG
        push    af
        ld      a,n
        call    dg_stage
        pop     af
        endif
        endm