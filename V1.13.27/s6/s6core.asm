; ============================================================
;  s6ui.asm - X86MVUI.OVL (V1.11.25): the SCREEN 6 (512 x 212, 4 colours) file browser, drive popup and settings page of X86MV
;  white page, black text, blue bars (the same family as the play bar), yellow only for the folder icon
;  read to 5000h by X86MV.COM; entry table: +0 full page, +3 selection moved, +6 popup (drives / the values of a setting), +9 settings page
;  build: pasmo --bin s6ui.asm X86MVUI.OVL   (s6syms.inc = symbols of X86MV.COM)
;  design: X86MSX방_전달문서_MV6_파일브라우저_설정_SCREEN6 (all coordinates below are from it)
; ============================================================
        org     5000h
        include "s6syms.inc"
        include "stampm.inc"            ; BSTAMP of the module (build.py: the same value as the main program's)
VC_CAPS equ     718Eh
VK_NAME equ     9912h                   ; V1.13.21: module L l_name (names read from the disk), it goes on to vk.asm vk_name 7618h
FONTC   equ     0B200h
FONTW   equ     0B500h
ROWBUF  equ     8000h                   ; BUF is free while the list is shown (the page is drawn straight into the VRAM)
TBUF    equ     8400h
BR_ENT  equ     6000h
BR_STR  equ     7F90h
BR_DIR  equ     7F50h
BDOS    equ     0005h
        include "s6vars.inc"

C_WHITE equ     0                       ; palette numbers (s6_pal)
C_BLACK equ     1
C_BLUE  equ     2
C_YELL  equ     3
C_PANEL equ     4                       ; V1.13.0: 16 colours (s6pal.inc)
C_GREY  equ     5
C_MID   equ     6
C_TOP   equ     14                      ; V1.13.19: the title bar (indigo); the palette entries 14 and 13 are set in s6pal.inc
C_SIDE  equ     13                      ; the left panel (dark green, the colour of the TAB key)
BARH    equ     177                     ; V1.13.4: the scroll bar is 177 pixels high from y = 16 (5 tile rows)
CELLS   equ     20                      ; V1.13.4: the 4 x 5 tiles of the right side (the name is on the picture, a tile is 36 pixels high)
DY13    equ     0                       ; (V1.13.3 had 6: the content area lower; V1.13.4 fills the area with 5 tile rows)
LIST_Y  equ     16+DY13
T_INFO  equ     4000h                   ; V1.12.0: X86MVT.OVL (thumbnails, length, size) is read to 4000h (the audio ring is free while the list is shown)
T_THUMB equ     4003h
T_KEYS  equ     4006h                   ; V1.13.6: the help bar
T_DRV   equ     400Ch                   ; V1.13.6: the drive dropdown; a chosen drive goes on in dp_go (never comes back), a cancel returns
T_SET   equ     400Fh                   ; V1.13.6: the settings dropdown
T_TTL   equ     4012h                   ; V1.13.6: the arrows of the title bar
T_DD    equ     4009h                   ; V1.13.6: the dropdown (dd_* variables set by the caller): A = the chosen item, 0FFh = cancelled
OFS_T   equ     4000h                   ; its place in X86MV.OVL
OFS_L   equ     5400h                   ; V1.13.17: the list view module (X86MVL, 1536 bytes) is read to L_BASE
L_BASE  equ     9900h
L_LEN   equ     1400h                   ; V1.13.21: + the long file names of DOS drives (9900h-AAFFh); V1.13.23: the full width list; V1.13.26: up to ACFFh
L_ROWS  equ     L_BASE
L_BAR   equ     L_BASE+3
L_UPD   equ     L_BASE+6
L_GM    equ     L_BASE+9
L_FRAME equ     L_BASE+12
L_SET   equ     L_BASE+15
L_IDL   equ     L_BASE+21
MB_BUF  equ     6FA0h                   ; the program folder (main: mb_buf)
BR_MC   equ     71B0h                   ; V1.12.0: files of each screen mode in this folder (browser.inc br_mkview)

IF S6SET
        jp      s6_nop                  ; +0 (the settings module has no list)
        jp      s6_nop                  ; +3
        jp      s6_pop                  ; +6 the popup of the values of a setting
        jp      s6_set                  ; +9 the settings page
        jp      s6_supd                 ; +12 V1.11.27: only the rows set_old and set_sel (and the help line) again
        jp      s6_psave                ; +15 V1.11.27: the picture under the popup of the item set_sel -> page 1
        jp      s6_prest                ; +18 and back
ELSE
        jp      s6_show                 ; +0 full page
        jp      s6_upd                  ; +3 selection moved
        jp      s6_nop                  ; +6 (the drive popup is gone since V1.11.49)
        jp      s6_gm                   ; +9 V1.12.0: A = 0 up, 1 down, 2 left, 3 right: move the tile selection and redraw
        jp      s6_dd                   ; +12 V1.13.6: the drive dropdown (the T module); then the list again
        jp      s6_st                   ; +15 V1.13.6: the settings dropdown
        jp      s6_quit                 ; +18 V1.13.13: ESC in the list: the V9968 back to normal speed, then the end
        ld      a,(s6_lv)               ; +21 V1.13.25: a frame without a new key (br_loop): the list view may make the picture of the selected film
        cp      3
        jp      z,L_IDL
        jp      br_loop
s6_lv:  defb    1                       ; +32 (5020h, br_tab of browser.inc reads it): V1.13.17: bit 0 = list view wanted (the default), bit 1 = module L is loaded
        defw    s6_pal                  ; 5021h (modules L and C): the palette of the list
        defb    0                       ; 5023h: V1.13.27: the pictures: 0 = tiles 96 x 26, 1 = list view 128 x 36, 2 = list view 192 x 54 in colour (the cartridge has EXTCAP bit 4)
ENDIF
s6_nop: ret
IF S6SET
ELSE
s6_dd:  ld      a,(t_ok)                ; V1.13.6: D = the drives as a dropdown under the title bar (built by the T module)
        or      a
        jp      z,VC_POP                ; no T module: the old drive list
        call    T_DRV
        jp      br_again
s6_st:  ld      a,(t_ok)
        or      a
        jp      z,br_settings           ; no T module: the old settings page
        ld      a,(s6_lv)
        and     2
        jr      z,sst_t
        call    L_SET
        jp      br_again
sst_t:  call    T_SET
        jp      br_again
ENDIF

        include "s6eng.inc"

; ======================= shapes =======================
; call s6_btnr / defw x,y,w,h : a white button: black 1 pixel frame, the corners cut in two steps
IF S6SET
s6_btnr:pop     hl
        ld      de,b_x
        ld      bc,8
        ldir
        push    hl
s6_btnw:ld      hl,(b_x)                ; white inside
        ld      (s6_rx),hl
        ld      hl,(b_y)
        ld      (s6_ry),hl
        ld      hl,(b_w)
        ld      (s6_rw),hl
        ld      hl,(b_h)
        ld      (s6_rh),hl
        xor     a
        ld      (s6_rc),a
        call    s6_fill
ENDIF
s6_btn: ld      a,C_BLACK
        ld      (s6_rc),a
        ld      hl,(b_x)                ; top and bottom lines (x+2 .. x+w-3)
        inc     hl
        inc     hl
        ld      (s6_rx),hl
        ld      hl,(b_w)
        dec     hl
        dec     hl
        dec     hl
        dec     hl
        ld      (s6_rw),hl
        ld      hl,1
        ld      (s6_rh),hl
        ld      hl,(b_y)
        ld      (s6_ry),hl
        call    s6_fill
        ld      hl,(b_y)
        ld      de,(b_h)
        add     hl,de
        dec     hl
        ld      (s6_ry),hl
        call    s6_fill
        ld      hl,(b_y)                ; left and right lines (y+2 .. y+h-3)
        inc     hl
        inc     hl
        ld      (s6_ry),hl
        ld      hl,(b_h)
        dec     hl
        dec     hl
        dec     hl
        dec     hl
        ld      (s6_rh),hl
        ld      hl,1
        ld      (s6_rw),hl
        ld      hl,(b_x)
        ld      (s6_rx),hl
        call    s6_fill
        ld      hl,(b_x)
        ld      de,(b_w)
        add     hl,de
        dec     hl
        ld      (s6_rx),hl
        call    s6_fill
        ld      hl,1                    ; the four corner dots: (x+1, y+1) (x+w-2, y+1) (x+w-2, y+h-2) (x+1, y+h-2)
        ld      (s6_rh),hl
        ld      hl,(b_y)
        inc     hl
        ld      (s6_ry),hl
        ld      hl,(b_x)
        inc     hl
        ld      (s6_rx),hl
        call    s6_fill
        ld      hl,(b_x)
        ld      de,(b_w)
        add     hl,de
        dec     hl
        dec     hl
        ld      (s6_rx),hl
        call    s6_fill
        ld      hl,(b_y)
        ld      de,(b_h)
        add     hl,de
        dec     hl
        dec     hl
        ld      (s6_ry),hl
        call    s6_fill
        ld      hl,(b_x)
        inc     hl
        ld      (s6_rx),hl
        jp      s6_fill

; DE = x, A = y of the first row: a black 8 x 4 arrow pointing down
IF S6SET
s6_arrow:
        ld      (s6_rx),de
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      a,C_BLACK
        ld      (s6_rc),a
        ld      hl,8
        ld      (s6_rw),hl
        ld      hl,1
        ld      (s6_rh),hl
        ld      b,4
ar_l:   push    bc
        call    s6_fill
        pop     bc
        ld      hl,(s6_rx)
        inc     hl
        ld      (s6_rx),hl
        ld      hl,(s6_rw)
        dec     hl
        dec     hl
        ld      (s6_rw),hl
        ld      hl,(s6_ry)
        inc     hl
        ld      (s6_ry),hl
        djnz    ar_l
        ret
ENDIF

IF S6SET
; the blue title bar with "X86MV" (14 pixels high); the page title follows (text y 2: the glyphs stand 3 pixels from the top)
s6_title:
        call    s6_rect
        defw    0,0,512,14
        defb    C_BLUE
        call    s6_l
        defw    6
        defb    2,C_WHITE,C_BLUE
        defb    "X86MV",0,"X86MV",0
        ret

; the info line area (a blue line at row 183, rows 184..196 white) and the blue help bar (rows 198..211)
s6_ibar:call    s6_rect                 ; V1.13.0: a quiet strip (panel colour)
        defw    0,183,512,14
        defb    C_PANEL
        ret
ENDIF
s6_hbar:call    s6_rect
        defw    0,197,512,1
        defb    C_MID
        ret

IF S6SET
; call kd / defw x / defb y / defb key E,0,key K,0, word E,0,word K,0 : a help bar entry, the key white, its word black, 6 pixels behind the key
kd:     pop     hl
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,(hl)
        inc     hl
        ld      (s6_ty),a
        ld      (s6_tx),de
        ld      a,C_BLACK
        ld      (s6_fg),a
        ld      a,C_PANEL
        ld      (s6_bg),a
        ld      de,500
        ld      (s6_lim),de
        call    lb_draw                 ; the key
        push    hl
        ld      hl,(s6_tx)              ; x of the word = the key's left byte + its width + 6
        ld      a,l
        and     0FCh
        ld      l,a
        ld      de,(s6_cx)
        add     hl,de
        ld      de,6
        add     hl,de
        ld      (s6_tx),hl
        ld      a,C_GREY
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        pop     hl
        call    lb_draw
        jp      (hl)

ENDIF
IF S6SET
ELSE
; ======================= the file browser =======================
; V1.12.0: read the thumbnail module (X86MV.OVL at OFS_T) to 4000h; t_ok = 1 when it is there and from this build
s6_ldt: xor     a
        ld      (t_ok),a
        ld      hl,MB_BUF
        ld      de,ROWBUF
ld_c:   ld      a,(hl)
        or      a
        jr      z,ld_n
        ldi
        jr      ld_c
ld_n:   ld      hl,s_ovl
        ld      bc,12
        ldir
        ld      de,ROWBUF
        ld      a,1
        ld      c,43h                   ; _OPEN
        call    BDOS
        or      a
        ret     nz
        ld      a,b
        ld      (t_h),a
        ld      de,0
        ld      hl,OFS_T
        xor     a
        ld      c,4Ah                   ; _SEEK
        call    BDOS
        ld      a,(t_h)
        ld      b,a
        ld      de,4000h
        ld      hl,1000h
        ld      c,48h                   ; _READ
        call    BDOS
        ld      a,(t_h)                 ; V1.13.17: the list view module L (its stamp decides s6_lv bit 1)
        ld      b,a
        ld      de,0
        ld      hl,OFS_L
        xor     a
        ld      c,4Ah                   ; _SEEK
        call    BDOS
        ld      a,(t_h)
        ld      b,a
        ld      de,L_BASE
        ld      hl,L_LEN
        ld      c,48h                   ; _READ
        call    BDOS
        ld      a,(t_h)
        ld      b,a
        ld      c,45h                   ; _CLOSE
        call    BDOS
        ld      hl,s6_lv
        res     1,(hl)
        ld      hl,(L_BASE+L_LEN-2)
        ld      de,BSTAMP
        or      a
        sbc     hl,de
        ld      a,h
        or      l
        jr      nz,ld_nl
        ld      hl,s6_lv
        set     1,(hl)
ld_nl:  ld      hl,(4000h+0FFEh)
        ld      de,BSTAMP
        or      a
        sbc     hl,de
        ld      a,h
        or      l
        ret     nz
        inc     a
        ld      (t_ok),a
        ret
s6_quit:di
        xor     a
        out     (99h),a
        ld      a,94h                   ; R#20 = 0
        out     (99h),a
        ld      a,(VC_CAPS)
        rlca
        jr      nc,qt_l
        ld      a,80h                   ; V9968: locked again, as after a reset
        out     (9Ch),a
qt_l:   ei
        jp      quit
s6_show:ld      a,(br_part)             ; TAB: the screen mode changed - the frame, the help line and the palette stay
        or      a
        jr      z,sh_f
        xor     a
        ld      (br_part),a
        call    s6_frame                ; (the count at the right end)
        call    s6_side
        call    s6_rows
        call    s6_bar
        jp      s6_info
sh_f:   call    s6_ldt
        ld      hl,9000h                ; the picture tags and the empty floppy table: not trusted after a full redraw (a new folder, a play, the settings)
        ld      de,9001h
        ld      bc,71
        ld      (hl),0
        ldir
        call    s6_init
        call    s6_frame
        call    s6_side
        call    s6_rows
        call    s6_bar
        call    s6_bbar
        call    s6_info
        call    s6_hbar
s6_keys:ld      a,(t_ok)                ; V1.13.6: the help bar is drawn by the T module (it moved there to free room here)
        or      a
        ret     z
        jp      T_KEYS

s6_frame:
        ld      a,(s6_lv)               ; V1.13.17: the title bar is drawn by module L (the chips); without it there is none
        and     2
        ret     z
        jp      L_FRAME
s_scn:  defb    5,8,12,13,14,5
; V1.13.0: the left panel (x 4..71): ALL and the screen modes that have files in this folder (BR_MC counts), the mode of br_fmt on a blue pill
s6_side:ld      a,(br_host)
        or      a
        ret     nz                      ; the library and the drive list have no modes
        xor     a
        ld      (u_i),a
        ld      a,19+DY13               ; V1.13.3: the content area 6 pixels lower (equal space above and below)
        ld      (u_ty),a
sd_l:   ld      a,(u_i)
        or      a
        jr      nz,sd_m
        ld      hl,(br_tot)
        jr      sd_c
sd_m:   ld      e,a
        ld      d,0
        ld      hl,BR_MC
        add     hl,de
        ld      l,(hl)
        ld      h,0
sd_c:   ld      a,h
        or      l
        jp      z,sd_n                  ; none of this mode here
        push    hl
        ld      a,(br_fmt)
        ld      hl,u_i
        cp      (hl)
        ld      a,C_GREY
        ld      b,C_SIDE
        jr      nz,sd_a
        ld      a,C_WHITE
        ld      b,C_BLUE
sd_a:   ld      (u_fg),a
        ld      a,b
        ld      (u_bg),a
        ld      (s6_rc),a
        ld      a,(u_ty)
        sub     2
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,13
        ld      (s6_rh),hl
        ld      hl,6
        ld      (s6_rx),hl
        ld      hl,64
        ld      (s6_rw),hl
        call    s6_fill                 ; the pill: two rectangles (the corners are cut)
        ld      hl,4
        ld      (s6_rx),hl
        ld      hl,68
        ld      (s6_rw),hl
        ld      hl,9
        ld      (s6_rh),hl
        ld      a,(u_ty)
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        call    s6_fill
        ld      a,(u_i)                 ; the colour dot of the mode
        ld      e,a
        ld      d,0
        ld      hl,s_dc
        add     hl,de
        ld      a,(hl)
        ld      (s6_rc),a
        ld      hl,8
        ld      (s6_rx),hl
        ld      hl,4
        ld      (s6_rw),hl
        ld      (s6_rh),hl
        ld      a,(u_ty)
        add     a,3
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        call    s6_fill
        call    s6_setrow
        ld      hl,17
        ld      (s6_tx),hl
        ld      a,(u_i)                 ; the name: 9 bytes each
        ld      e,a
        ld      d,0
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,de
        ld      de,s_md
        add     hl,de
        call    s6_u8
        pop     hl
        ld      de,BR_STR
        call    utoa
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      a,1
        ld      (s6_al),a
        ld      hl,70
        ld      (s6_tx),hl
        ld      hl,BR_STR
        call    s6_u8
        ld      a,(u_ty)
        add     a,14
        ld      (u_ty),a
sd_n:   ld      hl,u_i
        inc     (hl)
        ld      a,(hl)
        cp      10
        jp      c,sd_l
        ret
s_md:   defb    "ALL",0,0,0,0,0,0
        defb    "MV2",0,0,0,0,0,0
        defb    "MV5",0,0,0,0,0,0
        defb    "MV6",0,0,0,0,0,0
        defb    "MV7",0,0,0,0,0,0
        defb    "MV8",0,0,0,0,0,0
        defb    "MVA",0,0,0,0,0,0
        defb    "MVB",0,0,0,0,0,0
        defb    "MVC",0,0,0,0,0,0
        defb    "MP4",0,0,0,0,0,0
s_dc:   defb    1,9,8,11,7,3,10,12,12,15
s_gae:  defb    0EAh,0B0h,9Ch           ; "개"

IF S6SET
; HL = x, BC = width limit: BR_STR in black on white at y 19 (inside a button)
fr_txt: ld      (s6_tx),hl
        ld      (s6_lim),bc
        ld      a,19
        ld      (s6_ty),a
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      hl,BR_STR
        jp      s6_u8
ENDIF

; path line: DOS "A:\dir" (or the USB path built by main) -> BR_STR
s6_path:
        ld      a,(br_host)
        cp      2
        jp      z,br_upath
        ld      c,19h                   ; _CURDRV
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
        ret

; the 9 tiles (3 x 3)
s6_rows:ld      a,(s6_lv)               ; V1.13.17: the list view (module L)
        cp      3
        jp      z,L_ROWS
        call    s6_align
        xor     a
        ld      (th_late),a
        ld      (th_chk),a              ; V1.13.6: the selected tile first, and its picture is always made
        ld      hl,(br_sel)
        ld      de,(br_top)
        or      a
        sbc     hl,de
        ld      a,0FFh
        ld      (sr_s),a
        ld      a,h
        or      a
        jr      nz,sr_g
        ld      a,l
        cp      CELLS
        jr      nc,sr_g
        ld      (sr_s),a
        call    s6_row
sr_g:   ld      a,(th_en)               ; the other tiles: a key press skips their pictures (th_late: made later)
        ld      (th_chk),a
        xor     a
sr_l:   ld      hl,sr_s
        cp      (hl)
        jr      z,sr_k
        push    af
        call    s6_row
        pop     af
sr_k:   inc     a
        cp      CELLS
        jr      c,sr_l
        xor     a
        ld      (th_chk),a
        ret
th_en:  defb    0
th_chk: defb    0
th_late:defb    0
sr_s:   defb    0
; NZ = a key of the browser is down (rows 7 and 8)
s6_kdn: di
        in      a,(0AAh)
        and     0F0h
        or      8
        out     (0AAh),a
        in      a,(0A9h)
        cpl
        and     0F1h
        ld      b,a
        in      a,(0AAh)
        and     0F0h
        or      7
        out     (0AAh),a
        in      a,(0A9h)
        cpl
        and     0ACh
        or      b
        ei
        ret

; A = tile 0..15: draws the entry br_top + A (or an empty tile).  V1.13.0 tile = plate x 80 + 106 * column, y 17 + 41 * row, 104 x 40: the picture frame (x+3, y+2, 98 x 28) with the picture 96 x 26 inside, the name under it
s6_row: ld      (u_i),a
        ld      c,a
        and     3
        ld      b,a
        ld      hl,80
        ld      de,106
        inc     b
        jr      sr_x1
sr_x:   add     hl,de
sr_x1:  djnz    sr_x
        ld      (u_tx),hl
        ld      a,c
        rrca
        rrca
        and     7                       ; V1.13.4: 5 rows
        ld      b,a
        ld      a,17+DY13
        inc     b
        jr      sr_t
sr_y:   add     a,36                    ; V1.13.4: the tile pitch (was 41)
sr_t:   djnz    sr_y
        ld      (u_ty),a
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
        xor     a                       ; empty tile
        ld      (u_bg),a
        jp      s6_tilefill
sw_e:   ld      hl,(u_idx)              ; the selected tile: a blue plate, the picture edge and the name light; the others quiet
        ld      de,(br_sel)
        or      a
        sbc     hl,de
        ld      a,C_GREY
        ld      b,C_WHITE
        ld      c,C_MID
        jr      nz,sw_ns
        ld      a,C_WHITE
        ld      b,C_BLUE
        ld      c,C_BLACK
sw_ns:  ld      (u_fg),a
        ld      a,b
        ld      (u_bg),a
        ld      a,c
        ld      (b_c),a
        call    s6_tilefill
        ld      hl,(u_tx)               ; the edge of the picture
        inc     hl
        inc     hl
        inc     hl
        ld      (b_x),hl
        ld      a,(u_ty)
        add     a,2
        ld      l,a
        ld      h,0
        ld      (b_y),hl
        ld      hl,98
        ld      (b_w),hl
        ld      hl,28
        ld      (b_h),hl
        call    pp_box
        ld      hl,(u_tx)               ; the picture area (a folder icon or the thumbnail goes on it)
        inc     hl
        inc     hl
        inc     hl
        inc     hl
        ld      (s6_rx),hl
        ld      a,(u_ty)
        add     a,3
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,96
        ld      (s6_rw),hl
        ld      hl,26
        ld      (s6_rh),hl
        ld      a,C_PANEL
        ld      (s6_rc),a
        call    s6_fill
        ld      hl,(u_idx)
        call    br_entaddr
        ld      (u_ent),hl
        ld      a,(hl)
        cp      2
        jr      z,sw_nm                 ; a film: its picture comes from the thumbnail module
        ld      a,C_YELL                ; a folder: the icon (12 x 6)
        ld      (s6_fg),a
        ld      a,C_PANEL
        ld      (s6_bg),a
        ld      hl,ic_fold
        ld      de,BMB
        ld      bc,12
        ldir
        ld      a,6
        ld      (s6_bh),a
        ld      (s6_nr),a
        ld      a,2
        ld      (s6_bpr),a
        xor     a
        ld      (s6_ro),a
        ld      hl,(u_tx)
        ld      de,8
        add     hl,de
        ld      (s6_tx),hl
        ld      a,(u_ty)
        add     a,6
        ld      (s6_ty),a
        call    s6_clr
        call    s6_blt
        ld      hl,(s6_cx)
        ld      de,12
        add     hl,de
        ld      (s6_cx),hl
        call    s6_send
sw_nm:  ld      a,(t_ok)                ; the picture is made by the thumbnail module (X86MVT, 4000h) ...
        or      a
        jr      z,sw_n2
        ld      a,(th_chk)
        or      a
        jr      z,sw_th
        call    s6_kdn                  ; V1.13.6: a key is down: no picture now, s6_upd makes them when the key is up
        jr      z,sw_th
        ld      a,1
        ld      (th_late),a
        jr      sw_n2
sw_th:  ld      hl,(u_idx)
        call    T_THUMB
sw_n2:  ld      a,(u_ty)                ; ... and the name goes ON the picture, bottom left (rows 19..28 of the tile), white on a dark chip
        add     a,18
        ld      (u_ty),a
        call    s6_setrow
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      hl,(u_tx)
        ld      de,5
        add     hl,de
        ld      (s6_tx),hl
        ld      hl,94
        ld      (s6_lim),hl
        ld      hl,(u_ent)
        call    s6_nm
        ld      a,(u_ty)
        sub     18
        ld      (u_ty),a                ; the tile's top again
        ret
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
; icons 12 x 6 (two bytes a row)
ic_fold:defb    0F8h,00h, 0FFh,0F0h, 0FFh,0F0h, 0FFh,0F0h, 0FFh,0F0h, 0FFh,0F0h

; s6_ty, colours for the entry text of the current row (the glyphs stand 2 pixels below the row top)
s6_setrow:
        ld      a,(u_ty)
        inc     a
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

; the tile plate (u_tx, u_ty, 104 x 40) in colour u_bg
s6_tilefill:
        ld      hl,(u_tx)
        ld      (s6_rx),hl
        ld      a,(u_ty)
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      hl,104
        ld      (s6_rw),hl
        ld      hl,32                   ; V1.13.4: 32 high (was 40)
        ld      (s6_rh),hl
        ld      a,(u_bg)
        ld      (s6_rc),a
        jp      s6_fill

; keep the first tile on a row start (a multiple of 3) and the selection inside the 9 tiles
s6_align:
        ld      a,(br_top)
        ld      c,a
al_m:   cp      4
        jr      c,al_d
        sub     4
        jr      al_m
al_d:   ld      b,a
        ld      a,c
        sub     b
        ld      l,a
        ld      h,0
        ld      (br_top),hl
        ld      de,CELLS
        add     hl,de
        ex      de,hl
        ld      hl,(br_sel)
        or      a
        sbc     hl,de
        ret     c
        ld      hl,(br_top)
        ld      de,4
        add     hl,de
        ld      (br_top),hl
        ret

; A = 0 up, 1 down, 2 left, 3 right: the selection moves, the old state goes to br_osel / br_otop, the changed tiles are drawn again
s6_gm:  ld      c,a
        ld      a,(s6_lv)
        cp      3
        jp      z,L_GM
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        ld      (br_osel),hl
        ld      de,(br_top)
        ld      (br_otop),de
        ld      a,c
        cp      2
        jr      nc,gm_h
        or      a
        jr      nz,gm_d
        ld      de,4                    ; up: one row
        or      a
        sbc     hl,de
        ret     c
        jr      gm_s
gm_d:   ld      de,4                    ; down: one row, or the last entry
        add     hl,de
        ld      de,(br_cnt)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,gm_s
        ld      hl,(br_cnt)
        dec     hl
        jr      gm_s
gm_h:   jr      nz,gm_r
        ld      a,h                     ; left
        or      l
        ret     z
        dec     hl
        jr      gm_s
gm_r:   inc     hl                      ; right
        ld      de,(br_cnt)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        ret     nc
gm_s:   ld      (br_sel),hl
        ld      de,(br_top)
        or      a
        sbc     hl,de
        jr      nc,gm_a
        ld      hl,(br_sel)
        ld      (br_top),hl
gm_a:   jp      s6_upd
; scroll bar x 506..509, y 16..179: the track panel coloured, the thumb blue (its height = tiles shown / entries, its place = the first tile shown / entries)
s6_bar: ld      a,(s6_lv)
        cp      3
        jp      z,L_BAR
        call    s6_rect
        defw    506,16+DY13,4,164
        defb    C_PANEL
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      (u_tmp),hl
        ld      de,CELLS+1
        or      a
        sbc     hl,de
        ld      hl,BARH                 ; every entry fits: the thumb fills the bar
        ld      de,0
        jr      c,sb_d
        ld      hl,BARH*CELLS
        ld      de,(u_tmp)
        call    div16
        ld      a,l
        cp      6
        jr      nc,sb_h1
        ld      a,6
sb_h1:  ld      (sb_h),a
        ld      hl,(br_top)
        ld      a,BARH
        call    mulA
        ld      de,(u_tmp)
        call    div16
        ld      a,(sb_h)
        ld      c,a
        ld      a,BARH
        sub     c
        cp      l
        jr      nc,sb_p1
        ld      l,a
sb_p1:  ld      e,l
        ld      d,0
        ld      a,(sb_h)
        ld      l,a
        ld      h,0
sb_d:   ld      a,l
        ld      (sb_h),a
        ld      a,e
        ld      (sb_p),a
        ld      a,(sb_p)
        add     a,LIST_Y
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      a,(sb_h)
        ld      l,a
        ld      h,0
        ld      (s6_rh),hl
        ld      a,C_BLUE
        ld      (s6_rc),a
        ld      hl,506
        ld      (s6_rx),hl
        ld      hl,4
        ld      (s6_rw),hl
        jp      s6_fill

; the info line: the selected name (or the note of a failed play) at x 6, "sel/count" in blue at the right end
; V1.13.3: ONE bar (rows 198..211, the help bar): the keys at the left, then "SCREEN n", the length, the size, and "sel/count" in blue at the right end.
; A note of a failed play takes the whole bar once; the next time the bar is cleared and the keys are drawn again.
s6_bbar:call    s6_rect                 ; the whole bar
        defw    0,198,512,14
        defb    C_PANEL
        ret
s6_ibar2:call   s6_rect                 ; the right part (the info), the keys stay
        defw    424,198,88,14
        defb    C_PANEL
        ret
ib_nt:  defb    0
s6_info:ld      a,(ib_nt)
        or      a
        jr      z,si_a
        xor     a
        ld      (ib_nt),a
        call    s6_bbar
        call    s6_keys
si_a:   ld      hl,(br_note)
        ld      a,h
        or      l
        jr      z,si_b
        ld      a,1
        ld      (ib_nt),a
        call    s6_bbar
        jr      si_c
si_b:   call    s6_ibar2
si_c:   call    s6_rect                 ; the title bar right end: "SCREEN n" (module X86MVT) and "sel/count"
        defw    400,0,112,13
        defb    C_TOP
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_al),a
        ld      a,C_TOP
        ld      (s6_bg),a
        ld      a,200
        ld      (s6_ty),a
        ld      hl,6
        ld      (s6_tx),hl
        ld      hl,478
        ld      (s6_lim),hl
        ld      hl,(br_note)
        ld      a,h
        or      l
        jr      z,sf_nm
        ld      de,BR_STR               ; the one-line note of a failed play (shown once)
        ld      b,70                    ; V1.11.43: 70 (was 60): the no-cartridge note is 65 bytes (BR_STR + 22 bytes still lie below ROWBUF)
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
        ld      a,C_PANEL               ; V1.13.9: the note sits on the panel coloured bar
        ld      (s6_bg),a
        ld      hl,BR_STR
        call    s6_u8
        ld      a,C_TOP                 ; the title bar text after it is on the title bar colour
        ld      (s6_bg),a
        jr      sf_cn
