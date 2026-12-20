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
BR_MAX  equ     250             ; (same value as browser.inc)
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
        call    FKV_DETECT
        ret     c
ELSE
        in      a,(VC_C)
        cp      0FFh
        jr      z,vd_no
ENDIF
        ld      a,01h
        call    vx_cmd                  ; IDENT
        ld      hl,vc_sig
        ld      b,4
vd_l:   call    vx_rd
        cp      (hl)
        jr      nz,vd_no
        inc     hl
        djnz    vd_l
        call    vx_rd                   ; 5th byte: capabilities (bit0 USB access, bit1 USB video open); old emulators give 0
        cp      0FFh
        jr      nz,vd_c
        xor     a
vd_c:   ld      (vc_caps),a
        or      a
        ret
vd_no:  scf
        ret
vc_sig: defb    "XVD",1

; ---- root list: one extra folder "X86 VIDEO" (marker FFFFh in the spare bytes) ----
vc_addhost:
        ld      a,(vcpres)
        or      a
        ret     z
        ld      hl,vc_hname
        ld      a,0FFh                  ; marker FFFFh = the X86 VIDEO library
        call    vh_one
        ld      a,(vc_caps)
        and     3
        cp      3
        ret     nz
        ld      hl,vc_uname
        ld      a,0FEh                  ; marker FFFEh = the USB drives
vh_one: push    af
        ld      de,BR_TMP
        ld      a,1                     ; folder
        ld      (de),a
        inc     de
        ld      bc,13
        ldir
        pop     af
        ld      (de),a
        inc     de
        ld      a,0FFh
        ld      (de),a
        jp      br_ins
vc_hname:defb   "X86 VIDEO",0,0,0,0
vc_uname:defb   "USB",0,0,0,0,0,0,0,0,0,0

; ---- browser: enter the library (from the root list) ----
vc_enter:
        cp      0FEh                    ; A = marker low byte from br_ret
        ld      a,1
        jr      nz,ve_s
        inc     a                       ; 2 = USB drives
ve_s:   ld      (br_host),a
        cp      2
        jp      z,vu_start
        ld      hl,0
        ld      (vc_fold),hl
        call    vc_list
        jp      br_again

; ---- list of host folder vc_fold into BR_ENT (same records as br_scan) ----
vc_list:
        ld      a,(br_host)
        cp      2
        jp      z,vu_relist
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
        push    hl
        ld      hl,(br_cnt)
        ld      de,BR_MAX               ; the list holds BR_MAX entries
        or      a
        sbc     hl,de
        pop     hl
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
vc_ret: ld      a,(br_host)
        cp      2
        jp      z,vu_ret
        ld      a,(hl)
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
vc_up:  ld      a,(br_host)
        cp      2
        jp      z,vu_up
        ld      hl,(vc_par)
        ld      a,h
        and     l
        inc     a
        jr      z,vu_x
        ld      (vc_fold),hl
        call    vc_list
        jp      br_again
vu_x:   ld      hl,vc_hname             ; select the "X86 VIDEO" (or "USB") folder again
        ld      a,(br_host)
        cp      2
        jr      nz,vu_y
        ld      hl,vc_uname
vu_y:   xor     a
        ld      (br_host),a
        ld      de,br_prev
        ld      bc,13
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
        ld      a,(br_host)
        cp      2
        jr      nz,vp_nu
        ld      a,20h                   ; USB: has a drive been plugged or pulled since the list was made?
        call    vx_cmd                  ; CHANGE
        call    vx_rd
        ld      b,a
        call    vx_rd
        ld      a,(vu_gen)
        cp      b
        jr      z,vp_nu
        call    vu_vols
        ld      de,vc_mchg
        jp      err
vp_nu:  ld      a,(vsc)                 ; SCREEN for mp4, SCREEN 2 for MV2
        ld      c,a
        ld      b,0
        ld      hl,vc_scrtab
        add     hl,bc
        ld      c,(hl)
        ld      hl,(fname)
        call    vp_ext
        jr      nz,vp_s
        ld      c,2
