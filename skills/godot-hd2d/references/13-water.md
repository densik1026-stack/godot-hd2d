# 13. 물 — 반짝이는 강·호수·바다, 깊이 기반 거품

➕ 영상 출처 없음. Godot 공식 문서 원본(godot-docs 저장소의 rst, 2026-12-10 확인)과 직접 쓴 셰이더다. **Godot에서 실행해 보지 않았다.** 07 문서 7.5(남이 만든 셰이더 링크)의 대안으로, 라이선스 걱정 없이 바로 쓰는 용도다.

HD-2D 물이 "평평한 파란 판"으로 보이지 않게 하는 요소는 네 가지다: ① 얕은 곳은 바닥이 비치고 깊은 곳은 짙어진다 ② 물가와 물에 잠긴 물체 둘레에 흰 거품 띠 ③ Glow에 걸리는 작은 반짝임 ④ 느리게 흐르는 무늬. 넷 다 [../scripts/water_hd2d.gdshader](../scripts/water_hd2d.gdshader) 하나에 들어 있다.

## 13.1 설치 순서
1. 수면: `MeshInstance3D` + **PlaneMesh**(Subdivide 필요 없음, 정점 물결 없음). 바닥 지형을 수면보다 **0.2~2m 아래**로 파 둔다. 바닥이 수면과 같은 높이면 깊이 차가 0이라 전부 거품이 된다.
2. Material Override → ShaderMaterial → Shader = `water_hd2d.gdshader`
3. `noise_tex` = **NoiseTexture2D**(Seamless **On**, 256×256, FastNoiseLite Cellular 또는 Simplex). Seamless를 끄면 타일 경계에 줄이 보인다.
4. 수면 메시: GeometryInstance3D → **Cast Shadow = Off**
5. 물에 닿는 **Sprite3D는 전부 Alpha Cut = Discard 또는 Opaque Pre-Pass**로 둔다 → 13.3의 첫 줄

✔ Success: 물가를 따라 끊어지는 흰 띠가 생기고, 얕은 곳은 바닥 타일이 비치고, 수면에 작은 흰 점이 깜빡이며 번진다(Glow On일 때).

## 13.2 값 고르기
| 장면 | shallow / deep | depth_fade | foam_width | flow | sparkle_threshold | 그 밖에 |
|---|---|---|---|---|---|---|
| 맑은 시내, 연못 | 밝은 청록 / 중간 청록 | 2.0~3.0 | 0.15 | (0.02, 0.01) | 0.65 | refraction 0.01 |
| 강 | 청록 / 남색 | 1.0~1.5 | 0.25 | 흐름 방향으로 0.08~0.15 | 0.6 | 폭포·여울 아래는 13.4 파티클 |
| 바다 | 에메랄드 / 짙은 남색 | 3.0~5.0 | 0.4~0.6 | (0.02, 0.02) | 0.55 | 파도는 13.4 |
| 늪, 하수도 | 올리브 / 암녹색 | 0.4~0.8 | 0.1 | (0.005, 0) | 0.9(거의 없음) | refraction 0 |
| 용암 | 주황 / 암적색 | 0.3 | 0.3, foam_color 노랑 | (0.01, 0.01) | 0.5, sparkle_energy 6 | 옆에 주황 OmniLight3D (07 문서 7.7) |

- `pixel_density`: 캐릭터 스프라이트의 텍셀 밀도와 맞춘다. Sprite3D Pixel Size 0.01이면 1m에 100텍셀이지만, 물 무늬는 **16~32**처럼 더 굵게 둬야 픽셀 무늬로 읽힌다. 환경을 부드럽게 가는 스타일(09 문서 9.4)이면 0으로 끈다.
- `sparkle_energy`는 Glow의 HDR Threshold보다 커야 번진다. Godot 4.6부터 Glow 기본값이 바뀌었으므로 번짐이 과하면 15 문서 15.4를 본다.
- 반짝임이 화면 가득 깔리면 과하다. 목표는 한 화면에 **수십 개의 점**이다. `sparkle_threshold`를 0.05씩 올린다.
- 거품 띠가 너무 반듯하면 `noise_scale`을 키우고, 너무 지저분하면 `foam_width`를 줄인다.

