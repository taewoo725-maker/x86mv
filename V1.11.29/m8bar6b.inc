; ===== V1.11.29: the second piece of the module: read to PART2 (0CC80h, behind the variables of bar29.inc) when the TPA reaches 0D000h (ov_ok) =====
; ---- the colours of this picture: b6_mp = dark, light, bar, text (palette entries of m8_pal for MV5-MV7, a GRB byte for MV8, a grey Y value for MVA-MVC)
;      and the name of the badge ----
b6_pick:call    pk_col
        ld      hl,b6_name              ; "SCR" + the letter, or "SC1" + 0, 1, 2 for MVA, MVB, MVC (SCREEN 10, 11, 12)
        ld      (hl),'S'
        inc     hl
        ld      (hl),'C'
        inc     hl
        ld      a,(m8_fmt)
        cp      'A'
        jr      c,pn_r
        ld      (hl),'1'
        inc     hl
        sub     'A'-'0'
        jr      pn_e
pn_r:   ld      (hl),'R'
        inc     hl
        ld      a,(m8_fmt)
pn_e:   ld      (hl),a
        ret
pk_col: ld      a,(pf_ispal)
        or      a
        jp      z,pk_fix
pk_pal:  ld      ix,pf_npal
        ld      hl,m8_pal
        ld      de,b6_br
        ld      b,(ix+0)
pk_l:   push    bc
        ld      a,(hl)                  ; R*16 + B
        inc     hl
        ld      c,a
        ld      a,(hl)                  ; G
        inc     hl
        and     7
        ld      b,a
        ld      a,c
        and     7
        add     a,b
        ld      b,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        add     a,b
        pop     bc
        ld      (de),a                  ; brightness
        inc     de
        djnz    pk_l
        ld      hl,b6_br                ; dark = the first smallest, light = the first largest
        ld      a,(hl)
        ld      c,a
        ld      (pk_mx),a
        ld      e,0
        ld      d,0
        ld      b,1
        inc     hl
pk_m:   ld      a,(hl)
        cp      c
        jr      nc,pk_n
        ld      c,a
        ld      e,b
pk_n:   ld      a,(pk_mx)
        cp      (hl)
        jr      nc,pk_o
        ld      a,(hl)
        ld      (pk_mx),a
        ld      d,b
pk_o:   inc     hl
        inc     b
        ld      a,b
        cp      (ix+0)
        jr      c,pk_m
        ld      a,e
        ld      (b6_mp),a
        ld      a,d
        ld      (b6_mp+1),a
        ; bar = the bluest of the others: score 2B - R - G + 16
        ld      hl,m8_pal
        ld      b,0
        ld      d,0                     ; its index
pk_b:   ld      a,(b6_mp)
        cp      b
        jr      z,pk_x
        ld      a,(b6_mp+1)
        cp      b
        jr      z,pk_x
        ld      a,(hl)
        push    af
        and     7
        add     a,a
        ld      e,a                     ; 2B
        pop     af
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      c,a                     ; R (the score below keeps its own register)
        ld      a,e
        sub     c
        inc     hl
        ld      c,a
        ld      a,(hl)
        dec     hl
        and     7
        ld      e,a
        ld      a,c
        sub     e
        add     a,16
        ld      c,a                     ; score of this entry
        ld      a,(pk_bs)
        cp      c
        jr      nc,pk_x
        ld      a,c
        ld      (pk_bs),a
        ld      d,b
pk_x:   inc     hl
        inc     hl
        inc     b
        ld      a,b
        cp      (ix+0)
        jr      c,pk_b
        ld      a,d
        ld      (b6_mp+2),a
        ; text: dark on a bright bar (brightness >= 11), else light
        ld      hl,b6_br
        ld      c,a
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        cp      11
        ld      a,(b6_mp)
        jr      nc,pk_t
        ld      a,(b6_mp+1)
pk_t:   ld      (b6_mp+3),a
        ld      a,0
        ld      (pk_bs),a
        ld      a,(pf_exp)              ; MV6: the canvases hold the entries themselves, so the roles are the entries
        dec     a
        ret     nz
        ld      hl,b6_mp
        ld      de,b6_dk
        ld      bc,4
        ldir
        ret
