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
BR_ROWS equ     18

; ---- directory scan -------------------------------------------------
br_scan:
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
bs_f:   ld      de,s_star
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
        jr      nz,bm_no
        or      a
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
fk_l:   ld      a,c
        ld      d,8
fk_k:   ld      (hl),a
        inc     hl
        dec     d
        jr      nz,fk_k
        djnz    fk_l
        ret

; ---- colors (palette entries 1..15, R<<4|B, G): the design's navy / pink / yellow / grey on a black page ----
;  1 white  2 navy  3 mid navy  4 light grey  5 pink  6 yellow  7 blue  8 grey ; a cell color byte = fg<<4 | bg
bpal:   defb    077h,07h, 012h,01h, 023h,02h, 056h,05h, 073h,02h, 072h,06h, 027h,05h, 034h,03h
        defb    077h,07h, 077h,07h, 077h,07h, 077h,07h, 077h,07h, 077h,07h, 077h,07h

; clear BUF (black page), set the palette
br_clear:
        ld      hl,BUF
        ld      de,BUF+1
        ld      bc,6143
        ld      (hl),0
        ldir
        ld      hl,BUF+1800h
        ld      de,BUF+1801h
        ld      bc,6143
        ld      (hl),10h
        ldir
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
        ld      hl,BR_STR
        ld      de,1406h                ; y 20, x 6
        call    gtext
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
        ; list
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      nz,bl_have
        ld      hl,s_none
        ld      de,2806h                ; y 40, x 6
        call    gtext
        jp      br_foot
bl_have:xor     a
        ld      (bl_i),a
bl_row: ld      a,(bl_i)
        ld      hl,br_top
        add     a,(hl)                  ; entry index = top + i  (count < 256)
        ld      (bl_c),a
        ld      c,a
        ld      a,(br_cnt)
        cp      c
        jp      z,br_foot
        jp      c,br_foot
        ld      a,(bl_i)
        add     a,4
        ld      (bl_y),a                ; cell row of this line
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
bl_k2:  ld      a,(bl_y)
        ld      d,a
        ld      e,0
        ld      a,b
        ld      b,32
        call    fillk
        pop     hl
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
        ld      d,a                     ; y = cell row * 8
        ld      e,14
        ld      hl,BR_STR
        call    gtext
        ld      a,(bl_i)
        inc     a
        ld      (bl_i),a
        cp      BR_ROWS
        jp      nz,bl_row
br_foot:
        ; scroll bar (column 31, rows 4..21): track mid navy, thumb light grey
        ld      d,4
sb_l:   push    de
        ld      e,31
        call    cellptr
        ld      b,8
sb_k:   ld      (hl),08h
        inc     hl
        djnz    sb_k
        pop     de
        push    de
        ld      e,31
        ld      b,1
        ld      a,30h
        call    fillk
        pop     de
        inc     d
        ld      a,d
        cp      22
        jr      nz,sb_l
        ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      z,sb_f3
        ld      hl,(br_sel)             ; thumb row = 4 + sel * 18 / count
        add     hl,hl
        add     hl,hl
        add     hl,hl
        add     hl,hl
        push    hl
        ld      hl,(br_sel)
        add     hl,hl
        pop     de
        add     hl,de                   ; sel * 18
        ld      de,(br_cnt)
        call    div16
        ld      a,l
        cp      BR_ROWS
        jr      c,sb_t
        ld      a,BR_ROWS-1
sb_t:   add     a,4
        ld      d,a
        ld      e,31
        push    de
        call    cellptr
        ld      b,8
sb_m:   ld      (hl),1Ch
        inc     hl
        djnz    sb_m
        pop     de
        ld      b,1
        ld      a,40h
        call    fillk
sb_f3:  xor     a
        call    br_hints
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

; draw the page and send it
br_show:call    br_draw
        jp      showframe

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
        call    br_show
        call    wait_rel