sf_nm:  ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        call    br_entaddr
        ld      (u_ent),hl
        ld      a,(t_ok)                ; the length and the size of the selected file (module X86MVT)
        or      a
        jr      z,sf_cn
        ld      a,199
        ld      (u_ty),a
        ld      a,C_MID                 ; V1.13.9: the length and the size are light chips on a mid grey plate
        ld      (u_bg),a
        ld      a,C_BLACK
        ld      (u_fg),a
        ld      hl,466
        ld      (u_rx),hl
        call    T_INFO
        ld      a,C_TOP                 ; V1.13.9: the title bar text after the bar text is on the title bar colour
        ld      (s6_bg),a
sf_cn:  ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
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
        ld      a,C_BLUE
        ld      (s6_fg),a
        ld      a,1
        ld      (s6_al),a
        ld      a,2
        ld      (s6_ty),a
        ld      hl,506
        ld      (s6_tx),hl
        ld      hl,BR_STR
        jp      s6_u8

; the selection moved: br_osel, br_otop (before) -> redraw the changed rows, the bar and the info line
s6_upd: ld      a,(s6_lv)
        cp      3
        jp      z,L_UPD
        call    s6_align
        ld      hl,(br_top)
        ld      de,(br_otop)
        or      a
        sbc     hl,de
        jr      nz,su_all
        ld      hl,(br_osel)            ; cursor only: the old and the new row
        call    su_row
        ld      hl,(br_sel)
        call    su_row
        call    s6_info
        jr      su_late
