/* X86MVCONV GUI (V1.3.0): a Windows window in front of the converter (X86MVCONV_CMD.EXE next to it).
   The window collects the settings, starts X86MVCONV_CMD.EXE with the same options as on the command line, reads its progress and shows it.
   build: see build.txt */
#define _WIN32_IE 0x0600
#include <windows.h>
#include <commctrl.h>
#include <commdlg.h>
#include <shellapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

#define GVERSION L"V1.3.0"
enum {
    ID_IN = 100, ID_INB, ID_OUT, ID_OUTB, ID_FMT, ID_FPS, ID_ASP, ID_DITH, ID_DITHS, ID_SS, ID_TT, ID_NOSND,
    ID_FF, ID_FFB, ID_GO, ID_STOP, ID_OPEN, ID_PROG, ID_PTXT, ID_LOG, ID_NOTE, ID_FFST
};
#define WM_CHUNK (WM_APP + 1)
#define WM_DONE  (WM_APP + 2)

static HWND g_wnd, g_in, g_out, g_fmt, g_fps, g_asp, g_dith, g_ss, g_tt, g_nosnd, g_ff, g_go, g_stop, g_open, g_prog, g_ptxt, g_log, g_note, g_ffst;
static HFONT g_font, g_fontb;
static int g_outauto = 1, g_busy = 0, g_setting = 0;
static HANDLE g_proc, g_job;
static wchar_t g_exedir[MAX_PATH], g_core[MAX_PATH];

static const struct { const wchar_t *name, *arg, *note; int k; } FMTS[] = {
    { L"MV2  — SCREEN 2  (256×192, 15프레임/초)",          L"2", L"MSX2 이상 모든 기종에서 재생됩니다. 줄마다 2색, 프레임마다 팔레트 15색.", 1 },
    { L"MV5  — SCREEN 5  (256×192, 16색)",                 L"5", L"MSX2 이상(VRAM 64KB 가능). 점마다 16색, 기본 7.5프레임/초.", 2 },
    { L"MV6  — SCREEN 6  (512×192, 4색)",                  L"6", L"MSX2 이상(VRAM 64KB 가능). 가로가 넓은 4색 화면, 기본 7.5프레임/초.", 2 },
    { L"MV7  — SCREEN 7  (512×192, 16색)",                 L"7", L"VRAM 128KB 필요(turbo R, 128KB MSX2). 기본 5프레임/초.", 3 },
    { L"MV8  — SCREEN 8  (256×192, 256색 고정)",           L"8", L"VRAM 128KB 필요. 기본 5프레임/초.", 3 },
    { L"MVA  — SCREEN 10 (YJK, 12499색)",                  L"A", L"V9958 이상 필요(FS-A1WX, turbo R). 기본 5프레임/초.", 3 },
    { L"MVB  — SCREEN 11 (YJK, 12499색)",                  L"B", L"V9958 이상 필요. 기본 5프레임/초.", 3 },
    { L"MVC  — SCREEN 12 (YJK, 19268색)",                  L"C", L"V9958 이상 필요. 색이 가장 풍부합니다. 기본 5프레임/초.", 3 },
};
#define NFMT 8
static const wchar_t *FPSL[] = { L"자동 (형식 기본값)", L"15", L"7.5", L"5", L"3.75" };
static const wchar_t *ASPN[] = { L"crop", L"fit", L"stretch" };
static const wchar_t *ASPL[] = { L"꽉 채움 (좌우가 잘림)", L"전체가 보이게 (위아래 검은 띠)", L"화면에 늘려 맞춤" };

static HWND mk(const wchar_t *cls, const wchar_t *txt, DWORD st, int x, int y, int w, int h, int id, DWORD ex)
{
    HWND c = CreateWindowExW(ex, cls, txt, WS_CHILD | WS_VISIBLE | st, x, y, w, h, g_wnd, (HMENU)(INT_PTR)id, GetModuleHandleW(NULL), NULL);
    SendMessageW(c, WM_SETFONT, (WPARAM)g_font, TRUE);
    return c;
}
static HWND lab(const wchar_t *t, int x, int y, int w) { return mk(L"STATIC", t, SS_LEFT, x, y + 3, w, 18, -1, 0); }

