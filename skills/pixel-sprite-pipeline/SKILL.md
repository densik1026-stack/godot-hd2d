---
name: pixel-sprite-pipeline
description: PixelLab(api.pixellab.ai)로 만든 AI 픽셀 스프라이트를 Godot 4 HD-2D 게임에 넣을 수 있는 상태로 만든다 — PixelLab REST v2·MCP 사용 순서(pixflux/bitforge 생성, 스타일 참조, 방향·시점 지정, rotate·8방향, 뼈대·텍스트 애니메이션, 인페인팅, 크기 제한, 투명 배경, 크레딧 아끼기), 후처리(알파 이진화, 공용 팔레트 양자화와 프레임 간 팔레트 통일, 고아 픽셀 제거, 발 기준선·캔버스 통일, 8방향 일관성, selout 외곽선 규칙), Godot 임포트(시트 규격, SpriteFrames 자동 생성, Nearest·밉맵 끔·Lossless·Detect 3D 끔, Sprite3D/AnimatedSprite3D pixel_size 텍셀 밀도 통일, alpha cut), AI 픽셀아트 결함표와 검수 체크리스트(혼합 해상도, 안티에일리어싱 잔재, 색 흔들림). 자체 테스트가 있는 Pillow 후처리 스크립트 포함. Use when 사용자가 "PixelLab", "픽셀랩", "스프라이트 생성", "AI 스프라이트", "스프라이트 시트", "팔레트 양자화", "색이 깜빡여/흔들려", "스프라이트가 흐려", "픽셀 크기가 안 맞아", "발 위치가 튀어", "8방향 스프라이트 만들기", "SpriteFrames", "스프라이트 임포트", "pixel_size", "스프라이트 검수"를 말할 때. 모션 타이밍은 character-animation, 텍셀 외곽선 셰이더는 pixel-outline, 3D 위 스프라이트 지터·카메라는 godot-hd2d와 함께 쓴다.
---

# 픽셀 스프라이트 파이프라인 (PixelLab → 후처리 → Godot)

> Verification: 2026-12-10 `scripts/sprite_post.py --selftest` PASS(Python 3, Pillow 13.0.0, 경고를 에러로 승격한 상태) + 합성 프레임 4장으로 CLI 실행, 출력 시트를 열어 확인. **PixelLab 공식 문서는 직접 읽지 못했다**(이 세션에서 api.pixellab.ai·www.pixellab.ai 네트워크 차단) — API 내용은 검색 요약이고 유료 호출은 0회. Godot 코드는 실행 검증 안 함(이 머신에 Godot 없음). 상세: [99](references/99-uncertainties.md).

결과물: 한 캐릭터의 모든 방향·애니메이션이 **같은 팔레트, 같은 캔버스, 같은 발 위치, 같은 텍셀 크기**이고, 알파는 0/255뿐이며, Godot에서 흐려지지 않는다.

## 원칙 여섯 줄
1. **생성물은 원재료다.** 그대로 게임에 넣지 않는다. 항상 `sprite_post.py`를 거친다.
2. **기준 한 장 → 거기서 파생.** 방향·애니메이션을 글로 따로따로 생성하지 않는다(디자인이 표류한다). rotate·참조·인페인팅으로 만든다.
3. **팔레트는 캐릭터당 하나, 묶음 전체에서 한 번에 뽑는다.** 프레임별 양자화가 색 깜빡임의 원인이다.
4. **발 중앙이 `(W/2, H−1)`.** 모든 프레임이 같은 캔버스. 애니메이션 안의 상대 이동(점프·런지)은 보존한다.
5. **텍셀 크기는 게임 전체에서 하나.** `pixel_size` 상수 하나, `scale == 1`. 크게 만들려면 더 크게 그린다.
6. **크레딧은 돈이다.** 사용자가 요청했을 때만, 작은 한 장으로 시험한 뒤, 호출 인자를 저장하고 생성한다.

