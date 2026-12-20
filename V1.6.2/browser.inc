; ============================================================
;  File browser (X86MV without a file name), settings panel, repeat, FPS counter
;  Text = Galmuri7 6x8 (same typeface as X86VIEW), drawn by gtext into BUF and sent with showframe.
;  List entries (16 bytes) at BR_ENT:  [0] type (0 = parent "..", 1 = folder, 2 = MV file), [1..13] name (ASCIIZ)
; ============================================================
BR_ENT  equ     6000h
BR_MAX  equ     250
BR_FIB  equ     7F00h           ; 64 byte FIB of _FFIRST / _FNEXT
BR_TMP  equ     7F40h           ; record being inserted
BR_DIR  equ     7F50h           ; _GETCD result (64 bytes)
BR_STR  equ     7F90h           ; text scratch (48 bytes)
BR_ROWS equ     9               ; entries per screen: each entry is 2 tile rows (16 pixels) high, so the 10 pixel Korean glyphs fit
BR_TILES equ    18              ; the 18 tile rows 4..21 of the list: a ring of BR_ROWS entries x 2

; ---- directory scan -------------------------------------------------
br_scan:
        ld      a,(br_host)
        or      a
        jp      nz,VC_LIST      ; inside the X86 Video library: the cartridge lists the host folder
        ld      hl,0
        ld      (br_cnt),hl
        ld      (br_sel),hl
        ld      (br_top),hl
        ld      a,(br_depth)
        or      a
        jr      z,bs_f
        ld      hl,rec_up               ; below the root: first entry is ".."
        ld      de,BR_ENT
        ld      bc,16
        ldir
        ld      hl,1
        ld      (br_cnt),hl
bs_f:   ld      a,(br_depth)
        or      a
        call    z,VC_ADDHOST    ; root: the "X86 VIDEO" folder (only with the cartridge)
        ld      de,s_star
        ld      b,10h                   ; files and folders
        ld      ix,BR_FIB
        ld      c,40h                   ; _FFIRST
        call    BDOS
        or      a
        ret     nz
bs_l:   call    br_add
        ld      ix,BR_FIB
        ld      c,41h                   ; _FNEXT
        call    BDOS
        or      a
        jr      z,bs_l
        ret

; FIB -> list entry (folders, and files whose extension starts with "MV")
br_add: ld      hl,(br_cnt)
        ld      de,BR_MAX
        or      a
        sbc     hl,de
        ret     nc
        ld      a,(BR_FIB+1)
        cp      '.'
        ret     z                       ; "." and ".." (the parent entry is made by br_scan)
        ld      a,(BR_FIB+14)
        and     08h
        ret     nz                      ; volume label
        ld      a,(BR_FIB+14)
        and     10h
        jr      z,ba_f
        ld      a,1
        jr      ba_k
ba_f:   call    br_ismv
        ret     c
        ld      a,2
ba_k:   ld      hl,BR_TMP
        ld      (hl),a
        inc     hl
        ex      de,hl
        ld      hl,BR_FIB+1
        ld      bc,13
        ldir
        xor     a
        ld      (de),a
        inc     de
        ld      (de),a
        jr      br_ins

; carry = the FIB name does not end in .MV?
br_ismv:ld      hl,BR_FIB+1
bm_l:   ld      a,(hl)
        or      a
        jr      z,bm_no
        inc     hl
        cp      '.'
        jr      nz,bm_l
        ld      a,(hl)
        and     0DFh
        cp      'M'
        jr      nz,bm_no
        inc     hl
        ld      a,(hl)
        and     0DFh
        cp      'V'
        jr      z,bm_ok
        cp      'P'                     ; .MP4 too (it is played by the X86 Video cartridge, else a note says so)
        jr      nz,bm_no
        inc     hl
        ld      a,(hl)
        cp      '4'
        jr      nz,bm_no
bm_ok:  or      a
        ret
bm_no:  scf
        ret

; HL = index -> HL = record address
br_entaddr:
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,BR_ENT
        add     hl,de
        ret

; HL = record A, DE = record B -> carry if A < B (type, then name)
br_cmp: ld      a,(de)
        ld      b,a
        ld      a,(hl)
        cp      b
        ret     nz
        inc     hl
        inc     de
        ld      c,13
bc1:    ld      a,(de)
        ld      b,a
        ld      a,(hl)
        cp      b
        ret     nz
        or      a
        ret     z
        inc     hl
        inc     de
        dec     c
        jr      nz,bc1
        or      a
        ret

; insert BR_TMP into the list in sorted order
br_ins: ld      hl,(br_cnt)             ; HL = candidate position
bi_l:   ld      a,h
        or      l
        jr      z,bi_at
        dec     hl
        push    hl
        call    br_entaddr
        ex      de,hl
        ld      hl,BR_TMP
        call    br_cmp
        pop     hl
        jr      c,bi_l                  ; new < entry[HL]: go further up
        inc     hl
bi_at:  push    hl                      ; position
        ld      de,(br_cnt)
        ex      de,hl
        or      a
        sbc     hl,de                   ; HL = entries to move up
        jr      z,bi_cp
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      b,h
        ld      c,l
        ld      hl,(br_cnt)
        call    br_entaddr
        dec     hl                      ; last byte of the last entry
        push    hl
        ld      de,16
        add     hl,de
        ex      de,hl
        pop     hl
        lddr
bi_cp:  pop     hl
        call    br_entaddr
        ex      de,hl
        ld      hl,BR_TMP
        ld      bc,16
        ldir
        ld      hl,(br_cnt)
        inc     hl
        ld      (br_cnt),hl
        ret

; ---- text helpers ---------------------------------------------------
; rtext: HL = string, D = y : right aligned at x = 250
rtext:  push    hl
        call    strw
        ld      c,a
        ld      a,250
        sub     c
        ld      e,a
        pop     hl
        jp      gtext

; utoa: HL = value (< 1000), DE = destination -> digits written without leading zeros, DE after the last
utoa:   xor     a
        ld      (ua_f),a
        ld      bc,100
        call    ua_d
        ld      bc,10
        call    ua_d
        ld      a,l
        add     a,'0'
        ld      (de),a
        inc     de
        ret
ua_d:   xor     a
ua_l:   or      a
        sbc     hl,bc
        jr      c,ua_e
        inc     a
        jr      ua_l
ua_e:   add     hl,bc
        ld      b,a
        ld      a,(ua_f)
        or      b
        ret     z
        ld      a,1
        ld      (ua_f),a
        ld      a,b
        add     a,'0'
        ld      (de),a
        inc     de
        ret

; fillk: D = cell row, E = first cell column, B = number of cells, A = color byte
fillk:  ld      c,a
        push    bc
        call    cellptr
        pop     bc
        ld      de,1800h
        add     hl,de
