/* x86mvcap.c - like x86mvinteg.c but dumps the rendered frame buffer (video area) and its palette after every 60 Hz frame */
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
    if (msx_host_init(&m, getenv("PROF") ? getenv("PROF") : "machines/C-BIOS", err, sizeof err)) { printf("init: %s\n", err); return 1; }
    FILE *f = fopen(argv[1], "rb"); if (!f) return 2;
    uint32_t n = (uint32_t)fread(rom, 1, sizeof rom, f); fclose(f);
    unsigned done_addr = (unsigned)strtoul(argv[2], 0, 16);
    msx_insert_cart(&m, 0, rom, n, MAPPER_ASCII16);
    static uint8_t blank[16384]; memset(blank, 0xFF, sizeof blank);
    msx_insert_cart(&m, 1, blank, sizeof blank, MAPPER_MVSND);
    msx_reset(&m);
    if (getenv("R800")) { m.cpu.r800 = 1; m.s1990_cpu = 0x00; }
    FILE *o = fopen(argv[3], "wb"); FILE *pf = fopen("/tmp/pos.bin", "wb");
    unsigned frames; int fd = -1;
    for (frames = 0; frames < 1100; frames++) {
        { const char *ke = getenv("KEYS"); if (ke) { int f0, f1, row, bit, off = 0, nn; while (sscanf(ke + off, "%d %d %d %d%n", &f0, &f1, &row, &bit, &nn) == 4) { off += nn; if ((int)frames == f0) msx_key(&m, row, bit, 1); if ((int)frames == f1) msx_key(&m, row, bit, 0); } } }
        msx_run_frame(&m);
        { const char *df = getenv("DUMPF"); if (df) { int f, off = 0, nn; while (sscanf(df + off, "%d%n", &f, &nn) == 1) { off += nn; if ((int)frames == f) { char nm[64]; sprintf(nm, "/tmp/fb_%d.bin", f); FILE *q = fopen(nm, "wb"); for (int y = 0; y < 192; y++) for (int x = 0; x < 256; x++) fputc(m.vdp.fb[y][x * 2], q); fclose(q); } } } }
        if (frames == 450 || frames == 451 || frames == 452) { char nm[64]; sprintf(nm, "/tmp/vram%u.bin", frames); FILE *q = fopen(nm, "wb"); fwrite(m.vdp.vram, 1, 0x8000, q); fclose(q); }
        uint8_t buf[128 * 256 + 128 + 16 * 3 * 1];
        for (int y = 24; y < 152; y++) for (int x = 0; x < 256; x++) buf[(y - 24) * 256 + x] = m.vdp.fb[y][x * 2];
        fwrite(buf, 1, 128 * 256, o);
        for (int y = 24; y < 152; y++) { uint8_t s = m.vdp.line_pal[y]; fwrite(m.vdp.pal_snap[s], 1, 48, o); }
        { uint16_t ps = (uint16_t)mvsnd_position(); fwrite(&ps, 2, 1, pf); }
        uint8_t regs[4] = { m.vdp.reg[3], m.vdp.reg[4], m.vdp.reg[10], m.vdp.reg[1] }; fwrite(regs, 1, 4, o);
        if (fd < 0 && frames > 300 && msx_mem_read(&m, (uint16_t)done_addr) == 255) fd = (int)frames;
        if (frames > 3000 && msx_mem_read(&m, (uint16_t)done_addr) == 255) break;
    }
    for (int r = 0; r < 12; r++) printf("R#%d=%02X ", r, m.vdp.reg[r]); printf("\n");
    for (int y = 60; y < 64; y++) { for (int x = 0; x < 24; x++) printf("%02X", m.vdp.fb[y][x]); printf("\n"); }
    fclose(o); fclose(pf);
    printf("frames %u done=%d firstdone=%d\n", frames, msx_mem_read(&m, (uint16_t)done_addr), fd);
    return 0;
}
