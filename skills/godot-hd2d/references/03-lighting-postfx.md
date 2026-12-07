# 3. 조명, 환경, 포스트 효과 [V1]

## 3.1 DirectionalLight3D 그림자
1. **DirectionalLight3D** → Shadow **Enabled** → 각도 조정 (화면 Rotation 약 -220.6, 23.1, 0 ⚠ 일부 판독 불확실) [t=0:09:10]
2. 부드럽게: **Opacity 0.72**, **Blur 3.667** [t=0:09:15]
3. 블록형 픽셀 그림자: Directional Shadow (Mode PSSM 4 Splits) → **Split 1 = 0** [t=0:09:20]
4. 스플릿 경계가 보이면 **Blend Splits On** (화면: Split 2 0.2, Split 3 0.5, Fade Start 0.8, Max Distance 100, Pancake Size 20) [t=0:09:25]

## 3.2 WorldEnvironment
1. **WorldEnvironment** → New Environment → Background **Mode: Sky** [t=0:09:35]
2. Sky Material = **PanoramaSkyMaterial**, Panorama에 스카이 이미지 (Filter On, Process Mode Automatic, Radiance Size 256) [t=0:09:47]
   판단: 회화풍 스카이박스가 옥토패스풍에 가장 잘 맞는다 [t=0:09:32]
3. Tonemap **Filmic** (Exposure 1, White 1). 부드러운 확산 룩을 원하면 Filmic, 강한 대비를 원하면 ACES [t=0:09:55]
4. **SSAO Enabled** (기본값 Radius 1, Intensity 2, Power 1.5) → 모서리 음영이 생긴다 [t=0:10:03]
5. **SSIL Enabled** (Radius 5, Intensity 1) → 간접광을 흉내 낸다 [t=0:10:10]
6. **Glow Enabled**, Blend Mode **Additive**, **Bloom 0.03~0.06** (화면 0.04; Intensity 0.8, Strength 1, HDR Threshold 1, HDR Scale 2) [t=0:10:14]–[t=0:10:23]
   ❌ Bloom 1처럼 큰 값을 쓰면 화면이 하얗게 날아간다 [t=0:10:20]

## 3.3 틸트시프트 느낌의 DOF
1. WorldEnvironment → Camera Attributes → **New CameraAttributesPractical** [t=0:10:28]
2. **DOF Blur → Far Enabled** (Far Distance 10, Far Transition 5) [t=0:10:35]
3. **Amount 0.05~0.1** (화면에서 실험하며 0.14까지 올림) [t=0:10:41]
4. 원하는 값이 나오면 Camera Attributes 드롭다운 → **Save** → WorldEnvironment에서는 제거 [t=0:10:47]
5. 플레이어 **Camera3D → Attributes → Quick Load**로 저장한 리소스 지정 (Camera3D: FOV 75, Near 0.05, Far 4000) [t=0:10:52]
   이유: 에디터에서는 블러 없이 레벨 작업을 하고, 게임에서만 블러가 보이게 한다 [t=0:10:41]

## 3.4 비네트
1. godotshaders.com의 "Color vignette"를 Godot 4용으로 고친다. 직접 만들 필요 없다 [t=0:11:08]
2. 트리: `CameraRotation / Camera3D / ColorRect` → Material = ShaderMaterial, Shader = [../scripts/vignette.gdshader](../scripts/vignette.gdshader) [t=0:11:14]
3. Godot 4 포팅 포인트: `hint_color` → `source_color`, `uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;` 추가 [t=0:11:17]
➕ ColorRect는 Anchors Preset **Full Rect**로 화면을 덮고 Mouse → Filter = **Ignore**로 둔다(영상에 없음, 입력을 막지 않게).

## 3.5 갓레이 (GPUParticles3D)
1. **GPUParticles3D** 생성 [t=0:11:27]
2. Draw Passes → Pass 1 = **QuadMesh** → Material **StandardMaterial3D** → Albedo Texture = 파티클 텍스처 [t=0:11:37]
3. **Vertex Color → Use as Albedo On** [t=0:11:40]
4. 검은 배경 + 흰 형태 텍스처: **Transparency Alpha**, **Blend Mode Add** [t=0:11:48] (⚠ 캡처 화면은 Mix였음. 내레이션 기준 Add)
5. Drawing → **Local Coords On** (노드를 회전해 빛의 각도를 만든다) [t=0:11:51]
6. Time → **Lifetime** 늘리기, **Randomness** 추가 [t=0:11:52] (⚠ 값 판독 불가)
7. QuadMesh **Size x 10**처럼 길게 만들어 광선 모양으로 [t=0:12:05]
8. Process Material → Emission Shape **Box** [t=0:12:12]
9. **Gravity 0, 0, 0**, Initial Velocity / Linear Accel / Radial Accel Min 0.1 / Max 0.5 [t=0:12:16]–[t=0:12:22]
10. Scale Min 1 / Max 5, **Turbulence On**, 마지막으로 색 [t=0:12:25] [t=0:12:35]