su_all: ld      a,1
        ld      (th_en),a
        call    s6_rows
        xor     a
        ld      (th_en),a
        call    s6_bar
        call    s6_info
su_late:ld      a,(th_late)             ; pictures were skipped for a key press: now, when the key is up, make them
        or      a
        ret     z
        call    s6_kdn
        ret     nz
        jp      s6_rows

; HL = entry index -> redraw its row when it is on screen
su_row: ld      de,(br_top)
        or      a
        sbc     hl,de
        ret     c
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      CELLS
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
nm_v:   ld      a,(s6_lv)               ; V1.13.21: l_name is in module L: without it the 8.3 name
        and     2
        jr      z,nm_a
        pop     hl
        push    hl
        call    VK_NAME
        jr      c,nm_a
        pop     hl
        ld      hl,NMBUF
        jp      s6_u8
nm_a:   pop     hl
        jp      s6_u8
NMBUF   equ     7D80h

ENDIF
; ======================= popups (V1.12.0: only the settings module has them; the list module has no drive popup) =======================
IF S6SET
; (vc.asm: the list of drives dp_n, dp_id, dp_nm, dp_sel, dp_cur is theirs; the settings page fills them with the values of the item: dp_cur = 0FFh)
; the drives: x 6, y 31, w 112.  A setting: x 150, w 200, y = 13 below the top of its button.  Rows of 12 pixels, a black frame
DPS     equ     7000h
dp_n    equ     DPS+0
dp_sel  equ     DPS+1
dp_cur  equ     DPS+2
dp_id   equ     DPS+16                  ; ids: 0..7 DOS drive A:..H:, 80h+n USB drive n (a setting: the value, + 40h on the one set now)
dp_nm   equ     DPS+32                  ; names, 24 bytes each
PRH     equ     12

