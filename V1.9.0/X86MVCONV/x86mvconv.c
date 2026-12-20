/* X86MVCONV - video -> MV2 / MV5 / MV8 / MVC converter for X86MV (SCREEN 2 / 5 / 8 / 12, 256x192, MP3 sound)
 *
 *   X86MVCONV movie.mp4 [-o movie.MV2] [-aspect crop|fit|stretch] [-dither 0..100]
 *                       [-ss sec] [-t sec] [-nosound] [-ffmpeg path]
 *
 * ffmpeg (ffmpeg.exe next to this program, or on PATH) decodes any video file and makes the
 * 128 kbps mono MP3 sound; this program does the MSX part: a 15 colour palette per frame
 * (black is colour 0), two colours per 8-pixel row, error diffusion, and the MV2 frame layout.
 *
 * MV2 file:  16384 byte header  "MMCSD_MV" ... 0x10 "v2.00" ... 0x18 u32 frame count, 0x100 JSON
 *            then frames of 16384 bytes:
 *              0000 pattern table 6144   (tiles row by row, 8 bytes each = 8 rows)
 *              1800 colour table  6144   (fg<<4 | bg)
 *              3000 palette 15 x 2       (colour 1..15: R<<4|B, G; each 0..7)
 *              301E 55 55   3020 ten bytes (unknown use, X86MV ignores)   302A.. 55 fill
 *              3200 N (sound length / 32)  3201 N*32 bytes of MP3         then 55 fill
 *
 * MV5 (-fmt 5):   SCREEN 5, any 16 colours per dot (4 bit, 128 bytes per line), frames of 29696 bytes, 7.5 fps by default
 *            0000 picture 24576, 6000 palette 16 x 2, 6200 N (sound length / 32), 6201 N*32 bytes of MP3, 55 fill.
 * MV8 (-fmt 8):   SCREEN 8, 256 colours GGGRRRBB (one byte per dot), frames of 54272 bytes, 5 fps by default
 *            0000 picture 49152 (192 lines x 256), C000 palette 32 (unused, 0), C200 N, C201 N*32 bytes of MP3, 55 fill.
 * MVC (-fmt C):   SCREEN 12, YJK 19268 colours, same frame layout as MV8.  J and K (6 bits, signed) are shared by 4 dots:
 *            byte = Y<<3 | 3 bits; the low 3 bits of the four bytes of a group are K low, K high, J low, J high.
 *            Colours: R = Y+J, G = Y+K, B = (5Y-2J-K)/4.
 *   MV5 / MV8 / MVC: header 0x11 = '5' / '8' / 'C', 0x20 u8 k (a frame lasts k/15 s), 0x21 u8 lines (0 = 192).
 *
 * Any C99 host (Windows: mingw).  Mode: an input ending in .MV2 is passed to the old
 * MV2 -> MVA sound converter (mva_main in mvamode.c).
 */
#define _FILE_OFFSET_BITS 64
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <math.h>
#include <time.h>
#ifdef _WIN32
#include <windows.h>
#define POPEN _popen
#define PCLOSE _pclose
#define RDMODE "rb"
#else
#define POPEN popen
#define PCLOSE pclose
#define RDMODE "r"
#endif

#define W 256
#define H 192
#define FRM 16384
#define HDR 16384
#define FPS 15
#define VERSION "V1.3.0"

int mva_main(int argc, char **argv);

#ifdef _WIN32
#include <windows.h>
/* started by double click or by dropping a file on it: the console window belongs to this program alone and would vanish at once -> wait for Enter */
static int g_nowait;
static void wait_key(void)
{
    DWORD pl[2];
    if (!g_nowait && GetConsoleProcessList(pl, 2) <= 1) {
        fprintf(stderr, "\nEnter 키를 누르면 닫힙니다 / Press Enter to close...");
        fflush(stderr);
        getchar();
    }
}
#endif

/* ---------- colour (Oklab distance, linear-light error diffusion) ---------- */
static const int LVL[8] = {0, 36, 73, 109, 146, 182, 219, 255};    /* 3-bit level -> 8-bit */

typedef struct { float L, a, b; } Lab;
typedef struct { int c[16][3]; } Pal;                               /* 3-bit levels; entry 0 is black, fixed */

static float g_lin[256];
static void colour_init(void)
{
    for (int i = 0; i < 256; i++) {
        double c = i / 255.0;
        g_lin[i] = (float)(c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4));
    }
}
static inline Lab lin2lab(float r, float g, float b)
{
    float l = cbrtf(0.4122214708f * r + 0.5363325363f * g + 0.0514459929f * b);
    float m = cbrtf(0.2119034982f * r + 0.6806995451f * g + 0.1073969566f * b);
    float s = cbrtf(0.0883024619f * r + 0.2817188376f * g + 0.6299787005f * b);
    Lab o = { 0.2104542553f * l + 0.7936177850f * m - 0.0040720468f * s,
              1.9779984951f * l - 2.4285922050f * m + 0.4505937099f * s,
              0.0259040371f * l + 0.7827717662f * m - 0.8086757660f * s };
    return o;
}
static inline float ldist(Lab x, Lab y)
{ float dl = x.L - y.L, da = x.a - y.a, db = x.b - y.b; return dl * dl + da * da + db * db; }
static inline int lv3(int v) { v = v < 0 ? 0 : v > 255 ? 255 : v; return (v * 7 + 127) / 255; }
static inline int clamp255i(float v) { return v < 0 ? 0 : v > 255 ? 255 : (int)(v + 0.5f); }

static void pal_lab(const Pal *p, Lab *lab, float lin[16][3])
{
    for (int i = 0; i < 16; i++) {
        for (int j = 0; j < 3; j++) lin[i][j] = g_lin[LVL[p->c[i][j]]];
        lab[i] = lin2lab(lin[i][0], lin[i][1], lin[i][2]);
    }
}

