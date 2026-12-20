# X86MV 인계 V1.11.0 — MSX 디스크 MP4 를 카트리지가 직접 재생 (X86MSX 8.0.109) (2026-11-03)

프로젝트 8.0 계열 X86MV 방. 시험은 openMSX(C-BIOS)+가짜 카트리지만 했고 **실기(CPC-400, FS-A1WX, turbo R GT)는 확인하지 못했습니다.**

## 1. 바뀐 것
- IDENT 5번째 바이트 **bit5**(0x20) = MSX 디스크 파일 열기 가능. 이 비트가 있을 때만 DOS 목록의 `.MP4` 를 카트리지로 재생. 없으면 예전 안내 `MP4 plays from USB (D key)`, 카트리지가 없으면 `No cartridge: no MP4`.
- `x86mv.asm` `playfile`: DOS 항목이 `.MP4` 이고 카트리지가 있으면 `VC_CAPS & 20h` 를 보고 `VC_PLAYD`(=vc 점프표 +51)로 감.
- `vc.asm` `vc_playd`: `_GETCD`(59h)로 현재 폴더, `_CURDRV`(19h)로 드라이브를 읽어 `\폴더\NAME.MP4` 를 `NMBUF` 에 만들고 **SETPATH(2Ah)** 를 명령 먼저 → 인자(드라이브 0~7 1바이트, ASCII 경로, 0) 순서로 보낸 뒤 기존 OPEN 흐름(`vp_nu`)으로 이어감.
- `vp_t`: 호스트가 DOS(0)이면 OPEN 의 P0,P1 = **FFFDh**, P2,P3 = 0. P4 는 기종별 MP4 SCREEN(V9958 이상 12, V9938 128KB 8, 64KB 5) 그대로.
- 오류 코드 **8**(파일 없음·못 읽음) → `MSX disk file not readable`, **9**(가상 하드 아님) → `Works on virtual hard disks only`. 두 글은 `vc.asm`(`vc_m8`, `vc_m9`)에 있음. 안내 끝에는 V1.10.0 부터 ` c<코드> P4=<SCREEN>` 이 붙음.
- 버전 V1.11.0.

## 2. 한계 (X86MSX 답변서 그대로)
- **가상 하드(폴더 C~H)만** 됨. 플로피 A:·B:, 하드 디스크 이미지, 연결 안 된 드라이브는 코드 9.
- 막 만든 파일은 USB 쪽에 반영(쓰기 2초 뒤)되기 전에 코드 8 일 수 있음. 재생 중 같은 파일에 쓰면 내용이 달라질 수 있음.
- `.m4v`/`.mov` 는 아직 DOS 목록에 안 나옴(목록은 `.MV?`, `.MP4` 만 봄). MV5~MVC 는 기존대로 X86MV8.BIN 이 DOS 에서 읽음.

## 3. 충돌 점검
- vc 모듈 남는 자리 약 80바이트(vc_end BFB6h, 시험 빌드), 본체 prog_end 230Eh.
- NMBUF(7D80h, 100바이트)를 경로 버퍼로 씀: 경로 최대 `\` + 폴더 64 + `\` + 12 = 78바이트로 들어감. 재생 시작 때는 이름 보관·글자 그리기가 NMBUF 를 쓰지 않음.
- **시험 틀 주의**: 가짜 카트리지 코드가 D000h 부터 DFF0h(스택 맨 위)를 넘어서, 코드 크기가 4바이트 이상 바뀌면 스택이 변수(`r_rdd`, `r_left`, `r_cnt`)를 덮어 시험이 깨짐. 그래서 SETPATH 응답 코드는 `IF MSXD` 안에만 넣어 다른 시험의 배치를 그대로 둠. 가짜 카트리지를 키우면 이 현상을 다시 만날 수 있음(스택을 코드 위로 옮기려던 시도는 시험이 더 깨져서 되돌림).

## 4. 시험 (가짜 카트리지, 새 시험 `msxdtest.sh`, `checkmsxd.py`)
- play: SETPATH(드라이브 0, `\D.MP4`) → OPEN(FFFDh, 항목 0) → INFO → PLAY → ESC 때 STOP.
- err8 / err9: OPEN 에 코드 8 / 9 로 답하면 INFO·PLAY 없이 안내에 `MSX disk file not readable c8 P4=12` / `Works on virtual hard disks only c9 P4=12` (안내 글의 메모리 내용을 읽어서 확인 — V1.10.0 의 c/P4 표시도 이로써 확인됨).
- old: bit5 = 0 이면 SETPATH·OPEN 없이 옛 안내.
- `regress.sh` 실패 0건(옛 "MP4 on disk" 시험은 화소 대신 안내 글을 읽도록 바꿈), `s6test.sh` 통과.
- 하위 폴더의 mp4 경로(`\SUB\X.MP4`)와 드라이브 C:~H: 번호는 가짜 DOS 로 확인하지 못했음(소스 읽기만).

## 5. 진단정보 스위치 (규칙 5)
- `carttest.inc` 의 `DIAG equ 1`: 재생이 끝난 뒤 안내 줄 `VVCCFFFFNNNN` 글자. 시험 txt 에 스위치 상태를 적을 것. X86MSX 쪽 진단은 `LogCrumb` 의 `SETPATH drive,len` 과 `OPEN FAIL code,…` 줄.

## 6. 남은 일
- 실기: MSX 디스크 mp4 재생(드라이브·하위 폴더·긴 경로), 코드 8·9 안내, USB2 진입 속도, 메뉴 열었다 닫기(V1.9.9), USB mp4 의 `P4=` 값.
- 하드 디스크 이미지·플로피 지원은 X86MSX 쪽 기능: 요청서 `X86MV_하드이미지MP4_요청서_20261103.md`.

## 7. 저장
- H:\msx\msx용프로그램들\X86MV\V1.11.0\ (실행파일 폴더 + 바뀐 소스 + test 폴더 + 문서). D: 는 집에서 복사.