IF S6SET
ss_y:   defb    36,74,96                ; y of the item rows (18 high); the value button is 2 below
s6_pop: ld      hl,150                  ; a setting: x 150, w 200, y = 13 below the top of its button
        ld      (pg_x),hl
        ld      hl,200
        ld      (pg_w),hl
        ld      a,(set_sel)
        ld      e,a
        ld      d,0
        ld      hl,ss_y
        add     hl,de
        ld      l,(hl)
        ld      h,0
        ld      de,15                   ; button top (item y + 2) + 13
        add     hl,de
        ld      (pg_y),hl
ELSE
s6_pop: ld      hl,6                    ; the drives: x 6, y 31, w 112
        ld      (pg_x),hl
        ld      hl,31
        ld      (pg_y),hl
        ld      hl,112
        ld      (pg_w),hl
ENDIF
pp_g:   ld      a,(dp_n)                ; the height: 12 n + 2
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        inc     hl
        inc     hl
        ld      (b_h),hl
        ld      (s6_rh),hl
        ld      hl,(pg_x)
        ld      (b_x),hl
        ld      (s6_rx),hl
        ld      hl,(pg_y)
        ld      (b_y),hl
        ld      (s6_ry),hl
        ld      hl,(pg_w)
        ld      (b_w),hl
        ld      (s6_rw),hl
        xor     a
        ld      (s6_rc),a
        call    s6_fill                 ; white page
        ld      a,C_BLACK
        ld      (b_c),a
        call    pp_box                  ; frame
        xor     a
        ld      (u_i),a
