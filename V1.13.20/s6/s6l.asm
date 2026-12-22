; ============================================================
;  s6l.asm - X86MVL.OVL (V1.13.19): the list view (the default), the new title bar and the settings dropdown with the view item
;  1536 bytes at OFS_L of X86MV.OVL, read to 9900h by the list module (s6_ldt); entry table: +0 rows, +3 scroll bar, +6 selection moved,
;  +9 key (C = 0 up, 1 down, 2 page up, 3 page down), +12 title bar, +15 settings dropdown
; ============================================================
        org     9900h
L_BASE  equ     9900h
        include "s6syms.inc"
        include "s6uisyms.inc"
        include "s6tsyms.inc"
        include "stampm.inc"
        include "s6vars.inc"
C_WHITE equ     0                       ; palette numbers (see s6core.asm): 0 page, 1 bright text, 2 blue, 3 yellow, 4 panel, 5 grey, 6 mid
C_BLACK equ     1
C_BLUE  equ     2
C_YELL  equ     3
C_PANEL equ     4
C_GREY  equ     5
C_MID   equ     6
C_ORNG  equ     8
C_TEAL  equ     10
C_TOP   equ     14                      ; V1.13.19: the title bar and the left panel have colours of their own (s6pal.inc 14 and 13)
C_SIDE  equ     13
BR_STR  equ     7F90h
T_DD    equ     4009h
LROWS   equ     11                      ; the rows of the list (14 pixels each, from y 16)
LY0     equ     16

        jp      l_rows
        jp      l_bar
        jp      l_upd
        jp      l_gm
        jp      l_frame
        jp      l_set

; ======================= the rows =======================
l_rows: call    l_fit                   ; the selection must be inside the rows (a full redraw may come from the tiles)
        call    s6_rect                 ; the gap under the rows
        defw    76,170,272,14
        defb    C_WHITE
        xor     a
lr_l:   push    af
        call    l_row
        pop     af
        inc     a
        cp      LROWS
        jr      c,lr_l
; the full name of the selected entry in a strip under the rows
l_strip:ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        call    s6_rect
        defw    76,184,432,13
        defb    C_MID
        ld      hl,(br_sel)
        call    br_entaddr
        ld      (u_ent),hl
        ld      a,C_BLACK
        ld      (u_fg),a
        ld      a,C_MID
        ld      (u_bg),a
        ld      a,184
        ld      (u_ty),a
        call    s6_setrow
        ld      hl,82
        ld      (s6_tx),hl
        ld      hl,422                  ; V1.13.20: width: 82..503
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        jp      l_detail                ; the panel of the selected entry (V1.13.19)

; A = row 0..LROWS-1: the entry br_top + A (or an empty row)
l_row:  ld      (u_i),a
        ld      b,a
        ld      a,LY0
        inc     b
        jr      lw_t
lw_y:   add     a,14
lw_t:   djnz    lw_y
        ld      (u_ty),a
        ld      hl,(br_top)
        ld      a,(u_i)
        ld      e,a
        ld      d,0
        add     hl,de
        ld      (u_idx),hl
        ld      a,C_WHITE               ; the colours: the selected row blue, the others in turn dark / panel
        ld      b,C_BLACK
        ld      hl,(u_idx)
        ld      de,(br_sel)
        or      a
        sbc     hl,de
        jr      nz,lw_n
        ld      a,C_BLUE
        ld      b,C_WHITE
        jr      lw_c
lw_n:   ld      hl,u_i
        bit     0,(hl)
        jr      z,lw_c
        ld      a,C_PANEL
