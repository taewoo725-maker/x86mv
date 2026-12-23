; ============================================================
; s6l.asm - X86MVL.OVL (V1.13.27): the full width list view (the default), the title bar of the tile view, the settings dropdown, long file names
;  5120 bytes at OFS_L of X86MV.OVL, read to 9900h by the list module (s6_ldt); entry table: +0 rows, +3 scroll bar, +6 selection moved,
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
LROWS   equ     15                      ; V1.13.25: the rows of the list (12 pixels each, from y 16)
LY0     equ     16
C_SB    equ     14                      ; V1.13.26: the colour under the column of the modes
LX      equ     46                      ; V1.13.25: the modes stand in a column at the left, the list begins here
LH      equ     LROWS*12
FONTW   equ     0B500h
FONTC   equ     0B200h
ROWBUF  equ     8000h
BR_MC   equ     71B0h
T_THUMB equ     4003h
N_MAX   equ     268                     ; V1.13.25: the name column 74..341
PP_Y    equ     18
PP_XE   equ     496                     ; V1.13.26: a box at the upper right: the picture of the selected film and two lines of what is known of it, a frame.  V1.13.27: 128 x 36 or, when the cartridge makes it, 192 x 54 in colour
; PP_XE =                     ; the right end of its text
PP_WAIT equ     20                      ; frames without a key before it is made

        jp      l_rows
        jp      l_bar
        jp      l_upd
        jp      l_gm
        jp      l_frame
        jp      l_set
        jp      l_name                  ; +18 V1.13.21
        jp      l_idl                   ; +21 V1.13.25: no new key in this frame

; ======================= V1.13.23: the full width list (design PK2 "전체 폭 리스트") =======================
; V1.13.25: letters of the size X86MP3 uses (1 dot of the font = 1 pixel; V1.13.23-24 had them twice as wide)
l_rows: call    l_fit                   ; the selection must be inside the rows (a full redraw may come from the tiles)
        xor     a
lr_l:   push    af
        call    l_row
        pop     af
        inc     a
        cp      LROWS
        jr      c,lr_l
        ret

; the character at HL -> A = its width in font pixels, HL = behind it
l_chw:  ld      a,(hl)
        inc     hl
        cp      80h
        jr      nc,cw_k
        push    hl
        sub     20h
        ld      l,a
        ld      h,FONTW/256
        ld      a,(hl)
        pop     hl
        ret
cw_k:   ld      a,(hl)
        and     0C0h
        cp      80h
        ld      a,9
        ret     nz
        inc     hl
        jr      cw_k
; HL = text -> A = its width in font pixels
l_w:    ld      b,0
lw_1:   ld      a,(hl)
        or      a
        ld      a,b
        ret     z
        call    l_chw
        add     a,b
        ld      b,a
        jr      nc,lw_1
        ld      a,255                   ; wider than a byte holds
        ret
; HL = text in the RAM, C = the width it may have: a longer one is cut and ends in "..."; HL stays
l_cut:  push    hl
        ld      a,(FONTW+0Eh)           ; 3 dots
        ld      b,a
        add     a,a
        add     a,b
        ld      (cu_d),a
        ld      b,0
        ld      d,h
        ld      e,l
cu_l:   ld      a,(hl)
        or      a
        jr      z,cu_e
        ld      a,(cu_d)                ; the dots would still fit here
        add     a,b
        cp      c
        jr      z,cu_1
        jr      nc,cu_2
cu_1:   ld      d,h
        ld      e,l
cu_2:   call    l_chw
        add     a,b
        ld      b,a
        jr      c,cu_x
        cp      c
        jr      z,cu_l
        jr      c,cu_l
cu_x:   ex      de,hl
        ld      b,3
cu_p:   ld      (hl),'.'
        inc     hl
        djnz    cu_p
        ld      (hl),b
cu_e:   pop     hl
        ret
cu_d:   defb    0

; HL = text, DE = x (even), A = colour: at s6_ty on s6_bg
l_t:    call    l_tp
        jp      s6_u8
; HL = the pair English,0,Korean,0; HL = behind it
l_t2:   call    l_tp
        jp      lb_draw
l_tp:   ld      (s6_fg),a
        ld      (s6_tx),de
        xor     a
        ld      (s6_al),a
        ld      de,400
        ld      (s6_lim),de
        ret
; HL = x behind the text just drawn
l_end:  ld      hl,(s6_cx)
        ld      de,(s6_tx)
        ld      a,e
        and     3
        ld      c,a
        ld      b,0
        or      a
        sbc     hl,bc
        add     hl,de
        inc     hl                      ; rounded up to a multiple of 4: s6_u8 clears up to 3 pixels left of its x
        inc     hl
        inc     hl
        ld      a,l
        and     0FCh
        ld      l,a
        ret
; HL = x: the small arrow (y 5..8)
l_arr:  ld      bc,14*256+1
        ld      e,5
la_l:   push    hl
        push    bc
        push    de
        ld      a,C_BLUE
        call    l_r
        pop     de
        pop     bc
        pop     hl
        inc     hl
        inc     hl
        inc     e
        ld      a,b
        sub     4
        ld      b,a
        jr      nc,la_l
        ret
; HL = x, E = y, BC = width, A = colour: a plate 12 high with cut corners
l_pill: ld      (s6_rc),a
        push    hl
        push    bc
        inc     hl
        inc     hl
        ld      (s6_rx),hl
        ld      l,e
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,-4
        add     hl,bc
        ld      (s6_rw),hl
        ld      hl,12
        ld      (s6_rh),hl
        call    s6_fill
        pop     hl
        ld      (s6_rw),hl
        pop     hl
        ld      (s6_rx),hl
        ld      hl,s6_ry
        inc     (hl)
        ld      hl,10
        ld      (s6_rh),hl
        jp      s6_fill

; A = row 0..LROWS-1: the entry br_top + A (or an empty row)
l_row:  ld      (u_i),a
        ld      l,a
        ld      h,0
        ld      d,h
        ld      e,l
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        ld      a,l
        add     a,LY0
        ld      (u_ty),a
        ld      hl,(br_top)
        add     hl,de
        ld      (u_idx),hl
        ld      de,(br_sel)
        or      a
        sbc     hl,de
        ld      a,(u_ty)
        ld      e,a
        jr      nz,lw_n
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      z,lw_n
        ld      hl,LX                   ; the selected row: a blue plate, dark letters
        ld      bc,458
        ld      a,C_BLUE
        ld      (u_bg),a
        call    l_pill
        xor     a
        ld      (u_fg),a
        ld      (u_am),a
        jr      lw_c
lw_n:   ld      hl,LX
        ld      (s6_rx),hl
        ld      l,e
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,458
        ld      (s6_rw),hl
        ld      hl,12
        ld      (s6_rh),hl
        xor     a
        ld      (s6_rc),a
        ld      (u_bg),a
        call    s6_fill
        ld      a,C_BLACK               ; (palette 1 = the bright text)
        ld      (u_fg),a
        ld      a,C_GREY
        ld      (u_am),a                ; the colour of the other columns
lw_c:   ld      hl,(u_idx)
        ld      de,(br_cnt)
        or      a
        sbc     hl,de
        ret     nc                      ; an empty row
        ld      hl,(u_idx)
        call    br_entaddr
        ld      (u_ent),hl
        call    l_fmt                   ; ld_t type, ld_i format, ld_c its colour
        ld      a,(u_ty)
        inc     a
        ld      (s6_ty),a
        inc     a
        ld      e,a
        ld      a,(ld_t)
        cp      2
        jr      z,lw_m
        push    de                      ; a folder: the yellow folder
        ld      hl,52
        ld      bc,8*256+2
        ld      a,C_YELL
        call    l_r
        pop     de
        inc     e
        inc     e
        ld      hl,52
        ld      bc,16*256+6
        ld      a,C_YELL
        jr      lw_i
