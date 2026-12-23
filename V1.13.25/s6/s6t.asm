; ============================================================
;  s6t.asm - X86MVT (V1.12.0): the thumbnail module, read to 4000h by the list (s6_ldt) after X86MVUI.OVL
;  +0 t_info: the length and the size of the entry u_ent in the tile (u_tx, u_ty, u_rx, u_fg, u_bg set by s6_row)
;  +3 t_thumb: the picture of the tile
;  build: pasmo --bin s6t.asm X86MVT.OVL   (s6syms.inc = main symbols, s6uisyms.inc = symbols of the list module)
; ============================================================
        org     4000h
        include "s6syms.inc"
        include "s6uisyms.inc"
        include "stampm.inc"
C_YELL  equ     3
C_BLACK equ     1
C_BLUE  equ     2
C_PANEL equ     4
C_GREY  equ     5
C_MID   equ     6
        include "s6vars.inc"
BR_STR  equ     7F90h
DRVE    equ     9040h                   ; 8 bytes: 1 = the drive is an empty floppy (cleared with the tags)
BDOS    equ     0005h
BR_ENT  equ     6000h
        jp      t_info
        jp      t_thumb
        jp      t_keys                  ; +6 V1.13.6: the help bar (moved here from the list module)
        jp      t_dd                    ; +9 V1.13.6: the dropdown
        jp      t_drv                   ; +12 V1.13.6: the drive dropdown (D key)
        jp      t_set                   ; +15 V1.13.6: the settings dropdown (S key)
        jp      t_ttl                   ; +18 V1.13.6: the arrows of the title bar
t_info:        ; length and size: files of the DOS drive only
        ld      hl,(u_ent)
        ld      a,(hl)
        cp      2
        ret     nz
        ld      a,(br_host)
        or      a
        ret     nz                      ; the cartridge folders and the USB give no size here
        ld      hl,(u_ent)
        inc     hl
        ld      b,13
sw_d:   ld      a,(hl)
        or      a
        ret     z
        inc     hl
        cp      '.'
        jr      z,sw_x
        djnz    sw_d
        ret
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
        call    t_scr                   ; V1.13.0: "SCREEN n" of the movie format on the info line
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
        ld      a,(BR_STR)              ; the length: MV files only (from the size and the format)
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
        ld      a,' '                   ; V1.13.9: a blank on each side: the length and the size are chips
        ld      (BR_STR),a
        ld      de,BR_STR+1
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
        ld      a,' '
        ld      (de),a
        inc     de
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      a,1
        ld      (s6_al),a
        ld      hl,(u_rx)
        ld      (s6_tx),hl
        ld      hl,BR_STR
        call    s6_u8
sw_sz:  ld      hl,(u_rx)               ; the size ends 40 pixels right of the length (V1.13.3: was 66)
        ld      de,40
        add     hl,de
        ld      (u_rx),hl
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
        ld      hl,(u_rx)
        ld      (s6_tx),hl
        ld      hl,BR_STR
        jp      s6_u8
sz_fmt: ld      hl,(u_sz)               ; 4 KB units: K below 1000 K, else M with one decimal -> the text at DE (0 ended, DE behind the last character)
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
        ret


; "SCREEN n" for MV2..MVC at x 150 of the info line (BR_STR keeps the extension)
t_scr:  ld      a,(BR_STR+1)
        and     0DFh
        cp      'V'
        ret     nz
        ld      a,(BR_STR+2)
        cp      'a'
        jr      c,ts_u
        and     0DFh
ts_u:   ld      b,a
        ld      hl,ts_tab
ts_l:   ld      a,(hl)
        or      a
        ret     z
        cp      b
        jr      z,ts_f
        inc     hl
        inc     hl
        inc     hl
        jr      ts_l
ts_f:   inc     hl
        ld      de,th_sc+7
        ldi
        ldi
        xor     a
        ld      (de),a
        call    s6_setrow
        ld      a,2                     ; the text row of the title bar
        ld      (s6_ty),a
        ld      hl,418                  ; V1.13.3: SCREEN n in the title bar (x 418, text row 2)
        ld      (s6_tx),hl
        ld      a,14                    ; V1.13.19: the title bar has its own colour (C_TOP: the palette entry 14)
        ld      (s6_bg),a
        ld      hl,th_sc
        jp      s6_u8
ts_tab: defb    '2','2',0, '5','5',0, '6','6',0, '7','7',0, '8','8',0, 'A','1','0', 'B','1','1', 'C','1','2', 0
th_sc:  defb    "SCREEN ",0,0,0,0
; third letter, multiplier, divisor: seconds = size (4 KB units) * multiplier / divisor (frame size and default speed of the format)
s_tm:   defb    '2',1
        defw    60
        defb    '5',8
        defw    435
        defb    '6',8
        defw    435
        defb    '7',4                   ; default entry
        defw    265



; the tile of a DOS drive (name "A:"): "Hard Disk" (4 MB or more) or "Disk", and its size from _ALLOC; a drive without a disk: "Disk" and "빈 디스크"
t_drive:ld      hl,(u_ent)
        inc     hl
        ld      a,(hl)
        and     0DFh
        sub     'A'
        ret     c
        cp      8
        ret     nc
        ld      e,a
        inc     hl
        ld      a,(hl)
        cp      ':'
        ret     nz
        inc     hl
        ld      a,(hl)
        or      a
        ret     nz                      ; a USB drive name
        ld      a,e                     ; E = drive 0..7
        ld      (td_dv),a
        ld      a,4                     ; V1.13.0: the text stands on the panel colour of the picture area
        ld      (u_bg),a
        ld      a,1
        ld      (u_fg),a
        ld      d,0
        ld      hl,DRVE
        add     hl,de
        ld      (td_pe),hl
        ld      (hl),0                  ; (1 = an empty floppy: the main program does not enter it)
        call    td_q2                   ; the cartridge (OUT 3Dh DEVICE_QUERY 2, the device number = the drive letter order): kind and size - DOS is NOT asked (an empty floppy never comes back from it)
        or      a
        jp      nz,td_unk               ; no answer (no VHD cartridge): only the name
        ld      a,(RB2)
        or      a
        jp      nz,td_unk               ; (another version of the driver)
        call    td_sz
        ld      (u_sz),hl
        xor     a
        ld      (td_er),a
        ld      a,(RB2+7)               ; flags: 05h = a floppy
        cp      5
        ld      hl,s_hdd
        jr      nz,td_t                 ; a hard disk
        ld      hl,s_dsk
        push    hl
        call    td_q4                   ; DEVICE_QUERY 4: B = 1 when a disk is in
        pop     hl
        ld      a,b
        or      a
        jr      nz,td_t
        ld      a,1                     ; an empty floppy
        ld      (td_er),a
        push    hl
        ld      hl,(td_pe)
        ld      (hl),1
        pop     hl
