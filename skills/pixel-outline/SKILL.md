---
name: pixel-outline
description: Godot 4(Forward+) HD-2D 게임의 건물·소품 테두리를 다듬는다 — 깊이/노멀 후처리 외곽선(실루엣 + 내부 접힘선), 볼록 모서리 하이라이트, selout 색 규칙(검은 선 대신 접한 면보다 한 단계 어둡게, 조명 받는 쪽은 밝게), 먼 거리·비스듬한 바닥의 가짜 선과 지글거림 제거(평면 연장 + 깊이 비례 임계값), 선 두께 1px 고정과 해상도·스프라이트 텍셀 맞춤, 픽셀화(SubViewport) 있을 때/없을 때, 원근·직교 카메라, stencil로 오브젝트별 켜기/끄기, Sprite3D 캐릭터·파티클·UI·Glow·DOF와 충돌 피하기, Sprite3D 텍셀 단위 1px 외곽선, GPU 비용 측정, 강도 단계와 룩 판단, 캐릭터를 배경과 분리하는 순서(값 → 채도 → 선), 밤 장면의 밝은 림·상호작용 강조 외곽선, Godot 4.5~4.7 stencil·Glow 버전 메모. 작동하는 .gdshader·설정 스크립트·자체 테스트 포함. Use when 사용자가 "외곽선", "아웃라인", "테두리", "엣지 하이라이트", "모서리 강조", "selout", "픽셀 외곽선", "edge detection", "outline shader", "선이 지글거려", "바닥에 줄이 생겨", "캐릭터에도 선이 생겨", "선이 너무 굵어/얇아", "캐릭터가 배경에 묻혀", "밤에 외곽선이 안 보여", "림 라이트", "강조 외곽선", "엔진 올렸더니 선이 사라졌어"를 말할 때. 3D 전체 픽셀화 자체는 godot-hd2d 06, 성능 측정 절차는 godot-performance와 함께 쓴다.
---

# 픽셀 외곽선 (Pixel Outline)

> Verification: 2026-12-08 Godot 4.7.2 Forward+(RTX 2070)에서 `scripts/test_outline.gd` 실행 — 헤드리스 13/13 PASS, 창 모드 렌더 40/40 PASS(원근 FOV 30·직교·1/4 픽셀화 SubViewport 세 경우), 셰이더/스크립트 에러 0. 스크린샷 on/off·debug·masked·sprite 비교를 직접 열어 확인. 같은 테스트로 V1식 고정 임계값(0.25m)을 A/B 하면 먼 바닥이 100% 선으로 덮여 FAIL, 이 스킬 셰이더는 0%. Compositor(V2) 경로는 실행하지 않았다(⚠). 2026-12-10 보강(05 문서)은 Godot 없는 머신에서 써서 실행 검증 안 함, 글 자료는 검색 요약으로만 읽음.

결과물: 건물·소품에만 1px(또는 스프라이트 텍셀 1개 폭) 선이 붙고, 선 색은 검정이 아니라 그 면 색의 한 단계 어두운 색이며, 해를 받는 볼록 모서리는 밝게 빛나고, 바닥·하늘·캐릭터에는 가짜 선이 없다.

출처: [V1] Eduardo Schildt "3D PixelArt Tutorial - Godot"(깊이·노멀 엣지 검출 전체 코드), [V2] 같은 작가 "Compositor- 3D Pixel Art Tutorial". 문서: Lospec "Pixel Art Outlines" 1·2부, godotshaders 3종, davidhol.land. 상세 출처와 라이선스는 맨 아래.

## 원칙 다섯 줄
1. **실루엣은 깊이, 접힘·모서리는 노멀**: 깊이 차이 = 바깥 외곽, 노멀 차이 = 안쪽 모서리 V1 [t=3:56] [t=7:03]
2. **선은 앞쪽 물체 픽셀에, 한쪽에만**: 이웃이 더 멀면 내 픽셀이 선. 노멀 선은 양쪽에 생겨 2px가 되므로 한쪽을 고른다 V1 [t=7:55] [t=8:09]
3. **절대 임계값 금지**: 원근에서는 깊이 차이가 거리 제곱으로 커진다. 같은 평면의 연장과 비교하고 깊이로 나눈다(테스트로 확인).
4. **검은 선 대신 selout**: 접한 면 색 × (1 − 어둡게), 밝은 면은 덜 어둡게, 볼록 모서리는 해 받는 쪽만 밝게(Lospec 2부).
5. **캐릭터 스프라이트는 화면 픽셀 선을 받지 않는다**: 건물은 stencil로 골라 켜고, 캐릭터는 텍셀 단위 외곽선을 따로 쓴다.