fk_l:   ld      (hl),c                  ; one cell = 8 bytes, unrolled
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        ld      (hl),c
        inc     hl
        djnz    fk_l
        ret

; fw256: HL = start (page aligned), DE = fill word -> 256 bytes filled with PUSH (about 4 times faster than LDIR)
fw256:  di
        ld      (fw_sp),sp
        inc     h
        ld      sp,hl
        ld      b,16
fw_l:   push    de
        push    de
        push    de
        push    de
        push    de
        push    de
        push    de
        push    de
        djnz    fw_l
        ld      sp,(fw_sp)
        ei
        ret

; ---- colors (palette entries 1..15, R<<4|B, G): the design's navy / pink / yellow / grey on a black page ----
;  1 white  2 navy  3 mid navy  4 light grey  5 pink  6 yellow  7 blue  8 grey ; a cell color byte = fg<<4 | bg
bpal:   defb    077h,07h, 012h,01h, 023h,02h, 056h,05h, 073h,02h, 072h,06h, 027h,05h, 034h,03h
        defb    012h,06h, 077h,07h, 077h,07h, 077h,07h, 077h,07h, 077h,07h, 077h,07h

; clear BUF (black page), set the palette
br_clear:
        ld      hl,BUF
        ld      de,0
        ld      c,24
bc_p:   push    hl
        push    bc
        call    fw256
        pop     bc
        pop     hl
        inc     h
        dec     c
        jr      nz,bc_p
        ld      hl,BUF+1800h
        ld      de,1010h
        ld      c,24
bc_c:   push    hl
        push    bc
        call    fw256
        pop     bc
        pop     hl
        inc     h
        dec     c
        jr      nz,bc_c
        ld      hl,bpal
        ld      de,BUF+PALOFS
        ld      bc,30
        ldir
        ret

; footer bar (rows 22-23 navy) with the key hints: A = hint set (0 browser, 1 settings)
br_hints:
        push    af
        ld      de,1600h
        ld      b,64
        ld      a,42h                   ; light grey on navy
        call    fillk
        ld      hl,s_k_ret
        ld      de,0B804h               ; y 184, x 4
        call    gtext
        ld      hl,s_k_esc
        ld      de,0B848h               ; x 72
        call    gtext
        ld      de,1700h                ; "RET" cells (row 23, cols 0-2)
        ld      b,3
        ld      a,62h                   ; yellow on navy
        call    fillk
        ld      de,1709h                ; "ESC" cells (cols 9-11)
        ld      b,3
        ld      a,62h
        call    fillk
        pop     af
        or      a
        jr      nz,bh_s
        ld      hl,s_k_play
        ld      de,0B818h               ; ":PLAY" x 24
        call    gtext
        ld      hl,s_k_quit
        ld      de,0B860h               ; ":QUIT" x 96
        call    gtext
        ld      hl,s_k_bs
        ld      de,0B890h               ; "BS:UP" x 144
        call    gtext
        ld      de,1712h                ; "BS" cells (cols 18-19)
        ld      b,2
        ld      a,62h
        jp      fillk
bh_s:   ld      hl,s_k_chg
        ld      de,0B818h
        call    gtext
        ld      hl,s_k_back
        ld      de,0B860h
        jp      gtext

br_draw:call    br_clear
        ld      de,0000h                ; header: rows 0-1 navy, pink logo square, title, count
        ld      b,64
        ld      a,12h
        call    fillk
        ld      hl,ic_play
        ld      de,0001h
        ld      c,15h                   ; white triangle on pink
        call    ui_icon
        ld      hl,s_title
        ld      de,041Ch                ; y 4, x 28
        call    gtext
        ld      hl,s_k_set
        ld      de,0478h                ; y 4, x 120: the key of the settings page
        call    gtext
        ld      hl,s_k_drv
        ld      de,049Ch                ; y 4, x 156: the key of the drive popup
        call    gtext
        ld      hl,BR_STR               ; "NNN ITEMS"
        ex      de,hl
        ld      hl,(br_cnt)
        call    utoa
        ld      hl,s_items
        ld      bc,7
        ldir
        ld      hl,BR_STR
        ld      d,4
        call    rtext
        ld      de,0018h                ; count in light grey (cols 24-31, rows 0-1)
        ld      b,8
        ld      a,42h
        call    fillk
        ld      de,0118h
        ld      b,8
        ld      a,42h
        call    fillk
        ; path line:  A:\dir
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
        ld      b,26
bd_c:   ld      a,(hl)
        or      a
        jr      z,bd_e
        ld      (de),a
        inc     hl
        inc     de
        djnz    bd_c
bd_e:   xor     a
        ld      (de),a
        ld      a,(br_host)
        cp      2
        jr      nz,bh_g
        call    br_upath                ; a USB drive: "USBn:\folder" instead of the DOS path
        call    VK_PATH                 ; the folder's Korean name drawn by the cartridge (CY = not drawn)
        jr      nc,bh_d
bh_g:   ld      hl,BR_STR
        ld      de,1406h                ; y 20, x 6
        call    gtextf
bh_d:
        ld      hl,s_sort
        ld      d,20
        call    rtext
        ld      de,0216h                ; "SORT NAME" in grey (cols 22-31, rows 2-3)
        ld      b,10
        ld      a,40h
        call    fillk
        ld      de,0316h
        ld      b,10
        ld      a,40h
        call    fillk
        ; list: the 18 rows, each with its scroll bar cell
        call    br_calc_th
        ld      a,(br_top)              ; the 18 entries of the window, each into its own slot row (entry mod 18)
        ld      b,BR_ROWS
bd_rows:push    af
        push    bc
        call    br_drow
        pop     bc
        pop     af
        inc     a
        djnz    bd_rows
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      nz,br_footer
        ld      hl,s_none
        ld      de,2806h                ; y 40, x 6
        call    gtext
br_footer:                              ; rows 22-23: key hints + "sel/count"
        ld      a,1
        ld      (br_dm+22),a
        ld      (br_dm+23),a
        ld      hl,BUF+22*256
        ld      de,0
        call    fw256
        ld      hl,BUF+23*256
        ld      de,0
        call    fw256
        xor     a
        call    br_hints
        call    br_notedraw
br_cnttxt:
        ld      hl,BR_STR               ; "sel/count"
        ex      de,hl
        ld      hl,(br_sel)
        inc     hl
        ld      a,(br_cnt)
        or      a
        jr      nz,sf_n
        ld      hl,0
sf_n:   call    utoa
        ld      a,'/'
        ld      (de),a
        inc     de
        ld      hl,(br_cnt)
        call    utoa
        xor     a
        ld      (de),a
        ld      hl,BR_STR
        ld      d,184
        jp      rtext

; one-line note (row 22, yellow) for the last failed play: br_note = message (ends with 0, CR or '$'), shown once
br_notedraw:
        ld      hl,(br_note)
        ld      a,h
        or      l
        ret     z
        ld      de,BR_STR
        ld      b,40
