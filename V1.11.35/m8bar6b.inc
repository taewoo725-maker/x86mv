; ===== V1.11.31: the second piece of the module: read to PART2 (0CC80h, behind the variables of bar31.inc) when the TPA reaches 0D000h (ov_ok) =====
m2_entry: jp      m2_draw                 ; V1.11.32: the main program calls 0CC80h (PART2) to draw the MV2 bar (see the end of this file)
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
b6_bdg: ld      a,(m2_on)               ; V1.11.32: MV2 draws no badge canvas (its memory belongs to the bar cache)
        or      a
        ret     nz
        ld      hl,BDGD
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

; ============================================================
;  V1.11.32  MV2 (SCREEN 2): the painters above draw the bar of design D into the canvas BARC (256 x 20, 2 bits a dot, roles 0 dark, 1 light, 2 bar, 3 text);
;  m2_conv turns it into the 24 lines y = 168..191 (tile rows 21..23) of BUF as pattern + colour bytes, and m2_store keeps them in the cache for the main program (ud_m2).
;  SCREEN 2 allows 2 colours in 8 dots, so every 8 dot chunk is white / blue / black:  white and blue in it -> white and blue (black becomes white);
;  white and black -> white and black;  blue and black -> blue and black.
;  Memory (OVB is free in this look): canvas C000h..C4FFh, cache pattern C500h, cache colour C800h, one table page M2TB.
; ============================================================
m2_on:  defb    0                       ; 1 = this module serves MV2 (b6_bdg draws nothing)
m2_txc: defb    0FFh                    ; the class of the text role the table M2TB was built for
m2_ln:  defb    0
m2_draw:ld      a,1
        ld      (m2_on),a
        ld      a,(b6_ini)
        or      a
        call    z,b6_init
        xor     a
        ld      (m8_pal),a              ; palette entry 0 = black, 1..15 = the palette of the frame
        ld      (m8_pal+1),a
        ld      hl,BUF+3000h
        ld      de,m8_pal+2
        ld      bc,30
        ldir
        call    b6_pick
        call    b6_prog
        ld      (b6_sn),hl
        ld      a,1
        ld      (b6_sn+2),a
        ld      a,(paused)
        ld      (b6_sn+3),a
        ld      hl,(cur)
        ld      de,15
        call    div16
        ld      (b6_sn+4),hl
        ld      a,(vol_lv)
        ld      (b6_sn+6),a
        ld      hl,b6_mp
        ld      de,b6_sn+7
        ld      bc,4
        ldir
        ld      hl,b6_sn+2
        ld      de,b6_so+2
        ld      b,9
        call    b6_cmp
        jr      z,m2_t
        call    b6_stat                 ; something but the progress changed: the whole bar
        jr      m2_d
m2_t:   ld      hl,b6_sn
        ld      de,b6_so
        ld      b,2
        call    b6_cmp
        jr      z,m2_e
        call    b6_trk                  ; only the progress
m2_d:   call    m2_cls
        call    m2_conv
        call    m2_store
m2_e:   ld      hl,b6_sn
        ld      de,b6_so
        ld      bc,11
        ldir
        ret
; classes and colours of this moment; the table is rebuilt when the class of the text role changed
m2_cls: xor     a
        ld      (M2CLS),a
        inc     a
        ld      (M2CLS+1),a
        inc     a
        ld      (M2CLS+2),a
        ld      a,(b6_mp+3)
        ld      hl,b6_mp
        cp      (hl)
        ld      a,1
        jr      nz,m2_c3
        dec     a
m2_c3:  ld      (M2CLS+3),a             ; text = the dark colour: black, else white
        ld      a,(b6_mp+1)
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      c,a                     ; white * 16
        ld      a,(b6_mp+2)
        ld      b,a                     ; blue
        ld      a,(b6_mp)
        ld      d,a                     ; black
        ld      a,c
        or      b
        ld      (M2COL),a
        ld      a,c
        or      d
        ld      (M2COL+1),a
        ld      a,b
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      d
        ld      (M2COL+2),a
        ld      a,d
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        or      d
        ld      (M2COL+3),a
        ld      a,(M2CLS+3)
        ld      hl,m2_txc
        cp      (hl)
        ret     z
        ld      (hl),a
        jp      m2_tabl
; the canvas -> the lines 168..191 of BUF (the first 4 lines repeat the first canvas line: all bar colour)
m2_conv:xor     a
        ld      (m2_ln),a
m2_l:   add     a,168                   ; destination: BUF + (y >> 3) * 256 + (y & 7), y = 168 + line
        ld      b,a
        rrca
        rrca
        rrca
        and     1Fh
        add     a,BUF >> 8
        ld      h,a
        ld      a,b
        and     7
        ld      l,a
        push    hl
        ld      a,(m2_ln)               ; source: canvas line (line - 4, at least 0), 64 bytes a line
        sub     4
        jr      nc,m2_r
        xor     a
m2_r:   ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,BARC
        add     hl,de
        ex      de,hl
        pop     hl
        ld      b,32                    ; 32 tiles a line
m2_c:   push    bc
        push    hl
        call    m2_ch                   ; A = pattern, C = colour, DE on
        pop     hl
        ld      (hl),a
        ld      a,h
        add     a,18h
        ld      h,a
        ld      (hl),c
        ld      a,h
        sub     18h                     ; back to the pattern page
        ld      h,a
        ld      bc,8
        add     hl,bc
        pop     bc
        djnz    m2_c
        ld      hl,m2_ln
        inc     (hl)
        ld      a,(hl)
        cp      24
        jr      c,m2_l
        ret
m2_store:ld     hl,BUF+1500h
        ld      de,M2PAT
        ld      bc,768
        ldir
        ld      hl,BUF+2D00h
        ld      de,M2CLR
        ld      bc,768
        ldir
        ret
        include "bar31t.inc"