lw_m:   ld      hl,56                   ; a film: a block in the colour of its format
        ld      bc,6*256+8
        call    l_ccol
lw_i:   call    l_r
        ld      a,(u_bg)
        ld      (s6_bg),a
        call    l_nm                    ; the name
        ld      de,74
        ld      a,(u_fg)
        call    l_t
        ld      a,(ld_t)
        cp      2
        jr      z,lw_f
        ld      a,(br_host)             ; (the old list of drives: no word)
        cp      3
        ret     z
        ld      hl,s_dir
        ld      de,350
        ld      a,(u_am)
        jp      l_t2
lw_f:   call    l_ext                   ; the format: the extension
        ret     c
        ld      de,350
        call    l_ccol
        call    l_t
        call    l_scr
        ld      de,380
        ld      a,(u_am)
        call    l_t
        ld      a,(t_ok)                ; the length and the size: files of a DOS drive only
        or      a
        ret     z
        ld      a,(br_host)
        or      a
        ret     nz
        call    l_gsz
        ret     z
        jr      c,lw_z
        call    l_time
        jr      z,lw_u
        ld      de,438
        ld      a,(u_am)
        call    l_t
lw_u:   call    l_ssz
lw_z:   push    hl                      ; at x 472; a wide one ends at 502
        call    l_w
        ld      l,a
        ld      h,0
        ex      de,hl
        ld      hl,502
        or      a
        sbc     hl,de
        ld      de,472
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,lw_y
        ex      de,hl
lw_y:   pop     hl
        ld      a,(u_am)
        jp      l_t
; the entry u_ent: HL = its extension; CY = none
l_ext:  ld      hl,(u_ent)
        ld      b,12
lw_x:   inc     hl
        ld      a,(hl)
        cp      '.'
        inc     hl
        ret     z                       ; (NC)
        dec     hl
        or      a
        scf
        ret     z
        djnz    lw_x
        ret
; HL = its screen mode; a film the cartridge plays: the one set in the settings
l_scr:  ld      a,(ld_i)
        cp      9
        ld      hl,l_lb-10
        jr      nz,lw_s
        ld      a,(vsc)
        ld      hl,s_vsc
lw_s:   ld      bc,10
        jp      l_ix
; u_sz = its size: Z = not known; CY = 65535 = 256 MB or more: the real size is not known, so no length either: HL = the text
l_gsz:  ld      hl,(u_ent)
        ld      de,14
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ld      a,d
        or      e
        ret     z
        ld      (u_sz),de
        ld      hl,s_big
        ld      a,d
        and     e
        inc     a
        scf
        jr      z,lz_1
        or      a                       ; NZ, NC
        ret
lz_1:   inc     a                       ; NZ, CY stays
        ret
l_ssz:  ld      de,BR_STR
        call    sz_fmt
        ld      hl,BR_STR
        ret
s_dir:  defb    "DIR",0,"폴더",0
s_big:  defb    "256M+",0
; A = the colour of the format (dark on the selected row)
l_ccol: ld      a,(u_fg)
        or      a
        ret     z
        ld      a,(ld_c)
        ret
; HL = HL + A * BC
l_ix:   or      a
        ret     z
lx_l:   add     hl,bc
        dec     a
        jr      nz,lx_l
        ret
; the name of the entry u_ent -> HL (a long one cut to the column)
l_nm:   call    l_nf
        ld      de,N_MAX
; HL = text in the RAM, DE = the width it may have (256..366): a longer one is cut and ends in "..."; HL stays
l_cutw: push    hl
        push    de
        call    l_w
        pop     de
        pop     hl
        inc     a
        ret     nz                      ; below 255: it fits
        push    hl                      ; l_cut counts in a byte: the first letters are counted here
        ld      b,0
cw_1:   call    l_chw
        add     a,b
        ld      b,a
        cp      112
        jr      c,cw_1
        ld      a,e
        sub     4
        sub     b
        ld      c,a
        call    l_cut
        pop     hl
        ret
; the whole name of the entry u_ent -> HL
l_nf:   ld      hl,(u_ent)
        ld      a,(hl)
        ld      (bl_ty),a               ; vk.asm vk_dos: 0 = "..": no question (without this a FAT32 drive showed only 8.3 names)
        inc     hl
        ld      a,(VC_CAPS)
        and     4
        ret     z
        ld      a,(br_host)
        or      a
        jr      z,lm_v
        cp      2
        ret     nz
        push    hl                      ; USB: only names with the "long / non-ASCII" mark
        ld      de,14
        add     hl,de
        bit     7,(hl)
        pop     hl
        ret     z
lm_v:   push    hl
        call    l_name
        pop     hl
        ret     c
        ld      hl,NMBUF
        ret
; the length of the film from its size (u_sz, 4 KB units) and format (as t_info of s6t.asm): MV2..MVC only
l_time: ld      a,(ld_i)
        cp      9
        ret     z
        ld      bc,1*256+60             ; MV2: * 1 / 60
        ld      de,60
        dec     a
        jr      z,lt_1
        ld      b,8                     ; MV5, MV6: * 8 / 435
        ld      de,435
        cp      3
        jr      c,lt_1
        ld      b,4                     ; the others: * 4 / 265
        ld      de,265
lt_1:   ld      a,b
        ld      (lt_m),a
        ld      (lt_d),de
        ld      hl,(u_sz)
        call    div16
        push    bc
        ld      a,(lt_m)
        call    mulA
        pop     bc
        push    hl
        ld      h,b
        ld      l,c
        ld      a,(lt_m)
        call    mulA
        ld      de,(lt_d)
        call    div16
        pop     de
        add     hl,de
        ld      de,60
        call    div16                   ; HL minutes, BC seconds
        push    bc
        ld      de,BR_STR
        call    utoa
        ld      a,':'
        ld      (de),a
        inc     de
        pop     hl
        ld      a,l
        cp      10
        jr      nc,lt_2
        ld      a,'0'
        ld      (de),a
        inc     de
lt_2:   call    utoa
        xor     a
        ld      (de),a
        ld      hl,BR_STR
        or      h                       ; NZ
        ret
lt_m:   defb    0
lt_d:   defw    0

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
l_lb:   defb    "SCREEN 2",0,0
        defb    "SCREEN 5",0,0
        defb    "SCREEN 6",0,0
        defb    "SCREEN 7",0,0
        defb    "SCREEN 8",0,0
        defb    "SCREEN 10",0
        defb    "SCREEN 11",0
        defb    "SCREEN 12",0

; ======================= V1.13.23: the page of the list view =======================
; called by l_frame from s6_show: everything is drawn here, the rest of s6_show is skipped
l_page: pop     hl
        ld      hl,PP_WAIT*256+1        ; the picture comes later (l_idl)
        ld      (l_pd),hl
        xor     a
        ld      (l_pp),a
        call    s6_rect
        defw    0,0,512,14
        defb    C_TOP
        ld      a,C_TOP
        ld      (s6_bg),a
        ld      a,2
        ld      (s6_ty),a
        ld      hl,s_x86
        ld      de,6
        ld      a,C_BLACK
        call    l_t
        call    l_end
        ex      de,hl
        ld      hl,s_x86+4
        ld      a,C_YELL
        call    l_t
        call    s6_path
        ld      a,(vf_st)               ; the names of this folder (this module is read again for every full redraw: once per list)
        or      a
        call    z,vf_scan
        ld      de,424
