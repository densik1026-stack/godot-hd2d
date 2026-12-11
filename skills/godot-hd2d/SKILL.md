---
name: godot-hd2d
description: Godot 4(Forward+)에서 옥토패스 트래블러풍 HD-2D 씬을 만든다 — 3D 월드 위 2D 픽셀 캐릭터(Sprite3D, 8방향, 카메라 기준 이동), GridMap 블록 레벨, Y-빌보드 소품, 그림자, WorldEnvironment(Filmic/ACES·SSAO·SSIL·SDFGI·SSR·Glow), 틸트시프트 DOF, 비네트, 갓레이, 볼류메트릭 포그, 떨림(지터) 제거·squash/stretch·화면 흔들림 같은 모션 개선, 3D 픽셀화(SubViewport + 외곽선 셰이더), 그래픽 마감(가짜 라이트 카드, 스프라이트 그림자 프록시, 데칼, Emission+라이트 쌍, 전경 가림 마스크, 흔들리는 풀, 맵별 환경 프로파일, 주간·야간·던전 조명 레시피), Compatibility 렌더러 대체 기법, UI/UX(픽셀 폰트, 정수 스케일, 테마, 대화창, 패드 포커스, 데미지 숫자), 물 셰이더(깊이 기반 거품·굴절·반짝임), 날씨(비·눈·안개 GPUParticles3D), 주야 전환, Sprite3D 투명 정렬(alpha_cut, render_priority, sorting_offset), Godot 4.4~4.6 렌더링 변경(AgX 톤매퍼, Glow 기본값, 스텐실, Compositor), SNES 맵 HD-2D 리메이크 흐름. Use when 사용자가 "HD-2D", "옥토패스 스타일", "Godot에서 2D 스프라이트를 3D에", "픽셀아트 3D 씬", "Godot 블룸/DOF/갓레이", "캐릭터 떨림/지터", "손맛/game feel", "그래픽 퀄리티 올리기", "3D 픽셀아트", "SNES 게임 HD-2D 리메이크", "마감", "디테일 부족", "장면이 평평함", "야간 조명", "던전 조명", "Compatibility 렌더러", "UI", "대화창", "메뉴", "물/강/바다/호수", "거품", "비/눈/안개/날씨", "낮밤/주야/시간대", "스프라이트가 겹쳐서 깜빡임/순서가 틀림", "스프라이트가 흐리게 나옴", "AgX", "Godot 버전 올렸더니 Glow가 달라짐"을 말할 때.
---

# Godot 4에서 HD-2D 씬 만들기