## 빠른 시작 (우리 게임: 풀해상도 3D + Sprite3D, Godot 4.5+)
1. `scripts/` 폴더의 여섯 파일을 프로젝트 한 폴더에 그대로 복사(예: `res://fx/outline/`). 서로 상대 경로로 불러서 같은 폴더여야 한다.
2. 씬 스크립트에서:
   ```gdscript
   var po := preload("res://fx/outline/pixel_outline.gd").new()
   po.sun = sun                     # DirectionalLight3D: 하이라이트 쪽·selout 밝기 기준
   po.masked = true                 # stencil 1이 찍힌 물체만 선
   po.sprite_pixel_size = 0.049     # 선 폭 = 스프라이트 텍셀 1개가 화면에서 차지하는 px
   add_child(po)                    # 현재 Camera3D 밑에 전체화면 쿼드가 붙는다
   PixelOutline.mark(buildings_root)  # 건물·소품 StandardMaterial3D에 stencil write 1
   ```
3. 실행해서 `po.strength`를 1→2→3으로 바꿔 보고 정한다(1 은은함, 2 표준, 3 픽셀아트 강함, 0 끔).
4. 캐릭터에 외곽선이 필요하면 `PixelOutline.outline_sprite($Player/Sprite3D)`(텍셀 단위, [03 문서 3.4](references/03-masking-sprites.md)).
5. 검증: `godot --path . --resolution 1280x720 -s res://fx/outline/test_outline.gd -- --render --out=C:/tmp/outline_shots` → 마지막 줄 `PASS`, PNG를 열어 본다. 내 장면에서는 `debug_view = true`(R 실루엣, G 하이라이트, B 접힘선)로 가짜 선을 찾는다.
6. 비용: 같은 고정 카메라에서 `strength 0` vs `2`의 GPU ms 비교([04 문서 4.1](references/04-perf-look.md)).

✔ Success: debug_view에서 바닥·하늘이 검정(선 없음), 건물 윤곽 빨강, 해 받는 볼록 모서리 초록, 바닥과 벽이 만나는 오목선 파랑. 캐릭터 몸에는 화면 픽셀 선이 없다.

## 증상 → 원인 → 고칠 곳
| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 먼 바닥·완만한 지면에 가로 줄무늬, 카메라 이동 때 물결 | 깊이 차이를 절대값(m)으로 비교(V1 방식). 비스듬한 평면은 멀수록 픽셀당 깊이 차가 커짐 | 이 셰이더(평면 연장 + 깊이로 나눔). 그래도 나오면 `silhouette_threshold`↑, [01 문서 1.4](references/01-post-outline.md) |
| 가까운 작은 물체(상자 위 소품)에 실루엣이 안 생김 | 임계값이 너무 큼 | `silhouette_threshold`↓(원근 0.02~0.05), 직교는 `ortho_depth_unit`↓ |
| 노멀 선이 2px 두께 | 크리스 양쪽 픽셀이 모두 검출 | 한쪽만 그리기(N·L로 선택, 이미 적용) 01 문서 1.4 |
| 외곽선과 내부선이 겹쳐 이중선 | 실루엣 픽셀에서 노멀 선도 검출 | 깊이 연속일 때만 노멀 선(`same` 게이트) — V1은 역깊이 마스크 V1 [t=9:15] [t=9:24] |
| 캐릭터 몸 둘레에 얇은 선, 스프라이트 픽셀과 굵기가 안 맞음 | Sprite3D가 ALPHA_CUT_DISCARD라 깊이 버퍼에 들어감 | `masked = true` + `mark()`로 건물만, 캐릭터는 `outline_sprite()` [03 문서 3.1](references/03-masking-sprites.md) |
| 캐릭터 뒤 건물에 캐릭터 모양 선이 붙음 | 깊이가 끊긴 이웃끼리 노멀 비교 | 깊이 연속 게이트(이미 적용). 수정한 셰이더라면 `same` 항 확인 |
| 하늘 쪽 물체 윤곽에 선이 안 생기거나 하늘에 선 | 하늘 깊이 0 처리 누락 | 하늘은 `discard`, 이웃 하늘은 무한대로(이미 적용) |
| 선이 4K에서 너무 가늘고 720p에서 굵음 | 화면 px 고정 | `sprite_pixel_size` 또는 `reference_height` [01 문서 1.5](references/01-post-outline.md) |
| 모서리 하이라이트가 반짝이며 번짐 | 밝힌 색이 `glow_hdr_threshold` 초과 | `highlight_max_luma`를 임계값보다 낮게(기본 0.9 < 1.0) [02 문서 2.3](references/02-selout-color.md) |
| 선이 새카매서 장면이 만화 같음 | 검정 고정색 | selout: `outline_darken` 0.3~0.5, `tint_amount`, strength 1 [02 문서](references/02-selout-color.md) |
| 파티클·반투명 물·유리에 선 없음 | 투명 패스는 깊이/노멀 버퍼에 안 씀 | 정상. 필요하면 그 물체 메시를 불투명 패스로 03 문서 3.3 |
| 파티클·캐릭터 위로 선이 그려짐 | 쿼드가 투명 물체 뒤에 그려짐 | `render_priority = -128`(스크립트가 설정) 03 문서 3.3 |
| 원경이 지글거림 | 먼 곳 1px 선은 깜빡임 | `fade_start/end`, `crease_fade_*`를 DOF 시작 거리 근처로 [04 문서 4.3](references/04-perf-look.md) |
| 노멀맵 바닥·돌벽에 잔선 가득 | 노멀 버퍼에 노멀맵이 들어감 | 그 재질은 `mark` 안 함, 또는 `crease_threshold`↑ |
| masked인데 선이 하나도 없음 | ShaderMaterial은 `mark()`가 못 바꿈, 또는 4.4 이하 | 셰이더에 `stencil_mode write, compare_always, 1;` 추가 / 4.4 이하는 03 문서 3.5 |
| 픽셀화 화면에서 선이 굵게 뭉개짐 | 선 폭 계산을 창 크기로 | SubViewport 안 카메라를 쓰면 `VIEWPORT_SIZE`가 저해상도라 자동 1텍셀(테스트 px4 PASS) |
| 캐릭터가 배경에 묻힘 | 값·채도가 배경과 가까움. 선만으로는 안 고쳐짐 | 값 → 채도 → 선 순서 [05 문서 5.1](references/05-readability-versions.md) |
| 밤·던전에서 캐릭터 외곽선이 안 보임 | 어두운 선이 어두운 배경에 묻힘 | `fixed_color`로 밝은 림 05 문서 5.2 |
| `outline_sprite()` 뒤 캐릭터가 조명을 안 받고 밝게 뜸 | 텍셀 외곽선 셰이더가 unshaded | 아트에 선을 굽거나 `modulate`로 맞춤 05 문서 5.2 |
| 엔진을 올린 뒤 masked 선이 사라지거나 하이라이트 블룸이 달라짐 | stencil은 experimental, 4.6에서 Glow 합성 순서 변경 | 테스트 재실행 05 문서 5.3 |
| Mobile/Compatibility에서 셰이더 에러 | `hint_normal_roughness_texture`는 Forward+ 전용 | Forward+ 유지, 또는 깊이만으로 실루엣 [01 문서 1.6](references/01-post-outline.md) (06 문서 참고) |