lp_s:   ld      hl,s_set
        ld      a,C_GREY
        call    l_t2
        call    l_end
        ld      de,4
        add     hl,de
        call    l_arr
        call    l_cnt
        call    l_modes
        call    l_rows
        call    l_bar
; the line of keys (or the note of a failed play, shown once, in narrow letters: it is long)
l_keys: call    s6_rect
        defw    0,199,512,13
        defb    C_TOP
        ld      a,C_TOP
        ld      (s6_bg),a
        ld      a,201
        ld      (s6_ty),a
        ld      hl,(br_note)
        ld      a,h
        or      l
        ld      (l_nt),a
        jr      nz,lk_n
        ld      hl,s_keys
        ld      de,6
lk_l:   ld      a,(hl)
        or      a
        ret     z
        push    hl
        ld      a,C_BLACK
        call    l_t
        call    l_end
        ld      de,4
        add     hl,de
        ex      de,hl
        pop     hl
lk_s:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,lk_s
        ld      a,C_GREY
        call    l_t2
        push    hl
        call    l_end
        ld      de,10
        add     hl,de
        ex      de,hl
        pop     hl
        jr      lk_l
lk_n:   ld      de,BR_STR
        ld      b,70
lk_c:   ld      a,(hl)
        cp      13
        jr      z,lk_e
        cp      '$'
        jr      z,lk_e
        or      a
        jr      z,lk_e
        ld      (de),a
        inc     hl
        inc     de
        djnz    lk_c
lk_e:   xor     a
        ld      (de),a
        ld      h,a
        ld      l,a
        ld      (br_note),hl
        ld      hl,500
        ld      (s6_lim),hl
        ld      hl,8
        ld      (s6_tx),hl
        xor     a
        ld      (s6_al),a
        inc     a
        ld      (s6_fg),a
        ld      hl,BR_STR
        jp      s6_u8
l_nt:   defb    0
s_x86:  defb    "X86",0,"MV",0
s_set:  defb    "SETUP",0,"설정",0
s_keys: defb    "ENTER",0,"PLAY",0,"재생",0
        defb    "TAB",0,"MODE",0,"모드",0
        defb    "BS",0,"UP",0,"위로",0
        defb    "S",0,"SETUP",0,"설정",0
        defb    "ESC",0,"QUIT",0,"끝내기",0
        defb    0

; "sel/count" at the right end of the title bar
l_cnt:  ld      hl,460
        ld      (s6_rx),hl
        ex      de,hl
        ld      hl,512
        or      a
        sbc     hl,de
        ld      (s6_rw),hl
        ld      hl,0
        ld      (s6_ry),hl
        ld      l,14
        ld      (s6_rh),hl
        ld      a,C_TOP
        ld      (s6_rc),a
        ld      (s6_bg),a
        call    s6_fill
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        push    hl
        ld      hl,(br_sel)
        inc     hl
        ld      de,BR_STR
        call    utoa
        xor     a
        ld      (de),a
        pop     hl
        ld      de,BR_STR+8
        ld      a,'/'
        ld      (de),a
        inc     de
        call    utoa
        xor     a
        ld      (de),a
        ld      hl,BR_STR
        call    l_w
        ld      c,a
        push    bc
        ld      hl,BR_STR+8
        call    l_w
        pop     bc
        push    bc
        add     a,c
        ld      e,a
        ld      d,0
        ld      hl,506
        or      a
        sbc     hl,de
        ex      de,hl
        ld      a,2
        ld      (s6_ty),a
        pop     bc
        ld      l,c                     ; "/count" at a multiple of 4 (so it wipes nothing at its left); the number, drawn first, ends there
        ld      h,0
        add     hl,de
        ld      a,l
        and     0FCh
        ld      l,a
        ld      e,l
        ld      d,h
        ld      b,0
        or      a
        sbc     hl,bc
        push    de
        ex      de,hl
        ld      hl,BR_STR
        ld      a,C_YELL
        call    l_t
        pop     de
        ld      hl,BR_STR+8
        ld      a,C_GREY
        jp      l_t

; ======================= V1.13.25: the picture of the selected film (a small box at the upper right) =======================
; br_loop comes here in every frame without a new key.  The picture is made only when no key has been down for PP_WAIT frames: scrolling is not slowed down
l_idl:  call    s6_kdn
        ld      hl,l_wt
        jr      z,id_1
        ld      (hl),PP_WAIT
id_x:   jp      br_loop
id_1:   ld      a,(l_pd)
        or      a
        jr      z,id_x
        dec     (hl)
        jr      nz,id_x
        xor     a
        ld      (l_pd),a
        call    l_pic
        jr      id_x
l_pic:  ld      a,(t_ok)
        or      a
        ret     z
        ld      a,(br_host)             ; (films of a DOS drive, as in the tile view)
        or      a
        ret     nz
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        call    br_entaddr
        ld      (u_ent),hl
        ld      a,(hl)
        cp      2
        ret     nz
        ld      hl,pp_sv                ; what is under the box -> page 1 (below the pictures)
        call    l_cmd
        ld      a,-2               ; the thumbnail module puts it at u_tx + 4, u_ty + 3
        call    pp_at
        ld      (u_tx),hl
        ld      a,PP_Y-2
        ld      (u_ty),a
        ld      hl,(br_sel)
        call    T_THUMB
        ld      hl,(th_tag)             ; made?
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        push    hl
        ld      hl,(th_want)
        or      a
        sbc     hl,de
        pop     bc
        jr      z,pc_ok
        ld      a,h                     ; (want - tag = 8000h: it cannot be made)
        cp      80h
        jr      nz,pc_ab
        ld      a,l
        or      a
        ret     z
pc_ab:  xor     a                       ; a key stopped it: the slot is half written, again later
        ld      (bc),a
        dec     bc
        ld      (bc),a
        ld      hl,PP_WAIT*256+1
        ld      (l_pd),hl
        ret
pc_ok:  ld      a,1
        ld      (l_pp),a
        ld      a,2                     ; the text under the picture
        call    pp_at
        ld      a,(pp_h)
        add     a,PP_Y+1
        ld      e,a
        ld      a,(pp_sv+8)
        sub     4
        ld      b,a
        ld      c,28
        ld      a,C_PANEL
        ld      (s6_bg),a
        call    l_r
        ld      e,PP_Y                  ; the frame
        call    pc_hz
        ld      a,(pp_h)
        add     a,PP_Y+29
        ld      e,a
        call    pc_hz
        xor     a
        call    pc_vt
        ld      a,(pp_sv+8)
        sub     2
        call    pc_vt
        ld      a,(pp_h)                ; line 1: format, screen mode, length
        add     a,PP_Y+3
        ld      (s6_ty),a
        call    l_fmt
        call    l_ext
        jr      c,pc_ne
        ld      a,6
        call    pp_de
        ld      a,(ld_c)
        call    l_t
pc_ne:
        call    l_scr
        ld      a,28
        call    pp_de
        ld      a,C_BLACK
        call    l_t
        call    l_gsz
        jr      z,pi_d
        jr      c,pi_s
        call    l_time
        call    nz,l_rt
        call    l_ssz
pi_s:   call    pi_y                    ; line 2: size, date
        ld      a,6
        call    pp_de
        ld      a,C_BLACK
        call    l_t
