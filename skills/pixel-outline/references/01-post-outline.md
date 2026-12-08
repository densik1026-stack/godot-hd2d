# 1. 후처리 외곽선: 원리, V1 코드, 개선점, 두께, Compositor

## 1.1 원리 (V1)
- 각 픽셀을 상하좌우 이웃과 비교한다. 이웃 깊이 − 내 깊이를 0~1로 clamp해서 네 방향을 더하고, 임계값을 넘으면 선 V1 [t=4:11] [t=4:35]
- 화면 예시: 합계 그리드에 Threshold = 0.3을 걸면 흰/검 마스크가 된다 V1 [t=4:38] [t=4:43]
- 깊이 검출은 바깥 윤곽만 잡는다. 안쪽 모서리는 노멀 텍스처로 잡는다 V1 [t=6:55] [t=7:03]
- 깊이 텍스처 그레이스케일 [t=3:52], 노멀 텍스처 시각화 [t=4:05]로 무엇을 비교하는지 먼저 눈으로 본다.

## 1.2 전체화면 쿼드 (이 스킬의 기본 경로)
V1 방식 그대로, `pixel_outline.gd`가 자동으로 한다 V1 [t=2:43] [t=3:05]:
- 카메라 자식 `MeshInstance3D` + `QuadMesh` Size **2 × 2**, **Flip Faces On** V1 [t=2:58] [t=2:59]
- Geometry → **Extra Cull Margin 최대(16384)** — 카메라 절두체에서 컬링되지 않게 V1 [t=3:03] [t=3:05]
- 셰이더 `vertex()`: `POSITION = vec4(VERTEX.xy, 1.0, 1.0);` V1 [t=3:36]
- 텍스처 유니폼(화면 그대로): `hint_depth_texture, filter_linear_mipmap` / `hint_screen_texture, filter_nearest` / `hint_normal_roughness_texture, filter_nearest` V1 [t=4:52]. ➕ 이 스킬은 깊이도 `filter_nearest`(이웃 비교가 보간되지 않게).
- ➕ 이 스킬이 더한 것: `render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled`(포그가 쿼드에 두 번 먹지 않게), 재질 `render_priority = -128`(투명 패스에서 가장 먼저 그려 Sprite3D·파티클이 선 위에 오게), `ALPHA` = 선 마스크(선 없는 픽셀은 `discard`, 화면을 다시 쓰지 않음).

## 1.3 V1 화면 코드 요약 (참고용, 그대로 쓰지 말 것)
| 단계 | 화면 값 | 시각 |
|---|---|---|
| 선형 깊이 함수 | `GetLinearDepth(sUV, depthTexture, invProjectionMat)`: `ndc = vec3(sUV*2.0-1.0, depth)`, `view = invProjectionMat*vec4(ndc,1.0)`, `view.xyz /= view.w`, `return -view.z` (Godot 문서 코드) | V1 [t=5:15] [t=5:20] |
| 1픽셀 크기 | `vec2 texelSize = 1.0 / VIEWPORT_SIZE.xy;` | V1 [t=5:39] |
| 이웃 4개 | `UVOffsets[0..3] = SCREEN_UV + vec2(0,-1)/(0,1)/(1,0)/(-1,0) * texelSize` | V1 [t=6:10] |
| 깊이 차 누적 | `depthDifference += clamp(dOff - depth, 0.0, 1.0);` | V1 [t=6:18] |
| 깊이 임계 | `depthDifference = smoothstep(0.25, 0.3, depthDifference);` (값은 장면마다 조정) | V1 [t=6:36] [t=6:45] |
| 노멀 읽기 | `normal = texture(normalTexture, uv).rgb * 2.0 - 1.0` | V1 [t=7:06] [t=7:24] |
| 노멀 차 | `normalDifference += 1.0 - dot(normal, nOff);` 후 `smoothstep(0.2, 0.2, …)` | V1 [t=7:28] [t=7:49] |
| 문제: 노멀 선 2px | 결과 화면 | V1 [t=7:55] [t=8:05] |
| 한쪽 선택 | Kody King(three.js 픽셀 패스)의 `NormalEdgeIndicator(normalEdgeBias, normal, neighborNormal, depthDifference)`: `dot(normal - neighborNormal, normalEdgeBias)`를 `smoothstep(-.01, .01, …)`, 깊이 게이트 `clamp(sign(depthDifference * .25 + .0025), 0, 1)`, 반환 `(1 - dot(normal, neighborNormal)) * depthIndicator * normalIndicator`; `normalEdgeBias = vec3(1,1,1)` | V1 [t=8:09] [t=8:20] [t=8:53] |
| 합치기 → 이중선 | `finalEdge = clamp(normal + depth, 0, 1)` → 바깥 윤곽이 두 줄 | V1 [t=9:05] [t=9:15] |
| 이중선 제거 | `invDepthDifference = 0.5`; 루프에서 `+= depth - dOff`; `clamp(smoothstep(0.9, 0.9, inv) * 10.0, 0, 1)`; `normalDifference = clamp(normalDifference - invDepthDifference, 0, 1)` | V1 [t=9:24] [t=9:47] [t=9:55] |
| 합성 | `lineHighlight = 0.2`, `lineShadow = 0.55`; `innerLines = clamp(normal - depth)`; `ALBEDO = screen; ALBEDO += innerLines*lineHighlight; ALBEDO -= ALBEDO*depthDifference*lineShadow` | V1 [t=10:09] [t=10:15] [t=10:22] |
| 최종 조정 화면 | Light Intensity 1.25, Line Alpha 0.7, Use Lighting Off, Line Highlight 0.45, Line Shadow 1.185(조정 중 값) | V1 [t=10:45] [t=10:48] |
- 조명 반응 외곽선은 영상에 없고 예제 프로젝트에만 있다고 말한다 V1 [t=10:35] ⚠ 확인 안 함.
- 마지막 합성 `ALBEDO -= ALBEDO * …`는 "면 색을 어둡게"라서 이미 selout 방향이다. 검정 고정색이 아니다.