td_t:   push    hl
        ld      a,(u_ty)
        add     a,5
        ld      (u_ty),a
        call    s6_setrow
        ld      hl,(u_tx)
        ld      de,28
        add     hl,de
        ld      (s6_tx),hl
        pop     hl
        call    s6_u8
        ld      a,(u_ty)
        add     a,12
        ld      (u_ty),a
        ld      a,(td_er)
        cp      2
        ret     z
        or      a
        jr      z,td_z
        call    s6_setrow               ; empty: the words under the kind
        ld      hl,(u_tx)
        ld      de,28
        add     hl,de
        ld      (s6_tx),hl
        ld      hl,s_nod
        jp      s6_u8
td_z:   ld      hl,(u_tx)
        ld      de,24
        add     hl,de
        ld      (u_rx),hl
        jp      sw_sz
td_unk: ret                             ; not answered: only the name
td_sz:  ld      a,(RB2+3)               ; the sectors (24 bits) / 8 = 4 KB units -> HL (V1.13.8: a subroutine, the drive dropdown asks too)
        ld      l,a
        ld      a,(RB2+4)
        ld      e,a
        ld      a,(RB2+5)
        ld      d,a
        ld      b,3
td_sh:  srl     d
        rr      e
        rr      l
        djnz    td_sh
        ld      h,e
        ld      a,d
        or      a
        ret     z
        ld      hl,0FFFFh
        ret
td_q4:  ld      a,4
        jr      td_qq
td_q2:  ld      a,2
td_qq:  push    af
        ld      a,(td_dv)
        inc     a
        ld      c,a                     ; the device number 1..8
        ld      b,0
        ld      hl,RB2
        ld      (hl),0FFh
        pop     af
        out     (3Dh),a                 ; answered before the next instruction
        ret
td_pe:  defw    0
td_dv:  defb    0
td_er:  defb    0
s_hdd:  defb    "Hard Disk",0
s_dsk:  defb    "Disk",0
s_nod:  defb    "빈 디스크",0
; ===================================================================
; the picture of a tile: the frame at about 1/8 of the movie, 112 x 32 pixels in 2 levels (dithered), kept in VRAM page 1 (32 slots of 112 x 32)
; and copied to the tile.  Tags (entry number + 1, bit 15 = could not be made) are in TAGS; the main program clears them when a folder is read and when the list module is read again.
TAGS    equ     9000h
RB1     equ     9100h
RB2     equ     9200h
LUMT    equ     9300h                   ; V1.13.0: 16 colours (palette numbers of the list) for the 16 colours of the source
STG     equ     9310h                   ; one finished row: 48 bytes (2 pixels of 4 bits each)

; HL = entry number; u_ent = its record, u_tx / u_ty = the tile
t_thumb:call    t_th0
        ld      a,(s6_lv)               ; V1.13.25: the small picture of the list view: no badge
        cp      3
        ret     z
        jp      t_badge
; V1.13.25: NZ = the list view and a key is down: the making of the picture stops
tg_key: ld      a,(s6_lv)
        sub     3
        jp      z,s6_kdn
        xor     a
        ret
t_th0:  ld      (th_idx),hl
        ld      a,(br_host)
        cp      3
        jp      z,t_drive               ; the drive list: kind and size of the drive
        or      a
        ret     nz
        ld      hl,(u_ent)
        ld      a,(hl)
        cp      2
        ret     nz
        ld      hl,(u_ent)              ; the key is the real entry (record address), not the place on the screen: TAB keeps the pictures
        ld      a,h
        sub     BR_ENT/256
        ld      h,a
        srl     h
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l
        ld      (th_idx),hl
        ld      a,l
        and     31
        ld      (th_slot),a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,TAGS
        add     hl,de
        ld      (th_tag),hl
        ld      c,(hl)
        inc     hl
        ld      b,(hl)                  ; BC = stored tag
        ld      hl,(th_idx)
        inc     hl
        ld      (th_want),hl
        ld      a,b
        and     7Fh
        ld      d,a
        ld      e,c
        or      a
        sbc     hl,de
        jr      nz,th_new
        bit     7,b
        ret     nz                      ; made before and failed: the icon stays
        jp      th_put
th_new: call    s6_vwait                ; the tile commands must be finished before the CPU writes to the VRAM
        call    th_gen
        ld      hl,(th_want)
        jr      nc,th_ok
        set     7,h
th_ok:  ex      de,hl
        ld      hl,(th_tag)
        ld      (hl),e
        inc     hl
        ld      (hl),d
        bit     7,d
        ret     nz
; copy slot -> tile (HMMM)
th_put: ld      a,(th_slot)
        and     3
        ld      b,a
        ld      hl,0
        ld      de,96
        inc     b
        jr      tp_m1
tp_m:   add     hl,de
tp_m1:  djnz    tp_m
        ld      (th_cmd),hl             ; SX = column * 96
        call    th_row26
        ld      (th_cmd+2),a            ; SY = 256 + row * 26
        ld      a,1
        ld      (th_cmd+3),a
        ld      hl,(u_tx)
        ld      de,4
        add     hl,de
        ld      (th_cmd+4),hl           ; DX = tile x + 4
        ld      a,(u_ty)
        add     a,3
        ld      (th_cmd+6),a            ; DY = tile y + 3
        xor     a
        ld      (th_cmd+7),a
        ld      hl,96
        ld      (th_cmd+8),hl
        ld      hl,26
        ld      (th_cmd+10),hl
        xor     a
        ld      (th_cmd+12),a
        ld      (th_cmd+13),a
        ld      a,0D0h                  ; HMMM
        ld      (th_cmd+14),a
        call    s6_vwait
        di
        ld      a,32
        out     (99h),a
        ld      a,91h                   ; R#17 = 32, auto increment
        out     (99h),a
        ld      hl,th_cmd
        ld      b,15
        ld      c,9Bh
        otir
        ei
        ret
