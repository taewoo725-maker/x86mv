# X86MV

MSX2 이상(turbo R 포함)의 MSX-DOS2 / Nextor에서 돌아가는 **동영상 목록·재생기**입니다.
동영상을 [X86MVCONV](https://github.com/taewoo725-maker/x86mvconv)로 MV2 / MV5 / MV8 / MVC로 바꿔 재생합니다.
[X86MSX](https://github.com/taewoo725-maker/x86msx)의 X86 멀티미디어 카트리지가 있으면 MP4 / AVI / MOV / M4V / MKV도 바꾸지 않고 재생을 맡깁니다.

- 만든이: KimTaeWoo / 도와준이: Lee.J.H
- 버전: V1.13.31
- 라이선스: GPL v3 (`LICENSE`)

## 내려받기와 실행
[릴리즈](https://github.com/taewoo725-maker/x86mv/releases/latest)에서 압축 파일을 받아, `X86MV.COM`과 `X86MV.OVL`을 **같은 폴더**에 넣고 실행합니다.
두 파일은 한 벌이므로 함께 바꿔야 합니다. 128 KB VRAM이 필요합니다.

    X86MV                목록 화면
    X86MV 파일.MV2       바로 재생

## 조작
| 키 | 목록 화면 | 재생 중 |
|---|---|---|
| ENTER | 재생 / 폴더 열기 | |
| TAB | 형식 모드 바꾸기 (ALL, MV2, …, MP4) | |
| BS | 위 폴더 (맨 위에서는 드라이브 고르기) | |
| S | 설정 | |
| SPACE | | 일시정지 / 재개 |
| ESC | 끝내기 | 목록으로 / 끝내기 |

- 긴 한글 파일 이름을 표시합니다.
- 고른 파일의 스크린샷과 정보가 팝업으로 뜹니다. 카트리지가 지원하면 16색 큰 그림(192×54)입니다.
- turbo R에서는 R800으로 돌고, 끝낼 때 시작할 때의 CPU로 되돌립니다.
- 색 스크린샷은 X86MSX 시험판 usb1223k 이상, AVI 스크린샷은 usb1223o 이상이 필요합니다.

## 소스 구성
저장소 맨 위의 소스는 **V1.11.41**입니다. 그 뒤의 판은 `V1.x.y` 폴더에 **바뀐 파일만** 들어 있습니다.
`V1.0.0`부터 그 판까지의 폴더를 번호 순서대로 합치면 그 판의 전체 소스가 됩니다(아래 빌드 도구가 해 줍니다).

| 파일 | 하는 일 |
|---|---|
| `X86MV.ASM` | 본체 (`X86MV.COM`) |
| `vc.asm`, `vk.asm` | X86 비디오 클라이언트 모듈 |
| `m8.asm` + `m8*.inc` | 형식별 재생 모듈 |
| `s6/` | 목록 화면 모듈, 한글 글꼴 |
| `browser.inc`, `ui.inc` 등 | 파일 목록·화면 공용 조각 |
| `V1.x.y/` | 판마다 바뀐 소스, `시험/`, `실행파일/사용자용/` |
| `V1.13.0/도구/` | 합치기·빌드·시험 도구 |

## 빌드
필요한 것: [pasmo](https://pasmo.speccy.org/), Python 3과 Pillow, 시험용 WSL의 gcc. PowerShell에서 실행합니다.

    cd V1.13.0\도구
    .\빌드와시험.ps1 -Upto 1013031

`-Upto` 값은 판 번호입니다 (V1.13.31 → 1013031). 폴더들을 합쳐 `%LOCALAPPDATA%\Temp\x86mv_work\b`에서 빌드하고 시험합니다.
`-Both`를 더하면 `out\` 아래에 사용자용과 점검용 두 벌을 만듭니다. pasmo가 PATH에 있어야 합니다.
