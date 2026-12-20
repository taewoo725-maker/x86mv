; the tile table of this format (once, behind the parameter copy): comb = (foreground lit) * 2 + (background lit)
m8_cvtab:
        ld      hl,m8_cvt
        ld      c,0
cvt_c:  ld      a,(m8_nib)
        or      a
        jr      nz,cvt_n
        ld      a,(m8_cbg)              ; o0 = what a dot with bit 0 becomes, o1 = bit 1
        bit     0,c
        jr      z,cvt_a
        ld      a,(m8_cfg)
cvt_a:  ld      (hl),a
        inc     hl
        ld      a,(m8_cbg)
        bit     1,c
        jr      z,cvt_b
        ld      a,(m8_cfg)
cvt_b:  ld      (hl),a
        inc     hl
        jr      cvt_nx
cvt_n:  ld      b,0                     ; B = the dot pair (bit 1 = first dot, bit 0 = second): its byte
cvt_i:  xor     a
        bit     1,b
        jr      nz,cvt_a1
        bit     0,c
        jr      cvt_a2
cvt_a1: bit     1,c
cvt_a2: jr      z,cvt_b0
        ld      a,(m8_fh)
cvt_b0: ld      e,a
        bit     0,b
        jr      nz,cvt_b1
        bit     0,c
        jr      cvt_b2
cvt_b1: bit     1,c
cvt_b2: ld      a,e
        jr      z,cvt_st
        ld      d,a
        ld      a,(m8_fl)
        or      d
cvt_st: ld      (hl),a
        inc     hl
        inc     b
        ld      a,b
        cp      4
        jr      c,cvt_i
cvt_nx: inc     c
        ld      a,c
        cp      4
        jr      c,cvt_c
        ret

; once per frame: let ui_draw render the bars into OVB (ov_on = 0: hidden).  It names the SCREEN of this file in its badge (vmode, VC_P4) and draws the
; plain 8.3 title (br_on = 0: no long name from the cartridge).
m8_uidraw:
        ld      a,(m8_fmt)              ; V1.11.27: MV6 has its own bar (m8bar6.inc), drawn after the picture
        cp      '6'
        jr      nz,ud_0
        xor     a
        ld      (ov_on),a
        ret
ud_0:   ld      a,(ov_ok)
        or      a
        jr      nz,ud_1
        ld      (ov_on),a
        ret
ud_1:   ld      a,(vmode)
        push    af
        ld      a,(VC_P4)
        push    af
        ld      a,(br_on)
        push    af
        ld      a,(m8_fmt)              ; format letter -> SCREEN: 5 6 7 8, A B C = 10 11 12
        cp      'A'
        jr      c,ud_2
        sub     'A'-10-'0'
ud_2:   sub     '0'
        ld      (VC_P4),a
        ld      a,1
        ld      (vmode),a
        xor     a
        ld      (br_on),a
        call    ui_draw
        pop     af
        ld      (br_on),a
        pop     af
        ld      (VC_P4),a
        pop     af
        ld      (vmode),a
        ld      a,(ov_on)
        or      a
        ret     z
        ld      hl,ov_sg                ; the bars changed (second, progress cell, volume, pause): convert them again into the VRAM cache
        ld      de,m8_osg
        ld      b,8
us_c:   ld      a,(de)
        cp      (hl)
        jr      nz,us_n
        inc     hl
        inc     de
        djnz    us_c
        ret
us_n:   ld      hl,ov_sg
        ld      de,m8_osg
        ld      bc,8
        ldir
        jp      m8_ocache

; ---- the converted bars live in the VRAM: lines 192-255 of page 0 (24 lines of the title bar, then 40 of the bottom bar), a corner no picture uses.
;      m8_ocache brings them up to date (when the bars changed): only the tile lines that differ from the last time are converted and written there.
;      The last tiles (4 KB, as in OVB) are kept in the free corner of page 1 (its last 4 KB).  m8_ovput copies the bars over the new picture with
;      two VDP HMMM commands (no CPU work) ----
m8_ocache:
        ld      a,(m8_all)
        or      a
        jr      nz,oc_nr
        ld      a,(m8_pm)               ; the old tiles from the VRAM into BUF (BUF is free here)
        add     a,a
        dec     a
        call    oc_setr
        ld      hl,BUF
        ld      c,VDP_D
        ld      d,16
