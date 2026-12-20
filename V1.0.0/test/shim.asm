; Test harness cartridge (ASCII16, bank 0 at 4000h).
; Boots, builds a tiny fake MSX-DOS environment in RAM and runs X86MV.COM.
        include "rtsym.inc"
        include "nb.inc"
        org     4000h
        defb    "AB"
        defw    init
        defw    0,0,0
        defs    6

init:   di
        ; copy fake-DOS runtime to D000h
        ld      hl,rt_img
        ld      de,0D000h
        ld      bc,rt_len
        ldir
        ld      a,(002Dh)       ; MSXVER from the main ROM (page 0 is still BIOS here)
        if FORCEVER
        ld      a,FORCEVER      ; test: pretend another machine generation
        endif
        ld      (R_VER),a
        ld      hl,(0004h)      ; CGTBL: copy the BIOS font so the fake RDSLT can serve it
        ld      (R_FB),hl
        ld      de,0D800h
        ld      bc,0800h
        ldir

        ; page 0 := RAM (same primary/sub slot as page 3)
        in      a,(0A8h)
        ld      b,a
        and     0C0h
        rlca
        rlca
        ld      c,a             ; primary slot of page 3
        ld      a,b
        and     0FCh
        or      c
        out     (0A8h),a
        ld      hl,0FCC1h
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        and     80h
        jr      z,noexp
        ld      a,(0FFFFh)
        cpl
        ld      d,a
        and     0FCh
        ld      e,a
        ld      a,d
        rlca
        rlca
        and     03h
        or      e
        ld      (0FFFFh),a
noexp:
        ; zero page 0 vectors area
        ld      hl,0
        ld      de,1
        ld      bc,00FFh
        ld      (hl),0
        ldir
        ld      a,0C3h
        ld      (0000h),a
        ld      hl,0D009h
        ld      (0001h),hl
        ld      (0005h),a
        ld      hl,0D000h
        ld      (0006h),hl      ; also = TPA top for the player
        ld      (000Ch),a
        ld      hl,0D00Ch
        ld      (000Dh),hl
        ld      (001Ch),a
        ld      hl,0D006h
        ld      (001Dh),hl
        ld      (0038h),a
        ld      hl,0D003h
        ld      (0039h),hl

        ; command line " FLYHIGH.MV2"
        ld      hl,cmdl
        ld      de,0080h
        ld      bc,cmdl_len
        ldir
        ; COM image -> 0100h
        ld      hl,com_img
        ld      de,0100h
        ld      bc,com_len
        ldir

        ld      hl,0
        ld      (0FC9Eh),hl     ; JIFFY = 0
        im      1
        ld      sp,0CFF0h
        ei
        jp      0100h

cmdl:   defb    12," FLYHIGH.MV2"
cmdl_len equ    13

rt_img: incbin  "rt.bin"
rt_len  equ     $-rt_img
com_img:incbin  "x86mv.com"
com_len equ     $-com_img
