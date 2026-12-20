; ============================================================
;  s6ui.asm - X86MVUI.BIN: the SCREEN 6 (512 x 212, 4 colours) look of the X86MV file list (the list itself is still browser.inc)
;  read to 5000h by X86MV.COM; entry table: +0 full page, +3 selection moved, +6 drive popup
;  build: pasmo --bin s6ui.asm X86MVUI.BIN   (s6syms.inc = symbols of X86MV.COM)
; ============================================================
        org     5000h
        include "s6syms.inc"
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
rowy:   defb    47,60,73,86,99,112,125,138,151

; the whole page
s6_show:
        call    s6_init
        call    s6_frame
        call    s6_rows
        call    s6_bar
        jp      s6_foot

s6_frame:
        call    s6_rect
        defw    0,12,512,2
        defb    3
        call    s6_l
        defw    8
        defb    1,3,0
        defb    "X86MV",0,"X86MV",0
        call    s6_l
        defw    64
        defb    1,2,0
        defb    "FILE BROWSER",0,"파일 브라우저",0
        ; item count at the right edge: "N ITEMS" / "N개"
        ld      hl,BR_STR
        ex      de,hl
        ld      hl,(br_cnt)
        call    utoa
        ld      a,(VC_CAPS)
        and     4
        ld      hl,s_items7
        ld      bc,7
        jr      z,fr_i
        ld      hl,s_itemsk
        ld      bc,4
fr_i:   ldir
        ld      a,2
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      a,1
        ld      (s6_ty),a
        ld      hl,456
        ld      (s6_tx),hl
        ld      hl,500
        ld      (s6_lim),hl
        ld      hl,BR_STR
        call    s6_u8
        ; path box
        call    s6_box
        defw    4,15,504,15
        defb    3
        call    s6_path
        ; column header box and list box
        call    s6_box
        defw    4,30,486,15
        defb    3
        call    s6_l
        defw    26
        defb    32,2,0
        defb    "NAME",0,"이름",0
        call    s6_l
        defw    300
        defb    32,2,0
        defb    "FMT",0,"형식",0
        call    s6_l
        defw    380
        defb    32,2,0
        defb    "SCREEN",0,"화면",0
        call    s6_box
        defw    4,45,486,124
        defb    3
        call    s6_box
        defw    494,45,16,124
        defb    3
        ret
s_items7:defb   " ITEMS",0
s_itemsk:defb   "개",0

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
pa_t:   ld      hl,10
        ld      (s6_tx),hl
        ld      a,17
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
        xor     a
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
        jr      z,sw_f
        ld      hl,s_dir
        ld      (u_ext),hl
        call    s6_setrow
        ld      hl,300
        ld      (s6_tx),hl
        ld      hl,60
        ld      (s6_lim),hl
        ld      hl,s_dir
        ld      a,(VC_CAPS)
        and     4
        jp      z,s6_u8
        ld      hl,s_dirk
        jp      s6_u8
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
        call    s6_setrow
        ld      hl,300
        ld      (s6_tx),hl
        ld      hl,70
        ld      (s6_lim),hl
        ld      hl,BR_STR
        call    s6_u8
        ; the SCREEN number from the third letter of MV?
        ld      a,(BR_STR)
        and     0DFh
        cp      'M'
        ret     nz
        ld      a,(BR_STR+1)
        and     0DFh
        cp      'V'
        ret     nz
        ld      a,(BR_STR+2)
        cp      'a'
        jr      c,sw_u
        and     0DFh
sw_u:   ld      hl,s_scr
        ld      b,8
sw_s:   cp      (hl)
        inc     hl
        jr      z,sw_s1
        inc     hl
        inc     hl
        inc     hl
        djnz    sw_s
        ret