/* 5-bit-per-channel histogram of a frame */
typedef struct { int n; int key[32768]; float w[32768]; Lab lab[32768]; float lin[32768][3]; } Hist;
static int g_ncol = 16;                              /* colours fitted by pal_fit (16, or 4 for MV6) */
static int hcount[32768];
static int g_npix = 256 * 192;                       /* pixels of the frame the histogram is built from */
static void hist_build(Hist *h, const uint8_t *rgb)
{
    memset(hcount, 0, sizeof hcount);
    for (int i = 0; i < g_npix; i++) hcount[((rgb[i * 3] >> 3) << 10) | ((rgb[i * 3 + 1] >> 3) << 5) | (rgb[i * 3 + 2] >> 3)]++;
    h->n = 0;
    for (int k = 0; k < 32768; k++) if (hcount[k]) {
        int i = h->n++;
        int r = ((k >> 10) << 3) | 4, g = (((k >> 5) & 31) << 3) | 4, b = ((k & 31) << 3) | 4;
        h->key[i] = k; h->w[i] = (float)hcount[k];
        h->lin[i][0] = g_lin[r]; h->lin[i][1] = g_lin[g]; h->lin[i][2] = g_lin[b];
        h->lab[i] = lin2lab(h->lin[i][0], h->lin[i][1], h->lin[i][2]);
    }
}

static double pal_error(const Pal *p, const Hist *h)
{
    Lab pl[16]; float pn[16][3]; pal_lab(p, pl, pn);
    double e = 0;
    for (int k = 0; k < h->n; k++) {
        float best = 1e9f;
        for (int i = 0; i < g_ncol; i++) { float d = ldist(h->lab[k], pl[i]); if (d < best) best = d; }
        e += (double)best * h->w[k];
    }
    return e;
}

static void snap_centre(const float lin[3], int out[3])
{   /* nearest 3-bit colour (Oklab) around the rounded value */
    float s[3];
    for (int j = 0; j < 3; j++) {
        float v = lin[j] < 0 ? 0 : lin[j] > 1 ? 1 : lin[j];
        s[j] = v <= 0.0031308f ? v * 12.92f : 1.055f * powf(v, 1 / 2.4f) - 0.055f;
    }
    Lab want = lin2lab(lin[0] < 0 ? 0 : lin[0] > 1 ? 1 : lin[0], lin[1] < 0 ? 0 : lin[1] > 1 ? 1 : lin[1], lin[2] < 0 ? 0 : lin[2] > 1 ? 1 : lin[2]);
    int c0[3] = { lv3(clamp255i(s[0] * 255)), lv3(clamp255i(s[1] * 255)), lv3(clamp255i(s[2] * 255)) };
    float best = 1e9f;
    for (int dr = -1; dr <= 1; dr++) for (int dg = -1; dg <= 1; dg++) for (int db = -1; db <= 1; db++) {
        int r = c0[0] + dr, g = c0[1] + dg, b = c0[2] + db;
        if (r < 0 || g < 0 || b < 0 || r > 7 || g > 7 || b > 7) continue;
        float d = ldist(want, lin2lab(g_lin[LVL[r]], g_lin[LVL[g]], g_lin[LVL[b]]));
        if (d < best) { best = d; out[0] = r; out[1] = g; out[2] = b; }
    }
}

static float g_palw = 0.55f;                         /* histogram weight exponent: <1 favours small coloured areas */

/* k-means (weighted) for 15 colours, black fixed; start from `seed` or farthest-first */
static void pal_fit(Pal *out, const Pal *seed, const Hist *h, int nfix)
{
    float cl[16][3];                                /* centres, linear RGB */
    Lab cb[16];
    float *w = malloc(sizeof(float) * h->n);
    for (int k = 0; k < h->n; k++) w[k] = powf(h->w[k], g_palw);
    int have;
    if (seed) { for (int i = 0; i < g_ncol; i++) for (int j = 0; j < 3; j++) cl[i][j] = g_lin[LVL[seed->c[i][j]]]; have = g_ncol; }
    else {
        cl[0][0] = cl[0][1] = cl[0][2] = 0; have = 1;
        cb[0] = lin2lab(0, 0, 0);
        if (nfix > 1) { cl[1][0] = cl[1][1] = cl[1][2] = 1; cb[1] = lin2lab(1, 1, 1); have = 2; }   /* white anchor (colour 1) */
        while (have < g_ncol) {
            double bestv = -1; int bk = 0;
            for (int k = 0; k < h->n; k++) {
                float md = 1e9f;
                for (int i = 0; i < have; i++) { float d = ldist(h->lab[k], cb[i]); if (d < md) md = d; }
                double v = (double)md * w[k];
                if (v > bestv) { bestv = v; bk = k; }
            }
            for (int j = 0; j < 3; j++) cl[have][j] = h->lin[bk][j];
            cb[have] = h->lab[bk]; have++;
        }
    }
    for (int it = 0; it < 8; it++) {
        for (int i = 0; i < g_ncol; i++) cb[i] = lin2lab(cl[i][0], cl[i][1], cl[i][2]);
        double sum[16][3] = {{0}}, cnt[16] = {0};
        double worst = -1; int wk = 0;
        for (int k = 0; k < h->n; k++) {
            int bi = 0; float bd = 1e9f;
            for (int i = 0; i < g_ncol; i++) { float d = ldist(h->lab[k], cb[i]); if (d < bd) { bd = d; bi = i; } }
            for (int j = 0; j < 3; j++) sum[bi][j] += (double)h->lin[k][j] * w[k];
            cnt[bi] += w[k];
            double ww = (double)bd * w[k]; if (ww > worst) { worst = ww; wk = k; }
        }
        for (int i = nfix; i < g_ncol; i++) {
            if (cnt[i] > 0) for (int j = 0; j < 3; j++) cl[i][j] = (float)(sum[i][j] / cnt[i]);
            else for (int j = 0; j < 3; j++) cl[i][j] = h->lin[wk][j];
        }
    }
    for (int j = 0; j < 3; j++) out->c[0][j] = 0;
    if (nfix > 1) for (int j = 0; j < 3; j++) out->c[1][j] = 7;
    for (int i = nfix; i < g_ncol; i++) snap_centre(cl[i], out->c[i]);
    for (int pass = 0; pass < 4; pass++) {          /* duplicates of another entry (or black) -> worst fitted colour */
        int fixed = 0;
        for (int i = nfix; i < g_ncol; i++) {
            int dup = 0;
            for (int j = 0; j < i; j++)
                if (out->c[j][0] == out->c[i][0] && out->c[j][1] == out->c[i][1] && out->c[j][2] == out->c[i][2]) dup = 1;
            if (!dup) continue;
            Lab pl[16]; float pn[16][3]; pal_lab(out, pl, pn);
            double worst = -1; int wk = -1;
            for (int k = 0; k < h->n; k++) {
                float bd = 1e9f;
                for (int j = 0; j < g_ncol; j++) if (j != i) { float d = ldist(h->lab[k], pl[j]); if (d < bd) bd = d; }
                double ww = (double)bd * w[k]; if (ww > worst) { worst = ww; wk = k; }
            }
            if (wk >= 0 && worst > 0) { snap_centre(h->lin[wk], out->c[i]); fixed = 1; }
        }
        if (!fixed) break;
    }
    free(w);
}

