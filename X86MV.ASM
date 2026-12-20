; ============================================================
;  X86MV.COM  -  MV2 player (video only)  for MSX-DOS2 / Nextor, MSX2 or later
;  MV2 = SCREEN 2 (256x192) frames, 15 fps, 16384 bytes/frame
;  frame: pattern 6144 | color 6144 | palette 30 (colors 1..15) | ...
;  build: pasmo --bin x86mv.asm x86mv.com x86mv.sym
; ============================================================
        org     0100h

BDOS    equ     0005h
VDP_D   equ     98h
VDP_C   equ     99h
VDP_P   equ     9Ah
PPI_A   equ     0A9h
PPI_C   equ     0AAh
JIFFY   equ     0FC9Eh
SCRMOD  equ     0FCAFh
RG9SAV  equ     0FFE8h
EXPTBL  equ     0FCC1h
CALSLT  equ     001Ch
RDSLT   equ     000Ch
PSG_A   equ     0A0h
PSG_D   equ     0A1h
PCM_D   equ     0A4h
PCM_C   equ     0A5h
LINE_END equ    224             ; line interrupts only on lines 4..LINE_END-1 (lines beyond ~233 do not exist)
RING    equ     2000h           ; audio ring buffer 2000h-2FFFh (4 KB, wraps with RES 4,H)
CHGMOD  equ     005Fh

BUF     equ     8000h           ; frame buffer 8000h-BFFFh
FRMSZ   equ     4000h           ; bytes per frame (16384)
PALOFS  equ     3000h           ; palette offset in frame
COLOFS  equ     1800h           ; color table offset (in 256-byte blocks: 6144)

; ------------------------------------------------------------
start:
        ld      (sp0),sp
        ld      a,(0007h)       ; TPA top (high byte)
        cp      0C0h
        jp      c,e_mem

        ; ---- MSX-DOS2 / Nextor needed (handle file functions) ----
        ld      bc,0
        ld      de,0
        ld      hl,0
        ld      ix,0
        ld      c,6Fh           ; _DOSVER: DOS2 returns A=0, B>=2; DOS1 leaves B=0
        call    BDOS
        or      a
        jp      nz,e_dos1
        ld      a,b
        cp      2
        jp      c,e_dos1

        ; ---- machine generation (MSXVER at main ROM 002Dh) ----
        ld      a,(EXPTBL)
        ld      hl,002Dh
        call    RDSLT
        ei
        ld      (gen),a
        or      a
        jp      z,e_msx1        ; MSX1 = TMS9918: no ID register, do not touch it
        call    vdp_id          ; VDP level for the SCREEN limits (1 = V9938, 2 = V9958)

        ; ---- command line ----
        ld      hl,0080h
        ld      a,(hl)
        or      a
        jp      z,e_usage
        ld      c,a
        ld      b,0
        inc     hl
        push    hl
        add     hl,bc
        ld      (hl),0
        pop     hl
skipsp: ld      a,(hl)
        cp      ' '
        jr      nz,sk1
        inc     hl
        jr      skipsp
sk1:    or      a
        jp      z,e_usage
        ld      (fname),hl
tok:    ld      a,(hl)
        or      a
        jr      z,tokend
        cp      ' '
        jr      z,tokend
        inc     hl
        jr      tok
tokend: ld      (hl),0

        ; ---- open ----
        ld      de,(fname)
        ld      a,01h           ; read only
        ld      c,43h           ; _OPEN
        call    BDOS
        or      a
        jp      nz,e_open
        ld      a,b
        ld      (handle),a

        ; ---- header ----
        call    fread
        jp      c,e_fmt
        ld      hl,BUF
        ld      de,magic
        ld      b,8
chk:    ld      a,(de)
        cp      (hl)
        jp      nz,e_fmt
        inc     hl
        inc     de
        djnz    chk
        ld      hl,(BUF+18h)
        ld      (nframes),hl
        ld      a,h
        or      l
        jp      z,e_fmt

        ; ---- which SCREEN does this file need, and can this machine do it? ----
        ld      a,(BUF+11h)     ; header version "v2.00" -> format digit
        ld      b,a
        ld      hl,fmttab
ft1:    ld      a,(hl)
        or      a
        jp      z,e_ufmt        ; format not known to this player
        cp      b
        jr      z,ft2
        inc     hl
        inc     hl
        inc     hl
        jr      ft1
