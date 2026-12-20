; ============================================================
;  s6eng.inc - SCREEN 6 (512 x 212, 4 colours) drawing engine for the X86MV list screens
;  needs: FONTC (96 glyphs x 8 rows, bit7 = leftmost), FONTW (96 advance widths), ROWBUF (8*RB bytes), TBUF (16 bytes, page aligned), s6vars.inc
;  colours: 0 navy, 1 cream, 2 amber, 3 cyan.  characters 1..15 are 8x8 icons (s6_icons)
; ============================================================
RB      equ     65                      ; bytes of one composed text row (1 bit pixels): at most 520 pixels

; wait until the VDP command engine is idle (S#2 bit 0)
s6_vwait:
        di
        ld      a,2
        out     (99h),a
        ld      a,8Fh
        out     (99h),a
sv1:    in      a,(99h)
        rrca
        jr      c,sv1
        xor     a
        out     (99h),a
        ld      a,8Fh
        out     (99h),a
        ei
        ret

; fill rectangle s6_rx, s6_ry, s6_rw, s6_rh (words) with colour s6_rc: HMMV when x and w are multiples of 4, else LMMV (slow: thin lines only)
s6_fill:
        call    s6_vwait
        ld      a,(s6_rc)
        and     3
        ld      b,a
        ld      a,(s6_rx)
        ld      c,a
        ld      a,(s6_rw)
        or      c
        and     3
        ld      a,b
        ld      c,80h                   ; LMMV (IMP)
        jr      nz,sf_g
        add     a,a
        add     a,a
        or      b
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      b
        ld      c,0C0h                  ; HMMV
sf_g:   ld      (s6_fc),a
        di
        ld      a,36
        out     (99h),a
        ld      a,91h                   ; R#17 = 36, auto increment
        out     (99h),a
        ld      hl,s6_rx
        ld      b,8
        push    bc
        ld      c,9Bh
        otir                            ; R#36..43: DX DY NX NY
        pop     bc
        ld      a,(s6_fc)
        out     (9Bh),a                 ; R#44 colour
        xor     a
        out     (9Bh),a                 ; R#45
        ld      a,c
        out     (9Bh),a                 ; R#46 command
        ei
        ret

; call s6_rect / defw x,y,w,h / defb colour
s6_rect:
        ex      (sp),hl
        ld      de,s6_rx
        ld      bc,9
        ldir
        ex      (sp),hl
        jp      s6_fill

; call s6_box / defw x,y,w,h / defb colour : 1 pixel frame
s6_box: pop     hl
        ld      de,b_x
        ld      bc,9
        ldir
        push    hl
pp_box: ld      hl,(b_x)                ; V1.11.16: the same frame with b_x.. already set (the popups call it: it was a copy of this body)
        ld      (s6_rx),hl
        ld      hl,(b_y)
        ld      (s6_ry),hl
        ld      hl,(b_w)
        ld      (s6_rw),hl
        ld      hl,1
        ld      (s6_rh),hl
        ld      a,(b_c)
        ld      (s6_rc),a
        call    s6_fill                 ; top
        ld      hl,(b_y)
        ld      de,(b_h)
        add     hl,de
        dec     hl
        ld      (s6_ry),hl
        call    s6_fill                 ; bottom
        ld      hl,(b_y)
        ld      (s6_ry),hl
        ld      hl,(b_h)
        ld      (s6_rh),hl
        ld      hl,1
        ld      (s6_rw),hl
        call    s6_fill                 ; left
        ld      hl,(b_x)
        ld      de,(b_w)
        add     hl,de
        dec     hl
        ld      (s6_rx),hl
        jp      s6_fill                 ; right

; call s6_t (left) / s6_tr (x = right edge) / s6_tc (x = centre) : defw x / defb y,fg,bg / defb "text",0
s6_tr:  ld      a,1
        jr      t_0
s6_tc:  ld      a,2
        jr      t_0
s6_t:   xor     a
t_0:    ld      (s6_al),a
        pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (s6_tx),de
        ld      a,(hl)
        ld      (s6_ty),a
        inc     hl
        ld      a,(hl)
        ld      (s6_fg),a
        inc     hl
        ld      a,(hl)
        ld      (s6_bg),a
        inc     hl
        ld      de,500
        ld      (s6_lim),de
        push    hl
t_e:    ld      a,(hl)
        inc     hl
        or      a
        jr      nz,t_e
        ex      (sp),hl                 ; HL = the string, the return address is behind it
        jr      s6_ta

; HL = string; s6_tx, s6_ty, s6_fg, s6_bg, s6_lim set; s6_al = 0 left / 1 right edge / 2 centre
s6_ta:  ld      a,(s6_al)
        or      a
        jr      z,s6_text
        push    hl
        call    s6_width                ; DE = width
        pop     hl
        ld      a,(s6_al)
        cp      2
        jr      nz,ta_1
        srl     d
        rr      e
ta_1:   push    hl
        ld      hl,(s6_tx)
        or      a
        sbc     hl,de
        jr      nc,ta_2
        ld      hl,0
ta_2:   ld      (s6_tx),hl
        pop     hl
; HL = ASCIIZ string; the pixels of the text rectangle (from the 4-pixel byte containing x) are written: text and background colour
s6_text:
        ld      (s6_s),hl
        xor     a
        ld      (s6_ro),a
        ld      a,8
        ld      (s6_nr),a
        call    s6_clr
        call    s6_run
        jp      s6_send
; clear the composed rows, start the position at the pixel phase of x
s6_clr: ld      hl,ROWBUF
        ld      de,ROWBUF+1
        ld      bc,12*RB-1
        ld      (hl),0
        ldir
        ld      a,(s6_tx)
        and     3
        ld      l,a
        ld      h,0
        ld      (s6_cx),hl              ; pixel position in the composed rows
        ret
; compose the ASCII string at s6_s into the rows (from row s6_ro) at s6_cx
s6_run:
st_c:   ld      hl,(s6_s)
        ld      a,(hl)
        inc     hl
        ld      (s6_s),hl
        or      a
        ret     z
        cp      20h
        jr      nc,st_n
        dec     a                       ; icon 1..15
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,s6_icons
        add     hl,de
        ld      (s6_gp),hl
        ld      a,8
        ld      (s6_adv),a
        jr      st_g
st_n:   sub     20h
        cp      60h
        jr      c,st_o
        ld      a,1Fh                   ; '?'
st_o:   ld      e,a
        ld      d,0
        ld      hl,FONTW
        add     hl,de
        ld      c,(hl)
        ld      a,c
        ld      (s6_adv),a
        ld      l,e
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,FONTC
        add     hl,de
        ld      (s6_gp),hl
st_g:   ld      a,(s6_adv)
        ld      c,a
        ld      hl,(s6_cx)
        ld      b,0
        add     hl,bc                   ; end of this glyph
        ld      (s6_ncx),hl
        ld      hl,(s6_lim)
        ld      a,(s6_tx)
        and     3
        add     a,l
        ld      l,a
        jr      nc,st_l1
        inc     h
st_l1:  ld      de,(s6_ncx)
        or      a
        sbc     hl,de                   ; limit + phase - end
        ret     c                       ; would not fit: stop
        ld      hl,(s6_cx)
        ld      a,l
        and     7
        ld      (s6_sh),a
        srl     h
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l                       ; byte index
        ld      de,ROWBUF
        add     hl,de
        ld      a,(s6_ro)
        or      a
        jr      z,st_ro
        ld      de,RB
        add     hl,de
st_ro:  ld      (s6_rp),hl
        ld      c,8
st_r:   ld      hl,(s6_gp)
        ld      a,(hl)
        inc     hl
        ld      (s6_gp),hl
        ld      d,a
        ld      e,0
        ld      a,(s6_sh)
        or      a
        jr      z,st_ns
        ld      b,a
st_sh:  srl     d
        rr      e
        djnz    st_sh
st_ns:  ld      hl,(s6_rp)
        ld      a,(hl)
        or      d
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      e
        ld      (hl),a
        ld      hl,(s6_rp)
        ld      de,RB
        add     hl,de
        ld      (s6_rp),hl
        dec     c
        jr      nz,st_r
        ld      hl,(s6_ncx)
        ld      (s6_cx),hl
        jp      st_c
; colour table and send: s6_nr rows of the composed text to the VRAM at (s6_tx, s6_ty)
s6_send:
        ; colour table T[n] = (E[n] & fg*55h) | (~E[n] & bg*55h), n = 0..15
        ld      a,(s6_fg)
        and     3
        ld      b,a
        add     a,a
        add     a,a
        or      b
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      b
        ld      (s6_fp),a
        ld      a,(s6_bg)
        and     3
        ld      b,a
        add     a,a
        add     a,a
        or      b
        ld      b,a
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      b
        ld      (s6_bp),a
        ld      hl,s6_ex4
        ld      de,TBUF
        ld      b,16
st_t:   ld      a,(hl)                  ; E
        inc     hl
        push    hl
        ld      c,a
        ld      a,(s6_fp)
        and     c
        ld      l,a                     ; E & fg
        ld      a,c
        cpl
        ld      c,a
        ld      a,(s6_bp)
        and     c                       ; ~E & bg
        or      l
        pop     hl
        ld      (de),a
        inc     de
        djnz    st_t
        ; bytes per row = (cx + 7) / 8
        ld      hl,(s6_cx)
        ld      de,7
        add     hl,de
        srl     h
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l
        ld      a,l
        or      a
        ret     z
        ld      (s6_nb),a
        call    s6_vwait
        ; VRAM byte of the first pixel row: y * 128 + x / 4
        ld      hl,(s6_tx)
        srl     h
        rr      l
        srl     h
        rr      l
        ld      (s6_bx),hl
        ld      a,(s6_ty)
        ld      h,a
        ld      l,0
        srl     h
        rr      l                       ; y * 128
        ld      de,(s6_bx)
        add     hl,de
        ld      (s6_va),hl
        ld      hl,ROWBUF
        ld      (s6_rp),hl
        ld      a,(s6_nr)
        ld      c,a
st_w:   ld      hl,(s6_va)
        call    s6_vset
        ld      hl,(s6_rp)
        ld      a,(s6_nb)
        ld      b,a
        ld      d,TBUF/256
st_x:   ld      a,(hl)
        inc     hl
        push    af
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        ld      e,a
        ld      a,(de)
        out     (98h),a
        pop     af
        and     0Fh
        ld      e,a
        ld      a,(de)
        out     (98h),a
        djnz    st_x
        ld      hl,(s6_rp)
        ld      de,RB
        add     hl,de
        ld      (s6_rp),hl
        ld      hl,(s6_va)
        ld      de,128
        add     hl,de
        ld      (s6_va),hl
        dec     c
        jr      nz,st_w
        ret


; compose the bitmap at BMB (s6_bh rows of s6_bpr bytes, 8 pixels per byte, bit7 = leftmost) at s6_cx
s6_blt: ld      hl,(s6_cx)
        ld      a,l
        and     7
        ld      (s6_sh),a
        srl     h
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l
        ld      de,ROWBUF
        add     hl,de
        ld      (s6_rp),hl
        ld      hl,BMB
        ld      (s6_gp),hl
        ld      a,(s6_bh)
        ld      c,a
bl_r:   ld      a,(s6_bpr)
        ld      (u_k),a
        ld      hl,(s6_rp)
        ld      (u_q),hl
bl_k:   ld      hl,(s6_gp)
        ld      a,(hl)
        inc     hl
        ld      (s6_gp),hl
        ld      d,a
        ld      e,0
        ld      a,(s6_sh)
        or      a
        jr      z,bl_n
        ld      b,a
bl_s:   srl     d
        rr      e
        djnz    bl_s
bl_n:   ld      hl,(u_q)
        ld      a,(hl)
        or      d
        ld      (hl),a
        inc     hl
        ld      a,(hl)
        or      e
        ld      (hl),a
        ld      (u_q),hl
        ld      hl,u_k
        dec     (hl)
        jr      nz,bl_k
        ld      hl,(s6_rp)
        ld      de,RB
        add     hl,de
        ld      (s6_rp),hl
        dec     c
        jr      nz,bl_r
        ret

; mixed string (UTF-8): HL = ASCIIZ, s6_tx s6_ty s6_fg s6_bg s6_lim set.  English letters use the built-in font, runs of bytes from 80h up
; (Korean, ...) are drawn by the cartridge (command 30h).  ASCII rows start at row 1 of 11 composed rows, the Korean bitmap at row 0.
s6_u8:  ld      (u8_p),hl
        ld      a,1
        ld      (s6_ro),a
        ld      a,11
        ld      (s6_nr),a
        call    s6_clr
u8_l:   ld      hl,(u8_p)
        ld      a,(hl)
        or      a
        jp      z,u8_e
        cp      80h
        jr      nc,u8_k
        ld      b,0                     ; run of ASCII bytes
u8_a:   ld      a,(hl)
        or      a
        jr      z,u8_a1
        cp      80h
        jr      nc,u8_a1
        inc     hl
        inc     b
        jr      u8_a
u8_a1:  ld      a,(hl)                  ; HL = end of the run
        ld      (u8_sv),a
        ld      (hl),0
        push    hl
        ld      hl,(u8_p)
        ld      (s6_s),hl
        call    s6_run
        pop     hl
        ld      a,(u8_sv)
        ld      (hl),a
        ld      (u8_p),hl
        ld      hl,(s6_ncx)
        ld      de,(s6_cx)
        or      a
        sbc     hl,de                   ; did the run end by the limit (the last glyph was refused)?
        jr      u8_l
u8_e:   jp      s6_send
u8_k:   ld      b,0                     ; run of bytes from 80h up (at most 100)
u8_k1:  ld      a,(hl)
        cp      80h
        jr      c,u8_k2
        inc     hl
        inc     b
        ld      a,b
        cp      100
        jr      c,u8_k1
u8_k2:  ld      a,b
        ld      (u8_n),a
        ; room in pixels = lim + phase - cx
        ld      hl,(s6_lim)
        ld      a,(s6_tx)
        and     3
        add     a,l
        ld      l,a
        jr      nc,u8_r1
        inc     h
u8_r1:  ld      de,(s6_cx)
        or      a
        sbc     hl,de
        jp      c,u8_e                  ; no room
        ld      a,h
        or      a
        jr      z,u8_r2
        ld      l,255
u8_r2:  ld      a,l
        or      a
        jp      z,u8_e
        ld      (u8_room),a
        ld      a,30h
        call    vx_cmd                  ; TEXT: code 0 = UTF-8, height 9, width limit, length, the bytes
        xor     a
        call    vx_par
        ld      a,9
        call    vx_par
        ld      a,(u8_room)
        call    vx_par
        xor     a
        call    vx_par
        ld      a,(u8_n)
        call    vx_par
        ld      a,(u8_n)
        ld      b,a
        ld      hl,(u8_p)
u8_t:   ld      a,(hl)
        inc     hl
        push    bc
        call    vx_par
        pop     bc
        djnz    u8_t
        call    vx_st
        bit     3,a
        jp      nz,u8_e
        call    vx_rd                   ; bytes used
        ld      (u8_u),a
        call    vx_rd                   ; characters drawn
        call    vx_rd
        ld      (u8_w),a                ; width
        call    vx_rd
        call    vx_rd
        ld      (s6_bh),a               ; height
        ld      a,(u8_w)
        or      a
        jp      z,u8_e
        add     a,7
        rrca
        rrca
        rrca
        and     1Fh
        ld      (s6_bpr),a
        ld      a,(s6_bh)
        cp      11
        jp      nc,u8_e
        or      a
        jp      z,u8_e
        ld      c,a                     ; rows
        ld      hl,BMB
u8_b:   ld      a,(s6_bpr)
        ld      b,a
u8_b1:  call    vx_rd
        ld      (hl),a
        inc     hl
        djnz    u8_b1
        dec     c
        jr      nz,u8_b
        call    s6_blt
        ld      a,(u8_w)
        ld      e,a
        ld      d,0
        ld      hl,(s6_cx)
        add     hl,de
        ld      (s6_cx),hl
        ld      a,(u8_u)
        or      a
        jp      z,u8_e
        ld      c,a
        ld      b,0
        ld      hl,(u8_p)
        add     hl,bc
        ld      (u8_p),hl
        ld      a,(u8_n)                ; fewer bytes used than sent: out of room
        cp      c
        jp      nz,u8_e
        jp      u8_l

; label: call s6_l / defw x / defb y,fg,bg / defb "English",0,"UTF-8 text",0   (the UTF-8 form when the cartridge draws text, else English)
s6_l:   pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      (s6_tx),de
        ld      a,(hl)
        ld      (s6_ty),a
        inc     hl
        ld      a,(hl)
        ld      (s6_fg),a
        inc     hl
        ld      a,(hl)
        ld      (s6_bg),a
        inc     hl
        ld      de,500
        ld      (s6_lim),de
        ld      (u8_e0),hl              ; the English text
sl_1:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,sl_1
        ld      (u8_u0),hl              ; the UTF-8 text
sl_2:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,sl_2
        push    hl                      ; return address: behind the labels
        ld      hl,(u8_e0)
        ld      a,(VC_CAPS)
        and     4
        jp      z,s6_u8
        ld      hl,(u8_u0)
        jp      s6_u8

; VRAM write address HL
s6_vset:
        di
        ld      a,h
        rlca
        rlca
        and     3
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
        ret

; pixel width of the string at HL -> DE
s6_width:
        ld      de,0
sw_l:   ld      a,(hl)
        inc     hl
        or      a
        ret     z
        cp      20h
        jr      nc,sw_n
        ld      a,8
        jr      sw_a
sw_n:   sub     20h
        cp      60h
        jr      c,sw_o
        ld      a,1Fh
sw_o:   push    hl
        ld      l,a
        ld      h,0
        ld      bc,FONTW
        add     hl,bc
        ld      a,(hl)
        pop     hl
sw_a:   add     a,e
        ld      e,a
        jr      nc,sw_l
        inc     d
        jr      sw_l

s6_ex4: defb    00h,03h,0Ch,0Fh,30h,33h,3Ch,3Fh,0C0h,0C3h,0CCh,0CFh,0F0h,0F3h,0FCh,0FFh
; icons 1.. : 1 folder, 2 film, 3 check
s6_icons:
        defb    00h,78h,0FEh,0FEh,0FEh,0FEh,0FEh,00h            ; 1 folder
        defb    0FEh,0AAh,0FEh,82h,82h,0FEh,0AAh,0FEh           ; 2 film strip
        defb    00h,02h,06h,8Ch,0D8h,70h,20h,00h               ; 3 check

; SCREEN 6 registers + palette; clears the page with colour 0
s6_init:
        ld      a,(0FFE8h)              ; RG9SAV: keep the PAL bit
        and     02h
        or      80h
        ld      (s6_r9),a
        di
        ld      hl,s6_rtab
        ld      b,s6_rcnt
si1:    ld      a,(hl)
        out     (99h),a
        inc     hl
        ld      a,(hl)
        out     (99h),a
        inc     hl
        djnz    si1
        xor     a
        out     (99h),a
        ld      a,90h
        out     (99h),a
        ld      hl,s6_pal
        ld      c,9Ah
        ld      b,8
        otir
        ei
        call    s6_rect
        defw    0,0,512,212
        defb    0
        ret
s6_rtab:defb    08h,80h                 ; R#0  SCREEN 6
        defb    60h,81h                 ; R#1  display on
        defb    1Fh,82h                 ; R#2  page 0
        defb    00h,87h                 ; R#7
        defb    0Ah,88h                 ; R#8  sprites off
s6_r9:  defb    80h,89h                 ; R#9  212 lines
        defb    00h,92h                 ; R#18
        defb    00h,97h                 ; R#23
        defb    00h,99h                 ; R#25 (no YJK)
        defb    00h,8Eh                 ; R#14
s6_rcnt equ     10
s6_pal: defb    01h,00h, 76h,07h, 70h,05h, 06h,06h      ; 0 navy, 1 cream, 2 amber, 3 cyan
