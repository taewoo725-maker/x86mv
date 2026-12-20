# X86MV 인계 V1.7.0 — 목록·드라이브 팝업·설정 창을 SCREEN 6 (X86MP3 화면)으로 — 2026-11-02

## 마스터님 요청
X86MP3 처럼 SCREEN 6 에서 디자인하고 한글을 넣은 인터페이스로. "인터페이스만 가져오고 X86MV 의 형식이나 구조는 그대로."

## 사전 계획과 충돌 예상 (작업 전에 말씀드린 것)
- 목록 로직(browser.inc)은 그대로 두고 그리는 부분만 모듈(X86MVUI.BIN)로 뺌. 재생 화면과 오버레이는 영상이 SCREEN 2~12 라서 그대로.
- 본체·vc·vk 모듈에 여유가 없어서 그리기 코드는 5000h 의 모듈(MV8 모듈과 같은 자리, 같은 읽기 방식)로 둠. MV5~MVC 재생 뒤에는 다시 읽음.
- 한글은 카트리지 글자 그리기. 없으면 영어 문구.

## 바뀐 것 (V1.6.5 → V1.7.0)
| 항목 | 내용 |
|---|---|
| 새 파일 | X86MVUI.BIN (4,022 B, 최대 4,096) — X86MV.COM 과 같은 폴더(DOS2 PROGRAM 경로). 없으면 예전 SCREEN 2 화면 |
| 목록 | s6ui.asm: 머리줄, 경로 상자, 열 머리(이름/형식/화면), 9줄, 선택 줄 크림 바, 스크롤 막대, 선택한 이름·n/N, 키 버튼 5개, 재생 실패 안내 |
| 드라이브 팝업 | s6_pop: DOS 호박색 태그, USB 청록 태그 + 볼륨 이름, NOW 표시, 아래 키 안내 |
| 설정 창 | s6_set: MP4 SCREEN / SHOW FPS / REPEAT, 선택 줄 크림 바. 키 처리는 browser.inc 의 se_lp 그대로 |
| 본체 | browser.inc: br_show/br_upd 에서 ui_ok 이면 5000h/5003h, br_settings 가 set_ui 를 켜고 set_page 가 5009h 로, x86mv.asm: dp_hook(5006h 또는 예전 팝업 VC_DPD), ui_prep(X86MVUI.BIN 읽기), VKLEN 0750h |
| vc.asm | dp_hook 호출, 진입점 +51(예전 popup 그리기). 여유 0바이트 |
| vk.asm | vk_name(+24): 긴 이름을 UTF-8 로 돌려줌(그리지 않음) |
| 시험 환경 | rt.asm: 로그 DE80h → F100h(코드와 겹쳐 시작 때 덮이던 버그), 모듈 이름이 UI 이고 S6UI 가 아니면 파일 없음. mkrom.py: S6UI, ui_ok·dp_hook 기호. test.tcl: TRACE/BPS/BPA/WPA 추적 도구. s6test.sh + checks6.py 새로 |

## 시험 (openMSX C-BIOS MSX2+, 가짜 카트리지)
- test\s6test.sh: 목록(SCREEN 6, 머리줄, 상자, 선택 줄, 키 버튼), D 팝업(크림 테두리, 청록 제목줄, 호박/청록 태그), ESC 로 닫힘, S 설정(항목 0 선택 → DOWN → 항목 1), ESC 로 목록 복귀, 파일 재생(SCREEN 2)과 복귀(SCREEN 6): 모두 통과.
- strict.sh 전체 통과 (regress.sh 에 s6test 포함). 이전에 실패하던 "turbo R PCM (forced)" 도 통과 — 원인은 시험 환경(위).
- 화면예시\*SCREEN6*.png (한글 자리는 가짜 카트리지의 네모 테두리).

## 마스터님이 확인해 주실 것 (실기: dpc-200, cpc-400, FS-A1WX, turbo R GT)
1. X86MVUI.BIN 을 X86MV.COM 옆에 두고 목록이 SCREEN 6 으로 뜨는지, 색(남색/크림/호박/청록)과 글꼴(영어가 가늘어 보이지 않는지).
2. 한글 이름·경로·고정 문구가 카트리지(8.0.88 이상)로 제대로 그려지는지.
3. 목록 이동 속도(위아래 키), 처음 그릴 때 시간(Z80 3.58MHz 에서 약 1초 예상), turbo R 에서는 빨라야 함.
4. MV5~MVC 파일 재생 후 목록으로 돌아올 때 화면·글자가 정상인지(X86MV8.BIN 이 5000h 를 쓰고 X86MVUI.BIN 을 다시 읽음).
5. D 팝업(USB 포함), S 설정 창, 재생 실패 안내.

## 아직 안 한 것
- 안내·오류 문구(m_*)의 SCREEN 6 판, 재생 중 S 설정 창(영상 화면이라 그대로 둠).
- 목록 한 쪽 그리는 속도 개선(고정 문구를 VRAM 에 저장해 복사), 11줄 목록(시안은 11줄, 지금 9줄).
- X86MVUI.BIN 과 X86MV8.BIN 을 둘 다 읽는 흐름의 시험 환경 검증(시험 환경은 모듈 하나만 흉내 냄).

## 저장 위치
H:\msx\msx용프로그램들\X86MV\V1.7.0\ 와 D:\에뮬만들기\msx\msx용프로그램들\X86MV\V1.7.0\ (같게). 실행에 필요한 파일: X86MV.COM, X86MV8.BIN, X86MVUI.BIN (같은 폴더).