## 1.4 이 스킬 셰이더가 V1에서 바꾼 것과 이유
| 문제(V1 방식) | 바꾼 방법 | 검증 |
|---|---|---|
| 깊이 차를 **미터 절대값**(0.25~0.3)으로 비교 → 원근에서 비스듬한 바닥은 거리²에 비례해 픽셀당 깊이 차가 커져 먼 바닥 전체가 선 | ① 이웃 깊이를 **반대쪽 이웃과 중심으로 연장한 평면**의 깊이와 비교(raw 깊이는 평면 위에서 화면 좌표에 대해 선형 — 원근·직교 모두) ② 차이를 **중심 깊이로 나눔**(godotshaders long-distance fix, CC0의 아이디어) ③ 반대쪽 이웃이 더 멀면(기둥·능선) 평면 추정 대신 단순 차이 | test_outline: V1식 0.25m는 60~75m 바닥 마스크 100%(원근·픽셀화 FAIL), 이 셰이더 0% (카메라 16프레임 서브픽셀 이동 중에도 0%) |
| 직교 카메라에서 "깊이로 나누기"는 의미 없음 | `PROJECTION_MATRIX[3][3] > 0.5`이면 직교: `ortho_depth_unit`(10m)로 나눔 | 직교 렌더 PASS |
| 노멀 2px, 이중선, 캐릭터 뒤 선 | 노멀 선은 **깊이가 연속인 이웃끼리만**(|rel| < 실루엣 임계의 절반~1배) → V1의 역깊이 마스크가 필요 없음. 한쪽은 **N·L이 큰 쪽**(하이라이트) / 작은 쪽(접힘선), 동점은 고정 bias | debug 화면에서 선 1px, 스프라이트 주변 건물 선 없음 |
| 볼록/오목 구분 없음 | 이웃 노멀이 이동 방향으로 더 기울면 **볼록**(하이라이트), 반대면 **오목**(어두운 접힘선). 화면 y와 뷰 y 부호 반대에 주의 | 계단 디딤판 앞모서리 G, 디딤판-챌판 안쪽 B |
| 먼 곳 1px 선 깜빡임 | 실루엣 `fade_start/end`, 내부선 `crease_fade_*`(더 일찍) | 먼 소품 선이 서서히 사라짐 |
| 하늘 | 중심이 하늘(raw 깊이 0)이면 `discard`, 이웃이 하늘이면 깊이 1e6 | sky_touched = 0 |
- 이웃 4개 × (깊이 2 + 노멀 1) + 중심 = 텍스처 읽기 14회/픽셀. 9탭 커널보다 싸고 선이 1px로 유지된다(4방향 커널은 davidhol.land도 같은 이유로 씀).