/* ---------- one frame: rgb24 256x192 -> pattern/colour tables ---------- */
static float erra[W + 3][3], errb[W + 3][3];
static float srclin[W * H * 3];

static void encode_frame(const uint8_t *rgb, const Pal *pal, int dither, uint8_t *pat, uint8_t *col)
{
    Lab pl[16]; float pn[16][3];
    pal_lab(pal, pl, pn);
    for (int i = 0; i < W * H * 3; i++) srclin[i] = g_lin[rgb[i]];
    float (*cur)[3] = erra, (*nxt)[3] = errb;
    memset(erra, 0, sizeof erra); memset(errb, 0, sizeof errb);
    const float ds = dither / 100.0f;
    for (int y = 0; y < H; y++) {
        memset(nxt, 0, sizeof erra);
        for (int tx = 0; tx < W / 8; tx++) {
            Lab pxl[8]; int cnt[16] = {0};
            for (int k = 0; k < 8; k++) {
                int x = tx * 8 + k; float v[3];
                for (int j = 0; j < 3; j++) { v[j] = srclin[(y * W + x) * 3 + j] + cur[x + 1][j]; v[j] = v[j] < 0 ? 0 : v[j] > 1 ? 1 : v[j]; }
                pxl[k] = lin2lab(v[0], v[1], v[2]);
                float bd = 1e9f; int bi = 0;
                for (int i = 0; i < 16; i++) { float d = ldist(pxl[k], pl[i]); if (d < bd) { bd = d; bi = i; } }
                cnt[bi]++;
            }
            int cand[5], nc = 0;
            for (int t = 0; t < 4; t++) {
                int bi = -1;
                for (int i = 0; i < 16; i++) if (cnt[i] > 0 && (bi < 0 || cnt[i] > cnt[bi])) bi = i;
                if (bi < 0) break;
                cand[nc++] = bi; cnt[bi] = 0;
            }
            if (nc < 2) {
                Lab m = {0, 0, 0};
                for (int k = 0; k < 8; k++) { m.L += pxl[k].L / 8; m.a += pxl[k].a / 8; m.b += pxl[k].b / 8; }
                float bd = 1e9f; int bi = 0;
                for (int i = 0; i < 16; i++) if (i != cand[0]) { float d = ldist(m, pl[i]); if (d < bd) { bd = d; bi = i; } }
                cand[nc++] = bi;
            }
            int bc1 = cand[0], bc2 = cand[1]; float bcost = -1;
            for (int a = 0; a < nc; a++) for (int b = a + 1; b < nc; b++) {
                float cost = 0;
                for (int k = 0; k < 8; k++) {
                    float d1 = ldist(pxl[k], pl[cand[a]]), d2 = ldist(pxl[k], pl[cand[b]]);
                    cost += d1 < d2 ? d1 : d2;
                }
                if (bcost < 0 || cost < bcost) { bcost = cost; bc1 = cand[a]; bc2 = cand[b]; }
            }
            int fg = bc1 > bc2 ? bc1 : bc2, bg = bc1 > bc2 ? bc2 : bc1;
            int bits = 0;
            for (int k = 0; k < 8; k++) {
                int x = tx * 8 + k; float v[3];
                for (int j = 0; j < 3; j++) { v[j] = srclin[(y * W + x) * 3 + j] + cur[x + 1][j]; v[j] = v[j] < 0 ? 0 : v[j] > 1 ? 1 : v[j]; }
                Lab q = lin2lab(v[0], v[1], v[2]);
                int useg = ldist(q, pl[fg]) < ldist(q, pl[bg]), c = useg ? fg : bg;
                if (useg) bits |= 0x80 >> k;
                for (int j = 0; j < 3; j++) {
                    float e = (v[j] - pn[c][j]) * ds;
                    e = e < -0.35f ? -0.35f : e > 0.35f ? 0.35f : e;
                    cur[x + 2][j] += e * (7.0f / 16);
                    nxt[x][j]     += e * (3.0f / 16);
                    nxt[x + 1][j] += e * (5.0f / 16);
                    nxt[x + 2][j] += e * (1.0f / 16);
                }
            }
            if (bits == 0xFF) { bits = 0; bg = fg; }
            else if (bits == 0) fg = bg;
            int t = (y >> 3) * 32 + tx;
            pat[t * 8 + (y & 7)] = (uint8_t)bits;
            col[t * 8 + (y & 7)] = (uint8_t)((fg << 4) | bg);
        }
        float (*t)[3] = cur; cur = nxt; nxt = t;
    }
}