pp_l:   ld      hl,dp_n
        ld      a,(u_i)
        cp      (hl)
        ret     nc
        call    pp_row
        ld      hl,u_i
        inc     (hl)
        jr      pp_l

; one entry: u_i = index
pp_row: ld      a,(u_i)                 ; y = pg_y + 1 + 12 i
        ld      l,a
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        ld      de,(pg_y)
        add     hl,de
        inc     hl
        ld      (s6_ry),hl
        ld      a,l
        ld      (u_ty),a
        ld      a,(dp_sel)
        ld      c,a
        ld      a,(u_i)
        cp      c
        ld      a,C_WHITE
        ld      b,C_BLACK
        jr      nz,pr_a
        ld      a,C_BLUE
        ld      b,C_WHITE
pr_a:   ld      (u_bg),a
        ld      (s6_rc),a
        ld      a,b
        ld      (u_fg),a
        ld      hl,(pg_x)               ; the row bar inside the frame
        inc     hl
        ld      (s6_rx),hl
        ld      hl,(pg_w)
        dec     hl
        dec     hl
        ld      (s6_rw),hl
        ld      hl,PRH
        ld      (s6_rh),hl
        call    s6_fill
        ld      a,(u_i)                 ; HL = the name of the entry (24 * i into dp_nm), E = its id
        ld      e,a
        ld      d,0
        ld      hl,dp_id
        add     hl,de
        ld      a,(hl)
        ld      (u_ext),a
        ld      l,e
        ld      h,0
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,dp_nm
        add     hl,de
