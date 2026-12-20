# X86MV 인계 V1.11.2 — 코드 9 안내 "Drive not readable" (X86MSX 8.0.114 최종) (2026-11-03)

시험은 가짜 카트리지만 했고 **실기(CPC-400, FS-A1WX, turbo R GT)는 확인하지 못했습니다.**

## 1. 바뀐 것
- X86MSX 8.0.114: 마스터님 결정으로 막지 않고 다 됨. 8.0.109~113 의 범위 제한과 코드 10 은 모두 취소. 지원: A:·B: 플로피 이미지(FAT12/16), C: 이후 가상 하드(없으면 하드 이미지의 FAT12/16/32 볼륨).
- 오류 코드 9 = 읽을 수 없는 드라이브 → 안내 `vc_m9` = `Drive not readable`(전 버전의 "Works on virtual hard / FAT16 image only" 는 맞지 않아 삭제). 코드 8 = `MSX disk file not readable`. 안내 끝에는 ` c9 P4=12` 처럼 코드와 SCREEN 이 붙음.
- 버전 V1.11.2. X86MV 는 드라이브를 가리지 않고 SETPATH+OPEN 을 보내므로 전송 코드는 변경 없음.

## 2. MSX1 / MSX-DOS1
- 마스터님 확인 요청: "MSX1, MSX-DOS1 에서는 X86MV 를 실행하면 안 된다는 메시지". **이미 구현됨(변경 없음)**: MSX1 이면 `MSX2 or later is required`, MSX-DOS1 이면 `MSX-DOS2 or Nextor is required` 를 보이고 DOS 로 나감. `regress.sh` 의 `[MSX1]`, `[DOS1 answer]` 시험이 통과.

## 3. 시험
- `msxdtest.sh` 4모드(재생, 오류 8, 오류 9 = `Drive not readable`, bit5=0 구형 카트리지), `regress.sh` 실패 0건, `s6test.sh` 통과.

## 4. 진단정보 스위치 (규칙 5)
- `carttest.inc` 의 `DIAG equ 1` 유지. X86MSX 쪽 진단: `LOG\CRUMB.TXT` 의 `SETPATH drive,len`, `OPEN FAIL code,…`.

## 5. 한계 (X86MSX 답변서)
- BPB 없는 옛 MSX-DOS1 디스크는 코드 9, 하드 이미지는 섹터 단위라 느릴 수 있음, 드라이브 글자와 파티션 대응은 Nextor 설정에 따라 다를 수 있음, 4K 는 코드 4.

## 6. 남은 일 (실기)
- MSX 디스크 mp4 재생(플로피, 가상 하드, 하드 이미지, 하위 폴더), 코드 8·9 안내, USB2 진입 속도, 메뉴 열었다 닫기, USB mp4 안내 끝의 `P4=` 값.

## 7. 저장
- H:\msx\msx용프로그램들\X86MV\V1.11.2\ (실행파일 + 바뀐 소스 + test + 문서). D: 는 집에서 복사.