> Verification: not verified by execution (2026-12-07, 이 머신에 Godot 없음). 모든 값·코드는 영상 화면에서 옮겼다. ➕ 표시는 영상 밖에서 보충한 부분, ⚠ 표시는 화면에서 확인하지 못한 부분이다. **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/day_night.gd`(시간대 전환)·`water_hd2d.gdshader`(컴파일만, 화면 확인 안 함). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 픽셀아트 캐릭터가 3D 블록 레벨을 걸어다니고, 그림자·블룸·배경 블러·비네트·빛줄기가 들어간 HD-2D 씬.
출처 영상 여덟 편: [V1] Godot 4.1 HD-2D 튜토리얼(구현 세부), [V2] Chrono Trigger "End of Time" HD-2D 리메이크(원작 에셋 → 3D 작업 흐름), [V3] 같은 작가의 Godot 4.0판(대안 조명 프리셋), [V4] HD-2D 캐릭터 코드(8방향, 카메라 기준 이동, 1인칭 전환), [V5] 3D 픽셀아트(SubViewport + 외곽선 셰이더), [V6] 조명 레시피(주간·야간·실내), [V7] Eastshade 아트 디렉션(라이트 카드), [V8] 옥토패스 개발진의 HD-2D 마감 기법(UE5 재현). 모션 개선과 그래픽 품질은 공식 문서와 포럼에서 모았다(05, 07 문서).

## Prerequisites
- Godot **4.1.1.stable** V1 [t=0:00:05] 또는 4.3.stable V2 [t=0:01:16], 렌더러 **Forward+**
- 픽셀아트 스프라이트시트(캐릭터), 타일 텍스처, 파노라마 스카이 이미지, 갓레이용 파티클 텍스처(검은 배경 + 흰 형태)
- (선택) Crocotile 3D — 타일로 3D 모델 만들기 V2 [t=0:03:26] / Blender — .blend 임포트 V1 [t=0:08:29]

## 공략 순서

HD-2D 룩을 이루는 요소: 1 Pixel Art Player, 2 3D World, 3 Lighting and Shadows, 4 Bloom, 5 Depth of Field, 6 Vignette, 7 God Rays V1 [t=0:01:24]. 아래 순서로 하나씩 쌓는다.

| 단계 | 할 일 | 상세 |
|---|---|---|
| 0 | 프로젝트·입력 매핑·픽셀 텍스처 설정 | 아래 1번 |
| 1 | 픽셀 플레이어 (Sprite3D + 애니메이션 + 방향) | [references/01-player-camera.md](references/01-player-camera.md) |
| 2 | 회전/줌 카메라 (SpringArm3D) | [references/01-player-camera.md](references/01-player-camera.md) |
| 3 | 블록 레벨 (GridMap) + 빌보드 소품 | [references/02-level-building.md](references/02-level-building.md) |
| 4 | 조명·그림자·환경·블룸 | [references/03-lighting-postfx.md](references/03-lighting-postfx.md) |
| 5 | DOF·비네트·갓레이 | [references/03-lighting-postfx.md](references/03-lighting-postfx.md) |
| (리메이크) | 기존 2D 게임 맵을 HD-2D로 | [references/04-remake-workflow.md](references/04-remake-workflow.md) |
| 6 | 떨림 제거, 손맛(squash·흔들림·히트스톱·먼지), 볼류메트릭 포그, GI, 색 보정, 스프라이트 노멀맵 | [references/05-motion-quality.md](references/05-motion-quality.md) |
| (대안 스타일) | 3D 전체를 픽셀아트로 렌더링 + 외곽선 | [references/06-pixelated-3d.md](references/06-pixelated-3d.md) |
| 7 | 조명 레시피를 한 겹씩: AA, Ambient 분리, SSAO, Glow, 원경 포그, 야간, 던전 | [references/10-lighting-recipes.md](references/10-lighting-recipes.md) |
| 8 | 옥토패스식 마감: Lit 스프라이트, 낮은 FOV, 포스트 스택, 2.5D 소품, 실내 트릭 | [references/09-octopath-finishing.md](references/09-octopath-finishing.md) |
| 9 | 그림자 프록시, 틸트시프트, 갓레이, 고보, 물, 데칼, Emission | [references/07-graphics-advanced.md](references/07-graphics-advanced.md) |
| 10 | 아트 디렉션: 카메라에 맞춘 아트, 라이트 카드, 디테일 패스 | [references/08-art-direction-finish.md](references/08-art-direction-finish.md) |
| 마감 점검 | 전체 체크리스트 | 07 문서 7.8 |
| (Compatibility) | 저사양·웹 렌더러에서 빠진 기능 대체 | [references/11-compatibility-renderer.md](references/11-compatibility-renderer.md) |
| 11 | UI/UX: 해상도, 픽셀 폰트, 테마, 대화창, 패드 조작, 월드 위 UI | [references/12-ui-ux.md](references/12-ui-ux.md) |
| (물) | 강·호수·바다: 깊이 색, 물가 거품, 굴절, 반짝임 | [references/13-water.md](references/13-water.md) + [scripts/water_hd2d.gdshader](scripts/water_hd2d.gdshader) |
| (날씨·시간) | 비·눈·안개 파티클과 조명 반응, 주야 프리셋 전환 | [references/14-weather-daynight.md](references/14-weather-daynight.md) + [scripts/day_night.gd](scripts/day_night.gd) |
| **먼저 확인** | Sprite3D 정렬(Alpha Cut = Discard), Godot 4.4~4.6에서 바뀐 기본값 | [references/15-sorting-version-updates.md](references/15-sorting-version-updates.md) |

| 상황 | 볼 곳 |
|---|---|
| 8방향 스프라이트 / 대각선 이동 | 01 문서 1.5 |
| 카메라를 돌리면 이동 방향이 어긋남 | 01 문서 1.5 (`$PlayerSpringArm.transform.basis`) |
| 1인칭 ↔ 3인칭 전환 | 01 문서 1.5 |
| 캐릭터나 카메라가 떨림 | 05 문서 5.1 |
| 움직임이 밋밋함 | 05 문서 5.2, 깊게는 **character-animation** 스킬 |
| 전투 타격감이 약함 | 05 문서 5.2, 깊게는 **combat-impact** 스킬 |
| 더 밝고 풍부한 조명 (SDFGI, SSR) | 03 문서 3.7, 05 문서 5.3 |
| 진짜 빛줄기, 안개 | 05 문서 5.3 볼류메트릭 포그 |
| 장면이 평평하고 "게임 기본값" 같음 | 08 문서 8.3 라이트 카드, 10 문서 10.1 |
| 디테일이 부족함 / 마감이 덜 됨 | 07 문서 7.8, 08 문서 8.6, 세트 드레싱·생기·폴리시 전략은 **game-polish** 스킬 |
| 스프라이트 그림자가 카메라를 따라 돎 | 07 문서 7.1 |
| 미니어처 느낌이 안 남 / 스케일이 어색함 | 09 문서 9.2 (FOV 35~45), 07 문서 7.2 |
| 야간 씬, 빛나는 창문 | 10 문서 10.3 |
| 던전, 실내 조명 | 10 문서 10.4, 09 문서 9.5 실내 트릭 |
| 캐릭터가 나무나 지붕에 가려짐 | 09 문서 9.5 전경 가림 마스크 |
| 환경이 너무 거칠고 각짐 | 09 문서 9.4 |
| 프로젝트가 Compatibility 렌더러 | 11 문서 (DOF는 11.2 화면 틸트시프트) |
| UI 글씨가 흐리거나 픽셀이 들쭉날쭉 | 12 문서 12.1 |
| 비네트·틸트시프트가 UI를 덮음 | 12 문서 12.3 |
| 패드로 메뉴 조작이 안 됨 | 12 문서 12.5 |
| 스프라이트끼리 순서가 틀리거나 깜빡임, 캐릭터가 DOF에 흐려짐 | 15 문서 15.1 (Alpha Cut = Discard) |
| 후처리 쿼드를 켜면 파티클·스프라이트가 사라짐 | 15 문서 15.2 |
| 물이 파란 판처럼 보임 / 물속 캐릭터가 사라짐 | 13 문서 13.1, 13.3 |
| 비가 지붕을 뚫음 / 비가 통째로 사라짐 | 14 문서 14.1 (collision_mode, visibility_aabb) |
| 밤이 "어두운 낮"처럼 보임, 낮밤 전환이 튐 | 14 문서 14.4 |
| Godot 4.6+에서 Glow·포그가 영상 수치와 다르게 나옴 | 15 문서 15.4 |
| Filmic / ACES / AgX 중 무엇을 쓸지 | 15 문서 15.4 톤매퍼 고르기 |

## 1. 프로젝트 준비

1. Project Manager → New Project → Renderer **Forward+** V1 [t=0:00:05]
   - Mobile: 동작하지만 파라미터 재조정 필요. V1은 "Compatibility에서는 HD-2D가 동작하지 않는다"고 했지만 V1 [t=0:00:15] 이는 4.1 시절 기준이다. 지금은 대부분 가능하다: SSIL, SDFGI, 볼류메트릭 포그, 카메라 DOF, Decal, FXAA/TAA만 빠지고 대체 기법이 있다 → [references/11-compatibility-renderer.md](references/11-compatibility-renderer.md)
2. Project Settings → Input Map에 액션 추가 (Deadzone 0.5) V1 [t=0:00:35]:
   `move_up` W, `move_right` D, `move_left` A, `move_down` S, `rotate_right` E, `rotate_left` Q, `zoom_in` PageDown, `zoom_out` PageUp
3. 픽셀아트 이미지 Import 탭: Compress **Mode: Lossless**, Detect 3D → **Compress To: Disabled** → Reimport → Preset을 기본값으로 저장 V1 [t=0:05:19] V1 [t=0:05:24]
   ✔ Success: 3D에 올린 스프라이트의 색이 깨지지 않는다(VRAM 압축이 원인이었다) V1 [t=0:05:15]
4. Project Settings(Advanced Settings On) → Rendering → Textures → Canvas Textures → **Default Texture Filter = Nearest** V1 [t=0:05:30]
   ⚠ 이 설정은 2D(캔버스)용이다. **3D에서는 Sprite3D의 Texture Filter와 머티리얼의 Sampling → Filter를 각각 Nearest로** 설정한다(영상도 이후 따로 설정함) V1 [t=0:06:21] V1 [t=0:08:16]

## 2. 핵심 설정 요약 (상세는 references)

**플레이어** — CharacterBody3D → CollisionShape3D(CapsuleShape3D) + Sprite3D + AnimationPlayer V1 [t=0:01:30]–[t=0:03:03]
- Sprite3D: Hframes 5, Vframes 5 (5×5 시트), Pixel Size 0.01, 오른쪽 방향은 왼쪽 프레임 + Flip H V1 [t=0:01:55] V1 [t=0:02:05]
- 애니메이션 `walk`: 프레임당 0.15초 × 7 = 길이 1.05, Loop. 방향마다 트랙을 만들지 말고 `@export var animation_frame` 0~6만 애니메이션하고 `frame = animation_frame + facing * 7`을 코드로 계산 V1 [t=0:02:21]–[t=0:03:13]

**카메라** — 플레이어 → SpringArm3D → Camera3D. 90° 회전과 줌(spring_length 1~4)은 Tween(TRANS_SINE, EASE_OUT, 0.5초)으로 V1 [t=0:04:05]–[t=0:04:58]. Camera3D FOV 75(기본 원근) V1 [t=0:10:52]

**레벨** — BoxMesh + StaticBody3D 베이스 씬 → 블록마다 Inherited Scene → Scene → Export As → MeshLibrary → GridMap으로 칠하기(Shift 드래그 선택, Ctrl+F 채우기) V1 [t=0:05:58]–[t=0:07:27]

**소품** — Sprite3D: Billboard **Y-Billboard**, Shaded On, Alpha Cut **Opaque Pre-Pass**(그림자 드리우기), Texture Filter Nearest V1 [t=0:08:12]–[t=0:08:20]
➕ 반투명 픽셀이 없는 픽셀아트는 캐릭터·소품 모두 Alpha Cut **Discard**가 더 낫다. 기본값(Disabled)은 투명 패스라 정렬·DOF·물 굴절이 깨진다 → 15 문서 15.1

**조명/환경** (값은 화면 그대로. Godot 4.1 기준이라 4.6+에서는 Glow 기본값이 다르다 → 15 문서 15.4)
| 항목 | 설정 |
|---|---|
| DirectionalLight3D | Shadow Enabled, Opacity 0.72, Blur 3.667, PSSM 4 Splits **Split 1 = 0**(블록형 픽셀 그림자), Blend Splits On V1 [t=0:09:10]–[t=0:09:25] |
| Background | Mode Sky, Sky Material **PanoramaSkyMaterial** V1 [t=0:09:46] |
| Tonemap | **Filmic** (부드러운 확산) — ACES는 고대비 V1 [t=0:09:55] |
| SSAO / SSIL | 둘 다 Enabled, 기본값 V1 [t=0:10:00] V1 [t=0:10:03] |
| Glow | Enabled, Blend Mode **Additive**, **Bloom 0.03~0.06**(화면 0.04) V1 [t=0:10:14]–[t=0:10:23] |
| DOF | CameraAttributesPractical: Far Enabled, Far Distance 10, Far Transition 5, **Amount 0.05~0.1** → 리소스로 저장해 **플레이어 Camera3D → Attributes**에만 적용 V1 [t=0:10:28]–[t=0:10:52] |
| Vignette | 카메라 아래 ColorRect + Godot 4로 포팅한 "Color vignette" 셰이더 → [scripts/vignette.gdshader](scripts/vignette.gdshader) V1 [t=0:11:14] |
| God rays | GPUParticles3D + QuadMesh(Size x 10) + Add 블렌딩 + Box 방출 + Gravity 0 V1 [t=0:11:27]–[t=0:12:35] |

## 원칙
- 화면 효과(Bloom, DOF)는 은은하게 시작한다. 과하면 바로 티가 난다 V1 [t=0:10:14] V1 [t=0:10:35]
- 반복 설정은 한 번만 정의: 임포트 프리셋, 머티리얼 복제, Inherited Scene, 저장한 CameraAttributes V1 [t=0:05:24] V1 [t=0:06:35] V1 [t=0:10:47]
- 픽셀아트는 모든 경로에서 Nearest 필터 + 무손실 텍스처 V1 [t=0:05:19] V1 [t=0:08:16]
- 2프레임짜리/평면 표현은 3D에서 트윈·라이트·입체 모델로 업그레이드한다 V2 [t=0:03:48] V2 [t=0:04:58]

## Troubleshooting
- 스프라이트가 흐릿함 → 3D 필터가 Linear → Sprite3D/머티리얼 Texture Filter = Nearest V1 [t=0:06:25]
- 스프라이트 색이 뭉개짐 → VRAM 압축 → Import에서 Lossless + Compress To Disabled V1 [t=0:05:21]
- 블록 텍스처 패턴이 이상함 → 머티리얼 UV1 Scale x 3, y 2, z 1 V1 [t=0:06:18]
- GridMap 블록 사이 틈 → GridMap Cell → Size를 블록 크기에 맞추고 모든 블록을 같은 크기로 V1 [t=0:07:46]
- 알파 스프라이트에 그림자가 없음 → Alpha Cut = Opaque Pre-Pass V1 [t=0:08:16]
- 그림자 경계에 줄이 보임 → Blend Splits On V1 [t=0:09:20]
- 에디터에서 DOF 때문에 작업이 불편함 → DOF를 WorldEnvironment에서 빼고 플레이어 Camera3D에만 적용 V1 [t=0:10:41]
- 셰이더 에러 "SCREEN_TEXTURE has been removed in favor of using hint_screen_texture" → `uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;` 추가, `hint_color` → `source_color` V1 [t=0:11:14]

## Source
- [V1] "HD-2D Style in Godot 4.1" — https://www.youtube.com/watch?v=ZM9e2yKaybg (12:56). 자막: 영어 원본 자막. 약 12분 유용 / 1분 건너뜀(인트로, 후원 홍보)
- [V2] "Can Godot Handle HD-2D? I Rebuilt Chrono Trigger's End of Time!" — https://www.youtube.com/watch?v=tNL8bKycdjk (6:38). 자막: 영어 자동 자막. 약 5분 유용 / 1.5분 건너뜀(다른 게임 소개, Patreon, 아웃트로)
- [V3] "HD-2D Style in Godot 4.0" — Gamedev Aki — https://www.youtube.com/watch?v=A7txKkBkgXg (4:19). 자막: 영어 원본 자막. 약 4분 유용
- [V4] "HD-2D Character Code in Godot 4.0" — Gamedev Aki — https://www.youtube.com/watch?v=NZ7EP1Kt_sI (3:48). 자막: 영어 원본 자막. 약 3.3분 유용
- [V5] "3D Pixel Art in Godot 4.4 (Tutorial)" — Wabsa Studios — https://www.youtube.com/watch?v=gcdYZzAqkJ0 (8:04). 자막: 영어 원본 자막. 약 5분 유용
- 2026-12-07 video-to-skill로 추출. 컨택트 시트 64장 전부 검토(V1 28, V2 9, V3 9, V4 8, V5 10)
- [V6] "Basic Environment and Lighting Setup in Godot" — Kay Lousberg — https://www.youtube.com/watch?v=Vfr3n4WKsc0 (31:47). 약 30분 유용 / 1.5분 건너뜀
- [V7] "Making Beautiful Top-down Worlds" — Eastshade Studios — https://www.youtube.com/watch?v=JPQ2NVwm1Xk (13:02). Unity/Blender 화면, Godot 대응은 ⚠ 추론
- [V8] "How to make HD 2D Games in Unreal Engine 5" — Cobra Code — https://www.youtube.com/watch?v=SEk51GQdeag (9:14). UE5 화면, Godot 대응은 ⚠ 추론
- 2026-12-08 추가 컨택트 시트 63장 검토(V6 34, V7 15, V8 14) → 총 127장
- 07 문서: godotshaders.com, Godot 포럼, 공식 문서(링크는 문서 안에)
- 11, 12 문서: Godot 4.7 공식 문서(렌더러 비교표, 해상도, 폰트, 포커스, Label, Camera3D)와 일반 게임 UI 관행. 영상 출처 없음
- 05 문서: Godot 공식 문서, Godot 포럼, Unreal Engine 개발자 인터뷰(링크는 문서 안에)
- 13, 14, 15 문서(2026-12-10): 영상 출처 없음. Godot 저장소의 문서 원본을 읽었다 — raw.githubusercontent.com/godotengine/godot의 doc/classes/*.xml(Environment 4.4/4.5/4.6/master, BaseMaterial3D 4.4/4.5/master, SpriteBase3D, VisualInstance3D, Material, GPUParticles3D, ParticleProcessMaterial, GPUParticlesCollisionHeightField3D, Light3D, ProceduralSkyMaterial)과 godotengine/godot-docs의 rst(3d_rendering_limitations, screen-reading_shaders, advanced_postprocessing, spatial_shader, environment_and_post_processing, volumetric_fog, particles/collision, particles/subemitters, compositor, upgrading_to_godot_4.4/4.5/4.6). 문서별 링크는 각 문서 끝 "근거" 절. water_hd2d.gdshader와 day_night.gd는 새로 썼고 실행하지 않았다
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
