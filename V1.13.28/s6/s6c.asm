; ============================================================
;  s6c.asm - X86MVC (V1.13.11): thumbnails made by the X86 Multimedia cartridge, read to 9500h by the thumbnail module (tc_load of s6t.asm)
;  +0 tc_cap: ask the cartridge what it can (EXTCAP, 02h).  CY = nothing usable
;  +3 tc_gen: the picture of the entry u_ent (a file of the DOS drive) in the slot th_slot.  CY = not made (the MSX makes it as before)
;  Protocol: X86MM_영상썸네일_명령_설계 (ports 24h-27h): 02h EXTCAP, 2Ah SETPATH, 31h THUMB, 32h THUMBGET, 33h THUMBABORT.
;  The cartridge answers 112 x 32 pixels of 4 bits (brightness, the left pixel in the high bits); the tile is 96 x 26: the same blue-white ramp and dither as the MSX made for MV8 / MVA..MVC.
;  build: pasmo --bin s6c.asm X86MVC.OVL   (s6syms.inc = main symbols, s6tsyms.inc = symbols of the thumbnail module)
; ============================================================
        org     9500h
        include "s6syms.inc"
        include "s6tsyms.inc"
        include "stampm.inc"
        include "s6vars.inc"
BDOS    equ     0005h
STG     equ     9310h                   ; one finished row: 48 bytes (same place as the thumbnail module uses)
TMP     equ     9400h                   ; one source row: 56 bytes (a page of its own: H = 94h)
PB      equ     9440h                   ; the path for SETPATH (up to 60 bytes) - the column map CM overwrites it after it was sent
CM      equ     9440h                   ; 96 bytes: the source column (0..111) of each pixel of the tile row
PIX     macro   k                       ; A = the palette number (blue-white ramp with the ordered dither) of the next pixel; DE = its entry in CM
        local   lo
        ld      a,(de)
        inc     de
        srl     a                       ; byte of the row; carry = the right pixel
        ld      l,a
        ld      h,TMP/256
        ld      a,(hl)
        jr      c,lo
        rrca
        rrca
        rrca
        rrca
lo:     and     15
        ld      c,a
        add     a,a
        add     a,a
        add     a,c                     ; 5 * brightness
        ld      hl,th_bt+k
        add     a,(hl)
        ld      l,a
        ld      h,th_msk/256
        ld      a,(hl)
        endm
        jp      tc_cap
        jp      tc_gen
; ---- EXTCAP: 'E','X',01h, caps, 112, 32.  caps bit0 = MP4 thumbnails, bit3 = MV thumbnails.  Test the bits, never the whole byte. ----
tc_cap: in      a,(24h)
        cp      0FFh                    ; an empty bus reads FFh
        jr      z,tc_no
        ld      a,02h
        out     (24h),a
        in      a,(25h)
        cp      'E'
        jr      nz,tc_no
        in      a,(25h)
        cp      'X'
        jr      nz,tc_no
        in      a,(25h)
        cp      01h
        jr      nz,tc_no
        in      a,(25h)
        ld      (tc_caps),a
        in      a,(25h)                 ; 112, 32: fixed in this version
        in      a,(25h)
        ld      a,0FFh
        ld      (tc_bad),a
        ld      a,(tc_caps)
        and     9
        jr      z,tc_no
        or      a                       ; NC
        ret
tc_no:  scf
        ret
; ---- the picture of u_ent ----
tc_gen: ld      hl,zc_t                 ; the sizes of the picture (5023h: 0 tiles 96 x 26, 1 list view 128 x 36, 2 list view 192 x 54 in colour): the numbers at the zc_ labels
zc_l:   ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        ld      bc,(5023h)
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        ld      (de),a
        pop     hl
        inc     hl
        inc     hl
        inc     hl
        ld      a,(hl)
        or      a
        jr      nz,zc_l
        ld      hl,(u_ent)              ; the extension decides what the cartridge must be able to do: .MV? = bit3, .MP4 = bit0
        inc     hl
        ld      b,13
tg_d:   ld      a,(hl)
        or      a
        jr      z,tc_no
        inc     hl
        cp      '.'
        jr      z,tg_x
        djnz    tg_d
        jr      tc_no
tg_x:   ld      a,(hl)
        and     0DFh
        cp      'A'                     ; V1.13.28: .AVI (bit0, as .MP4)
        jr      z,tg_av
        cp      'M'
        jr      nz,tc_no
        inc     hl
        ld      a,(hl)
        cp      '4'                     ; V1.13.28: .M4V
        jr      z,tg_m4
        and     0DFh
        inc     hl
        cp      'V'
        ld      b,8
        jr      z,tg_c
        cp      'K'                     ; V1.13.14: .MKV (bit0, as .MP4)
        jr      z,tg_mk
        cp      'O'                     ; V1.13.28: .MOV
        jr      z,tg_mk
        cp      'P'
        jr      nz,tc_no
        ld      a,(hl)
        cp      '4'
        jr      nz,tc_no