/* MV5 (SCREEN 5): every pixel any of the 16 palette colours, 4 bits per pixel (even x = high nibble), 128 bytes a line */
static void encode_frame5(const uint8_t *rgb, const Pal *pal, int dither, uint8_t *out)
{
    Lab pl[16]; float pn[16][3];
    pal_lab(pal, pl, pn);
    for (int i = 0; i < W * H * 3; i++) srclin[i] = g_lin[rgb[i]];
    float (*cur)[3] = erra, (*nxt)[3] = errb;
    memset(erra, 0, sizeof erra); memset(errb, 0, sizeof errb);
    const float ds = dither / 100.0f;
    for (int y = 0; y < H; y++) {
        memset(nxt, 0, sizeof erra);
        for (int x = 0; x < W; x++) {
            float v[3];
            for (int j = 0; j < 3; j++) { v[j] = srclin[(y * W + x) * 3 + j] + cur[x + 1][j]; v[j] = v[j] < 0 ? 0 : v[j] > 1 ? 1 : v[j]; }
            Lab q = lin2lab(v[0], v[1], v[2]);
            int c = 0; float bd = 1e9f;
            for (int i = 0; i < 16; i++) { float d = ldist(q, pl[i]); if (d < bd) { bd = d; c = i; } }
            if (x & 1) out[y * 128 + (x >> 1)] |= (uint8_t)c; else out[y * 128 + (x >> 1)] = (uint8_t)(c << 4);
            for (int j = 0; j < 3; j++) {
                float e = (v[j] - pn[c][j]) * ds;
                e = e < -0.35f ? -0.35f : e > 0.35f ? 0.35f : e;
                cur[x + 2][j] += e * (7.0f / 16);
                nxt[x][j]     += e * (3.0f / 16);
                nxt[x + 1][j] += e * (5.0f / 16);
                nxt[x + 2][j] += e * (1.0f / 16);
            }
        }
        float (*t)[3] = cur; cur = nxt; nxt = t;
    }
}


/* MV5 / MV6 / MV7: w x 192 dots, the nearest of g_ncol palette colours, Floyd-Steinberg in linear light; bits = 4 (two dots per byte) or 2 (four dots per byte) */
static float erraw[1024 + 3][3], errbw[1024 + 3][3];
static void encode_bits(const uint8_t *rgb, int w, const Pal *pal, int dither, uint8_t *out, int bits)
{
    Lab pl[16]; float pn[16][3];
    pal_lab(pal, pl, pn);
    float (*cur)[3] = erraw, (*nxt)[3] = errbw;
    memset(erraw, 0, sizeof erraw); memset(errbw, 0, sizeof errbw);
    const float ds = dither / 100.0f;
    int bpl = w * bits / 8;
    memset(out, 0, (size_t)bpl * H);
    for (int y = 0; y < H; y++) {
        memset(nxt, 0, sizeof erraw);
        for (int x = 0; x < w; x++) {
            float v[3];
            for (int j = 0; j < 3; j++) { v[j] = g_lin[rgb[(y * w + x) * 3 + j]] + cur[x + 1][j]; v[j] = v[j] < 0 ? 0 : v[j] > 1 ? 1 : v[j]; }
            Lab q = lin2lab(v[0], v[1], v[2]);
            int c = 0; float bd = 1e9f;
            for (int i = 0; i < g_ncol; i++) { float d = ldist(q, pl[i]); if (d < bd) { bd = d; c = i; } }
            if (bits == 4) { if (x & 1) out[y * bpl + (x >> 1)] |= (uint8_t)c; else out[y * bpl + (x >> 1)] = (uint8_t)(c << 4); }
            else out[y * bpl + (x >> 2)] |= (uint8_t)(c << (6 - 2 * (x & 3)));
            for (int j = 0; j < 3; j++) {
                float e = (v[j] - pn[c][j]) * ds;
                e = e < -0.35f ? -0.35f : e > 0.35f ? 0.35f : e;
                cur[x + 2][j] += e * (7.0f / 16);
                nxt[x][j]     += e * (3.0f / 16);
                nxt[x + 1][j] += e * (5.0f / 16);
                nxt[x + 2][j] += e * (1.0f / 16);
            }
        }
        float (*t)[3] = cur; cur = nxt; nxt = t;
    }
}

/* ---------- MV8 / MVC: picture encoders (one byte per dot, 256 x 192) ---------- */
static const int LV3B[4] = {0, 2, 4, 7};          /* 2-bit blue of SCREEN 8 as 3-bit levels */

static inline float srgb2lin(float v) { return v <= 0.04045f ? v / 12.92f : powf((v + 0.055f) / 1.055f, 2.4f); }
static inline float lin2srgb(float v) { v = v < 0 ? 0 : v > 1 ? 1 : v; return v <= 0.0031308f ? v * 12.92f : 1.055f * powf(v, 1 / 2.4f) - 0.055f; }

/* SCREEN 8: nearest GGGRRRBB colour, Floyd-Steinberg in linear light (strength dither/100) */
static void encode_mv8(const uint8_t *rgb, int dither, uint8_t *out)
{
    static float err[2][W + 2][3];
    memset(err, 0, sizeof err);
    float k = dither / 100.0f;
    static float lv[3][8];
    static int init = 0;
    if (!init) {
        for (int i = 0; i < 8; i++) { lv[0][i] = srgb2lin(i / 7.0f); lv[1][i] = lv[0][i]; }
        for (int i = 0; i < 4; i++) lv[2][i] = srgb2lin(LV3B[i] / 7.0f);
        init = 1;
    }
    for (int y = 0; y < H; y++) {
        int cur = y & 1, nxt = cur ^ 1;
        memset(err[nxt], 0, sizeof err[nxt]);
        for (int x = 0; x < W; x++) {
            const uint8_t *p = rgb + (y * W + x) * 3;
            float t[3], q[3]; int idx[3];
            for (int c = 0; c < 3; c++) t[c] = g_lin[p[c]] + err[cur][x + 1][c];
            for (int c = 0; c < 3; c++) {
                int n = c == 2 ? 4 : 8;
                float s = lin2srgb(t[c]); int best = 0; float bd = 1e9f;
                for (int i = 0; i < n; i++) {      /* nearest level in the display (sRGB) domain */
                    float l = c == 2 ? LV3B[i] / 7.0f : i / 7.0f;
                    float d = (s - l) * (s - l);
                    if (d < bd) { bd = d; best = i; }
                }
                idx[c] = best; q[c] = lv[c][best];
            }
            out[y * W + x] = (uint8_t)((idx[1] << 5) | (idx[0] << 2) | idx[2]);
            for (int c = 0; c < 3; c++) {
                float e = (t[c] - q[c]) * k;
                if (e > 0.5f) e = 0.5f; if (e < -0.5f) e = -0.5f;
                err[cur][x + 2][c] += e * 7 / 16;
                err[nxt][x][c] += e * 3 / 16;
                err[nxt][x + 1][c] += e * 5 / 16;
                err[nxt][x + 2][c] += e * 1 / 16;
            }
        }
    }
}

