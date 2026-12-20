# X86MV V1.11.37 인계 (2026-11-06)
## 요청
- ONE_SPRING.mv2 만 목록에서 "This MV format is not supported" 로 안 열림 (다른 MV2 는 정상).
## 원인
- 이 파일은 머리 "MMCSD_MV" 바로 뒤(0x08)에 "v2.00" 이 시작함. 다른 파일은 공백 8칸 뒤 0x10 에서 시작해 형식 글자가 0x11. X86MV 는 0x11 만 읽어서 0 → MV2 로 못 알아봄 → 모듈 쪽으로 넘어가 "not supported".
- 영상·소리 데이터는 정상 (프레임 4140장, 소리 MP3 128k 모노 276초).
## 이전 → 이후
| 곳 | V1.11.36 | V1.11.37 |
|---|---|---|
| X86MV.ASM 형식 글자 | BUF+11h 만 | BUF+11h 가 0 이면 BUF+9 |
| 버전 표시 | V1.11.36 | V1.11.37 (browser.inc s_title, build.py) |
| 크기 | X86MV.COM 21632 | 21632 (고정 크기 안에 들어감), OVL 3개 그대로 |
## 영향 구역
MV2 를 알아보는 한 곳. 정상 머리 파일은 이전과 같은 길을 탐 (0x11 이 0 이 아니면 그대로). MV5~MVC 모듈(m8)은 안 고침 — 같은 모양 머리의 MV5~MVC 파일은 아직 안 열림 (본 적 없음).
## 짝 (X86MSX 8.0.174)
- USB 에서 바로 여는 길(mmvid.c)도 같은 규칙 (공용 함수 mv_header_letter). 시험 mmvidtest 에 "공백 없는 머리" 열기 추가 (고치기 전 FAIL, 고친 뒤 PASS).
## 확인 (시험 장치, 실기 미확인)
- 빌드 성공, 고치기 전 mv32 와 같은 소스에서 같은 바이트가 나옴을 먼저 확인.
- 이 방에는 X86MV 회귀 시험(regress.sh) 틀이 없어 openMSX 로 못 돌림. 실제 ONE_SPRING 재생은 못 해 봄.
- 시험 기종: dpc-200(X86MV 대상 아님), cpc-400, FS-A1WX, turbo R GT 실기 미확인.
## 설치
- X86MV.COM, X86MVM.OVL, X86MVST.OVL, X86MVUI.OVL 네 개를 같은 폴더에 함께 교체.
