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
IF DRVT
        cp      18h
        jp      z,r_login
        cp      0Eh
        jp      z,r_seldsk
ENDIF
        jp      r_more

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
        jp      r_openx
        defs    3
r_open_c:inc    a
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
        jp      r_seek0
        defs    18

r_read: ld      (r_len),hl              ; requested length (the movie frame read is shorter than a whole block)
        ld      a,b
        cp      6
        jp      z,r_aread
        cp      7
        jp      z,r_cread
        jp      r_read5
        defs    55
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
r_cread:jp      r_cread2
        defs    62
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
        jp      fkp_div         ; ticks / fk_div = frames (the player sets the rate with command 5)
        defs    5
fkp_back:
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
        jp      fkc_more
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
IF DRVT
r_curdrv:ld     a,(r_drv)
        ret
; fake drives A: C: D: (login vector 000Dh); C: has its own files; every drive keeps its own current folder
r_login:ld      hl,000Dh
        xor     a
        ret
r_seldsk:
        ld      a,(r_drv)
        ld      c,a
        ld      b,0
        ld      hl,r_cwdt
        add     hl,bc
        ld      a,(r_cwd)
        ld      (hl),a
        ld      a,e
        ld      (r_drv),a
        ld      c,a
        ld      hl,r_cwdt
        add     hl,bc
        ld      a,(hl)
        ld      (r_cwd),a
        xor     a
        ret
r_drv:  defb    0
r_cwdt: defs    8
fk_c:   defb    46,0,0,0,0,0,0,0,0,0,0,0,0,16,0,0
        defb    46,46,0,0,0,0,0,0,0,0,0,0,0,16,0,0
        defb    67,49,46,77,86,50,0,0,0,0,0,0,0,0,0,0
        defb    67,50,46,77,86,50,0,0,0,0,0,0,0,0,0,0
ELSE
r_curdrv:xor    a
        ret
ENDIF
r_chdir:ld      a,(de)
        ld      b,1
        cp      '.'
        jr      z,rch0
        cp      5Ch                     ; \ = the top folder
        jr      nz,rch1
rch0:   ld      b,0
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
        jr      z,rf0
        ld      hl,fk_sub
        ld      b,FK_SUBN
rf0:
IF DRVT
        ld      a,(r_drv)
        cp      2
        jr      nz,rf1
        ld      hl,fk_c                 ; drive C:
        ld      b,4
ENDIF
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
        push    ix
        pop     hl
        ld      a,h
        cp      7Fh                     ; only the browser's FIB at 7F00h (other callers pass other buffers)
        jr      nz,rf_ns
        ld      (ix+21),0C0h            ; size 3,000,000 bytes (2DC6C0h)
        ld      (ix+22),0C6h
        ld      (ix+23),2Dh
        ld      (ix+24),0
rf_ns:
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
        ld      (0F100h),a      ; empty log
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
        ld      hl,(0BFFEh)             ; the part of the COM above 3FFFh, staged at 8000h by the shim: page 1 is RAM now
        ld      a,h
        or      l
        jr      z,rs_nt
        ld      b,h
        ld      c,l
        ld      hl,8000h
        ld      de,4000h
        ldir
rs_nt:  jp      0100h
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

; ---- fake X86 Video cartridge (what X86MSX will provide on ports 24h-27h) ----
; Every routine keeps all registers except what it returns (A = status / byte, HL = position).
; Command log at FKVLOG, 12 bytes per record:  [3, cmd, p0..p9]   and for the overlay data  [4, sum lo, sum hi]
FKVLOG  equ     0F000h
IF USBT
FKRQ    equ     96
FKPR    equ     128
ELSE
FKRQ    equ     40
FKPR    equ     16
ENDIF
fkv_present: defb VCP
fkv_logn:defb   0
fkv_pi: defb    0               ; parameter index
fkv_c:  defb    0
fkv_pr: defs    FKPR            ; parameters P0..P15 (more with the USB commands: TEXT takes up to 100 name bytes)
fkv_rq: defs    FKRQ            ; result bytes
fkv_rp: defb    0               ; read pointer into fkv_rq
fkv_busy:defb   0
fkv_play:defb   0
fkv_pau:defb    0
fkv_base:defw   0
fkv_t:  defw    0
fkv_len:defw    VCLEN           ; length of the fake movie in 1/15 s (default 300 = 20 s)
fkv_on: defb    0
fkv_vol:defb    100
fkv_sig:defb    "XVD",1
IF MSXD
        defb 2Fh                ; bit0 USB, bit1 USB video open, bit2 text, bit3 MP4, bit5 MSX disk file open (8.0.109): SETPATH 2Ah + OPEN with folder FFFDh