pi_d:   call    pi_y
        ld      de,(u_ent)
        inc     de
        ld      b,0
        ld      ix,BR_FIB
        ld      c,40h                   ; _FFIRST
        call    BDOS
        or      a
        ret     nz
        ld      hl,(BR_FIB+17)          ; yyyyyyym mmmddddd
        ld      a,h
        or      l
        ret     z
        ld      de,BR_STR
        ld      a,h
        srl     a
        add     a,80
        ld      c,19
        cp      100
        jr      c,pi_1
        sub     100
        inc     c
pi_1:   ld      b,a
        ld      a,c
        call    l_2d
        ld      a,b
        call    l_2d
        ld      a,'-'
        ld      (de),a
        inc     de
        push    hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      a,h
        and     15
        call    l_2d
        ld      a,'-'
        ld      (de),a
        inc     de
        pop     hl
        ld      a,l
        and     31
        call    l_2d
        xor     a
        ld      (de),a
        ld      hl,BR_STR
; HL = a text that ends at PP_XE
l_rt:   push    hl
        call    l_w
        ld      e,a
        ld      d,0
        ld      hl,PP_XE
        or      a
        sbc     hl,de
        ex      de,hl
        pop     hl
        ld      a,C_GREY
        jp      l_t
pi_y:   ld      a,(pp_h)
        add     a,PP_Y+15
        ld      (s6_ty),a
        ret
; A = 0..99 -> 2 digits at DE
l_2d:   push    bc
        ld      b,'0'-1
l2_1:   inc     b
        sub     10
        jr      nc,l2_1
        add     a,'0'+10
        ld      c,a
        ld      a,b
        ld      (de),a
        inc     de
        ld      a,c
        ld      (de),a
        inc     de
        pop     bc
        ret
; the lines of the frame: E = y / A = the distance from the left side
pc_hz:   ld      a,(pp_sv+8)
        ld      b,a
        ld      c,1
        ld      hl,(pp_sv)
        jr      pc_r
pc_vt:   call    pp_at
        ld      a,(pp_h)
        add     a,28
        ld      c,a
        ld      b,2
        ld      e,PP_Y+1
pc_r:   ld      a,C_BLACK
        jp      l_r
; HL = x of the box + A (signed)
pp_at:  ld      e,a
        cp      0F0h                    ; (-16..-1, otherwise 0..239)
        ccf
        sbc     a,a
        ld      d,a
        ld      hl,(pp_sv)
        add     hl,de
        ret
; DE = x of the box + A; HL stays
pp_de:  push    hl
        call    pp_at
        ex      de,hl
        pop     hl
        ret
; the box away: what was under it again
l_hid:  ld      hl,PP_WAIT*256+1
        ld      (l_pd),hl
        ld      a,(l_pp)
        or      a
        ret     z
        xor     a
        ld      (l_pp),a
        ld      hl,pp_rs
; HL = 15 bytes: a VDP command
l_cmd:  push    hl
        call    s6_vwait
        pop     hl
        di
        ld      a,32
        out     (99h),a
        ld      a,91h                   ; R#17 = 32, auto increment
        out     (99h),a
        ld      bc,15*256+9Bh
        otir
        ei
        ret
pp_sv:  defw    0,PP_Y,0,0,0,0          ; (l_pt: x, -, -, 256 + y on page 1, width, height)
        defb    0,0,0D0h
pp_rs:  defw    0,0,0,PP_Y,0,0
        defb    0,0,0D0h
pp_h:   defb    0                       ; the height of the picture
; V1.13.26: the numbers of the thumbnail module for this view (tile view: 96 x 26, 32 slots; list view: 128 x 36, 16 slots; V1.13.27: 192 x 54, 4 slots) and the box
l_pt:   ld      a,(t_ok)
        or      a
        ret     z
        ld      hl,5023h
        ld      (hl),0
        ld      a,(s6_lv)
        cp      3
        jr      nz,pt_0
        inc     (hl)
        in      a,(24h)                 ; EXTCAP: 'E','X',1, bit 4 = pictures in colour
        inc     a
        jr      z,pt_0
        ld      a,2
        out     (24h),a
        in      a,(25h)
        cp      'E'
        jr      nz,pt_0
        in      a,(25h)
        cp      'X'
        jr      nz,pt_0
        in      a,(25h)
        dec     a
        jr      nz,pt_0
        in      a,(25h)
        and     10h
        jr      z,pt_0
        inc     (hl)
pt_0:   ld      hl,zp_t
        ld      b,(zp_te-zp_t)/5
pt_l:   ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        push    hl
        push    de
        ld      de,(5023h)
        ld      d,0
        add     hl,de
        pop     de
        ld      a,(hl)
        ld      (de),a
        pop     hl
        inc     hl
        inc     hl
        inc     hl
        djnz    pt_l
        ld      hl,370                  ; the box
        ld      de,256+144
        ld      bc,132*256+36
        ld      a,(5023h)
        cp      2
        jr      nz,pt_2
        ld      hl,306
        ld      de,256+128
        ld      bc,196*256+54
pt_2:   ld      (pp_sv),hl
        ld      (pp_rs+4),hl
        ld      (pp_sv+6),de
        ld      (pp_rs+2),de
        ld      a,c
        ld      (pp_h),a
        add     a,30
        ld      (pp_sv+10),a
        ld      (pp_rs+10),a
        ld      a,b
        ld      (pp_sv+8),a
        ld      (pp_rs+8),a
        ld      hl,(5021h)              ; colour 13: the left panel of the tile view; the list view does not use it: a brown for the pictures
        ld      de,26
        add     hl,de
        ld      b,(hl)
        ld      a,(5023h)
        or      a
        ld      a,01h
        jr      z,pt_3
        ld      a,31h
pt_3:   ld      (hl),a
        cp      b
        ret     z
        ld      b,a
        di
        ld      a,13
        out     (99h),a
        ld      a,90h
        out     (99h),a
        ld      a,b
        out     (9Ah),a
        inc     hl
        ld      a,(hl)
        out     (9Ah),a
        ei
        ret
zp_t:   ; where, tile view, list view, list view in colour
        defw    zp_a+1
        defb    31,15,5
        defw    zp_b+1
        defb    96,128,192
        defw    zp_c+1
        defb    96,128,192
        defw    zp_d+1
        defb    26,36,54
        defw    zp_e+1
        defb    26,36,54
        defw    zp_f+1
        defb    3,6,15
        defw    zp_g+1
        defb    7,5,3
        defw    zp_h+1
        defb    48,64,96
        defw    zp_i
        defb    80h,87h,80h
        defw    zp_j+1
        defb    48,64,96
        defw    zp_k+1
        defb    26,36,54
        defw    zp_l+1
        defb    26,36,54
        defw    zp_m+1
        defb    171,0,55h
        defw    zp_m+2
        defb    2,2,1
        defw    zp_n
        defb    0,0,87h
        defw    th_ui+39
        defb    0,3,3
zp_te:
l_pd:   defb    0                       ; 1 = a picture is wanted
l_wt:   defb    0                       ; frames to wait (behind l_pd)
l_pp:   defb    0                       ; 1 = the box is on the screen