## 파라미터 한눈에 (기본값 = strength 2)
| 묶음 | 이름 | 기본 | 의미 |
|---|---|---|---|
| lines | `line_px` | 스크립트가 계산 | 선 폭(화면 px). 이웃 샘플 거리 = 띠 두께 |
| | `silhouette_threshold` | 0.03 | 실루엣 = (이웃 깊이 − 평면 연장 깊이) / 중심 깊이 > 이 값. 직교는 `/ortho_depth_unit`(10m) |
| | `crease_threshold` | 0.2 | 1 − dot(노멀, 이웃 노멀). 0.2 ≈ 37° 이상 꺾인 모서리 |
| | `fade_start/end` | 40/90 m | 실루엣이 사라지는 거리 |
| | `crease_fade_start/end` | 25/50 m | 내부선·하이라이트가 사라지는 거리(먼저 사라짐) |
| selout | `outline_darken` / `fold_darken` | 0.5 / 0.3 | 면 색 × (1 − 값) |
| | `lit_relief` | 0.4 | 해를 받는 면은 덜 어둡게 |
| | `shade_tint`, `tint_amount` | 보라 / 0.35 | 어두운 선의 색조 이동 |
| | `highlight_strength`, `highlight_max_luma` | 0.35 / 0.9 | 볼록 모서리 밝게, Glow 임계값 아래로 제한 |
| debug | `debug_view` | false | R 실루엣, G 하이라이트, B 접힘선 |

## 파일
- [scripts/pixel_outline_core.gdshaderinc](scripts/pixel_outline_core.gdshaderinc) — 알고리즘 본체(설명 주석 포함)
- [scripts/pixel_outline.gdshader](scripts/pixel_outline.gdshader) — 모든 불투명 물체 / [scripts/pixel_outline_masked.gdshader](scripts/pixel_outline_masked.gdshader) — stencil 1인 물체만
- [scripts/sprite_pixel_outline.gdshader](scripts/sprite_pixel_outline.gdshader) — Sprite3D 텍셀 외곽선(빌보드 재현)
- [scripts/pixel_outline.gd](scripts/pixel_outline.gd) — 쿼드 생성, 선 폭·해 방향 동기화, `strength`, `mark()`, `outline_sprite()`
- [scripts/test_outline.gd](scripts/test_outline.gd) — 헤드리스 로직 + 창 모드 렌더 자체 테스트