/* SCREEN 12: per group of 4 dots J, K from the (error carrying) mean colour differences, then the best Y per dot; error diffusion in 5-bit sRGB units */
static void encode_mvc(const uint8_t *rgb, int dither, uint8_t *out, int ymode4)
{
    static float err[2][W + 2][3];
    memset(err, 0, sizeof err);
    float kd = dither / 100.0f;
    for (int y = 0; y < H; y++) {
        int cur = y & 1, nxt = cur ^ 1;
        memset(err[nxt], 0, sizeof err[nxt]);
        for (int g = 0; g < W; g += 4) {
            float t[4][3], e0[4][3]; float sj = 0, sk = 0;
            for (int i = 0; i < 4; i++) {
                const uint8_t *p = rgb + (y * W + g + i) * 3;
                for (int c = 0; c < 3; c++) {
                    e0[i][c] = err[cur][g + i + 1][c];
                    t[i][c] = p[c] * 31.0f / 255.0f + e0[i][c];
                    if (t[i][c] < 0) t[i][c] = 0; if (t[i][c] > 31) t[i][c] = 31;
                }
                float yy = t[i][2] / 2 + t[i][0] / 4 + t[i][1] / 8;
                sj += t[i][0] - yy; sk += t[i][1] - yy;
            }
            int J = (int)floorf(sj / 4 + 0.5f), K = (int)floorf(sk / 4 + 0.5f);
            if (J < -32) J = -32; if (J > 31) J = 31;
            if (K < -32) K = -32; if (K > 31) K = 31;
            for (int i = 0; i < 4; i++) {
                /* pick Y (0..31) whose decoded colour is nearest to the target (weights ~ perceptual) */
                float t0[3];                         /* the target now: the errors that came in from the dots left of it in this group count too */
                for (int c = 0; c < 3; c++) {
                    t0[c] = t[i][c] + (err[cur][g + i + 1][c] - e0[i][c]);
                    if (t0[c] < 0) t0[c] = 0; if (t0[c] > 31) t0[c] = 31;
                }
                int bestY = 0; float bd = 1e9f, br = 0, bg = 0, bb = 0;
                for (int Y = 0; Y < 32; Y += ymode4 ? 2 : 1) {
                    float r = Y + J, gg = Y + K, b = (5 * Y - 2 * J - K) / 4.0f;
                    if (r < 0) r = 0; if (r > 31) r = 31;
                    if (gg < 0) gg = 0; if (gg > 31) gg = 31;
                    if (b < 0) b = 0; if (b > 31) b = 31;
                    float d = 0.30f * (r - t0[0]) * (r - t0[0]) + 0.59f * (gg - t0[1]) * (gg - t0[1]) + 0.11f * (b - t0[2]) * (b - t0[2]);
                    if (d < bd) { bd = d; bestY = Y; br = r; bg = gg; bb = b; }
                }
                uint8_t byte = ymode4 ? (uint8_t)((bestY >> 1) << 4) : (uint8_t)(bestY << 3);   /* MVA / MVB: YYYY A JKx with A = 0 */
                if (i == 0) byte |= K & 7;
                else if (i == 1) byte |= (K >> 3) & 7;
                else if (i == 2) byte |= J & 7;
                else byte |= (J >> 3) & 7;
                out[y * W + g + i] = byte;
                float rec[3] = {br, bg, bb};
                int x = g + i;
                for (int c = 0; c < 3; c++) {
                    float e = (t0[c] - rec[c]) * kd;
                    if (e > 8) e = 8; if (e < -8) e = -8;
                    err[cur][x + 2][c] += e * 7 / 16;
                    err[nxt][x][c] += e * 3 / 16;
                    err[nxt][x + 1][c] += e * 5 / 16;
                    err[nxt][x + 2][c] += e * 1 / 16;
                }
            }
        }
    }
}


/* ---------- ffmpeg ---------- */
static char g_ffmpeg[1024] = "ffmpeg";

static void find_ffmpeg(const char *argv0)
{
#ifdef _WIN32
    char path[MAX_PATH];
    DWORD n = GetModuleFileNameA(NULL, path, MAX_PATH);
    if (n > 0 && n < MAX_PATH) {
        char *s = strrchr(path, '\\');
        if (s) { strcpy(s + 1, "ffmpeg.exe"); FILE *f = fopen(path, "rb"); if (f) { fclose(f); snprintf(g_ffmpeg, sizeof g_ffmpeg, "%s", path); } }
    }
#else
    (void)argv0;
#endif
}

static FILE *run_cmd(const char *cmd, const char *mode)
{
#ifdef _WIN32
    char buf[4096];
    snprintf(buf, sizeof buf, "\"%s\"", cmd);          /* cmd.exe strips the outer pair of quotes */
    return POPEN(buf, mode);
#else
    return POPEN(cmd, mode);
#endif
}

static double probe_duration(const char *in)
{
    char cmd[4096];
#ifdef _WIN32
    snprintf(cmd, sizeof cmd, "\"%s\" -hide_banner -i \"%s\" 2>&1", g_ffmpeg, in);
#else
    snprintf(cmd, sizeof cmd, "\"%s\" -hide_banner -i \"%s\" 2>&1", g_ffmpeg, in);
#endif
    FILE *p = run_cmd(cmd, "r");
    if (!p) return 0;
    char line[1024]; double d = 0;
    while (fgets(line, sizeof line, p)) {
        char *s = strstr(line, "Duration:");
        if (s) { int h, m; double sec; if (sscanf(s + 9, " %d:%d:%lf", &h, &m, &sec) == 3) d = h * 3600.0 + m * 60.0 + sec; }
    }
    PCLOSE(p);
    return d;
}

