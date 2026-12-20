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
        jp      r_start         ; D00F

r_bdos: ld      (r_meth),a      ; DOS function arguments: A = method for _SEEK
        ld      a,c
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
        cp      40h
        jp      z,r_ffirst
        cp      41h
        jp      z,r_fnext
        cp      5Ah
        jp      z,r_chdir
        cp      59h
        jp      z,r_getcd
        cp      19h
        jp      z,r_curdrv
        xor     a
        ret

r_dosver:
        ld      b,DOSB          ; kernel version 2.xx
        xor     a
        ret

r_open: push    de                      ; log the name of every _OPEN (16 bytes each, 32 entries at EE00h)
        push    hl
        ld      a,(r_onc)
        and     1Fh
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      bc,0EE00h
        add     hl,bc
        ex      de,hl
        ld      bc,15
        ldir
        xor     a
        ld      (de),a
        ld      a,(r_onc)
        inc     a
        ld      (r_onc),a
        pop     hl
        pop     de
        ld      a,(r_nop)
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

r_close:ld      a,b
        cp      5
        jr      nz,rcl1
        xor     a
        ld      (r_nop),a
rcl1:   ld      a,b
        cp      6
        jr      nz,rcl2
        xor     a
        ld      (r_ahd),a
rcl2:   xor     a
        ret

; DE:HL = offset (multiple of 16384) -> blk = DE*4 + (H>>6)
r_seek: ld      a,(r_meth)
        cp      1
        jr      nz,rsk_a
        ld      a,b                     ; from the current position (movie handle only): in-block offset += HL
        cp      5
        jr      nz,rsk_a
        ld      de,(r_off)
        add     hl,de
        ld      a,h
        cp      40h
        jr      c,rsk1
        sub     40h
        ld      h,a
        ld      de,(r_blk)
        inc     de
        ld      (r_blk),de
rsk1:   ld      (r_off),hl
        xor     a
        ret
rsk_a:  ld      a,(r_meth)
        cp      2
        jr      nz,rsk0
        ld      a,b
        cp      5
        jr      nz,rsk0
        ld      a,NBANKS-1      ; file size = (NBANKS-1) * 16384 (header + frames)
        ld      e,a
        and     3
        rrca
        rrca
        ld      h,a
        ld      l,0
        ld      a,e
        srl     a
        srl     a
        ld      e,a
        ld      d,0
        xor     a
        ret
rsk0:   ld      a,b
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
        ld      hl,0
        ld      (r_off),hl
        xor     a
        ret

r_read: ld      (r_len),hl              ; requested length (the movie frame read is shorter than a whole block)
        ld      a,b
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
        ld      hl,(r_off)
        ld      bc,(r_len)
        call    r_fromrom       ; A = bank
        ld      hl,(r_off)
        ld      bc,(r_len)
        add     hl,bc
        ld      a,h
        cp      40h
        jr      c,rrd1
        ld      hl,0
        ld      de,(r_blk)
        inc     de
        ld      (r_blk),de
rrd1:   ld      (r_off),hl
        ld      hl,(r_len)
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
        ld      b,a             ; bank
        ld      a,c
        and     1Fh
        add     a,a
        ld      h,a
        ld      l,0             ; offset = (chunk & 31) * 512
        ld      a,b
        ld      bc,0200h
        call    r_fromrom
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
        ld      (r_tb),a
        ld      a,(r_cpl+1)
        and     3Fh
        ld      h,a
        ld      a,(r_cpl)
        ld      l,a             ; HL = offset in the bank
        pop     de
        pop     bc              ; BC = length
        push    bc
        ld      a,(r_tb)
        call    r_fromrom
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
FKLOG   equ     0E800h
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
        cp      126
        jr      c,fkr_ok
        dec     a                       ; log full: keep overwriting the last record
        dec     a
        ld      (fk_logn),a
fkr_ok:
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

; ---- fake directory: _FFIRST/_FNEXT/_CHDIR/_GETCD/_CURDRV (records of 16 bytes: name(13), attr, 2 pad) ----
        include "fakedir.inc"
r_curdrv:xor    a
        ret
r_chdir:ld      a,(de)
        ld      b,1
        cp      '.'
        jr      nz,rch1
        ld      b,0
rch1:   ld      a,b
        ld      (r_cwd),a
        xor     a
        ret
r_getcd:ld      a,(r_cwd)
        or      a
        jr      z,rgc1
        ld      hl,r_subn
        ld      bc,4
        ldir
        xor     a
        ret
rgc1:   xor     a
        ld      (de),a
        ret
r_subn: defb    "SUB",0
r_ffirst:xor    a
        ld      (r_di),a
        jr      r_fill
r_fnext:ld      a,(r_di)
        inc     a
        ld      (r_di),a