## 레퍼런스
- [01 후처리 외곽선: 원리, V1 코드, 개선점, 두께, Compositor](references/01-post-outline.md)
- [02 selout 색 규칙과 하이라이트](references/02-selout-color.md)
- [03 오브젝트별 켜기/끄기, Sprite3D·파티클·UI·Glow·DOF](references/03-masking-sprites.md)
- [04 비용 측정과 룩 판단(강도 단계)](references/04-perf-look.md)
- [05 캐릭터 가독성(배경 분리)과 Godot 4.5~4.7 버전 메모](references/05-readability-versions.md)
- [99 확인 못 한 것](references/99-uncertainties.md)

## 하지 말 것
- 픽셀화하지 않은 풀해상도 장면에 굵은 검정 외곽선(만화풍이 되어 HD-2D 조명·DOF 분위기를 깎는다).
- 캐릭터 Sprite3D에 화면 px 외곽선(텍셀 밀도와 어긋난다). 캐릭터는 텍셀 외곽선이나 무외곽.
- 바닥·지형·풀에 선(접지 부분 선은 물체가 떠 보인다, Lospec 1부). `mark()`는 건물·소품·바위 같은 "형태" 물체에만.
- 장면을 보지 않고 임계값 숫자만 조정. 항상 `debug_view`로 확인.

## Source
- [V1] "3D PixelArt Tutorial - Godot", Eduardo Schildt, https://www.youtube.com/watch?v=7wwE5FLZceY — Godot 4.4.1 화면, 자막(en-orig). 11:24 중 유용 약 8:45(2:10~10:55 셰이더), 픽셀화 부분(0:30~2:10)은 godot-hd2d 06과 겹쳐 참고만, 인트로·쇼케이스(0:00~0:30, 10:55~11:24) 건너뜀.
- [V2] "Compositor- 3D Pixel Art Tutorial", Eduardo Schildt, https://www.youtube.com/watch?v=jCWyXKJdHCk — Godot 4.4, 자막. 5:20 중 유용 약 3:45(1:08~4:51), 인트로·후원 안내 건너뜀.
- Lospec "Pixel Art Outlines" 1·2부(방법만), godotshaders "3D Pixel art outline & highlight"(Leo Peltola, 헤더 MIT), "…fix for long distance"(BuldiDev, CC0), "Post-Process Outline (Depth/Normal)"(eruhlinteractive, CC0), davidhol.land "3D pixel art rendering". timrolls/3D-Pixel-Art는 라이선스 파일이 없어 코드 참고 안 함.
- 글 자료(2026-12-10, **WebSearch 요약으로만 읽음 — 이 세션에서 원문 페이지는 열리지 않았다**):
  - [R1] pixel-editor.com "Pixel Art Outlines & Anti-Aliasing" https://www.pixel-editor.com/articles/pixel-art-outlines
  - [R2] spritegen.io "How to Draw a Pixel Art Character" https://spritegen.io/guides/how-to-draw-a-pixel-art-character/
  - [R3] spritefy "How to Make a Pixel Art Character" https://spritefy.com/blog/how-to-make-a-pixel-art-character
  - [R4] the-pixel.art "Pixel Art Character Design" https://the-pixel.art/articles/pixel-art-character-design/
  - [R5] sprite-ai.art "2D pixel art style guide" https://www.sprite-ai.art/blog/2d-pixel-art-style-guide
  - [R6] godotengine/godot PR #80710 "Add stencil support to spatial materials" https://github.com/godotengine/godot/pull/80710
  - [R7] godot-docs PR #11373(stencil 문서) https://github.com/godotengine/godot-docs/pull/11373/files
  - [R8] Godot 문서 "Spatial shaders" https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html
  - [R9] Godot 문서 "Standard Material 3D and ORM Material 3D" https://docs.godotengine.org/en/latest/tutorials/3d/standard_material_3d.html
  - [R10] "Dev snapshot: Godot 4.6 dev 2" https://godotengine.org/article/dev-snapshot-godot-4-6-dev-2/
  - [R11] "Maintenance release: Godot 4.6.1" https://godotengine.org/article/maintenance-release-godot-4-6-1/
  - [R12] godotshaders "Fake stencil silhouette/outline" https://godotshaders.com/shader/fake-stencil-silhouette-outline-object-based-but-without-depth-test/
- 셰이더 코드는 이 스킬에서 새로 작성. 깊이 비례 아이디어(CC0)와 Kody King three.js 픽셀 패스(MIT)의 한쪽 선택 아이디어를 주석으로 밝힘. V1 화면 코드는 레퍼런스에 방법 설명용으로만 인용.
