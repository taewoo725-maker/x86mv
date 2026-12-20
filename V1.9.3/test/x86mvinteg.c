/* x86mvinteg.c - X86MV.COM (fake DOS harness ROM) running on the X86MSX core with the real X86MV Sound cartridge (8.0.55) */
#include "../host/msx_host.h"
#include "../src/mvsnd.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static MSX m;
static uint8_t rom[8 << 20];
int main(int argc, char **argv)
{
    char err[256];
    if (msx_host_init(&m, "machines/C-BIOS", err, sizeof err)) { printf("init: %s\n", err); return 1; }
    FILE *f = fopen(argv[1], "rb"); if (!f) return 2;
    uint32_t n = (uint32_t)fread(rom, 1, sizeof rom, f); fclose(f);
    unsigned done_addr = (unsigned)strtoul(argv[2], 0, 16);
    int r = msx_insert_cart(&m, 0, rom, n, MAPPER_ASCII16);
    printf("insert rom: %d (%u bytes)\n", r, n);
    static uint8_t blank[16384]; memset(blank, 0xFF, sizeof blank);
    r = msx_insert_cart(&m, 1, blank, sizeof blank, MAPPER_MVSND);
    printf("insert mvsnd: %d\n", r);
    msx_reset(&m);
    uint16_t maxlvl = 0; unsigned lastpos = 0, frames = 0;
    int keys = argc > 3;                                  /* any 3rd argument: press RIGHT, M, SPACE, SPACE */
    static const struct { double t0, t1; int row, bit; } ks[] = { {4.0, 5.2, 8, 7}, {6.0, 7.2, 4, 2}, {8.0, 9.2, 8, 0}, {10.5, 11.7, 8, 0} };
    for (frames = 0; frames < 2400; frames++) {
        if (keys) for (int k = 0; k < 4; k++) {
            if (frames == (unsigned)(ks[k].t0 * 60)) msx_key(&m, ks[k].row, ks[k].bit, 1);
            if (frames == (unsigned)(ks[k].t1 * 60)) msx_key(&m, ks[k].row, ks[k].bit, 0);
        }
        msx_run_frame(&m);
        if (m.lvl[MSX_CH_PCM] > maxlvl) maxlvl = m.lvl[MSX_CH_PCM];
        if (frames % (keys ? 30 : 60) == 0) printf("t=%4.1fs kbd8=%02X reads8=%u cart pos=%u playing=%d fifo=%u pcm_ready=%u decoded=%u lvl=%u\n", frames / 60.0, m.kbd[8], (unsigned)m.kbd_row_reads[8], mvsnd_position(), mvsnd_playing(), mvsnd_fifo_used(), mvsnd_pcm_ready(), mvsnd_frames_decoded(), m.lvl[MSX_CH_PCM]);
        if (frames > 300 && msx_mem_read(&m, (uint16_t)done_addr) == 255) break;
    }
    { char s[90]; int i; for (i = 0; i < 80; i++) { int c = msx_mem_read(&m, (uint16_t)(0xDE80 + i)); if (!c) break; s[i] = (char)c; } s[i] = 0; printf("log: [%s]  r_done=%d pc=%04X\n", s, msx_mem_read(&m, (uint16_t)done_addr), (unsigned)m.cpu.pc); }
    printf("end after %u frames, done=%d  max PCM level=%u  mp3 frames decoded=%u\n", frames, msx_mem_read(&m, (uint16_t)done_addr), maxlvl, mvsnd_frames_decoded());
    return 0;
}