bn_c:   ld      a,(hl)
        cp      13
        jr      z,bn_e
        cp      '$'
        jr      z,bn_e
        or      a
        jr      z,bn_e
        ld      (de),a
        inc     hl
        inc     de
        djnz    bn_c
bn_e:   xor     a
        ld      (de),a
        ld      h,a
        ld      l,a
        ld      (br_note),hl
        ld      de,1600h
        ld      b,32
        ld      a,62h                   ; yellow on navy
        call    fillk
        ld      hl,BR_STR
        ld      de,0B004h               ; y 176, x 4
        jp      gtext

; only the "sel/count" text (row 23, cells 22-31) changes while the cursor moves
br_count:
        ld      a,1
        ld      (br_dm+23),a
        ld      hl,BUF+23*256+22*8
        ld      de,BUF+23*256+22*8+1
        ld      bc,79
        ld      (hl),0
        ldir
        jr      br_cnttxt

; thumb of the scroll bar: entry slot (sel * 9 / count, 0..8) -> bl_th, 0FFh = no thumb
br_calc_th:
        ld      a,0FFh
        ld      (bl_th),a
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      hl,(br_sel)
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      de,(br_sel)
        add     hl,de                   ; sel * 9
        ld      de,(br_cnt)
        call    div16
        ld      a,l
        cp      BR_ROWS
        jr      c,ct_t
        ld      a,BR_ROWS-1
ct_t:   ld      (bl_th),a
        ret

; ---- fast text for the list (y is a multiple of 8): glyph rows are shifted with lookup tables instead of loops ----
; tables at 5000h (free in the browser): HI_s = 5000h + s*100h  (a >> s),  LO_s = 5800h + s*100h  ((a << (8-s)) & FFh)
gt_tabs:ld      hl,5000h
        ld      de,5800h
        ld      b,0
        xor     a
gtt0:   ld      (hl),a
        inc     l
        ex      de,hl
        ld      (hl),0
        inc     l
        ex      de,hl
        inc     a
        djnz    gtt0
        ld      c,7
        ld      hl,5000h
        ld      de,5800h
gtt_s:  ld      b,0
gtt_a:  ld      a,(hl)
        srl     a
        inc     h
        ld      (hl),a
        dec     h
        ld      a,(de)
        rra
        inc     d
        ld      (de),a
        dec     d
        inc     l
        inc     e
        djnz    gtt_a
        inc     h
        inc     d
        dec     c
        jr      nz,gtt_s
        ret

; gtext8: HL = string, D = y (multiple of 8), E = x.  XORs the glyphs into BUF like gtext
gtext8: ld      a,e
        ld      (gt_x),a
        ld      a,d
        rrca
        rrca
        rrca
        and     1Fh
        add     a,BUF/256
        ld      (g8_h),a
g8_l:   ld      a,(hl)
        or      a
        ret     z
        inc     hl
        push    hl
        sub     20h
        jr      nc,g82
        xor     a
g82:    cp      96
        jr      c,g83
        xor     a
g83:    ld      (gt_c),a
        ld      l,a
        ld      h,0
        add     hl,hl
        add     hl,hl
        add     hl,hl
        ld      bc,fontc
        add     hl,bc
        ex      de,hl                   ; DE = glyph
        ld      a,(gt_x)
        ld      c,a
        and     0F8h
        ld      l,a
        ld      a,(g8_h)
        ld      h,a
        push    hl
        pop     ix                      ; IX = pattern cell at x
        ld      a,c
        and     7
        add     a,50h
        ld      b,a                     ; HI table page
        add     a,8
        ld      c,a                     ; LO table page
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+0)
        ld      (ix+0),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+8)
        ld      (ix+8),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+1)
        ld      (ix+1),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+9)
        ld      (ix+9),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+2)
        ld      (ix+2),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+10)
        ld      (ix+10),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+3)
        ld      (ix+3),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+11)
        ld      (ix+11),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+4)
        ld      (ix+4),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+12)
        ld      (ix+12),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+5)
        ld      (ix+5),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+13)
        ld      (ix+13),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+6)
        ld      (ix+6),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+14)
        ld      (ix+14),a
        ld      a,(de)
        inc     de
        ld      l,a
        ld      h,b
        ld      a,(hl)
        xor     (ix+7)
        ld      (ix+7),a
        ld      h,c
        ld      a,(hl)
        xor     (ix+15)
        ld      (ix+15),a
        ld      a,(gt_c)
        ld      e,a
        ld      d,0
        ld      hl,fontw
        add     hl,de
        ld      a,(gt_x)
        add     a,(hl)
        ld      (gt_x),a
        pop     hl
        jp      g8_l
g8_h:   defb    0

; one list row: A = cell row 4..21.  Clears the row, draws entry (top + row - 4) and the scroll bar cell, marks the row to be sent
br_drow:ld      (bl_c),a                ; A = entry index; it always lives in the slot (entry mod 9): tile rows 4 + 2 * slot and the next one
        call    slot2
        ld      (bl_y),a
        ld      e,a
        ld      d,0
        ld      hl,br_dm
        add     hl,de
        ld      (hl),1
        inc     hl
        ld      (hl),1
        add     a,BUF/256               ; pattern rows := 0
        ld      h,a
        ld      l,0
        ld      de,0
        push    hl
        call    fw256
        pop     hl
        inc     h
        ld      de,0
        call    fw256
        ld      a,(bl_c)
        ld      c,a
        ld      a,(br_cnt)
        cp      c
        jp      z,bd_no
        jp      c,bd_no
        ld      a,(bl_c)
        ld      l,a
        ld      h,0
        call    br_entaddr
        ld      a,(hl)
        ld      (bl_ty),a
        inc     hl                      ; HL = name
        push    hl
        ld      b,10h                   ; files: white on black
        ld      a,(bl_ty)
        cp      2
        jr      z,bl_k
        ld      b,60h                   ; folders: yellow
bl_k:   ld      a,(br_sel)
        ld      hl,bl_c
        cp      (hl)
        jr      nz,bl_k2
        ld      b,15h                   ; selected: white on pink
bl_k2:  ld      a,b
        ld      (bl_col),a
        call    bd_fill2
        pop     hl
        ld      a,(br_host)             ; a DOS entry (VK_DRAW asks the cartridge for the long name) or a USB entry with a long / non-ASCII name
        or      a                       ; (bit 7 of its item number): the cartridge draws the name
        jr      z,bl_v
        cp      2
        jr      nz,bl_a
        push    hl
        ld      de,14
        add     hl,de
        bit     7,(hl)
        pop     hl
        jr      z,bl_a
bl_v:   push    hl
        call    VK_DRAW
        pop     hl
        jp      nc,bd_sb
bl_a:
        ld      de,BR_STR
        ld      a,(bl_ty)
        cp      2
        jr      z,bl_nm
        ld      a,'['
        ld      (de),a
        inc     de
