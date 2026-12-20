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
r_open2:ld      a,CARTH
        or      a
        jr      z,r_open3
        xor     a               ; second handle on the MV2 itself (sound pieces for the cartridge)
        ld      b,7
        ret
r_open3:ld      a,AUDN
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
        cp      7
        jp      z,r_cseek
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
        cp      7
        jp      z,r_cread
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

; handle 7 = the MV2 file again, arbitrary byte offsets: file offset N -> bank (N>>14)+1, ASCII16 window 4000h
r_cseek:ld      (r_cph),de
        ld      (r_cpl),hl
        xor     a
        ret
r_cread:push    hl              ; HL = length, DE = destination
        push    de
        ld      hl,(r_cph)
        add     hl,hl
        add     hl,hl           ; high word * 4
        ld      a,(r_cpl+1)
        rlca
        rlca
        and     3
        or      l
        inc     a               ; + header bank
        cp      NBANKS
        jp      nc,r_ceof
        ld      (6000h),a
        ld      a,(r_cpl+1)
        and     3Fh
        or      40h
        ld      h,a
        ld      a,(r_cpl)
        ld      l,a             ; HL = 4000h + (offset & 3FFFh)
        pop     de
        pop     bc              ; BC = length
        push    bc
        ldir
        pop     hl              ; HL = bytes read; offset += length
        push    hl
        ld      de,(r_cpl)
        add     hl,de
        ld      (r_cpl),hl
        jr      nc,rc1
        ld      hl,(r_cph)
        inc     hl
        ld      (r_cph),hl
rc1:    pop     hl
        xor     a
        ret
r_ceof: pop     de
        pop     hl
        ld      hl,0
        ld      a,0C7h
        ret

; ---- fake X86MV sound cartridge (what X86MSX will provide on ports 2Ch-2Fh) ----
; log records (12 bytes) at FKLOG: [type 1=cmd: 1, cmd, pl, ph, 0..] [type 2=stream summary: 2, 0,0,0, cnt(3), s1(2), s2(2)]
FKLOG   equ     0D400h
fk_present:
        defb    CARTP
fk_logn:defb    0
fk_ident:defb   0
fk_first:defw   0
fk_play:defb    0
fk_tplay:defw   0
fk_base:defw    0
fk_cnt: defb    0,0,0
fk_s1:  defw    0
fk_s2:  defw    0
fk_vol: defb    100

fk_detect:
        ld      a,(fk_present)
        or      a
        jr      z,fkd_no
        xor     a
        ld      (fk_ident),a
        ret                     ; no carry = present
fkd_no: scf
        ret

; next free log record -> HL
fk_rec: push    af
        ld      a,(fk_logn)
        ld      l,a
        inc     a
        ld      (fk_logn),a
        ld      h,0
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl           ; * 12
        ld      de,FKLOG
        add     hl,de
        pop     af
        ret

; stream summary record (if any bytes were sent), then clear the counters
fk_flush:
        ld      a,(fk_cnt)
        ld      hl,fk_cnt+1
        or      (hl)
        inc     hl
        or      (hl)
        ret     z
        call    fk_rec
        ld      (hl),2
        inc     hl
        xor     a
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,fk_cnt
        ld      bc,3+2+2
        ldir
        ld      hl,fk_cnt
        ld      de,fk_cnt+1
        ld      (hl),0
        ld      bc,6
        ldir
        ret

fk_pos: ld      a,(fk_play)
        or      a
        ld      hl,(fk_base)
        ret     z
        push    de
        ld      hl,(0FC9Eh)
        ld      de,(fk_tplay)
        or      a
        sbc     hl,de
        srl     h
        rr      l
        srl     h
        rr      l               ; ticks / 4 = frames (60 Hz, 15 fps)
        ld      de,(fk_base)
        add     hl,de
        pop     de
        ret

fk_status:
        ld      a,(fk_play)
        or      a
        ld      a,82h           ; present + room
        ret     z
        or      08h
        ret

; A = command, HL = parameter
fk_cmd: push    af
        push    hl
        cp      1
        jr      z,fkc_fl
        cp      4
        jr      nz,fkc_lg
fkc_fl: call    fk_flush
fkc_lg: call    fk_rec
        ld      (hl),1
        inc     hl
        pop     de              ; DE = param
        pop     af              ; A = command
        push    af
        ld      (hl),a
        inc     hl
        ld      (hl),e
        inc     hl
        ld      (hl),d
        pop     af
        cp      1
        jr      z,fkc_open
        cp      2
        jr      z,fkc_play
        cp      3
        jr      z,fkc_pause
        cp      4
        jr      z,fkc_stop
        cp      6
        jr      z,fkc_vol
        ret
fkc_open:
        ld      (fk_base),de
        xor     a
        ld      (fk_play),a
        ret
fkc_play:
        ld      a,(fk_play)
        or      a
        ret     nz
        inc     a
        ld      (fk_play),a
        ld      hl,(0FC9Eh)
        ld      (fk_tplay),hl
        ret
fkc_pause:
        call    fk_pos
        ld      (fk_base),hl
        xor     a
        ld      (fk_play),a
        ret
fkc_stop:
        xor     a
        ld      (fk_play),a
        ret
fkc_vol:ld      a,e
        ld      (fk_vol),a
        ret

; HL = source, DE = length
fk_send:ld      a,d
        or      e
        ret     z
        ld      (fk_len),de
        push    de
        ld      bc,(fk_s1)
        ld      de,(fk_s2)
fks1:   ld      a,(hl)
        inc     hl
        add     a,c
        ld      c,a
        jr      nc,fks2
        inc     b
fks2:   ex      de,hl
        add     hl,bc
        ex      de,hl
        ex      (sp),hl
        dec     hl
        ld      a,h
        or      l
        ex      (sp),hl
        jr      nz,fks1
        ld      (fk_s1),bc
        ld      (fk_s2),de
        pop     hl              ; (remaining = 0)
        ld      hl,(fk_len)
        ld      a,(fk_cnt)
        add     a,l
        ld      (fk_cnt),a
        ld      a,(fk_cnt+1)
        adc     a,h
        ld      (fk_cnt+1),a
        ret     nc
        ld      hl,fk_cnt+2
        inc     (hl)
        ret
fk_len: defw    0
r_cph:  defw    0
r_cpl:  defw    0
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