ELSE
IF USBT
IF MVT
        defb 1Fh                ; + bit3 MP4 + bit4 USB MV5..MVC (8.0.101 test switch): OPEN with P4 = 12 fails with code 6
ELSE
IF MP4T
        defb 0Fh                ; + bit3 MP4 (the 8.0.90 test switch Mp4Test=1): OPEN of anything but SCREEN 2 fails with code 5 "decoder not ready"
ELSE
        defb 7                  ; bit0 USB, bit1 USB video open, bit2 text drawing
ENDIF
ENDIF
ELSE
        defb 0
ENDIF
ENDIF
; library: folder 0 = CLIP.MP4 (item 0), DEMO.MV2 (item 1), SUB (folder 1, item 2); folder 1 = X.MP4.  13 bytes each: type, 12 name bytes
fkv_t0: defb    0,"CLIP.MP4",0,0,0,0
        defb    0,"DEMO.MV2",0,0,0,0
        defb    1,"SUB",0,0,0,0,0,0,0,0,0
fkv_t1: defb    0,"X.MP4",0,0,0,0,0,0,0

fkv_detect:
        ld      a,(fkv_present)
        or      a
        jr      z,fkvd_no
        or      a
        ret
fkvd_no:scf
        ret

fkv_par:push    hl
        push    de
        push    af
        ld      a,(fkv_pi)
        cp      FKPR
        jr      nc,fkp_x
        ld      e,a
        ld      d,0
        ld      hl,fkv_pr
        add     hl,de
        pop     af
        ld      (hl),a
        push    af
        ld      a,e
        inc     a
        ld      (fkv_pi),a
fkp_x:  pop     af
        pop     de
        pop     hl
        ret

fkv_read:
        call    fkv_flush
        push    hl
        push    de
        ld      a,(fkv_rp)
        cp      FKRQ
        jr      nc,fkr_f
        ld      e,a
        ld      d,0
        ld      hl,fkv_rq
        add     hl,de
        ld      a,(hl)
        inc     e
        ld      d,a
        ld      a,e
        ld      (fkv_rp),a
        ld      a,d
        jr      fkr_x
fkr_f:  ld      a,0FFh
fkr_x:  pop     de
        pop     hl
        ret

fkv_pos:ld      a,(fkv_play)
        or      a
        ld      hl,(fkv_base)
        ret     z
        push    de
        ld      hl,(0FC9Eh)
        ld      de,(fkv_t)
        or      a
        sbc     hl,de
        srl     h
        rr      l
        srl     h
        rr      l               ; ticks / 4 = 1/15 s (60 Hz)
        ld      de,(fkv_base)
        add     hl,de
        pop     de
        ret

fkv_status:
        call    fkv_flush
        push    hl
        push    de
IF USBT
        ld      a,(fku_err)
        or      a
        jr      z,fs_e
        ld      a,0Ah
        jr      fs_x
fs_e:
ENDIF
        ld      a,(fkv_busy)
        or      a
        jr      z,fs_1
        dec     a
        ld      (fkv_busy),a
        ld      a,03h           ; busy + room
        jr      fs_x
fs_1:   ld      a,(fkv_play)
        or      a
        ld      a,02h
        jr      z,fs_2
        or      20h
        push    af
        call    fkv_pos
        ld      de,(fkv_len)
        or      a
        sbc     hl,de
        jr      c,fs_3
        pop     af
        or      04h             ; the end
        jr      fs_2
fs_3:   pop     af
fs_2:   ld      hl,fkv_pau
        bit     0,(hl)
        jr      z,fs_x
        or      40h
fs_x:   pop     de
        pop     hl
        ret

; next log record -> HL
fkv_rec:ld      a,(fkv_logn)
        cp      72
        jr      c,fvr_ok
        ld      a,71
fvr_ok: ld      l,a
        inc     a
        ld      (fkv_logn),a
        ld      h,0
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl           ; * 12
        ld      de,FKVLOG
        add     hl,de
        ret

fkv_ovl:push    af
        push    bc
        push    de
        push    hl
        ld      hl,0C000h
        ld      bc,0            ; sum
        ld      de,4096
fo_l:   ld      a,(hl)
        add     a,c
        ld      c,a
        jr      nc,fo_n
        inc     b