lw_c:   ld      (u_bg),a
        ld      a,b
        ld      (u_fg),a
        ld      hl,76                   ; the plate
        ld      (s6_rx),hl
        ld      a,(u_ty)
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,264
        ld      (s6_rw),hl
        ld      hl,14
        ld      (s6_rh),hl
        ld      a,(u_bg)
        ld      (s6_rc),a
        call    s6_fill
        ld      hl,(u_idx)
        ld      de,(br_cnt)
        or      a
        sbc     hl,de
        ret     nc                      ; an empty row
        ld      hl,(u_idx)
        call    br_entaddr
        ld      (u_ent),hl
        call    l_fmt                   ; the colour of its format: the stripe at the left and the icon
        ld      a,(u_ty)
        ld      e,a
        ld      hl,76
        ld      bc,3*256+14
        ld      a,(ld_c)
        call    l_r
        ld      a,(u_ty)
        add     a,4
        ld      e,a
        ld      hl,84
        ld      bc,8*256+6              ; a folder 8 wide, a film 6 wide
        ld      a,(ld_t)
        cp      2
        jr      nz,lw_i
        ld      b,6
lw_i:   ld      a,(ld_c)
        call    l_r
        call    s6_setrow               ; the name
        ld      hl,96
        ld      (s6_tx),hl
        ld      hl,238                  ; V1.13.20: s6_lim is a WIDTH from s6_tx (96..333)
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        ld      a,(ld_t)                ; the size of a film on a DOS drive at the right end
        cp      2
        ret     nz
        ld      hl,336
; the size of the film u_ent right aligned at x = HL (row colours u_fg / u_bg, u_ty); nothing when it is not known
l_size: ld      (ls_x),hl
        ld      a,(t_ok)
        or      a
        ret     z
        ld      a,(br_host)
        or      a
        ret     nz
        ld      hl,(u_ent)
        ld      de,14
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        ret     z
        ld      (u_sz),de
        ld      a,' '
        ld      (BR_STR),a
        ld      de,BR_STR+1
        call    sz_fmt
        ld      a,' '
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      a,1
        ld      (s6_al),a
        ld      hl,(ls_x)
        ld      (s6_tx),hl
        ld      hl,BR_STR
        jp      s6_u8
ls_x:   defw    0

; a rectangle: HL = x, E = y, B = width, C = height (all below 256), A = colour
l_r:    ld      (s6_rc),a
        ld      (s6_rx),hl
        ld      l,e
        ld      h,0
        ld      (s6_ry),hl
        ld      l,b
        ld      h,0
        ld      (s6_rw),hl
        ld      l,c
        ld      h,0
        ld      (s6_rh),hl
        jp      s6_fill

; the record u_ent -> ld_t = its type (2 = a film), ld_i = 0 folder, 1..9 = MV2 MV5 MV6 MV7 MV8 MVA MVB MVC MP4, ld_c = the colour of that (as the dots of the left panel)
l_fmt:  ld      hl,(u_ent)
        ld      a,(hl)
        ld      (ld_t),a
        ld      b,0
        cp      2
        jr      nz,lf_x
        inc     hl
        ld      c,12
lf_s:   ld      a,(hl)
        or      a
        jr      z,lf_n
        inc     hl
        cp      '.'
        jr      z,lf_e
        dec     c
        jr      nz,lf_s
lf_n:   ld      b,9                     ; no .MV?: the MP4 colour
        jr      lf_x
lf_e:   ld      a,(hl)
        cp      'M'
        jr      nz,lf_n
        inc     hl
        ld      a,(hl)
        cp      'V'
        jr      nz,lf_n
        inc     hl
        ld      a,(hl)                  ; the 3rd letter
        ld      hl,lf_t
        ld      b,1
        ld      d,8
lf_m:   cp      (hl)
        jr      z,lf_x
        inc     hl
        inc     b
        dec     d
        jr      nz,lf_m                 ; not found: B = 9
lf_x:   ld      a,b
        ld      (ld_i),a
        ld      hl,s_dc
        ld      e,a
        ld      d,0
        add     hl,de
        or      a
        ld      a,C_YELL                ; a folder: yellow
        jr      z,lf_c
        ld      a,(hl)
lf_c:   ld      (ld_c),a
        ret