ft2:    inc     hl
        ld      a,(hl)
        ld      (smode),a       ; SCREEN number of the file
        inc     hl
        ld      b,(hl)          ; minimum VDP level (1 = V9938, 2 = V9958)
        ld      a,(vdplv)
        cp      b
        jp      c,e_gen

        ; ---- audio: optional companion NAME.MVA ----
        call    audio_open

        ; ---- screen ----
        call    vdp_init
        ld      hl,0
        ld      (fpos),hl
        ld      hl,0FFFFh
        ld      (cur),hl
        ld      hl,(JIFFY)
        ld      (t0),hl
        call    audio_start

; ------------------------------------------------------------
mloop:  call    keys
        ld      a,(paused)
        or      a
        jr      z,run
        ld      a,(aud_on)
        or      a
        jr      nz,mloop        ; audio: all VDP interrupts are off while paused, HALT would never wake
        halt
        jr      mloop
run:    ld      a,(aud_on)
        or      a
        jr      z,run_j
        call    refill
        call    audio_idx       ; HL = frame index from the audio clock
        jr      gotidx
run_j:  ld      hl,(JIFFY)
        ld      de,(t0)
        or      a
        sbc     hl,de           ; HL = ticks since start
        ld      a,(pal)
        or      a
        jr      nz,palidx
        srl     h               ; 60 Hz: idx = ticks / 4
        rr      l
        srl     h
        rr      l
        jr      gotidx
palidx: ld      d,h             ; 50 Hz: idx = ticks * 3 / 10
        ld      e,l
        add     hl,hl
        jp      c,done
        add     hl,de
        jp      c,done
        call    div10
gotidx: ld      b,h
        ld      c,l             ; BC = frame index due now
        ld      hl,(nframes)
        or      a
        sbc     hl,bc
        jp      z,done
        jp      c,done
        ld      hl,(cur)
        or      a
        sbc     hl,bc
        jr      z,wait          ; already shown
        ld      (cur),bc
        ld      hl,(fpos)
        or      a
        sbc     hl,bc
        jr      z,rd            ; file pointer already at this frame
        call    fseek           ; skip frames (we are late)
        jp      c,done
rd:     call    fread
        jp      c,done
        ld      hl,(fpos)
        inc     hl
        ld      (fpos),hl
        ld      hl,(dbg_shown)
        inc     hl
        ld      (dbg_shown),hl
        ld      hl,(cur)
        ld      (dbg_last),hl
        call    showframe
        jp      mloop
wait:   halt
        jp      mloop

; ------------------------------------------------------------
; quit: close file, restore text screen + palette, back to DOS
done:   ld      sp,(sp0)
        call    audio_stop
        ld      a,(handle)
        ld      b,a
        ld      c,45h           ; _CLOSE
        call    BDOS
        ld      a,(SCRMOD)
        ld      iy,(EXPTBL-1)
        ld      ix,CHGMOD
        call    CALSLT
        call    defpal
        ei
        ld      b,0
        ld      c,62h           ; _TERM
        jp      BDOS

; ------------------------------------------------------------
; read one frame (16384 bytes) into BUF.  carry = error / short / EOF
fread:  ld      a,(handle)
        ld      b,a
        ld      de,BUF
        ld      hl,FRMSZ
        ld      c,48h           ; _READ
        call    BDOS
        or      a
        jr      nz,fr_err
        ld      de,FRMSZ
        or      a
        sbc     hl,de
        ret     z               ; ok (no carry)
fr_err: scf
        ret

; seek to frame BC (file offset = (BC+1)*16384).  carry = error
fseek:  push    bc
        inc     bc
        ld      a,c
        and     3
        rrca
        rrca
        ld      h,a
        ld      l,0
        srl     b
        rr      c
        srl     b
        rr      c
        ld      d,b
        ld      e,c
        ld      a,(handle)
        ld      b,a
        xor     a               ; from beginning
        ld      c,4Ah           ; _SEEK
        call    BDOS
        pop     bc
        or      a
        jr      z,fs_ok
        scf
        ret
fs_ok:  ld      (fpos),bc
        or      a
        ret

; HL = HL / 10
div10:  ld      b,h
        ld      c,l
        ld      hl,0
        ld      de,10
        ld      a,16