bl_nm:  ld      a,(hl)
        or      a
        jr      z,bl_cl
        ld      (de),a
        inc     hl
        inc     de
        jr      bl_nm
bl_cl:  ld      a,(bl_ty)
        cp      2
        jr      z,bl_z
        ld      a,']'
        ld      (de),a
        inc     de
bl_z:   xor     a
        ld      (de),a
        ld      a,(bl_y)
        add     a,a
        add     a,a
        add     a,a
        add     a,4
        ld      d,a                     ; y = cell row * 8 + 4: an 8 pixel glyph in the middle of the 16 pixel entry
        ld      e,14
        ld      hl,BR_STR
        call    gtextf
        jp      bd_sb
bd_no:  ld      a,10h                   ; no entry on this row
        ld      (bl_col),a
        call    bd_fill2
bd_sb:  ld      a,(bl_c)                ; scroll bar cell (column 31) of both tile rows: track mid navy, thumb light grey
        ld      hl,br_top
        sub     (hl)                    ; slot of this entry in the window
        ld      hl,bl_th
        cp      (hl)
        ld      a,30h
        ld      c,08h
        jr      nz,bd_s1
        ld      a,40h
        ld      c,1Ch
bd_s1:  ld      (tp_col),a
        ld      a,c
        ld      (tp_pat),a
        ld      a,(bl_y)
        call    bd_cell
        ld      a,(bl_y)
        inc     a
bd_cell:ld      (tp_y),a                ; one scroll bar cell: row A
        ld      d,a
        ld      e,31
        call    cellptr
        ld      a,(tp_pat)
        ld      b,8
bd_s2:  ld      (hl),a
        inc     hl
        djnz    bd_s2
        ld      a,(tp_y)
        ld      d,a
        ld      e,31
        ld      b,1
        ld      a,(tp_col)
        jp      fillk
; the two tile rows of the entry in color bl_col, cells 0..31
bd_fill2:
        ld      a,(bl_y)
        ld      d,a
        ld      e,0
        ld      b,32
        ld      a,(bl_col)
        call    fillk
        ld      a,(bl_y)
        inc     a
        ld      d,a
        ld      e,0
        ld      b,32
        ld      a,(bl_col)
        jp      fillk

; draw the page and send it (everything, with the table switch)
br_show:xor     a
        ld      (ov_on),a               ; (the movie overlay cache is not used by the browser)
        call    br_draw
        ld      hl,br_dm
        ld      de,br_dm+1
        ld      bc,23
        ld      (hl),0
        ldir
        ld      a,(br_top)              ; the list rows are a ring in BUF: showframe reads them rotated
        call    slot18
        add     a,a
        ld      (sf_tm),a
        call    showframe
        xor     a
        ld      (sf_tm),a
        ret

; the selection moved (br_osel, br_otop, br_oth = before): redraw only what changed and send only those rows
br_upd: call    br_calc_th              ; new thumb row -> bl_th
        call    bu_oth                  ; old thumb cell back to the track
        ld      hl,(br_top)
        ld      de,(br_otop)
        or      a
        sbc     hl,de
        jr      nz,bu_all
        ld      hl,(br_osel)            ; cursor only: old and new selection row
        call    bu_sr
        ld      hl,(br_sel)
        call    bu_sr
        call    bu_nth
        call    br_count
        jp      br_send
bu_all: ld      hl,(br_top)             ; the window scrolled: only the entries that entered it are drawn, the rest keeps its slot
        ld      de,(br_otop)
        or      a
        sbc     hl,de                   ; HL = delta (new top - old top)
        jr      c,bu_neg
        ld      a,h
        or      a
        jr      nz,bu_full
        ld      a,l
        cp      BR_ROWS
        jr      nc,bu_full
        ld      b,a
        ld      a,(br_otop)
        add     a,BR_ROWS               ; first entry below the old window
        jr      bu_dr
bu_neg: ld      a,h
        inc     a
        jr      nz,bu_full
        ld      a,l
        neg
        cp      BR_ROWS
        jr      nc,bu_full
        ld      b,a
        ld      a,(br_top)              ; entries above the old window
        jr      bu_dr
bu_full:ld      b,BR_ROWS
        ld      a,(br_top)
bu_dr:  push    af
        push    bc
        call    br_drow
        pop     bc
        pop     af
        inc     a
        djnz    bu_dr
        ld      hl,(br_osel)            ; old and new selection (drawn again if they are inside the window)
        call    bu_sr
        ld      hl,(br_sel)
        call    bu_sr
        call    bu_nth
        ld      hl,br_dm+4              ; every list row moves on the screen
        ld      de,br_dm+5
        ld      bc,17
        ld      (hl),1
        ldir
        call    br_count
        jp      br_send
; bu_sr: HL = entry index -> selection color of its row only (text is the same selected or not); the row is marked "color only" (2)
bu_sr:  ld      de,(br_top)
        or      a
        sbc     hl,de
        ret     c
        ld      a,h
        or      a
        ret     nz
        ld      a,l
        cp      BR_ROWS
        ret     nc
        ld      a,(br_top)
        add     a,l
        ld      (bl_c),a
        ld      c,a
        ld      a,(br_cnt)
        cp      c
        ret     z
        ret     c                       ; no entry on this row
        ld      a,(bl_c)
        call    slot2
        ld      (bl_y),a
        ld      e,a
        ld      d,0
        ld      hl,br_dm
        add     hl,de
        ld      a,(hl)
        or      a
        jr      nz,rc_1
        ld      (hl),2
rc_1:   inc     hl
        ld      a,(hl)
        or      a
        jr      nz,rc_4
        ld      (hl),2
rc_4:   ld      a,(bl_c)
        ld      l,a
        ld      h,0
        call    br_entaddr
        ld      a,(hl)
        ld      b,10h                   ; files white on black
        cp      2
        jr      z,rc_2
        ld      b,60h                   ; folders yellow
rc_2:   ld      a,(br_sel)
        ld      hl,bl_c
        cp      (hl)
        jr      nz,rc_3
        ld      b,15h                   ; selected: white on pink
rc_3:   ld      a,(bl_y)
        ld      d,a
        ld      e,0
        ld      a,b
        ld      (bl_col),a
        ld      b,31                    ; cells 0..30, the scroll bar cell (31) stays
        call    fillk
        ld      a,(bl_y)
        inc     a
        ld      d,a
        ld      e,0
        ld      b,31
        ld      a,(bl_col)
        jp      fillk
; old thumb cell -> track (entry = old top + old thumb slot)
bu_oth: ld      a,(br_oth)
        cp      BR_ROWS
        ret     nc
        ld      hl,br_otop
        add     a,(hl)
        ld      b,0
        jp      th_patch