sw_s1:  ld      de,BR_STR
        ldi
        ldi
        ldi
        call    s6_setrow
        ld      hl,380
        ld      (s6_tx),hl
        ld      hl,40
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_u8
s_dir:  defb    "DIR",0
s_dirk: defb    "폴더",0
; third letter, then "NN" + 0 (3 bytes: digits and the terminator)
s_scr:  defb    '2',"2",0,0, '5',"5",0,0, '6',"6",0,0, '7',"7",0,0
        defb    '8',"8",0,0, 'A',"10",0, 'B',"11",0, 'C',"12",0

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
        ld      hl,8
        ld      (s6_rx),hl
        ld      hl,480
        ld      (s6_rw),hl
        ld      hl,13
        ld      (s6_rh),hl
        ld      a,(u_bg)
        ld      (s6_rc),a
        jp      s6_fill

; scroll bar: track + thumb slot (bl_th from main, 0FFh = no thumb)
s6_bar: call    br_calc_th
        call    s6_rect
        defw    496,47,12,119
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
        ld      a,171
        ld      (s6_ty),a
        ld      de,8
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
        ld      a,172
        ld      (s6_ty),a
        ld      hl,504
        ld      (s6_tx),hl
        ld      hl,BR_STR
        call    s6_ta
sf_k:   ; key buttons
        call    s6_box
        defw    4,187,100,15
        defb    3
        call    s6_l
        defw    10
        defb    189,1,0
        defb    "RET PLAY",0,"RET 재생",0
        call    s6_box
        defw    108,187,100,15
        defb    3
        call    s6_l
        defw    114
        defb    189,1,0
        defb    "D DRIVES",0,"D 드라이브",0
        call    s6_box
        defw    212,187,76,15
        defb    3
        call    s6_l
        defw    218
        defb    189,1,0
        defb    "BS UP",0,"BS 위로",0
        call    s6_box
        defw    292,187,88,15
        defb    3
        call    s6_l
        defw    298
        defb    189,1,0
        defb    "S SETUP",0,"S 설정",0
        call    s6_box
        defw    384,187,84,15
        defb    3
        call    s6_l
        defw    390
        defb    189,1,0
        defb    "ESC QUIT",0,"ESC 끝내기",0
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
NMBUF   equ     7D50h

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
        call    s6_l
        defw    PX+8
        defb    PY+4,0,3
        defb    "DRIVE",0,"드라이브",0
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

; frame without the "box" call convention (b_x.. set)
pp_box: ld      hl,(b_x)
        ld      (s6_rx),hl
        ld      hl,(b_y)
        ld      (s6_ry),hl
        ld      hl,(b_w)
        ld      (s6_rw),hl
        ld      hl,2
        ld      (s6_rh),hl
        ld      a,(b_c)
        ld      (s6_rc),a
        call    s6_fill
        ld      hl,(b_y)
        ld      de,(b_h)
        add     hl,de
        dec     hl
        dec     hl
        ld      (s6_ry),hl
        call    s6_fill
        ld      hl,(b_y)
        ld      (s6_ry),hl
        ld      hl,(b_h)
        ld      (s6_rh),hl
        ld      hl,2
        ld      (s6_rw),hl
        call    s6_fill
        ld      hl,(b_x)
        ld      de,(b_w)
        add     hl,de
        dec     hl
        dec     hl
        ld      (s6_rx),hl
        jp      s6_fill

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
        ld      a,1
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
        ld      (s6_tx),hl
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


; ---- the settings page (S key in the list): set_sel = the item, vsc / show_fps / rep = the values (browser.inc owns the keys) ----
s6_set: call    s6_init
        call    s6_rect
        defw    0,12,512,2
        defb    3
        call    s6_l
        defw    8
        defb    1,3,0
        defb    "X86MV",0,"X86MV",0
        call    s6_l
        defw    64
        defb    1,2,0
        defb    "SETTINGS",0,"설정",0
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
ss_2:   ld      a,(rep)
        add     a,a
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,s_rep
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
        cp      3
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
ss_y:   defb    40,88,136
ss_lab: defw    ss_l0,ss_l1,ss_l2
ss_l0:  defb    "MP4 SCREEN",0,"MP4 화면",0
ss_l1:  defb    "SHOW FPS",0,"FPS 표시",0
ss_l2:  defb    "REPEAT",0,"반복",0
ss_w2:  defb    "CHANGE",0,"바꾸기",0
ss_w3:  defb    "BACK",0,"뒤로",0