; A = (slot / 4) * 26
th_row26:
        ld      a,(th_slot)
        rrca
        rrca
        and     7
        add     a,a
        ld      c,a                     ; 2r
        add     a,a
        add     a,a
        ld      b,a                     ; 8r
        add     a,a                     ; 16r
        add     a,b
        add     a,c
        ret
; make the picture of th_idx in its slot.  carry = failed
; V1.13.11: the X86 Multimedia cartridge makes the picture first (module X86MVC at TC_CAP / TC_GEN); when it cannot (old emulator, no virtual hard disk, error) the MSX makes it as before
th_gen: ld      a,(th_cs)
        cp      2
        jr      z,tg_o
        or      a
        call    z,tc_load
        ld      a,(th_cs)
        cp      1
        jr      nz,tg_o
        call    TC_GEN
        ret     nc
tg_o:   ld      hl,(u_ent)
        inc     hl
        ld      b,13
tg_d:   ld      a,(hl)
        or      a
        jp      z,tg_bad
        inc     hl
        cp      '.'
        jr      z,tg_x
        djnz    tg_d
        jp      tg_bad
tg_x:   ld      a,(hl)
        and     0DFh
        cp      'M'
        jp      nz,tg_bad
        inc     hl
        ld      a,(hl)
        and     0DFh
        cp      'V'
        jp      nz,tg_bad
        inc     hl
        ld      a,(hl)
        cp      'a'
        jr      c,tg_u
        and     0DFh
tg_u:   ld      b,a
        ld      hl,th_ftab
tg_f:   ld      a,(hl)
        or      a
        jp      z,tg_bad
        cp      b
        jr      z,tg_p
        ld      de,6
        add     hl,de
        jr      tg_f
tg_p:   ld      de,th_par
        ld      bc,6
        ldir
        ld      de,(u_ent)
        inc     de
        ld      a,1
        ld      c,43h                   ; _OPEN
        call    BDOS
        or      a
        jp      nz,tg_bad
        ld      a,b
        ld      (th_h),a
        ld      de,0                    ; the size: _SEEK to the end
        ld      hl,0
        ld      a,2
        ld      c,4Ah
        call    BDOS
        srl     d                       ; DE:HL / 1024: (D E H) / 4
        rr      e
        rr      h
        srl     d
        rr      e
        rr      h
        ld      a,d
        or      a
        jr      z,tg_s1
        ld      e,0FFh
        ld      h,0FFh
tg_s1:  ld      l,h
        ld      h,e                     ; HL = size in KB
        ld      de,16
        or      a
        sbc     hl,de
        jr      nc,tg_s2
        ld      hl,0
tg_s2:  srl     h                       ; frame number = (size - header) / 8 / KB per frame
        rr      l
        srl     h
        rr      l
        srl     h
        rr      l
        ld      a,(th_par+3)
        ld      e,a
        ld      d,0
        call    div16
        ld      a,(th_par+3)
        call    mulA
        ld      de,16
        add     hl,de                   ; HL = the frame's place in KB
        ld      a,l                     ; base = HL * 1024 (4 bytes, lowest first)
        add     a,a
        add     a,a
        ld      (th_base+1),a
        xor     a
        ld      (th_base),a
        ld      a,h
        add     a,a
        add     a,a
        ld      b,a
        ld      a,l
        rlca
        rlca
        and     3
        or      b
        ld      (th_base+2),a
        ld      a,h
        rlca
        rlca
        and     3
        ld      (th_base+3),a
        ld      a,(th_par+1)            ; V1.13.0: the 16 colours of the source -> the nearest colours of the list (LUMT)
        cp      3
        jr      nc,tg_rows              ; GRB / YJK: from the byte itself (brightness)
        ld      hl,th_msxp
        or      a
        jr      z,tg_pl                 ; MV2: the 16 colours of MSX1
        ld      hl,(th_par+4)           ; a palette (32 bytes) follows the picture
        ld      de,RB1
        ld      a,32
        call    th_rd
        ld      hl,RB1
tg_pl:  ld      de,LUMT
        ld      b,16
tg_l:   push    bc
        push    de
        ld      a,(hl)
        inc     hl
        ld      c,a                     ; C = R<<4 | B
        ld      a,(hl)
        inc     hl
        and     7
        ld      (th_cg),a
        ld      a,c
        and     7
        ld      (th_cb),a
        ld      a,c
        rrca
        rrca
        rrca
        rrca
        and     7
        ld      (th_cr),a
        push    hl
        call    th_near
        pop     hl
        pop     de
        ld      (de),a
        inc     de
        pop     bc
        djnz    tg_l
tg_rows:ld      a,0FFh
        ld      (th_pt),a
        xor     a
        ld      (th_r),a
tg_rl:  ld      a,(th_r)                ; source row = row * 7 + 3 (of 192)
        ld      c,a
        add     a,a
        add     a,a
        add     a,a
        sub     c
        add     a,3
        ld      (th_sy),a
        ld      c,a
        ld      a,(th_par+1)
        or      a
        jr      nz,tg_r1
        ld      a,c                     ; MV2: 256 bytes of patterns and of colours of the tile row (sy / 8)
        rrca
        rrca
        rrca
        and     1Fh
        ld      hl,th_pt                ; V1.13.2: the same tile row as the row before: RB1 / RB2 still hold it (no _SEEK / _READ)
        cp      (hl)
        jr      z,tg_px
        ld      (hl),a
        ld      h,a
        ld      l,0
        push    hl
        ld      de,RB1
        xor     a
        call    th_rd
        pop     hl
        ld      de,1800h
        add     hl,de
        ld      de,RB2
        xor     a
        call    th_rd
        jr      tg_px