; new thumb cell (entry = top + thumb slot)
bu_nth: ld      a,(bl_th)
        cp      BR_ROWS
        ret     nc
        ld      hl,br_top
        add     a,(hl)
        ld      b,1
        jp      th_patch
; th_patch: A = entry, B = 1 thumb / 0 track: rewrite only the scroll bar cells (both tile rows) of the entry's slot
th_patch:
        push    bc
        call    slot2
        ld      (bl_y),a
        ld      e,a
        ld      d,0
        ld      hl,br_dm
        add     hl,de
        ld      (hl),1
        inc     hl
        ld      (hl),1
        pop     bc
        ld      a,b
        or      a
        ld      c,08h                   ; track: pattern 08h, color 30h
        ld      a,30h
        jr      z,tp_1
        ld      c,1Ch                   ; thumb: pattern 1Ch, color 40h
        ld      a,40h
tp_1:   ld      (tp_col),a
        ld      a,c
        ld      (tp_pat),a
        ld      a,(bl_y)
        call    bd_cell
        ld      a,(bl_y)
        inc     a
        jp      bd_cell
; slot18: A = entry index -> A = entry mod 9 (BR_ROWS); slot2: A = entry index -> A = tile row 4 + 2 * (entry mod 9)
slot18: sub     BR_ROWS
        jr      nc,slot18
        add     a,BR_ROWS
        ret
slot2:  call    slot18
        add     a,a
        add     a,4
        ret

; send the marked rows (br_dm) straight into the table set that is on screen: runs of rows in one go.
; BUF row r (4..21) is a ring slot: it goes to screen row 4 + ((r - 4 - top mod 18) mod 18); other rows go to the same row
br_send:ld      a,(br_top)
        call    slot18
        add     a,a
        ld      (bs_tm),a
        xor     a
        ld      (bs_r),a
bq_l:   ld      a,(bs_r)
        cp      24
        ret     nc
        ld      e,a
        ld      d,0
        ld      hl,br_dm
        add     hl,de
        ld      a,(hl)
        or      a
        jr      nz,bq_run
        ld      a,(bs_r)
        inc     a
        ld      (bs_r),a
        jr      bq_l
bq_run: ld      a,(hl)
        ld      (bs_v),a                ; 1 = pattern and color rows, 2 = color rows only
        ld      a,(bs_r)
        ld      (bs_a),a
        call    bs_map
        ld      (bs_d),a                ; destination screen row of the run
bq_e:   ld      (hl),0
        inc     hl
        ld      a,(bs_r)
        inc     a
        ld      (bs_r),a
        cp      24
        jr      z,bq_go
        ld      a,(bs_v)
        cp      (hl)
        jr      nz,bq_go                ; next row is clean or of the other kind
        ld      a,(bs_r)                ; the next row must land right below the last one
        call    bs_map
        ld      c,a
        ld      a,(bs_r)
        dec     a
        call    bs_map
        inc     a
        cp      c
        jr      z,bq_e
        ; (HL is the dirty flag of the next row: it stays set and starts the next run)
bq_go:  ld      a,(bs_a)                ; rows bs_a .. bs_r-1 in BUF
        ld      e,a
        ld      a,(bs_r)
        sub     e
        ld      (bs_n),a
        di
        ld      a,(vcur)                ; R#14 = the set on screen
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        ei
        ld      a,(bs_v)
        cp      2
        jr      z,bq_col                ; color only
        di
        xor     a                       ; pattern rows at dest * 256
        out     (VDP_C),a
        ld      a,(bs_d)
        or      40h
        out     (VDP_C),a
        ei
        ld      a,(bs_a)
        add     a,BUF/256
        ld      h,a
        ld      l,0
        ld      a,(bs_n)
        ld      d,a
bq_p:   call    outrow
        dec     d
        jr      nz,bq_p
bq_col: ld      a,(bs_d)                ; color rows at 2000h + dest * 256
        add     a,60h
        ld      e,a
        di
        xor     a
        out     (VDP_C),a
        ld      a,e
        out     (VDP_C),a
        ei
        ld      a,(bs_a)
        add     a,98h
        ld      h,a
        ld      l,0
        ld      a,(bs_n)
        ld      d,a
bq_c:   call    outrow
        dec     d
        jr      nz,bq_c
        di                              ; R#14 back to 0
        xor     a
        out     (VDP_C),a
        ld      a,8Eh
        out     (VDP_C),a
        ei
        jp      bq_l
; bs_map: A = BUF row -> A = screen row (HL kept)
bs_map: cp      4
        ret     c
        cp      22
        ret     nc
        sub     4
        push    hl
        ld      hl,bs_tm
        sub     (hl)
        pop     hl
        jr      nc,bm_1
        add     a,BR_TILES
bm_1:   add     a,4
        ret

; keep the selection inside the window
br_fit: ld      hl,(br_sel)
        ld      de,(br_top)
        or      a
        sbc     hl,de
        jr      nc,bf_1
        ld      hl,(br_sel)
        ld      (br_top),hl
        ret
bf_1:   ld      de,BR_ROWS
        or      a
        sbc     hl,de
        ret     c
        ld      hl,(br_sel)
        ld      de,BR_ROWS-1
        or      a
        sbc     hl,de
        ld      (br_top),hl
        ret