static void usage(void)
{
    fprintf(stderr,
        "X86MVCONV " VERSION "  video -> MV2 / MV5 / MV6 / MV7 / MV8 / MVA / MVB / MVC (X86MV, MP3 sound)\n"
        "usage: X86MVCONV movie.mp4 [-o out.MV2] [options]\n"
        "  -fmt 2|5|6|7|8|A|B|C       MV2 (SCREEN 2, default), MV5 (SCREEN 5, 16 colours), MV6 (SCREEN 6, 512 dots, 4 colours),\n"
        "                             MV7 (SCREEN 7, 512 dots, 16 colours), MV8 (SCREEN 8, 256 colours)\n"
        "                             MVA / MVB (SCREEN 10 / 11, YJK, A = 10, B = 11) or MVC (SCREEN 12, YJK 19268 colours; C = 12)\n"
        "  -fps 15|7.5|5|3.75         frame rate (MV5 / MV6 default 7.5, the others 5; MV2 is always 15)\n"
        "  -aspect crop|fit|stretch   how a 16:9 picture goes into 256x192 (default crop)\n"
        "  -dither 0..100             error diffusion strength (default 75)\n"
        "  -ss sec  -t sec            start time and length to convert\n"
        "  -nosound                   no MP3 (smaller file)\n"
        "  -ffmpeg path               ffmpeg program (default: ffmpeg.exe next to X86MVCONV, then PATH)\n"
        "  -q                         no progress line\n"
        "  (X86MVCONV.EXE is the window; this program, X86MVCONV_CMD.EXE, is the same converter for the command line)\n"
        "An input ending in .MV2 is converted to NAME.MVA sound instead (old X86MVCONV):\n"
        "  X86MVCONV file.MV2 [-pal] [-o out.mva] [-g gain_dB] [-nocomp]\n");
}

static void put32(uint8_t *p, uint32_t v) { for (int i = 0; i < 4; i++) p[i] = (v >> (8 * i)) & 255; }

