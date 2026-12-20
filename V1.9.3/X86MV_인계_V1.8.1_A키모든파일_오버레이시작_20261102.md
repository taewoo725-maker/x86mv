# X86MV 인계 V1.8.1 — A 키(모든 파일), 하단 창 시작 타이머, 필터 맞춤 (2026-11-02)

## 요청
- "폴더창에 모든 파일을 볼 수 있는 A도 만들어줘" (X86MP3 의 A ALL FILES 와 같은 키).
- "MV2 를 실행하는데 어떤 것은 하단창이 나왔다가 사라지고 어떤 것은 나타나지도 않는다."
- "새로 꼽은 USB 에서 한글 폴더는 잘 보이는데 그 안의 mp4 가 안 보인다." (원인 미확정, A 키로 가려 볼 수 있게 함)

## 바뀐 것
| 항목 | 내용 | 위치 |
|---|---|---|
| A 키 | 변수 br_all(0/1). br_ismv 가 br_all 이면 모든 파일 통과. A 는 키보드 행 2 비트 6(se_a). 켜고 끄면 선택 이름을 br_prev 에 넣고 br_scan → br_findprev → br_again | browser.inc br_toggle, se_a, br_all, kprev2 |
| USB 필터 | br_filt(본체): caps 의 18h 가 0 이면 2, 아니면 그 값. br_all 이면 그 값 OR 7. vc.asm vd2 와 vk.asm 한 줄 조회가 같은 br_filt 를 부름(전에는 vk 는 bit3 만 봄) | browser.inc, vc.asm, vk.asm |
| 화면 | 머리줄 ALL FILES, 키 설명 3열 2줄에 A ALL FILES. 모듈 X86MVUI.BIN 4,064 / 4,096 | s6\s6ui.asm |
| 하단 창 | gotidx 에서 첫 그림이 나오기 전(fpos = 0)에는 ui_last = 현재 프레임 번호로 계속 갱신 → 3 초(UIHIDE)가 첫 그림부터 | x86mv.asm |
| 시험 틀 | rt.asm 크기 쓰기를 FIB(7F00h)에만; test.tcl 에 SLOWPOKE / UIV / TERMBP / BDOSLOG / VARS 도구; s6test.sh A 키 시험, checks6.py 'all' | test\ |

## 하단 창 원인 (추정)
화면 위·아래 막대는 마지막 키를 누른 뒤 45프레임(3초) 지나면 숨음. 이 시간을 "지금 시간으로 계산한 프레임 번호"로 재는데, 시작할 때 JIFFY 시계 t0 를 먼저 잡고 소리 준비·첫 프레임 읽기가 오래 걸리는 파일은 첫 그림이 나올 때 이미 번호가 45 를 넘어 있어 창이 바로 숨음(안 나타나는 것처럼 보임). 시험에서 시작을 4초 늦추면 재현(전: 약 1초 후 숨음, 후: 약 4초 유지). 소리 카트리지 시계(c_pos)를 쓰는 경우의 시작 지연은 따로 재지 못함 → 실기에서 계속 안 나오면 알려 주세요.

## USB MP4 가 안 보이는 것 (미해결)
- 목록은 카트리지의 LIST 가 주는 것만 보임. MP4 는 IDENT bit3 가 켜져 있어야 필터 8 로 요청함(X86MSX 8.0.93 부터 기본 켬, ini Mp4Test=0 으로 끔, 그 전 버전은 Mp4Test=1 필요).
- A 키를 켜면 필터에 "나머지(4)"가 들어가 bit3 가 꺼진 카트리지에서도 .mp4 가 올 수 있음. A 를 켠 뒤에도 안 보이면 카트리지가 주지 않는 것(exFAT / NTFS USB, 버전 등).
- 필요한 확인: X86MSX 버전, X86MSX.INI 의 Mp4Test, USB 파일 시스템, 그 폴더에 MV2 파일은 보이는지.

## 시험
openMSX C-BIOS 가짜 카트리지: s6test.sh 18, regress.sh 전체 PASS. 실기(CPC-400, FS-A1WX, turbo R GT)와 실제 USB 는 못 함.