IF S6SET
ELSE
        ld      a,(u_ext)               ; a drive: "C:" or "USBn name"
        bit     7,a
        jr      nz,pr_u
        add     a,'A'
        ld      de,BR_STR
        ld      (de),a
        inc     de
        ld      a,':'
        ld      (de),a
        inc     de
        jr      pr_z
pr_u:   and     7Fh
        inc     a                       ; V1.11.40: the cartridge counts from 0, the screen shows "Drive N" as USBN
        add     a,'0'
        push    af
        ld      a,(hl)                  ; the cartridge's name starts with "Drive n ": left out
        cp      'D'
        jr      nz,pr_n
        ld      de,8
        add     hl,de
pr_n:   ex      de,hl                   ; DE = the name
        ld      hl,BR_STR
        ld      (hl),'U'
        inc     hl
        ld      (hl),'S'
        inc     hl
        ld      (hl),'B'
        inc     hl
        pop     af
        ld      (hl),a
        inc     hl
        ld      (hl),' '
        inc     hl
        ex      de,hl                   ; HL = the name, DE = behind "USBn "
        ld      b,24
pr_c:   ld      a,(hl)
        or      a
        jr      z,pr_z
        ld      (de),a
        inc     hl
        inc     de
        djnz    pr_c
pr_z:   xor     a
        ld      (de),a
        ld      hl,BR_STR
ENDIF
pr_set: push    hl                      ; HL = the text of the row
        call    pr_tv
        ld      hl,(pg_w)               ; the drive popup is narrow: the name may use 100 pixels, a setting's value 150
        ld      de,-12
        add     hl,de
        ld      (s6_lim),hl
        ld      hl,(pg_x)
        ld      de,5
        add     hl,de
        ld      (s6_tx),hl
        pop     hl
        call    s6_u8