oc_rd:  ld      b,0
        inir
        dec     d
        jr      nz,oc_rd
oc_nr:  ld      a,(m8_nib)              ; R#14 of the cache: 0C000h (256 bytes a line) -> 3, 6000h (128 bytes a line) -> 1
        or      a
        ld      a,3
        jr      z,oc_c
        ld      a,1
oc_c:   di
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        ei
        ld      de,OVB
        ld      (m8_cvs0),de
        xor     a
        ld      (m8_cvl),a
        ld      a,8
        ld      (m8_cvr),a
ov_row: ld      a,8
        ld      (m8_cvy),a
ov_line:ld      hl,(m8_cvs0)
        ld      (m8_cvs),hl
        xor     a
        ld      (m8_cvc),a
ov_col: ld      hl,(m8_cvs)             ; new pattern byte B, colour byte C (the colours lie 800h behind the patterns)
        ld      b,(hl)
        set     3,h
        ld      c,(hl)
        ld      a,(m8_all)
        or      a
        jr      nz,ov_dirty
        ld      a,h                     ; the same tile line as last time (BUF = OVB - 4000h)?
        sub     40h
        ld      h,a
        ld      a,(hl)
        cp      c
        jr      nz,ov_dirty
        res     3,h
        ld      a,(hl)
        cp      b
        jp      z,ov_nx
ov_dirty:
        ld      a,(m8_nib)              ; address in the cache: line cl, tile c
        or      a
        ld      a,(m8_cvc)
        jr      nz,ov_a1
        add     a,a
        add     a,a
        add     a,a
        ld      d,a                     ; A7..A0 = c * 8
        ld      a,(m8_cvl)
        or      40h
        ld      e,a                     ; write + A13..A8 = cl
        jr      ov_a2
ov_a1:  add     a,a
        add     a,a
        ld      d,a                     ; c * 4
        ld      a,(m8_cvl)
        srl     a                       ; carry = odd line = the second half of the 256 bytes
        ld      e,a
        jr      nc,ov_a3
        ld      a,d
        add     a,128
        ld      d,a
ov_a3:  ld      a,e
        or      60h
        ld      e,a
ov_a2:  di
        ld      a,d
        out     (VDP_C),a
        ld      a,e
        out     (VDP_C),a
        ei
        ld      a,c                     ; comb = (foreground nibble <> 0) * 2 + (background nibble <> 0)
        cp      10h
        ccf
        sbc     a,a
        and     2
        ld      d,a
        ld      a,c
        and     0Fh
        add     a,0FFh
        sbc     a,a
        and     1
        or      d
        ld      c,a
        ld      h,high m8_cvt
        ld      a,(m8_nib)
        or      a
        jr      nz,ov_pr
        ld      a,c                     ; ---- one byte per dot: H = what bit 0 becomes, L = bit 1
        add     a,a
        ld      l,a
        ld      a,(hl)
        inc     l
        ld      l,(hl)
        ld      h,a
        ld      a,b
        or      a
        jr      z,ov_f0
        inc     a
        jr      z,ov_f1
        ld      a,h
        xor     l
        ld      c,a
        rept    8
        rl      b
        sbc     a,a
        and     c
        xor     h
        out     (VDP_D),a
        endm
        jp      ov_nx
ov_f0:  ld      a,h
        jr      ov_fl
ov_f1:  ld      a,l
ov_fl:  rept    8
        out     (VDP_D),a
        nop
        nop
        endm
        jp      ov_nx