fo_n:   inc     hl
        dec     de
        ld      a,d
        or      e
        jr      nz,fo_l
        push    bc
        call    fkv_rec
        pop     bc
        ld      (hl),4
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        pop     hl
        pop     de
        pop     bc
        pop     af
        ret

; commands with parameters (USB 20h-30h and the video 06h 07h 0Eh 10h 11h) are command first, then the parameters: they run when the result or the status is asked for, or when the next command comes
fkv_pend:defb   0
fkv_tn: defb    0
fkv_dum:defs    12
fkv_nc: defb    0
fkv_flush:
        ld      a,(fkv_pend)
        or      a
        ret     z
        push    af
        push    bc
        push    de
        push    hl
        ld      (fkv_c),a
        xor     a
        ld      (fkv_pend),a
IF USBT
        ld      (fku_err),a
ENDIF
        ld      a,(fkv_c)               ; the SCREEN 6 list asks for the same TEXT bitmaps again and again: only the first 6 of a run are logged
        cp      30h
        jr      nz,fv_nt
        ld      hl,fkv_tn
        inc     (hl)
        ld      a,(hl)
        cp      TXTCAP
        ld      hl,fkv_dum
        jr      nc,fv_sk
        jr      fv_do
fv_nt:  xor     a
        ld      (fkv_tn),a
fv_do:  call    fkv_rec
fv_sk:  ld      (hl),3
        inc     hl
        ld      a,(fkv_c)
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,fkv_pr
        ld      bc,10
        ldir
        ld      a,(fkv_c)
IF USBT
        cp      20h
        jp      z,fu_chg
        cp      21h
        jp      z,fu_vols
        cp      22h
        jp      z,fu_sel
        cp      23h
        jp      z,fu_cd
        cp      24h
        jp      z,fu_list
        cp      30h
        jp      z,fu_text
IF MSXD
        cp      2Ah
        jp      z,fc_x                  ; SETPATH: logged with its first parameters, nothing else to do
ENDIF
ENDIF
        jp      fkv_disp                ; a video command with parameters: the parameters are in
fkv_cmd:push    af
        push    bc
        push    de
        push    hl
        ld      (fkv_nc),a
        call    fkv_flush
        ld      a,(fkv_nc)
        cp      06h
        jr      z,fkc_p
        cp      07h
        jr      z,fkc_p
        cp      0Eh
        jr      z,fkc_p
        cp      10h
        jr      z,fkc_p
        cp      11h
        jr      z,fkc_p
IF USBT
        cp      20h
        jr      c,fkc_old
        cp      31h
        jr      nc,fkc_old
ELSE
        jr      fkc_old
ENDIF
fkc_p:  ld      (fkv_pend),a
        xor     a
        ld      (fkv_pi),a
        ld      (fkv_rp),a
        ld      hl,fkv_pr
        ld      b,FKPR
fkc_z:  ld      (hl),a
        inc     hl
        djnz    fkc_z
        jp      fc_x
fkc_old:ld      a,(fkv_nc)
        ld      (fkv_c),a
        cp      09h
        jp      z,fc_x          ; POS is polled all the time: not logged
        call    fkv_rec
        ld      (hl),3
        inc     hl
        ld      a,(fkv_c)
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,fkv_pr
        ld      bc,10
        ldir
fkv_disp:
        xor     a
        ld      (fkv_pi),a      ; the parameter index and the result pointer restart with every command
        ld      (fkv_rp),a
        ld      a,(fkv_c)
        cp      01h
        jp      z,fc_id
        cp      10h
        jp      z,fc_list
        cp      11h
        jp      z,fc_open
        cp      03h
        jp      z,fc_play
        cp      04h
        jp      z,fc_pause
        cp      05h
        jp      z,fc_stop
        cp      06h
        jp      z,fc_seek
        cp      07h
        jp      z,fc_vol
        cp      08h
        jp      z,fc_info
        jp      fc_x
fc_id:  ld      hl,fkv_sig
        ld      de,fkv_rq
        ld      bc,5
        ldir
        jp      fc_x
fc_list:ld      hl,(fkv_pr+2)   ; item
        ld      a,h
        and     l
        inc     a
        jr      nz,fl_it
        ld      hl,fkv_rq       ; item FFFFh = the parent: type 2, "..", folder number (FFFFh = leave the library)
        ld      (hl),2
        inc     hl
        ld      (hl),'.'
        inc     hl
        ld      (hl),'.'
        inc     hl
        ld      b,10
        xor     a
