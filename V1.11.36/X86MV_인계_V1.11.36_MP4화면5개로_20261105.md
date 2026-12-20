# X86MV 인계 V1.11.36 — 설정의 MP4 SCREEN 을 5개로 줄임 (20261105)

## 한 줄 요약
설정(S) 화면의 "MP4 SCREEN" 목록을 9개(5·6·7·8·10·11·12·V9 FAST·V9 SHARP)에서 **5개(SCREEN 5=MV5, SCREEN 8=MV8, SCREEN 12=MVC, V9 FAST, V9 SHARP)** 로 줄였다.

## 작업 전 계획과 충돌 예상
- 목록 번호(vc_scrtab 의 위치)를 여러 곳이 같이 쓴다: 설정 값 바꾸기, 선택창, 기계별 사용 가능 표시(vmask), 기본값, 열기 실패 때 SCREEN 8 로 다시 열기, MV 모듈의 VRAM 비트. 한 곳만 바꾸면 엉뚱한 SCREEN 이 열리므로 **전부 한꺼번에** 새 번호로 맞췄다.

## 이전 → 이후
| 항목 | V1.11.35 | V1.11.36 |
|---|---|---|
| 목록 | 5 6 7 8 10 11 12 13 14 (9개) | 5 8 12 13 14 (5개) |
| 번호(vsc) | 0~8 | 0~4 (0=5, 1=8, 2=12, 3=V9 FAST, 4=V9 SHARP) |
| vmask(기계별 가능) | V9938 64KB 03h / 128KB 0Fh / V9958 7Fh | 01h / 03h / 07h |
| 최고 화면(기본) | 3 / 6 / 7 | 0 / 1 / 2, Gfx9000 이 있으면 3 (V9 FAST) |
| 열기 실패(오류 6) | SCREEN 10~12 → SCREEN 8 | SCREEN 12 → SCREEN 8 |
| MV 모듈 VRAM 비트 | MV8 08h, MVC 40h | MV8 02h, MVC 04h (MV5 01h 그대로) |

## 영향 범위
- 바뀐 파일: vc.asm(vc_scrtab), vk.asm(vk_mach, vk_fall), browser.inc(값 바꾸기·선택창·이름표), X86MV.ASM(기본값·주석), m8.asm(MV 모듈 VRAM 비트), build.py/browser.inc(버전 표시).
- 안 바뀜: MV2(SCREEN 2), 파일 브라우저, MV5/MV8/MVC 그림·표시줄, X86MVCONV.
- 주의: 전에 6·7·10·11 로 저장해 둔 설정은 없다(설정은 저장하지 않음, 켤 때마다 기계에 맞는 최고 화면으로 시작).

## 시험
- Z80 코어로 진짜 코드 실행(시험/scrlist.c): vk_mach 3종(V9938 64KB→01h/0, 128KB→03h/1, V9958→07h/2), 선택창 4경우(5개, 3개, 4개, 1개) 모두 통과.
- 시험/m2load.c 4경우 통과(모듈 도장 정상).
- **실기 미확인**: dpc-200, cpc-400, FS-A1WX, turbo R GT.

## 진단 스위치
이번 버전에서 새로 만든 진단 스위치는 없음.

## 함께 나가는 파일
X86MV.COM, X86MVM.OVL, X86MVUI.OVL, X86MVST.OVL, X86MVCONV.EXE, X86MVCONV_CMD.EXE (실행파일 폴더). 에뮬레이터는 8.0.156 과 함께 쓸 것.
