; ============================================================
;  vc.asm - X86 Video cartridge client for X86MV (MV2 and mp4 played by the cartridge from the host's video folder)
;  Assembled to run at BMBASE (the unused tail of the frame buffer, B560h-BFFFh); x86mv.asm carries the image behind the font
;  (4360h.., the audio ring area is free until the sound starts) and copies it there at start.  Entry points: fixed jump table.
;  Main program labels come from mainsyms.inc (generated from the main program's symbol file by mkrom.py).
;  Protocol: X86MV_영상카트리지_요청서 (ports 24h-27h, X86 Multimedia cartridge).
; ============================================================
BMBASE  equ     0B560h
BMLEN   equ     0AA0h
VC_C    equ     24h             ; command / status
VC_D    equ     25h             ; data in (overlay) / result bytes out
VC_L    equ     26h             ; parameters in / position low out
VC_H    equ     27h             ; position high out
OVB     equ     0C000h
BDOS    equ     0005h

        org     BMBASE
        include "carttest.inc"
        include "mainsyms.inc"

        jp      vc_detect               ; +0   CY = no cartridge
        jp      vc_list                 ; +3   fill the browser list from the host folder vc_fold
        jp      vc_playh                ; +6   play the selected host entry
        jp      vc_frame                ; +9   overlay refresh (BC = position)
        jp      vc_redraw               ; +12
        jp      vc_seek                 ; +15  HL = target (1/15 s)
        jp      vc_pause                ; +18
        jp      vc_resume               ; +21
        jp      vc_stop                 ; +24
        jp      vc_vol                  ; +27  C = level 0..5
        jp      vc_up                   ; +30  browser: BS / ".." inside the host library
        jp      vc_ret                  ; +33  browser: RET on a host entry (HL = record)
        jp      vc_enter                ; +36  browser: RET on the "X86 VIDEO" folder of the root list
        jp      vc_run                  ; +39  one loop iteration of the clock: HL = position -> gotidx
        jp      vc_addhost              ; +42  root list: add the "X86 VIDEO" folder

; ---- port access (the test harness replaces these by its fake cartridge) ----
IF CARTTEST
vx_cmd: jp      FKV_CMD
vx_st:  jp      FKV_STATUS
vx_par: jp      FKV_PAR
vx_rd:  jp      FKV_READ
vx_pos: jp      FKV_POS
vx_ovl: jp      FKV_OVL
ELSE
vx_cmd: out     (VC_C),a
        ret
vx_st:  in      a,(VC_C)
        ret
vx_par: out     (VC_L),a
        ret
vx_rd:  in      a,(VC_D)
        ret
vx_pos: in      a,(VC_L)
        ld      l,a
        in      a,(VC_H)
        ld      h,a
        ret
vx_ovl: ld      hl,OVB                  ; 4096 bytes of overlay data
        ld      c,VC_D
        ld      b,0
        ld      d,16
vo_l:   otir
        dec     d
        jr      nz,vo_l
        ret
ENDIF

; A = command (parameters already written)
vc_cmd: jp      vx_cmd

; HL = value -> two parameter bytes
vc_p16: ld      a,l
        call    vx_par
        ld      a,h
        jp      vx_par

; ---- detect: CY = none.  An empty bus reads FFh ----
vc_detect:
IF CARTTEST
        jp      FKV_DETECT
ELSE
        in      a,(VC_C)
        cp      0FFh
        jr      z,vd_no
        ld      a,01h
        call    vx_cmd                  ; IDENT
        ld      hl,vc_sig
        ld      b,4
vd_l:   call    vx_rd
        cp      (hl)
        jr      nz,vd_no
        inc     hl
        djnz    vd_l
        or      a
        ret
vd_no:  scf
        ret
ENDIF
vc_sig: defb    "XVD",1

; ---- root list: one extra folder "X86 VIDEO" (marker FFFFh in the spare bytes) ----
vc_addhost:
        ld      a,(vcpres)
        or      a
        ret     z
        ld      hl,BR_TMP
        ld      (hl),1                  ; folder
        inc     hl
        ex      de,hl
        ld      hl,vc_hname
        ld      bc,10
        ldir
        ld      b,5
        xor     a
vh_z:   ld      (de),a
        inc     de
        djnz    vh_z
        dec     de
        dec     de
        ld      a,0FFh
        ld      (de),a
        inc     de
        ld      (de),a
        jp      br_ins
vc_hname:defb   "X86 VIDEO",0

; ---- browser: enter the library (from the root list) ----
vc_enter:
        ld      a,1
        ld      (br_host),a
        ld      hl,0
        ld      (vc_fold),hl
        call    vc_list
        jp      br_again

; ---- list of host folder vc_fold into BR_ENT (same records as br_scan) ----
vc_list:
        ld      hl,0
        ld      (br_cnt),hl
        ld      (br_sel),hl
        ld      (br_top),hl
        ld      hl,0FFFFh               ; "..": parent folder number (FFFFh = leave the library)
        call    vl_get
        ret     c
        ld      hl,(BR_TMP+14)          ; (vl_get stored the reply here)
        ld      (vc_par),hl
        xor     a
        ld      (BR_TMP),a              ; type 0 = parent entry
        ld      hl,BR_ENT
        ld      de,BR_TMP
        ex      de,hl
        ld      bc,16
        ldir
        ld      hl,1
        ld      (br_cnt),hl
        ld      hl,0
vl_n:   push    hl
        call    vl_get
        jr      c,vl_x
        call    br_ins
        pop     hl
        inc     hl
        ld      a,h
        cp      4                       ; at most 1024 items asked (BR_MAX limits the list anyway)
        jr      c,vl_n
        ret
vl_x:   pop     hl
        ret

; HL = item number -> LIST reply into BR_TMP (record).  CY = none left
vl_get: push    hl
        ld      hl,(vc_fold)
        call    vc_p16
        pop     hl
        push    hl
        call    vc_p16
        ld      a,10h
        call    vx_cmd
        call    vx_rd                   ; type: 0 file, 1 folder, 2 parent, FFh = end
        cp      0FFh
        jr      z,vg_e
        ld      c,a
        ld      hl,BR_TMP+1
        ld      b,12
vg_n:   call    vx_rd
        ld      (hl),a
        inc     hl
        djnz    vg_n
        xor     a
        ld      (hl),a                  ; name terminator (13th byte)
        inc     hl
        call    vx_rd
        ld      (hl),a                  ; folder number / spare
        inc     hl
        call    vx_rd
        ld      (hl),a
        ld      a,c
        or      a
        jr      nz,vg_f
        ld      a,2                     ; file: record type 2, spare = item number
        ld      (BR_TMP),a
        pop     hl
        ld      (BR_TMP+14),hl
        or      a
        ret
vg_f:   cp      1
        ld      a,1
        jr      z,vg_s
        xor     a                       ; parent
vg_s:   ld      (BR_TMP),a
        pop     hl
        or      a
        ret
vg_e:   pop     hl
        scf
        ret

; ---- browser: RET on an entry of the host list (HL = record) ----
vc_ret: ld      a,(hl)
        or      a
        jp      z,vc_up
        cp      2
        jr      z,vr_f
        ld      de,14                   ; folder: its number is in the spare bytes
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (vc_fold),de
        call    vc_list
        jp      br_again
vr_f:   inc     hl
        ld      (fname),hl
        jp      playfile

; ---- browser: BS or ".." inside the library: parent folder, or back to the DOS list ----
vc_up:  ld      hl,(vc_par)
        ld      a,h
        and     l
        inc     a
        jr      z,vu_x
        ld      (vc_fold),hl
        call    vc_list
        jp      br_again
vu_x:   xor     a
        ld      (br_host),a
        ld      hl,vc_hname             ; select the "X86 VIDEO" folder again
        ld      de,br_prev
        ld      bc,10
        ldir
        call    br_scan
        call    br_findprev
        jp      br_again

; ---- play the selected host entry ----
vc_playh:
        call    play_reset
        ld      hl,(br_sel)
        call    br_entaddr
        push    hl
        ld      de,14
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (vc_item),de
        pop     hl
        inc     hl
        ld      (fname),hl              ; the overlay title
        ld      a,(vsc)                 ; SCREEN for mp4, SCREEN 2 for MV2
        ld      c,a
        ld      b,0
        ld      hl,vc_scrtab
        add     hl,bc
        ld      c,(hl)
        ld      hl,(fname)
        call    vp_ext
        jr      nz,vp_s
        ld      c,2
vp_s:   push    bc
        ld      hl,(vc_fold)
        call    vc_p16
        ld      hl,(vc_item)
        call    vc_p16
        pop     bc
        ld      a,c
        call    vx_par                  ; P4 SCREEN
        ld      a,192
        call    vx_par                  ; P5 lines
        ld      a,24
        call    vx_par                  ; P6 top overlay lines
        ld      a,40
        call    vx_par                  ; P7 bottom overlay lines
        xor     a
        call    vx_par                  ; P8 crop
        ld      a,75
        call    vx_par                  ; P9 dither
        xor     a
        call    vx_par                  ; P10 fps limit
        ld      a,(pal)
        call    vx_par                  ; P11 PAL
        ld      a,11h
        call    vx_cmd                  ; OPEN
        ld      hl,(JIFFY)
        ld      (vc_t),hl
vp_w:   call    vx_st
        bit     3,a
        jp      nz,e_open
        bit     0,a
        jr      z,vp_ok
        ld      hl,(JIFFY)
        ld      de,(vc_t)
        or      a
        sbc     hl,de
        ld      de,900                  ; 15 s
        or      a
        sbc     hl,de
        jr      c,vp_w
        jp      e_open
vp_ok:  ld      a,08h
        call    vx_cmd                  ; INFO
        call    vx_rd
        ld      l,a
        call    vx_rd
        ld      h,a
        ld      (nframes),hl            ; length in 1/15 s
        ld      b,7
vp_d:   call    vx_rd                   ; width, height, fps, audio: not needed
        djnz    vp_d
        ld      a,1
        ld      (vmode),a
        xor     a
        ld      (vc_on),a
        dec     a
        ld      (vc_osg),a              ; nothing sent yet
        ld      hl,0
        ld      (cur),hl
        ld      a,(vol_lv)
        ld      c,a
        call    vc_vol
        call    vc_ui
        ld      a,03h
        call    vx_cmd                  ; PLAY
        ld      hl,0FFFFh
        ld      (cur),hl
        jp      mloop

; Z = the name at HL ends in .MV2 (any case); HL kept
vp_ext: push    hl
vx_l:   ld      a,(hl)
        or      a
        jr      z,vx_n
        inc     hl
        cp      '.'
        jr      nz,vx_l
        ld      a,(hl)
        and     0DFh
        cp      'M'
        jr      nz,vx_n
        inc     hl
        ld      a,(hl)
        and     0DFh
        cp      'V'
        jr      nz,vx_n
        pop     hl
        xor     a
        ret
vx_n:   pop     hl
        or      a
        inc     a                       ; NZ
        ret

; ---- the clock: position -> main's gotidx (BC = index).  End and error come from the status ----
vc_run: call    vx_st
        bit     3,a
        jp      nz,e_open
        ld      c,a
        ld      a,09h
        call    vx_cmd                  ; POS
        call    vx_pos
        bit     2,c
        jp      z,gotidx
        ld      hl,(nframes)            ; the cartridge says it is over
        jp      gotidx

; ---- overlay: the position changed ----
vc_frame:
        call    vc_ui
        jp      mloop
vc_redraw:
        jp      vc_ui
vc_ui:  ld      a,(ov_ok)
        or      a
        ret     z
        call    ui_draw                 ; (draws into BUF, copies the finished overlay to OVB, sets ov_on)
        ld      hl,ov_sg
        ld      de,vc_osg
        ld      b,8
vu_c:   ld      a,(de)
        cp      (hl)
        jr      nz,vu_s
        inc     hl
        inc     de
        djnz    vu_c
        jr      vu_o
vu_s:   ld      hl,ov_sg
        ld      de,vc_osg
        ld      bc,8
        ldir
        ld      a,0Dh
        call    vx_cmd                  ; OVL + 4096 bytes
        call    vx_ovl
vu_o:   ld      a,(ov_on)
        ld      hl,vc_on
        cp      (hl)
        ret     z
        ld      (hl),a
        call    vx_par                  ; OVLON P0
        ld      a,0Eh
        jp      vx_cmd

vc_seek:call    vc_p16
        ld      a,06h
        call    vx_cmd                  ; SEEK
        ld      a,(paused)
        or      a
        ret     nz
        ld      a,03h
        jp      vx_cmd

vc_pause:
        ld      a,04h
        jp      vx_cmd
vc_resume:
        ld      a,03h
        jp      vx_cmd
vc_vol: ld      hl,vc_pct
        ld      b,0
        add     hl,bc
        ld      a,(hl)
        call    vx_par
        ld      a,07h
        jp      vx_cmd
vc_pct: defb    100,71,50,35,25,0

vc_stop:ld      a,(vmode)
        or      a
        ret     z
        ld      a,05h
        call    vx_cmd                  ; STOP
        xor     a
        ld      (vmode),a
        jp      vdp_init                ; back to the tile screen of the list

vc_item:defw    0
vc_par: defw    0FFFFh
vc_fold:defw    0
vc_t:   defw    0
vc_on:  defb    0
vc_osg: defb    0FFh,0,0,0,0,0,0,0
vc_scrtab:defb  5,6,7,8,10,11,12
vc_end:
        defs    BMBASE+BMLEN-vc_end     ; (fails if the module outgrew BMLEN)
