# X86MV 인계 V1.11.5 — AVI 오류 코드 11 안내 (X86MSX 8.0.117) (2026-11-03)

시험은 가짜 카트리지만 했고 **실기(CPC-400, FS-A1WX, turbo R GT)는 확인하지 못했습니다.**

## 1. X86MSX 8.0.117 답변 (요청서 `X86MV_USB_AVI걸러내기_요청서`)
1. LIST 걸러내기 8(영상)에 `.avi` 포함(`.mv2 .mp4 .m4v .mov .avi`). 새 비트 없음 → X86MV 변경 없음, USB 목록에 `.avi` 가 보임.
2. 파일 머리가 `RIFF…AVI ` 이면 OPEN 이 **오류 코드 11 = AVI 미지원**(SETPATH+OPEN FFFDh, USB OPEN FFFFh 둘 다). 안내는 `AVI is not supported yet`. (이전: 코드 1)
3. AVI 재생은 아직 못 함. 하려면 AVI 분리기(RIFF/idx1), MJPEG 해독기, 소리(PCM·MP3·AAC) 연결이 새로 필요. 마스터님이 하라고 하시면 MJPEG+PCM(화면 녹화 `X86MSX_0001.avi` 형식)부터 시작. 되면 코드 11 은 그 형식에서 사라짐.
4. MP4 비율(FIT) P8(0/1/2)은 이미 OPEN 의 `fit` 인자로 받음.

## 2. 바뀐 것
- `vc.asm` `vp_er`: 오류 코드 11 → 안내 `vc_mav` = `AVI is not supported yet`. 코드 8 `MSX disk file not readable`, 9 `Drive not readable` 그대로.
- 안내 끝의 ` c<코드> P4=<SCREEN>` 에서 코드가 10 이상이면 한 자리로 잘못 찍히던 것(`c11` → `c;`)을 `ep_n`(두 자리 출력)으로 고침. 안내 버퍼(`dp_tx`, 64바이트) 안: `AVI is not supported yet` 24자 + ` c11 P4=12` 10자.
- 버전 V1.11.5. vc 모듈 남는 자리 약 73바이트.

## 3. 시험
- `msxdtest.sh` 새 모드 `err11`(OPEN 에 코드 11 로 답하면 INFO·PLAY 없이 안내 `AVI is not supported yet c11 P4=12`) 통과. 나머지 모드(재생, m4v, mov, avi, err8, err9, old)와 `regress.sh` 실패 0건, `s6test.sh` 통과.

## 4. 진단정보 스위치 (규칙 5)
- `carttest.inc` 의 `DIAG equ 1` 유지.

## 5. 결정이 필요한 것 (마스터님)
- X86MSX 방이 AVI 재생(MJPEG+PCM 부터)을 시작할지 묻고 있음. 마스터님이 정하시면 X86MV 방에서 X86MSX 방에 회신.

## 6. 저장
- H:\msx\msx용프로그램들\X86MV\V1.11.5\ (실행파일 + 바뀐 소스 + test + 문서). D: 는 집에서 복사.