pk_fix: ld      hl,(pf_fix)             ; MV8 / MVA-MVC: no palette in the file
        ld      de,b6_mp
        ld      bc,4
        ldir
        ld      a,(m8_fmt)
        cp      'C'
        ret     nz
        ld      a,0F8h                  ; SCREEN 12 has 5 bits of Y (F8h), 10 and 11 have 4 (F0h)
        ld      (b6_mp+1),a
        ld      (b6_mp+3),a
        ret
pk_bs:  defb    0
pk_mx:  defb    0

; ---- the badge: dots into BDGD, the shape (mask) into BDGM ----
b6_bdg: ld      hl,(ly_bdgd)
        ld      bc,447
        call    b6_zero
        ld      hl,(ly_bdgd)
        ld      a,4
        call    b6_cvs
        ld      a,2
        ld      (ch_n),a
        ld      a,(b6_bar)
        ld      (cv_c),a
        ld      hl,(ly_bdgrx)
        ld      e,0
        ld      b,32
        ld      c,14
        call    b_ch
        ld      a,(b6_tx)
        ld      (cv_c),a
        ld      a,3
        ld      (bs_y),a
        ld      hl,(ly_bdgtx)
        ld      de,b6_name
        call    b_st
        ld      hl,(ly_bdgm)
        ld      a,4
        call    b6_cvs
        ld      a,3
        ld      (cv_c),a
        ld      hl,(ly_bdgrx)
        ld      e,0
        ld      b,32
        ld      c,14
        jp      b_ch

; the sign for a paused picture, drawn into BUF and mixed into the picture rows 76..115
b6_pau: ld      hl,PAUD
        ld      bc,1279
        call    b6_zero
        ld      hl,PAUD
        ld      a,4
        call    b6_cvs
        ld      a,3
        ld      (ch_n),a
        ld      a,(b6_lt)
        ld      (cv_c),a
        ld      hl,0
        ld      e,0
        ld      a,(ly_pauw)
        ld      b,a
        ld      c,40
        call    b_ch
        ld      a,2
        ld      (ch_n),a
        ld      a,(b6_dk)
        ld      (cv_c),a
        ld      hl,2
        ld      e,2
        ld      a,(ly_pauiw)
        ld      b,a
        ld      c,36
        call    b_ch
        ld      a,(b6_lt)
        ld      (cv_c),a
        ld      hl,(ly_pauib1)
        ld      e,12
        ld      a,(ly_paubw)
        ld      b,a
        ld      c,16
        call    b_rc
        ld      hl,(ly_pauib2)
        ld      e,12
        ld      a,(ly_paubw)
        ld      b,a
        ld      c,16
        call    b_rc
        ld      hl,PAUM
        ld      a,4
        call    b6_cvs
        ld      a,3
        ld      (ch_n),a
        ld      (cv_c),a
        ld      hl,0
        ld      e,0
        ld      a,(ly_pauw)
        ld      b,a
        ld      c,40
        call    b_ch
        ld      hl,(pf_paua)
        ld      (rm_a),hl
        ld      hl,PAUD
        ld      (rm_d),hl
        ld      hl,PAUM
        ld      (rm_m),hl
        ld      a,(ly_pauw4)
        ld      (rm_w),a
        ld      a,40
        ld      (rm_n),a
        jp      b_rmw

; once per module start: the numbers of this format (m8_fmt) from bar29.inc into the variables ly_* / pf_*
b6_init:ld      a,(m8_fmt)
        ld      hl,bp_tab
        ld      b,7
bi_l:   ld      c,(hl)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        cp      c
        jr      z,bi_f
        djnz    bi_l
bi_f:   ex      de,hl                   ; HL = the profile of the format (the last one, if the letter was not in the table)
        ld      de,pf_rec
        ld      bc,PFLEN
        ldir
        ld      a,(pf_lay)
        ld      hl,ly_t0
        or      a
        jr      z,bi_2
        ld      hl,ly_t1
bi_2:   ld      de,ly_rec
        ld      bc,LYLEN
        ldir
        ld      a,1
        ld      (b6_ini),a
        ret
        include "bar29t.inc"