static void gtw(HWND h, wchar_t *b, int n) { GetWindowTextW(h, b, n); }
static void logadd(const wchar_t *s)
{
    int n = GetWindowTextLengthW(g_log);
    SendMessageW(g_log, EM_SETSEL, n, n);
    SendMessageW(g_log, EM_REPLACESEL, FALSE, (LPARAM)s);
}


/* the .MV? name next to the movie */
static void auto_out(void)
{
    wchar_t in[MAX_PATH], out[MAX_PATH + 8];
    gtw(g_in, in, MAX_PATH);
    if (!in[0] || !g_outauto) return;
    wcsncpy(out, in, MAX_PATH);
    wchar_t *dot = wcsrchr(out, L'.'), *sl = wcsrchr(out, L'\\');
    if (dot && (!sl || dot > sl)) *dot = 0;
    int f = (int)SendMessageW(g_fmt, CB_GETCURSEL, 0, 0);
    if (f < 0) f = 0;
    wcscat(out, L".MV");
    wcscat(out, FMTS[f].arg);
    g_setting = 1; SetWindowTextW(g_out, out); g_setting = 0;
}

static void fmt_changed(void)
{
    int f = (int)SendMessageW(g_fmt, CB_GETCURSEL, 0, 0);
    if (f < 0) f = 0;
    SetWindowTextW(g_note, FMTS[f].note);
    if (f == 0) { SendMessageW(g_fps, CB_SETCURSEL, 0, 0); EnableWindow(g_fps, FALSE); }
    else EnableWindow(g_fps, !g_busy);
    auto_out();
}

static void ff_status(void)
{
    wchar_t p[MAX_PATH], full[MAX_PATH];
    gtw(g_ff, p, MAX_PATH);
    int ok = 0;
    if (p[0]) { DWORD a = GetFileAttributesW(p); ok = (a != INVALID_FILE_ATTRIBUTES && !(a & FILE_ATTRIBUTE_DIRECTORY)); }
    else {
        swprintf(full, MAX_PATH, L"%ls\\ffmpeg.exe", g_exedir);
        DWORD a = GetFileAttributesW(full);
        if (a != INVALID_FILE_ATTRIBUTES) ok = 2;
        else if (SearchPathW(NULL, L"ffmpeg.exe", NULL, MAX_PATH, full, NULL)) ok = 3;
    }
    SetWindowTextW(g_ffst, ok == 0 ? (p[0] ? L"ffmpeg.exe 를 찾을 수 없습니다" : L"ffmpeg.exe 가 없습니다 — 이 프로그램 옆에 넣거나 경로를 고르세요")
                         : ok == 2 ? L"ffmpeg.exe: 이 프로그램 옆에서 찾았습니다" : ok == 3 ? L"ffmpeg.exe: PATH 에서 찾았습니다" : L"ffmpeg.exe: 지정한 경로");
}

static int browse_open(HWND owner, wchar_t *buf, const wchar_t *filter, const wchar_t *title, int save, const wchar_t *defext)
{
    OPENFILENAMEW o; memset(&o, 0, sizeof o);
    o.lStructSize = sizeof o; o.hwndOwner = owner; o.lpstrFilter = filter; o.lpstrFile = buf; o.nMaxFile = MAX_PATH;
    o.lpstrTitle = title; o.lpstrDefExt = defext;
    o.Flags = OFN_EXPLORER | OFN_HIDEREADONLY | (save ? OFN_OVERWRITEPROMPT : OFN_FILEMUSTEXIST | OFN_PATHMUSTEXIST);
    return save ? GetSaveFileNameW(&o) : GetOpenFileNameW(&o);
}

static void set_busy(int b)
{
    g_busy = b;
    HWND all[] = { g_in, g_out, g_fmt, g_asp, g_dith, g_ss, g_tt, g_nosnd, g_ff, GetDlgItem(g_wnd, ID_INB), GetDlgItem(g_wnd, ID_OUTB), GetDlgItem(g_wnd, ID_FFB), GetDlgItem(g_wnd, ID_DITHS) };
    for (size_t i = 0; i < sizeof all / sizeof *all; i++) EnableWindow(all[i], !b);
    EnableWindow(g_go, !b);
    EnableWindow(g_stop, b);
    if (!b) fmt_changed(); else EnableWindow(g_fps, FALSE);
}