tg_r1:  ld      h,c
        ld      l,0
        ld      a,(th_par+2)
        or      a
        jr      z,tg_r2
        srl     h                       ; 128 bytes a row: sy * 128
        rr      l
tg_r2:  ld      de,RB1
        ld      a,(th_par+2)
        call    th_rd
tg_px:  ld      hl,0
        ld      (th_acc),hl
        xor     a
        ld      (th_x),a
        ld      de,STG
        ld      a,48
        ld      (th_n),a
        jp      tg_fast                 ; V1.13.7: every kind has its quick row loop now (the old per-pixel th_pix is gone)
tg_sd:  ld      a,(th_slot)             ; VRAM address of the row in the slot (page 1): y * 256 + column * 48
        and     3
        ld      b,a
        add     a,a
        add     a,b
        add     a,a
        add     a,a
        add     a,a
        add     a,a
        ld      l,a
        call    th_row26
        ld      b,a
        ld      a,(th_r)
        add     a,b                     ; y in page 1 (0..207)
        ld      h,a
        rlca
        rlca
        and     3
        or      4                       ; R#14 = A16 .. A14
        di
        out     (99h),a
        ld      a,8Eh
        out     (99h),a
        ld      a,l
        out     (99h),a
        ld      a,h
        and     3Fh
        or      40h
        out     (99h),a
        ei
        ld      hl,STG
        ld      b,48
        ld      c,98h
        otir
        ld      hl,th_r
        inc     (hl)
        ld      a,(hl)
        cp      26
        jr      nc,tg_end
        call    tg_key
        jp      z,tg_rl
tg_end: di
        xor     a
        out     (99h),a
        ld      a,8Eh                   ; R#14 = 0 again
        out     (99h),a
        ei
        ld      a,(th_h)
        ld      b,a
        ld      c,45h                   ; _CLOSE
        call    BDOS
        ld      a,(th_r)
        cp      26
        ret     nc                      ; carry clear = made
        pop     hl                      ; stopped: over th_gen's caller back to t_thumb, the tag stays
        ret
tg_bad: scf
        ret

; V1.13.2: the quick row loops for the palette pictures (th_par+1 = 0 MV2, 1 MV5 / MV7, 2 MV6).  They make the 48 bytes (96 pixels) of one row at STG.
; The column of the source (th_pix: acc += 683, column = the high byte) is kept in the second register set (HL' = acc, DE' = 683); IX = the byte to write; D = the high nibble.
; The same pictures as the old loop (th_pix), only without the call and the format tests for every pixel.
NX      macro                           ; A = the column of this pixel (the high byte BEFORE the add, as th_pix does)
        exx
        ld      a,h
        add     hl,de
        exx
        endm
PXMAP   macro                           ; A = the colour number of the source (0..15) -> the colour of the list
        ld      l,a
        ld      h,LUMT/256
        ld      a,(hl)
        endm
PX5     macro                           ; MV5: 256 pixels, 4 bits, 128 bytes
        local   lo
        ld      c,a
        srl     a
        ld      l,a
        ld      h,RB1/256
        ld      a,(hl)
        bit     0,c
        jr      nz,lo
        rrca
        rrca
        rrca
        rrca
lo:     and     15
        PXMAP
        endm
PX7     macro                           ; MV7: 512 pixels, every second one, 256 bytes
        ld      l,a
        ld      h,RB1/256
        ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        and     15
        PXMAP
        endm
PX6     macro                           ; MV6: 512 pixels, 2 bits, every second one
        local   b2, d2
        ld      c,a
        srl     a
        ld      l,a
        ld      h,RB1/256
        ld      a,(hl)
        bit     0,c
        jr      nz,b2
        rrca
        rrca
        rrca
        rrca
        rrca
        rrca
        jr      d2
b2:     rrca
        rrca
d2:     and     3
        PXMAP
        endm
PX0     macro                           ; MV2: the pattern bit and the colour byte of the 8 pixel cell
        local   fg, d0
        ld      b,a                     ; B = column
        and     0F8h
        ld      c,a
        ld      a,(th_sy)
        and     7
        add     a,c
        ld      l,a                     ; (column / 8) * 8 + the line inside the cell
        ld      h,RB1/256
        ld      c,(hl)                  ; the pattern
        ld      h,RB2/256
        ld      e,(hl)                  ; the colours (high = 1 bits, low = 0 bits)
        ld      a,b
        and     7
        ld      l,a
        ld      h,th_msk/256
        ld      a,(hl)
        and     c
        ld      a,e
        jr      nz,fg
        and     15
        jr      d0
fg:     rrca
        rrca
        rrca
        rrca
        and     15
d0:     PXMAP
        endm
DITH    macro   k                       ; A = brightness 0..15 -> A = the palette number of the ramp (5 * brightness + the dither value of the column)
        ld      c,a
        add     a,a
        add     a,a
        add     a,c
        ld      hl,th_bt+k
        add     a,(hl)
        ld      l,a
        ld      h,th_msk/256
        ld      a,(hl)
        endm
PAIR    macro   px                      ; two source pixels -> one byte
        NX
        px
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      d,a
        NX
        px
        or      d
        ld      (ix+0),a
        inc     ix
        ld      hl,th_n
        dec     (hl)
        endm
tg_fast:exx
        ld      hl,0
        ld      de,683
        exx
        ld      ix,STG
        ld      a,(th_par+1)
        or      a
        jp      z,tf_0
        cp      1
        jp      nz,tf_n
        ld      a,(th_par+2)
        or      a
        jp      z,tf_7
tf_5:   PAIR    PX5
        jp      nz,tf_5
        jp      tg_sd
tf_7:   PAIR    PX7
        jp      nz,tf_7
        jp      tg_sd
tf_6:   PAIR    PX6
        jp      nz,tf_6
        jp      tg_sd
tf_0:   PAIR    PX0
        jp      nz,tf_0
        jp      tg_sd