r_fill: ld      a,(r_cwd)
        or      a
        ld      hl,fk_root
        ld      b,FK_ROOTN
        jr      z,rf1
        ld      hl,fk_sub
        ld      b,FK_SUBN
rf1:    ld      a,(r_di)
        cp      b
        jr      c,rf2
        ld      a,0D7h                  ; .NOFIL
        ret
rf2:    ld      e,a
        ld      d,0
        ex      de,hl                   ; HL = index, DE = table base
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; * 16
        add     hl,de                   ; HL = record
        push    ix
        pop     de
        ld      a,0FFh
        ld      (de),a
        inc     de
        ld      bc,14
        ldir                            ; name(13) + attr -> FIB+1 .. FIB+14
        xor     a
        ret
r_cwd:  defb    0
r_meth: defb    0
r_di:   defb    0
r_onc:  defb    0
r_oname:defs    16

; page 1 (4000h-7FFFh): the harness cartridge ROM is only visible while frames are copied; otherwise RAM (like a real DOS TPA)
r_a8rom:defb    0
r_a8ram:defb    0
; r_fromrom: A = ASCII16 bank, HL = offset in the bank (0..3FFFh), BC = length, DE = destination (RAM).
; The bank is selected for the 8000h window; page 2 is switched to the cartridge only while a chunk is copied to a
; page 3 buffer, so page 1 stays RAM (the audio ISR reads its ring buffer there) and BUF (page 2) is not touched.
r_fromrom:
        push    de
        push    bc
        push    hl
        ld      b,a
        di
        ld      a,(r_a8rom)
        out     (0A8h),a
        ld      a,b
        ld      (7000h),a       ; ASCII16: bank for 8000h-BFFFh
        ld      a,(r_a8ram)
        out     (0A8h),a
        ei
        pop     hl
        ld      de,8000h
        add     hl,de
        pop     bc
        pop     de
        ld      (r_rem),bc
        ld      (r_src),hl
        ld      (r_dst),de
rfr_l:  ld      bc,(r_rem)
        ld      a,b
        or      c
        ret     z
        ld      a,b
        cp      8
        jr      c,rfr_n
        ld      bc,0800h
rfr_n:  push    bc
        ld      hl,(r_src)
        ld      de,0E000h
        ld      a,(r_a8c2)
        out     (0A8h),a        ; page 2 = cartridge
        ldir
        ld      a,(r_a8ram)
        out     (0A8h),a
        ld      (r_src),hl
        pop     bc
        push    bc
        ld      hl,0E000h
        ld      de,(r_dst)
        ldir
        ld      (r_dst),de
        pop     bc
        ld      hl,(r_rem)
        or      a
        sbc     hl,bc
        ld      (r_rem),hl
        jr      rfr_l
r_rem:  defw    0
r_src:  defw    0
r_dst:  defw    0
r_tb:   defb    0
r_a8c2: defb    0
r_rom:  ld      a,(r_a8rom)
        out     (0A8h),a
        ret
r_ram:  ld      a,(r_a8ram)
        out     (0A8h),a
        ret
r_start:xor     a
        ld      (0DB00h),a      ; empty log
        in      a,(0A8h)
        ld      (r_a8rom),a
        ld      b,a
        and     0C0h
        rrca
        rrca
        rrca
        rrca                    ; page 3's primary slot -> bits 3-2
        ld      c,a
        ld      a,b
        and     0F3h
        or      c
        ld      (r_a8ram),a
        ld      a,b             ; page 2 = the cartridge slot (page 1's slot in the ROM state)
        and     0Ch
        add     a,a
        add     a,a
        ld      c,a
        ld      a,(r_a8ram)
        and     0CFh
        or      c
        ld      (r_a8c2),a
        ld      a,b             ; expanded slot: same sub slot for page 1 as page 3
        and     0C0h
        rlca
        rlca
        ld      e,a
        ld      d,0
        ld      hl,0FCC1h
        add     hl,de
        ld      a,(hl)
        and     80h
        jr      z,rs_n
        ld      a,(0FFFFh)
        cpl
        ld      d,a
        and     0F3h
        ld      e,a
        ld      a,d
        rrca
        rrca
        rrca
        rrca
        and     0Ch
        or      e
        ld      (0FFFFh),a
rs_n:   ld      a,(r_a8ram)
        out     (0A8h),a
        jp      0100h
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
r_s2:   xor     a
        ld      (hl),a          ; terminate the log text (the buffer is not cleared by anything else)
        ld      (r_lp),hl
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
r_off:  defw    0
r_len:  defw    0
r_lp:   defw    0DB00h              ; (the log must stay out of C000h-CFFFh: the overlay cache lives there)
r_done: defb    0
r_ver:  defb    0
r_fb:   defw    0
r_nop:  defb    0
r_ahd:  defb    0
r_ach:  defb    0
        include "mvahdr.inc"