/* ---- reading the converter's output ---- */
static DWORD WINAPI reader(LPVOID p)
{
    HANDLE rd = (HANDLE)p;
    char buf[512], line[2048]; int n = 0; DWORD got;
    for (;;) {
        BOOL ok = ReadFile(rd, buf, sizeof buf, &got, NULL);
        if (!ok || got == 0) break;
        for (DWORD i = 0; i < got; i++) {
            char c = buf[i];
            if (c == '\r' || c == '\n') {
                if (n > 0) {
                    line[n] = 0;
                    int wl = MultiByteToWideChar(CP_ACP, 0, line, -1, NULL, 0);
                    wchar_t *w = (wchar_t *)malloc((wl + 2) * sizeof(wchar_t));
                    MultiByteToWideChar(CP_ACP, 0, line, -1, w, wl);
                    PostMessageW(g_wnd, WM_CHUNK, 0, (LPARAM)w);
                    n = 0;
                }
            } else if (n < (int)sizeof line - 2) line[n++] = c;
        }
    }
    CloseHandle(rd);
    DWORD code = 1;
    WaitForSingleObject(g_proc, INFINITE);
    GetExitCodeProcess(g_proc, &code);
    PostMessageW(g_wnd, WM_DONE, (WPARAM)code, 0);
    return 0;
}

static void start(void)
{
    wchar_t in[MAX_PATH], out[MAX_PATH], ss[32], tt[32], ff[MAX_PATH], dth[16];
    gtw(g_in, in, MAX_PATH); gtw(g_out, out, MAX_PATH); gtw(g_ss, ss, 32); gtw(g_tt, tt, 32); gtw(g_ff, ff, MAX_PATH); gtw(g_dith, dth, 16);
    if (!in[0]) { MessageBoxW(g_wnd, L"변환할 영상 파일을 고르세요.", L"X86MVCONV", MB_ICONINFORMATION); return; }
    if (GetFileAttributesW(in) == INVALID_FILE_ATTRIBUTES) { MessageBoxW(g_wnd, L"영상 파일을 찾을 수 없습니다.", L"X86MVCONV", MB_ICONWARNING); return; }
    if (!out[0]) { MessageBoxW(g_wnd, L"저장할 파일 이름을 정하세요.", L"X86MVCONV", MB_ICONINFORMATION); return; }
    if (!_wcsicmp(in, out)) { MessageBoxW(g_wnd, L"저장 파일이 영상 파일과 같습니다.", L"X86MVCONV", MB_ICONWARNING); return; }
    if (GetFileAttributesW(g_core) == INVALID_FILE_ATTRIBUTES) {
        wchar_t m[600]; swprintf(m, 600, L"변환 프로그램을 찾을 수 없습니다:\n%ls\n\nX86MVCONV.EXE 와 같은 폴더에 X86MVCONV_CMD.EXE 가 있어야 합니다.", g_core);
        MessageBoxW(g_wnd, m, L"X86MVCONV", MB_ICONERROR); return;
    }
    int f = (int)SendMessageW(g_fmt, CB_GETCURSEL, 0, 0); if (f < 0) f = 0;
    int fp = (int)SendMessageW(g_fps, CB_GETCURSEL, 0, 0);
    int as = (int)SendMessageW(g_asp, CB_GETCURSEL, 0, 0); if (as < 0) as = 0;
    int dv = _wtoi(dth); if (dv < 0) dv = 0; if (dv > 100) dv = 100;
    wchar_t cmd[4096];
    int n = swprintf(cmd, 4096, L"\"%ls\" \"%ls\" -o \"%ls\" -fmt %ls -aspect %ls -dither %d -nowait", g_core, in, out, FMTS[f].arg, ASPN[as], dv);
    if (f != 0 && fp > 0) n += swprintf(cmd + n, 4096 - n, L" -fps %ls", FPSL[fp]);
    if (ss[0]) n += swprintf(cmd + n, 4096 - n, L" -ss %ls", ss);
    if (tt[0]) n += swprintf(cmd + n, 4096 - n, L" -t %ls", tt);
    if (SendMessageW(g_nosnd, BM_GETCHECK, 0, 0) == BST_CHECKED) n += swprintf(cmd + n, 4096 - n, L" -nosound");
    if (ff[0]) n += swprintf(cmd + n, 4096 - n, L" -ffmpeg \"%ls\"", ff);

    SECURITY_ATTRIBUTES sa = { sizeof sa, NULL, TRUE };
    HANDLE rd, wr;
    if (!CreatePipe(&rd, &wr, &sa, 0)) return;
    SetHandleInformation(rd, HANDLE_FLAG_INHERIT, 0);
    HANDLE nul = CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, &sa, OPEN_EXISTING, 0, NULL);
    STARTUPINFOW si; memset(&si, 0, sizeof si); si.cb = sizeof si;
    si.dwFlags = STARTF_USESTDHANDLES; si.hStdOutput = wr; si.hStdError = wr; si.hStdInput = nul;
    PROCESS_INFORMATION pi;
    g_job = CreateJobObjectW(NULL, NULL);
    if (g_job) { JOBOBJECT_EXTENDED_LIMIT_INFORMATION li; memset(&li, 0, sizeof li); li.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE; SetInformationJobObject(g_job, JobObjectExtendedLimitInformation, &li, sizeof li); }
    BOOL ok = CreateProcessW(NULL, cmd, NULL, NULL, TRUE, CREATE_NO_WINDOW | CREATE_SUSPENDED, NULL, NULL, &si, &pi);
    CloseHandle(wr); CloseHandle(nul);
    if (!ok) { CloseHandle(rd); MessageBoxW(g_wnd, L"변환 프로그램을 시작하지 못했습니다.", L"X86MVCONV", MB_ICONERROR); return; }
    if (g_job) AssignProcessToJobObject(g_job, pi.hProcess);
    ResumeThread(pi.hThread); CloseHandle(pi.hThread);
    g_proc = pi.hProcess;
    SetWindowTextW(g_log, L"");
    SendMessageW(g_prog, PBM_SETPOS, 0, 0);
    SetWindowTextW(g_ptxt, L"준비 중...");
    ShowWindow(g_open, SW_HIDE);
    set_busy(1);
    CloseHandle(CreateThread(NULL, 0, reader, rd, 0, NULL));
}

