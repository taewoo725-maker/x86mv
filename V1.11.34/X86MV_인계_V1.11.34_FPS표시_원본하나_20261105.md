# X86MV 인계 V1.11.34 — MV2 FPS 표시 + 표시줄 숫자·아이콘 원본 하나 (20261105)

## 한 줄 요약
(1) MV2 새 모양에서도 F 키 FPS 숫자가 나온다. (2) 표시줄의 숫자와 아이콘을 `mvbar_spec.py` 한 파일에 모았다. 완성 파일(COM·OVL 4개)은 원본 모으기 전후 **바이트 동일**(md5 비교).

## 이전 → 이후
| 항목 | V1.11.33 | V1.11.34 |
|---|---|---|
| MV2 FPS | 새 모양에서 안 나옴 | 줄 1, 칸 16~19 검정 바탕 흰 숫자 (켰을 때만) |
| 배치 숫자·아이콘 원본 | gen31.py, mkbar6.py, 에뮬레이터 mmbar.c 에 따로 | mvbar_spec.py 하나 (X86MV 두 생성기 + 에뮬레이터 헤더 생성) |
| 글꼴 사본 | 본체 폴더와 s6/ 에 2벌 | 본체 폴더 1벌 (s6/ 사본은 어디서도 안 쓰여 삭제) |
| 색 고르기 규칙 | 어셈블리/C 따로, 확인 없음 | 시험/pickh.c + 에뮬레이터 barpicktest (300 팔레트, 다름 0) |

## 바뀐 파일 / 영향
ui.inc(m2_fps), browser.inc(제목), build.py(버전), gen31.py·mkbar6.py(원본에서 읽음), mvbar_spec.py(신규), 시험/pickh.c(신규), s6/galmuri7_6x8.inc(삭제).
영향: FPS 키를 눌렀을 때 MV2 새 모양 화면뿐. 나머지는 바이트 동일. MV5/8/C·옛 MV2 영향 없음(파일 동일).

## 원본 바꾸는 법
mvbar_spec.py 수정 → `python3 build.py` (Z80 쪽) → 에뮬레이터 쪽은 `python3 mvbar_spec.py --emu <에뮬레이터>/src/mmbar_layout.h`.

## 시험 / 남은 것
- 시험: 원본 모으기 전후 X86MV.COM·X86MVM.OVL·X86MVUI.OVL·X86MVST.OVL md5 동일. FPS 화면 PNG(시험/). 실기 미확인(dpc-200, cpc-400, FS-A1WX, turbo R GT).
- 남은 것(계획서 6·7단계, 필요할 때만): mmvid.c 긴 줄 정리·분리, 본체 바이트 확보. 아이콘 3곳 중 본체 uidata.inc(MV2 타일 아이콘)는 그림 방식이 달라 아직 원본에 안 묶음.