## 흐름
| 단계 | 할 일 | 문서 |
|---|---|---|
| 0 | 스펙 다시 읽기(`/v2/llms.txt`), 키·잔액 확인. 규격 정하기: 캔버스(예 64×64), 색 수(12~16), `pixel_size`, 외곽선 방식 | [01](references/01-pixellab-api.md) 1.1 |
| 1 | 기준 장 1개 생성: `no_background: true`, `view`·`outline`·`shading`·`detail` 고정 | 01 문서 1.4 |
| 2 | 기준 장 후처리 → 팔레트 확정 | [02](references/02-postprocess.md) 2.3 |
| 3 | 8방향: rotate / 8-rotations / MCP `create_character(n_directions=8)` | 01 문서 1.5, 1.6 |
| 4 | 8방향 검수(높이·좌우·광원·대각선) | 02 문서 2.6 |
| 5 | 애니메이션: idle·walk 먼저. 방향마다 같은 프레임 수 | 01 문서 1.6 |
| 6 | 묶음마다 `sprite_post.py --palette … --canvas …` | 02 문서 2.7 |
| 7 | 결함표로 검수, 버릴지 고칠지 결정 | [04](references/04-defects-checklist.md) |
| 8 | Godot 임포트 설정, SpriteFrames 생성, 프레임 길이 입력 | [03](references/03-godot-import.md) |
| 9 | 게임 속도로 재생해 확인 | 03 문서 3.6 |

## 빠른 시작: 이미 받은 생성물을 게임에 넣기
```bash
S=<이 스킬>/scripts/sprite_post.py
python3 $S --selftest                                   # 환경 확인 (Pillow 필요)
python3 $S raw/hero_s_idle_*.png --check                # 무엇이 틀렸나 (고치지 않음)
python3 $S raw/hero_s_idle_*.png --out out/hero/s_idle --colors 16 --canvas 64 64
python3 $S raw/hero_e_walk_*.png --out out/hero/e_walk --palette out/hero/s_idle/sheet.png --canvas 64 64
python3 $S raw/hero_rot_*.png    --out out/hero/rot    --palette out/hero/s_idle/sheet.png --canvas 64 64 --align each --cols 8
```
그다음 `sheet.png`들을 `res://sprites/hero/hero_<방향>_<애니>.png`로 복사 → 03 문서 3.2 임포트 설정 → 3.5 스크립트로 SpriteFrames.

✔ Success: 보고서 `after`에서 `semi_transparent_px 0`, `orphan_px 0`, `sizes_equal true`, `baseline_rows`가 값 하나(점프 없는 애니), `colors_union ≈ colors_in_every_frame`. Godot에서 다른 스프라이트 옆에 세웠을 때 픽셀 크기가 같다.

## sprite_post.py 옵션
| 옵션 | 기본 | 의미 |
|---|---|---|
| `--check` | — | 고치지 않고 프레임별 `semi_transparent_px`, `colors`, `orphan_px`, `pixel_scale`, 전체 `colors_union`/`colors_in_every_frame`/`baseline_rows`/`sizes_equal` 출력 |
| `--cell W H` | — | 입력이 시트일 때 칸 크기(낱장이면 생략) |
| `--colors N` | 16 | 묶음 전체에서 뽑는 공용 팔레트 색 수 |
| `--palette F` | — | 고정 팔레트(PNG의 모든 색 또는 Lospec `.hex`). 주면 `--colors` 무시 |
| `--merge D` | 10 | RGB 거리 D 이하의 색을 먼저 하나로(0 = 끔) |
| `--canvas W H` | 입력 최대 크기 | 출력 캔버스. 내용이 넘치면 자르지 않고 에러 |
| `--margin N` | 1 | 발 아래 여백 px |
| `--align group\|each` | group | group = 묶음 전체 같은 이동량(애니메이션), each = 프레임마다(회전본·낱장) |
| `--alpha-threshold N` | 128 | 이 값 이상만 불투명 |
| `--keep-orphans` | — | 외톨이 픽셀을 지우지 않음 |
| `--cols N` | 한 줄 | `sheet.png` 가로 칸 수 |