vp_s:   ld      a,(br_host)
        cp      2
        jr      nz,vp_t
        ld      c,2                     ; USB: only MV2 (SCREEN 2)
vp_t:   push    bc
        ld      hl,(vc_fold)
        ld      a,(br_host)
        cp      2
        jr      nz,vp_f
        ld      hl,0FFFFh               ; folder FFFFh = the USB folder chosen with SEL/CD
vp_f:   call    vc_p16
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

; ============================================================
;  USB drives (X86 Multimedia USB access, commands 20h-29h): [USB] folder of the root list
;  level vu_dep: 0 = list of drives, 1 = top folder of a drive, 2.. = deeper.  Entries: type 1 folder / 2 file, spare = drive number / item number.
; ============================================================
vu_relist:
        ld      a,(vu_dep)
        or      a
        jp      z,vu_vols
        jp      vu_dir
vu_start:
        call    vu_vols
        jp      br_again

; list the drives: ".." + one folder per drive (name = first 12 characters, the number in the spare bytes)
vu_vols:
        xor     a
        ld      (vu_dep),a
        call    vu_reset
        ld      a,20h
        call    vx_cmd                  ; CHANGE: generation, number of drives
        call    vx_rd
        ld      (vu_gen),a
        call    vx_rd
        cp      16
        jr      c,vv_n
        ld      a,16
vv_n:   ld      (vu_n),a
        xor     a
        ld      (vu_i),a
vv_l:   ld      a,(vu_i)
        ld      hl,vu_n
        cp      (hl)
        ret     nc
        call    vx_par
        ld      a,21h
        call    vx_cmd                  ; VOLS
        call    vx_rd                   ; kind (FFh = end)
        cp      0FFh
        ret     z
        call    vx_rd
        ld      (vu_num),a
        call    vx_rd                   ; flags
        call    vx_rd
        ld      b,a                     ; name length
        ld      hl,BR_TMP+1
        call    vu_name
        ld      a,1
        ld      (BR_TMP),a
        ld      a,(vu_num)
        ld      (BR_TMP+14),a
        xor     a
        ld      (BR_TMP+15),a
        call    br_ins
        ld      hl,vu_i
        inc     (hl)
        jr      vv_l

; list the cartridge's current folder: ".." + folders and MV2 files (filter 2), 8 per LIST call
vu_dir: call    vu_reset
        ld      hl,0
        ld      (vu_st),hl
vd2_l:  ld      hl,(vu_st)
        ld      (vu_idx),hl
        call    vc_p16
        ld      a,8
        call    vx_par
        ld      a,2
        call    vx_par                  ; filter: mv2 (folders always)
        ld      a,24h
        call    vx_cmd                  ; LIST
        call    vx_rd
        ld      l,a
        call    vx_rd
        ld      h,a
        ld      (vu_tot),hl
        call    vx_rd
        ld      (vu_cnt),a
        call    vx_rd                   ; flags
        ld      a,(vu_cnt)
        or      a
        ret     z
vd2_i:  call    vx_rd                   ; kind: 0 file, 1 folder
        ld      (vu_k),a
        ld      b,4
vd2_s:  call    vx_rd                   ; size (not used)
        djnz    vd2_s
        call    vx_rd
        ld      b,a
        ld      hl,BR_TMP+1
        call    vu_name
        ld      a,(vu_k)
        or      a
        ld      a,2
        jr      z,vd2_t
        dec     a
vd2_t:  ld      (BR_TMP),a
        ld      hl,(vu_idx)
        ld      (BR_TMP+14),hl
        ld      hl,(br_cnt)
        ld      de,BR_MAX
        or      a
        sbc     hl,de
        jr      nc,vd2_n                ; list full: the rest is not shown
        call    br_ins
vd2_n:  ld      hl,(vu_idx)
        inc     hl
        ld      (vu_idx),hl
        ld      hl,vu_cnt
        dec     (hl)
        jr      nz,vd2_i
        ld      hl,(vu_idx)             ; next batch
        ld      (vu_st),hl
        ld      de,(vu_tot)
        or      a
        sbc     hl,de
        ret     nc                      ; all shown
        ld      hl,(br_cnt)
        ld      de,BR_MAX
        or      a
        sbc     hl,de
        jp      c,vd2_l
        ret