fl_z:   ld      (hl),a
        inc     hl
        djnz    fl_z
        ld      hl,(fkv_pr)
        ld      a,h
        or      l
        ld      hl,0FFFFh
        jr      z,fl_p
        ld      hl,0
fl_p:   ld      (fkv_rq+13),hl
        jp      fc_x
fl_it:  ld      hl,(fkv_pr)
        ld      a,h
        or      l
        ld      de,fkv_t0
        ld      b,3
        jr      z,fl_a
        ld      de,fkv_t1
        ld      b,1
fl_a:   ld      hl,(fkv_pr+2)
        ld      a,h
        or      a
        jr      nz,fl_e
        ld      a,l
        cp      b
        jr      nc,fl_e
        ld      b,a             ; entry address = table + item * 13
        ld      h,d
        ld      l,e
        ld      de,13
        inc     b
fl_m:   dec     b
        jr      z,fl_d
        add     hl,de
        jr      fl_m
fl_d:   ld      de,fkv_rq
        ld      bc,13
        ldir
        ld      hl,0
        ld      a,(fkv_rq)
        cp      1
        jr      nz,fl_w
        inc     hl              ; SUB = folder 1
fl_w:   ld      (fkv_rq+13),hl
        jp      fc_x
fl_e:   ld      a,0FFh
        ld      (fkv_rq),a
        jp      fc_x
fc_open:
IF MSXDE
        ld      a,(fkv_pr)
        cp      0FDh
        jr      nz,fo_nd
        ld      a,1
        ld      (fku_err),a
        ld      a,MSXDE
        ld      (fkv_rq),a
        jp      fc_x
fo_nd:
ENDIF
IF INFOZ
        ld      a,INFOZ&0FFh
        ld      (fkv_iz),a
ENDIF
IF MP4F
        xor     a
        ld      (fku_err),a
        ld      a,(fkv_pr+4)
        cp      10
        jr      c,fo_ok2
        ld      a,1
        ld      (fku_err),a     ; SCREEN 10..12: error code 6 (this cartridge cannot)
        ld      a,6
        ld      (fkv_rq),a
        jp      fc_x
fo_ok2:
ENDIF
IF MVT
        ld      a,(fkv_pr+4)
        cp      12
        jr      nz,fo_ok
        ld      a,1
        ld      (fku_err),a
        ld      a,6
        ld      (fkv_rq),a
        jp      fc_x
fo_ok:
ENDIF
IF MP4T
        ld      a,(fkv_pr+4)
        cp      2
        jr      z,fo_ok
        ld      a,1
        ld      (fku_err),a     ; error (status bit3) + the error code on 25h
        ld      a,5
        ld      (fkv_rq),a
        jp      fc_x
fo_ok:
ENDIF
        ld      a,2
        ld      (fkv_busy),a    ; busy for two polls
        ld      hl,0
        ld      (fkv_base),hl
        xor     a
        ld      (fkv_play),a
        ld      (fkv_pau),a
        jp      fc_x
fc_play:ld      a,(fkv_play)
        or      a
        jp      nz,fc_x
        inc     a
        ld      (fkv_play),a
        xor     a
        ld      (fkv_pau),a
        ld      hl,(0FC9Eh)
        ld      (fkv_t),hl
        jp      fc_x
fc_pause:
        call    fkv_pos
        ld      (fkv_base),hl
        xor     a
        ld      (fkv_play),a
        inc     a
        ld      (fkv_pau),a
        jp      fc_x
fc_stop:xor     a
        ld      (fkv_play),a
        ld      (fkv_pau),a
        jp      fc_x
fc_seek:ld      hl,(fkv_pr)
        ld      (fkv_base),hl
        ld      hl,(0FC9Eh)
        ld      (fkv_t),hl
        jp      fc_x
fc_vol: ld      a,(fkv_pr)
        ld      (fkv_vol),a
        jp      fc_x
fc_info:ld      hl,(fkv_len)
IF INFOZ
        ld      a,(fkv_iz)              ; the first INFOZ answers say the length is 0 (the cartridge is still reading the header)
        or      a
        jr      z,fi_n
        dec     a
        ld      (fkv_iz),a
        ld      hl,0
fi_n:
ENDIF
        ld      (fkv_rq),hl
        ld      hl,320
        ld      (fkv_rq+2),hl
        ld      hl,192
        ld      (fkv_rq+4),hl
        ld      hl,1500
        ld      (fkv_rq+6),hl
        ld      a,1
        ld      (fkv_rq+8),a
