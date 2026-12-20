# X86MV 인계 V1.9.8 — 카트리지 영상 명령을 "명령 먼저, 인자 나중"으로 — 2026-11-03

저장: `X86MV\V1.9.8` (바뀐 소스 + `실행파일` + 문서 + 시험용 가짜 카트리지). 앞 인계: V1.9.7. 회사라 H: 에만 저장.

## 계기
X86MSX 방 답변서 `X86MV_USB영상OPEN길이0_답변서_V8.0.107_20261103.md`(프로젝트): 영상 OPEN 은 **24h 에 11h 를 먼저 쓰고, 26h 에 인자 12개를 그 뒤에 써야** 실행됨. 인자를 먼저 쓰고 11h 를 나중에 쓰면 11h 를 쓰는 순간 인자 번호가 0 으로 돌아가 인자가 0개가 되어 **아무 일도 안 일어나고 오류 비트도 안 켜짐** → INFO 길이 0. 보고된 증상과 정확히 같음.

## 원인 (소스 확인)
- vc.asm 의 영상 명령(OPEN 11h, SEEK 06h, VOL 07h, OVLON 0Eh, X86 VIDEO 폴더 LIST 10h)은 처음부터 "인자를 쓰고 명령을 마지막에" 순서였음. USB 명령(20h~30h)과 글자 그리기(30h)만 명령 먼저였음.
- 시험용 가짜 카트리지가 인자 먼저 방식으로 만들어져 있어 이 오류를 시험이 잡지 못했음(내 점검 부족).

## 바뀐 것
| 항목 | 내용 | 위치 |
|---|---|---|
| OPEN | 11h 를 먼저, 이어 P0~P11 | vc.asm vp_t |
| SEEK / VOL / OVLON / 폴더 LIST | 명령 먼저 | vc.asm vc_seek, vc_vol, vu_s 뒤 OVLON, vl_get |
| CHANGE 제거 | V1.9.3 의 "LIST 뒤 CHANGE" 삭제(답변: 필요 없음) | vk.asm vk_mv |
| 길이 0 | STOP(05h) 후 "Cannot read the file" | vc.asm vp_ok |
| 가짜 카트리지 | 영상 명령(06,07,0E,10,11)도 USB 명령처럼 인자가 온 뒤(결과·상태를 읽을 때) 실행 | test\rt.asm |
| 버전 | V1.9.8 | x86mv.asm, browser.inc |

## 충돌 확인
- vc 모듈 자리가 0바이트(vc_end = C000h). 다음 기능 전에 정리 필요.
- 옛 카트리지가 "인자 먼저"를 기대했다면 이제 안 맞지만, 현재 X86MSX(8.0.107)는 명령 먼저로 확인됨.
- 다른 곳(m8.asm 의 소리 카트리지 명령 `c_cmd`)은 소리 포트 방식이라 이번 변경 대상이 아님.

## 시험
regress.sh 전체 FAIL 0, s6test.sh PASS, usbtest 각 모드(play, mv, mvc, mp4, lg, krpath, krplay, dir, chg) PASS. 못 한 것: 실제 카트리지·USB, 실기(CPC-400, FS-A1WX, turbo R GT).

## 마스터님이 확인해 주실 것
1. 머리글이 V1.9.8 인지, USB 2 의 MV2 / MV5 / MP4 가 재생되는지.
2. 안 되면 아래 줄 글자("Cannot read the file" 또는 12글자). 그래도 안 되면 X86MSX 방 답변대로 진단 > 스위치 탭에서 LogCrumb 을 켜고 USB 루트 `LOG\CRUMB.TXT` 를 보내 주세요.
3. 재생된 뒤 USB 에서 C: 로 나와 MV2~MVC 가 되는지.
