# X86MV 인계 V1.10.1 — 옛 SCREEN 2 목록 모양 코드 삭제, SCREEN 6 전용 (2026-11-03)

프로젝트 8.0 계열 X86MV 방. 시험은 openMSX(C-BIOS)+가짜 카트리지만 했고 **실기(CPC-400, FS-A1WX, turbo R GT)는 확인하지 못했습니다.** 마스터님 지시: "screen2쪽은 모두 지워줘, screen6만 쓸거야."

## 1. 바뀐 것
- `browser.inc`: 옛 목록 그리기 `br_draw`·`br_footer`·`br_cnttxt`·`br_notedraw`·`br_count`·`br_drow`·`bl_*`·`bd_*`·`br_upd`(옛)·`bu_*`·`rc_*`·`th_patch`·`slot18`·`slot2`·`br_send`·`bq_*`·`bs_map` 삭제. `br_show` = `jp 5000h`, `br_upd` = `jp 5003h`(X86MVUI.BIN). `br_clear`·`br_hints`·`rtext`·`fillk`·`bpal` 은 **재생 중 설정 화면(SCREEN 2)이 쓰므로 남김.**
- `x86mv.asm`: `ui_prep` 가 `X86MVUI.BIN` 을 못 읽으면 `m8_msg`(경로 + " not found")를 보이고 `err_p`(DOS 로 나감). `dp_hook` = `jp 5006h`. 시험 빌드용 `S6UION` 분기 삭제.
- `vc.asm`: V1.10.0 에서 `dp_draw` 삭제(점프표 +51 은 `ret`).
- 본체 `prog_end` 27FFh → 2306h (약 1.3KB 여유).
- 버전 V1.10.1.
- **지우지 않은 것**: MV2 영상 재생(영상 형식이 SCREEN 2), 재생 화면의 글자 줄, 재생 중 S 설정 화면.

## 2. 충돌 점검
- `X86MVUI.BIN` 이 쓰는 본체 심볼(`br_calc_th`, `br_entaddr`, `br_upath`, `utoa`, 변수들)은 모두 남김.
- UI 파일 없음 → 종료 메시지 경로는 시험 틀이 항상 UI 를 서빙해서 **실행 시험은 못 함**(소스 읽기와 빌드만 확인).

## 3. 시험 틀 변경 (옛 모양 화면 판독 → 명령 기록·변수 판독)
- 가짜 DOS 가 `X86MV8.BIN`(뱅크 MODB)과 `X86MVUI.BIN`(뱅크 MODU)을 이름으로 구분해 서빙. `mkrom.py` 는 항상 둘 다 넣음.
- `test.tcl`: `TOFF`(키·덤프 시각 밀기, 브라우저 시험 기본 4초), `SNAPT`(br_sel 등 변수 스냅), RELKEYS 시작 신호를 `br_loop` 로.
- 가짜 카트리지 로그 72칸, 같은 TEXT 연속은 처음 `TXTCAP`(기본 7, 긴 이름 시험 40)개만 기록.
- `checkusb.py`·`checkdrv.py`·`checklfn.py`·`checkvid.py`·`checkbr8.py` 에서 옛 모양 화소 판독 삭제 또는 변수·명령 판독으로 교체. 드라이브 창 모양·USB 알림 줄 모양·한글 경로 줄 모양의 화소 판독은 사라짐(SCREEN 6 모양은 `s6test.sh` 가 봄).
- SCREEN 6 경로 줄은 한글 폴더명을 ASCII 로 그림(옛 모양은 TEXT 로 그렸음). 필요하면 UI 모듈에 `VK_PATH` 연결 필요(미구현).

## 4. 시험 결과
- `regress.sh` 실패 0건, `s6test.sh` 통과, `usbtest.sh` 10모드, `drvtest.sh`, `lfntest.sh` 3모드, `foldtest.sh`, `vidtest.sh` 통과.

## 5. 발견한 것 (실기 속도)
- SCREEN 6 목록은 화면을 다시 그릴 때마다 같은 한글 이름의 TEXT 비트맵을 카트리지에 다시 요청함(시험 로그에서 한 폴더에 20개 넘게 반복). 이름 보관(V1.10.0)은 이름 문자열만 보관하고 비트맵은 보관하지 않음. 실기에서 느리면 **비트맵 보관**이 다음 후보.

## 6. 진단정보 스위치 (규칙 5)
- `carttest.inc` 의 `DIAG equ 1` 유지: 재생이 끝난 뒤 안내 줄에 `VVCCFFFFNNNN`. 시험 txt 의 진단정보에 스위치 상태를 적을 것.

## 7. 저장
- H:\msx\msx용프로그램들\X86MV\V1.10.1\ (실행파일 폴더 + 바뀐 소스 + 시험 틀 test 폴더 + 문서). D: 는 집에서 복사.