tg_b4:  ld      b,1
        jr      tg_c
tg_av:  inc     hl
        ld      a,(hl)
        and     0DFh
        cp      'V'
        jr      nz,tc_no
        inc     hl
        ld      a,(hl)
        and     0DFh
        cp      'I'
        jr      z,tg_b4
        jr      tc_no
tg_m4:  inc     hl
tg_mk:  ld      a,(hl)
        and     0DFh
        cp      'V'
        jr      z,tg_b4
        jr      tc_no
tg_c:   ld      a,(tc_caps)
        and     b
        jr      z,tc_no
        ld      a,b                     ; the wait: 100 frames for an MV, 150 for an MP4 (the cartridge decodes a key frame)
        cp      1
        ld      a,100
        jr      nz,tg_t
        ld      a,150
tg_t:   ld      (tc_to),a
        ld      c,19h                   ; _CURDRV: the drive the list shows (0 = A:)
        call    BDOS
        ld      (tc_dr),a
        ld      hl,tc_bad               ; a drive the cartridge could not read before (not a virtual hard disk): the MSX does it
        cp      (hl)
        jp      z,tc_no
; SETPATH (2Ah): the drive, then "\folder\NAME.EXT" and a zero.  The folder comes from _GETCD (no leading backslash)
        ld      de,PB+1
        ld      b,0
        ld      c,59h                   ; _GETCD
        call    BDOS
        ld      a,5Ch
        ld      (PB),a
        ld      hl,PB+1
        ld      a,(hl)
        or      a
        jr      z,ps_s                  ; the root: "\NAME"
ps_e:   inc     hl
        ld      a,(hl)
        or      a
        jr      nz,ps_e
        ld      (hl),5Ch
        inc     hl
ps_s:   ex      de,hl
        ld      hl,(u_ent)
        inc     hl
ps_c:   ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jr      nz,ps_c
        ld      a,2Ah
        out     (24h),a
        ld      a,(tc_dr)
        out     (26h),a
        ld      hl,PB
ps_t:   ld      a,(hl)
        inc     hl
        out     (26h),a
        or      a
        jr      nz,ps_t
        ld      a,(5023h)               ; V1.13.27: a picture in colour: THUMBFMT (34h): 192, 54, the 16 colours of the list (the cartridge finds the nearest ones)
        cp      2
        jr      nz,tg_nc
        ld      a,34h
        out     (24h),a
        ld      a,192
        out     (26h),a
        ld      a,54
        out     (26h),a
        ld      hl,(5021h)
        ld      bc,32*256+26h
tg_cp:  outi
        jr      nz,tg_cp
tg_nc:
; THUMB (31h): f = FFFDh (the file of SETPATH), item 0, position 32/256 of the length, flags 0 (the whole scene stretched, contrast automatic)
        ld      a,31h
        out     (24h),a
        ld      hl,tc_req
        ld      b,6
tg_q:   ld      a,(hl)
        inc     hl
        out     (26h),a
        djnz    tg_q
        ld      a,(tc_to)
        ld      b,a                     ; wait up to tc_to frames: bit7 of 24h = ready; neither bit0 (busy) nor bit7 = there is no request
tg_w:   in      a,(24h)
        bit     7,a
        jr      nz,tg_g
        and     1
        jr      z,tg_f
        halt
        push    bc
        call    tg_key                  ; V1.13.25: a key in the list view: THUMBABORT, back to t_thumb (over th_gen and its caller)
        pop     bc
        jr      nz,tg_ab
        djnz    tg_w
        ld      a,33h                   ; too slow: THUMBABORT, the MSX does it
        out     (24h),a
tg_f:   scf
        ret
tg_ab:  ld      a,33h
        out     (24h),a
        pop     hl
        pop     hl
        ret
; THUMBGET (32h): the code, the length (2 bytes), then 32 rows of 56 bytes
tg_g:   ld      a,32h
        out     (24h),a
        in      a,(25h)
        or      a
        jr      z,tg_k
        cp      9
        jr      nz,tg_f
        ld      a,(tc_dr)               ; 9 = the drive is not a virtual hard disk: not again for this drive
        ld      (tc_bad),a
        jr      tg_f