br_loop:halt
        call    br_poll                 ; D = new presses row 8 (+ repeat), E = new presses row 7
        ld      a,d
        or      e
        jr      z,br_loop
        bit     2,e
        jp      nz,quit                 ; ESC
        bit     7,e
        jr      nz,br_ret               ; RET
        bit     5,e
        jr      nz,br_up                ; BS
        bit     4,d
        jr      nz,br_up                ; LEFT
        bit     1,d
        jr      nz,br_home
        bit     5,d
        jr      nz,br_k_up
        bit     6,d
        jr      nz,br_k_dn
        jr      br_loop
br_k_up:ld      hl,(br_sel)
        ld      a,h
        or      l
        jr      z,br_loop
        dec     hl
        jr      br_mv
br_k_dn:ld      hl,(br_sel)
        inc     hl
        ld      de,(br_cnt)
        push    hl
        or      a
        sbc     hl,de
        pop     hl
        jr      nc,br_loop
        jr      br_mv
br_home:ld      hl,0
br_mv:  ld      (br_sel),hl
        call    br_fit
        call    br_show
        jr      br_loop
br_ret: ld      hl,(br_cnt)
        ld      a,h
        or      l
        jr      z,br_loop
        ld      hl,(br_sel)
        call    br_entaddr
        ld      a,(hl)
        or      a
        jr      z,br_up                 ; ".."
        inc     hl
        cp      2
        jr      z,br_play
        ex      de,hl                   ; folder: go in
        ld      c,5Ah                   ; _CHDIR
        call    BDOS
        or      a
        jr      nz,br_loop
        ld      hl,br_depth
        inc     (hl)
        call    br_scan
        jp      br_again
br_up:  ld      a,(br_depth)
        or      a
        jr      z,br_loop
        dec     a
        ld      (br_depth),a
        ld      de,s_dotdot
        ld      c,5Ah
        call    BDOS
        call    br_scan
        jp      br_again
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
        ld      a,10                    ; repeat every 4 polls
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
keys_s: call    se_s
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
        jr      nz,se_x                 ; ESC
        bit     0,c
        jr      nz,se_x                 ; S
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
        cp      1
        jr      nz,se_c2
        ld      a,(show_fps)            ; SHOW FPS toggles
        xor     1
        ld      (show_fps),a
        jr      se_rd
se_c2:  cp      2
        jr      nz,se_lp                ; SCREEN: nothing to change yet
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
        jr      se_lp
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
        ld      a,(md_i)
        or      a
        jr      nz,sp_c1
        ld      b,42h                   ; SCREEN is shown only (grey)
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
        ld      hl,s_scr2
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
s_title:defb    "X86MV V1.2.5",0
s_items:defb    " ITEMS",0
s_sort: defb    "SORT NAME",0
s_none: defb    "NO MV FILES",0
s_k_ret:defb    "RET",0
s_k_esc:defb    "ESC",0
s_k_play:defb   ":PLAY",0
s_k_quit:defb   ":QUIT",0
s_k_bs: defb    "BS:UP",0
s_k_chg:defb    ":CHANGE",0
s_k_back:defb   ":BACK",0
s_setting:defb  "SETTING",0
s_scr2: defb    "2 (MV2)",0
s_off:  defb    "OFF",0
s_on:   defb    "ON",0
s_rep:  defb    "OFF",0,"ONE",0,"ALL",0
set_lab:defw    sl0,sl1,sl2
sl0:    defb    "SCREEN",0
sl1:    defb    "SHOW FPS",0
sl2:    defb    "REPEAT",0
fps_s:  defb    "00 FPS",0

; ---- variables ----
br_on:  defb    0
br_cnt: defw    0
br_sel: defw    0
br_top: defw    0
br_depth:defb   0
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
bl_c:   defb    0
bl_y:   defb    0
bl_ty:  defb    0
md_r:   defb    0
md_i:   defb    0
md_y:   defb    0
md_c:   defb    0
bn_i:   defw    0