IF USBT
; fake USB drives: 1 = "Drive 1 SYSTEM", 2 = "Drive 2 MUSIC 28 GB".  Drive 2: root = folder Clips (item 0), SONG.MV2 (item 1); Clips = K.MV2 (item 0)
fku_err:defb    0
fkv_iz: defb    INFOZ
fku_n20:defb    0
fku_usb:defb    0
fku_dir:defb    0
fku_d1: defb    "Drive 1 SYSTEM"
fku_d2: defb    "Drive 2 MUSIC 28 GB"
fu_chg: ld      a,(fku_n20)
        inc     a
        ld      (fku_n20),a
        ld      b,a
        ld      a,1
        IF FKCHG
        ld      c,a
        ld      a,b
        cp      3               ; the first CHANGEs (popup, selecting the drive) see generation 1, later ones 2
        ld      a,c
        jr      c,fu_g
        inc     a
        ENDIF
fu_g:   ld      (fkv_rq),a
        ld      a,2
        ld      (fkv_rq+1),a
        jp      fc_x
fu_vols:ld      a,(fkv_pr)
        cp      2
        jr      nc,fu_ve
        ld      hl,fkv_rq
        ld      (hl),0
        inc     hl
        inc     a
        ld      (hl),a          ; drive number i+1
        dec     a
        inc     hl
        ld      (hl),a          ; flags: bit0 = system drive (drive 1)
        inc     hl
        ld      de,fku_d1
        ld      b,14
        or      a
        jr      z,fu_vn
        ld      de,fku_d2
        ld      b,19
fu_vn:  ld      (hl),b          ; name length
        inc     hl
        ex      de,hl
        ld      c,b
        ld      b,0
        ldir
        jp      fc_x
fu_ve:  ld      a,0FFh
        ld      (fkv_rq),a
        jp      fc_x
fu_sel: ld      a,(fkv_pr)
        cp      3
        jr      nc,fu_er
        or      a
        jr      z,fu_er
        ld      (fku_usb),a
        xor     a
        ld      (fku_dir),a
        jp      fc_x
fu_er:  ld      a,1
        ld      (fku_err),a
        jp      fc_x
fu_cd:  ld      hl,(fkv_pr)
        ld      a,h
        and     l
        inc     a
        jr      nz,fu_c1
        ld      a,(fku_dir)     ; ".."
        or      a
        jr      z,fu_er
        xor     a
        ld      (fku_dir),a
        jp      fc_x
fu_c1:  ld      a,(fku_dir)
        or      a
        jr      nz,fu_er
IF KRF
        ld      a,h
        or      a
        jr      nz,fu_er
        ld      a,l
        or      a
        jr      z,fu_ok         ; item 0 (Clips) or the last item (the Korean folder) are folders
        cp      FKT0N-1
        jr      nz,fu_er
ELSE
        ld      a,h
        or      l
        jr      nz,fu_er        ; only item 0 (Clips) is a folder
ENDIF
fu_ok:  ld      a,1
        ld      (fku_dir),a
        jp      fc_x
; LIST: start (2), count, filter: entries of the folder (kind, size 4, name length, name) from start, at most count
fku_t0: defb    1,0,0,0,0,5,"Clips"
        defb    0,0,0,0C0h,0,8,"SONG.MV2"
        defb    0,0,0,0C0h,0,10,0EDh,95h,9Ch,0EAh,0B8h,80h,".MV2"      ; (Korean "han-geul") .MV2 in UTF-8
IF LFNT
        defb    0,0,0,0C0h,0,22,"My long movie name.MV2"      ; longer than 12 characters: the full name is drawn
ENDIF
IF MP4T
        defb    0,0,0,0C0h,0,5,"V.MP4"
ENDIF
IF MVT
IF MVC2
        defb    0,0,0,0C0h,0,5,"C.MVC"
        defb    0,0,0,0C0h,0,19,"Movie five long.MV5"
ELSE
        defb    0,0,0,0C0h,0,19,"Movie five long.MV5"
        defb    0,0,0,0C0h,0,5,"C.MVC"
ENDIF
ENDIF
IF KRF
        defb    1,0,0,0,0,12,0EDh,95h,9Ch,0EAh,0B8h,80h,0EDh,8Fh,0B4h,0EBh,8Dh,94h    ; a folder with a Korean name (han-geul pol-deo), last
ENDIF
FKT0N   equ     3+LFNT+MP4T+KRF+2*MVT
fku_t1: defb    0,0,0,0,0,5,"K.MV2"
FKT1N   equ     1
fku_n:  defb    0
fku_i:  defb    0
fku_op: defw    0
fu_list:ld      a,(fku_usb)
        or      a
        jp      z,fu_er
        ld      hl,fku_t0
        ld      b,FKT0N
        ld      a,(fku_dir)
        or      a
        jr      z,fq_s
        ld      hl,fku_t1
        ld      b,FKT1N
