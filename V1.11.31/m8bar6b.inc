; ===== V1.11.31: the second piece of the module: read to PART2 (0CC80h, behind the variables of bar31.inc) when the TPA reaches 0D000h (ov_ok) =====
; ---- the colours of this picture: b6_mp = dark, light, bar, text (palette entries of m8_pal for MV5, a grey Y value for MVC) ----
b6_pick:ld      a,(pf_ispal)
        or      a
        jp      z,pk_fix
        ld      hl,m8_pal
        ld      de,b6_br
        ld      b,16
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
        cp      16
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
        cp      16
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
        ret
pk_fix: ld      hl,(pf_fix)             ; MVC: no palette in the file (grey Y values, 4 bits: F0h = white, F8h for the 5 bit Y of SCREEN 12)
        ld      de,b6_mp
        ld      bc,4
        ldir
        ret
pk_bs:  defb    0
pk_mx:  defb    0

; ---- the badge: dots into BDGD, the shape (mask) into BDGM ----
b6_bdg: ld      hl,BDGD
        ld      bc,447
        call    b6_zero
        ld      hl,BDGD
        ld      a,4
        call    b6_cvs
        ld      a,2
        ld      (ch_n),a
        ld      a,(b6_bar)
        ld      (cv_c),a
        ld      hl,BDGRX
        ld      e,0
        ld      b,32
        ld      c,14
        call    b_ch
        ld      a,(b6_tx)
        ld      (cv_c),a
        ld      a,3
        ld      (bs_y),a
        ld      hl,BDGTX
        ld      de,pf_name
        call    b_st
        ld      hl,BDGM
        ld      a,4
        call    b6_cvs
        ld      a,3
        ld      (cv_c),a
        ld      hl,BDGRX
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
        ld      a,PAUW
        ld      b,a
        ld      c,40
        call    b_ch
        ld      a,2
        ld      (ch_n),a
        ld      a,(b6_dk)
        ld      (cv_c),a
        ld      hl,2
        ld      e,2
        ld      a,PAUIW
        ld      b,a
        ld      c,36
        call    b_ch
        ld      a,(b6_lt)
        ld      (cv_c),a
        ld      hl,PAUIB1
        ld      e,12
        ld      a,PAUBW
        ld      b,a
        ld      c,16
        call    b_rc
        ld      hl,PAUIB2
        ld      e,12
        ld      a,PAUBW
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
        ld      a,PAUW
        ld      b,a
        ld      c,40
        call    b_ch
        ld      hl,(pf_paua)
        ld      (rm_a),hl
        ld      hl,PAUD
        ld      (rm_d),hl
        ld      hl,PAUM
        ld      (rm_m),hl
        ld      a,PAUW4
        ld      (rm_w),a
        ld      a,40
        ld      (rm_n),a
        jp      b_rmw

; once per module start: the numbers of this format (m8_fmt) from bar31t.inc into the variables pf_*
b6_init:ld      a,(m8_fmt)
        ld      c,a
        ld      hl,bp_tab
bi_s:   ld      a,(hl)                  ; the entries: letter, address of the profile (0 ends: the last format stays)
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        cp      c
        jr      z,bi_f
        ld      a,(hl)
        or      a
        jr      nz,bi_s
bi_f:   ex      de,hl
        ld      de,pf_rec
        ld      bc,PFLEN
        ldir
        ld      a,1
        ld      (b6_ini),a
        ret
        include "bar31t.inc"
