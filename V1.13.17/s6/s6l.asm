; ============================================================
;  s6l.asm - X86MVL.OVL (V1.13.17): the list view (the default), the new title bar and the settings dropdown with the view item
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
        defw    80,170,422,14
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
        defw    80,184,420,13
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
        ld      hl,86
        ld      (s6_tx),hl
        ld      hl,494
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        jp      s6_nm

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
        ld      hl,80                   ; the plate
        ld      (s6_rx),hl
        ld      a,(u_ty)
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,420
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
        ld      a,(hl)
        ld      b,C_YELL                ; the icon: a folder (yellow, 8 wide) or a film (blue, 6 wide)
        ld      hl,8
        cp      2
        jr      nz,lw_i
        ld      b,C_BLUE
        ld      a,(u_bg)
        cp      C_BLUE
        jr      nz,lw_j
        ld      b,C_WHITE
lw_j:   ld      hl,6
lw_i:   ld      (s6_rw),hl
        ld      a,b
        ld      (s6_rc),a
        ld      hl,85
        ld      (s6_rx),hl
        ld      a,(u_ty)
        add     a,4
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,6
        ld      (s6_rh),hl
        call    s6_fill
        call    s6_setrow               ; the name
        ld      hl,98
        ld      (s6_tx),hl
        ld      hl,440
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        ld      a,(t_ok)                ; the size of a film on a DOS drive, at the right end
        or      a
        ret     z
        ld      a,(br_host)
        or      a
        ret     nz
        ld      hl,(u_ent)
        ld      a,(hl)
        cp      2
        ret     nz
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
        ld      hl,496
        ld      (s6_tx),hl
        ld      hl,BR_STR
        jp      s6_u8

; ======================= the scroll bar (x 506, y 16..179) =======================
l_bar:  call    s6_rect
        defw    506,LY0,4,164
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
        ld      hl,506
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
l_frame:call    s6_rect
        defw    0,0,512,14
        defb    C_WHITE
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
        defb    C_TEAL
        call    s6_path
        ld      hl,60
        ld      (s6_tx),hl
        ld      a,2
        ld      (s6_ty),a
        ld      a,C_BLACK
        ld      (s6_fg),a
        ld      a,C_TEAL
        ld      (s6_bg),a
        xor     a
        ld      (s6_al),a
        ld      hl,128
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

        defs    L_BASE+5FEh-$
        defw    BSTAMP
