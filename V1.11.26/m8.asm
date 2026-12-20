; ============================================================
;  m8.asm - X86MV module for MV8 (SCREEN 8, 256x192, 256 colours GGGRRRBB).  V1.6.0
;  File X86MV8.OVL, assembled to run at 5000h (the shift-table area: the tables are rebuilt when the list comes back).
;  x86mv.asm (m8_load) reads it next to X86MV.COM and jumps here; BUF still holds the file header, the movie handle is open.
;  Frame = 54272 bytes: picture 49152 | palette 32 (unused) | sound count N (1 byte) | N*32 bytes MP3 piece.  k = header byte 20h
;  (frame = k/15 s).  The picture is read in 4 pieces of 12288 bytes (BUF 8000h-AFFFh; the font behind BUF+3200h is not touched, B200h+)
;  and written to the page that is not on screen; the page is switched in the vertical retrace (R#2).
;  Sound: the X86 Multimedia cartridge (ports 2Ch-2Fh, like the MV2 player) gets the MP3 pieces at 150/k frames per 10 s.
;  No overlay in this version (V1.6.0): keys only.
; ============================================================
        org     5000h
        include "carttest.inc"
        include "m8syms.inc"
        include "stampm.inc"            ; V1.11.21: BSTAMP of the module (build.py: the same value as the main program's)

BDOS    equ     0005h
BUF     equ     8000h
RING    equ     4000h
VDP_D   equ     98h
VDP_C   equ     99h
PPI_A   equ     0A9h
PPI_C   equ     0AAh
JIFFY   equ     0FC9Eh
RG9SAV  equ     0FFE8h
LEADMAX equ     16
CLEAD   equ     8
CHUNK   equ     3000h           ; 12288 bytes per read (4 per picture)
fontc   equ     BUF+3200h       ; the 6x8 glyphs of the main program (96 x 8 bytes), used by the overlay
BGC     equ     02h             ; overlay colours (GGGRRRBB): bar, text, progress, track
FGC     equ     0FFh
ACC     equ     5Dh
DIMC    equ     25h

m8_entry:
        ld      hl,m8_ptab              ; the format letter (header byte 11h) -> its parameter block
        ld      a,(BUF+11h)
        ld      c,a
pt_l:   ld      a,(hl)
        or      a
        jp      z,e_ufmt                ; not a format this player knows
        cp      c
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        jr      nz,pt_l
        ex      de,hl
        ld      de,m8_par
        ld      bc,m8_parn
        ldir
        call    m8_cvtab                ; V1.11.22: the dot table of the bars for this format
        ld      a,(m8_lvl)              ; SCREEN 10-12 need a V9958
        ld      b,a
        ld      a,(vdplv)
        cp      b
        jp      c,e_gen
m8_f1:  ld a,(BUF+20h)             ; k: frame = k/15 s (0 = 3)
        or      a
        jr      nz,m8_k1
        ld      a,3
m8_k1:  cp      5
        jp      nc,e_fmt
        ld      (m8_k),a
        dec     a
        ld      e,a
        ld      d,0
        ld      hl,m8_sktab             ; seek step (frames for 5 s)
        add     hl,de
        ld      a,(hl)
        ld      (m8_sk),a
        ld      hl,m8_rtab2
        add     hl,de
        ld      a,(hl)
        ld      (m8_rate),a             ; cartridge rate (frames per 10 s)
        ld      hl,m8_hitab             ; overlay hides after 3 s
        add     hl,de
        ld      a,(hl)
        ld      (m8_hide),a
        ld      a,(BUF+21h)             ; lines: 0 = 192
        or      a
        jr      z,m8_l1
        cp      192
        jp      nz,e_fmt
m8_l1:  ld      hl,(nframes)
        ld      a,h
        or      l
        jp      z,e_fmt
        ld      a,(m8_vbit)             ; SCREEN 8 needs 128 KB of VRAM (bit 3 of the machine mask), SCREEN 5 bit 0
        ld      b,a
        ld      a,(vmask)
        and     b
        ld      de,m8_nov
        jp      z,err
        call    cart_detect             ; sound: the cartridge, else silent
        jr      c,m8_ns
        ld      a,1
        ld      (cart_on),a
        jr      m8_s1
m8_ns:  xor     a
        ld      (cart_on),a
        call    msg_nosnd
m8_s1:  call    m8_vdp
        ld      hl,0
        ld      (m8_fpos),hl
        ld      hl,0FFFFh
        ld      (cur),hl
        ld      hl,(JIFFY)
        ld      (t0),hl
        call    m8_cstart
        jp      m8_loop

; ---- VDP: SCREEN 8, display blank until the first picture is on page 1 and switched in ----
m8_vdp: ld      a,(m8_r0)
        ld      (m8_rtab),a
        ld      a,(m8_r25)
        ld      (m8_r25t),a
        xor     a
        ld      (m8_vcur),a
        inc     a
        ld      (m8_first),a
        ld      a,(RG9SAV)
        and     02h
        ld      (pal),a
        ld      (m8_r9),a
        di
        ld      hl,m8_rtab
        ld      a,(vdplv)
        cp      2
        ld      b,m8_rn-3               ; V9938: no R#25..27
        jr      c,mv1
        ld      b,m8_rn
mv1:    ld      a,(hl)
        out     (VDP_C),a
        inc     hl
        ld      a,(hl)
        out     (VDP_C),a
        inc     hl
        djnz    mv1
        ei
        ret
m8_rtab:defb    0Eh,80h         ; R#0  M5 M4 M3 = Graphic 7 (MV5: Graphic 4 = 06h, patched)
        defb    0A0h,81h        ; R#1  blank, IE
        defb    1Fh,82h         ; R#2  page 0
        defb    00h,87h         ; R#7  backdrop
        defb    0Ah,88h         ; R#8  VR=1, sprites off
m8_r9:  defb    00h,89h         ; R#9  192 lines (PAL bit patched)
        defb    00h,8Eh         ; R#14
        defb    00h,97h         ; R#23
m8_r25t:defb    00h,99h         ; R#25: YJK on for SCREEN 10-12 (V9958; patched)
        defb    00h,9Ah         ; R#26
        defb    00h,9Bh         ; R#27
m8_rn   equ     11

; leave: back to the SCREEN 2 tile mode the list uses, then the common exit of x86mv.asm
m8_done:call    vdp_init
        jp      done

; ---- main loop (like mloop of x86mv.asm) ----
m8_loop:
        call    m8_keys
        ld      a,(redraw)
        or      a
        call    nz,m8_redraw
        ld      a,(paused)
        or      a
        jr      z,m8_run
        halt
        jr      m8_loop
m8_run: ld      a,(cart_on)
        or      a
        jr      z,m8_jc
        ld      a,(cart_tail)
        or      a
        jr      nz,m8_jc                ; sound is over: the JIFFY clock finishes the last frames
        call    m8_crefill
        call    c_pos                   ; HL = frame being heard (cartridge clock, frames of k/15 s)
        call    m8_watch
        jr      m8_got
m8_jc:  ld      hl,(JIFFY)
        ld      de,(t0)
        or      a
        sbc     hl,de                   ; HL = ticks since start
        call    m8_t2f
        jp      c,m8_end
m8_got: ld      b,h
        ld      c,l                     ; BC = frame due now
        ld      a,(ui_vis)              ; overlay: hide after 3 s without a key
        or      a
        jr      z,gi_ok
        ld      h,b
        ld      l,c
        ld      de,(ui_last)
        or      a
        sbc     hl,de
        jr      nc,gi_a
        ld      (ui_last),bc            ; time went backwards (seek): restart the timer
        jr      gi_ok
gi_a:   ld      a,(m8_hide)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jr      c,gi_ok
        xor     a
        ld      (ui_vis),a
gi_ok:
        ld      hl,(nframes)
        or      a
        sbc     hl,bc
        jp      z,m8_end
        jp      c,m8_end
        ld      a,(lead)                ; the picture appears about `lead` frames after this decision
        or      a
        jr      z,gl_n
        ld      e,a
        ld      d,0
        ld      h,b
        ld      l,c
        add     hl,de
        ex      de,hl
        ld      hl,(nframes)
        dec     hl
        or      a
        sbc     hl,de
        jr      nc,gl_c
        ld      de,(nframes)
        dec     de
gl_c:   ld      b,d
        ld      c,e
gl_n:   ld      hl,(cur)
        or      a
        sbc     hl,bc
        jr      z,m8_wait               ; already shown
        jr      c,gl_s                  ; a newer frame is due
        ld      a,h
        or      a
        jr      nz,gl_s
        ld      a,l
        cp      LEADMAX+1
        jr      c,m8_wait               ; the lead shrank: keep the picture
gl_s:   ld      (cur),bc
        ld      hl,(JIFFY)
        ld      (m8_ft0),hl
        call    m8_show
        jp      c,m8_done
        call    m8_lead
        jp      m8_loop
m8_wait:halt
        jp      m8_loop

; the end of the movie: repeat setting (like `ended`)
m8_end: ld      a,(rep)
        or      a
        jp      z,m8_done
        cp      2
        jr      nz,me_one
        ld      a,(br_on)
        or      a
        jr      z,me_one
        call    br_nextfile
        jr      c,me_one
        ld      sp,(sp0)
        call    stop_play
        jp      playfile
me_one: ld      hl,0
        call    m8_seek
        jp      m8_loop

; ---- HL = ticks -> HL = movie frame (carry = overflow) ----
m8_t2f: ld      a,(pal)
        or      a
        jr      nz,t2_p
        srl     h                       ; 60 Hz: frame = ticks / (4k)
        rr      l
        srl     h
        rr      l
        ld      a,(m8_k)
        cp      1
        ret     z
        ld      e,a
        ld      d,0
        call    div16
        or      a
        ret
t2_p:   ld      d,h                     ; 50 Hz: frame = ticks * 3 / (10k)
        ld      e,l
        add     hl,hl
        ret     c
        add     hl,de
        ret     c
        call    m8_dk10
        call    div16
        or      a
        ret
; DE = 10 * k
m8_dk10:ld      a,(m8_k)
        ld      e,a
        add     a,a
        add     a,a
        add     a,e                     ; 5k
        add     a,a                     ; 10k
        ld      e,a
        ld      d,0
        ret
; HL = frame -> HL = ticks since t0 (60 Hz: 4k per frame; 50 Hz: 10k/3)
m8_f2t: ld      a,(m8_k)
        ld      b,a
        ld      d,h
        ld      e,l
        dec     b
        jr      z,f2_1
f2_l:   add     hl,de
        djnz    f2_l
f2_1:   ld      a,(pal)
        or      a
        jr      nz,f2_p
        add     hl,hl
        add     hl,hl
        ret
f2_p:   ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl                   ; x10
        ld      de,3
        jp      div16

; ---- lead: how many movie frames the last picture took (reading + drawing), smoothed ----
m8_lead:ld      hl,(JIFFY)
        ld      de,(m8_ft0)
        or      a
        sbc     hl,de
        ld      a,h
        or      a
        jr      z,ld_1
        ld      l,255
ld_1:   ld      a,(m8_lt)
        ld      e,a
        ld      d,0
        ld      h,0
        add     hl,de
        add     hl,de
        add     hl,de
        ld      de,2
        add     hl,de
        srl     h
        rr      l
        srl     h
        rr      l                       ; (3 * old + new + 2) / 4
        ld      a,l
        ld      (m8_lt),a
        ld      h,0
        ld      a,(pal)
        or      a
        jr      nz,ld_5
        ld      a,(m8_k)                ; 60 Hz: (ticks + 2k) / 4k
        add     a,a
        ld      e,a
        ld      d,0
        add     hl,de
        ld      a,(m8_k)
        add     a,a
        add     a,a
        ld      e,a
        jr      ld_d
ld_5:   ld      d,h                     ; 50 Hz: (ticks * 3 + 5k) / 10k
        ld      e,l
        add     hl,hl
        add     hl,de
        ld      a,(m8_k)
        ld      c,a
        add     a,a
        add     a,a
        add     a,c
        ld      e,a
        ld      d,0
        add     hl,de
        call    m8_dk10
        jr      ld_e
ld_d:   ld      d,0
ld_e:   call    div16
        ld      a,l
        cp      LEADMAX+1
        jr      c,ld_s
        ld      a,LEADMAX
ld_s:   ld      (lead),a
        ret

; ---- show frame BC: read the 4 picture pieces into the page that is not on screen, then switch pages.  carry = read error ----
m8_show:push    bc                      ; BC = the frame: ui_draw and the converter use every register
        call    m8_uidraw               ; V1.11.22: the bars of this moment into OVB (BUF is free before the first piece)
        pop     bc
        ld      hl,(m8_fpos)
        or      a
        sbc     hl,bc
        jr      z,sh_r
        call    m8_fseek
        ret     c
sh_r:   ld      a,(m8_vcur)
        xor     1
        ld      (m8_vhid),a
        xor     a
        ld      (m8_ci),a
sh_l:   ld      a,(handle)
        ld      b,a
        ld      de,BUF
        ld      hl,CHUNK
        ld      c,48h                   ; _READ
        call    BDOS
        or      a
        jp      nz,sh_e
        ld      de,CHUNK
        or      a
        sbc     hl,de
        jp      nz,sh_e
        ld      a,(m8_vhid)             ; VRAM address: page * page size + piece * 3000h (R#14 = page * pm + ...)
        or      a
        jr      z,sh_p0
        ld      a,(m8_pm)
sh_p0:  ld      hl,m8_ctab
        ld      e,a
        ld      a,(m8_ci)
        add     a,a
        ld      c,a
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        add     a,e                     ; R#14
        inc     hl
        ld      e,(hl)                  ; bits 8..13 of the address
        di
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        xor     a
        out     (VDP_C),a
        ld      a,e
        or      40h
        out     (VDP_C),a
        ei
        ld      hl,BUF
        ld      c,VDP_D
        ld      d,CHUNK/256
sh_o:   ld      b,0
        otir
        dec     d
        jr      nz,sh_o
        ld      a,(m8_ci)
        inc     a
        ld      (m8_ci),a
        ld      hl,m8_nch
        cp      (hl)
        jr      c,sh_l
        call    m8_ovput                ; V1.11.22: the bars (kept in the VRAM) over the finished picture of the page that is not on screen
        ld      a,(m8_hp)               ; MV5 / MV6 / MV7: the palette follows the picture
        or      a
        jr      z,sh_sk
        ld      a,(handle)
        ld      b,a
        ld      de,m8_pal
        ld      hl,32
        ld      c,48h                   ; _READ
        call    BDOS
        or      a
        jr      nz,sh_e
sh_sk:  ld      a,(handle)              ; step over the rest (the sound count and the MP3 piece)
        ld      b,a
        ld      a,1
        ld      de,0
        ld      hl,(m8_skip)
        ld      c,4Ah                   ; _SEEK from the current position
        call    BDOS
        ld      hl,(m8_fpos)
        inc     hl
        ld      (m8_fpos),hl
        call    m8_flip
        or      a
        ret
sh_e:   scf
        ret
m8_ctab:defb    0,00h, 0,30h, 1,20h, 2,10h      ; R#14 add, address bits 8..13 (piece * 3000h)

; switch the pages in the vertical retrace
m8_flip:ld      de,40000
fl_l:   di
        ld      a,2
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        in      a,(VDP_C)
        ld      c,a
        xor     a
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        ei
        bit     6,c
        jr      nz,fl_go
        dec     de
        ld      a,d
        or      e
        jr      nz,fl_l
fl_go:  ld      a,(m8_vhid)
        rrca
        rrca
        rrca                            ; page 1 = 20h
        or      1Fh
        ld      b,a
        di
        ld      a,(m8_hp)
        or      a
        jr      z,fl_np
        xor     a                       ; MV5: the palette of the new picture, together with the page switch
        out     (VDP_C),a
        ld      a,90h
        out     (VDP_C),a
        ld      hl,m8_pal
        push    bc
        ld      c,9Ah
        ld      b,32
        otir
        pop     bc
fl_np:  ld      a,b
        out     (VDP_C),a
        ld      a,82h
        out     (VDP_C),a
        ld      a,(m8_first)
        or      a
        jr      z,fl_n
        xor     a
        ld      (m8_first),a
        ld      a,0E0h                  ; display on
        out     (VDP_C),a
        ld      a,81h
        out     (VDP_C),a
fl_n:   ei
        ld      a,(m8_vhid)
        ld      (m8_vcur),a
        ret

; redraw the held frame (paused, after a seek)
m8_redraw:
        xor     a
        ld      (redraw),a
        ld      hl,(cur)
        ld      a,h
        and     l
        inc     a
        ret     z
        ld      b,h
        ld      c,l
        call    m8_show
        ret     nc
        jp      m8_done

; ---- file offsets ----
; BC = frame -> DE:HL = 16384 + frame * 54272
m8_off: ld      hl,16                   ; (offset / 1024) = frame * 53 + 16
        ld      d,0
        ld      a,(m8_kb)
mo_m:   add     hl,bc
        jr      nc,mo_n
        inc     d
mo_n:   dec     a
        jr      nz,mo_m
        sla     l                       ; x1024 = x4 then one byte up
        rl      h
        rl      d
        sla     l
        rl      h
        rl      d
        ld      e,h
        ld      h,l
        ld      l,0
        ret
; seek the movie handle to frame BC.  carry = error
m8_fseek:
        push    bc
        call    m8_off
        ld      a,(handle)
        ld      b,a
        xor     a
        ld      c,4Ah                   ; _SEEK
        call    BDOS
        pop     bc
        or      a
        jr      nz,fs_e
        ld      (m8_fpos),bc
        ret
fs_e:   scf
        ret
; seek the sound handle to the count byte of frame BC (frame offset + C200h).  carry = error
m8_cseek:
        call    m8_off
        ld      bc,(m8_sndofs)
        add     hl,bc
        jr      nc,cs_1
        inc     de
cs_1:   ld      a,(h2)
        ld      b,a
        xor     a
        ld      c,4Ah
        call    BDOS
        or      a
        ret     z
        scf
        ret

; ---- sound (X86 Multimedia cartridge) ----
m8_cstart:
        ld      a,(cart_on)
        or      a
        ret     z
        ld      de,(fname)              ; second handle on the same file, for the sound pieces
        ld      a,01h
        ld      c,43h                   ; _OPEN
        call    BDOS
        or      a
        jr      z,cst_ok
        xor     a
        ld      (cart_on),a
        ret
cst_ok: ld      a,b
        ld      (h2),a
        ld      a,(m8_rate)
        ld      l,a
        ld      h,0
        ld      a,5                     ; rate: frames per 10 s
        call    c_cmd
        ld      hl,0
        ld      (c_next),hl
        ld      a,1                     ; OPEN, first data frame = 0
        call    c_cmd
        call    m8_crefill
        ld      hl,0
        ld      a,2                     ; PLAY
        jp      c_cmd

; send MP3 pieces up to (position + CLEAD)
m8_crefill:
        ld      a,(cart_on)
        or      a
        ret     z
cr_l:   call    c_status
        and     02h
        ret     z                       ; FIFO has no room
        call    c_pos
        ld      de,CLEAD
        add     hl,de
        ex      de,hl
        ld      hl,(c_next)
        or      a
        sbc     hl,de
        ret     nc                      ; far enough ahead
        ld      hl,(nframes)
        ld      de,(c_next)
        or      a
        sbc     hl,de
        jr      z,cr_eof
        jr      c,cr_eof
        call    m8_piece
        jr      c,cr_eof
        ld      hl,(c_next)
        inc     hl
        ld      (c_next),hl
        jr      cr_l
cr_eof: ld      a,1
        ld      (c_eof),a
        ret

; the MP3 piece of frame c_next -> cartridge.  carry = error / end of file
m8_piece:
        ld      bc,(c_next)
        call    m8_cseek
        ret     c
        ld      a,(h2)
        ld      b,a
        ld      de,RING
        ld      hl,1
        ld      c,48h                   ; _READ: the count byte
        call    BDOS
        or      a
        jr      nz,mp_err
        ld      a,(RING)
        or      a
        ret     z                       ; silent frame
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; N * 32
        ld      (m8_rem),hl
mp_lp:  ld      hl,(m8_rem)
        ld      a,h
        or      l
        ret     z
        ld      de,1000h                ; RING holds 4096 bytes: longer pieces go in parts
        or      a
        sbc     hl,de
        jr      c,mp_f
        ld      (m8_rem),hl
        ld      hl,1000h
        jr      mp_g
mp_f:   add     hl,de
        push    hl
        ld      hl,0
        ld      (m8_rem),hl
        pop     hl
mp_g:   push    hl
        ld      a,(h2)
        ld      b,a
        ld      de,RING
        ld      c,48h
        call    BDOS
        pop     de
        or      a
        jr      nz,mp_err
        ld      hl,RING
        call    c_send
        jr      mp_lp
mp_err: scf
        ret

; the cartridge clock stops when its sound runs out: when everything has been sent and the position has not moved for ~0.5 s,
; go on with the JIFFY clock (cart_watch of x86mv.asm).  HL = position
m8_watch:
        ld      de,(c_wpos)
        or      a
        sbc     hl,de
        add     hl,de
        jr      nz,cw_mv
        ld      a,(c_eof)
        or      a
        jr      nz,cw_t
        push    hl
        ld      de,CLEAD
        add     hl,de
        ex      de,hl
        ld      hl,(c_next)
        or      a
        sbc     hl,de
        pop     hl
        ret     c
cw_t:   push    hl
        ld      hl,(JIFFY)
        ld      de,(c_wtick)
        or      a
        sbc     hl,de
        ld      de,30
        or      a
        sbc     hl,de
        pop     hl
        ret     c
        ld      (m8_pos),hl
        ld      a,1
        ld      (cart_tail),a
        call    m8_stj                  ; t0 = JIFFY - ticks(position)
        ld      hl,(m8_pos)
        ret
cw_mv:  ld      (c_wpos),hl
        ld      de,(JIFFY)
        ld      (c_wtick),de
        ret
; t0 = JIFFY (or the pause time) - ticks(frame m8_pos)
m8_stj: ld      hl,(m8_pos)
        call    m8_f2t
        ex      de,hl
        ld      hl,(JIFFY)
        ld      a,(paused)
        or      a
        jr      z,sj_s
        ld      hl,(pstart)
sj_s:   or      a
        sbc     hl,de
        ld      (t0),hl
        ret

; ---- seek: HL = target frame ----
m8_seek:ld      (tgt),hl
        ld      (m8_pos),hl
        ld      a,(cart_on)
        or      a
        jr      z,sk_j
        ld      de,2                    ; start 2 frames early so the MP3 decoder is in sync at the target
        or      a
        sbc     hl,de
        jr      nc,sk_1
        ld      hl,0
sk_1:   ld      (c_next),hl
        xor     a
        ld      (c_eof),a
        ld      (cart_tail),a
        ld      (c_wpos+1),a
        dec     a
        ld      (c_wpos),a
        ld      a,1
        call    c_cmd                   ; OPEN with the new first frame (HL)
        call    m8_crefill
        ld      a,(paused)
        or      a
        jr      nz,sk_c
        ld      hl,0
        ld      a,2
        call    c_cmd
        jr      sk_c
sk_j:   call    m8_stj
sk_c:   ld      a,(paused)
        or      a
        jr      z,sk_run
        ld      hl,(tgt)
        ld      (cur),hl
        ld      a,1
        ld      (redraw),a
        ret
sk_run: ld      hl,0FFFFh
        ld      (cur),hl
        ret

; ---- keys (like `keys` of ui.inc): ESC quit, SPACE pause, LEFT/RIGHT seek 5 s, UP/DOWN volume, M mute ----
m8_keys:di
        in      a,(PPI_C)
        and     0F0h
        or      07h
        out     (PPI_C),a
        in      a,(PPI_A)
        ld      d,a                     ; row 7: bit 2 = ESC
        in      a,(PPI_C)
        and     0F0h
        or      08h
        out     (PPI_C),a
        in      a,(PPI_A)
        ld      e,a                     ; row 8: SPACE b0, LEFT b4, UP b5, DOWN b6, RIGHT b7
        in      a,(PPI_C)
        and     0F0h
        or      04h
        out     (PPI_C),a
        in      a,(PPI_A)
        ld      c,a                     ; row 4: M = bit 2
        ei
        bit     2,d
        jp      z,m8_done
        ld      a,e
        cpl
        ld      b,a
        ld      a,c
        cpl
        and     04h
        ld      c,a
        ld      a,(kprev8)
        cpl
        and     b
        ld      d,a                     ; D = new presses (row 8)
        ld      a,b
        ld      (kprev8),a
        ld      a,(kprev4)
        cpl
        and     c
        ld      e,a                     ; E = new press of M
        ld      a,c
        ld      (kprev4),a
        ld      a,b                     ; auto repeat for UP/DOWN only
        and     60h
        jr      z,kh0
        ld      a,(khold)
        inc     a
        ld      (khold),a
        ld      c,3
        ld      a,(paused)
        or      a
        jr      z,kh1
        ld      c,12
kh1:    ld      a,(khold)
        cp      c
        jr      c,kh3
        ld      a,c
        ld      a,(paused)
        or      a
        ld      a,c
        jr      z,kh4
        sub     6
        jr      kh5
kh4:    dec     a
kh5:    ld      (khold),a
        ld      a,b
        and     60h
        or      d
        ld      d,a
        jr      kh3
kh0:    xor     a
        ld      (khold),a
kh3:    ld      a,d
        or      e
        ret     z
        ld      a,1                     ; a key: show the overlay
        ld      (ui_vis),a
        ld      hl,(cur)
        ld      (ui_last),hl
        ld      a,d
        ld      (kd),a
        ld      a,e
        ld      (ke),a
        ld      a,(kd)
        bit     0,a
        call    nz,m8_space
        ld      a,(kd)
        bit     4,a
        call    nz,m8_left
        ld      a,(kd)
        bit     7,a
        call    nz,m8_right
        ld      a,(kd)
        bit     5,a
        call    nz,key_up
        ld      a,(kd)
        bit     6,a
        call    nz,key_down
        ld      a,(ke)
        bit     2,a
        call    nz,key_mute
        ld      a,(paused)
        or      a
        ret     z
        ld      a,1
        ld      (redraw),a
        ret

m8_space:
        ld      a,(paused)
        xor     1
        ld      (paused),a
        jr      z,sp_res
        ld      a,(cart_on)
        or      a
        jr      z,sp_np
        ld      hl,0
        ld      a,3                     ; PAUSE
        call    c_cmd
sp_np:  ld      hl,(JIFFY)
        ld      (pstart),hl
        ret
sp_res: ld      a,(cart_on)
        or      a
        jr      z,sp_nr
        ld      hl,0
        ld      a,2                     ; PLAY
        call    c_cmd
sp_nr:  ld      hl,(JIFFY)
        ld      de,(pstart)
        or      a
        sbc     hl,de
        ld      de,(t0)
        add     hl,de
        ld      (t0),hl
        ret

m8_left:ld      hl,(cur)
        ld      a,h
        and     l
        inc     a
        ret     z
        ld      a,(m8_sk)
        ld      e,a
        ld      d,0
        or      a
        sbc     hl,de
        jr      nc,kl1
        ld      hl,0
kl1:    jp      m8_seek

m8_right:
        ld      hl,(cur)
        ld      a,h
        and     l
        inc     a
        ret     z
        ld      a,(m8_sk)
        ld      e,a
        ld      d,0
        add     hl,de
        ld      de,(nframes)
        dec     de
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,kr1
        ex      de,hl                   ; clamp to the last frame
kr1:    jp      m8_seek


; ============================================================
;  overlay (V1.11.22): the same bars as MV2 / MP4.  Once per frame (m8_uidraw, before the first piece is read: BUF is free then) the main
;  program's ui_draw renders the 8 tile rows of the bars (3 above, 5 below) into the cache OVB (2 KB patterns, then 2 KB colours).
;  m8_ov turns the tiles of the piece that holds a bar into dots of this format; one lit/dark colour per tile line.
;  The shapes are those of ui_draw (icons, progress cells, volume bars, time); the colours are the format's own (cbg dark, cfg lit).
; ============================================================
VC_P4   equ     700Eh                   ; the SCREEN the badge names (browser.inc)
OVB     equ     0C000h                  ; overlay cache of the main program (2 KB patterns, 2 KB colours)
m8_cvt  equ     5F00h                   ; 16 bytes in the image: comb*2 (o0, o1) for 8-bit formats, comb*4 + dot pair for MV5 / MV6 (page aligned: no carry)

; the tile table of this format (once, behind the parameter copy): comb = (foreground lit) * 2 + (background lit)
m8_cvtab:
        ld      hl,m8_cvt
        ld      c,0
cvt_c:  ld      a,(m8_nib)
        or      a
        jr      nz,cvt_n
        ld      a,(m8_cbg)              ; o0 = what a dot with bit 0 becomes, o1 = bit 1
        bit     0,c
        jr      z,cvt_a
        ld      a,(m8_cfg)
cvt_a:  ld      (hl),a
        inc     hl
        ld      a,(m8_cbg)
        bit     1,c
        jr      z,cvt_b
        ld      a,(m8_cfg)
cvt_b:  ld      (hl),a
        inc     hl
        jr      cvt_nx
cvt_n:  ld      b,0                     ; B = the dot pair (bit 1 = first dot, bit 0 = second): its byte
cvt_i:  xor     a
        bit     1,b
        jr      nz,cvt_a1
        bit     0,c
        jr      cvt_a2
cvt_a1: bit     1,c
cvt_a2: jr      z,cvt_b0
        ld      a,(m8_fh)
cvt_b0: ld      e,a
        bit     0,b
        jr      nz,cvt_b1
        bit     0,c
        jr      cvt_b2
cvt_b1: bit     1,c
cvt_b2: ld      a,e
        jr      z,cvt_st
        ld      d,a
        ld      a,(m8_fl)
        or      d
cvt_st: ld      (hl),a
        inc     hl
        inc     b
        ld      a,b
        cp      4
        jr      c,cvt_i
cvt_nx: inc     c
        ld      a,c
        cp      4
        jr      c,cvt_c
        ret

; once per frame: let ui_draw render the bars into OVB (ov_on = 0: hidden).  It names the SCREEN of this file in its badge (vmode, VC_P4) and draws the
; plain 8.3 title (br_on = 0: no long name from the cartridge).
m8_uidraw:
        ld      a,(ov_ok)
        or      a
        jr      nz,ud_1
        ld      (ov_on),a
        ret
ud_1:   ld      a,(vmode)
        push    af
        ld      a,(VC_P4)
        push    af
        ld      a,(br_on)
        push    af
        ld      a,(m8_fmt)              ; format letter -> SCREEN: 5 6 7 8, A B C = 10 11 12
        cp      'A'
        jr      c,ud_2
        sub     'A'-10-'0'
ud_2:   sub     '0'
        ld      (VC_P4),a
        ld      a,1
        ld      (vmode),a
        xor     a
        ld      (br_on),a
        call    ui_draw
        pop     af
        ld      (br_on),a
        pop     af
        ld      (VC_P4),a
        pop     af
        ld      (vmode),a
        ld      a,(ov_on)
        or      a
        ret     z
        ld      hl,ov_sg                ; the bars changed (second, progress cell, volume, pause): convert them again into the VRAM cache
        ld      de,m8_osg
        ld      b,8
us_c:   ld      a,(de)
        cp      (hl)
        jr      nz,us_n
        inc     hl
        inc     de
        djnz    us_c
        ret
us_n:   ld      hl,ov_sg
        ld      de,m8_osg
        ld      bc,8
        ldir
        jp      m8_ocache

; ---- the converted bars live in the VRAM: lines 192-255 of page 0 (24 lines of the title bar, then 40 of the bottom bar), a corner no picture uses.
;      m8_ocache brings them up to date (when the bars changed): only the tile lines that differ from the last time are converted and written there.
;      The last tiles (4 KB, as in OVB) are kept in the free corner of page 1 (its last 4 KB).  m8_ovput copies the bars over the new picture with
;      two VDP HMMM commands (no CPU work) ----
m8_ocache:
        ld      a,(m8_all)
        or      a
        jr      nz,oc_nr
        ld      a,(m8_pm)               ; the old tiles from the VRAM into BUF (BUF is free here)
        add     a,a
        dec     a
        call    oc_setr
        ld      hl,BUF
        ld      c,VDP_D
        ld      d,16
oc_rd:  ld      b,0
        inir
        dec     d
        jr      nz,oc_rd
oc_nr:  ld      a,(m8_nib)              ; R#14 of the cache: 0C000h (256 bytes a line) -> 3, 6000h (128 bytes a line) -> 1
        or      a
        ld      a,3
        jr      z,oc_c
        ld      a,1
oc_c:   di
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        ei
        ld      de,OVB
        ld      (m8_cvs0),de
        xor     a
        ld      (m8_cvl),a
        ld      a,8
        ld      (m8_cvr),a
ov_row: ld      a,8
        ld      (m8_cvy),a
ov_line:ld      hl,(m8_cvs0)
        ld      (m8_cvs),hl
        xor     a
        ld      (m8_cvc),a
ov_col: ld      hl,(m8_cvs)             ; new pattern byte B, colour byte C (the colours lie 800h behind the patterns)
        ld      b,(hl)
        set     3,h
        ld      c,(hl)
        ld      a,(m8_all)
        or      a
        jr      nz,ov_dirty
        ld      a,h                     ; the same tile line as last time (BUF = OVB - 4000h)?
        sub     40h
        ld      h,a
        ld      a,(hl)
        cp      c
        jr      nz,ov_dirty
        res     3,h
        ld      a,(hl)
        cp      b
        jp      z,ov_nx
ov_dirty:
        ld      a,(m8_nib)              ; address in the cache: line cl, tile c
        or      a
        ld      a,(m8_cvc)
        jr      nz,ov_a1
        add     a,a
        add     a,a
        add     a,a
        ld      d,a                     ; A7..A0 = c * 8
        ld      a,(m8_cvl)
        or      40h
        ld      e,a                     ; write + A13..A8 = cl
        jr      ov_a2
ov_a1:  add     a,a
        add     a,a
        ld      d,a                     ; c * 4
        ld      a,(m8_cvl)
        srl     a                       ; carry = odd line = the second half of the 256 bytes
        ld      e,a
        jr      nc,ov_a3
        ld      a,d
        add     a,128
        ld      d,a
ov_a3:  ld      a,e
        or      60h
        ld      e,a
ov_a2:  di
        ld      a,d
        out     (VDP_C),a
        ld      a,e
        out     (VDP_C),a
        ei
        ld      a,c                     ; comb = (foreground nibble <> 0) * 2 + (background nibble <> 0)
        cp      10h
        ccf
        sbc     a,a
        and     2
        ld      d,a
        ld      a,c
        and     0Fh
        add     a,0FFh
        sbc     a,a
        and     1
        or      d
        ld      c,a
        ld      h,high m8_cvt
        ld      a,(m8_nib)
        or      a
        jr      nz,ov_pr
        ld      a,c                     ; ---- one byte per dot: H = what bit 0 becomes, L = bit 1
        add     a,a
        ld      l,a
        ld      a,(hl)
        inc     l
        ld      l,(hl)
        ld      h,a
        ld      a,b
        or      a
        jr      z,ov_f0
        inc     a
        jr      z,ov_f1
        ld      a,h
        xor     l
        ld      c,a
        rept    8
        rl      b
        sbc     a,a
        and     c
        xor     h
        out     (VDP_D),a
        endm
        jp      ov_nx
ov_f0:  ld      a,h
        jr      ov_fl
ov_f1:  ld      a,l
ov_fl:  rept    8
        out     (VDP_D),a
        nop
        nop
        endm
        jp      ov_nx
ov_pr:  ld      a,c                     ; ---- two dots per byte (MV5 / MV6): the table gives the byte of each dot pair
        add     a,a
        add     a,a
        ld      e,a
        ld      a,b
        or      a
        jr      nz,ov_pg
        ld      l,e
        ld      a,(hl)
        rept    4
        out     (VDP_D),a
        nop
        nop
        endm
        jp      ov_nx
ov_pg:  rept    4
        ld      a,b
        rlca
        rlca
        and     3
        add     a,e
        ld      l,a
        ld      a,(hl)
        out     (VDP_D),a
        sla     b
        sla     b
        endm
ov_nx:  ld      hl,m8_cvc
        inc     (hl)
        ld      hl,(m8_cvs)
        ld      a,l
        add     a,8
        ld      l,a
        ld      (m8_cvs),hl
        ld      a,(m8_cvc)
        cp      32
        jp      c,ov_col
        ld      hl,(m8_cvs0)            ; the next line of the tile row
        inc     hl
        ld      (m8_cvs0),hl
        ld      hl,m8_cvl
        inc     (hl)
        ld      hl,m8_cvy
        dec     (hl)
        jp      nz,ov_line
        ld      hl,(m8_cvs0)            ; 8 lines done: the next tile row (patterns 100h further than where this one began)
        ld      bc,0F8h
        add     hl,bc
        ld      (m8_cvs0),hl
        ld      hl,m8_cvr
        dec     (hl)
        jp      nz,ov_row
        xor     a
        ld      (m8_all),a
        ld      a,(m8_pm)               ; the new tiles into the VRAM corner (for the next comparison)
        add     a,a
        dec     a
        call    oc_setw
        ld      hl,OVB
        ld      c,VDP_D
        ld      d,16
oc_wr:  ld      b,0
        otir
        dec     d
        jr      nz,oc_wr
        ret
; A = R#14 of the shadow corner (last 4 KB of page 1: A13..A8 = 30h): set the address to write / to read
oc_setw:ld      e,70h
        jr      oc_set
oc_setr:ld      e,30h
oc_set: di
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        xor     a
        out     (VDP_C),a
        ld      a,e
        out     (VDP_C),a
        ei
        ret

; the VDP command block (R#32..46): HMMM from the cache (SY 192 / 216) to the page not on screen (DY 0 / 152 + 256 * page), NX dots, NY lines
m8_hm:  defb    0,0, 192,0, 0,0, 0,0, 0,1, 24,0, 0,0, 0D0h
m8_ovput:
        ld      a,(ov_on)
        or      a
        ret     z
        ld      a,(m8_nxh)
        ld      (m8_hm+9),a
        ld      a,(m8_vhid)
        ld      (m8_hm+7),a             ; DY high = the page (256 lines a page in every format)
        ld      a,192
        ld      (m8_hm+2),a
        xor     a
        ld      (m8_hm+6),a
        ld      a,24
        ld      (m8_hm+10),a
        call    op_cmd                  ; title bar
        ld      a,192+24
        ld      (m8_hm+2),a
        ld      a,152
        ld      (m8_hm+6),a
        ld      a,40
        ld      (m8_hm+10),a
        call    op_cmd                  ; bottom bar
op_w:   di                              ; wait until the VDP command engine is idle (S#2 bit 0), then S#0 again
        ld      a,2
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
op_l:   in      a,(VDP_C)
        rra
        jr      c,op_l
        xor     a
        out     (VDP_C),a
        ld      a,8Fh
        out     (VDP_C),a
        ei
        ret
op_cmd: call    op_w
        di
        ld      a,32                    ; R#17 = 32, no increment stop: the 15 bytes go to R#32..46
        out     (VDP_C),a
        ld      a,91h
        out     (VDP_C),a
        ld      hl,m8_hm
        ld      bc,0F9Bh
        otir
        ei
        ret

; HL = offset in MV8 dots (row * 256 + x) -> HL = address in BUF (MV5 / MV6: two dots per byte)
m8_dest:ld      a,(m8_nib)
        or      a
        jr      z,md_1
        srl     h
        rr      l
md_1:   ld      de,BUF
        add     hl,de
        ret

m8_hitab:defb   45,22,15,11             ; 3 s in frames for k = 1..4

m8_sktab:defb   75,37,25,19             ; 5 s in frames for k = 1..4
m8_rtab2:defb   150,75,50,38            ; cartridge rate (frames per 10 s) for k = 1..4 (k = 4 is 37.5)
m8_nov: defb    "This MV needs more VRAM (128 KB)",13,10,"$"

m8_k:   defb    3
m8_sk:  defb    25
m8_rate:defb    50
m8_fpos:defw    0
m8_vcur:defb    0
m8_vhid:defb    1
m8_first:defb   1
m8_ci:  defb    0
m8_ft0: defw    0
m8_lt:  defb    0
m8_pos: defw    0
m8_rem: defw    0
; per-format parameters (copied to m8_par at the start): format letter, pieces, R#14 step per page, KB per frame, sound offset in the frame,
; bytes to skip behind the picture (+ palette), bytes per row, bottom bar offset (dots), piece holding the bottom bar, R#0, VRAM bit,
; colours (bar, text, progress, track: one byte = what is stored for the dots), track width (bytes), glyph width (bytes)
m8_p8:  defb    '8',4,4,53              ; MV8: SCREEN 8
        defw    0C200h,1400h,256,0800h
        defb    3,0Eh,8,02h,0FFh,5Dh,25h,240,6
        defb    0,0,0,0,0,1,1
m8_p5:  defb    '5',2,2,29              ; MV5: SCREEN 5, 16 colours
        defw    6200h,13E0h,128,3800h
        defb    1,06h,1,00h,11h,11h,00h,120,3
        defb    1,1,10h,01h,0,1,1
m8_p7:  defb    '7',4,4,53              ; MV7: SCREEN 7 (512 dots, 16 colours): a glyph dot = one byte of two dots
        defw    0C200h,13E0h,256,0800h
        defb    3,0Ah,4,00h,11h,11h,00h,240,6
        defb    1,0,0,0,0,1,2
m8_p6:  defb    '6',2,2,29              ; MV6: SCREEN 6 (512 dots, 4 colours)
        defw    6200h,13E0h,128,3800h
        defb    1,08h,2,00h,55h,55h,00h,120,3
        defb    1,1,50h,05h,0,1,2
m8_pC:  defb    'C',4,4,53              ; MVC: SCREEN 12 (YJK): text = Y 31, J = K = 0
        defw    0C200h,1400h,256,0800h
        defb    3,0Eh,40h,00h,0F8h,0F8h,50h,240,6
        defb    0,0,0,0,08h,2,1
m8_pB:  defb    'B',4,4,53              ; MVB: SCREEN 11
        defw    0C200h,1400h,256,0800h
        defb    3,0Eh,20h,00h,0F0h,0F0h,50h,240,6
        defb    0,0,0,0,18h,2,1
m8_pA:  defb    'A',4,4,53              ; MVA: SCREEN 10
        defw    0C200h,1400h,256,0800h
        defb    3,0Eh,10h,00h,0F0h,0F0h,50h,240,6
        defb    0,0,0,0,18h,2,1
m8_ptab:defb    '8'
        defw    m8_p8
        defb    '5'
        defw    m8_p5
        defb    '7'
        defw    m8_p7
        defb    '6'
        defw    m8_p6
        defb    'C'
        defw    m8_pC
        defb    'B'
        defw    m8_pB
        defb    'A'
        defw    m8_pA
        defb    0
m8_parn equ     28
m8_par:
m8_fmt: defb    '8'
m8_nch: defb    4
m8_pm:  defb    4
m8_kb:  defb    53
m8_sndofs:defw  0C200h
m8_skip:defw    1400h
m8_rb:  defw    256
m8_bb:  defw    0800h
m8_bc:  defb    3
m8_r0:  defb    0Eh
m8_vbit:defb    8
m8_cbg: defb    02h
m8_cfg: defb    0FFh
m8_cacc:defb    5Dh
m8_cdim:defb    25h
m8_tw:  defb    240
m8_gp:  defb    6
m8_hp:  defb    0               ; 1 = a palette follows the picture
m8_nib: defb    0               ; 1 = two glyph dots per byte (MV5, MV6)
m8_fh:  defb    0               ; those two dots' bytes: first dot set / second dot set
m8_fl:  defb    0
m8_r25: defb    0               ; R#25 (YJK)
m8_lvl: defb    1               ; least VDP level (2 = V9958)
m8_nxh: defb    1               ; dots per line / 256 (the bar copy): 2 = 512 dots (MV6, MV7)
m8_pal: defs    32
m8_hide:defb    15
m8_osg:  defb    0FFh,0,0,0,0,0,0,0           ; the signature (ov_sg) of the bars now in the VRAM cache
m8_all:  defb    1                      ; 1 = nothing is in the VRAM cache yet: every tile line is converted
m8_cvs0: defw    0
m8_cvs:  defw    0
m8_cvy:  defb    0
m8_cvr:  defb    0
m8_cvl:  defb    0
m8_cvc:  defb    0
m8_end_of_module:
        defs    m8_cvt-$                ; V1.11.22: the tile table (16 bytes) lives in the image at a page start; the code above must stay below it
        defs    16

        defs    5000h+0FFEh-$           ; V1.11.21: the image is 4096 bytes; the last two are the build stamp (checked by X86MV.COM in mod_load)
        defw    BSTAMP