; the nearest colour of the list palette (th_ui) to th_cr th_cg th_cb (3 bits each): A = its number
th_near:ld      hl,th_ui
        ld      b,16
        ld      de,0FF00h               ; D = the best distance so far, E = its number
tn_l:   ld      a,(th_cr)
        sub     (hl)
        call    tn_abs
        ld      c,a
        inc     hl
        ld      a,(th_cg)
        sub     (hl)
        call    tn_abs
        add     a,a                     ; green counts double
        add     a,c
        ld      c,a
        inc     hl
        ld      a,(th_cb)
        sub     (hl)
        call    tn_abs
        add     a,c
        inc     hl
        cp      d
        jr      nc,tn_n
        ld      d,a
        ld      a,16
        sub     b
        ld      e,a
tn_n:   djnz    tn_l
        ld      a,e
        ret
tn_abs: ret     nc
        neg
        ret
; HL = offset inside the frame, DE = where to, A = bytes (0 = 256)
th_rd:  ld      (th_dst),de
        ld      (th_cnt),a
        ld      de,(th_base)
        add     hl,de
        ld      de,(th_base+2)
        jr      nc,tr_n
        inc     de
tr_n:   ld      a,(th_h)
        ld      b,a
        xor     a
        ld      c,4Ah                   ; _SEEK
        call    BDOS
        ld      a,(th_cnt)
        ld      l,a
        ld      h,0
        or      a
        jr      nz,tr_c
        inc     h
tr_c:   ld      a,(th_h)
        ld      b,a
        ld      de,(th_dst)
        ld      c,48h                   ; _READ
        call    BDOS
        ret

th_ftab:defb    '2',0,0,16
        defw    0
        defb    '5',1,128,29
        defw    6000h
        defb    '6',2,128,29
        defw    6000h
        defb    '7',1,0,53
        defw    0C000h
        defb    '8',3,0,53
        defw    0
        defb    'A',4,0,53
        defw    0
        defb    'B',4,0,53
        defw    0
        defb    'C',4,0,53
        defw    0
        defb    0
; the format of the entry (MV2, MP4 ...) in a small black chip at the top left of its picture
t_badge:ld      a,(br_host)
        or      a
        ret     nz
        ld      hl,(u_ent)
        ld      a,(hl)
        cp      2
        ret     nz
        inc     hl
        ld      b,13
tb_d:   ld      a,(hl)
        or      a
        ret     z
        inc     hl
        cp      '.'
        jr      z,tb_x
        djnz    tb_d
        ret
tb_x:   ld      de,BR_STR
        ld      b,3
tb_c:   ld      a,(hl)
        or      a
        jr      z,tb_e
        cp      'a'
        jr      c,tb_s
        and     0DFh
tb_s:   ld      (de),a
        inc     hl
        inc     de
        djnz    tb_c
tb_e:   xor     a
        ld      (de),a
        ld      a,(u_ty)
        add     a,3
        ld      (s6_ty),a
        ld      hl,(u_tx)
        ld      de,5
        add     hl,de
        ld      (s6_tx),hl
        ld      a,C_YELL
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      hl,500
        ld      (s6_lim),hl
        ld      hl,BR_STR
        jp      s6_u8
th_msxp:defb    00h,00h, 00h,00h, 11h,06h, 33h,07h, 17h,01h, 27h,03h, 51h,01h, 27h,06h   ; MSX1 colours as (R<<4|B, G)
        defb    71h,01h, 73h,03h, 61h,06h, 64h,06h, 11h,04h, 65h,02h, 55h,05h, 77h,07h
; V1.13.7: GRB (MV8, kind 3) and YJK (MVA / MVB / MVC, kind 4): the brightness of the source pixel (th_pix of V1.13.6 did this per pixel through a chain of tests)
; goes through the 6 level blue-white ramp with the ordered dither (th_bt = the 4 dither values of this row, 8 added: the ramp th_rmp follows th_msk in one page).
; 4 pixels (2 bytes) per turn; the brightness routine is called through tf_cl (kind 3 / 4).
tf_n:   cp      2
        jp      z,tf_6
        ld      hl,tp_y
        cp      4
        jr      z,tq_s
        ld      hl,tp_g
tq_s:   ld      (tq_cl+1),hl
        ld      a,(th_r)                ; the dither values of this row: th_bay[(row and 3) * 4 ...]
        and     3
        add     a,a
        add     a,a
        ld      e,a
        ld      d,0
        ld      hl,th_bay
        add     hl,de
        ld      de,th_bt
        ld      bc,4
        ldir
tq_l:   NX
        call    tq_p
        DITH    0
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      e,a
        NX
        call    tq_p
        DITH    1
        or      e
        ld      (ix+0),a
        NX
        call    tq_p
        DITH    2
        rlca
        rlca
        rlca
        rlca
        and     0F0h
        ld      e,a
        NX
        call    tq_p
        DITH    3
        or      e
        ld      (ix+1),a
        inc     ix
        inc     ix
        ld      hl,th_n
        dec     (hl)
        dec     (hl)
        jp      nz,tq_l
        jp      tg_sd
tq_p:                                   ; A = column -> A = brightness 0..15
tq_cl:  jp      0                       ; (set above: tp_y / tp_g)
tp_y:   ld      l,a                     ; YJK: the high 4 bits of the byte are Y
        ld      h,RB1/256
        ld      a,(hl)
        rrca
        rrca
        rrca
        rrca
        and     15
        ret
tp_g:   ld      l,a                     ; GGGRRRBB: (5 G + 3 R + 2 B) / 4
        ld      h,RB1/256
        ld      c,(hl)
        ld      a,c
        rlca
        rlca
        rlca
        and     7
        ld      b,a
        add     a,a
        add     a,a
        add     a,b
        ld      b,a
        ld      a,c
        rrca
        rrca
        and     7
        ld      l,a
        add     a,a
        add     a,l
        add     a,b
        ld      b,a
        ld      a,c
        and     3
        add     a,a
        add     a,b
        srl     a
        srl     a
        ret
th_ui:
        include "thpal.inc"