; the column of the screen modes: the chosen one on a blue plate, the ones without a file here darker (TAB skips them)
l_modes:call    s6_rect
        defw    LX-4,14,4,185
        defb    C_WHITE
        call    s6_rect
        defw    0,14,LX-4,185
        defb    C_SB
        ld      a,(br_host)
        or      a
        ret     nz                      ; (the cartridge's folders and the USB have no modes)
        ld      a,18
        ld      (md_y),a
        xor     a
md_l:   ld      (u_i),a
        ld      e,a
        ld      d,0
        ld      hl,BR_MC
        add     hl,de
        ld      c,(hl)
        or      a
        jr      nz,md_1
        inc     c                       ; ALL: always there
md_1:   cp      7                       ; MVB is rare: only when there is one
        jr      nz,md_2
        ld      a,c
        or      a
        jr      z,md_n
md_2:   ld      a,c
        or      a
        ld      a,C_GREY
        jr      nz,md_3
        ld      a,C_MID
md_3:   ld      (u_fg),a
        ld      a,(u_i)
        ld      hl,s_md
        ld      bc,9
        call    l_ix
        push    hl
        ld      a,C_SB
        ld      (s6_bg),a
        ld      a,(br_fmt)
        ld      hl,u_i
        cp      (hl)
        jr      nz,md_4
        ld      bc,34
        ld      hl,4
        ld      a,(md_y)
        ld      e,a
        ld      a,C_BLUE
        ld      (s6_bg),a
        call    l_pill
        xor     a
        ld      (u_fg),a
md_4:   ld      a,(md_y)
        inc     a
        ld      (s6_ty),a
        ld      de,12
        pop     hl
        ld      a,(u_fg)
        call    l_t
        ld      hl,md_y
        ld      a,(hl)
        add     a,17
        ld      (hl),a
md_n:   ld      a,(u_i)
        inc     a
        cp      10
        jp      c,md_l
        ret
md_y:   defb    0

; ======================= the scroll bar (x 506, y 30..197) =======================
l_bar:  call    s6_rect
        defw    506,LY0,4,LH
        defb    C_PANEL
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      (u_tmp),hl
        ld      de,LROWS+1
        or      a
        sbc     hl,de
        ld      hl,LH                   ; every entry fits: the thumb fills the bar
        ld      de,0
        jr      c,lb_d
        ld      hl,LH*LROWS
        ld      de,(u_tmp)
        call    div16
        ld      a,l
        cp      6
        jr      nc,lb_1
        ld      a,6
lb_1:   ld      (sb_h),a
        ld      hl,(br_top)
        ld      a,LH
        call    mulA
        ld      de,(u_tmp)
        call    div16
        ld      a,(sb_h)
        ld      c,a
        ld      a,LH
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
        ld      a,C_MID
        ld      (s6_rc),a
        ld      hl,506
        ld      (s6_rx),hl
        ld      hl,4
        ld      (s6_rw),hl
        jp      s6_fill

; ======================= the selection moved =======================
l_upd:  call    l_hid
        ld      hl,(br_top)
        ld      de,(br_otop)
        or      a
        sbc     hl,de
        ld      a,h
        or      l
        jr      z,lu_two                ; only the cursor
        dec     hl
        ld      a,h
        or      l
        ld      hl,lu_dn
        jr      z,lu_mv                 ; one row further: the VDP moves the other rows that stay
        ld      hl,(br_otop)
        ld      de,(br_top)
        or      a
        sbc     hl,de
        dec     hl
        ld      a,h
        or      l
        ld      hl,lu_up
        jr      z,lu_mv
        call    l_rows
        jr      lu_b
lu_mv:  call    l_cmd
        call    lu_rws
lu_b:   call    l_bar
        jr      lu_e
lu_two: call    lu_rws
lu_e:   call    l_cnt
        ld      a,(l_nt)                ; the note was shown: the keys again
        or      a
        ret     z
        jp      l_keys
lu_rws: ld      hl,(br_osel)            ; the old and the new row
        call    lu_row
        ld      hl,(br_sel)
        jp      lu_row
lu_dn:  defw    LX,LY0+12,LX,LY0,458,LH-12  ; HMMM: SX SY DX DY NX NY, colour, argument, command
        defb    0,0,0D0h
lu_up:  defw    LX,LY0+LH-13,LX,LY0+LH-1,458,LH-12
        defb    0,8,0D0h                ; from the bottom up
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
l_frame:call    l_pt
        ld      a,(s6_lv)
        cp      3
        jp      z,l_page
        call    s6_rect                 ; the left panel (before the panel pills of s6_side)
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
        call    s6_path                 ; the path on a yellow chip, the arrow of D behind it
        ld      a,(vf_st)               ; the names of this folder (this module is read again for every full redraw: once per list)
        or      a
        call    z,vf_scan
        call    l_fold                  ; V1.13.21: HL = the text (a long / Korean folder name: A:\name), CY = the long one: a wider chip
        push    hl
        ld      hl,76                   ; chip width, text width, x of the arrow
        ld      de,68
        ld      bc,138
        jr      nc,lp_w
        ld      hl,196
        ld      de,188
        ld      bc,258
lp_w:   ld      (lp_r),hl
        ld      (lp_l),de
        push    bc
        call    s6_rect
        defw    56,1
lp_r:   defw    76,12
        defb    C_YELL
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
        ld      hl,(lp_l)
        ld      (s6_lim),hl
        pop     hl                      ; the arrow is drawn behind the text
        ex      (sp),hl
        call    s6_u8
        pop     hl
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
        ld      a,(VC_CAPS)             ; V1.13.23: the built-in dot font does not have these letters: English without the cartridge's text
        and     4
        jr      nz,ls_k
        ld      de,s_vwe-s_vw
        add     hl,de
        ld      de,sl_ve
ls_k:   call    zs_it
        ld      a,4
        ld      (dd_n),a
        ld      a,(zs_sel)
        ld      (dd_sel),a
        ld      hl,290
        ld      de,190
ls_u:   ld      (dd_x),hl
        ld      (dd_w),de
        ld      hl,15
        ld      (dd_y),hl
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
s_vwe:  defb    "TILES",0,0,0,0,0,0,0
        defb    "LIST",0
sl_ve:  defb    "VIEW",0

; ======================= V1.13.21: the folder name of the path chip =======================
; BR_STR = "A:\DIR\SUB" or "USBn:\NAME" (s6_path) -> CY, HL = NMBUF = the drive + the long / Korean name of the folder we are in; NC, HL = BR_STR: there is none
LF_FNC  equ     7240h                   ; vk.asm FNC: the names of the USB folders entered (44 bytes each: 13 ASCII, length, 30 UTF-8)
LF_DEP  equ     7180h                   ; vc.asm vu_dep
VC_CAPS equ     718Eh
NMBUF   equ     7D80h                   ; (as s6core.asm)
lp_l:   defw    0
l_fold: ld      a,(VC_CAPS)             ; the cartridge draws the letters
        and     4
        jp      z,lo_no
        ld      hl,BR_STR               ; NMBUF = the drive up to the first backslash
        ld      de,NMBUF
lo_p:   ld      a,(hl)
        or      a
        jp      z,lo_no
        ld      (de),a
        inc     hl
        inc     de
        cp      5Ch
        jr      nz,lo_p
        ld      a,(hl)
        or      a
        jp      z,lo_no                 ; the root
        ld      a,(br_host)
        cp      2
        jr      z,lo_u
        or      a
        jp      nz,lo_no
        ld      a,(vf_st)               ; read from the disk?
        cp      2
        jr      nz,lo_s
        push    de
        ld      a,250
        call    vf_dec
        pop     bc
        jp      nc,lo_ok
        ld      d,b
        ld      e,c
lo_s:
        xor     a
        out     (2Ch),a                 ; a DOS drive: the sound port block (IDENT "MVS")
        ld      hl,lo_sg
        ld      b,3
lo_i:   in      a,(2Dh)
        cp      (hl)
        jp      nz,lo_no
        inc     hl
        djnz    lo_i
        ld      a,7                     ; LFN_PATH: the whole path with the drive letter
        out     (2Ch),a
        ld      hl,BR_STR
lo_w:   ld      a,(hl)
        out     (2Dh),a
        inc     hl
        or      a
        jr      nz,lo_w
        ld      a,0Dh                   ; LFN_READ_UTF8: length, bytes
        out     (2Ch),a
        in      a,(2Dh)
        dec     a
        cp      100
        jp      nc,lo_no                ; 0 = the 8.3 name is all there is
        inc     a
        ld      b,a
lo_r:   in      a,(2Dh)
        ld      (de),a
        inc     de
        djnz    lo_r
        jr      lo_ok
lo_u:   ld      a,(LF_DEP)              ; USB: the name vk.asm kept when the folder was entered
        sub     2
        cp      4
        jp      nc,lo_no
        push    hl
        ld      hl,LF_FNC
        ld      bc,44
        or      a
lo_m:   jr      z,lo_m1
        add     hl,bc
        dec     a
        jr      lo_m
lo_m1:  pop     bc                      ; BC = the ASCII name shown, HL = the slot: the same folder?
        push    de
        ld      d,b
        ld      e,c
        ld      b,13
lo_c:   ld      a,(de)
        cp      (hl)
        jr      nz,lo_x
        inc     hl
        inc     de
        djnz    lo_c
        pop     de
        ld      a,(hl)
        dec     a
        cp      30
        jp      nc,lo_no
        ld      c,(hl)
        inc     hl
        ldir                            ; (B = 0)
lo_ok:  xor     a
        ld      (de),a
        ld      hl,NMBUF
        scf
        ret
lo_x:   pop     de
lo_no:  ld      hl,BR_STR
        or      a
        ret
lo_sg:  defb    "MVS"

; ============================================================
;  V1.13.21: long / Korean file names of DOS drives (VFAT), read from the directory sectors as X86FC2 and X86MP3 do
;  (Nextor _RDDRV 73h, else _RDABS 2Fh; FAT12 / FAT16).  The name of record n is kept in the lines 212..255 of both VRAM pages
;  (never shown, not touched by the pictures and the dropdowns): 3 names of 85 bytes a line; slot 250 = the folder itself.
;  Kept form: below 80h one byte, code 8000h and up (Korean) high, low byte, the others 01h, high, low; 0 = the end.
; ============================================================
BDOS    equ     0005h
BR_ENT  equ     6000h
BR_FIB  equ     7F00h
VF_ST   equ     726Ch                   ; for the title of the play screen (vk.asm): address, length, name
VF_SEC  equ     8000h                   ; 1024 bytes: sectors (ROWBUF: no text is composed while the folder is read)
VF_NM   equ     0AE00h                  ; 522 bytes: the name being put together (UCS-2)
VF_OUT  equ     0B010h                  ; 88 bytes
VFV     equ     0B070h
vf_nx   equ     VFV+0                   ; 1 = _RDDRV works
vf_spc  equ     VFV+1
vf_sht  equ     VFV+2
vf_f16  equ     VFV+3
vf_ok   equ     VFV+4
vf_exp  equ     VFV+5
vf_chk  equ     VFV+6
vf_done equ     VFV+7
vf_drv  equ     VFV+8
vf_mode equ     VFV+10                  ; 1 = looking for the folder itself in its parent
vf_sh   equ     VFV+12
vf_s    equ     VFV+14
vf_fat  equ     VFV+16
vf_root equ     VFV+18
vf_rs   equ     VFV+20
vf_dat  equ     VFV+22
vf_cl   equ     VFV+24
vf_off  equ     VFV+26
vf_me   equ     VFV+28                  ; first cluster of the folder
vf_par  equ     VFV+30                  ; and of its parent (0 = root)
vf_83   equ     VFV+32                  ; 13 bytes
VF_HS   equ     0B100h                  ; 256 bytes: a check byte of each record name (finds the record with CPIR)
vf_st:  defb    0                       ; 0 = not read yet, 1 = tried, 2 = the folder was read

; the name of the record name at HL -> NC, NMBUF (UTF-8); CY = there is none
l_name: ld      a,(br_host)
        or      a
        jp      nz,7618h                ; USB: vk.asm vk_name
        ld      a,(vf_st)
        cp      2
        jp      nz,7618h                ; not read: ask the sound port block
        push    hl
        ld      de,BR_ENT+1
        or      a
        sbc     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      a,h                     ; record number
        ld      de,NMBUF
        call    vf_dec
        pop     bc                      ; the record name
        ret     c
        push    bc
        ld      hl,(br_sel)             ; the selected one: kept for the title of the play screen
        call    br_entaddr
        inc     hl
        pop     de
        or      a
        sbc     hl,de
        jr      nz,ln_ok
        ld      (VF_ST),de
        ld      hl,NMBUF
        ld      de,VF_ST+3
        ld      bc,0                    ; C = length: whole characters, at most 100 bytes
ln_c:   ld      a,(hl)
        or      a
        jr      z,ln_e
        ld      a,c
        cp      97
        jr      c,ln_d
        ld      a,(hl)
        and     0C0h
        cp      80h
        jr      nz,ln_e
ln_d:   ldi
        inc     bc
        inc     bc
        jr      ln_c
ln_e:   ld      a,c
        ld      (VF_ST+2),a
ln_ok:  or      a
        ret

; VRAM address of slot A, D = 40h write / 0 read (interrupts stay off)
vf_ad:  ld      c,0FFh
vz_l:   inc     c
        sub     3
        jr      nc,vz_l
        add     a,3
        ld      e,a
        jr      z,vz_0
        ld      e,85
        dec     a
        jr      z,vz_0
        ld      e,170
vz_0:   ld      a,c
        ld      b,3
        cp      44
        jr      c,vz_1
        sub     44
        ld      b,7                     ; page 1
vz_1:   add     a,212
        ld      c,a
        di
        ld      a,b
        out     (99h),a
        ld      a,8Eh
        out     (99h),a
        ld      a,e
        out     (99h),a
        ld      a,c
        and     3Fh
        or      d
        out     (99h),a
        ret
; slot A -> (DE) as UTF-8, 0 behind it (DE there); CY = no name
vf_dec: push    de
        ld      d,0
        call    vf_ad
        ld      hl,VF_OUT
        ld      b,85
vt_r:   in      a,(98h)
        ld      (hl),a
        inc     hl
        djnz    vt_r
        ei
        pop     de
        ld      hl,VF_OUT
        ld      a,(hl)
        or      a
        scf
        ret     z
vt_l:   ld      a,(hl)
        inc     hl
        or      a
        jr      z,vt_e
        cp      80h
        jr      nc,vt_h
        cp      1
        jr      nz,vt_o
        ld      a,(hl)
        inc     hl
vt_h:   ld      c,(hl)
        inc     hl
        ld      b,a
        cp      8
        jr      nc,vt_3
        add     a,a
        add     a,a
        or      0C0h
        jr      vt_m
vt_3:   rrca
        rrca
        rrca
        rrca
        and     0Fh
        or      0E0h
        ld      (de),a
        inc     de
        ld      a,b
        and     0Fh
        add     a,a
        add     a,a
        or      80h
vt_m:   ld      b,a
        ld      a,c
        rlca
        rlca
        and     3
        or      b
        ld      (de),a
        inc     de
        ld      a,c
        and     3Fh
        or      80h
vt_o:   ld      (de),a
        inc     de
        jr      vt_l
vt_e:   ld      (de),a                  ; (NC)
        ret

; read the names of the folder just listed (BR_STR = its path)
vf_scan:ld      a,1
        ld      (vf_st),a
        ld      hl,0
        ld      (VF_ST),hl
        ld      a,(br_host)
        or      a
        ret     nz
        ld      a,(BR_STR+3)            ; V1.13.22: only ".." in the root (an empty drive): no disk access
        or      a
        jr      nz,vs_go
        ld      a,(br_tot)
        cp      2
        ret     c
vs_go:
        ld      a,250                   ; forget the old names
vs_c:   push    af
        ld      d,40h
        call    vf_ad
        xor     a
        out     (98h),a
        ei
        pop     af
        sub     1
        jr      nc,vs_c
        ld      hl,BR_ENT+1             ; the check bytes of all record names
        ld      de,VF_HS
vh_l:   push    hl
        call    vf_hsh
        pop     hl
        ld      (de),a
        ld      bc,16
        add     hl,bc
        inc     e
        ld      a,(br_tot)
        cp      e
        jr      nz,vh_l
        ld      a,(BR_STR)
        sub     'A'
        ld      (vf_drv),a
        call    vf_geo
        ret     nz
        xor     a
        ld      (vf_mode),a
        ld      h,a
        ld      l,a
        ld      (vf_par),hl
        ld      a,(BR_STR+3)
        or      a
        jr      z,vs_1
        ld      de,BR_STR               ; the folder itself: its first cluster
        ld      b,16h
        ld      ix,BR_FIB
        ld      c,40h                   ; _FFIRST
        call    BDOS
        or      a
        ret     nz
        ld      hl,(BR_FIB+19)
        ld      a,h
        or      l
        ret     z
vs_1:   ld      (vf_me),hl
        call    vf_walk
        ret     nz                      ; read error: the names come from the sound port block as before
        ld      a,2
        ld      (vf_st),a
        ld      hl,(vf_me)
        ld      a,h
        or      l
        ret     z                       ; the root has no name
        ld      a,1
        ld      (vf_mode),a
        ld      hl,(vf_par)
; the folder that starts at cluster HL (0 = root): every entry -> vf_ent; NZ = read error
vf_walk:ld      (vf_cl),hl
        xor     a
        ld      (vf_ok),a
        ld      (vf_done),a
        ld      a,h
        or      l
        jr      z,vs_root
vs_cl:  ld      hl,(vf_cl)              ; cluster -> sector
        ld      de,0FFF0h
        ld      a,(vf_f16)
        or      a
        jr      nz,vs_lm
        ld      d,0Fh
vs_lm:  or      a
        sbc     hl,de
        jr      nc,vs_end               ; the end of the chain
        add     hl,de
        ld      de,2
        or      a
        sbc     hl,de
        jr      c,vs_end
        ld      e,d                     ; DE = 0
        ld      a,(vf_sht)
        or      a
        jr      z,vs_ns
vs_sl:  add     hl,hl
        rl      e
        rl      d
        dec     a
        jr      nz,vs_sl
vs_ns:  ld      bc,(vf_dat)
        add     hl,bc
        jr      nc,vs_nc
        inc     de
vs_nc:  ld      (vf_s),hl
        ld      (vf_sh),de
        ld      a,(vf_spc)
        ld      l,a
        ld      h,0
        call    vf_run
        ret     nz
        ld      a,(vf_done)
        or      a
        jr      nz,vs_end
        call    vf_next
        ret     nz
        ld      (vf_cl),hl
        jr      vs_cl
vs_end: xor     a
        ret
vs_root:ld      (vf_sh),hl              ; (HL = 0)
        ld      hl,(vf_root)
        ld      (vf_s),hl
        ld      hl,(vf_rs)
; HL directory sectors from vf_s; NZ = read error
vf_run: push    hl
        ld      b,1
        ld      hl,(vf_s)
        call    vf_read
        jr      nz,vr_x
        call    vf_dir
        ld      a,(vf_done)
        or      a
        jr      nz,vr_z
        ld      hl,(vf_s)
        inc     hl
        ld      (vf_s),hl
        ld      a,h
        or      l
        jr      nz,vr_n
        ld      hl,(vf_sh)
        inc     hl
        ld      (vf_sh),hl
vr_n:   pop     hl
        dec     hl
        ld      a,h
        or      l
        jr      nz,vf_run
        ret
vr_z:   xor     a
vr_x:   pop     hl
        ret
; B sectors from vf_sh:HL into VF_SEC. Z = ok
vf_read:push    hl
        push    bc
        ld      de,VF_SEC
        ld      c,1Ah                   ; _SETDTA
        call    BDOS
        pop     bc
        pop     de
        ld      a,(vf_nx)
        or      a
        jr      z,vd_o
        ld      hl,(vf_sh)
        ld      a,(vf_drv)
        ld      c,73h                   ; _RDDRV
        jr      vd_c
vd_o:   ld      h,b
        ld      a,(vf_drv)
        ld      l,a
        ld      c,2Fh                   ; _RDABS
vd_c:   call    BDOS
        or      a
        ret
; boot sector -> geometry. Z = ok
vf_geo: ld      a,1
        ld      (vf_nx),a
        ld      hl,0
        ld      (vf_sh),hl
        ld      b,1
        call    vf_read
        jr      z,vg_1
        xor     a
        ld      (vf_nx),a
        ld      hl,0
        ld      b,1
        call    vf_read
        ret     nz
vg_1:   ld      hl,(VF_SEC+0Bh)         ; 512 bytes per sector only
        ld      de,512
        or      a
        sbc     hl,de
        ret     nz
        ld      a,(VF_SEC+0Dh)
        or      a
        jr      z,vg_f
        ld      (vf_spc),a
        ld      b,0
vg_s:   srl     a
        jr      z,vg_s2
        inc     b
        jr      vg_s
vg_s2:  ld      a,b
        ld      (vf_sht),a
        ld      de,(VF_SEC+16h)         ; sectors per FAT (0: FAT32)
        ld      a,d
        or      e
        jr      z,vg_f
        ld      hl,(VF_SEC+0Eh)
        ld      (vf_fat),hl
        ld      a,(VF_SEC+10h)
        or      a
        jr      z,vg_f
        ld      b,a
vg_a:   add     hl,de
        djnz    vg_a
        ld      (vf_root),hl
        ex      de,hl
        ld      hl,(VF_SEC+11h)
        ld      b,4
vg_r:   srl     h
        rr      l
        djnz    vg_r
        ld      (vf_rs),hl
        add     hl,de
        ld      (vf_dat),hl
        ld      b,h
        ld      c,l
        ld      hl,(VF_SEC+13h)
        ld      de,0
        ld      a,h
        or      l
        jr      nz,vg_t
        ld      hl,(VF_SEC+20h)
        ld      de,(VF_SEC+22h)
vg_t:   or      a
        sbc     hl,bc
        jr      nc,vg_t2
        dec     de
vg_t2:  ld      a,(vf_sht)
        or      a
        jr      z,vg_t4
vg_t3:  srl     d
        rr      e
        rr      h
        rr      l
        dec     a
        jr      nz,vg_t3
vg_t4:  ld      a,d
        or      e
        jr      nz,vg_16                ; more than 65535 clusters cannot be FAT12
        ld      de,4085
        sbc     hl,de
        ld      a,0
        jr      c,vg_12
vg_16:  ld      a,1
vg_12:  ld      (vf_f16),a
        xor     a
        ret
vg_f:   or      1
        ret
; HL = the cluster after vf_cl, NZ = read error
vf_next:ld      hl,(vf_cl)
        ld      a,(vf_f16)
        or      a
        jr      nz,vn_16
        ld      d,h
        ld      e,l
        srl     d
        rr      e
        add     hl,de                   ; *1.5
        ld      e,h
        srl     e
        jr      vn_s
vn_16:  ld      e,h
        ld      h,0
        add     hl,hl
vn_s:   ld      d,0
        ld      (vf_off),hl
        ld      hl,(vf_fat)
        add     hl,de
        ld      de,0
        ld      (vf_sh),de
        ld      b,2
        call    vf_read
        ret     nz
        ld      hl,(vf_off)
        ld      a,h
        and     1
        ld      h,a
        ld      de,VF_SEC
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      a,(vf_f16)
        or      a
        jr      nz,vn_z
        ld      a,(vf_cl)
        rrca
        jr      nc,vn_ev
        ld      b,4
vn_r:   srl     h
        rr      l
        djnz    vn_r
        jr      vn_z
vn_ev:  ld      a,h
        and     0Fh
        ld      h,a
vn_z:   xor     a
        ret
; HL = name -> A = its check byte
vf_hsh: ld      c,0
vh_c:   ld      a,(hl)
        or      a
        ld      a,c
        ret     z
        rlca
        add     a,(hl)
        ld      c,a
        inc     hl
        jr      vh_c
; the 16 entries of the sector
vf_dir: ld      ix,VF_SEC
        ld      b,16
vi_l:   push    bc
        call    vf_ent
        pop     bc
        ld      a,(vf_done)
        or      a
        ret     nz
        ld      de,32
        add     ix,de
        djnz    vi_l
        ret
vf_ent: ld      a,(ix+0)
        or      a
        jr      nz,ve_1
        inc     a
        ld      (vf_done),a             ; the end of the folder
        ret
ve_1:   cp      0E5h
        jr      z,ve_no
        cp      '.'
        jr      nz,ve_2
        cp      (ix+1)                  ; "..": the parent
        ret     nz
        ld      l,(ix+26)
        ld      h,(ix+27)
        ld      a,(vf_mode)
        or      a
        ret     nz
        ld      (vf_par),hl
        ret
ve_2:   ld      a,(ix+11)
        cp      0Fh
        jr      z,vf_pc
        and     08h
        jr      nz,ve_no
        ld      a,(vf_ok)
        or      a
        jr      z,ve_no
        ld      a,(vf_exp)
        dec     a
        jr      nz,ve_no
        push    ix
        pop     hl
        ld      b,11                    ; check sum of the 8.3 name
ve_s:   rrca
        add     a,(hl)
        inc     hl
        djnz    ve_s
        ld      hl,vf_chk
        cp      (hl)
        call    z,vf_att
ve_no:  xor     a
        ld      (vf_ok),a
        ret
; a piece of a long name
vf_pc:  ld      a,(ix+0)
        ld      c,a
        and     3Fh
        jr      z,ve_no
        cp      21
        jr      nc,ve_no
        ld      b,a                     ; B = its number
        bit     6,c
        jr      z,vp_m
        ld      a,(ix+13)
        ld      (vf_chk),a
        push    bc
        ld      hl,VF_NM                ; the end mark behind the last piece
        ld      de,26
vp_e:   add     hl,de
        djnz    vp_e
        ld      (hl),b
        inc     hl
        ld      (hl),b
        pop     bc
        ld      a,1
        ld      (vf_ok),a
        jr      vp_st
vp_m:   ld      a,(vf_ok)
        or      a
        ret     z
        ld      a,(vf_exp)
        dec     a
        cp      b
        jr      nz,ve_no
        ld      a,(vf_chk)
        cp      (ix+13)
        jr      nz,ve_no
vp_st:  ld      a,b
        ld      (vf_exp),a
        ld      hl,VF_NM-26
        ld      de,26
vp_a:   add     hl,de
        djnz    vp_a
        ex      de,hl
        push    ix
        pop     hl
        inc     hl
        ld      b,5
        call    vp_cp
        inc     hl
        inc     hl
        inc     hl
        ld      b,6
        call    vp_cp
        inc     hl
        inc     hl
        ld      b,2
vp_cp:  ld      a,(hl)                  ; B characters, FFFF -> 0
        inc     hl
        and     (hl)
        inc     a
        jr      z,vp_f
        dec     hl
        ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        ld      a,(hl)
        ld      (de),a
        inc     de
        jr      vp_n
vp_f:   ld      (de),a
        inc     de
        ld      (de),a
        inc     de
vp_n:   inc     hl
        djnz    vp_cp
        ret
; the name is complete: IX = its 8.3 entry -> find it in the list, keep the name in the VRAM
vf_att: ld      a,(vf_mode)
        or      a
        jr      z,va_f
        ld      l,(ix+26)               ; the parent: only the folder we are in
        ld      h,(ix+27)
        ld      de,(vf_me)
        or      a
        sbc     hl,de
        ret     nz
        ld      a,1
        ld      (vf_done),a
        ld      a,250
        jr      va_w
va_f:   push    ix
        pop     hl
        ld      de,vf_83
        ld      b,8
        call    va_p
        ld      a,(hl)
        cp      ' '
        jr      z,va_e
        ld      a,'.'
        ld      (de),a
        inc     de
        ld      b,3
        call    va_p
va_e:   xor     a
        ld      (de),a
        ld      hl,vf_83
        call    vf_hsh
        ld      e,a                     ; E = the check byte looked for
        ld      hl,VF_HS
        ld      a,(br_tot)
        ld      c,a
        ld      b,0
va_l:   ld      a,b                     ; (BC = records left)
        or      c
        ret     z
        ld      a,e
        cpir
        ret     nz
        push    hl
        push    bc
        push    de
        dec     l                       ; L = the record
        ld      h,0
        ld      b,l
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,BR_ENT+1
        add     hl,de
        ld      de,vf_83
va_c:   ld      a,(de)
        cp      (hl)
        jr      nz,va_n
        inc     hl
        inc     de
        or      a
        jr      nz,va_c
        ld      a,b
        pop     de
        pop     bc
        pop     hl
va_w:   push    af                      ; A = the slot
        ld      hl,VF_NM                ; UCS-2 -> the kept form
        ld      de,VF_OUT
        ld      b,84
vq_l:   ld      c,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        push    af
        or      c
        jr      z,vq_e
        ld      a,b
        cp      5
        jr      c,vq_x
        pop     af
        or      a
        jr      nz,vq_h
        bit     7,c
        jr      z,vq_1
vq_h:   cp      80h
        jr      nc,vq_2
        push    af
        ld      a,1
        call    vq_p
        pop     af
vq_2:   call    vq_p
vq_1:   ld      a,c
        call    vq_p
        jr      vq_l
vq_x:   ld      a,'.'                   ; longer than the slot
        call    vq_p
        call    vq_p
vq_e:   pop     af
        xor     a
        ld      (de),a
        ld      a,85                    ; the bytes with the 0 (a low byte may be 0 too: AC00h)
        sub     b
        ld      l,a
        pop     af
        ld      d,40h
        call    vf_ad
        ld      b,l
        ld      hl,VF_OUT
va_o:   ld      a,(hl)
        out     (98h),a
        inc     hl
        djnz    va_o
        ei
        ret
vq_p:   ld      (de),a
        inc     de
        dec     b
        ret
va_n:   pop     de
        pop     bc
        pop     hl
        jp      va_l
; B characters without the blanks at the end; HL moves over all of them
va_p:   ld      a,(hl)
        inc     hl
        cp      ' '
        jr      z,va_q
        ld      (de),a
        inc     de
va_q:   djnz    va_p
        ret

        defs    L_BASE+13FEh-$
        defw    BSTAMP
