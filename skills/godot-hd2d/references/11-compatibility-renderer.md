# 11. Compatibility 렌더러에서 HD-2D 만들기

V1의 "Compatibility에서는 HD-2D가 동작하지 않는다"는 말은 V1 [t=0:00:15] Godot 4.1 시절 기준이다. 지금은 대부분의 요소를 만들 수 있고, 빠진 기능은 대체 기법으로 메운다.
근거는 Godot 4.7 공식 렌더러 비교표다([Overview of renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html), 2026-12-08 확인). ⚠ 프로젝트 버전이 더 낮으면 그 버전 문서의 같은 페이지로 다시 확인한다. 특히 SSAO는 버전에 따라 다르다.
➕ 이 문서는 영상이 아니라 공식 문서와 일반 Godot 지식으로 썼고, Compatibility에서 실행해 보지는 않았다.

## 11.1 기능 대응표
| HD-2D 요소 | Compatibility | 쓸 방법 |
|---|---|---|
| 스프라이트, GridMap, 빌보드 소품 | ✅ | 01, 02 문서 그대로 |
| 그림자 (Directional, Omni, Spot) | ✅ (여러 번 나눠 그려서 무겁다, PCSS 없음) | 그림자는 주요 광원에만 켠다 |
| Glow, Tonemap, Adjustments(LUT 포함) | ✅ | 03, 09, 10 문서 값으로 시작해 다시 맞춘다 |
| 일반 포그, 높이 포그 | ✅ | 10 문서 10.1 원경 포그, 10.4 바닥 안개 |
| SSAO | ✅ (4.7 문서 기준) | 10 문서 10.1. 낮은 버전이면 라이트맵이나 텍스처에 AO를 굽는다 |
| ReflectionProbe | ✅ (메시당 2개) | SSR 대신 |
| LightmapGI | ⚠ 렌더링은 된다. 굽기는 Forward+를 돌릴 수 있는 GPU가 필요하다 | SSIL, SDFGI 대신 |
| 화면 텍스처, 깊이 텍스처 셰이더, 전체 화면 쿼드 | ✅ | 비네트, 틸트시프트, 외곽선 |
| MSAA 3D | ✅ | FXAA, TAA 대신 |
| SSIL, SDFGI, VoxelGI | ❌ | 11.2 |
| 볼류메트릭 포그 | ❌ | 11.2 |
| 카메라 DOF (CameraAttributes) | ❌ | 11.2 |
| Decal | ❌ | 11.2 |
| SSR | ❌ | ReflectionProbe, 물은 셰이더로 가짜 반사 |
| FXAA, TAA | ❌ | MSAA 3D (2x~4x) |
| Compositor 효과 | ❌ | 전체 화면 쿼드나 CanvasLayer 셰이더 |
| 노멀/러프니스 버퍼 | ❌ | 이 버퍼를 읽는 외곽선 셰이더(06 문서)는 깊이만 쓰도록 고친다 |

라이트 개수: Omni와 Spot은 **메시 하나당 기본 8개**까지 받는다. 큰 GridMap 메시에 횃불을 많이 달면 일부가 빠질 수 있다. 맵을 여러 메시로 나누거나 라이트를 줄인다.

> ➕ 2026-12-10: 클래스 문서 원본 기준으로 Compatibility SSAO는 **4.6부터**다(Radius와 Intensity만 조절). 4.5 문서는 "Forward+ 전용"이라고 적혀 있다. 버전별 차이는 [15 문서](15-sorting-version-updates.md) 15.4.

## 11.2 빠진 기능 대체
1. **DOF → 화면 틸트시프트**: [../scripts/tilt_shift_compat.gdshader](../scripts/tilt_shift_compat.gdshader)를 화면 전체 ColorRect에 건다. 화면 위아래 띠를 흐리므로 HD-2D의 미니어처 느낌이 난다. HUD보다 아래 CanvasLayer에 둔다(12 문서 12.3).
   - 깊이를 쓰는 틸트시프트(07 문서 7.2)를 쓸 경우 ⚠ Compatibility는 깊이 범위가 다르다. Forward+는 `vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth)`, Compatibility는 `vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0`로 바꾼다(공식 문서 Advanced post-processing 참고).
2. **간접광(SSIL, SDFGI) → 굽기와 색**:
   - LightmapGI로 정적인 맵의 간접광을 굽는다(굽는 PC에 Forward+를 돌릴 수 있는 GPU가 필요).
   - 굽지 않는다면 Ambient Source = Color를 따뜻한 색으로 두고(09 문서 9.3), 라이트 카드(08 문서 8.3)로 빛이 번진 곳을 칠한다.
3. **볼류메트릭 포그 → 카드와 파티클**: 길쭉한 밝은 라이트 카드(08 문서 8.3의 4번)와 V1의 파티클 갓레이(03 문서), 높이 포그를 섞는다.
4. **Decal → 바닥 위 쿼드**: 바닥에서 0.01~0.02 위에 띄운 QuadMesh에 알파 텍스처를 쓴다. Transparency Alpha(또는 Alpha Scissor), Cast Shadow Off, 렌더 순서가 겹치면 `sorting_offset`으로 조정한다.
5. **안티에일리어싱**: Project Settings → Rendering → Anti Aliasing → MSAA 3D = 2x 또는 4x. 픽셀아트 스프라이트에는 영향이 적다.

## 11.3 그대로 쓰는 것
- 라이트 카드, 전경 가림, 흔들리는 풀 셰이더(scripts/), Emission과 OmniLight 쌍, 파티클 갓레이, 비네트, 실내 축소 트릭, 맵별 Environment 프로파일
- 성능 팁: Compatibility는 저사양과 웹을 위한 렌더러다. 그림자 라이트 수, 투명 카드 겹침(오버드로), 파티클 수를 먼저 줄인다.

## 11.4 순서
1. 01~02 문서로 캐릭터와 레벨을 만든다.
2. 10 문서 10.1의 순서로 조명을 쌓되, AA는 MSAA 3D로, DOF 단계는 11.2의 1번으로 바꾼다. SSIL과 SDFGI 단계는 건너뛴다.
3. Glow와 Contrast는 Compatibility에서 다시 맞춘다. Forward+에서 맞춘 값을 그대로 쓰지 않는다.
4. 07 문서 7.8 체크리스트로 마감한다. Decal 항목은 11.2의 4번으로 바꾼다.