th_cr:  defb    0
th_cg:  defb    0
th_cb:  defb    0
th_hi:  defb    0
th_idx: defw    0
th_want:defw    0
th_tag: defw    0
th_slot:defb    0
th_h:   defb    0
th_par: defs    6
th_base:defs    4
th_dst: defw    0
th_cnt: defb    0
th_r:   defb    0
th_sy:  defb    0
th_sx:  defb    0
th_acc: defw    0
th_x:   defb    0
th_pt:  defb    0                       ; V1.13.2: the tile row of the MV2 pattern / colours read last
th_n:   defb    0
th_cx:  defb    0
th_cs:  defb    0                       ; V1.13.11: 0 = the cartridge module not tried yet, 1 = loaded and usable, 2 = not usable
th_cmd: defs    15
; ======================= V1.13.9: the help bar: coloured key chips, thin separators (table driven; V1.13.6: moved here from the list module) =======================
; tk_tab entry: defw x / defb chip colour, key colour / key E,0,key K,0 / word E,0,word K,0 ; the end: defw 0.  The word is drawn light on the panel colour, 6 pixels behind the key.
t_keys: ld      hl,tk_tab
tk_l:   ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,d
        or      e
        jr      z,tk_s
        ld      (s6_tx),de
        ld      a,200
        ld      (s6_ty),a
        ld      a,(hl)
        inc     hl
        ld      (s6_bg),a
        ld      a,(hl)
        inc     hl
        ld      (s6_fg),a
        ld      de,500
        ld      (s6_lim),de
        call    lb_draw                 ; the key chip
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
        ld      a,C_BLACK
        ld      (s6_fg),a
        ld      a,C_PANEL
        ld      (s6_bg),a
        pop     hl
        call    lb_draw
        jr      tk_l
tk_s:   ld      a,C_MID                 ; the thin separators between the keys
        ld      (s6_rc),a
        ld      hl,201
        ld      (s6_ry),hl
        ld      hl,1
        ld      (s6_rw),hl
        ld      hl,9
        ld      (s6_rh),hl
        ld      hl,tk_sp
tk_p:   ld      e,(hl)
        inc     hl
        ld      d,(hl)
        inc     hl
        ld      a,d
        or      e
        ret     z
        ld      (s6_rx),de
        push    hl
        call    s6_fill
        pop     hl
        jr      tk_p
tk_tab: defw    6
        defb    C_BLUE,C_BLACK
        defb    " ENTER ",0," ENTER ",0,"PLAY",0,"재생",0
        defw    77
        defb    10,C_BLACK
        defb    " TAB ",0," TAB ",0,"MODE",0,"모드",0
        defw    144
        defb    11,C_BLACK
        defb    " BS ",0," BS ",0,"UP",0,"위로",0
        defw    207                     ; V1.13.22: no D key any more (BS or ".." at the top of a drive opens the drives)
        defb    8,C_BLACK
        defb    " S ",0," S ",0,"SETUP",0,"설정",0
        defw    267
        defb    7,C_BLACK
        defb    " ESC ",0," ESC ",0,"QUIT",0,"끝내기",0
        defw    0
tk_sp:  defw    67,134,197,257,0
; ======================= V1.13.6: the dropdown engine (title bar menus: the drives, the settings) =======================
; The caller sets dd_x, dd_y (top left of the first row), dd_w (width), dd_n (rows), dd_sel, dd_tab (n pairs English,0,UTF-8,0) and calls T_DD:
; it draws the frame and the rows (12 pixels each, the selected one on a blue plate), runs the keys (UP / DOWN / RET or SPACE / ESC or BS)
; and returns A = the chosen row or 0FFh.  The caller draws the covered tiles again afterwards.
t_dd:   ld      hl,0FFFFh               ; V1.13.22: the keys held now (the BS / RET that opened it) are no new presses: it closed at once
        ld      (dd_pv),hl
        call    dd_draw
dd_k:   halt
        call    dd_poll                 ; D = new presses of row 8, E = row 7
        ld      a,d
        or      e
        jr      z,dd_k
        bit     7,e
        jr      nz,dd_ok                ; RET
        bit     0,d
        jr      nz,dd_ok                ; SPACE
        bit     2,e
        jr      nz,dd_no                ; ESC
        bit     5,e
        jr      nz,dd_no                ; BS
        bit     5,d
        jr      nz,dd_up
        bit     6,d
        jr      z,dd_k
        ld      a,(dd_sel)              ; DOWN
        inc     a
        ld      hl,dd_n
        cp      (hl)
        jr      nc,dd_k
        jr      dd_s
dd_up:  ld      a,(dd_sel)
        or      a
        jr      z,dd_k
        dec     a
dd_s:   ld      (dd_sel),a
        call    dd_draw
        jr      dd_k
dd_ok:  ld      a,(dd_sel)
        ret
dd_no:  ld      a,0FFh
        ret
; the keys of rows 7 and 8 (new presses only)
dd_poll:di
        in      a,(0AAh)
        and     0F0h
        or      7
        out     (0AAh),a
        in      a,(0A9h)
        cpl
        ld      e,a
        in      a,(0AAh)
        and     0F0h
        or      8
        out     (0AAh),a
        in      a,(0A9h)
        cpl
        ld      d,a
        ei
        ld      hl,dd_pv
        ld      a,(hl)
        cpl
        and     e
        ld      b,a
        ld      (hl),e
        ld      e,b
        inc     hl
        ld      a,(hl)
        cpl
        and     d
        ld      b,a
        ld      (hl),d
        ld      d,b
        ret
; the frame and all rows
dd_draw:ld      hl,(dd_x)
        dec     hl
        ld      (s6_rx),hl
        ld      hl,(dd_y)
        dec     hl
        ld      (s6_ry),hl
        ld      hl,(dd_w)
        inc     hl
        inc     hl
        ld      (s6_rw),hl
        ld      a,(dd_n)
        call    dd_12
        inc     hl
        inc     hl
        inc     hl
        ld      (s6_rh),hl
        ld      a,C_MID
        ld      (s6_rc),a
        call    s6_fill
        xor     a
        ld      (dd_i),a
        ld      hl,(dd_tab)
        ld      (dd_p),hl
