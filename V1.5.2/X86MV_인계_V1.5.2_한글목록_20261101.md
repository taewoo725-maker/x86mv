# X86MV 인계 V1.5.2 — 목록의 한글·긴 이름 (글자 그리기 8.0.88 + 긴 이름 UTF-8 8.0.89), 줄 높이 16

## 한 일
- 목록 줄 높이 8 → 16 픽셀 (한 화면 9개, 타일 줄 2개). SCREEN 2 유지.
- USB 파일·폴더 이름에 영문 밖 글자(UTF-8)가 있으면 카트리지 TEXT 30h 로 그림 (IDENT caps bit2 일 때만). DOS 이름은 아래 긴 이름(LFN)이 없으면 내장 글꼴.
- 새 모듈 vk.asm (7600h, 길이 0600h): vk_draw(USB) / vk_dos(DOS). 비트맵은 BMBUF(7C80h)에서 목록 줄 패턴에 OR (x=14, 폴더 20).
- 고침: USB 명령 파라미터 순서(명령 먼저, 값은 낮은 바이트부터), "D:DRIVE" 안내가 지워지던 문제.

## 긴 이름 (LFN) — 8.0.89 규격과 맞춤
- USB: 이름이 12글자를 넘으면(영문도) 목록 기록의 bit7 표시 → vk_draw 가 카트리지에서 이름 전체를 받아 TEXT 30h 로 그림.
- DOS: 목록 줄마다(".." 제외) vk_dos: _GETCD(59h) 로 폴더 → 소리 포트 07h LFN_PATH ("\폴더\8.3이름", 00h) → 0Dh → 길이 + UTF-8 → 8.3 이름과 다르면 vk_t0(TEXT 그리기). IDENT(00) 5번째 바이트 bit3(8.0.89: 09h/0Bh) 있을 때만(처음 한 번 확인, vk_lf). 길이 0 = 8.3 그대로/못 찾음 → 전처럼.
- 규격: X86Multimedia 긴이름 UTF-8 답변서 8.0.89 (소리 0Dh). 폴더 이름도 같은 방법. 폴더 전체 이름 묶음(0Eh LFN_DIR)은 아직 없음 → 줄 속도가 문제면 요청 예정.
- 목록은 8.3 이름순 그대로(긴 이름으로 정렬하지 않음). 경로 줄(USBn:\폴더)·재생 중 제목은 아직 영문 글꼴.
- 메모리: vk 모듈 VKLEN 0600h(7600h~7BFFh), NMBUF 7C00h, BMBUF 7C80h. COM 21,248 B, prog_end 27DCh(여유 36), vc 끝 BFDDh(여유 35).
- 시험 하네스: COM 꼬리 임시 자리 C000h → 8000h (shim.asm, rt.asm r_start).
- 시험: test\lfntest.sh(on/off), usbtest.sh MODE=lg, 가짜 소리 카트리지 fkl_cmd/fkl_wr/fkl_rd (rt.asm, LFNT=1 일 때 IDENT bit3).

## 글자 모양 (영문은 내장 6x8)
- 마스터님 결정: 영문은 전부 내장 6x8 글꼴. 이름 줄을 80h 미만(ASCII)은 gtext 로, 80h 이상 묶음(한글)은 TEXT 30h 로 나눠 그려 이어 붙임(vk.asm vk_t0). x 는 gt_x 로 이어 가고 240 에서 멈춤, 폴더는 "[" "]".
- 시험 기대값이 바뀜: TEXT 는 한글 묶음 길이만큼(예 "한글.MV2" → 6바이트 1번). 영문 긴 이름은 TEXT 없이 내장 글꼴.
- 요청서: X86MV_MP4재생_요청서_20261101.md (카트리지가 mp4 를 목록에 주고 열게).

## 정직한 고지
- V1.5.0, V1.5.1 은 USB 명령에 값을 먼저 보냄 → 실제 카트리지에서 안 됐을 수 있음. 가짜 카트리지가 이 순서를 못 잡았음. 이번에 가짜 카트리지도 "명령 먼저, 지연 실행"으로 바꿈.
- V1.5.1 회귀가 초록이었지만 "0 of 4 compares PASS" 를 못 잡은 것. 이번에 strict.sh 추가.

## 메모리 지도
코드 0100–27DC(여유 36B), 폰트·COM 4000–5000(COM 은 5300h 까지: vk 이미지가 5000h 를 넘음, 5000h 표는 start 뒤에 만들어서 겹쳐도 됨), 목록 6000–6F9F, DPS 7000–757F(팝업·드라이브 기억), vk 7600–7BFF, NMBUF 7C00(이름 100B), BMBUF 7C80(≤29x12B), BR_FIB 7F00, BUF 8000–BFFF, vc BMBASE B560(끝 BFDD, 여유 35B), OVB C000.
목록 기록 16B: [종류][이름13][예비2]. USB 항목 예비 = 카트리지 항목 번호, 상위 바이트 bit7 = 이름에 비ASCII 있음.

## 제한
이름 100바이트, 폭 한계 226/214, USB 경로 기억 4단계, 재생 중 제목 한글 미지원, 실기 미확인.

## 시험
test\usbtest.sh (play/chg/dir/kr/lg), lfntest.sh (on/off), drvtest.sh, strict.sh(회귀 전체, N of M 불일치도 문제로 표시). 빌드: python3 build.py (pasmo 필요). 