## 증상 → 원인 → 고칠 곳
| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 재생 중 옷·피부 색이 깜빡임 | 프레임마다 미세하게 다른 색 / 프레임별 양자화 | 묶음 전체를 한 번에 `--colors` 또는 `--palette` (02 문서 2.3) |
| Godot에서 스프라이트가 흐림 | `texture_filter` 기본값(Linear Mipmap), 또는 Detect 3D가 자동으로 VRAM 압축+밉맵을 켬 | 03 문서 3.2, 3.3 |
| 캐릭터마다 픽셀 굵기가 다름 | `pixel_size`/`scale`이 제각각, 또는 확대본을 그대로 넣음 | 03 문서 3.4, `--check`의 `pixel_scale` |
| idle↔walk·방향 전환 때 발이 튐 | 캔버스·기준선 불일치, `offset` 누락 | `--canvas` 통일, 02 문서 2.4, `offset.y = H/2 − 1` |
| 애니메이션에서 점프가 사라지고 발이 미끄러짐 | 애니메이션에 `--align each`를 씀 | `group` |
| 가장자리에 밝은 테두리·반투명 띠 | 안티에일리어싱 잔재 | 알파 이진화(자동), 임계값 조정 02 문서 2.1 |
| 그림자가 네모, 캐릭터 뒤가 잘려 보임 | `alpha_cut` Disabled | `ALPHA_CUT_DISCARD` |
| 캐릭터만 만화처럼 뜸 | 순검정 외곽선 vs 배경의 selout | 02 문서 2.5 |
| 텍셀 외곽선이 프레임 가장자리에서 잘림 | 캔버스 여백 0 | `--margin 1` + 좌우·위 1텍셀(캔버스 키우기) |
| 방향마다 다른 사람 같음 | 방향별로 글 생성 | 기준 장에서 rotate (01 문서 1.5) |
| 배경이 칠해져 나옴 | `no_background` 기본 false | `true`로 |
| API 422 | 크기 제한(넓이 최소 32×32, 요금제 상한), enum 철자 | 01 문서 1.3, 1.4 → 스펙 재확인 |
| 팔레트가 비슷한 색으로 가득 | 색 흔들림이 칸을 먹음 | `--merge`(기본 10) 유지, `--colors`↓ |

## 파일
- [scripts/sprite_post.py](scripts/sprite_post.py) — 알파 이진화 → 고아 픽셀 → 공용 팔레트 → 캔버스 정렬, `--check`, `--selftest`
- [01 PixelLab API: 표면, 엔드포인트 지도, 파라미터, 일관성, MCP 흐름](references/01-pixellab-api.md)
- [02 후처리: 팔레트, 고아 픽셀, 기준선, 외곽선, 8방향 확인](references/02-postprocess.md)
- [03 Godot 임포트: 시트, 임포트 설정, Sprite3D, 텍셀 밀도, SpriteFrames](references/03-godot-import.md)
- [04 결함표와 검수 체크리스트](references/04-defects-checklist.md)
- [99 확인 못 한 것](references/99-uncertainties.md)

## 하지 말 것
- 사용자 요청 없이 생성 호출(크레딧). 스펙을 안 읽고 01 문서의 파라미터 이름을 그대로 믿기(검색 요약이다).
- API 키를 코드·저장소·채팅에 적기.
- 픽셀아트를 Bilinear/Lanczos로 리사이즈, 정수배가 아닌 확대·축소, `scale`로 크기 맞추기.
- 프레임별·방향별로 따로 팔레트 뽑기, 자동 디더링.
- 외곽선을 텍스처에 구워 놓고 `outline_sprite()`도 켜기(이중선). 참고: `outline_sprite()`를 붙인 스프라이트는 unshaded가 된다(pixel-outline 05 문서).
- 확대 화면만 보고 합격시키기. 게임 속도 재생으로 색 깜빡임·윤곽 끓음을 본다.

## Source
직접 읽은 글은 없다(대상 호스트 차단). 아래는 WebSearch 결과 요약으로만 접한 것이며, 01 문서에 항목별로 [공식요약]/[제3자]/[기억]을 붙였다.
- 공식(요약으로만): https://api.pixellab.ai/v2/llms.txt , https://api.pixellab.ai/v2/openapi.json , https://api.pixellab.ai/v1/docs , https://api.pixellab.ai/mcp/docs , https://www.pixellab.ai/pixellab-api , https://www.pixellab.ai/docs/tools/rotate , https://www.pixellab.ai/docs/tools/create-8-rotations-pro , https://www.pixellab.ai/docs/tools/create-image-flux , https://www.pixellab.ai/docs/ways-to-use-pixellab , https://github.com/pixellab-code/pixellab-mcp , https://github.com/pixellab-code/pixellab-python , https://github.com/pixellab-code/pixellab-js
- 제3자(요약으로만): https://github.com/Shilo/pixellab-pip (크기 제한 탐침, 뼈대·템플릿 애니메이션 조사), https://github.com/railstracks/animus-package-pixellab (v1 경로 표), https://mcp.so/servers/pixellab-mcp
- 후처리 규칙·스크립트·Godot 설정은 이 스킬에서 새로 작성(코드 복사 없음). 수치(merge 효과, 리사이즈가 만드는 색 수)는 `--selftest`와 합성 프레임 실행 결과. 외곽선 규칙은 pixel-outline 02 문서, 발 기준 offset은 character-animation 03 문서 3.4.