dr_l:   ld      a,(dd_i)
        ld      hl,dd_n
        cp      (hl)
        ret     nc
        call    dd_12
        ld      de,(dd_y)
        add     hl,de
        ld      (dd_ry),hl
        ld      (s6_ry),hl
        ld      hl,(dd_x)
        ld      (s6_rx),hl
        ld      hl,(dd_w)
        ld      (s6_rw),hl
        ld      hl,12
        ld      (s6_rh),hl
        ld      a,(dd_sel)
        ld      hl,dd_i
        cp      (hl)
        ld      a,C_PANEL
        ld      b,C_GREY
        jr      nz,dr_c
        ld      a,C_BLUE
        ld      b,C_BLACK
dr_c:   ld      (s6_rc),a
        ld      (s6_bg),a
        ld      a,b
        ld      (s6_fg),a
        call    s6_fill
        ld      hl,(dd_x)
        ld      de,6
        add     hl,de
        ld      (s6_tx),hl
        ld      hl,(dd_ry)
        inc     hl
        ld      a,l
        ld      (s6_ty),a
        ld      hl,(dd_x)
        ld      de,(dd_w)
        add     hl,de
        dec     hl
        dec     hl
        ld      (s6_lim),hl
        ld      hl,(dd_p)
        ld      a,(dd_one)              ; one string (the drives) or an English,Korean pair
        or      a
        jr      nz,dr_1
        call    lb_draw
        jr      dr_n
dr_1:   push    hl
        call    s6_u8
        pop     hl
dr_e:   ld      a,(hl)
        inc     hl
        or      a
        jr      nz,dr_e
dr_n:   ld      (dd_p),hl
        ld      hl,dd_i
        inc     (hl)
        jp      dr_l
dd_12:  ld      l,a                     ; HL = 12 * A
        ld      h,0
        ld      e,l
        ld      d,h
        add     hl,hl
        add     hl,de
        add     hl,hl
        add     hl,hl
        ret
dd_x:   defw    0
dd_y:   defw    0
dd_w:   defw    0
dd_ry:  defw    0
dd_tab: defw    0
dd_p:   defw    0
dd_n:   defb    0
dd_sel: defb    0
dd_i:   defb    0
dd_pv:  defw    0

; ======================= V1.13.6: the drive dropdown (D key) =======================
DV_N    equ     7000h                   ; vc.asm: dp_n, dp_sel, dp_cur
DV_SEL  equ     7001h
DV_CUR  equ     7002h
t_drv:  ld      a,(br_host)
        cp      3
        ret     z                       ; the drive list is up already
        call    dp_build                ; (the same steps as vc_pop)
        call    dp_curid
        ld      (DV_CUR),a
        call    dp_save
        ld      hl,dd_buf
        ld      (dd_tab),hl
        ld      (dv_o),hl
        xor     a
        ld      (dv_i),a
dv_l:   ld      a,(dv_i)
        ld      hl,DV_N
        cp      (hl)
        jp      nc,dv_d
        ld      hl,(dv_o)               ; the buffer is small: no more rows when it is nearly full
        ld      de,dd_buf+176
        or      a
        sbc     hl,de
        jp      nc,dv_d
        ld      a,(dv_i)
        call    dp_idof
        bit     7,a
        jp      nz,dv_u
        ld      (td_dv),a               ; a DOS drive: "A:" and the kind from the cartridge (no DOS call: an empty floppy never comes back)
        add     a,'A'
        ld      hl,(dv_o)
        ld      (hl),a
        inc     hl
        ld      (hl),':'
        inc     hl
        ld      (hl),0
        ld      (dv_o),hl
        call    td_q2
        ld      a,(RB2)
        or      a
        jp      nz,dv_x                 ; no answer: only "A:"
        ld      a,(RB2+7)
        cp      5
        ld      hl,s_hdd
        jp      nz,dv_t
        ld      hl,s_dsk
dv_t:   ld      de,(dv_o)
        ld      a,' '
        ld      (de),a
        inc     de
dv_c:   ld      a,(hl)
        ld      (de),a
        inc     hl
        inc     de
        or      a
        jp      nz,dv_c
        dec     de
        push    de                      ; V1.13.8: and the size (255.8M / 720K); none for an empty floppy
        call    td_sz
        ld      a,h
        or      l
        pop     de
        jp      z,dv_ns
        ld      a,' '
        ld      (de),a
        inc     de
        ld      (u_sz),hl
        call    sz_fmt
dv_ns:  ld      (dv_o),de
dv_x:   ld      hl,(dv_o)
        inc     hl
        ld      (dv_o),hl
        jp      dv_n
dv_u:   ld      a,(dv_i)                ; a USB drive: its name
        call    dp_nmadr
        ld      de,(dv_o)
        ld      b,12
dv_k:   ld      a,(hl)
        or      a
        jp      z,dv_z
        ld      (de),a
        inc     hl
        inc     de
        djnz    dv_k
dv_z:   xor     a
        ld      (de),a
        inc     de
        ld      (dv_o),de
dv_n:   ld      hl,dv_i
        inc     (hl)
        jp      dv_l
dv_d:   ld      a,(dv_i)
        ld      (dd_n),a
        ld      a,(DV_CUR)
        ld      c,a
        ld      b,0
dv_f:   ld      a,(DV_N)
        cp      b
        jp      z,dv_s
        ld      a,b
        call    dp_idof
        cp      c
        jp      z,dv_s
        inc     b
        jp      dv_f
dv_s:   ld      a,(DV_N)
        cp      b
        jp      nz,dv_s2
        ld      b,0
dv_s2:  ld      a,b
        ld      hl,dd_n
        cp      (hl)
        jp      c,dv_s3
        xor     a
dv_s3:  ld      (dd_sel),a
        ld      a,1
        ld      (dd_one),a
        ld      hl,100
        ld      (dd_x),hl
        ld      hl,15
        ld      (dd_y),hl
        ld      hl,180
        ld      (dd_w),hl
        call    t_dd
        cp      0FFh
        ret     z
        ld      (DV_SEL),a
        jp      dp_go