int main(int argc, char **argv)
{
    const char *in = NULL, *out = NULL, *aspect = "crop";
    int dither = 75, nosound = 0, quiet = 0, fmt = 2, kk = 0, fpsgiven = 0;
    double ss = -1, tt = -1;
#ifdef _WIN32
    atexit(wait_key);
#endif
    if (argc >= 2) {                                  /* legacy sound mode */
        const char *a = argv[1]; size_t n = strlen(a);
        if (n > 4 && a[0] != '-' && (!strcmp(a + n - 4, ".MV2") || !strcmp(a + n - 4, ".mv2") || !strcmp(a + n - 4, ".Mv2")))
            return mva_main(argc, argv);
    }
    colour_init();
    if (getenv("MVPALW")) g_palw = (float)atof(getenv("MVPALW"));
    find_ffmpeg(argv[0]);
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-o") && i + 1 < argc) out = argv[++i];
        else if (!strcmp(argv[i], "-aspect") && i + 1 < argc) aspect = argv[++i];
        else if (!strcmp(argv[i], "-dither") && i + 1 < argc) dither = atoi(argv[++i]);
        else if (!strcmp(argv[i], "-ss") && i + 1 < argc) ss = atof(argv[++i]);
        else if (!strcmp(argv[i], "-t") && i + 1 < argc) tt = atof(argv[++i]);
        else if (!strcmp(argv[i], "-nosound")) nosound = 1;
        else if (!strcmp(argv[i], "-fmt") && i + 1 < argc) {
            const char *f = argv[++i];
            fmt = !strcmp(f, "2") ? 2 : !strcmp(f, "5") ? 5 : !strcmp(f, "6") ? 6 : !strcmp(f, "7") ? 7 : !strcmp(f, "8") ? 8 :
                  (!strcmp(f, "A") || !strcmp(f, "a") || !strcmp(f, "10")) ? 10 : (!strcmp(f, "B") || !strcmp(f, "b") || !strcmp(f, "11")) ? 11 :
                  (!strcmp(f, "C") || !strcmp(f, "c") || !strcmp(f, "12")) ? 12 : 0;
        }
        else if (!strcmp(argv[i], "-fps") && i + 1 < argc) { double f = atof(argv[++i]); kk = f > 14 ? 1 : f > 7 ? 2 : f > 4.5 ? 3 : f > 3.5 ? 4 : 0; fpsgiven = 1; }
        else if (!strcmp(argv[i], "-q")) quiet = 1;
        else if (!strcmp(argv[i], "-nowait")) { /* started by the X86MVCONV window: no "press Enter" at the end */
#ifdef _WIN32
            g_nowait = 1;
#endif
        }
        else if (!strcmp(argv[i], "-ffmpeg") && i + 1 < argc) snprintf(g_ffmpeg, sizeof g_ffmpeg, "%s", argv[++i]);
        else if (argv[i][0] != '-') in = argv[i];
        else { fprintf(stderr, "unknown option %s\n", argv[i]); usage(); return 2; }
    }
    if (!in) { usage(); return 2; }
    if (fmt == 0) { fprintf(stderr, "-fmt must be 2, 5, 6, 7, 8, A (10), B (11) or C (12)\n"); return 2; }
    if (fpsgiven && kk == 0) { fprintf(stderr, "-fps must be 15, 7.5, 5 or 3.75\n"); return 2; }
    if (fmt == 2) { if (kk > 1) { fprintf(stderr, "MV2 is always 15 fps\n"); return 2; } kk = 1; }
    else if (kk == 0) kk = (fmt == 5 || fmt == 6) ? 2 : 3;   /* MV5 / MV6 default 7.5 fps, the others 5 fps */
    const int wide = fmt == 6 || fmt == 7;             /* 512 dots */
    const int pal16 = fmt == 5 || fmt == 6 || fmt == 7;  /* the palette formats */
    const int big = fmt >= 7;                          /* MV7, MV8, MVA, MVB, MVC: 49152 byte pictures, 54272 byte frames */
    int nfix = pal16 ? 2 : 1;
    const int ww = wide ? 512 : 256;
    g_ncol = fmt == 6 ? 4 : 16;
    g_npix = ww * 192;
    const int vidsz = big ? 49152 : (fmt == 5 || fmt == 6) ? 24576 : 12288;
    const int palofs = big ? 0xC000 : (fmt == 5 || fmt == 6) ? 0x6000 : 0x3000;
    const int sndofs = big ? 0xC200 : (fmt == 5 || fmt == 6) ? 0x6200 : 0x3200;
    const int frmsz  = big ? 0xD400 : (fmt == 5 || fmt == 6) ? 0x7400 : 0x4000;
    const char fmtch = fmt == 2 ? '2' : fmt == 5 ? '5' : fmt == 6 ? '6' : fmt == 7 ? '7' : fmt == 8 ? '8' : fmt == 10 ? 'A' : fmt == 11 ? 'B' : 'C';
    if (dither < 0) dither = 0;
    if (dither > 100) dither = 100;
    const char *vf;
    char vfb[256];
    /* 512 dot formats: the dots are half as wide as tall, so the picture is scaled to 512x192 as a 4:3 image would be */
    if (!strcmp(aspect, "crop")) { snprintf(vfb, sizeof vfb, "scale=%d:192:flags=lanczos:force_original_aspect_ratio=increase,crop=%d:192", ww, ww); vf = vfb; }
    else if (!strcmp(aspect, "fit")) { snprintf(vfb, sizeof vfb, "scale=%d:192:flags=lanczos:force_original_aspect_ratio=decrease,pad=%d:192:(ow-iw)/2:(oh-ih)/2:black", ww, ww); vf = vfb; }
    else if (!strcmp(aspect, "stretch")) { snprintf(vfb, sizeof vfb, "scale=%d:192:flags=lanczos", ww); vf = vfb; }
    else { fprintf(stderr, "-aspect must be crop, fit or stretch\n"); return 2; }

    char outname[1024];
    if (!out) {
        snprintf(outname, sizeof outname, "%s", in);
        char *dot = strrchr(outname, '.'), *s1 = strrchr(outname, '/'), *s2 = strrchr(outname, '\\');
        if (!dot || (s1 && dot < s1) || (s2 && dot < s2)) dot = outname + strlen(outname);
        if ((size_t)(dot - outname) + 5 > sizeof outname) return 1;
        { char ex[5] = { '.', 'M', 'V', fmtch, 0 }; strcpy(dot, ex); }
        out = outname;
    }
    char tmpmp3[1100]; snprintf(tmpmp3, sizeof tmpmp3, "%s.tmp.mp3", out);

    char trim[128] = "";
    if (ss >= 0) snprintf(trim + strlen(trim), sizeof trim - strlen(trim), " -ss %.3f", ss);
    if (tt >= 0) snprintf(trim + strlen(trim), sizeof trim - strlen(trim), " -t %.3f", tt);

    double dur = probe_duration(in);
    if (dur <= 0 && !quiet) fprintf(stderr, "(cannot read the length; is ffmpeg available? tried \"%s\")\n", g_ffmpeg);
    double clip = dur;
    if (ss > 0 && clip > 0) clip -= ss;
    if (tt >= 0 && (clip <= 0 || tt < clip)) clip = tt;
    long est = clip > 0 ? (long)(clip * FPS) : 0;

    /* sound first: ffmpeg writes a 128 kbps mono MP3 */
    uint8_t *mp3 = NULL; size_t mp3len = 0;
    if (!nosound) {
        char cmd[4096];
        snprintf(cmd, sizeof cmd, "\"%s\" -v error -y%s -i \"%s\" -vn -ac 1 -ar 44100 -c:a libmp3lame -b:a 128k -write_xing 0 -id3v2_version 0 -f mp3 \"%s\" 2>&1",
                 g_ffmpeg, trim, in, tmpmp3);
        FILE *p = run_cmd(cmd, "r"); if (p) { char tmp[256]; while (fgets(tmp, sizeof tmp, p)) {} PCLOSE(p); }
        FILE *f = fopen(tmpmp3, "rb");
        if (f) {
            fseek(f, 0, SEEK_END); long n = ftell(f); fseek(f, 0, SEEK_SET);
            if (n > 0) {
                size_t pad = ((size_t)n + 31) & ~(size_t)31;
                mp3 = calloc(pad + 32, 1);
                if (mp3 && fread(mp3, 1, n, f) == (size_t)n) mp3len = pad; else { free(mp3); mp3 = NULL; }
            }
            fclose(f); remove(tmpmp3);
        }
        if (!mp3len && !quiet) fprintf(stderr, "no sound in this file (MV2 will have no sound)\n");
    }

    /* video: raw rgb24 frames at 15 fps */
    char cmd[4096];
    snprintf(cmd, sizeof cmd, "\"%s\" -v error%s -i \"%s\" -an -vf \"%s,fps=%d/%d\" -f rawvideo -pix_fmt rgb24 -", g_ffmpeg, trim, in, vf, FPS, kk);
    FILE *vp = run_cmd(cmd, RDMODE);
    if (!vp) { fprintf(stderr, "cannot start ffmpeg\n"); return 1; }
    FILE *fo = fopen(out, "wb");
    if (!fo) { fprintf(stderr, "cannot write %s\n", out); PCLOSE(vp); return 1; }
    uint8_t hdr[HDR]; memset(hdr, 0, sizeof hdr);
    fwrite(hdr, 1, HDR, fo);                              /* placeholder, rewritten at the end */

    uint8_t *rgb = malloc((size_t)ww * H * 3), *fr = malloc(frmsz), *keep = malloc(vidsz);
    Pal cur; int have_pal = 0, haskeep = 0;
    long nfr = 0; size_t mpos = 0; double bpf = 128000.0 / 8 / FPS;     /* sound bytes per 1/15 s */
    int got = 1;
    clock_t t0 = clock();
    if (est) est = (est + kk - 1) / kk;
    for (;;) {
        if (got) {
            size_t n = fread(rgb, 1, (size_t)ww * H * 3, vp);
            if (n != (size_t)ww * H * 3) got = 0;
        }
        if (!got) {                                       /* video ended: go on only while sound is left */
            if (mpos >= mp3len || nfr == 0) break;
        }
        memset(fr, 0x55, frmsz);
        if (got && (fmt == 8 || fmt >= 10)) {              /* MV8 / MVA / MVB / MVC: no palette */
            if (fmt == 8) encode_mv8(rgb, dither, fr); else encode_mvc(rgb, dither, fr, fmt != 12);
            memcpy(keep, fr, vidsz); haskeep = 1;
        } else if (got) {
            static Hist hist;
            hist_build(&hist, rgb);
            if (!have_pal) { pal_fit(&cur, NULL, &hist, nfix); have_pal = 1; }
            else {                                        /* keep the palette until a new one is clearly better */
                Pal cand; pal_fit(&cand, &cur, &hist, nfix);
                double eo = pal_error(&cur, &hist), en = pal_error(&cand, &hist);
                if (en * 100 < eo * 85) cur = cand;
            }
            if (fmt == 5) encode_frame5(rgb, &cur, dither, fr);
            else if (fmt == 6) encode_bits(rgb, 512, &cur, dither, fr, 2);
            else if (fmt == 7) encode_bits(rgb, 512, &cur, dither, fr, 4);
            else encode_frame(rgb, &cur, dither, fr, fr + 0x1800);
            memcpy(keep, fr, vidsz); haskeep = 1;
        } else if (haskeep) memcpy(fr, keep, vidsz);       /* the sound tail repeats the last picture */
        if (fmt == 8 || fmt >= 10) {
            memset(fr + palofs, 0, 32);
        } else if (pal16) {                             /* 16 palette entries, R<<4|B, G */
            for (int i = 0; i < 16; i++) {
                fr[palofs + i * 2] = (uint8_t)((cur.c[i][0] << 4) | cur.c[i][2]);
                fr[palofs + i * 2 + 1] = (uint8_t)cur.c[i][1];
            }
            memset(fr + palofs + 32, 0, 480);
        } else {
            for (int i = 1; i < 16; i++) {
                fr[0x3000 + (i - 1) * 2] = (uint8_t)((cur.c[i][0] << 4) | cur.c[i][2]);
                fr[0x3000 + (i - 1) * 2 + 1] = (uint8_t)cur.c[i][1];
            }
            fr[0x301E] = fr[0x301F] = 0x55;
            memset(fr + 0x3020, 0, 10); fr[0x3029] = 15;
        }
        /* sound piece of this frame = 1/15 s units [nfr*kk, (nfr+1)*kk) */
        size_t a = (size_t)(nfr * kk * bpf + 16) / 32 * 32, b = (size_t)((nfr + 1) * kk * bpf + 16) / 32 * 32;
        if (a > mp3len) a = mp3len;
        if (b > mp3len) b = mp3len;
        size_t len = b - a;
        if (len > (size_t)(frmsz - sndofs - 1) / 32 * 32 || len / 32 > 255) { fprintf(stderr, "sound piece too long (%zu)\n", len); return 1; }
        fr[sndofs] = (uint8_t)(len / 32);
        if (len) memcpy(fr + sndofs + 1, mp3 + a, len);
        mpos = b;
        fwrite(fr, 1, frmsz, fo);
        nfr++;
        if (!quiet && (nfr % 15 == 0)) {
            double el = (double)(clock() - t0) / CLOCKS_PER_SEC;
            fprintf(stderr, "\r%ld / %ld frames  (%.1f fps)   ", nfr, est ? est : nfr, el > 0 ? nfr / el : 0.0);
        }
    }
    PCLOSE(vp);
    if (!quiet) fprintf(stderr, "\r%ld frames done                              \n", nfr);

    /* header */
    memcpy(hdr, "MMCSD_MV", 8);
    memcpy(hdr + 0x10, "v2.00", 5); hdr[0x11] = (uint8_t)fmtch;
    hdr[0x20] = (uint8_t)(kk > 1 ? kk : 0);         /* frame length in 1/15 s (0 = 1) */
    put32(hdr + 0x18, (uint32_t)nfr);
    const char *base = in;
    { const char *s1 = strrchr(in, '/'), *s2 = strrchr(in, '\\'); if (s1 && s1 + 1 > base) base = s1 + 1; if (s2 && s2 + 1 > base) base = s2 + 1; }
    char js[1500], src[600]; int k = 0;
    for (const char *s = base; *s && k < 590; s++) { if (*s == '"' || *s == '\\') src[k++] = '_'; else src[k++] = *s; }
    src[k] = 0;
    time_t now = time(NULL); struct tm *tm = gmtime(&now); char ds[40] = "";
    if (tm) strftime(ds, sizeof ds, "%Y-%m-%dT%H:%M:%SZ", tm);
    snprintf(js, sizeof js,
        "{\"encoder\":\"X86MVCONV " VERSION "\",\"format\":\"MV%c\",\"k\":%d,\"source\":\"%s\",\"date\":\"%s\",\"duration_sec\":%.3f,\"play_time\":\"%02d:%05.2f\",\"total_frames\":%ld,"
        "\"settings\":{\"quantizer\":\"kmeans\",\"dither\":\"fs\",\"dither_strength\":%d,\"anchors\":%d,\"anchor_colors\":\"%s\",\"extra_colors\":%d,\"aspect\":\"%s\",\"metric\":\"oklab\",\"nv\":false}}",
        fmtch, kk, src, ds, (double)nfr * kk / FPS, (int)((nfr * kk / FPS) / 60), fmod((double)nfr * kk / FPS, 60.0), nfr, dither, big ? 0 : nfix, big ? "" : nfix > 1 ? "K_W" : "K", big ? 0 : 16 - nfix, aspect);
    memcpy(hdr + 0x100, js, strlen(js));
    fseek(fo, 0, SEEK_SET); fwrite(hdr, 1, HDR, fo); fclose(fo);
    if (!quiet) fprintf(stderr, "wrote %s: MV%c %ld frames, %.1f s, %.1f MB\n", out, fmtch, nfr, (double)nfr * kk / FPS, ((double)nfr * frmsz + HDR) / 1048576.0);
    free(rgb); free(fr); free(mp3);
    return nfr > 0 ? 0 : 1;
}