lf_t:   defb    '2','5','6','7','8','A','B','C'
ld_t:   defb    0
ld_i:   defb    0
ld_c:   defb    0
l_lb:   defb    "FOLDER",0,0,0,0
        defb    "SCREEN 2",0,0
        defb    "SCREEN 5",0,0
        defb    "SCREEN 6",0,0
        defb    "SCREEN 7",0,0
        defb    "SCREEN 8",0,0
        defb    "SCREEN 10",0
        defb    "SCREEN 11",0
        defb    "SCREEN 12",0
        defb    "MP4",0,0,0,0,0,0,0

; ======================= the panel of the selected entry (x 352..507, y 16..181) =======================
l_detail:
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        call    br_entaddr
        ld      (u_ent),hl
        call    l_fmt
        call    s6_rect
        defw    352,16,156,166
        defb    C_PANEL
        call    s6_rect                 ; the picture block (the cartridge's thumbnail could come here later)
        defw    356,20,148,56
        defb    C_WHITE
        ld      a,(ld_c)
        ld      hl,356
        ld      e,20
        ld      bc,4*256+56
        call    l_r                     ; the colour stripe
        ld      a,(ld_t)
        cp      2
        jr      nz,ld_f
        ld      d,0                     ; a film: the play sign, 10 steps of 2 lines
ld_p:   ld      a,d
        cp      5
        jr      c,ld_q
        ld      a,9
        sub     d
ld_q:   inc     a
        add     a,a
        ld      b,a                     ; width 2..10..2
        ld      a,d
        add     a,a
        add     a,38
        ld      e,a
        ld      c,2
        ld      hl,418
        ld      a,C_BLACK
        push    de
        call    l_r
        pop     de
        inc     d
        ld      a,d
        cp      10
        jr      c,ld_p
        jr      ld_x
ld_f:   ld      a,(ld_c)                ; a folder: a big folder sign
        ld      hl,404
        ld      e,36
        ld      bc,40*256+24
        call    l_r
        ld      a,(ld_c)
        ld      hl,404
        ld      e,32
        ld      bc,16*256+4
        call    l_r
ld_x:   ld      a,(ld_c)                ; the chip: the format (SCREEN n / MP4 / FOLDER)
        ld      hl,356
        ld      e,82
        ld      bc,70*256+12
        call    l_r
        ld      a,C_WHITE
        ld      (u_fg),a
        ld      a,(ld_c)
        ld      (u_bg),a
        ld      a,81
        ld      (u_ty),a
        call    s6_setrow
        ld      hl,360
        ld      (s6_tx),hl
        ld      hl,424
        ld      (s6_lim),hl
        ld      a,(ld_i)
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,hl
        add     hl,de
        add     hl,hl                   ; 10 * index
        ld      de,l_lb
        add     hl,de
        call    s6_u8
        ld      a,C_PANEL               ; the size at the right end of the chip line
        ld      (u_bg),a
        ld      a,C_BLACK
        ld      (u_fg),a
        ld      a,(ld_t)
        cp      2
        jr      nz,ld_n
        ld      hl,502
        call    l_size
ld_n:   ld      a,C_PANEL               ; the name (the strip under the panel has all of it)
        ld      (u_bg),a
        ld      a,C_BLACK
        ld      (u_fg),a
        ld      a,99
        ld      (u_ty),a
        call    s6_setrow
        ld      hl,358
        ld      (s6_tx),hl
        ld      hl,146                  ; V1.13.20: width: 358..503
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        ld      a,C_BLUE                ; the button
        ld      hl,356
        ld      e,160
        ld      bc,148*256+14
        call    l_r
        ld      a,(ld_t)
        cp      2
        jr      nz,ld_o
        call    s6_l
        defw    404
        defb    161,C_WHITE,C_BLUE
        defb    "ENTER PLAY",0,"ENTER 재생",0
        ret
ld_o:   call    s6_l
        defw    404
        defb    161,C_WHITE,C_BLUE
        defb    "ENTER OPEN",0,"ENTER 열기",0
        ret
; ======================= the scroll bar (x 506, y 16..179) =======================
l_bar:  call    s6_rect
        defw    342,LY0,4,164
        defb    C_PANEL
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      (u_tmp),hl
        ld      de,LROWS+1
        or      a
        sbc     hl,de
        ld      hl,164                  ; every entry fits: the thumb fills the bar
        ld      de,0
        jr      c,lb_d
        ld      hl,164*LROWS
        ld      de,(u_tmp)
        call    div16
        ld      a,l
        cp      6
        jr      nc,lb_1
        ld      a,6
lb_1:   ld      (sb_h),a
        ld      hl,(br_top)
        ld      a,164
        call    mulA
        ld      de,(u_tmp)
        call    div16
        ld      a,(sb_h)
        ld      c,a
        ld      a,164
        sub     c
        cp      l
        jr      nc,lb_2
        ld      l,a
lb_2:   ld      e,l
        ld      d,0
        ld      a,(sb_h)
        ld      l,a
        ld      h,0
lb_d:   ld      (s6_rh),hl
        ld      hl,LY0
        add     hl,de
        ld      (s6_ry),hl
        ld      a,C_BLUE
        ld      (s6_rc),a
        ld      hl,342
        ld      (s6_rx),hl
        ld      hl,4
        ld      (s6_rw),hl
        jp      s6_fill

; ======================= the selection moved =======================
l_upd:  ld      hl,(br_top)
        ld      de,(br_otop)
        or      a
        sbc     hl,de
        jr      nz,lu_all
        ld      hl,(br_osel)            ; only the cursor: the old and the new row
        call    lu_row
        ld      hl,(br_sel)
        call    lu_row
        call    l_strip
        jp      s6_info
lu_all: call    l_rows
        call    l_bar
        jp      s6_info
lu_row: ld      de,(br_top)
        or      a
        sbc     hl,de
        ret     c
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      LROWS
        ret     nc
        jp      l_row

; C = 0 up, 1 down, 2 left (a page up), 3 right (a page down)
l_gm:   ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        ld      (br_osel),hl
        ld      de,(br_top)
        ld      (br_otop),de
        ld      a,c
        or      a
        jr      z,lg_u
        dec     a
        jr      z,lg_d
        dec     a
        jr      z,lg_l
        ld      de,LROWS                ; page down
        add     hl,de
        jr      lg_c
lg_d:   inc     hl
lg_c:   ld      de,(br_cnt)             ; not past the last entry
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,lg_s
        ld      hl,(br_cnt)
        dec     hl
        jr      lg_s
lg_l:   ld      de,LROWS                ; page up
        or      a
        sbc     hl,de
        jr      nc,lg_s
        ld      hl,0
        jr      lg_s
lg_u:   ld      a,h
        or      l
        ret     z
        dec     hl
lg_s:   ld      (br_sel),hl
        call    l_fit
        jp      l_upd
; br_top so that the selected entry is one of the rows shown
l_fit:  ld      hl,(br_sel)
        ld      de,(br_top)
        or      a
        sbc     hl,de
        jr      nc,lf_b
        ld      hl,(br_sel)             ; above the first row shown
        ld      (br_top),hl
        ret
lf_b:   ld      de,LROWS
        or      a
        sbc     hl,de
        ret     c
        ld      hl,(br_sel)             ; below the last row shown
        ld      de,LROWS-1
        or      a
        sbc     hl,de
        ld      (br_top),hl
        ret

; ======================= the title bar: chips like the help bar =======================
l_frame:call    s6_rect                 ; the left panel (before the panel pills of s6_side)
        defw    0,15,76,183
        defb    C_SIDE
        call    s6_rect
        defw    0,0,512,14
        defb    C_TOP
        call    s6_rect
        defw    0,14,512,1
        defb    C_MID
        call    s6_rect
        defw    4,1,46,12
        defb    C_BLUE
        call    s6_l
        defw    9
        defb    2,C_WHITE,C_BLUE
        defb    "X86MV",0,"X86MV",0
        call    s6_rect                 ; the path on a teal chip, the arrow of D behind it
        defw    56,1,76,12
        defb    C_YELL
        call    s6_path
        ld      hl,60
        ld      (s6_tx),hl
        ld      a,2
        ld      (s6_ty),a
        ld      a,C_WHITE
        ld      (s6_fg),a
        ld      a,C_YELL
        ld      (s6_bg),a
        xor     a
        ld      (s6_al),a
        ld      hl,68                   ; V1.13.20: width: 60..127 (the path chip)
        ld      (s6_lim),hl
        ld      hl,BR_STR
        call    s6_u8
        ld      hl,138
        call    t_tri
        ld      hl,500
        ld      (s6_lim),hl
        call    s6_rect                 ; the settings on an orange chip
        defw    300,1,46,12
        defb    C_ORNG
        call    s6_l
        defw    304
        defb    2,C_WHITE,C_ORNG
        defb    "SETUP",0,"설정",0
        ld      hl,352
        call    t_tri
        ld      a,(br_fmt)              ; MP4: the SCREEN it will be shown on (V changes it)
        cp      9
        ret     nz
        ld      a,(vsc)
        ld      e,a
        ld      d,0
        ld      hl,s_scn
        add     hl,de
        ld      l,(hl)
        ld      h,0
        ld      de,BR_STR
        ld      a,'V'
        ld      (de),a
        inc     de
        ld      a,':'
        ld      (de),a
        inc     de
        call    utoa
        xor     a
        ld      (de),a
        ld      (s6_bg),a
        ld      a,C_GREY
        ld      (s6_fg),a
        ld      hl,440
        ld      (s6_tx),hl
        ld      hl,500
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_u8

; ======================= the settings dropdown (S): MP4 SCREEN, REPEAT, SHOW FPS and the view =======================
l_set:  ld      a,1
        ld      (dd_one),a
ls_l:   ld      hl,dd_buf
        ld      (dd_tab),hl
        ld      (dv_o),hl
        ld      a,(vsc)
        ld      hl,s_vsc
        ld      bc,10
        call    zs_ix
        ld      de,sl0
        call    zs_it
        ld      a,(rep)
        ld      hl,s_rep
        ld      bc,4
        call    zs_ix
        ld      de,sl2
        call    zs_it
        ld      a,(show_fps)
        and     1
        ld      hl,s_off
        ld      bc,4
        call    zs_ix
        ld      de,sl1
        call    zs_it
        ld      a,(s6_lv)
        and     1
        ld      hl,s_vw
        ld      bc,12
        call    zs_ix
        ld      de,sl_v
        call    zs_it
        ld      a,4
        ld      (dd_n),a
        ld      a,(zs_sel)
        ld      (dd_sel),a
        ld      hl,290
        ld      (dd_x),hl
        ld      hl,15
        ld      (dd_y),hl
        ld      hl,190
        ld      (dd_w),hl
        call    T_DD
        cp      0FFh
        ret     z
        ld      (zs_sel),a
        or      a
        jr      nz,ls_1
        ld      b,1
        call    sc_cyc                  ; MP4 SCREEN: the next one this machine can use
        jp      ls_l
ls_1:   cp      1
        jr      nz,ls_2
        ld      a,(rep)                 ; REPEAT OFF -> ONE -> ALL
        inc     a
        cp      3
        jr      c,ls_3
        xor     a
ls_3:   ld      (rep),a
        jp      ls_l
ls_2:   cp      2
        jr      nz,ls_4
        ld      a,(show_fps)
        xor     1
        ld      (show_fps),a
        jp      ls_l
ls_4:   ld      hl,s6_lv                ; the view: list <-> thumbnails
        ld      a,(hl)
        xor     1
        ld      (hl),a
        jp      ls_l
sl_v:   defb    "보기",0
s_vw:   defb    "썸네일",0,0,0
        defb    "목록",0,0,0,0,0,0

        defs    L_BASE+7FEh-$
        defw    BSTAMP
