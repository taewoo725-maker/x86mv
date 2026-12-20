# X86MV 인계 V1.5.0 — 다른 USB 의 MV2 재생 ([USB] 폴더) — 2026-11-01

저장: D:\에뮬만들기\msx\msx용프로그램들\X86MV\V1.5.0 , H:\msx\msx용프로그램들\X86MV\V1.5.0. 앞 인계: V1.4.2 (X86 Multimedia 맞춤), 요청서 X86MV_USB영상재생_요청서_20261101.md, 규격 X86Multimedia_USB직접접근_규격_V8.0.80 / X86Multimedia_USB영상열기_규격_V8.0.82 (프로젝트 문서).

## 마스터님 요청
"X86MV에서 그 USB의 영상을 재생하게 해야지?"

## 바뀐 것
| 항목 | 내용 | 위치 |
|---|---|---|
| 능력 확인 | IDENT 5번째 바이트(능력) 읽어 vc_caps 에 저장. bit0 + bit1 이 모두 1 일 때만 [USB] 폴더 표시(FFh 는 0 으로 봄) | vc.asm vc_detect, vc_addhost |
| 목록 | 루트 목록에 [USB] 폴더(여분 바이트 FFFEh, [X86 VIDEO] 는 FFFFh). br_host = 2 = USB 모드 | browser.inc br_ret(표시 바이트 하위 값을 A 로 넘김), vc.asm vc_enter |
| 드라이브 목록 | CHANGE(20h) → VOLS(21h) 로 ".." + 드라이브(앞 12글자, 번호는 여분 바이트) | vc.asm vu_vols |
| 폴더 목록 | SEL(22h) → LIST(24h, 8개씩, 걸러내기 2) → ".." + 폴더/MV2(항목 번호는 여분 바이트). 폴더는 CD(23h), 위로는 CD FFFFh. 한도 BR_MAX=250 | vu_dir, vu_ret, vu_up |
| 재생 | 재생 직전 CHANGE 로 USB 가 바뀌었는지 확인 → 바뀌었으면 안내 + 드라이브 목록. 아니면 OPEN(P0,P1 = FFFFh, P2,P3 = 항목 번호, SCREEN 2). 이후 PLAY/PAUSE/SEEK/VOL/POS/OVL 은 기존 그대로 | vc_playh(vp_nu~) |
| 안내 | br_note 로 목록 아래 줄에 "USB changed: choose the drive again" / "USB not available" | vc.asm vc_mchg, vc_mgone |
| 부수 수정 | X86 VIDEO 라이브러리 목록이 BR_MAX(250)를 넘으면 메모리를 넘던 문제(1024개까지 읽음) 수정 | vc.asm vl_n |
| 시험 틀 | 가짜 카트리지에 USB 명령(env USBT=1, USBCHG=1) 추가, test\usbtest.sh + checkusb.py (MODE=play/chg/dir), regress.sh 에 3개 추가 | test\rt.asm, mkrom.py |

## 충돌 확인
- 카트리지 모듈 vc.asm 은 2720바이트 자리 중 약 1530바이트만 쓰게 되어 USB 모듈을 따로 만들 필요가 없었음(앞서 "자리가 꽉 찼다"고 한 것은 잘못이었음). 본체 코드 변화는 br_ret 의 표시 바이트 처리뿐.
- 카트리지가 옛 판이거나 USB 영상 능력이 없으면 목록 동작은 V1.4.2 와 똑같음.

## 시험
전체 회귀 FAIL 0(28개 통과, 기존 25 + USB 3). 가짜 카트리지의 로그와 화면으로 확인. **실제 카트리지·실제 USB 는 확인하지 못함.**

## 못 한 것 / 주의
- 실기 확인(DPC-200, CPC-400, FS-A1WX, turbo R GT)은 마스터님 몫. 규격이 8.0.80 의 FAT/FAT32 중심이고 exFAT/NTFS 는 PC 마다 다름.
- 이름은 앞 12글자만, 한글 등은 '?' 로 보임(글꼴이 영문뿐). 한 폴더 250개 한도. 드라이브 이름은 12글자까지라 "Drive 2 MUSI" 처럼 잘림(번호와 앞부분으로 구분).
- 폴더를 나올 때 이전 선택 위치는 기억하지 않음(맨 위로). 목록 머리의 경로 줄은 USB 경로가 아니라 DOS 경로("A:\")를 그대로 보임.
- 재생 중 USB 를 뽑았을 때의 동작은 규격(오류 비트 → 목록으로 복귀)대로 짰지만 가짜 카트리지로는 시험하지 못함.
- 빌드: python3 build.py, COM 19,712바이트.