dv1:    sla     c
        rl      b
        adc     hl,hl
        or      a
        sbc     hl,de
        jr      nc,dv2
        add     hl,de
        jr      dv3
dv2:    inc     c
dv3:    dec     a
        jr      nz,dv1
        ld      h,b
        ld      l,c
        ret

; ------------------------------------------------------------
; keys: ESC = quit, SPACE = pause/resume
keys:   di
        in      a,(PPI_C)
        and     0F0h
        or      07h
        out     (PPI_C),a
        in      a,(PPI_A)
        ld      d,a             ; row 7 (bit2 = ESC)
        in      a,(PPI_C)
        and     0F0h
        or      08h
        out     (PPI_C),a
        in      a,(PPI_A)
        ld      e,a             ; row 8 (bit0 = SPACE)
        ei
        bit     2,d
        jp      z,done
        bit     0,e
        jr      nz,k_up
        ld      a,(spcprev)
        or      a
        ret     nz
        ld      a,1
        ld      (spcprev),a
        ld      a,(paused)
        xor     1
        ld      (paused),a
        jr      z,k_res
        call    audio_pause
        ld      hl,(JIFFY)
        ld      (pstart),hl
        ret
k_res:  call    audio_resume
        ld      hl,(JIFFY)
        ld      de,(pstart)
        or      a
        sbc     hl,de
        ld      de,(t0)
        add     hl,de
        ld      (t0),hl
        ret
k_up:   xor     a
        ld      (spcprev),a
        ret