tg_k:   in      a,(25h)
        in      a,(25h)
        ld      a,(5023h)
        cp      2
        jr      nz,tg_kg
        xor     a                       ; in colour: 54 rows of 96 bytes, ready for the VRAM
        ld      (tc_r),a
tg_kc:  ld      hl,STG
        ld      bc,96*256+25h
        inir
        call    tc_vr
        jr      c,tg_kc
        jp      tc_end
tg_kg:
        ld      hl,CM                   ; CM[i] = high byte of i * 299 (112 / 96 * 256), i = 0..95
        ld      de,0
zc_a:   ld      bc,299
cm_l:   ld      (hl),d
        inc     hl
        ex      de,hl
        add     hl,bc
        ex      de,hl
        ld      a,l
zc_b:   cp      (CM+96) and 255
        jr      nz,cm_l
        xor     a
        ld      (tc_r),a
        ld      (tc_cur),a
zc_c:   ld      hl,157                  ; the source row of tile row r = high byte of (157 + r * 315) (32 / 26 * 256 = 315), 0..31
        ld      (tc_acc),hl
tg_r:   ld      hl,(tc_acc)
        ld      a,h
        ld      (tc_sr),a
zc_d:   ld      de,315
        add     hl,de
        ld      (tc_acc),hl
tg_s:   ld      a,(tc_cur)              ; read the source rows up to this one (the rows before it are skipped)
        ld      hl,tc_sr
        cp      (hl)
        jr      z,tg_rd
        jr      nc,tg_h
tg_rd:  ld      hl,TMP
        ld      b,56
        ld      c,25h
        inir
        ld      hl,tc_cur
        inc     (hl)
        jr      tg_s
tg_h:   ld      a,(tc_r)                ; the dither values of this row: th_bay[(row and 3) * 4 ...] -> th_bt
        and     3
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,th_bay
        add     hl,de
        ld      de,th_bt
        ld      bc,4
        ldir
        ld      de,CM
        ld      ix,STG
zc_e:   ld      a,24
        ld      (tc_n),a
tg_p:   PIX     0
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      b,a
        PIX     1
        or      b
        ld      (ix+0),a
        PIX     2
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      b,a
        PIX     3
        or      b
        ld      (ix+1),a
        inc     ix
        inc     ix
        ld      hl,tc_n
        dec     (hl)
        jp      nz,tg_p
        call    tc_vr
        jp      c,tg_r
tc_end: di
        xor     a
        out     (99h),a
        ld      a,8Eh                   ; R#14 = 0 again
        out     (99h),a
        ei
        or      a                       ; NC = made
        ret
; the row to the VRAM (page 1): y * 256 + column * 48 (the same place as tg_sd of the thumbnail module)
tc_vr:  ld      a,(th_slot)
        and     3
zc_i:   nop                             ; (192 pixels: add a,a)
        ld      b,a
        add     a,a
zc_f:   add     a,b
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      l,a
        call    th_row26
        ld      b,a
        ld      a,(tc_r)
        add     a,b
        ld      h,a
        rlca
        rlca
        and     3
        or      4                       ; R#14 = A16 .. A14
        di
        out     (99h),a
        ld      a,8Eh
        out     (99h),a
        ld      a,l
        out     (99h),a
        ld      a,h
        and     3Fh
        or      40h
        out     (99h),a
        ei
        ld      hl,STG
zc_g:   ld      b,48
        ld      c,98h
        otir
        ld      hl,tc_r
        inc     (hl)
        ld      a,(hl)
zc_h:   cp      26
        ret                             ; CY = more rows
zc_t:   ; where, tile view, list view, list view in colour
        defw    zc_a+1
        defb    43,224,224
        defw    zc_a+2
        defb    1,0,0
        defw    zc_b+1
        defb    (CM+96) and 255,(CM+128) and 255,0
        defw    zc_c+1
        defb    157,114,114
        defw    zc_d+1
        defb    59,228,228
        defw    zc_d+2
        defb    1,0,0
        defw    zc_e+1
        defb    24,32,32
        defw    zc_f
        defb    80h,87h,80h
        defw    zc_g+1
        defb    48,64,96
        defw    zc_h+1
        defb    26,36,54
        defw    zc_i
        defb    0,0,87h
        defw    tc_req+5
        defb    0,0,4
        defb    0
tc_req: defb    0FDh,0FFh,0,0,32,0
tc_caps:defb    0
tc_bad: defb    0FFh
tc_dr:  defb    0
tc_to:  defb    100
tc_r:   defb    0
tc_cur: defb    0
tc_sr:  defb    0
tc_n:   defb    0
tc_acc: defw    0
        defs    9500h+3FEh-$
        defw    BSTAMP