IF S6SET
        ld      a,(u_ext)
        bit     6,a
        ret     z
        call    pr_tv
        ld      a,(u_bg)
        cp      C_BLUE
        ld      a,C_BLUE
        jr      nz,pr_f
        ld      a,C_WHITE
pr_f:   ld      (s6_fg),a
        ld      a,1
        ld      (s6_al),a
        ld      hl,(pg_x)
        ld      de,(pg_w)
        add     hl,de
        ld      de,-5
        add     hl,de
        ld      (s6_tx),hl
        ld      hl,pr_now
        jp      lb_draw
pr_now: defb    "NOW",0,"현재",0
ENDIF
        ret
; the text colours of the current row
pr_tv:  ld      a,(u_ty)
        inc     a
        ld      (s6_ty),a
        ld      a,(u_fg)
        ld      (s6_fg),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        xor     a
        ld      (s6_al),a
        ld      hl,100
        ld      (s6_lim),hl
        ret
ENDIF

IF S6SET
; ======================= the settings page =======================
; set_sel = the item (0 MP4 SCREEN, 1 AT END, 2 SHOW FPS; V1.11.27: ASPECT is gone), vsc / rep / show_fps = the values (browser.inc owns the keys)
s6_set: call    s6_init
        call    s6_probe
        call    s6_title
        call    s6_l
        defw    48
        defb    2,C_WHITE,C_BLUE
        defb    "SETUP",0,"설정",0
        call    s6_lr
        defw    506
        defb    2,C_WHITE,C_BLUE
        defb    "ESC BACK",0,"ESC 돌아가기",0
        call    s6_l                    ; the two groups
        defw    12
        defb    22,C_BLUE,C_WHITE
        defb    "VIDEO",0,"영상",0
        call    s6_rect
        defw    12,33,488,1
        defb    C_BLUE
        call    s6_l
        defw    12
        defb    60,C_BLUE,C_WHITE
        defb    "PLAY",0,"재생",0
        call    s6_rect
        defw    12,71,488,1
        defb    C_BLUE
        xor     a
        ld      (u_i),a
ss_l:   call    ss_item
        ld      hl,u_i
        inc     (hl)
        ld      a,(hl)
        cp      3
        jr      c,ss_l
        call    s6_mach                 ; the box about this machine
        call    ss_help
        call    s6_hbar
        call    kd
        defw    6
        defb    200
        defb    "UP/DN",0,"↑↓",0,"MOVE",0,"이동",0
        call    kd
        defw    80
        defb    200
        defb    " ENTER ",0," ENTER ",0,"SET",0,"고르기",0
        call    kd
        defw    186
        defb    200
        defb    " ESC ",0," ESC ",0,"BACK",0,"돌아가기",0
        ret

; the line of help of the item set_sel (row 185)
ss_help:call    s6_ibar
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      a,185
        ld      (s6_ty),a
        ld      hl,6
        ld      (s6_tx),hl
        ld      hl,500
        ld      (s6_lim),hl
        ld      a,(set_sel)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,ss_hlp
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        jp      lb_draw

; V1.11.27: the rows set_old and set_sel again (a selection moved or a value changed) and the help line: 50 ms a row instead of 420 ms for the page
s6_supd:ld      a,(set_old)
        ld      (u_i),a
        call    ss_item
        ld      a,(set_sel)
        ld      hl,set_old
        cp      (hl)
        ret     z                       ; the same item: its value changed, the help line stays
        ld      (u_i),a
        call    ss_item
        jp      ss_help
; the rectangle under the popup of the item set_sel: x 148, w 204, y = the row + 15, h = 12 n + 2 -> pc_y, pc_h
pc_rect:ld      a,(set_sel)
        ld      e,a
        ld      d,0
        ld      hl,ss_y
        add     hl,de
        ld      a,(hl)
        add     a,15
        ld      (pc_y),a
        ld      a,(dp_n)
        ld      e,a
        add     a,a
        add     a,e
        add     a,a
        add     a,a
        add     a,2
        ld      (pc_h),a
        ret
s6_psave:                               ; page 0 -> page 1 (the same place, 256 lines lower)
        call    pc_rect
        ld      a,(pc_y)
        ld      l,a
        ld      e,a
        ld      h,0
        ld      d,1
        jr      pc_go
s6_prest:                               ; and back (the popup is gone)
        call    pc_rect
        ld      a,(pc_y)
        ld      l,a
        ld      e,a
        ld      h,1
        ld      d,0
pc_go:  ld      (pcb+2),hl              ; SY
        ld      (pcb+6),de              ; DY
        ld      hl,148
        ld      (pcb),hl                ; SX
        ld      (pcb+4),hl              ; DX
        ld      hl,204
        ld      (pcb+8),hl              ; NX
        ld      a,(pc_h)
        ld      (pcb+10),a              ; NY
        xor     a
        ld      (pcb+11),a
        ld      (pcb+12),a              ; colour (unused by HMMM)
        ld      (pcb+13),a              ; direction bits: VRAM to VRAM, left to right, top down
        ld      a,0D0h
        ld      (pcb+14),a              ; HMMM
        call    s6_vwait
        di
        ld      a,32
        out     (99h),a
        ld      a,91h
        out     (99h),a                 ; R#17 = 32, auto increment: the 15 bytes go to R#32..46
        ld      hl,pcb
        ld      bc,0F9Bh
        otir
        ei
        jp      s6_vwait

; item u_i: the row (blue when selected), its name, the value button with the value and the arrow
ss_item:ld      a,(u_i)
        ld      e,a
        ld      d,0
        ld      hl,ss_y
        add     hl,de
        ld      a,(hl)
        ld      (u_ty),a                ; y of the row
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      a,(set_sel)
        ld      hl,u_i
        cp      (hl)
        ld      a,C_WHITE
        ld      b,C_BLACK
        jr      nz,si_n
        ld      a,C_BLUE
        ld      b,C_WHITE
si_n:   ld      (u_bg),a
        ld      (s6_rc),a
        ld      a,b
        ld      (u_fg),a
        ld      hl,0
        ld      (s6_rx),hl
        ld      hl,512
        ld      (s6_rw),hl
        ld      hl,18
        ld      (s6_rh),hl
        call    s6_fill                 ; the row
        ld      a,(u_ty)                ; its name (x 12)
        add     a,4
        ld      (s6_ty),a
        ld      a,(u_fg)
        ld      (s6_fg),a
        ld      a,(u_bg)
        ld      (s6_bg),a
        ld      hl,12
        ld      (s6_tx),hl
        ld      hl,130
        ld      (s6_lim),hl
        xor     a
        ld      (s6_al),a
        ld      a,(u_i)
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,ss_lab
        add     hl,de
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        call    lb_draw
        ld      hl,150                  ; the button (x 150, 2 below the row, 200 x 14)
        ld      (b_x),hl
        ld      a,(u_ty)
        add     a,2
        ld      l,a
        ld      h,0
        ld      (b_y),hl
        ld      hl,200
        ld      (b_w),hl
        ld      hl,14
        ld      (b_h),hl
        call    s6_btnw
        ld      de,337
        ld      a,(u_ty)
        add     a,7
        call    s6_arrow
        ld      a,(u_i)                 ; the value: the name of the current choice
        or      a
        jr      nz,sv_1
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
        jr      sv_v
