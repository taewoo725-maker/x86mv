m8_cvtab:ret                            ; V1.11.27: X86MV6.OVL has its own bar (m8bar6.inc), not the tiles of the main program
m8_uidraw:xor   a
        ld      (ov_on),a
        ret
m8_ovput:ret