static void handle_chunk(wchar_t *w)
{
    long a, b; double fps = 0;
    wchar_t *s = wcsstr(w, L" frames");
    if (s && swscanf(w, L"%ld / %ld frames  (%lf fps)", &a, &b, &fps) >= 2 && b > 0) {
        SendMessageW(g_prog, PBM_SETPOS, (WPARAM)(a * 1000.0 / b), 0);
        wchar_t t[200];
        if (fps > 0.1) { long left = (long)((b - a) / fps); swprintf(t, 200, L"%ld / %ld 프레임  (%.0f%%)   초당 %.1f 프레임   남은 시간 약 %ld:%02ld", a, b, a * 100.0 / b, fps, left / 60, left % 60); }
        else swprintf(t, 200, L"%ld / %ld 프레임  (%.0f%%)", a, b, a * 100.0 / b);
        SetWindowTextW(g_ptxt, t);
        return;
    }
    if (wcsstr(w, L"frames done")) { SendMessageW(g_prog, PBM_SETPOS, 1000, 0); SetWindowTextW(g_ptxt, L"마무리하는 중..."); return; }
    logadd(w); logadd(L"\r\n");
}


static LRESULT CALLBACK wp(HWND h, UINT m, WPARAM w, LPARAM l)
{
    switch (m) {
    case WM_CREATE: {
        g_wnd = h;
        const int L0 = 14, W = 616;
        lab(L"영상 파일", L0, 12, 80);
        g_in = mk(L"EDIT", L"", ES_AUTOHSCROLL | WS_TABSTOP, L0 + 84, 10, W - 84 - 96, 24, ID_IN, WS_EX_CLIENTEDGE);
        mk(L"BUTTON", L"찾아보기...", BS_PUSHBUTTON | WS_TABSTOP, L0 + W - 90, 9, 90, 26, ID_INB, 0);
        lab(L"저장 파일", L0, 46, 80);
        g_out = mk(L"EDIT", L"", ES_AUTOHSCROLL | WS_TABSTOP, L0 + 84, 44, W - 84 - 96, 24, ID_OUT, WS_EX_CLIENTEDGE);
        mk(L"BUTTON", L"저장 위치...", BS_PUSHBUTTON | WS_TABSTOP, L0 + W - 90, 43, 90, 26, ID_OUTB, 0);

        lab(L"형식", L0, 86, 80);
        g_fmt = mk(L"COMBOBOX", L"", CBS_DROPDOWNLIST | WS_VSCROLL | WS_TABSTOP, L0 + 84, 84, W - 84, 300, ID_FMT, 0);
        for (int i = 0; i < NFMT; i++) SendMessageW(g_fmt, CB_ADDSTRING, 0, (LPARAM)FMTS[i].name);
        SendMessageW(g_fmt, CB_SETCURSEL, 0, 0);
        g_note = mk(L"STATIC", L"", SS_LEFT, L0 + 84, 114, W - 84, 18, ID_NOTE, 0);

        lab(L"속도", L0, 142, 80);
        g_fps = mk(L"COMBOBOX", L"", CBS_DROPDOWNLIST | WS_VSCROLL | WS_TABSTOP, L0 + 84, 140, 160, 200, ID_FPS, 0);
        for (int i = 0; i < 5; i++) SendMessageW(g_fps, CB_ADDSTRING, 0, (LPARAM)FPSL[i]);
        SendMessageW(g_fps, CB_SETCURSEL, 0, 0);
        lab(L"화면 비율", L0 + 262, 142, 70);
        g_asp = mk(L"COMBOBOX", L"", CBS_DROPDOWNLIST | WS_VSCROLL | WS_TABSTOP, L0 + 336, 140, W - 336, 200, ID_ASP, 0);
        for (int i = 0; i < 3; i++) SendMessageW(g_asp, CB_ADDSTRING, 0, (LPARAM)ASPL[i]);
        SendMessageW(g_asp, CB_SETCURSEL, 0, 0);

        lab(L"디더(0~100)", L0, 178, 84);
        g_dith = mk(L"EDIT", L"75", ES_NUMBER | WS_TABSTOP, L0 + 84, 176, 56, 24, ID_DITH, WS_EX_CLIENTEDGE);
        { HWND ud = mk(UPDOWN_CLASSW, L"", UDS_SETBUDDYINT | UDS_ALIGNRIGHT | UDS_ARROWKEYS, 0, 0, 0, 0, ID_DITHS, 0);
          SendMessageW(ud, UDM_SETBUDDY, (WPARAM)g_dith, 0); SendMessageW(ud, UDM_SETRANGE32, 0, 100); SendMessageW(ud, UDM_SETPOS32, 0, 75); }
        lab(L"시작(초)", L0 + 160, 178, 60);
        g_ss = mk(L"EDIT", L"", WS_TABSTOP, L0 + 224, 176, 64, 24, ID_SS, WS_EX_CLIENTEDGE);
        lab(L"길이(초)", L0 + 306, 178, 60);
        g_tt = mk(L"EDIT", L"", WS_TABSTOP, L0 + 370, 176, 64, 24, ID_TT, WS_EX_CLIENTEDGE);
        g_nosnd = mk(L"BUTTON", L"소리 넣지 않음", BS_AUTOCHECKBOX | WS_TABSTOP, L0 + 456, 177, 160, 22, ID_NOSND, 0);

        lab(L"ffmpeg", L0, 214, 80);
        g_ff = mk(L"EDIT", L"", ES_AUTOHSCROLL | WS_TABSTOP, L0 + 84, 212, W - 84 - 96, 24, ID_FF, WS_EX_CLIENTEDGE);
        mk(L"BUTTON", L"찾아보기...", BS_PUSHBUTTON | WS_TABSTOP, L0 + W - 90, 211, 90, 26, ID_FFB, 0);
        g_ffst = mk(L"STATIC", L"", SS_LEFT, L0 + 84, 240, W - 84, 18, ID_FFST, 0);

        g_go = mk(L"BUTTON", L"변환 시작", BS_DEFPUSHBUTTON | WS_TABSTOP, L0, 270, 130, 34, ID_GO, 0);
        SendMessageW(g_go, WM_SETFONT, (WPARAM)g_fontb, TRUE);
        g_stop = mk(L"BUTTON", L"중지", BS_PUSHBUTTON | WS_TABSTOP, L0 + 140, 270, 90, 34, ID_STOP, 0);
        EnableWindow(g_stop, FALSE);
        g_open = mk(L"BUTTON", L"저장 폴더 열기", BS_PUSHBUTTON | WS_TABSTOP, L0 + 240, 270, 130, 34, ID_OPEN, 0);
        ShowWindow(g_open, SW_HIDE);

        g_prog = mk(PROGRESS_CLASSW, L"", PBS_SMOOTH, L0, 316, W, 20, ID_PROG, 0);
        SendMessageW(g_prog, PBM_SETRANGE32, 0, 1000);
        g_ptxt = mk(L"STATIC", L"영상 파일을 고르거나 이 창에 끌어다 놓으세요.", SS_LEFT, L0, 340, W, 18, ID_PTXT, 0);
        g_log = mk(L"EDIT", L"", ES_MULTILINE | ES_READONLY | ES_AUTOVSCROLL | WS_VSCROLL, L0, 366, W, 150, ID_LOG, WS_EX_CLIENTEDGE);
        { HWND v = mk(L"STATIC", L"X86MVCONV " GVERSION L"  —  변환한 파일을 MSX 의 X86MV 와 같은 폴더(또는 USB)에 복사해서 보세요.", SS_LEFT, L0, 524, W, 18, -1, 0); (void)v; }
        DragAcceptFiles(h, TRUE);
        fmt_changed(); ff_status();
        return 0; }
    case WM_DROPFILES: {
        wchar_t p[MAX_PATH];
        if (!g_busy && DragQueryFileW((HDROP)w, 0, p, MAX_PATH)) { SetWindowTextW(g_in, p); g_outauto = 1; auto_out(); SetWindowTextW(g_ptxt, L"[변환 시작]을 누르세요."); }
        DragFinish((HDROP)w);
        return 0; }
    case WM_COMMAND: {
        int id = LOWORD(w), code = HIWORD(w);
        if (id == ID_INB) {
            wchar_t b[MAX_PATH] = L"";
            if (browse_open(h, b, L"영상 파일\0*.mp4;*.mkv;*.avi;*.mov;*.wmv;*.webm;*.m4v;*.flv;*.mpg;*.mpeg;*.ts;*.gif\0모든 파일\0*.*\0", L"변환할 영상 고르기", 0, NULL)) {
                SetWindowTextW(g_in, b); g_outauto = 1; auto_out(); SetWindowTextW(g_ptxt, L"[변환 시작]을 누르세요.");
            }
        } else if (id == ID_OUTB) {
            wchar_t b[MAX_PATH]; gtw(g_out, b, MAX_PATH);
            int f = (int)SendMessageW(g_fmt, CB_GETCURSEL, 0, 0); if (f < 0) f = 0;
            wchar_t flt[80]; swprintf(flt, 80, L"MV%ls 파일", FMTS[f].arg); size_t fl = wcslen(flt);
            wchar_t ext[12]; swprintf(ext, 12, L"*.MV%ls", FMTS[f].arg);
            wmemcpy(flt + fl + 1, ext, wcslen(ext) + 1); flt[fl + 1 + wcslen(ext) + 1] = 0;
            if (browse_open(h, b, flt, L"저장할 곳", 1, FMTS[f].arg)) { g_setting = 1; SetWindowTextW(g_out, b); g_setting = 0; g_outauto = 0; }
        } else if (id == ID_FFB) {
            wchar_t b[MAX_PATH] = L"";
            if (browse_open(h, b, L"ffmpeg.exe\0ffmpeg.exe\0프로그램\0*.exe\0", L"ffmpeg.exe 고르기", 0, NULL)) { SetWindowTextW(g_ff, b); ff_status(); }
        } else if (id == ID_FF && code == EN_CHANGE) ff_status();
        else if (id == ID_OUT && code == EN_CHANGE && !g_setting) g_outauto = 0;
        else if (id == ID_IN && code == EN_CHANGE && !g_setting) { /* typed path */ g_outauto = 1; auto_out(); }
        else if (id == ID_FMT && code == CBN_SELCHANGE) fmt_changed();
        else if (id == ID_GO) start();
        else if (id == ID_STOP && g_busy) {
            if (g_job) TerminateJobObject(g_job, 1); else if (g_proc) TerminateProcess(g_proc, 1);
            SetWindowTextW(g_ptxt, L"중지하는 중...");
        } else if (id == ID_OPEN) {
            wchar_t o[MAX_PATH], a[MAX_PATH + 16]; gtw(g_out, o, MAX_PATH);
            swprintf(a, MAX_PATH + 16, L"/select,\"%ls\"", o);
            ShellExecuteW(h, L"open", L"explorer.exe", a, NULL, SW_SHOWNORMAL);
        }
        return 0; }
    case WM_CHUNK:
        handle_chunk((wchar_t *)l); free((void *)l);
        return 0;
    case WM_DONE: {
        if (g_job) { CloseHandle(g_job); g_job = NULL; }
        if (g_proc) { CloseHandle(g_proc); g_proc = NULL; }
        set_busy(0);
        if (w == 0) {
            SendMessageW(g_prog, PBM_SETPOS, 1000, 0);
            SetWindowTextW(g_ptxt, L"변환이 끝났습니다.");
            ShowWindow(g_open, SW_SHOW);
            MessageBeep(MB_OK);
        } else {
            SetWindowTextW(g_ptxt, L"변환하지 못했거나 중지했습니다. 아래 기록을 확인하세요.");
        }
        return 0; }
    case WM_CTLCOLORSTATIC:
        return DefWindowProcW(h, m, w, l);
    case WM_CLOSE:
        if (g_busy && MessageBoxW(h, L"변환 중입니다. 중지하고 닫을까요?", L"X86MVCONV", MB_YESNO | MB_ICONQUESTION) != IDYES) return 0;
        if (g_job) TerminateJobObject(g_job, 1);
        DestroyWindow(h);
        return 0;
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcW(h, m, w, l);
}

int WINAPI wWinMain(HINSTANCE hi, HINSTANCE hp, LPWSTR cmdline, int show)
{
    (void)hp; (void)cmdline;
    INITCOMMONCONTROLSEX ic = { sizeof ic, ICC_PROGRESS_CLASS | ICC_UPDOWN_CLASS | ICC_STANDARD_CLASSES };
    InitCommonControlsEx(&ic);
    GetModuleFileNameW(NULL, g_exedir, MAX_PATH);
    wchar_t *s = wcsrchr(g_exedir, L'\\'); if (s) *s = 0;
    swprintf(g_core, MAX_PATH, L"%ls\\X86MVCONV_CMD.EXE", g_exedir);
    g_font  = CreateFontW(-15, 0, 0, 0, FW_NORMAL, 0, 0, 0, HANGUL_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"맑은 고딕");
    g_fontb = CreateFontW(-16, 0, 0, 0, FW_BOLD,   0, 0, 0, HANGUL_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"맑은 고딕");
    WNDCLASSW wc; memset(&wc, 0, sizeof wc);
    wc.lpfnWndProc = wp; wc.hInstance = hi; wc.hCursor = LoadCursorW(NULL, IDC_ARROW);
    wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1); wc.lpszClassName = L"X86MVCONVWnd";
    wc.hIcon = LoadIconW(hi, MAKEINTRESOURCEW(1));
    RegisterClassW(&wc);
    RECT r = { 0, 0, 644, 552 };
    AdjustWindowRect(&r, WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX, FALSE);
    HWND w = CreateWindowExW(WS_EX_ACCEPTFILES, L"X86MVCONVWnd", L"X86MVCONV " GVERSION L" — 영상을 MSX 용 MV 파일로 바꾸기",
        WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX, CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left, r.bottom - r.top, NULL, NULL, hi, NULL);
    ShowWindow(w, show); UpdateWindow(w);
    int na = 0; LPWSTR *av = CommandLineToArgvW(GetCommandLineW(), &na);   /* a file dropped on the program's icon, or given on the command line */
    if (av && na > 1 && GetFileAttributesW(av[1]) != INVALID_FILE_ATTRIBUTES) { SetWindowTextW(g_in, av[1]); g_outauto = 1; auto_out(); SetWindowTextW(g_ptxt, L"[변환 시작]을 누르세요."); }
    MSG m;
    while (GetMessageW(&m, NULL, 0, 0) > 0) {
        if (!IsDialogMessageW(w, &m)) { TranslateMessage(&m); DispatchMessageW(&m); }
    }
    return 0;
}
