# X86MV 인계 V1.6.5 — USB 의 MV5~MVC 바로 재생 + 변환기 V1.2.1 (2026-11-02)

## 한 줄 요약
X86MSX 8.0.101 의 답변서(USB MV5~MVC 직접 재생)에 맞춰, USB 목록에 MV5~MVC 파일이 보이고 카트리지가 직접 재생하게 함. 변환기는 더블클릭/끌어다 놓기 때 창이 바로 닫히던 것을 고침.

## 바뀐 것
- vc.asm: 능력 바이트 bit4(10h)가 켜져 있으면 USB LIST 필터를 `caps & 18h`(8, 16, 24)로 보냄(없으면 2). 열기 전에 vp_ext 가 `.MV?` 의 3번째 글자를 A 로 돌려주고(MV 이름이 아니면 0) VK_MV(7615h)가 P4 를 정함. USB 에서 능력 bit3 또는 bit4 가 있으면 mp4 와 같이 설정 SCREEN/확장자 SCREEN 을 그대로 보냄. vc 모듈 2바이트 줄어듦.
- vk.asm: vk_mv(+21) 추가: `.MV2` = 2, `.MV5~.MV8` = 5~8, `.MVA/B/C` = 10/11/12 (능력 bit4 없으면 전과 같이 2). MV5~MVC 파일이면 vk_mvf = 1 → vk_err 가 오류 4 / 6 에 MV 전용 안내문(`File type and extension differ` / `Needs better VDP or more VRAM`)을 쓰고, vk_fall(오류 6 → mp4 설정을 SCREEN 8 로 낮춰 다시 열기)은 하지 않음(mp4 설정이 바뀌는 부작용 방지).
- 메모리: VKLEN 06A0h → 0730h, NMBUF 7CA0h → 7D30h, BMBUF 7D20h → 7D94h(비트맵 최대 348 B → 7EF0h, BR_FIB 7F00h 앞). x86mv.asm / mkrom.py / build.py 의 VKLEN 도 같이 바꿈. X86MV.COM 21,552 B, prog_end 27D3h.
- 변환기 X86MVCONV V1.2.1: 콘솔 창을 이 프로그램만 쓰고 있을 때(더블클릭, 파일 끌어다 놓기) 끝나기 전에 Enter 를 기다림(GetConsoleProcessList). cmd 창에서는 그대로. 변환 기능은 V1.2.0 과 같음. ffmpeg.exe 는 exe 와 같은 폴더 또는 PATH 에 있어야 함.

## 카트리지 규약 (답변서 V8.0.101 요약)
- LIST 필터 bit4 = 16: `.MV5 .MV6 .MV7 .MV8 .MVA .MVB .MVC`. 8|16 = 24. 필터 8 에는 MV5~MVC 가 안 나옴.
- IDENT 5번째 바이트 bit4 = 10h: USB MV5~MVC 재생 가능.
- OPEN 11h: P0P1 = FFFFh, P2P3 = LIST 항목, P4 = SCREEN. 오류 4 = 머리 글자와 P4 가 다름, 6 = 이 VDP·VRAM 으로 못 봄(V9938 SCREEN 10~12, VRAM 64KB 에서 SCREEN 7·8·10~12), 1 = 파일을 못 읽음.
- POS / SEEK 단위 1/15초(MV5~MVC 는 프레임 × k). INFO 길이 = 프레임 수 × k.

## 시험 (openMSX C-BIOS, 가짜 카트리지)
- test\usbtest.sh MODE=mv: LIST 필터 24, M.MV5 OPEN P4 = 5, 이어서 PLAY — 통과.
- MODE=mvc: C.MVC OPEN P4 = 12, 가짜 카트리지가 오류 6 → OPEN 1번(다시 열지 않음), 안내문이 바뀜 — 통과.
- regress.sh 에 두 모드 추가. 전체 회귀(strict.sh)는 하나만 FAIL: `[turbo R PCM (forced)]` (PCM 쓰기 19,459번 중 82개가 샘플 3584 부터 어긋남).
  - 제 수정 로직 때문이 아님: 옛 소스에 크기만 같게(VKLEN 0730h) 해도 같은 FAIL, COM 에 16바이트 덧붙이면 FAIL, 700바이트 덧붙이면 통과, 옛 크기도 통과. 프로그램 끝 위치/시작 시간에 따라 갈리는 것으로 보이나 원인 미확인(시험 환경 문제인지 PCM 경로의 실제 타이밍 문제인지). 검수 때 확인할 항목.
- 변환기는 mingw 로 컴파일되고 리눅스판의 사용법 출력까지만 확인. Windows 에서 더블클릭 시 Enter 대기는 이 환경에서 못 해 봄.

## 못 한 것 / 검수 항목
- 시험 기종 4종(DPC-200, CPC-400, FS-A1WX, turbo R GT) 실기: USB 의 실제 MV 파일 재생·속도, 오류 4·6 안내문 화면.
- 실제 카트리지(X86MSX 8.0.101 이상)와 연결한 시험.
- 위 PCM 항목 원인.
- 이전부터 남은 것: 실제 영화 변환 색·속도, VRAM 4000h R#14 자동 올림(실기), DOS2 PROGRAM 환경변수, 팔레트 0/1 이 아닌 외부 MV5 의 막대 색, 한글 제목(비트맵 화면), FPS 표시/설정, SCREEN 6 목록 화면(보류).

## 저장 위치
H:\msx\msx용프로그램들\X86MV\V1.6.5\ 와 D:\에뮬만들기\msx\msx용프로그램들\X86MV\V1.6.5\ (두 곳 같게).