fq_s:   ld      a,b
        ld      (fkv_rq),a              ; total
        xor     a
        ld      (fkv_rq+1),a
        ld      (fkv_rq+3),a            ; flags
        ld      (fku_n),a
        ld      (fku_i),a
        ld      de,fkv_rq+4
        ld      (fku_op),de
fq_e:   ld      a,b
        or      a
        jr      z,fq_x
        push    bc
        push    hl
        ld      de,5
        add     hl,de
        ld      c,(hl)
        ld      b,0
        pop     hl
        ld      a,6
        add     a,c
        ld      c,a                     ; BC = entry length
        ld      a,(fku_i)
        ld      d,a
        ld      a,(fkv_pr)
        ld      e,a
        ld      a,d
        cp      e
        jr      c,fq_k                  ; before start: skip
        ld      a,(fku_n)
        ld      d,a
        ld      a,(fkv_pr+2)
        cp      d
        jr      z,fq_k                  ; count reached: skip
        ld      de,(fku_op)
        ldir
        ld      (fku_op),de
        ld      a,(fku_n)
        inc     a
        ld      (fku_n),a
        jr      fq_nx
fq_k:   add     hl,bc
fq_nx:  ld      a,(fku_i)
        inc     a
        ld      (fku_i),a
        pop     bc
        dec     b
        jr      fq_e
fq_x:   ld      a,(fku_n)
        ld      (fkv_rq+2),a
        jp      fc_x
; TEXT: code, height, width limit (2), length, bytes -> bytes used, characters drawn, width (2), height 10, bitmap: a frame 4 pixels wide per byte
fu_text:ld      a,(fkv_pr+4)
        ld      c,a
        add     a,a
        add     a,a
        ld      b,a                     ; width = 4 * length (at most 64: the result buffer holds 96 bytes)
        cp      65
        jr      c,ft_c
        ld      b,64
ft_c:   ld      hl,fkv_rq
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),b
        inc     hl
        ld      (hl),0
        inc     hl
        ld      (hl),10
        inc     hl
        ld      a,b
        add     a,7
        rrca
        rrca
        rrca
        and     1Fh
        ld      c,a                     ; bytes per line
        ld      e,0
ft_l:   ld      a,81h
        ld      d,a
        ld      a,e
        or      a
        jr      z,ft_f
        cp      9
        jr      nz,ft_v
ft_f:   ld      d,0FFh
ft_v:   ld      b,c
ft_b:   ld      (hl),d
        inc     hl
        djnz    ft_b
        inc     e
        ld      a,e
        cp      10
        jr      c,ft_l
        jp      fc_x
ENDIF
fc_x:   pop     hl
        pop     de
        pop     bc
        pop     af
        ret

r_blk:  defw    0
r_off:  defw    0
r_len:  defw    0
r_lp:   defw    0F100h              ; (the log must stay out of C000h-CFFFh: the overlay cache lives there)
r_done: defb    0
r_ver:  defb    0
r_fb:   defw    0
r_nop:  defb    0
r_ahd:  defb    0
r_ach:  defb    0
        include "mvahdr.inc"

; ---- fake LFN of the sound port block (the X86MV client asks for the UTF-8 long name of a DOS entry): 00h IDENT, 07h path (+ bytes, 00h), 0Dh long name ----
fkl_mode:defb   0
fkl_pi: defb    0
fkl_path:defs   96
fkl_rb: defs    112
fkl_rp: defb    0
; entries: path ASCIIZ, length, UTF-8 bytes; an empty path ends the table
fkl_t:  defb    5Ch,"ZED.MV2",0,21,237,149,156,234,184,128,32,234,184,180,32,236,157,180,235,166,132,46,109,118,50
        defb    5Ch,"FLYHIGH.MV2",0,28,"A long Windows file name.mv2"
        defb    5Ch,"SUB",0,17,234,184,180,32,237,143,180,235,141,148,32,236,157,180,235,166,132
        defb    0
fkl_cmd:push    hl
        push    de
        push    bc
        or      a
        jr      nz,fkl_c7
        xor     a                       ; IDENT: "MVS", 1, capabilities
        ld      (fkl_mode),a
        ld      (fkl_rp),a
        ld      hl,fkl_id
        ld      de,fkl_rb
        ld      bc,5
        ldir
        jr      fkl_x