; USB mode: path line "USBn:\folder" into BR_STR (the folder names of the first 4 levels are in the drive's memory record, see vc.asm)
br_upath:
        ld      de,BR_STR
        ld      hl,s_usb
        ld      bc,3
        ldir
        ld      a,(VU_CUR)
        add     a,'0'
        ld      (de),a
        inc     de
        ld      a,':'
        ld      (de),a
        inc     de
        ld      a,(VU_CUR)
        dec     a
        cp      8
        jr      nc,bu_e                 ; no record for that drive number
        ld      hl,UM_REC+15            ; folder names of drive 1
        ld      bc,80
        or      a
bu_m:   jr      z,bu_n
        add     hl,bc
        dec     a
        jr      bu_m
bu_n:   ld      a,(VU_DEP)
        sub     2
        jr      c,bu_e
        cp      4
        jr      nc,bu_e
        ld      bc,13
bu_k:   or      a
        jr      z,bu_c
        add     hl,bc
        dec     a
        jr      bu_k
bu_c:   ld      a,5Ch
        ld      (de),a
        inc     de
        ldir
bu_e:   xor     a
        ld      (de),a
        ret
s_usb:  defb    "USB"

; ---- browser main loop ----------------------------------------------
br_start:
        call    vdp_init
        xor     a
        ld      (br_depth),a
        ld      (kprev8),a
        ld      (kprev4),a
        call    br_scan
br_again:
        ld      sp,(sp0)
        ei
        call    gt_tabs                 ; (the play mode uses 5000h too: rebuild the shift tables every time the list comes back)
        call    br_show
        call    wait_rel
br_loop:halt
IF CARTTEST
        di                              ; test build only: key F = redraw the whole page (compare with the incremental result)
        in      a,(PPI_C)
        and     0F0h
        or      03h
        out     (PPI_C),a
        in      a,(PPI_A)
        ei
        cpl
        and     08h
        ld      b,a
        ld      a,(kf_prev)
        cpl
        and     b
        ld      c,a
        ld      a,b
        ld      (kf_prev),a
        ld      a,c
        or      a
        jr      z,bl_nof
        call    br_show
        jp      br_loop
bl_nof:
ENDIF
        call    se_s                    ; S: the settings page (MP4 SCREEN, SHOW FPS, REPEAT)
        or      a
        jp      nz,br_settings
        call    VC_KEYD                 ; D: the drive popup
        or      a
        jp      nz,VC_POP
        call    br_poll                 ; D = new presses row 8 (+ repeat), E = new presses row 7
        ld      a,d
        or      e
        jp      z,br_loop
        bit     2,e
        jp      nz,quit                 ; ESC
        bit     7,e
        jp      nz,br_ret               ; RET
        bit     5,e
        jp      nz,br_up                ; BS
        bit     4,d
        jp      nz,br_up                ; LEFT
        bit     1,d
        jp      nz,br_home
        bit     5,d
        jp      nz,br_k_up
        bit     6,d
        jp      nz,br_k_dn
        jp      br_loop
br_settings:
        ld      a,1
        ld      (set_was),a             ; no movie to resume
        ld      hl,0FFFFh
        ld      (cur),hl                ; no frame to redraw when the page closes
        xor     a
        ld      (set_sel),a
        call    set_page
        call    wait_rel
        call    se_lp
        jp      br_again
br_k_up:ld      hl,(br_sel)
        ld      a,h
        or      l
        jp      z,br_loop
        dec     hl
        jp      br_mv
br_k_dn:ld      hl,(br_sel)
        inc     hl
        ld      de,(br_cnt)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jp      nc,br_loop
        jp      br_mv
br_home:ld      hl,0
br_mv:  ex      de,hl                   ; DE = new selection: remember the old state, then redraw only what changed
        ld      hl,(br_sel)
        ld      (br_osel),hl
        ld      hl,(br_top)
        ld      (br_otop),hl
        push    de
        call    br_calc_th
        ld      a,(bl_th)
        ld      (br_oth),a
        pop     hl
        ld      (br_sel),hl
        call    br_fit
        call    br_upd
        jp      br_loop
br_ret: ld      hl,(br_cnt)
        ld      a,h
        or      l
        jp      z,br_loop
        ld      hl,(br_sel)
        call    br_entaddr
        ld      a,(br_host)
        or      a
        jp      nz,VC_RET       ; library entry (HL = record)
        ld      a,(hl)
        or      a
        jp      z,br_up                 ; ".."
        inc     hl
        cp      2
        jp      z,br_play
        push    hl                      ; the "X86 VIDEO" folder carries FFFFh, the "USB" folder FFFEh in its spare bytes
        ld      de,13
        add     hl,de
        ld      a,(hl)
        inc     hl
        ld      d,(hl)
        inc     d
        pop     hl
        jp      z,VC_ENTER              ; A = the low byte of the marker
        ex      de,hl                   ; folder: go in
        ld      c,5Ah                   ; _CHDIR
        call    BDOS
        or      a
        jp      nz,br_loop
        ld      hl,br_depth
        inc     (hl)
        call    br_scan
        jp      br_again
br_up:  ld      a,(br_host)
        or      a
        jp      nz,VC_UP
        ld      a,(br_depth)
        or      a
        jp      z,VC_POP                ; BS at the top of a drive: the drive popup
        dec     a
        ld      (br_depth),a
        call    br_getprev              ; remember the name of the folder we are leaving
        ld      de,s_dotdot
        ld      c,5Ah
        call    BDOS
        call    br_scan
        call    br_findprev             ; ... and select it in the list of the parent
        jp      br_again

; br_prev = last component of the current directory (the folder we are about to leave)
br_getprev:
        ld      b,0
        ld      de,BR_DIR
        ld      c,59h                   ; _GETCD
        call    BDOS
        ld      hl,BR_DIR
        ld      d,h
        ld      e,l                     ; DE = start of the last component
gp_l:   ld      a,(hl)
        or      a
        jr      z,gp_c
        inc     hl
        cp      '\'
        jr      nz,gp_l
        ld      d,h
        ld      e,l
        jr      gp_l
gp_c:   ld      h,d
        ld      l,e
        ld      de,br_prev
        ld      b,12
gp_k:   ld      a,(hl)
        ld      (de),a
        or      a
        ret     z
        inc     hl
        inc     de
        djnz    gp_k
        xor     a
        ld      (de),a
        ret

; select the folder named br_prev in the list (window: it stays in the middle when the list is longer than a screen)
br_findprev:
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        ret     z
        ld      bc,0                    ; BC = entry index
fp_l:   push    bc
        ld      h,b
        ld      l,c
        call    br_entaddr
        ld      a,(hl)
        or      a
        jr      z,fp_n                  ; not the ".." entry (folders and files)
        inc     hl
        ld      de,br_prev
fp_c:   ld      a,(de)
        and     0DFh                    ; names compare without case
        ld      b,a
        ld      a,(hl)
        and     0DFh
        cp      b
        jr      nz,fp_n
        ld      a,(de)
        or      a
        jr      z,fp_hit
        inc     hl
        inc     de
        jr      fp_c
fp_n:   pop     bc
        inc     bc
        ld      hl,(br_cnt)
        or      a
        sbc     hl,bc
        jr      nz,fp_l
        ret
fp_hit: pop     bc
        ld      (br_sel),bc
        ld      hl,(br_cnt)
        ld      de,BR_ROWS
        or      a
        sbc     hl,de                   ; HL = count - rows = last top
        jr      c,fp_t0                 ; fits on one screen
        push    hl
        ld      h,b
        ld      l,c
        ld      de,BR_ROWS/2
        or      a
        sbc     hl,de                   ; top = selection - half a screen
        jr      nc,fp_p
        ld      hl,0
fp_p:   pop     de
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,fp_s                  ; top < last top
        ex      de,hl                   ; top = last top
fp_s:   ld      (br_top),hl
        ret
fp_t0:  ld      hl,0
        ld      (br_top),hl
        ret
br_play:ld      (fname),hl
        jp      playfile

; keyboard for the browser: D = row 8 presses (UP/DOWN repeat), E = row 7 presses
br_poll:di
        in      a,(PPI_C)
        and     0F0h
        or      07h
        out     (PPI_C),a
        in      a,(PPI_A)
        cpl
        ld      e,a
        in      a,(PPI_C)
        and     0F0h
        or      08h
        out     (PPI_C),a
        in      a,(PPI_A)
        cpl
        ld      d,a
        ei
        ld      a,(kprev8)
        cpl
        and     d
        ld      c,a                     ; C = new row 8
        ld      a,d
        ld      (kprev8),a
        ld      a,(kprev4)
        cpl
        and     e
        ld      b,a                     ; B = new row 7
        ld      a,e
        ld      (kprev4),a
        ld      a,d
        and     60h
        jr      z,bp_0
        ld      a,(khold)
        inc     a
        ld      (khold),a
        cp      14
        jr      c,bp_x
        ld      a,13                    ; repeat at every poll (the next redraw starts as soon as the last one is done)
        ld      (khold),a
        ld      a,d
        and     60h
        or      c
        ld      c,a
        jr      bp_x
bp_0:   xor     a
        ld      (khold),a
bp_x:   ld      d,c
        ld      e,b
        ret

; wait until ESC, RET, SPACE and the cursor keys are released
wait_rel:
        di
        in      a,(PPI_C)
        and     0F0h
        or      07h
        out     (PPI_C),a
        in      a,(PPI_A)
        and     84h
        cp      84h
        jr      nz,wr_n
        in      a,(PPI_C)
        and     0F0h
        or      08h
        out     (PPI_C),a
        in      a,(PPI_A)
        and     0F1h
        cp      0F1h
        jr      nz,wr_n
        in      a,(PPI_C)
        and     0F0h
        or      05h
        out     (PPI_C),a
        in      a,(PPI_A)
        and     01h
        cp      01h
        jr      nz,wr_n
        ei
        xor     a
        ld      (kprev8),a
        ld      (kprev4),a
        ld      (kprev5),a
        ld      (khold),a
        ret
wr_n:   ei
        halt
        jr      wait_rel

; ---- end of a play (browser mode) -----------------------------------
; leave the player: stop sound, close the file
stop_play:
        call    cart_stop
        call    audio_stop
        ld      a,(handle)
        or      a
        ret     z
        ld      b,a
        xor     a
        ld      (handle),a
        ld      c,45h                   ; _CLOSE
        jp      BDOS

; the end of the movie was reached: repeat setting
ended:  ld      a,(rep)
        or      a
        jp      z,done
        cp      2
        jr      nz,en_one
        ld      a,(br_on)
        or      a
        jr      z,en_one
        call    br_nextfile
        jr      c,en_one
        ld      sp,(sp0)
        call    stop_play
        jp      playfile
en_one: ld      hl,0
        call    seek_to
        jp      mloop

; next MV file after the selected one (wraps).  carry = no other file
br_nextfile:
        ld      hl,(br_sel)
        ld      (bn_i),hl
bn_l:   inc     hl
        ld      de,(br_cnt)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      c,bn_ok
        ld      hl,0
bn_ok:  ld      de,(bn_i)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      z,bn_none
        push    hl
        call    br_entaddr
        ld      a,(hl)
        cp      2
        jr      z,bn_f
        pop     hl
        jr      bn_l
bn_f:   inc     hl
        ld      (fname),hl
        pop     hl
        ld      (br_sel),hl
        or      a
        ret
bn_none:scf
        ret

; ---- FPS counter ------------------------------------------------------
fps_draw:
        ld      a,(fps_v)
        ld      c,0
fd1:    cp      10
        jr      c,fd2
        sub     10
        inc     c
        jr      fd1
fd2:    add     a,'0'
        ld      (fps_s+1),a
        ld      a,c
        or      a
        ld      a,' '
        jr      z,fd3
        ld      a,c
        add     a,'0'
fd3:    ld      (fps_s),a
        ld      hl,fps_s
        ld      de,0888h                ; y 8, x 136
        jp      gtext

; count shown frames; once a second remember the number
fps_tick:
        ld      a,(fps_n)
        inc     a
        ld      (fps_n),a
        ld      hl,(JIFFY)
        ld      de,(fps_t)
        or      a
        sbc     hl,de
        ld      de,60
        or      a
        sbc     hl,de
        ret     c
        ld      a,(fps_n)
        ld      (fps_v),a
        xor     a
        ld      (fps_n),a
        ld      hl,(JIFFY)
        ld      (fps_t),hl
        ret

; ---- settings panel (key S while playing) -----------------------------
keys_s: ld      a,(vmode)
        or      a
        ret     nz              ; no settings page while the cartridge shows the picture
        call    se_s
        or      a
        ret     z
settings:
        ld      a,(paused)
        ld      (set_was),a
        or      a
        call    z,key_space             ; pause while the panel is open
        xor     a
        ld      (set_sel),a
        call    set_page
        call    wait_rel
se_lp:  halt
        call    br_poll                 ; D = row 8 presses, E = row 7 presses (same keys as the browser)
        call    se_s
        ld      c,a                     ; C = S pressed
        ld      a,d
        or      e
        or      c
        jr      z,se_lp
        bit     2,e
        jp      nz,se_x                 ; ESC
        bit     0,c
        jp      nz,se_x                 ; S
        bit     5,d
        jr      nz,se_up
        bit     6,d
        jr      nz,se_dn
        bit     4,d
        jr      nz,se_lf
        ld      b,1                     ; RET, SPACE or RIGHT: next value
        bit     7,e
        jr      nz,se_ch
        bit     0,d
        jr      nz,se_ch
        bit     7,d
        jr      nz,se_ch
        jr      se_lp
se_lf:  ld      b,0FFh
        jr      se_ch
se_up:  ld      a,(set_sel)
        or      a
        jr      z,se_lp
        dec     a
        jr      se_sv
se_dn:  ld      a,(set_sel)
        cp      2
        jr      nc,se_lp
        inc     a
se_sv:  ld      (set_sel),a
        call    set_page
        jr      se_lp
se_ch:  ld      a,(set_sel)
        or      a
        jr      nz,se_c1
        ld      a,(vsc)                 ; MP4 SCREEN: only the SCREENs this machine can use (vmask), next / previous one
sc_n:   add     a,b
        cp      0FFh
        jr      nz,sc_a
        ld      a,6
sc_a:   cp      7
        jr      c,sc_b
        xor     a
sc_b:   ld      c,a
        ld      e,a
        inc     e
        ld      a,(vmask)
sc_t:   rrca
        dec     e
        jr      nz,sc_t
        ld      a,c
        jr      nc,sc_n                 ; not usable here: go on
        ld      (vsc),a
        jr      se_rd
se_c1:  cp      1
        jr      nz,se_c2
        ld      a,(show_fps)            ; SHOW FPS toggles
        xor     1
        ld      (show_fps),a
        jr      se_rd
se_c2:  cp      2
        jp      nz,se_lp                ; SCREEN: nothing to change yet
        ld      a,(rep)                 ; REPEAT OFF -> ONE -> ALL
        add     a,b
        cp      0FFh
        jr      nz,se_c3
        ld      a,2
se_c3:  cp      3
        jr      c,se_c4
        xor     a
se_c4:  ld      (rep),a
se_rd:  call    set_page
        jp      se_lp
se_x:   call    redraw_frame            ; the movie frame (and its palette) back
        call    wait_rel
        ld      a,(set_was)
        or      a
        call    z,key_space             ; it was playing: resume
        ret
; S key edge for the panel: A bit 0 = new press
se_s:   di
        in      a,(PPI_C)
        and     0F0h
        or      05h
        out     (PPI_C),a
        in      a,(PPI_A)
        ei
        cpl
        and     01h
        ld      b,a
        ld      a,(kprev5)
        cpl
        and     b
        ld      c,a
        ld      a,b
        ld      (kprev5),a
        ld      a,c
        ret

; the settings page: a full screen with its own palette (the movie is hidden while it is open and comes back on exit)
set_page:
        xor     a
        ld      (ov_on),a
        call    br_clear
        ld      de,0000h                ; header: navy, pink logo, title
        ld      b,64
        ld      a,12h
        call    fillk
        ld      hl,ic_play
        ld      de,0001h
        ld      c,15h
        call    ui_icon
        ld      hl,s_setting
        ld      de,041Ch
        call    gtext
        ld      hl,BUF+2*256            ; pink line under the header (2 pixel lines of row 2)
        ld      b,32
sp_u:   ld      (hl),0FFh
        inc     hl
        ld      (hl),0FFh
        ld      de,7
        add     hl,de
        djnz    sp_u
        ld      de,0200h
        ld      b,32
        ld      a,50h
        call    fillk
        xor     a
        ld      (md_i),a
sp_l:   ld      a,(md_i)                ; item i: label row 4+4i, value band rows 5+4i and 6+4i
        add     a,a
        add     a,a
        add     a,4
        ld      (md_r),a
        ld      a,(md_i)
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,set_lab
        add     hl,bc
        ld      e,(hl)
        inc     hl
        ld      d,(hl)
        ex      de,hl
        ld      a,(md_r)
        add     a,a
        add     a,a
        add     a,a
        ld      d,a
        ld      e,12
        call    gtext                   ; label
        ld      a,(md_r)
        ld      d,a
        ld      e,1
        ld      b,30
        ld      a,40h                   ; label: light grey on black
        call    fillk
        ld      a,12h                   ; value band: white on navy
        ld      b,a
sp_c1:  ld      a,(set_sel)
        ld      hl,md_i
        cp      (hl)
        jr      nz,sp_c2
        ld      b,15h                   ; selected: white on pink
sp_c2:  ld      a,b
        ld      (md_c),a
        ld      a,(md_r)
        inc     a
        ld      d,a
        ld      e,1
        ld      b,30
        ld      a,(md_c)
        call    fillk
        ld      a,(md_r)
        add     a,2
        ld      d,a
        ld      e,1
        ld      b,30
        ld      a,(md_c)
        call    fillk
        ld      a,(md_i)                ; value text
        or      a
        jr      nz,sp_v1
        ld      a,(vsc)                 ; MP4 SCREEN (10 bytes per name)
        ld      c,a
        add     a,a
        add     a,a
        add     a,c
        add     a,a
        ld      c,a
        ld      b,0
        ld      hl,s_vsc
        add     hl,bc
        jr      sp_v9
sp_v1:  cp      1
        jr      nz,sp_v2
        ld      a,(show_fps)
        or      a
        ld      hl,s_off
        jr      z,sp_v9
        ld      hl,s_on
        jr      sp_v9
sp_v2:  ld      a,(rep)
        add     a,a
        add     a,a                     ; 4 bytes per name
        ld      c,a
        ld      b,0
        ld      hl,s_rep
        add     hl,bc
sp_v9:  ld      a,(md_r)
        inc     a
        add     a,a
        add     a,a
        add     a,a
        add     a,4                     ; centred in the 16 pixel band
        ld      d,a
        ld      e,16
        call    gtext
        ld      a,(md_i)
        inc     a
        ld      (md_i),a
        cp      3
        jp      nz,sp_l
        ld      a,1
        call    br_hints
        jp      showframe

; ---- data ----
rec_up: defb    0,'.','.',0,0,0,0,0,0,0,0,0,0,0,0,0
s_star: defb    "*.*",0
s_dotdot:defb   "..",0
s_title:defb    "X86MV V1.6.2",0
s_items:defb    " ITEMS",0
s_sort: defb    "SORT NAME",0
s_none: defb    "NO MV FILES",0
s_k_ret:defb    "RET",0
s_k_esc:defb    "ESC",0
s_k_play:defb   ":PLAY",0
s_k_quit:defb   ":QUIT",0
s_k_bs: defb    "BS:UP",0
s_k_set:defb    "S:SET",0
s_k_drv:defb    "D:DRIVE",0
s_k_chg:defb    ":CHANGE",0
s_k_back:defb   ":BACK",0
s_setting:defb  "SETTING",0
s_vsc:  defb    "SCREEN 5",0,0,"SCREEN 6",0,0,"SCREEN 7",0,0,"SCREEN 8",0,0,"SCREEN 10",0,"SCREEN 11",0,"SCREEN 12",0
s_off:  defb    "OFF",0
s_on:   defb    "ON",0
s_rep:  defb    "OFF",0,"ONE",0,"ALL",0
set_lab:defw    sl0,sl1,sl2
sl0:    defb    "MP4 SCREEN",0
sl1:    defb    "SHOW FPS",0
sl2:    defb    "REPEAT",0
fps_s:  defb    "00 FPS",0

; ---- variables ----
br_on:  defb    0
br_note:defw    0               ; message of the last failed play (0 = none)
br_host:defb    0               ; 1 = the list shows the X86 Video library (host folder)
br_cnt: defw    0
br_sel: defw    0
br_top: defw    0
br_depth:defb   0
br_prev:defs    13              ; name of the folder we just left
rep:    defb    0
set_sel:defb    0
set_was:defb    0
menu_open:defb  0
kprev5: defb    0
fps_n:  defb    0
fps_v:  defb    0
fps_t:  defw    0
ua_f:   defb    0
bl_i:   defb    0
bl_th:  defb    0FFh
fw_sp:  defw    0
br_oth: defb    0
br_osel:defw    0
br_otop:defw    0
bs_r:   defb    0
bs_a:   defb    0
bs_n:   defb    0
bs_tm:  defb    0
bl_col: defb    0
tp_pat: defb    0
bs_v:   defb    0
bs_d:   defb    0
tp_y:   defb    0
tp_col: defb    0
br_dm:  defs    24
IF CARTTEST
kf_prev:defb    0
ENDIF
bl_c:   defb    0
bl_y:   defb    0
bl_ty:  defb    0
md_r:   defb    0
md_i:   defb    0
md_y:   defb    0
md_c:   defb    0
bn_i:   defw    0