dv_o:   defw    0
dv_i:   defb    0
dd_one: defb    0
dd_buf: defs    200

; ======================= V1.13.6: the settings dropdown (S key): MP4 SCREEN, REPEAT, SHOW FPS; ENTER steps the value, ESC closes =======================
t_set:  ld      a,1
        ld      (dd_one),a
zs_l:   ld      hl,dd_buf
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
        ld      a,3
        ld      (dd_n),a
        ld      a,(zs_sel)
        ld      (dd_sel),a
        ld      hl,290
        ld      (dd_x),hl
        ld      hl,15
        ld      (dd_y),hl
        ld      hl,190
        ld      (dd_w),hl
        call    t_dd
        cp      0FFh
        ret     z
        ld      (zs_sel),a
        or      a
        jr      nz,zs_1
        ld      b,1
        call    sc_cyc                  ; MP4 SCREEN: the next one this machine can use
        jp      zs_l
zs_1:   cp      1
        jr      nz,zs_2
        ld      a,(rep)                 ; REPEAT OFF -> ONE -> ALL
        inc     a
        cp      3
        jr      c,zs_3
        xor     a
zs_3:   ld      (rep),a
        jp      zs_l
zs_2:   ld      a,(show_fps)
        xor     1
        ld      (show_fps),a
        jp      zs_l
; HL = HL + A * BC
zs_ix:  or      a
        ret     z
zs_x:   add     hl,bc
        dec     a
        jr      nz,zs_x
        ret
; DE = the label, HL = the value: "label: value",0 at (dv_o)
zs_it:  push    hl
        ld      hl,(dv_o)
zs_a:   ld      a,(de)
        or      a
        jr      z,zs_b
        ld      (hl),a
        inc     hl
        inc     de
        jr      zs_a
zs_b:   ld      (hl),':'
        inc     hl
        ld      (hl),' '
        inc     hl
        pop     de
zs_c:   ld      a,(de)
        ld      (hl),a
        inc     hl
        inc     de
        or      a
        jr      nz,zs_c
        ld      (dv_o),hl
        ret
zs_sel: defb    0

; ======================= V1.13.6: the title bar arrows: behind the path (D = the drives) and "SETUP v" (S = the settings) =======================
t_ttl:  ld      hl,(s6_cx)              ; the path was just drawn at x 52
        ld      de,60
        add     hl,de
        call    t_tri
        ld      hl,340
        ld      (s6_tx),hl
        ld      a,2
        ld      (s6_ty),a
        ld      a,C_GREY
        ld      (s6_fg),a
        xor     a
        ld      (s6_bg),a
        ld      (s6_al),a
        ld      hl,400
        ld      (s6_lim),hl
        ld      hl,tt_s
        call    lb_draw
        ld      hl,(s6_cx)
        ld      de,346
        add     hl,de
; a small triangle pointing down, 7 pixels wide, at x = HL, y 4..7
t_tri:  ld      (tt_x),hl
        xor     a
tr_l:   ld      (tt_i),a
        ld      e,a
        ld      d,0
        ld      hl,(tt_x)
        add     hl,de
        ld      (s6_rx),hl
        ld      a,(tt_i)
        add     a,4
        ld      l,a
        ld      h,0
        ld      (s6_ry),hl
        ld      a,(tt_i)
        add     a,a
        ld      c,a
        ld      a,7
        sub     c
        ld      l,a
        ld      h,0
        ld      (s6_rw),hl
        ld      hl,1
        ld      (s6_rh),hl
        ld      a,C_BLUE
        ld      (s6_rc),a
        call    s6_fill
        ld      a,(tt_i)
        inc     a
        cp      4
        jr      nz,tr_l
        ret
tt_s:   defb    "SETUP",0,"설정",0
tt_x:   defw    0
tt_i:   defb    0

        defs    (256 - ($ mod 256)) mod 256
th_msk: defb    80h,40h,20h,10h,08h,04h,02h,01h
; the blue-white ramp (palette numbers) at th_msk + 8: level = (5 * brightness + dither) / 15
th_rmp: defs    15,0
        defs    15,4
        defs    15,6
        defs    15,5
        defs    15,15
        defs    16,1
th_bay: defb    8,16,10,18, 20,12,22,14, 11,19,9,17, 23,15,21,13   ; the 4 x 4 dither matrix + 8 (th_rmp is 8 bytes into the page)
th_bt:  defs    4
; V1.13.11: read X86MVC (OVL offset OFS_C, 1 KB) to TC_CAP and ask the cartridge what it can (th_cs = 1 or 2).  The file name is built in TCMP (free until the module is there).
TC_CAP  equ     9500h
TC_GEN  equ     9503h
TCMP    equ     9400h
MB_BUF  equ     6FA0h                   ; the program folder (main: mb_buf)
OFS_C   equ     5000h
tc_load:ld      a,2
        ld      (th_cs),a
        ld      hl,MB_BUF
        ld      de,TCMP
tl_c:   ld      a,(hl)
        or      a
        jr      z,tl_n
        ldi
        jr      tl_c
tl_n:   ld      hl,s_ovl
        ld      bc,12
        ldir
        ld      de,TCMP
        ld      a,1
        ld      c,43h                   ; _OPEN
        call    BDOS
        or      a
        ret     nz
        ld      a,b
        ld      (th_h),a
        ld      de,0
        ld      hl,OFS_C
        xor     a
        ld      c,4Ah                   ; _SEEK
        call    BDOS
        ld      a,(th_h)
        ld      b,a
        ld      de,TC_CAP
        ld      hl,0400h
        ld      c,48h                   ; _READ
        call    BDOS
        ld      a,(th_h)
        ld      b,a
        ld      c,45h                   ; _CLOSE
        call    BDOS
        ld      hl,(TC_CAP+3FEh)
        ld      de,BSTAMP
        or      a
        sbc     hl,de
        ret     nz
        call    TC_CAP
        ret     c
        ld      a,1
        ld      (th_cs),a
        ret
        defs    4000h+0FFEh-$
        defw    BSTAMP