fkl_c7: cp      7
        jr      nz,fkl_cd
        ld      a,1
        ld      (fkl_mode),a
        xor     a
        ld      (fkl_pi),a
        jr      fkl_x
fkl_cd: cp      0Dh
        jr      nz,fkl_x
        xor     a
        ld      (fkl_mode),a
        ld      (fkl_rp),a
        ld      hl,fkl_t
fkl_e:  ld      a,(hl)
        or      a
        jr      z,fkl_nf
        ld      de,fkl_path
        push    hl
fkl_c:  ld      a,(de)
        cp      (hl)
        jr      nz,fkl_nx
        or      a
        jr      z,fkl_hit
        inc     hl
        inc     de
        jr      fkl_c
fkl_nx: pop     hl
fkl_sk: ld      a,(hl)
        inc     hl
        or      a
        jr      nz,fkl_sk
        ld      c,(hl)
        inc     hl
        ld      b,0
        add     hl,bc
        jr      fkl_e
fkl_hit:pop     af
        inc     hl
        ld      c,(hl)
        inc     hl
        ld      b,0
        ld      a,c
        ld      (fkl_rb),a
        ld      de,fkl_rb+1
        ldir
        jr      fkl_x
fkl_nf: xor     a
        ld      (fkl_rb),a
fkl_x:  pop     bc
        pop     de
        pop     hl
        ret
fkl_id: defb    "MVS",1
IF LFNT
        defb    8
ELSE
        defb    0
ENDIF
fkl_wr: push    hl
        push    de
        push    af
        ld      a,(fkl_mode)
        or      a
        jr      z,fkw_x
        ld      a,(fkl_pi)
        cp      95
        jr      nc,fkw_x
        ld      e,a
        ld      d,0
        ld      hl,fkl_path
        add     hl,de
        pop     af
        push    af
        ld      (hl),a
        or      a
        jr      nz,fkw_n
        xor     a
        ld      (fkl_mode),a
fkw_n:  ld      a,(fkl_pi)
        inc     a
        ld      (fkl_pi),a
fkw_x:  pop     af
        pop     de
        pop     hl
        ret
fkl_rd: push    hl
        push    de
        ld      a,(fkl_rp)
        cp      110
        jr      nc,fkr_ff
        ld      e,a
        ld      d,0
        ld      hl,fkl_rb
        add     hl,de
        inc     a
        ld      (fkl_rp),a
        ld      a,(hl)
        jr      fkr_o
fkr_ff: ld      a,0FFh
fkr_o:  pop     de
        pop     hl
        ret

; ================ V1.6.0 additions (kept behind the old code so that the old routines keep their addresses) ================
r_more: ld      a,c             ; unknown DOS function: _GENV only
        cp      6Bh
        jr      nz,rmo_x
        ld      hl,r_progv
        ld      bc,r_progn
        ldir
rmo_x:  xor     a
        ret
r_progv:defb    "A:",5Ch,"TOOLS",5Ch,"X86MV.COM",0
r_progn equ     $-r_progv
; Z = the name at DE ends in "IN" (".BIN"); DE, HL kept
r_ismod:push    de
        push    hl
        ex      de,hl
rm_s:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,rm_s
        dec     hl
        dec     hl
        ld      a,(hl)
        cp      'N'
        jr      nz,rm_x
        dec     hl
        ld      a,(hl)
        cp      'I'
rm_x:   pop     hl
        pop     de
        ret
r_openx:call    r_ismod         ; X86MV8.BIN (handle 9) / X86MVUI.BIN (handle 10): a name that ends in .BIN
        jr      nz,rx_1
        push    hl
        ld      hl,14
        add     hl,de
        ld      a,(hl)
        pop     hl
        cp      'U'
        ld      b,9
        jr      nz,rx_m
        ld      b,10
rx_m:   xor     a
        ret
rx_1:   ld      a,(r_nop)
        or      a
        jp      nz,r_open2
        jp      r_open_c
r_read5:ld      a,b             ; (the movie handle; 6 and 7 were dispatched before)
        cp      9
        jp      z,r_mread
        cp      10
        jp      z,r_uread
        ld      (r_rdd),de              ; a read may cross the end of a 16 KB bank (MV8: 12288 byte pieces): copy it in parts
        ld      hl,(r_len)
        ld      (r_left),hl
