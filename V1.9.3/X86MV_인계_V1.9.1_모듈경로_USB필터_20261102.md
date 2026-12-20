# X86MV 인계 V1.9.1 — X86MV8.BIN 경로, USB 필터에 MV2 항상 포함 (2026-11-03)

## 마스터님 보고
1. MV5 이상을 열려고 하면 "X86MV8.BIN not found".
2. 다른 USB 에서는 목록에 MV5 이상은 보이는데 MV2 는 안 보임.
3. "mv2~mvc 실행 안 됨" (어느 쪽인지·화면 문구는 아직 모름 → 확인 필요).
4. (앞서) 새로 꽂은 USB 에서 폴더는 보이는데 그 안의 mp4 가 안 보임.

## 원인과 고침
| 증상 | 원인 | 고침 |
|---|---|---|
| X86MV8.BIN not found | mod_load 가 PROGRAM 환경변수의 폴더를 쓰는데, DOS 가 이를 안 주면 파일 이름만 열어 "현재 폴더"에서 찾음. 브라우저가 폴더를 옮긴 뒤에 MV8 모듈을 읽으므로 실패 (X86MVUI.BIN 은 시작 때 읽어 성공) | mb_make: 첫 모듈 읽기 때(폴더를 옮기기 전) 모듈 폴더를 6FA0h(BR_ENT 뒤 64바이트)에 "X:\dir\" 로 저장, 이후 항상 전체 경로로 읽음 |
| USB 에 MV2 없음 | br_filt 가 caps & 18h 를 그대로 필터로 씀. bit3 없이 bit4(MV5~MVC)만 켜진 카트리지는 16 → MV2 제외 | bit3 가 없으면 필터에 2 를 더함(16 → 18). A 키(모든 파일)는 거기에 7 을 더함 |
| USB 에 mp4 없음 | 카트리지 IDENT bit3(MP4)이 꺼져 있으면 X86MV 가 mp4 필터(8)를 안 씀. 위 2번과 같은 카트리지 상태(MP4 끔 + MV5~MVC 켬)로 보임 = X86MSX.INI 의 Mp4Test=0 | 코드 변경 없음. INI 에서 Mp4Test 를 지우거나 1 로 (X86MSX 8.0.93 이상 기본 켬) |

## 시험
regress.sh 전체 PASS (openMSX C-BIOS 가짜 카트리지/가짜 DOS). 못 한 것: 실기(CPC-400, FS-A1WX, turbo R GT), 실제 X86MSX 카트리지와 USB, PROGRAM 이 비어 있는 실제 DOS(가짜 DOS 가 PROGRAM 을 주지 않아 "현재 폴더" 경로로 시험됨).

## 남은 질문
- "mv2~mvc 실행 안 됨": DOS 디스크인지 USB 인지, 화면에 나오는 문구, X86MSX 버전과 INI(Mp4Test) 값.
