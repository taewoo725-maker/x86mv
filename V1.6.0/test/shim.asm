; Test harness cartridge (ASCII16, bank 0 at 4000h).
; Boots, builds a tiny fake MSX-DOS environment in RAM and runs X86MV.COM.
        include "rtsym.inc"
        include "nb.inc"
        include "com.inc"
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
        ; COM image -> 0100h: it lives in cartridge banks COMB0.. (the first bank is too small for the player now);
        ; a small RAM routine switches the 4000h window (ASCII16 register 6000h), copies and switches back
        ld      hl,tramp_img
        ld      de,0E000h
        ld      bc,tramp_len
        ldir
        ld      a,COMB0
        ld      de,0100h
        ld      bc,COM_LEN1
        call    0E000h
        if COM_LEN2
        ld      a,COMB0+1
        ld      de,0100h+COM_LEN1
        ld      bc,COM_LEN2
        call    0E000h
        endif

        ; the part of the COM at 4000h and above cannot be written while page 1 is the cartridge: stage it at 8000h
        ; (r_start copies it after page 1 became RAM): bank COMB0 bytes 3F00h.., then bank COMB0+1 from the start
        ld      hl,0
        ld      (0BFFEh),hl
        if COM_TAIL
        ld      hl,tramp2_img
        ld      de,0E040h
        ld      bc,tramp2_len
        ldir
        ld      de,8000h                ; (the stage must hold the whole COM tail: 5300h bytes would overrun C000h-CFFFh)
        if COM_T1
        ld      a,COMB0
        ld      hl,4000h+3F00h
        ld      bc,COM_T1
        call    0E040h
        endif
        if COM_LEN2
        ld      a,COMB0+1
        ld      hl,4000h
        ld      bc,COM_LEN2
        call    0E040h
        endif
        ld      hl,COM_TAIL
        ld      (0BFFEh),hl
        endif
        ld      hl,0
        ld      (0FC9Eh),hl     ; JIFFY = 0
        im      1
        ld      sp,0DFF0h               ; (like DOS: the stack just below the top of the TPA; C000h-CFFFh is the overlay cache)
        ei
        jp      0D00Fh          ; r_start: page 1 := RAM, then the COM

IF NOARG
cmdl:   defb    0
cmdl_len equ    1
ELSE
cmdl:   defb    12," FLYHIGH.MV2"
cmdl_len equ    13
ENDIF

rt_img: incbin  "rt.bin"
rt_len  equ     $-rt_img
; RAM routine: A = bank, DE = destination, BC = length (<= 4000h); source = 4000h window
tramp_img:
        ld      (6000h),a
        ld      hl,4000h
        ldir
        xor     a
        ld      (6000h),a
        ret
tramp_len equ   $-tramp_img
; RAM routine 2: A = bank, HL = source in the 4000h window, DE = destination, BC = length; DE advances
tramp2_img:
        ld      (6000h),a
        ldir
        xor     a
        ld      (6000h),a
        ret
tramp2_len equ  $-tramp2_img
