/* X86MVCONV - MV2 -> MVA audio converter (Windows console / any C99 host)
 *
 * Takes the MP3 audio that is embedded in every frame of an .MV2 file, decodes it
 * (minimp3, CC0), band-limits and resamples it to the rate an MSX can play, and writes
 * NAME.MVA next to the MV2 file.  X86MV.COM plays the MVA together with the video.
 *
 * MV2 frame (16384 bytes): pattern 6144 | color 6144 | palette 30 | ... | at 3200h one byte
 * N = length/32, then 3201h.. = N*32 bytes of MP3.
 *
 * MVA file:  0 "MVA1"
 *            4 codec  (1 = unsigned 8-bit mono PCM)
 *            5 flags  (bit0 = PAL timing)
 *            6 rate   (u16, nominal samples per second)
 *            8 count  (u32, samples)
 *           12 lps0   (u8, VDP lines per sample at this rate = 2)
 *           13 spf    (u16, samples per video frame (15 fps): 440 NTSC / 367 PAL)
 *           15 reserved
 *           16 data
 */
#define _FILE_OFFSET_BITS 64
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>

#define MINIMP3_IMPLEMENTATION
#include "minimp3.h"

#define HDR 0x4000
#define FRM 0x4000

static void put16(uint8_t *p, unsigned v) { p[0] = v & 255; p[1] = (v >> 8) & 255; }
static void put32(uint8_t *p, uint32_t v) { for (int i = 0; i < 4; i++) p[i] = (v >> (8 * i)) & 255; }

static double sincf(double x) { return fabs(x) < 1e-9 ? 1.0 : sin(M_PI * x) / (M_PI * x); }

