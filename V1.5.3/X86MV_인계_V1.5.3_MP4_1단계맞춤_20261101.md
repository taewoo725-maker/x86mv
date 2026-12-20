# X86MV 인계 V1.5.3 — X86MSX 8.0.90 MP4 1단계에 맞춤 (재생은 아직 안 됨) — 2026-11-01

앞 인계: V1.5.2 (한글·긴 이름). 근거: X86MSX 답변서 `X86MV_MP4재생_답변서_V8.0.90_1단계_20261101.md` (요청서 `X86MV_MP4재생_요청서_20261101.md` 에 대한 답).

## 8.0.90 에서 된 것 / 안 된 것
- 됨: 영상 LIST 에 .mp4 .m4v .mov(능력 bit3 일 때), USB LIST 걸러내기 8(영상), OPEN P4 = 2·5~8·10~12, USB OPEN 도 P4≠2, OPEN 오류 코드(25h 1바이트 1~7), INFO(mp4 구조 읽기).
- 안 됨: **mp4 재생(해독기는 2단계)**. 그래서 IDENT 5번째 바이트 bit3 은 기본 0(값 07h). `X86MSX.INI` 의 `Mp4Test=1` 일 때만 bit3=1(0Fh), mp4 가 목록에 나오고 열면 오류 코드 5.
- 마스터님이 "롬팩이 꽂혀 있는데도 mp4 가 안 나온다"고 하신 이유 = 기본값에서는 bit3=0 이라 카트리지가 mp4 를 목록에 주지 않기 때문(해독기가 없어서).

## X86MV 가 바꾼 것 (bit3=0 이면 V1.5.2 와 동일)
| 항목 | 내용 | 위치 |
|---|---|---|
| USB 목록 걸러내기 | bit3=1 이면 8, 아니면 2. 한 줄 이름 조회(LIST 1개)도 같은 값(항목 번호가 걸러낸 목록 기준) | vc.asm vd2_fl, vk.asm vk_f |
| USB OPEN SCREEN | bit3=1 이면 mp4 는 설정의 MP4 SCREEN, MV2 는 2. bit3=0 이면 USB 는 2 고정 | vc.asm vp_s |
| OPEN 오류 | 상태 bit3 → 25h 에서 코드 읽기 → vk_err 가 메시지를 골라 목록 아래 줄에 표시. 모르는 코드는 일반 안내(m_open) | vc.asm vp_er, vk.asm vk_err |
| 메시지 | 1 Cannot read the file · 2 No video track in the file · 3 Video codec not supported · 4 Video profile or size not supported · 5 MP4 decoder not ready yet · 6 This SCREEN cannot play MP4 · 7 Fragmented MP4 not supported | vk.asm vk_e1 |
| 버전 | V1.5.3 | x86mv.asm, browser.inc |

## 충돌 확인
- 걸러내기 값 8 은 X86MSX 가 정한 값(요청서의 3 은 이미 소리+영상 조합이라 쓸 수 없음). X86MV 는 bit3 가 켜졌을 때만 8 로 부름 → 옛 카트리지·bit3=0 은 영향 없음.
- 메모리: vc 모듈 끝 BFF5h(PROD, 여유 11바이트 — 거의 가득), vk 끝 7A43h(VKLEN 600h 중 약 0x243 바이트 사용), COM 21,248바이트, prog_end 27DCh(여유 36). vc 에 더 넣을 일이 생기면 vk 쪽으로 옮겨야 함.

## 시험
- test\usbtest.sh MODE=mp4 (가짜 카트리지 MP4T=1: caps 0Fh, V.MP4, mp4 OPEN → 오류 코드 5): LIST 걸러내기 8, OPEN(P0,P1=FFFFh, P4≠2), 안내 줄이 바뀜. 화면으로 "MP4 decoder not ready yet" 확인.
- 전체 회귀(strict.sh) 34개 문제 없음.
- **못 한 것**: 실제 X86MSX 8.0.90 카트리지(Mp4Test=1)로 확인, 시험 기종 4종 실기. 가짜 카트리지는 포트를 거치지 않아 오류 코드 읽기 순서(상태 → 25h)는 규격대로 짰지만 실제 포트로는 확인 못 함.

## 이어서 (카트리지 2단계 뒤)
mp4 가 실제로 열리면: SCREEN 설정별 재생 확인, SEEK 동작(키프레임), 32비트 위치(약 72분 넘는 영상), 15 fps 를 못 맞출 때의 동작 확인.
