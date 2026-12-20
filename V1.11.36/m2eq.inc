; V1.11.32: the memory of the MV2 bar (see m8bar6b.inc)
M2PAT   equ     0C500h                  ; 3 tile rows of pattern bytes
M2CLR   equ     0C800h                  ; 3 tile rows of colour bytes
M2TB    equ     0CB00h                  ; per canvas byte (4 dots): white dots (high nibble), blue dots (low nibble)
M2CLS   equ     0CC20h                  ; class of the roles 0..3: bit 0 = white, bit 1 = blue
M2COL   equ     0CC24h                  ; colour bytes of a chunk: white/blue, white/black, blue/black, black/black