int main(int argc, char **argv)
{
    const char *in = NULL, *out = NULL;
    int pal = 0;
    double gain_db = 0.0, peak_target = 0.90;
    int comp = 1;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-pal")) pal = 1;
        else if (!strcmp(argv[i], "-o") && i + 1 < argc) out = argv[++i];
        else if (!strcmp(argv[i], "-g") && i + 1 < argc) gain_db = atof(argv[++i]);
        else if (!strcmp(argv[i], "-nocomp")) comp = 0;
        else if (argv[i][0] != '-') in = argv[i];
        else { fprintf(stderr, "unknown option %s\n", argv[i]); return 2; }
    }
    if (!in) {
        fprintf(stderr, "X86MVCONV  MV2 -> MVA audio converter\n"
                        "usage: X86MVCONV file.mv2 [-pal] [-o out.mva] [-g gain_dB]\n"
                        "  -pal   50 Hz (PAL) machines: 5505 Hz instead of 6600 Hz\n"
                        "  -g     extra gain in dB (default 0)\n"
                        "  -nocomp  plain peak normalizing (default: raise the average level\n"
                        "           and soft-limit the peaks, which suits 4-bit PSG output)\n");
        return 2;
    }
    char outname[1024];
    if (!out) {
        strncpy(outname, in, sizeof outname - 5); outname[sizeof outname - 5] = 0;
        char *dot = strrchr(outname, '.'), *sl1 = strrchr(outname, '/'), *sl2 = strrchr(outname, '\\');
        if (!dot || (sl1 && dot < sl1) || (sl2 && dot < sl2)) dot = outname + strlen(outname);
        strcpy(dot, ".MVA");
        out = outname;
    }

    FILE *f = fopen(in, "rb");
    if (!f) { fprintf(stderr, "cannot open %s\n", in); return 1; }
    uint8_t hdr[HDR];
    if (fread(hdr, 1, HDR, f) != HDR || memcmp(hdr, "MMCSD_MV", 8)) { fprintf(stderr, "not an MV2 file\n"); return 1; }
    fseek(f, 0, SEEK_END);
    long long fsize = ftello(f);
    long long nframes = (fsize - HDR) / FRM;
    printf("frames: %lld  (%.1f s at 15 fps)\n", nframes, nframes / 15.0);

    /* collect the MP3 chunks */
    size_t cap = (size_t)nframes * 1100 + 4096, mlen = 0;
    uint8_t *mp3 = malloc(cap);
    uint8_t *fr = malloc(FRM);
    for (long long n = 0; n < nframes; n++) {
        fseeko(f, HDR + n * FRM, SEEK_SET);
        if (fread(fr, 1, FRM, f) != FRM) break;
        unsigned len = fr[0x3200] * 32u;
        if (len == 0 || 0x3201 + len > FRM) continue;
        if (mlen + len > cap) { cap = cap * 2; mp3 = realloc(mp3, cap); }
        memcpy(mp3 + mlen, fr + 0x3201, len);
        mlen += len;
    }
    fclose(f);
    printf("mp3 bytes: %zu\n", mlen);
    if (!mlen) { fprintf(stderr, "no audio in this file\n"); return 1; }

    /* decode */
    mp3dec_t dec; mp3dec_init(&dec);
    mp3dec_frame_info_t info;
    static short pcm[MINIMP3_MAX_SAMPLES_PER_FRAME];
    size_t ncap = 1 << 22, nin = 0, pos = 0;
    float *x = malloc(ncap * sizeof(float));
    int hz = 0;
    while (pos < mlen) {
        int s = mp3dec_decode_frame(&dec, mp3 + pos, (int)(mlen - pos), pcm, &info);
        if (info.frame_bytes == 0) break;
        pos += info.frame_bytes;
        if (s > 0) {
            hz = info.hz;
            if (nin + s > ncap) { ncap *= 2; x = realloc(x, ncap * sizeof(float)); }
            for (int i = 0; i < s; i++) {
                float v = 0;
                for (int c = 0; c < info.channels; c++) v += pcm[i * info.channels + c];
                x[nin++] = v / info.channels / 32768.0f;
            }
        }
    }
    free(mp3);
    if (!nin || !hz) { fprintf(stderr, "decode failed\n"); return 1; }
    printf("decoded: %zu samples at %d Hz (%.1f s)\n", nin, hz, (double)nin / hz);

    /* resample with a Blackman-windowed sinc low-pass (cutoff 0.45 * output rate) */
    int rate = pal ? 5505 : 6600, spf = pal ? 367 : 440;   /* = interrupts per frame x VDP frame rate x samples per interrupt */
    double step = (double)hz / rate;
    size_t nout = (size_t)((double)nin / step);
    double fc = 0.45 * rate / hz;                       /* cycles per input sample */
    int rad = (int)(14.0 / (2.0 * fc));                 /* ~14 zero crossings each side */
    float *y = malloc(nout * sizeof(float));
    double peak = 0;
    for (size_t n = 0; n < nout; n++) {
        double p = n * step, acc = 0, wsum = 0;
        long c = (long)floor(p);
        for (long k = c - rad; k <= c + rad + 1; k++) {
            if (k < 0 || (size_t)k >= nin) continue;
            double d = (double)k - p;
            double w = 0.42 + 0.5 * cos(M_PI * d / (rad + 1)) + 0.08 * cos(2.0 * M_PI * d / (rad + 1));
            double h = 2.0 * fc * sincf(2.0 * fc * d) * w;
            acc += h * x[k]; wsum += h;
        }
        (void)wsum;
        y[n] = (float)acc;
        if (fabs(acc) > peak) peak = fabs(acc);
    }
    free(x);
    double g = (peak > 1e-6 ? peak_target / peak : 1.0) * pow(10.0, gain_db / 20.0);
    if (comp) {                     /* raise the RMS to ~0.22 of full scale, soft-limit above 0.6 */
        double ss = 0;
        for (size_t n = 0; n < nout; n++) ss += (double)y[n] * y[n];
        double rms = sqrt(ss / nout);
        g = (rms > 1e-6 ? 0.22 / rms : 1.0) * pow(10.0, gain_db / 20.0);
        for (size_t n = 0; n < nout; n++) {
            double v = y[n] * g, a = fabs(v);
            if (a > 0.6) a = 0.6 + 0.4 * tanh((a - 0.6) / 0.4);
            y[n] = (float)(v < 0 ? -a : a);
        }
        g = 1.0;
        printf("rms %.4f -> compressed to ~0.22, peaks soft-limited\n", rms);
    } else
        printf("peak %.3f -> gain %.2f dB\n", peak, 20 * log10(g));

    /* 8-bit unsigned with TPDF dither */
    uint8_t *o = malloc(16 + nout);
    memset(o, 0, 16);
    memcpy(o, "MVA1", 4);
    o[4] = 1; o[5] = pal ? 1 : 0;
    put16(o + 6, rate); put32(o + 8, (uint32_t)nout); o[12] = 2; put16(o + 13, spf);
    uint32_t seed = 12345;
    for (size_t n = 0; n < nout; n++) {
        seed = seed * 1664525u + 1013904223u; double r1 = (seed >> 8) / 16777216.0;
        seed = seed * 1664525u + 1013904223u; double r2 = (seed >> 8) / 16777216.0;
        double v = y[n] * g * 127.0 + 128.0 + (r1 - r2);
        if (v < 0) v = 0; if (v > 255) v = 255;
        o[16 + n] = (uint8_t)(v + 0.5);
    }
    FILE *fo = fopen(out, "wb");
    if (!fo) { fprintf(stderr, "cannot write %s\n", out); return 1; }
    fwrite(o, 1, 16 + nout, fo);
    fclose(fo);
    printf("wrote %s: %zu samples, %d Hz, %d samples/frame, %.1f s\n", out, nout, rate, spf, (double)nout / rate);
    return 0;
}