sv_1:   cp      1
        jr      nz,sv_3
        ld      a,(rep)
        add     a,a
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,s_rep
        add     hl,bc
        jr      sv_v
sv_3:   ld      a,(show_fps)
        or      a
        ld      hl,s_off
        jr      z,sv_v
        ld      hl,s_on
sv_v:   push    hl
        ld      a,(u_ty)
        add     a,4
        ld      (s6_ty),a
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      hl,155
        ld      (s6_tx),hl
        ld      hl,170
        ld      (s6_lim),hl
        pop     hl
        jp      s6_u8

; does the VRAM have 128 KB?  (write 55h at 10000h, 00h at 0: it reads 55h back only when address bit 16 exists) -> mc_v
s6_probe:
        call    s6_vwait
        di
        ld      a,4
        out     (99h),a
        ld      a,8Eh
        out     (99h),a                 ; R#14 = 4: A16
        xor     a
        out     (99h),a
        ld      a,40h
        out     (99h),a
        ld      a,55h
        out     (98h),a
        xor     a
        out     (99h),a
        ld      a,8Eh
        out     (99h),a                 ; R#14 = 0
        xor     a
        out     (99h),a
        ld      a,40h
        out     (99h),a
        xor     a
        out     (98h),a
        ld      a,4
        out     (99h),a
        ld      a,8Eh
        out     (99h),a
        xor     a
        out     (99h),a
        out     (99h),a                 ; read address 0 of bank 1
        in      a,(98h)
        ld      b,a
        xor     a
        out     (99h),a
        ld      a,8Eh
        out     (99h),a                 ; R#14 = 0
        ei
        ld      a,b
        sub     55h
        sub     1
        sbc     a,a
        and     1
        ld      (mc_v),a                ; 1 = 128 KB
        ret

; the box about this machine (x 12, y 150, 488 x 28): "THIS MACHINE V9958 (MSX2+), VRAM 128KB" / "Gfx9000 found ..."
s6_mach:call    s6_rect
        defw    12,150,488,28
        defb    C_WHITE
        ld      hl,12
        ld      (b_x),hl
        ld      hl,150
        ld      (b_y),hl
        ld      hl,488
        ld      (b_w),hl
        ld      hl,28
        ld      (b_h),hl
        ld      a,C_BLACK
        ld      (b_c),a
        call    pp_box
        ld      de,BR_STR
        ld      hl,mc_t1
        call    cp_lang
        ld      a,(vdplv)
        ld      hl,mc_9938
        cp      2
        jr      c,mc_a
        ld      hl,mc_9958
mc_a:   call    cp_str
        ld      a,(gen)                 ; 1 MSX2, 2 MSX2+, 3 turbo R: 12 bytes each
        dec     a
        and     3
        ld      c,a
        add     a,a
        add     a,c
        add     a,a
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,mc_gen
        add     hl,bc
        call    cp_str
        ld      hl,mc_t2
        call    cp_lang
        ld      hl,mc_t3
        call    cp_str
        ld      hl,mc_128
        ld      a,(mc_v)
        or      a
        jr      nz,mc_b
        ld      hl,mc_64
mc_b:   call    cp_str
        xor     a
        ld      (de),a
        ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      hl,18
        ld      (s6_tx),hl
        ld      hl,476
        ld      (s6_lim),hl
        ld      a,151
        ld      (s6_ty),a
        ld      hl,BR_STR
        call    s6_u8
        ld      hl,mc_g1                ; line 2: with a Gfx9000 (IDENT bit 6 of the cartridge) V9 FAST and V9 SHARP can be used
        ld      a,(VC_CAPS)
        and     40h
        jr      nz,mc_c
        ld      hl,mc_g0
mc_c:   ld      a,C_BLACK
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      de,18
        ld      (s6_tx),de
        ld      de,476
        ld      (s6_lim),de
        ld      a,163
        ld      (s6_ty),a
        jp      lb_draw
; DE = the language form of the pair at HL -> (DE) (no 0 behind); HL = behind the pair
cp_lang:call    sk_str                  ; V1.11.26: always the Korean form (the cartridge or the built-in dot font draws it)
cp_str: ld      a,(hl)
        inc     hl
        or      a
        ret     z
        ld      (de),a
        inc     de
        jr      cp_str
sk_str: ld      a,(hl)
        inc     hl
        or      a
        jr      nz,sk_str
        ret
mc_t1:  defb    "THIS MACHINE ",0,"이 기종 ",0
mc_9938:defb    "V9938",0
mc_9958:defb    "V9958",0
mc_gen: defb    " (MSX2)",0,0,0,0,0
        defb    " (MSX2+)",0,0,0,0
        defb    " (turbo R)",0,0
mc_t2:  defb    ", ",0,", ",0
mc_t3:  defb    " VRAM ",0
mc_128: defb    "128KB",0
mc_64:  defb    "64KB",0
mc_g1:  defb    "Gfx9000 found, V9 FAST and V9 SHARP can be used",0,"Gfx9000 있음, V9 FAST, V9 SHARP",0
mc_g0:  defb    "No Gfx9000",0,"Gfx9000 없음",0

; the labels of the items and the help line of each
ss_lab: defw    ss_l0,ss_l2,ss_l3
ss_l0:  defb    "MP4 SCREEN",0,"MP4 화면",0
ss_l2:  defb    "AT END",0,"끝나면",0
ss_l3:  defb    "SHOW FPS",0,"FPS 표시",0
ss_hlp: defw    ss_h0,ss_h2,ss_h3
ss_h0:  defb    "The SCREEN an MP4 is shown on (only what this machine can do).",0,"MP4 영상 화면 고르기",0
ss_h2:  defb    "What happens when a movie ends.",0,"영상이 끝나면",0
ss_h3:  defb    "Show the frames per second while playing.",0,"FPS 표시 고르기",0

ENDIF

IF S6SET
        include "hf_st.inc"
ELSE
        include "hf_ui.inc"
ENDIF
        defs    5000h+0FFEh-$ ;SIZECHK
        defw    BSTAMP
