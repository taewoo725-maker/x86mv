; V1.11.32: pieces of the MV2 bar that live in the first piece of the module (the second piece is full)
m2_tabl:ld      c,0
m2_t1:  ld      a,c
        ld      b,4
        ld      de,0
m2_t2:  rlca
        rlca
        push    af
        and     3
        add     a,M2CLS & 0FFh
        ld      l,a
        ld      h,M2CLS >> 8
        ld      a,(hl)
        rra
        rl      d
        rra
        rl      e
        pop     af
        djnz    m2_t2
        ld      a,d
        rlca
        rlca
        rlca
        rlca
        or      e
        ld      h,M2TB >> 8
        ld      l,c
        ld      (hl),a
        inc     c
        jr      nz,m2_t1
        ret
m2_ch:  ld      h,M2TB >> 8
        ld      a,(de)
        ld      l,a
        ld      b,(hl)                  ; dots 0..3: white | blue nibbles
        inc     de
        ld      a,(de)
        ld      l,a
        ld      c,(hl)                  ; dots 4..7
        inc     de
        ld      a,b
        and     0F0h
        ld      h,a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     0Fh
        or      h
        ld      h,a                     ; H = white dots of the 8
        ld      a,b
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      b,a
        ld      a,c
        and     0Fh
        or      b
        ld      c,a                     ; C = blue dots
        ld      a,h
        or      a
        jr      z,mc_nw
        ld      a,c
        or      a
        jr      z,mc_wk
        ld      a,(M2COL)               ; white and blue
        ld      b,a
        ld      a,c
        cpl
        ld      c,b
        ret
mc_wk:  ld      a,(M2COL+1)             ; white and black
        ld      c,a
        ld      a,h
        ret
mc_nw:  ld      a,c
        or      a
        jr      z,mc_kk
        ld      a,(M2COL+2)             ; blue and black
        ld      b,a
        ld      a,c
        ld      c,b
        ret
mc_kk:  ld      a,(M2COL+3)             ; all black
        ld      c,a
        xor     a
        ret