## 13.3 흔한 실수
- **물속에 선 캐릭터나 수초가 물에 비쳐 보이지 않고 사라진다** → 화면 텍스처는 불투명 패스 뒤, 투명 패스 앞에 복사된다. 투명으로 그려지는 것은 거기에 없다. 기본 Sprite3D(Alpha Cut = Disabled)는 투명 패스다 → **Discard / Opaque Pre-Pass**로 바꾼다. 자세한 정렬 규칙은 15 문서 15.1.
- **스프라이트 둘레에 거품이 안 생긴다** → 같은 원인이다. 투명 스프라이트는 깊이를 쓰지 않아서 거품 계산에 잡히지 않는다.
- **화면 전체가 거품(흰색)이다** → 바닥이 수면과 같은 높이거나, 4.3 이전용 깊이 식을 붙여 넣었다. 이 셰이더의 `scene_depth()`를 그대로 쓴다.
- **물 위에 그린 파티클·라이트 카드가 물 뒤로 간다, 또는 깜빡인다** → 투명끼리의 정렬 문제다. 물 메시 `sorting_offset`을 음수(예: -5)로 내리거나, 위에 올 머티리얼의 `render_priority`를 1로 올린다 (15.2).
- **틸트시프트/DOF가 수면을 바닥 깊이로 흐린다** → 물은 깊이를 쓰지 않는다. 얕은 물에서는 차이가 안 보인다. 깊은 바다에서 거슬리면 render_mode의 `depth_draw_opaque`를 `depth_draw_always`로 바꾼다. ⚠ 그러면 물 뒤에 그려지는 다른 투명 물체가 가려질 수 있다.
- **수면이 두 장 겹치면**(폭포 뒤 호수 등) 뒤쪽 물은 앞쪽 물의 굴절에 안 보인다. 한 화면에 수면은 한 겹으로 설계한다.
- 물에 `ALPHA`를 써서 반투명으로 만들지 않는다. 비침은 화면 텍스처로 처리했으므로 알파를 더하면 바닥이 두 번 겹쳐 보인다.

## 13.4 셰이더 밖에서 더하는 것
- **반사**: Forward+는 Environment → SSR On. 이 셰이더의 ROUGHNESS 0.15가 반사를 받는다. 다만 SSR도 투명 스프라이트는 반사하지 않는다. Compatibility는 SSR이 없으니 하늘색을 `shallow_color`에 섞어 그린다(11 문서).
- **수면 위 하이라이트 띠**: 해 방향으로 길쭉한 라이트 카드(08 문서 8.3, `light_card.gdshader`)를 수면 2cm 위에 깐다. 해 질 녘 장면에서 효과가 크다.
- **폭포·여울·분수**: GPUParticles3D, 흰 3×3px 텍스처, Gravity (0, -9.8, 0), 떨어지는 곳에 Emission Box로 위로 튀는 물보라(Initial Velocity 1~2, Lifetime 0.4). 폭포 면 자체는 세로 QuadMesh에 같은 셰이더를 쓰고 `flow = (0, 0.6)`으로 둔다. ⚠ 세로 면에서는 깊이 거품이 뒤쪽 벽과의 거리로 계산되니 `foam_width`를 0으로 둔다.
- **바다 파도선**: 해안선을 따라 길쭉한 QuadMesh를 놓고 AnimationPlayer로 해안 쪽 0.5m 왕복 + 알파 0 → 1 → 0(주기 3~4초, 여러 장을 시간차로). 정점 물결보다 싸고 픽셀아트와 잘 맞는다.
- **캐릭터가 물에 들어갈 때**: 발밑에 물결 고리(납작한 QuadMesh, Tween으로 Scale 0.3 → 1.2, 알파 1 → 0, 0.5초)를 걸음마다 하나씩. 스프라이트의 물에 잠긴 아래쪽은 13.3 첫 줄을 지켰다면 수면이 자동으로 덮는다.
- **소리**: 물가 5m 안에서 `AudioStreamPlayer3D` 루프. 시각 효과만큼 "물이 있다"는 느낌을 준다.

## 13.5 Compatibility 렌더러
- 셰이더에 Compatibility용 NDC 분기(`CURRENT_RENDERER == RENDERER_COMPATIBILITY`)를 넣어 두었다. 식은 공식 Advanced post-processing 문서 그대로다.
- ⚠ Compatibility에서 `hint_depth_texture`와 `hint_screen_texture`를 3D 셰이더에서 읽는 것을 이번에 실행으로 확인하지 못했다. 안 되면 `refraction = 0`으로 두고, 거품은 해안선 메시의 정점 색(빨강 = 거품)으로 대신한다.

## 근거
- 화면 텍스처 복사 시점, 투명 물체가 빠지는 것, `hint_screen_texture` 머티리얼이 투명으로 취급되는 것: [Screen-reading shaders](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/shaders/screen-reading_shaders.rst)
- 깊이 복원 식(Forward+/Mobile과 Compatibility), reverse-Z: [Advanced post-processing](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/shaders/advanced_postprocessing.rst)
- render_mode와 내장 변수 이름: [Spatial shaders](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/shaders/shader_reference/spatial_shader.rst)
- 굴절에 불투명 물체만 보이는 것: [BaseMaterial3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/BaseMaterial3D.xml) (`refraction_enabled` 설명)
- 13.2의 값, 13.4는 문서 근거가 없는 ➕ 시작값이다.
