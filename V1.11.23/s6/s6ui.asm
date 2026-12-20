; ============================================================
;  s6ui.asm - X86MVUI.BIN: the SCREEN 6 (512 x 212, 4 colours) look of the X86MV file list (the list itself is still browser.inc)
;  read to 5000h by X86MV.COM; entry table: +0 full page, +3 selection moved, +6 drive popup
;  build: pasmo --bin s6ui.asm X86MVUI.BIN   (s6syms.inc = symbols of X86MV.COM)
; ============================================================
        org     5000h
        include "s6syms.inc"
        include "stampm.inc"            ; V1.11.21: BSTAMP of the module (build.py: the same value as the main program's)
VC_CAPS equ     718Eh
VK_NAME equ     7618h
FONTC   equ     0B200h
FONTW   equ     0B500h
ROWBUF  equ     8000h                   ; BUF is free while the list is shown (the page is drawn straight into the VRAM)
TBUF    equ     8400h
BR_ENT  equ     6000h
BR_STR  equ     7F90h
BR_DIR  equ     7F50h
BDOS    equ     0005h
        include "s6vars.inc"

        jp      s6_show                 ; +0
        jp      s6_upd                  ; +3
        jp      s6_pop                  ; +6
        jp      s6_set                  ; +9

        include "s6eng.inc"

; ---- row geometry: 9 rows of 13 pixels from y = 44 ----
rowy:   defb    45,58,71,84,97,110,123,136,149

; the whole page
s6_show:
        call    s6_init
        call    s6_frame
        call    s6_rows
        call    s6_bar
        jp      s6_foot

hdr1:   call    s6_l
        defw    4
        defb    3,3,0
        defb    "X86MV",0,"X86MV",0
        ret
s6_frame:
        call    hdr1
        call    s6_l
        defw    60
        defb    3,2,0
        defb    "FILE BROWSER",0,"파일 브라우저",0
        ld      a,(br_all)              ; A key: every file is listed
        or      a
        jr      z,fr_n
        call    s6_t
        defw    170
        defb    3,3,0
        defb    "ALL FILES",0
fr_n:   call    s6_path
        call    s6_l
        defw    26
        defb    31,2,0
        defb    "NAME",0,"이름",0
        call    s6_l
        defw    370
        defb    31,2,0
        defb    "TIME",0,"시간",0
        call    s6_l
        defw    448
        defb    31,2,0
        defb    "SIZE",0,"크기",0
        call    s6_rect                 ; the lines are drawn last (the text rows of the labels are 10 high)
        defw    0,13,512,1
        defb    3
        call    s6_box
        defw    2,16,508,12
        defb    3
        call    s6_box
        defw    2,30,490,11
        defb    3
        call    s6_box
        defw    2,42,490,124
        defb    3
        call    s6_box
        defw    494,42,16,124
        defb    3
        ret
; path line: DOS "A:\dir" (or the USB path built by main)
s6_path:
        ld      a,(br_host)
        cp      2
        jr      nz,pa_d
        call    br_upath
        jr      pa_t
pa_d:   ld      c,19h                   ; _CURDRV
        call    BDOS
        add     a,'A'
        ld      hl,BR_STR
        ld      (hl),a
        inc     hl
        ld      (hl),':'
        inc     hl
        ld      (hl),'\'
        inc     hl
        push    hl
        ld      b,0
        ld      de,BR_DIR
        ld      c,59h                   ; _GETCD
        call    BDOS
        pop     de
        ld      hl,BR_DIR
        ld      b,60
pa_c:   ld      a,(hl)
        or      a
        jr      z,pa_e
        ld      (de),a
        inc     hl
        inc     de
        djnz    pa_c
pa_e:   xor     a
        ld      (de),a
pa_t:   ld      hl,6
        ld      (s6_tx),hl
        ld      a,18
        ld      (s6_ty),a
        ld      a,2
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      hl,490
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_ta

; the 9 rows
s6_rows:
        xor     a
sr_l:   push    af
        call    s6_row
        pop     af
        inc     a
        cp      9
        jr      c,sr_l
        ret

; A = row 0..8: draws the entry br_top + A (or an empty row)
s6_row: ld      (u_i),a
        ld      e,a
        ld      d,0
        ld      hl,rowy
        add     hl,de
        ld      a,(hl)
        ld      (u_ty),a
        ld      (s6_ry),a
        xor     a
        ld      (s6_ry+1),a
        ld      hl,(br_top)
        ld      a,(u_i)
        ld      e,a
        ld      d,0
        add     hl,de
        ld      (u_idx),hl
        ld      de,(br_cnt)
        or      a
        sbc     hl,de
        jr      c,sw_e
        ; empty row
        xor     a
        ld      (u_bg),a
        call    s6_barfill
        ret
sw_e:   ld      hl,(u_idx)
        ld      de,(br_sel)
        or      a
        sbc     hl,de
        ld      a,0
        jr      nz,sw_ns
        ld      a,1
sw_ns:  ld      (u_sel),a
        ld      (u_bg),a                ; selected: cream bar (bg 1), else navy
        call    s6_barfill
        ld      hl,(u_idx)
        call    br_entaddr
        ld      (u_ent),hl
        ld      a,(hl)
        ld      b,a                     ; type
        ; colours: selected = navy on cream; folders amber, files cream
        ld      a,(u_sel)
        or      a
        jr      z,sw_c1
        ld      a,3
        jr      sw_c3
sw_c1:  ld      a,b
        cp      2
        ld      a,2                     ; folder / ".." amber
        jr      nz,sw_c3
        ld      a,1                     ; file cream
sw_c3:  ld      (u_fg),a
        ; icon (x 12)
        ld      a,b
        cp      2
        ld      a,1
        jr      nz,sw_i
        ld      a,2
sw_i:   ld      (BR_STR),a
        xor     a
        ld      (BR_STR+1),a
        call    s6_setrow
        ld      hl,12
        ld      (s6_tx),hl
        ld      hl,BR_STR
        call    s6_u8
        ; name (x 26, up to 262 pixels)
        call    s6_setrow
        ld      hl,26
        ld      (s6_tx),hl
        ld      hl,262
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        ; format column and screen column: from the extension
        ld      hl,(u_ent)
        ld      a,(hl)
        cp      2
        ret     nz
sw_f:   ld      hl,(u_ent)
        inc     hl
        ld      b,13
sw_d:   ld      a,(hl)
        or      a
        jr      z,sw_nx
        inc     hl
        cp      '.'
        jr      z,sw_x
        djnz    sw_d
sw_nx:  ret
sw_x:   ld      de,BR_STR               ; extension (up to 3 characters) -> BR_STR
        ld      b,3
sw_y:   ld      a,(hl)
        or      a
        jr      z,sw_z
        ld      (de),a
        inc     hl
        inc     de
        djnz    sw_y
sw_z:   xor     a
        ld      (de),a
        ; the length (MV files, from the size and the format) and the size
        ld      a,(br_host)
        or      a
        ret     nz                      ; the cartridge folders and the USB give no size here
        ld      hl,(u_ent)
        ld      de,14
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (u_sz),de
        ld      a,d
        or      e
        ret     z
        ld      a,(BR_STR)
        and     0DFh
        cp      'M'
        jp      nz,sw_sz
        ld      a,(BR_STR+1)
        and     0DFh
        cp      'V'
        jp      nz,sw_sz
        ld      a,(BR_STR+2)
        cp      'a'
        jr      c,sw_u
        and     0DFh
sw_u:   ld      hl,s_tm
        ld      b,3
sw_s:   cp      (hl)
        jr      z,sw_s1
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        djnz    sw_s
        ld      hl,s_tm+12              ; the other formats: 5 frames per second, 54272 bytes
sw_s1:  inc     hl
        ld      a,(hl)
        ld      (u_am),a
        inc     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      (u_dv),de
        ld      hl,(u_sz)
        call    div16
        push    bc
        ld      a,(u_am)
        call    mulA
        pop     bc
        push    hl
        ld      h,b
        ld      l,c
        ld      a,(u_am)
        call    mulA
        ld      de,(u_dv)
        call    div16
        pop     de
        add     hl,de                   ; seconds
        ld      de,60
        call    div16                   ; HL minutes, BC seconds
        push    bc
        ld      de,BR_STR
        call    utoa
        ld      a,':'
        ld      (de),a
        inc     de
        pop     bc
        ld      a,c
        ld      c,'0'
sw_t:   cp      10
        jr      c,sw_t1
        sub     10
        inc     c
        jr      sw_t
sw_t1:  ld      b,a
        ld      a,c
        ld      (de),a
        inc     de
        ld      a,b
        add     a,'0'
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      hl,370
        ld      (s6_tx),hl
        ld      hl,60
        ld      (s6_lim),hl
        ld      hl,BR_STR
        call    s6_u8
sw_sz:  ld      hl,(u_sz)               ; 4 KB units: K below 1000 K, else M with one decimal
        ld      de,BR_STR
        ld      a,h
        or      a
        jr      nz,sz_m
        ld      a,l
        cp      250
        jr      c,sz_k
sz_m:   ld      a,h
        ld      c,l
        ld      l,a
        ld      h,0
        push    bc
        call    utoa
        pop     bc
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      h,0
        ld      l,c
        ld      b,h
        ld      c,l
        add     hl,hl
        add     hl,hl
        add     hl,bc
        add     hl,hl
        ld      a,h
        add     a,'0'
        ld      (de),a
        inc     de
        ld      a,'M'
        jr      sz_e
sz_k:   add     hl,hl
        add     hl,hl
        call    utoa
        ld      a,'K'
sz_e:   ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      a,1
        ld      (s6_al),a
        ld      hl,478
        ld      (s6_tx),hl
        ld      hl,50
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_ta

; HL / DE -> HL quotient, BC remainder
div16:  ld      a,16
        ld      (u_cnt),a
        ld      bc,0
dv_l:   add     hl,hl
        rl      c
        rl      b
        ld      a,c
        sub     e
        ld      c,a
        ld      a,b
        sbc     a,d
        ld      b,a
        jr      nc,dv_o
        ld      a,c
        add     a,e
        ld      c,a
        ld      a,b
        adc     a,d
        ld      b,a
        jr      dv_n
dv_o:   inc     l
dv_n:   ld      a,(u_cnt)
        dec     a
        ld      (u_cnt),a
        jr      nz,dv_l
        ret
; HL = HL * A (A >= 1)
mulA:   ld      b,a
        ld      d,h
        ld      e,l
        ld      hl,0
ml_l:   add     hl,de
        djnz    ml_l
        ret
; third letter, multiplier, divisor: seconds = size (4 KB units) * multiplier / divisor (frame size and default speed of the format)
s_tm:   defb    '2',1
        defw    60
        defb    '5',8
        defw    435
        defb    '6',8
        defw    435
        defb    '7',4                   ; default entry
        defw    265

; s6_ty, colours for the entry text of the current row
s6_setrow:
        ld      a,(u_ty)
        add     a,2
        ld      (s6_ty),a
        ld      a,(u_fg)
        ld      (s6_fg),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        ld      hl,500
        ld      (s6_lim),hl
        xor     a
        ld      (s6_al),a
        ret

; bar of the row: x 8, w 480, h 13, colour u_bg, y = s6_ry
s6_barfill:
        ld      hl,4
        ld      (s6_rx),hl
        ld      hl,484
        ld      (s6_rw),hl
        ld      hl,13
        ld      (s6_rh),hl
        ld      a,(u_bg)
        ld      (s6_rc),a
        jp      s6_fill

; scroll bar: track + thumb slot (bl_th from main, 0FFh = no thumb)
s6_bar: call    br_calc_th
        call    s6_rect
        defw    496,44,12,120
        defb    0
        ld      a,(bl_th)
        cp      0FFh
        ret     z
        ld      e,a
        ld      d,0
        ld      hl,rowy
        add     hl,de
        ld      a,(hl)
        ld      (s6_ry),a
        xor     a
        ld      (s6_ry+1),a
        ld      hl,496
        ld      (s6_rx),hl
        ld      hl,12
        ld      (s6_rw),hl
        ld      hl,13
        ld      (s6_rh),hl
        ld      a,3
        ld      (s6_rc),a
        jp      s6_fill

; name line, info line, keys, note
s6_foot:
        ; clear the foot area
        call    s6_rect
        defw    0,170,512,42
        defb    0
        ; selected name (x 8)
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      z,sf_k
        ld      a,1
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      a,170
        ld      (s6_ty),a
        ld      de,6
        ld      (s6_tx),de
        ld      de,380
        ld      (s6_lim),de
        ld      hl,(br_sel)
        call    br_entaddr
        ld      (u_ent),hl
        call    s6_nm
        ; sel / count at the right edge
        ld      de,BR_STR
        ld      hl,(br_sel)
        inc     hl
        call    utoa
        ld      a,'/'
        ld      (de),a
        inc     de
        ld      hl,(br_cnt)
        call    utoa
        xor     a
        ld      (de),a
        ld      a,2
        ld      (s6_fg),a
        ld      a,1
        ld      (s6_al),a
        ld      a,170
        ld      (s6_ty),a
        ld      hl,504
        ld      (s6_tx),hl
        ld      hl,BR_STR
        call    s6_ta
sf_k:   call    kd
        defw    4
        defb    183
        defb    "RET",0,"PLAY",0
        call    kd
        defw    150
        defb    183
        defb    "D",0,"DRIVES",0
        call    kd
        defw    296
        defb    183
        defb    "BS",0,"UP",0
        call    kd
        defw    4
        defb    193
        defb    "S",0,"SETUP",0
        call    kd
        defw    150
        defb    193
        defb    "ESC",0,"QUIT",0
        call    kd
        defw    296
        defb    193
        defb    "A",0,"ALL FILES",0
        ; the one-line note of a failed play (shown once)
        ld      hl,(br_note)
        ld      a,h
        or      l
        ret     z
        ld      de,BR_STR
        ld      b,60
sn_c:   ld      a,(hl)
        cp      13
        jr      z,sn_e
        cp      '$'
        jr      z,sn_e
        or      a
        jr      z,sn_e
        ld      (de),a
        inc     hl
        inc     de
        djnz    sn_c
sn_e:   xor     a
        ld      (de),a
        ld      h,a
        ld      l,a
        ld      (br_note),hl
        ld      a,2
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      a,203
        ld      (s6_ty),a
        ld      hl,8
        ld      (s6_tx),hl
        ld      hl,490
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_text

; call kd / defw x / defb y / defb "KEY",0,"WORD",0 : the key in amber, its word in cream 36 pixels to the right
kd:     pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      (s6_ty),a
        push    de
        ld      (s6_tx),de
        ld      a,2
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      de,500
        ld      (s6_lim),de
        call    kd_s
        pop     de
        push    hl
        ld      hl,28
        add     hl,de
        ld      (s6_tx),hl
        ld      a,1
        ld      (s6_fg),a
        pop     hl
        call    kd_s
        jp      (hl)
kd_s:   push    hl
kd_e:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,kd_e
        ex      (sp),hl
        call    s6_text
        pop     hl
        ret

; the selection moved: br_osel, br_otop (before) -> redraw the changed rows, the bar and the foot
s6_upd: ld      hl,(br_top)
        ld      de,(br_otop)
        or      a
        sbc     hl,de
        jr      nz,su_all
        ; cursor only: the old and the new row
        ld      hl,(br_osel)
        call    su_row
        ld      hl,(br_sel)
        call    su_row
        jr      su_end
su_all: call    s6_rows
su_end: call    s6_bar
        jp      s6_foot

; HL = entry index -> redraw its row when it is on screen
su_row: ld      de,(br_top)
        or      a
        sbc     hl,de
        ret     c
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      9
        ret     nc
        jp      s6_row


; the name of the record HL (type, name): the cartridge's long / Korean name when there is one, else the 8.3 name -> s6_u8
; (s6_tx s6_ty s6_fg s6_bg s6_lim set)
s6_nm:  ld      a,(hl)
        ld      (bl_ty),a
        inc     hl
        push    hl
        ld      a,(VC_CAPS)
        and     4
        jr      z,nm_a
        ld      a,(br_host)
        or      a
        jr      z,nm_v
        cp      2
        jr      nz,nm_a
        ld      de,13                   ; USB: only names with the "long / non-ASCII" mark (bit 7 of the item number)
        add     hl,de
        inc     hl
        bit     7,(hl)
        jr      z,nm_a
nm_v:   pop     hl
        push    hl
        call    VK_NAME
        jr      c,nm_a
        pop     hl
        ld      hl,NMBUF
        jp      s6_u8
nm_a:   pop     hl
        jp      s6_u8
NMBUF   equ     7D80h

; ---- the drive popup (vc.asm: the list of drives dp_n, dp_id, dp_nm, dp_sel, dp_cur is theirs; this draws it, over the page) ----
DPS     equ     7000h
dp_n    equ     DPS+0
dp_sel  equ     DPS+1
dp_cur  equ     DPS+2
dp_id   equ     DPS+16                  ; ids: 0..7 DOS drive A:..H:, 80h+n USB drive n
dp_nm   equ     DPS+32                  ; names, 24 bytes each
PX      equ     132                     ; popup x (multiple of 4), width 244
PY      equ     30
PRH     equ     12                      ; row height

s6_pop: ld      a,(dp_n)                ; H = 13 title + 2 + 12 * n + 18 footer
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de                   ; 3n
        add     hl,hl
        add     hl,hl                   ; 12n
        ld      de,13+2+18
        add     hl,de
        ld      (u_tmp),hl              ; the popup height
        ; background, frame, title bar
        ld      (s6_rh),hl
        ld      hl,PX
        ld      (s6_rx),hl
        ld      hl,PY
        ld      (s6_ry),hl
        ld      hl,244
        ld      (s6_rw),hl
        xor     a
        ld      (s6_rc),a
        call    s6_fill
        ld      hl,PX
        ld      (b_x),hl
        ld      hl,PY
        ld      (b_y),hl
        ld      hl,244
        ld      (b_w),hl
        ld      hl,(u_tmp)
        ld      (b_h),hl
        ld      a,1
        ld      (b_c),a
        call    pp_box
        call    s6_rect
        defw    PX+2,PY+2,240,13
        defb    3
        ld      a,(dp_cur)              ; V1.11.16: 0FFh = the SCREEN list of the settings page (the main program fills dp_n, dp_id, dp_nm), else the drives
        inc     a
        jr      z,pp_ts
        call    s6_l
        defw    PX+8
        defb    PY+4,0,3
        defb    "DRIVE",0,"드라이브",0
        jr      pp_te
pp_ts:  call    s6_l
        defw    PX+8
        defb    PY+4,0,3
        defb    "SCREEN",0,"화면",0
pp_te:
        ; the entries
        xor     a
        ld      (u_i),a
pp_l:   ld      hl,dp_n
        ld      a,(u_i)
        cp      (hl)
        jp      nc,pp_foot
        call    pp_row
        ld      hl,u_i
        inc     (hl)
        jr      pp_l
pp_foot:ld      a,(dp_n)                ; footer y = PY + 2 + 13 + 2 + 12 n + 3
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        ld      de,PY+2+13+2+3
        add     hl,de
        ld      a,l
        ld      (u_ty),a
        ld      (s6_ty),a
        call    s6_ft
        ret


; the footer (u_ty = y of its text): keys in amber, words in cream.  Labels: English text, 0, UTF-8 text, 0
s6_ft:  ld      hl,PX+8
        ld      de,pf_k1
        ld      a,2
        call    pp_lab
        ld      hl,PX+44
        ld      de,pf_w1
        ld      a,1
        call    pp_lab
        ld      hl,PX+98
        ld      de,pf_k2
        ld      a,2
        call    pp_lab
        ld      hl,PX+122
        ld      de,pf_w2
        ld      a,1
        call    pp_lab
        ld      hl,PX+152
        ld      de,pf_k3
        ld      a,2
        call    pp_lab
        ld      hl,PX+176
        ld      de,pf_w3
        ld      a,1
        jp      pp_lab
pf_k1:  defb    "UP/DN",0,"↑↓",0
pf_w1:  defb    "SELECT",0,"고르기",0
pf_k2:  defb    "RET",0,"RET",0
pf_w2:  defb    "GO",0,"이동",0
pf_k3:  defb    "ESC",0,"ESC",0
pf_w3:  defb    "CLOSE",0,"닫기",0

; HL = x, DE = label (English, 0, UTF-8, 0), A = colour, u_ty = text y: drawn on navy
pp_lab: ld      (s6_tx),hl
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      a,(u_ty)
        ld      (s6_ty),a
        ld      hl,PX+240
        ld      (s6_lim),hl
        ex      de,hl
        jr      pp_t2
; HL = two strings (English, UTF-8): the UTF-8 one when the cartridge draws text (s6_tx s6_ty s6_fg s6_bg s6_lim s6_al set)
pp_t2:  ld      a,(VC_CAPS)
        and     4
        jp      nz,pp_k
        jp      s6_u8
pp_k:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,pp_k
        jp      s6_u8

; one entry: u_i = index
pp_row: ld      a,(u_i)                 ; y = PY + 2 + 13 + 2 + 12 * i
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        ld      de,PY+2+13+2
        add     hl,de
        ld      a,l
        ld      (u_ty),a
        ld      (s6_ry),hl
        ld      a,(dp_sel)
        ld      c,a
        ld      a,(u_i)
        cp      c
        ld      a,0
        jr      nz,pr_a
        ld      a,3
pr_a:   ld      (u_bg),a
        ld      (u_sel),a
        ld      (s6_rc),a
        ld      hl,PX+4
        ld      (s6_rx),hl
        ld      hl,236
        ld      (s6_rw),hl
        ld      hl,PRH
        ld      (s6_rh),hl
        call    s6_fill                 ; the row bar
        ; the drive id
        ld      a,(u_i)
        ld      e,a
        ld      d,0
        ld      hl,dp_id
        add     hl,de
        ld      a,(hl)
        ld      (u_ext),a               ; id
        ld      a,(dp_cur)
        inc     a
        jp      z,pr_scr                ; V1.11.16: a SCREEN entry (no tag, the name at the left edge)
        ; tag: amber for DOS drives, cyan for USB (x PX+8, 32 wide, h 10)
        ld      hl,PX+8
        ld      (s6_rx),hl
        ld      hl,32
        ld      (s6_rw),hl
        ld      hl,10
        ld      (s6_rh),hl
        ld      a,(u_ty)
        inc     a
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      a,(u_ext)
        bit     7,a
        ld      a,2
        jr      z,pr_t
        ld      a,3
pr_t:   ld      (s6_rc),a
        ld      (u_tmp),a               ; the tag colour = text background
        call    s6_fill
        ld      a,(u_ty)
        add     a,2
        ld      (s6_ty),a
        xor     a
        ld      (s6_fg),a
        ld      (s6_al),a
        ld      a,(u_tmp)
        ld      (s6_bg),a
        ld      hl,PX+12
        ld      (s6_tx),hl
        ld      hl,PX+40
        ld      (s6_lim),hl
        ld      a,(u_ext)
        bit     7,a
        jr      nz,pr_u
        add     a,'A'
        ld      hl,BR_STR
        ld      (hl),a
        inc     hl
        ld      (hl),':'
        inc     hl
        ld      (hl),0
        jr      pr_n
pr_u:   and     7Fh
        add     a,'0'
        ld      hl,BR_STR
        ld      (hl),'U'
        inc     hl
        ld      (hl),'S'
        inc     hl
        ld      (hl),'B'
        inc     hl
        ld      (hl),a
        inc     hl
        ld      (hl),0
pr_n:   ld      hl,BR_STR
        call    s6_text
        ; the name of a USB drive (without "Drive n ")
        ld      a,(u_ext)
        bit     7,a
        jr      z,pr_cur
        ld      a,(u_i)
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; 24 * i
        ld      de,dp_nm
        add     hl,de
        ld      a,(hl)
        cp      'D'
        jr      nz,pr_nn
        ld      de,8
        add     hl,de
pr_nn:  push    hl
        ld      a,(u_ty)
        add     a,2
        ld      (s6_ty),a
        ld      a,(u_sel)
        or      a
        ld      a,1
        jr      z,pr_f
        xor     a
pr_f:   ld      (s6_fg),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        ld      hl,PX+48
        ld      a,(dp_cur)
        inc     a
        jr      nz,pr_x
        ld      hl,PX+8                 ; V1.11.16: a SCREEN entry has no tag: the name starts at the left edge
pr_x:   ld      (s6_tx),hl
        ld      hl,PX+200
        ld      (s6_lim),hl
        pop     hl
        call    s6_u8
pr_cur: ; the drive the list shows
        ld      a,(u_ext)
        ld      hl,dp_cur
        cp      (hl)
        ret     nz
        ld      a,(u_ty)
        add     a,2
        ld      (s6_ty),a
        ld      a,(u_sel)
        or      a
        ld      a,2
        jr      z,pr_g
        xor     a
pr_g:   ld      (s6_fg),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        xor     a
        ld      (s6_al),a
        ld      hl,PX+204
        ld      (s6_tx),hl
        ld      hl,PX+240
        ld      (s6_lim),hl
        ld      hl,pr_now
        jp      pp_t2
pr_now: defb    "NOW",0,"현재",0

; V1.11.16: one entry of the SCREEN list: u_i = index, u_ext = id (bit 6 = the SCREEN set now), the name 24 * i bytes into dp_nm; then the drive code draws the name
;   (no tag) and, when u_ext = dp_cur = 0FFh, "NOW"
pr_scr: ld      a,(u_ext)
        bit     6,a
        jr      z,ps_n
        ld      a,0FFh
        ld      (u_ext),a
ps_n:   xor     a
        ld      (s6_al),a
        ld      a,(u_i)
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,hl                   ; 24 * i
        ld      de,dp_nm
        add     hl,de
        jp      pr_nn


; ---- the settings page (S key in the list): set_sel = the item, vsc / show_fps / rep = the values (browser.inc owns the keys) ----
s6_set: call    s6_init
        call    hdr1
        call    s6_l
        defw    60
        defb    3,2,0
        defb    "SETTINGS",0,"설정",0
        call    s6_rect
        defw    0,13,512,1
        defb    3
        xor     a
        ld      (u_i),a
ss_l:   ld      a,(u_i)
        ld      e,a
        ld      d,0
        ld      hl,ss_y
        add     hl,de
        ld      a,(hl)
        ld      (u_ext),a               ; y of the item
        ; label (amber)
        add     a,2
        ld      (u_ty),a
        ld      a,(u_i)
        add     a,a
        ld      e,a
        ld      hl,ss_lab
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      hl,20
        ld      a,2
        call    pp_lab2
        ; value band: selected = cream bar, else a cyan frame
        ld      a,(set_sel)
        ld      hl,u_i
        cp      (hl)
        ld      a,0
        jr      nz,ss_n
        ld      a,1
ss_n:   ld      (u_bg),a
        ld      a,(u_ext)
        add     a,16
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      (b_y),hl
        ld      hl,20
        ld      (s6_rx),hl
        ld      (b_x),hl
        ld      hl,300
        ld      (s6_rw),hl
        ld      (b_w),hl
        ld      hl,16
        ld      (s6_rh),hl
        ld      (b_h),hl
        ld      a,(u_bg)
        ld      (s6_rc),a
        call    s6_fill
        ld      a,(u_bg)
        or      a
        jr      nz,ss_t
        ld      a,3
        ld      (b_c),a
        call    pp_box
ss_t:   ; value text
        ld      a,(u_i)
        or      a
        jr      nz,ss_1
        ld      a,(vsc)                 ; names of 10 bytes
        ld      c,a
        add     a,a
        add     a,a
        add     a,c
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,s_vsc
        add     hl,bc
        jr      ss_v
ss_1:   cp      1
        jr      nz,ss_2
        ld      a,(show_fps)
        or      a
        ld      hl,s_off
        jr      z,ss_v
        ld      hl,s_on
        jr      ss_v
ss_2:   cp      2
        jr      nz,ss_3
        ld      a,(rep)
        add     a,a
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,s_rep
        add     hl,bc
        jr      ss_v
ss_3:   ld      a,(fitm)
        add     a,a
        add     a,a
        add     a,a
        add     a,a                     ; 16 bytes per name (main)
        ld      c,a
        ld      b,0
        ld      hl,s_fit
        add     hl,bc
ss_v:   push    hl
        ld      a,(u_ext)
        add     a,19
        ld      (s6_ty),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        or      a
        ld      a,1
        jr      z,ss_f
        xor     a
ss_f:   ld      (s6_fg),a
        xor     a
        ld      (s6_al),a
        ld      hl,30
        ld      (s6_tx),hl
        ld      hl,310
        ld      (s6_lim),hl
        pop     hl
        call    s6_u8
        ld      hl,u_i
        inc     (hl)
        ld      a,(hl)
        cp      4
        jp      c,ss_l
        ; key hints
        ld      a,190
        ld      (u_ty),a
        ld      hl,8
        ld      de,pf_k1
        ld      a,2
        call    pp_lab2
        ld      hl,44
        ld      de,pf_w1
        ld      a,1
        call    pp_lab2
        ld      hl,132
        ld      de,pf_k2
        ld      a,2
        call    pp_lab2
        ld      hl,156
        ld      de,ss_w2
        ld      a,1
        call    pp_lab2
        ld      hl,252
        ld      de,pf_k3
        ld      a,2
        call    pp_lab2
        ld      hl,276
        ld      de,ss_w3
        ld      a,1
        jp      pp_lab2

; like pp_lab, the text y is u_ty
pp_lab2:jp      pp_lab
ss_y:   defb    30,66,102,138
ss_lab: defw    ss_l0,ss_l1,ss_l2,s_fitl
ss_l0:  defb    "MP4 SCREEN",0,"MP4 화면",0
ss_l1:  defb    "SHOW FPS",0,"FPS 표시",0
ss_l2:  defb    "REPEAT",0,"반복",0
ss_w2:  defb    "CHANGE",0,"바꾸기",0
ss_w3:  defb    "BACK",0,"뒤로",0

        defs    5000h+0FFEh-$           ; V1.11.21: the image is 4096 bytes; the last two are the build stamp (checked by X86MV.COM in mod_load)
        defw    BSTAMP