## 1.5 선 두께: 1px 고정과 해상도
- 선 폭 = 이웃을 몇 px 떨어진 곳에서 읽느냐(`line_px`). 띠 두께가 정확히 그만큼 된다.
- **픽셀화(SubViewport) 있음**: 셰이더 쿼드를 SubViewport 안 카메라에 붙이면 `VIEWPORT_SIZE`가 저해상도라 1 = 1텍셀, 업스케일되면 굵은 픽셀 선. 아무것도 안 해도 된다(test px4 PASS). SubViewport 설정은 godot-hd2d 06.
- **픽셀화 없음(우리 게임)**: 1080p에서 1px는 HD-2D 스프라이트 텍셀(보통 2~4px)보다 가늘다. 밀도를 맞추려면 `sprite_pixel_size`를 주면 스크립트가 `round(pixel_size × 화면높이 / 화면에 보이는 미터)`로 계산한다(직교: `camera.size`, 원근: `reference_distance`에서의 높이). 예: 직교 size 24.5, pixel_size 0.049 → 1080p 2px, 4K 4px(헤드리스 테스트 확인).
- 화면 크기 기준만 원하면 `reference_height`(예 360 → 1080p 3px). 둘 다 0이면 항상 1px.
- 2px 이상 선은 정수 배만(1, 2, 3 …). 소수 폭은 픽셀마다 두께가 달라 지글거린다.

## 1.6 Compositor 경로 (V2) ⚠ 이 스킬에서는 실행 안 함
쿼드 대신 렌더링 파이프라인 단계에 compute 셰이더를 끼운다. 효과를 여러 개 쌓기 쉽다 V2 [t=0:05] [t=0:25] [t=5:01].
1. 스크립트: `@tool` / `class_name EdgeDectionCompositor` / `extends CompositorEffect` V2 [t=1:21] [t=1:25]
2. 파라미터 버퍼: `PackedFloat32Array` `resize(20)`, `fill(0)`, `rd.storage_buffer_create(...)` V2 [t=1:32]; 셰이더 로드 `load("res://Shaders/edge_detection_shader.glsl")` — 경로는 프로젝트에 맞게 V2 [t=1:42]
3. `_render_callback`: `EFFECT_CALLBACK_TYPE_POST_TRANSPARENT`일 때 `get_render_scene_buffers()` → `get_internal_size()` V2 [t=1:51]; 입력 `get_color_layer(view)`, `get_depth_layer(view)`, `get_texture("forward_clustered", "normal_roughness")` V2 [t=2:00]
4. `RDSamplerState.new()` → `rd.sampler_create` V2 [t=2:09]; 파라미터 = `[size.x, size.y, 0, 0]` + 역투영 행렬 4열 V2 [t=2:16]
5. 유니폼: binding 0 `UNIFORM_TYPE_STORAGE_BUFFER`, 1 `UNIFORM_TYPE_IMAGE`(색), 2·3 `UNIFORM_TYPE_SAMPLER_WITH_TEXTURE`(샘플러 + 깊이/노멀) V2 [t=2:27] [t=2:49] [t=2:57]; `UniformSetCacheRD.get_cache(shader, 0, [...])`, compute list bind·dispatch V2 [t=3:00]
6. GLSL은 Godot 밖 에디터에서 파일로 만든다 V2 [t=3:07] [t=3:21]. 레이아웃: `layout(set=0, binding=0, std430) readonly buffer Params { vec2 raster_size; vec2 reserved; mat4 inv_proj_mat; }`, `layout(rgba16f, set=0, binding=1) uniform image2D color_image;`, 깊이·노멀은 `sampler2D` V2 [t=3:29] [t=3:38]; 색은 `imageLoad` V2 [t=3:48]
7. **노멀은 `NormalRoughnessCompatibility()`로 디코드해야 한다**(버퍼가 최적화 포맷): `roughness = w; if (roughness > 0.5) roughness = 1.0 - roughness; roughness /= (127.0/255.0); normal = normalize(xyz*2-1)*0.5+0.5 …` V2 [t=3:59] [t=4:05]
8. UV에 작은 오프셋 `const vec2 offset = vec2(0.0001);`을 더해야 아티팩트가 없다 V2 [t=4:10]
9. WorldEnvironment → Compositor → Compositor Effects에 요소 추가, 클래스 이름으로 선택 V2 [t=4:18] [t=4:29]. **Needs Normal Roughness를 켜야 노멀이 온다**(숨은 설정) V2 [t=4:37] [t=4:40]. Effect Callback Type: Pre Opaque / Post Opaque / Post Sky / Pre Transparent / Post Transparent V2 [t=4:58]
- 우리 게임에서의 주의(추론 ⚠): Post Transparent에서는 색 버퍼에 이미 투명 물체가 있지만 깊이·노멀에는 없다 → 알파 블렌드 파티클 위에 선이 덮일 수 있다. stencil 마스크가 없다(전 물체 대상). 그래서 이 스킬은 쿼드 + stencil을 기본으로 한다. Compositor로 옮길 때는 1.4의 알고리즘을 GLSL로 옮기고 Post Opaque부터 시험.