; ------------------------------------------------------------
; vdp_id: read the VDP chip ID (S#1 bits 5..1: V9938 = 0, V9958 = 2)
; -> (vdplv) = 1 + ID/2   (1 = V9938, 2 = V9958, higher = newer)
vdp_id: di
        ld      a,1
        out     (VDP_C),a
        ld      a,8Fh           ; R#15 = 1 (select S#1)
        out     (VDP_C),a
        in      a,(VDP_C)
        ld      c,a
        xor     a
        out     (VDP_C),a
        ld      a,8Fh           ; R#15 = 0
        out     (VDP_C),a
        ei
        ld      a,c
        and     3Eh
        srl     a
        srl     a
        inc     a
        ld      (vdplv),a
        ret

; ------------------------------------------------------------
; VDP setup for SCREEN 2 (display blanked until first frame)
vdp_init:
        ld      a,(RG9SAV)
        and     02h
        ld      (pal),a
        ld      (rtab9),a
        di
        ld      hl,rtab
        ld      a,(vdplv)
        cp      2
        ld      b,rcount-3      ; V9938: skip R#25..27
        jr      c,vr
        ld      b,rcount        ; V9958 or later
vr:     ld      a,(hl)
        out     (VDP_C),a
        inc     hl
        ld      a,(hl)
        out     (VDP_C),a
        inc     hl
        djnz    vr
        xor     a               ; name table at 1800h
        out     (VDP_C),a
        ld      a,58h
        out     (VDP_C),a
        ei
        ld      e,3
nt3:    xor     a
        ld      b,0
nt1:    out     (VDP_D),a
        inc     a
        djnz    nt1
        dec     e
        jr      nz,nt3
        di                      ; palette color 0 = black
        xor     a
        out     (VDP_C),a
        ld      a,90h
        out     (VDP_C),a
        xor     a
        out     (VDP_P),a
        out     (VDP_P),a
        ei
        ld      a,1
        ld      (first),a
        ret

; ------------------------------------------------------------
; show one frame (BUF): palette, pattern table, color table
showframe:
        di                      ; palette + VRAM address in one short DI block (~0.8 ms):
        ld      a,1             ; an interrupt in the middle of the palette write corrupted entries
        out     (VDP_C),a
        ld      a,90h           ; R#16 = 1 (colors 1..15)
        out     (VDP_C),a
        ld      hl,BUF+PALOFS
        ld      c,VDP_P
        ld      b,30
        otir
        xor     a               ; VRAM write address 0000h
        out     (VDP_C),a
        ld      a,40h
        out     (VDP_C),a
        ei
        ld      hl,BUF
        ld      c,VDP_D
        ld      b,0
        ld      a,24
sp1:    otir
        dec     a
        jr      nz,sp1
        di
        xor     a               ; VRAM write address 2000h
        out     (VDP_C),a
        ld      a,60h
        out     (VDP_C),a
        ei
        ld      b,0
        ld      a,24
cp1:    otir
        dec     a
        jr      nz,cp1
        ld      a,(first)
        or      a
        ret     z
        xor     a
        ld      (first),a
        di                      ; display on
        ld      a,(r1on)
        out     (VDP_C),a
        ld      a,81h
        out     (VDP_C),a
        ei
        ret

; MSX2 default palette (colors 0..15), R<<4|B , G
defpal: di
        xor     a
        out     (VDP_C),a
        ld      a,90h
        out     (VDP_C),a
        ld      hl,dpal
        ld      c,VDP_P
        ld      b,32
        otir
        ei
        ret

; ============================================================
;  AUDIO  (only active when NAME.MVA exists next to the MV2)
;  Timer = VDP line interrupt (R#19 re-armed every LPS lines).
;  PSG: 3 volume registers form an ~8 bit DAC (2 samples averaged, LPS = 4)
;  turbo R: PCM DAC port A4h (A5h = 3), 1 sample per interrupt, LPS = 2
; ============================================================
; open NAME.MVA, check header, preload the ring buffer
audio_open:
        xor     a
        ld      (aud_on),a
        ld      hl,(fname)
        ld      de,mvaname
        ld      bc,0                    ; BC = position of the last '.' (0 = none)
ao_cp:  ld      a,(hl)
        ld      (de),a
        or      a
        jr      z,ao_end
        cp      '.'
        jr      nz,ao_n1
        ld      b,d
        ld      c,e
ao_n1:  cp      '\'
        jr      z,ao_sep
        cp      '/'
        jr      nz,ao_n2
ao_sep: ld      bc,0
ao_n2:  inc     hl
        inc     de
        jr      ao_cp
ao_end: ld      a,b
        or      c
        jr      z,ao_app
        ld      h,b
        ld      l,c
        inc     hl
        jr      ao_wr
ao_app: ld      h,d
        ld      l,e
        ld      (hl),'.'
        inc     hl
ao_wr:  ld      (hl),'M'
        inc     hl
        ld      (hl),'V'
        inc     hl
        ld      (hl),'A'
        inc     hl
        ld      (hl),0
        ld      de,mvaname
        ld      a,01h                   ; read only
        ld      c,43h                   ; _OPEN
        call    BDOS
        or      a
        ret     nz                      ; no MVA: silent
        ld      a,b
        ld      (h2),a
        ld      de,ahdr
        ld      hl,16
        ld      c,48h                   ; _READ
        call    BDOS
        or      a
        jr      nz,ao_bad
        ld      de,16
        or      a
        sbc     hl,de
        jr      nz,ao_bad
        ld      hl,ahdr
        ld      de,amagic
        ld      b,4
ao_ck:  ld      a,(de)
        cp      (hl)
        jr      nz,ao_bad
        inc     hl
        inc     de
        djnz    ao_ck
        ld      a,(ahdr+4)              ; codec 1 = unsigned 8-bit
        cp      1
        jr      nz,ao_bad
        ld      a,(ahdr+12)             ; base lines per sample must be 2
        cp      2
        jr      nz,ao_bad
        ld      hl,(ahdr+13)
        ld      (aud_spf),hl
        ld      a,h
        or      l
        jr      z,ao_bad
        ld      a,(gen)                 ; turbo R -> PCM port, otherwise PSG
        cp      3
        ld      a,0
        jr      nz,ao_m
        inc     a
ao_m:   ld      (aud_mode),a
        or      a
        ld      a,2                     ; PSG: 2 samples per interrupt
        jr      z,ao_k
        dec     a                       ; PCM: 1
ao_k:   ld      (aud_k),a
        ld      hl,RING
        ld      (rp),hl
        ld      (wr_ptr),hl
        call    refill
        ld      hl,(rp)
        ld      de,(wr_ptr)
        or      a
        sbc     hl,de
        jr      z,ao_bad                ; nothing could be read
        ld      a,1
        ld      (aud_on),a
        ret
ao_bad: ld      a,(h2)
        ld      b,a
        ld      c,45h                   ; _CLOSE
        call    BDOS
        xor     a
        ld      (aud_on),a
        ret

; refill the ring buffer in 512-byte chunks while there is room
refill: ld      a,(aud_on)
        or      a
        jr      nz,rf_go
        ld      a,(h2)                  ; (also used during audio_open before aud_on is set)
        or      a
        ret     z
rf_go:
rf_l:   ld      hl,(rp)
        ld      de,(wr_ptr)
        or      a
        sbc     hl,de
        dec     hl
        ld      a,h
        and     0Fh                     ; free bytes = (rp - wr - 1) & 0FFFh
        cp      2
        ret     c                       ; < 512 free
        ld      a,(aud_eof)
        or      a
        jr      nz,rf_sil
        ld      a,(h2)
        ld      b,a
        ld      de,(wr_ptr)
        ld      hl,512
        ld      c,48h                   ; _READ
        call    BDOS
        or      a
        jr      nz,rf_eof0
        ld      a,h
        cp      2
        jr      z,rf_adv                ; got all 512
        ld      b,h                     ; short read: pad the rest with silence
        ld      c,l
        ld      a,1
        ld      (aud_eof),a
        ld      hl,(wr_ptr)
        add     hl,bc
        ex      de,hl                   ; DE = first byte to pad
        ld      hl,512
        or      a
        sbc     hl,bc                   ; HL = bytes to pad
        jr      rf_fil
rf_eof0:ld      a,1
        ld      (aud_eof),a
rf_sil: ld      de,(wr_ptr)
        ld      hl,512
rf_fil: ld      a,h
        or      l
        jr      z,rf_adv
        ld      b,h
        ld      c,l
        ld      a,80h
        ld      (de),a
        dec     bc
        ld      a,b
        or      c
        jr      z,rf_adv
        ld      h,d
        ld      l,e
        inc     de
        ldir
rf_adv: ld      hl,(wr_ptr)
        inc     h
        inc     h
        ld      a,h
        cp      30h
        jr      nz,rf_ok
        ld      h,20h
rf_ok:  ld      (wr_ptr),hl
        jp      rf_l

; audio clock -> frame index.  HL = frame number due now
audio_idx:
        ld      hl,(cnt)
        ld      de,(lastcnt)
        ld      (lastcnt),hl
        or      a
        sbc     hl,de                   ; interrupts since the last call
        ld      a,(aud_k)
        cp      2
        jr      nz,ai_1
        add     hl,hl                   ; 2 samples per interrupt
ai_1:   ld      de,(rem)
        add     hl,de
        ld      de,(aud_spf)
        ld      bc,(aidx)
ai_l:   or      a
        sbc     hl,de
        jr      c,ai_d
        inc     bc
        jr      ai_l
ai_d:   add     hl,de
        ld      (rem),hl
        ld      (aidx),bc
        ld      h,b
        ld      l,c
        ret

; install the interrupt handler and start the line interrupt timer
audio_start:
        ld      a,(aud_on)
        or      a
        ret     z
        ld      a,0C0h                  ; display on without IE0 (vsync irq not used)
        ld      (r1on),a
        di
        ld      a,7                     ; PSG mixer: tone/noise off -> volume register = DC level
        out     (PSG_A),a
        ld      a,0BFh
        out     (PSG_D),a
        ld      a,(aud_mode)
        or      a
        jr      z,as_v
        ld      a,3                     ; turbo R PCM: DAC mode
        out     (PCM_C),a
as_v:   ld      hl,0038h
        ld      de,old38
        ld      bc,3
        ldir
        ld      a,0C3h
        ld      (0038h),a
        ld      hl,isr_psg
        ld      a,(aud_mode)
        or      a
        jr      z,as_h
        ld      hl,isr_pcm
as_h:   ld      (0039h),hl
        xor     a
        ld      (cnt),a
        ld      (cnt+1),a
        ld      (lastcnt),a
        ld      (lastcnt+1),a
        ld      a,80h                   ; R#1: blank, no IE0
        out     (VDP_C),a
        ld      a,81h
        out     (VDP_C),a
        ld      a,4                     ; first line interrupt at line 4
        ld      (nl),a
        out     (VDP_C),a
        ld      a,93h                   ; R#19
        out     (VDP_C),a
        ld      a,1                     ; R#15 = 1 : status register S#1 stays selected
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        in      a,(VDP_C)               ; clear a pending FH flag
        ld      a,12h                   ; R#0: Graphic 2 + IE1 (line interrupt)
        out     (VDP_C),a
        ld      a,80h
        out     (VDP_C),a
        ei
        ret

audio_pause:
        ld      a,(aud_on)
        or      a
        ret     z
        di
        ld      a,02h                   ; IE1 off
        out     (VDP_C),a
        ld      a,80h
        out     (VDP_C),a
        in      a,(VDP_C)
        call    psg_quiet
        ei
        ret

audio_resume:
        ld      a,(aud_on)
        or      a
        ret     z
        di
        ld      a,4
        ld      (nl),a
        out     (VDP_C),a
        ld      a,93h                   ; R#19
        out     (VDP_C),a
        in      a,(VDP_C)
        ld      a,12h                   ; IE1 on
        out     (VDP_C),a
        ld      a,80h
        out     (VDP_C),a
        ei
        ret

; volume registers 8..10 = 0
psg_quiet:
        ld      a,8
        out     (PSG_A),a
        xor     a
        out     (PSG_D),a
        ld      a,9
        out     (PSG_A),a
        xor     a
        out     (PSG_D),a
        ld      a,10
        out     (PSG_A),a
        xor     a
        out     (PSG_D),a
        ret

audio_stop:
        ld      a,(aud_on)
        or      a
        ret     z
        di
        ld      a,02h                   ; IE1 off, R#0 as before
        out     (VDP_C),a
        ld      a,80h
        out     (VDP_C),a
        in      a,(VDP_C)               ; clear FH (S#1 is selected)
        xor     a                       ; R#15 = 0 : S#0 again
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        ld      hl,old38                ; give the interrupt vector back
        ld      de,0038h
        ld      bc,3
        ldir
        call    psg_quiet
        ld      a,7
        out     (PSG_A),a
        ld      a,0B8h                  ; MSX default mixer
        out     (PSG_D),a
        ld      a,(aud_mode)
        or      a
        jr      z,asp_e
        xor     a                       ; turbo R PCM off
        out     (PCM_C),a
asp_e:  ei
        ld      a,(h2)
        ld      b,a
        ld      c,45h                   ; _CLOSE
        call    BDOS
        xor     a
        ld      (aud_on),a
        ret

; ---- interrupt handlers (line interrupt = sample clock) ----
; PSG: 2 samples averaged -> 3 volume registers
isr_psg:push    af
        push    hl
        push    de
        in      a,(VDP_C)               ; S#1: clears FH
        ld      a,(nl)
        add     a,4
        cp      LINE_END
        jr      c,ip1
        ld      a,4                     ; wrap: next interrupt = line 4 of the next frame
ip1:    ld      (nl),a
        out     (VDP_C),a
        ld      a,93h                   ; R#19 = next line
        out     (VDP_C),a
        ld      hl,(rp)
        ld      a,(hl)
        inc     hl
        res     4,h
        ld      e,a
        ld      a,(hl)
        inc     hl
        res     4,h
        ld      (rp),hl
        add     a,e
        rra                             ; average of the two samples
        ld      l,a
        ld      h,psgtA/256
        ld      e,(hl)
        inc     h
        ld      d,(hl)
        inc     h
        ld      h,(hl)                  ; H = volume C
        ld      a,8
        out     (PSG_A),a
        ld      a,e
        out     (PSG_D),a
        ld      a,9
        out     (PSG_A),a
        ld      a,d
        out     (PSG_D),a
        ld      a,10
        out     (PSG_A),a
        ld      a,h
        out     (PSG_D),a
        ld      hl,(cnt)
        inc     hl
        ld      (cnt),hl
        pop     de
        pop     hl
        pop     af
        ei
        reti

; turbo R PCM: 1 sample per interrupt (LPS = 2)
isr_pcm:push    af
        push    hl
        in      a,(VDP_C)
        ld      a,(nl)
        add     a,2
        cp      LINE_END
        jr      c,ic1
        ld      a,4
ic1:    ld      (nl),a
        out     (VDP_C),a
        ld      a,93h
        out     (VDP_C),a
        ld      hl,(rp)
        ld      a,(hl)
        inc     hl
        res     4,h
        ld      (rp),hl
        out     (PCM_D),a
        ld      hl,(cnt)
        inc     hl
        ld      (cnt),hl
        pop     hl
        pop     af
        ei
        reti

amagic: defb    "MVA1"

; ------------------------------------------------------------
; error exits
e_mem:  ld      de,m_mem
        jr      err
e_usage:ld      de,m_usage
        jr      err
e_open: ld      de,m_open
        jr      err
e_fmt:  ld      de,m_fmt
        jr      err
e_msx1: ld      de,m_msx1
        jr      err
e_dos1: ld      de,m_dos1
        jr      err
e_ufmt: ld      de,m_ufmt
        jr      err
e_gen:  ld      de,m_gen1
        ld      a,b
        cp      2
        jr      c,err
        ld      de,m_gen2
err:    ld      c,09h           ; _STROUT
        call    BDOS
        ld      b,1
        ld      c,62h           ; _TERM
        jp      BDOS

magic:  defb    "MMCSD_MV"
m_usage:defb    "X86MV file.mv2",13,10
        defb    "  SPACE: pause   ESC: quit",13,10,"$"
m_mem:  defb    "Not enough memory (needs TPA up to C000h)",13,10,"$"
m_open: defb    "Cannot open file",13,10,"$"
m_fmt:  defb    "Not an MV file",13,10,"$"
m_msx1: defb    "MSX2 or later is required",13,10,"$"
m_dos1: defb    "MSX-DOS2 or Nextor is required",13,10,"$"
m_ufmt: defb    "This MV format is not supported",13,10,"$"
m_gen1: defb    "This MV needs a V9938 VDP or later",13,10,"$"
m_gen2: defb    "This MV needs a V9958 VDP (MSX2+/turbo R) for SCREEN 10-12",13,10,"$"

; known formats: version digit, SCREEN mode, minimum VDP level
; (level: 1 = V9938, 2 = V9958).  SCREEN 10-12 (YJK) need a V9958.
fmttab: defb    '2',2,1
        defb    0

; VDP register init pairs: value, 80h+reg   (R#1 = A0h: blank, IE on)
; last 3 pairs (R#25..27) exist on V9958 only
rtab:   defb    02h,80h         ; R#0  mode: M3 (Graphic 2)
        defb    0A0h,81h        ; R#1  16K, blank, IE
        defb    06h,82h         ; R#2  name table 1800h
        defb    0FFh,83h        ; R#3  color table 2000h
        defb    03h,84h         ; R#4  pattern table 0000h
        defb    36h,85h         ; R#5  sprite attr (unused)
        defb    07h,86h         ; R#6  sprite pattern (unused)
        defb    00h,87h         ; R#7  backdrop = color 0
        defb    0Ah,88h         ; R#8  VR=1, sprites off
rtab9:  defb    00h,89h         ; R#9  192 lines (PAL bit patched)
        defb    00h,8Eh         ; R#14
        defb    00h,97h         ; R#23 vertical scroll 0
        defb    00h,99h         ; R#25 no YJK (V9958)
        defb    00h,9Ah         ; R#26
        defb    00h,9Bh         ; R#27
rcount  equ     15

dpal:   defb    00h,00h, 00h,00h, 11h,06h, 33h,07h
        defb    17h,01h, 27h,03h, 51h,01h, 27h,06h
        defb    71h,01h, 73h,03h, 61h,06h, 64h,06h
        defb    11h,04h, 65h,02h, 55h,05h, 77h,07h

; ---- PSG DAC tables, page aligned (volume A / B / C for an 8 bit level) ----
        defs    0C00h-$
psgtA:
        defb    0,1,2,2,2,3,3,5,5,6,5,6,6,5,7,6
        defb    6,7,6,8,7,8,8,8,8,7,8,7,9,9,10,9
        defb    9,9,8,9,10,10,9,10,11,11,11,11,9,9,11,11
        defb    10,11,11,11,12,12,12,10,10,11,11,12,10,12,13,12
        defb    12,13,11,11,11,13,11,12,14,13,13,14,12,14,13,11
        defb    13,14,12,14,14,15,15,13,15,14,15,14,15,12,15,13
        defb    15,12,14,11,13,12,14,15,13,15,14,13,13,14,15,15
        defb    14,14,14,15,15,14,13,15,15,13,14,14,13,15,14,12
        defb    14,15,15,13,14,14,14,14,15,15,14,15,14,15,14,14
        defb    14,15,14,15,15,15,14,15,14,14,15,15,15,15,15,15
        defb    15,15,15,15,15,13,15,14,15,14,15,15,15,15,14,15
        defb    13,15,15,14,15,15,15,14,15,15,15,15,15,14,14,15
        defb    15,14,14,15,15,15,15,15,15,15,15,14,14,15,15,15
        defb    15,15,15,15,15,15,15,15,14,14,15,15,15,15,15,15
        defb    15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15
        defb    15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15
psgtB:
        defb    0,0,0,1,1,3,2,2,2,2,4,3,4,5,1,5
        defb    5,4,6,4,6,5,5,5,6,7,7,7,4,5,0,6
        defb    6,5,8,6,4,5,8,6,2,2,3,4,8,9,5,5
        defb    8,6,7,7,2,4,4,9,8,7,8,5,10,6,4,6
        defb    8,5,9,8,9,5,10,9,0,6,8,2,9,3,8,11
        defb    8,6,10,6,7,0,1,8,2,7,3,7,5,10,6,9
        defb    6,12,8,11,10,10,10,8,11,8,9,12,12,9,9,8
        defb    11,11,11,10,10,9,13,9,10,12,11,12,13,11,12,12
        defb    12,10,9,13,10,13,13,12,12,12,13,12,11,12,13,12
        defb    14,10,14,13,12,13,14,13,14,13,11,13,12,14,13,14
        defb    14,14,14,12,14,13,13,14,14,12,15,15,15,13,14,15
        defb    13,15,15,13,14,15,12,14,15,15,14,14,14,13,13,13
        defb    13,14,14,14,14,14,15,15,15,13,13,14,14,14,14,15
        defb    15,15,15,15,14,14,14,14,14,14,15,15,15,15,15,15
        defb    15,15,15,15,15,14,14,14,14,14,14,14,15,15,15,15
        defb    15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15
psgtC:
        defb    0,0,0,0,1,0,2,0,1,0,1,1,1,3,1,3
        defb    4,2,4,1,1,1,3,4,3,2,0,4,2,1,0,1
        defb    3,5,5,5,3,2,1,2,0,1,1,1,6,0,3,4
        defb    4,4,0,1,2,1,2,3,7,6,5,5,0,5,0,6
        defb    1,1,5,8,6,5,2,0,0,6,1,1,5,3,5,3
        defb    6,2,4,4,0,0,0,8,1,5,3,6,2,8,2,8
        defb    4,0,7,9,7,9,0,4,6,5,7,0,1,8,3,7
        defb    2,3,4,0,1,9,1,7,5,8,7,3,6,2,5,10
        defb    6,8,9,8,10,3,4,8,3,4,6,5,10,6,7,9
        defb    0,10,2,4,8,5,5,6,6,9,10,7,9,0,8,2
        defb    3,4,5,10,6,12,9,9,7,12,0,1,2,10,10,5
        defb    13,6,6,12,9,7,12,11,8,8,10,10,10,13,13,12
        defb    12,12,12,11,11,11,10,10,10,13,13,13,13,12,12,11
        defb    11,11,11,11,13,13,13,13,14,14,12,12,12,12,12,12
        defb    13,13,13,13,13,14,14,14,14,14,14,14,14,14,14,14
        defb    14,14,14,14,14,14,14,14,14,15,15,15,15,15,15,15

; ---- variables ----
sp0:    defw    0
fname:  defw    0
handle: defb    0
nframes:defw    0
fpos:   defw    0
cur:    defw    0FFFFh
t0:     defw    0
pstart: defw    0
paused: defb    0
spcprev:defb    0
pal:    defb    0
gen:    defb    0
vdplv:  defb    0
smode:  defb    0
first:  defb    0
dbg_shown:defw  0
dbg_last: defw  0
r1on:   defb    0E0h
aud_on: defb    0
aud_mode:defb   0
aud_k:  defb    2
aud_eof:defb    0
aud_spf:defw    0
h2:     defb    0
rp:     defw    RING
wr_ptr: defw    RING
cnt:    defw    0
lastcnt:defw    0
rem:    defw    0
aidx:   defw    0
nl:     defb    0
old38:  defb    0,0,0
ahdr:   defs    16
mvaname:defs    132
prog_end:
