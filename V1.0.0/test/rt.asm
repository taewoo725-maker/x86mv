; Test harness runtime: fake MSX-DOS2 BDOS + ISR, runs from RAM at D000h.
; File data = ROM banks (ASCII16): bank 1 = file header, bank 2.. = frames.
        include "nb.inc"
DOSB    equ     2
FONTRAM equ     0D800h        ; NBANKS equ n

        org     0D000h
        jp      r_bdos          ; D000
        jp      r_isr           ; D003
        jp      r_calslt        ; D006
        jp      r_term          ; D009
        jp      r_rdslt         ; D00C

r_bdos: ld      a,c
        cp      43h
        jp      z,r_open
        cp      45h
        jp      z,r_close
        cp      48h
        jp      z,r_read
        cp      4Ah
        jp      z,r_seek
        cp      62h
        jp      z,r_term
        cp      00h
        jp      z,r_term
        cp      09h
        jp      z,r_str
        cp      6Fh
        jp      z,r_dosver
        xor     a
        ret

r_dosver:
        ld      b,DOSB          ; kernel version 2.xx
        xor     a
        ret

r_open: ld      a,(r_nop)
        or      a
        jr      nz,r_open2
        inc     a
        ld      (r_nop),a
        ld      hl,0
        ld      (r_blk),hl
        xor     a
        ld      b,5
        ret
r_open2:ld      a,AUDN
        or      a
        jr      z,r_nofile
        xor     a
        ld      b,6
        ret
r_nofile:
        ld      a,0D7h          ; .NOFIL
        ret

r_close:xor     a
        ret

; DE:HL = offset (multiple of 16384) -> blk = DE*4 + (H>>6)
r_seek: ld      a,b
        cp      6
        jp      z,r_aseek
        ld      a,h
        rlca
        rlca
        and     3
        ex      de,hl
        add     hl,hl
        add     hl,hl
        or      l
        ld      l,a
        ld      (r_blk),hl
        xor     a
        ret

r_read: ld      a,b
        cp      6
        jp      z,r_aread
        ld      hl,(r_blk)
        inc     hl
        ld      a,h
        or      a
        jp      nz,r_eof
        ld      a,l
        cp      NBANKS
        jp      nc,r_eof
        ld      (6000h),a       ; ASCII16: bank for 4000h-7FFFh
        ld      hl,4000h
        ld      bc,4000h
        ldir
        ld      hl,(r_blk)
        inc     hl
        ld      (r_blk),hl
        ld      hl,4000h
        xor     a
        ret
; audio _SEEK: DE:HL = 16 + position -> chunk = (position) / 512  (position counted from the first ROM sample)
r_aseek:ld      bc,16
        or      a
        sbc     hl,bc
        jr      nc,as1
        dec     de
as1:    ld      a,h
        srl     a
        ld      c,a
        ex      de,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl           ; DE * 128
        ld      b,0
        add     hl,bc
        ld      a,h
        or      a
        jr      z,as2
        ld      l,255
as2:    ld      a,l
        ld      (r_ach),a
        xor     a
        ret

; audio file (handle 6): first read = 16 byte header, then 512 byte chunks
r_aread:ld      a,(r_ahd)
        or      a
        jr      nz,ar_data
        inc     a
        ld      (r_ahd),a
        ld      hl,r_hdr
        ld      bc,16
        ldir
        ld      hl,16
        xor     a
        ret
ar_data:ld      a,(r_ach)
        cp      AUDN
        jp      nc,r_eof
        ld      c,a
        rrca
        rrca
        rrca
        rrca
        rrca
        and     07h
        add     a,AUDB0
        ld      (6000h),a       ; ASCII16 bank
        ld      a,c
        and     1Fh
        add     a,a
        add     a,40h
        ld      h,a
        ld      l,0
        ld      bc,0200h
        ldir
        ld      a,(r_ach)
        inc     a
        ld      (r_ach),a
        ld      hl,0200h
        xor     a
        ret
r_eof:  ld      hl,0
        ld      a,0C7h
        ret

r_str:  ld      hl,(r_lp)
r_s1:   ld      a,(de)
        cp      '$'
        jr      z,r_s2
        ld      (hl),a
        inc     hl
        inc     de
        jr      r_s1
r_s2:   ld      (r_lp),hl
        xor     a
        ret

r_term: ld      a,0FFh
        ld      (r_done),a
        di
r_hlt:  halt
        jr      r_hlt

r_calslt:
        ret

r_rdslt:push    de
        ld      de,002Dh
        or      a
        sbc     hl,de
        add     hl,de
        jr      nz,rs1
        ld      a,(r_ver)       ; MSXVER
        pop     de
        ret
rs1:    ld      de,0004h
        or      a
        sbc     hl,de
        add     hl,de
        jr      nz,rs2
        ld      a,(r_fb)        ; CGTBL low
        pop     de
        ret
rs2:    ld      de,0005h
        or      a
        sbc     hl,de
        add     hl,de
        jr      nz,rs3
        ld      a,(r_fb+1)      ; CGTBL high
        pop     de
        ret
rs3:    ld      de,(r_fb)       ; font bytes (copied from the main ROM by the shim)
        or      a
        sbc     hl,de
        jr      c,rs4
        ld      a,h
        cp      08h
        jr      nc,rs4
        ld      de,FONTRAM
        add     hl,de
        ld      a,(hl)
        pop     de
        ret
rs4:    xor     a
        pop     de
        ret

r_isr:  push    af
        in      a,(99h)
        push    hl
        ld      hl,(0FC9Eh)
        inc     hl
        ld      (0FC9Eh),hl
        pop     hl
        pop     af
        ei
        reti

r_blk:  defw    0
r_lp:   defw    0CE00h
r_done: defb    0
r_ver:  defb    0
r_fb:   defw    0
r_nop:  defb    0
r_ahd:  defb    0
r_ach:  defb    0
        include "mvahdr.inc"