; the list starts with ".." (type 0)
vu_reset:
        ld      hl,0
        ld      (br_sel),hl
        ld      (br_top),hl
        ld      hl,BR_ENT
        ld      de,BR_ENT+1
        ld      bc,15
        ld      (hl),0
        ldir
        ld      a,'.'
        ld      (BR_ENT+1),a
        ld      (BR_ENT+2),a
        ld      hl,1
        ld      (br_cnt),hl
        ret

; B bytes of a UTF-8 name from the cartridge -> HL (13-byte field): the first 12 as ASCII (other bytes '?'), the rest dropped
vu_name:ld      c,12
vn_l:   ld      a,b
        or      a
        jr      z,vn_e
        call    vx_rd
        dec     b
        ld      d,a
        ld      a,c
        or      a
        jr      z,vn_l
        ld      a,d
        cp      20h
        jr      c,vn_q
        cp      7Fh
        jr      c,vn_s
vn_q:   ld      a,'?'
vn_s:   ld      (hl),a
        inc     hl
        dec     c
        jr      vn_l
vn_e:   inc     c                       ; zero pad: remaining characters + the terminator
        xor     a
vn_z:   ld      (hl),a
        inc     hl
        dec     c
        jr      nz,vn_z
        ret

; CY = the last command failed
vu_chk: call    vx_st
        bit     3,a
        jr      nz,vk_e
        or      a
        ret
vk_e:   scf
        ret

; RET on an entry (HL = record)
vu_ret: ld      a,(hl)
        or      a
        jr      z,vu_up
        cp      2
        jp      z,vr_f
        ld      de,14                   ; folder: spare = drive number (level 0) or item number
        add     hl,de
        ld      a,(vu_dep)
        or      a
        jr      nz,vu_cd
        ld      a,(hl)
        call    vx_par
        ld      a,22h
        call    vx_cmd                  ; SEL
        call    vu_chk
        jr      c,vu_err
        ld      a,1
        ld      (vu_dep),a
        call    vu_dir
        jp      br_again
vu_cd:  ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        call    vc_p16
        ld      a,23h
        call    vx_cmd                  ; CD
        call    vu_chk
        jr      c,vu_err
        ld      hl,vu_dep
        inc     (hl)
        call    vu_dir
        jp      br_again

; BS or ".."
vu_up:  ld      a,(vu_dep)
        or      a
        jp      z,vu_x                  ; the drive list: back to the DOS list
        cp      1
        jr      z,vu_s0
        ld      hl,0FFFFh
        call    vc_p16
        ld      a,23h
        call    vx_cmd                  ; CD ..
        call    vu_chk
        jr      c,vu_err
        ld      hl,vu_dep
        dec     (hl)
        call    vu_dir
        jp      br_again
vu_s0:  call    vu_vols
        jp      br_again

; the cartridge refused (drive pulled): back to the drive list with a note
vu_err: call    vu_vols
        ld      hl,vc_mgone
        ld      (br_note),hl
        jp      br_again

vc_mchg:defb    "USB changed: choose the drive again",0
vc_mgone:defb   "USB not available",0
vu_dep: defb    0
vu_gen: defb    0
vu_n:   defb    0
vu_i:   defb    0
vu_num: defb    0
vu_k:   defb    0
vu_cnt: defb    0
vu_st:  defw    0
vu_idx: defw    0
vu_tot: defw    0
vc_caps:defb    0

vc_item:defw    0
vc_par: defw    0FFFFh
vc_fold:defw    0
vc_t:   defw    0
vc_on:  defb    0
vc_osg: defb    0FFh,0,0,0,0,0,0,0
vc_scrtab:defb  5,6,7,8,10,11,12
vc_end:
        defs    BMBASE+BMLEN-vc_end     ; (fails if the module outgrew BMLEN)