rdl:    ld      hl,(r_left)
        ld      a,h
        or      l
        jr      z,rd_dn
        ld      hl,(r_blk)
        inc     hl
        ld      a,h
        or      a
        jp      nz,r_eof
        ld      a,l
        cp      NBANKS
        jp      nc,r_eof
        ld      hl,(r_off)
        ld      de,4000h
        ex      de,hl
        or      a
        sbc     hl,de                   ; HL = bytes left in this bank
        ld      b,h
        ld      c,l
        ld      hl,(r_left)
        or      a
        sbc     hl,bc
        jr      nc,rdc
        ld      bc,(r_left)
rdc:    ld      (r_cnt),bc
        ld      hl,(r_blk)
        inc     hl
        ld      a,l
        ld      hl,(r_off)
        ld      de,(r_rdd)
        call    r_fromrom
        ld      hl,(r_dst)
        ld      (r_rdd),hl
        ld      bc,(r_cnt)
        ld      hl,(r_off)
        add     hl,bc
        ld      a,h
        cp      40h
        jr      c,rd1
        ld      hl,0
        ld      de,(r_blk)
        inc     de
        ld      (r_blk),de
rd1:    ld      (r_off),hl
        ld      hl,(r_left)
        or      a
        sbc     hl,bc
        ld      (r_left),hl
        jr      rdl
rd_dn:  ld      hl,(r_len)
        xor     a
        ret
r_rdd:  defw    0
r_left: defw    0
r_cnt:  defw    0
; module file (handle 9): the first bytes of bank MODB
r_uread:ld      a,MODU
        jr      r_mrd
r_mread:ld      a,MODB
r_mrd:
        ld      hl,0
        ld      bc,(r_len)
        call    r_fromrom
        ld      hl,(r_len)
        xor     a
        ret
r_cread2:ld     (r_rdd),de              ; HL = length, DE = destination; the read may cross banks: copy in parts
        ld      (r_left),hl
        ld      (r_len),hl
crl:    ld      hl,(r_left)
        ld      a,h
        or      l
        jr      z,crd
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
        jp      nc,r_ceof2
        ld      (r_tb),a
        ld      a,(r_cpl+1)
        and     3Fh
        ld      h,a
        ld      a,(r_cpl)
        ld      l,a             ; HL = offset in the bank
        ld      de,4000h
        ex      de,hl
        or      a
        sbc     hl,de           ; HL = bytes left in this bank, DE = offset
        ld      b,h
        ld      c,l             ; BC = bytes left in the bank
        ld      hl,(r_left)
        or      a
        sbc     hl,bc
        jr      nc,crc
        ld      bc,(r_left)
crc:    ld      (r_cnt),bc
        ex      de,hl           ; HL = offset
        ld      de,(r_rdd)
        ld      a,(r_tb)
        call    r_fromrom
        ld      hl,(r_dst)
        ld      (r_rdd),hl
        ld      bc,(r_cnt)
        ld      hl,(r_cpl)
        add     hl,bc
        ld      (r_cpl),hl
        jr      nc,crn
        ld      hl,(r_cph)
        inc     hl
        ld      (r_cph),hl
crn:    ld      hl,(r_left)
        or      a
        sbc     hl,bc
        ld      (r_left),hl
        jr      crl
crd:    ld      hl,(r_len)
        xor     a
        ret
r_ceof2:ld      hl,0
        ld      a,0C7h
        ret

r_seek0:ld      a,h
        rlca
        rlca
        and     3
        push    hl
        ex      de,hl
        add     hl,hl
        add     hl,hl
        or      l
        ld      l,a
        ld      (r_blk),hl
        pop     hl                      ; (MV8 frames start at any multiple of 1024 bytes)
        ld      a,h
        and     3Fh
        ld      h,a
        ld      (r_off),hl
        xor     a
        ret

fkp_div:ld      a,(fk_div)
        ld      c,a
        ld      b,0
        ld      de,0
fkp_l:  or      a
        sbc     hl,bc
        jr      c,fkp_d
        inc     de
        jr      fkp_l
fkp_d:  ex      de,hl
        jp      fkp_back
fk_div: defb    4
fkc_more:cp     5               ; rate = frames per 10 s: 150 -> 4 ticks per frame, 75 -> 8, 50 -> 12, 38 -> 16
        ret     nz
        ld      a,e
        ld      c,4
        cp      150
        jr      nc,fkr_s
        ld      c,8
        cp      75
        jr      nc,fkr_s
        ld      c,12
        cp      50
        jr      nc,fkr_s
        ld      c,16
fkr_s:  ld      a,c
        ld      (fk_div),a
        ret