ov_pr:  ld      a,c                     ; ---- two dots per byte (MV5 / MV6): the table gives the byte of each dot pair
        add     a,a
        add     a,a
        ld      e,a
        ld      a,b
        or      a
        jr      nz,ov_pg
        ld      l,e
        ld      a,(hl)
        rept    4
        out     (VDP_D),a
        nop
        nop
        endm
        jp      ov_nx
ov_pg:  rept    4
        ld      a,b
        rlca
        rlca
        and     3
        add     a,e
        ld      l,a
        ld      a,(hl)
        out     (VDP_D),a
        sla     b
        sla     b
        endm
ov_nx:  ld      hl,m8_cvc
        inc     (hl)
        ld      hl,(m8_cvs)
        ld      a,l
        add     a,8
        ld      l,a
        ld      (m8_cvs),hl
        ld      a,(m8_cvc)
        cp      32
        jp      c,ov_col
        ld      hl,(m8_cvs0)            ; the next line of the tile row
        inc     hl
        ld      (m8_cvs0),hl
        ld      hl,m8_cvl
        inc     (hl)
        ld      hl,m8_cvy
        dec     (hl)
        jp      nz,ov_line
        ld      hl,(m8_cvs0)            ; 8 lines done: the next tile row (patterns 100h further than where this one began)
        ld      bc,0F8h
        add     hl,bc
        ld      (m8_cvs0),hl
        ld      hl,m8_cvr
        dec     (hl)
        jp      nz,ov_row
        xor     a
        ld      (m8_all),a
        ld      a,(m8_pm)               ; the new tiles into the VRAM corner (for the next comparison)
        add     a,a
        dec     a
        call    oc_setw
        ld      hl,OVB
        ld      c,VDP_D
        ld      d,16
oc_wr:  ld      b,0
        otir
        dec     d
        jr      nz,oc_wr
        ret
; A = R#14 of the shadow corner (last 4 KB of page 1: A13..A8 = 30h): set the address to write / to read
oc_setw:ld      e,70h
        jr      oc_set
oc_setr:ld      e,30h
oc_set: di
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        xor     a
        out     (VDP_C),a
        ld      a,e
        out     (VDP_C),a
        ei
        ret

; the VDP command block (R#32..46): HMMM from the cache (SY 192 / 216) to the page not on screen (DY 0 / 152 + 256 * page), NX dots, NY lines
m8_hm:  defb    0,0, 192,0, 0,0, 0,0, 0,1, 24,0, 0,0, 0D0h
m8_ovput:
        ld      a,(ov_on)
        or      a
        ret     z
        ld      a,(m8_nxh)
        ld      (m8_hm+9),a
        ld      a,(m8_vhid)
        ld      (m8_hm+7),a             ; DY high = the page (256 lines a page in every format)
        ld      a,192
        ld      (m8_hm+2),a
        xor     a
        ld      (m8_hm+6),a
        ld      a,24
        ld      (m8_hm+10),a
        call    op_cmd                  ; title bar
        ld      a,192+24
        ld      (m8_hm+2),a
        ld      a,152
        ld      (m8_hm+6),a
        ld      a,40
        ld      (m8_hm+10),a
        call    op_cmd                  ; bottom bar
op_w:   di                              ; wait until the VDP command engine is idle (S#2 bit 0), then S#0 again
        ld      a,2
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
op_l:   in      a,(VDP_C)
        rra
        jr      c,op_l
        xor     a
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        ei
        ret
op_cmd: call    op_w
        di
        ld      a,32                    ; R#17 = 32, no increment stop: the 15 bytes go to R#32..46
        out     (VDP_C),a
        ld      a,91h
        out     (VDP_C),a
        ld      hl,m8_hm
        ld      bc,0F9Bh
        otir
        ei
        ret

; HL = offset in MV8 dots (row * 256 + x) -> HL = address in BUF (MV5 / MV6: two dots per byte)
m8_dest:ld      a,(m8_nib)
        or      a
        jr      z,md_1
        srl     h
        rr      l
md_1:   ld      de,BUF
        add     hl,de
        ret