✔ Success: 길고 반투명한 빛줄기가 기울어진 채 천천히 떠다닌다.

## 3.6 노멀맵 + 깜빡이는 램프 [V2]
- 바닥 타일 머티리얼마다 노멀맵을 넣는다. 그러면 조명을 받을 때 코블스톤 요철이 살아난다 V2 [t=0:04:04] (⚠ 노멀맵을 만든 툴은 나오지 않음)
- 램프에 라이트를 달고 코드로 깜빡이게 한다 V2 [t=0:04:15] (⚠ 코드 미공개. ➕ 예: OmniLight3D의 `light_energy`를 `_process`에서 `randf_range`로 조금씩 흔든다)

## 3.7 대안 프리셋: 더 밝고 풍부한 룩 [V3]
같은 작가의 Godot 4.0 영상에서 쓴 값이다. 3.2보다 GI와 반사를 더 많이 쓴다. 의미를 모르는 설정은 **극단값을 넣어 차이를 본 다음** 고른다 V3 [t=0:02:14]
| 항목 | 값 (화면 그대로) |
|---|---|
| Sky | PanoramaSkyMaterial, Process Mode High-Quality, Radiance Size 256 V3 [t=0:02:29] |
| Tonemap | **ACES**, Exposure 1.1, White 1 V3 [t=0:02:29] |
| SSR | Enabled, Max Steps 32, Fade In 0.15, Fade Out 2, Depth Tolerance 0.2 V3 [t=0:02:29] |
| SSIL | Enabled, Radius 5, Intensity 3, Sharpness 0.3, Normal Rejection 1 V3 [t=0:02:29] |
| SDFGI | Enabled, Use Occlusion On, Read Sky Light On, Bounce Feedback 0.5, Cascades 4, Min Cell Size 0.2, Y Scale 75% V3 [t=0:02:31] |
| Glow | Enabled, Normalized On, Intensity 2, Strength 1.05, **Bloom 0.2**, Blend Mode Softlight V3 [t=0:02:31] |
| Adjustments | Enabled, Brightness 1.2, Contrast 1.1, Saturation 1 V3 [t=0:02:31] |
| DOF | CameraAttributesPractical, **Far만** On, Far Distance 3, Transition 5, Amount 0.1 V3 [t=0:02:31] |
| DirectionalLight3D | Energy 0.6, Indirect Energy 2, Bake Mode Dynamic, Shadow Opacity 0.8, Blur 1.5 V3 [t=0:02:26] |
선택 기준: 3.2(V1)는 Filmic + Additive 글로우로 부드럽고 은은한 룩, 3.7(V3)은 ACES + SDFGI + SSR로 밝고 대비가 강한 룩이다.

## 3.8 더 단순한 비네트 [V3]
`Camera3D > CanvasLayer > ColorRect`(Full Rect)에 [../scripts/vignette_simple.gdshader](../scripts/vignette_simple.gdshader)를 건다. 최종값: Color 검정, Multiplier 0.1, Softness 0.9 V3 [t=0:03:28] [t=0:03:36]
3.4의 셰이더와 달리 화면 텍스처를 읽지 않고, 가장자리만 반투명 검정으로 덮는다. 그래서 더 가볍다.

## 3.9 움직이는 배경: 낙엽 + 하늘 회전 [V3]
- World에 `GPUParticles2D`(화면 공간)를 추가한다. Texture = 낙엽 이미지, Emission Shape **Box**(Extents 50, 50, 50로 화면 전체), Gravity X를 **양수**로(왼쪽 위 → 오른쪽 아래) V3 [t=0:03:45]–[t=0:03:55]
- 최종값: Amount 50, Lifetime 20, Fixed FPS 30, Direction (1, 0, 0), Spread 45, Scale Min 0.01 / Max 0.1 V3 [t=0:03:55]
- 하늘을 천천히 회전시킨다(코드 미공개). ➕ 예: `$WorldEnvironment.environment.sky_rotation.y += delta * 0.01`
