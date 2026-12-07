# 9. 옥토패스식 마감 — 개발진이 실제로 쓴 방법 [V8]

출처는 Cobra Code의 "How to make HD 2D Games in Unreal Engine 5"다. 옥토패스 개발진의 발표 슬라이드(UE4 Fest, CGWORLD 기사)를 근거로 Unreal에서 재현한다. Unreal의 이름과 값은 화면 그대로 옮겼고, **Godot 대응은 모두 ⚠ 추론**이다(단위가 1:1로 바뀌지 않는다).
대원칙: 커스텀 이펙트 없이 엔진 기본 포스트프로세스만 썼고, **맵마다 값을 따로 조정**했으며, 모든 효과는 **약하게** 걸었다 V8 [t=0:04:17] [t=0:04:46]

## 9.1 스프라이트를 장면에 앉히기
1. **스프라이트가 빛을 받게**: Unlit 머티리얼을 Lit 머티리얼(`MaskedLitSpriteMaterial`)로 바꾼다. 옆에 색 있는 라이트를 두면 스프라이트가 그 색으로 물드는지 확인한다 V8 [t=0:02:25] [t=0:02:28]
   ⚠ Godot: Sprite3D **Shaded = On**, Alpha Cut = **Discard**(Masked에 해당) 또는 Opaque Pre-Pass
2. **스프라이트가 그림자를 드리우게**: Cast Shadow를 켠다(기본은 꺼져 있다) V8 [t=0:02:22]
   ⚠ Godot: 기본으로 켜져 있다. 그림자가 카메라를 따라 돈다면 07 문서 7.1을 본다.
3. **해는 카메라 쪽 대각선 앞에서**: 빛이 뒤에서 오면 빌보드의 앞면이 그늘진다. 해를 앞쪽 대각선에 두면 그림자도 보기 좋은 대각선으로 떨어진다 V8 [t=0:02:34] [t=0:02:40]
   ⚠ Godot: DirectionalLight3D를 카메라 등 뒤 위쪽에서 비스듬히 비추게 둔다(예: X -45°, Y는 카메라 방향 ±30~45°)
4. **어두운 곳에서는 캐릭터에 랜턴을**: 캐릭터 자식으로 SpotLight를 달고, 회전을 Absolute로 둬서 캐릭터가 돌아도 항상 앞을 비추게 한다. 화면값: Intensity 11531.44 (Unitless), Attenuation Radius 1000, Outer Cone Angle 44° V8 [t=0:03:00]
   ⚠ Godot: 플레이어 자식으로 `SpotLight3D`를 두고 `top_level = true`(부모 회전 무시)로 설정한 뒤, `_process`에서 위치만 따라가게 한다. Range 약 10m, 그림자 On.
5. **이펙트에는 포인트 라이트를 같이**: 파티클만으로는 VFX가 붕 떠 보인다. 그래서 개발진은 이펙트가 나올 때 포인트 라이트를 함께 생성했다 V8 [t=0:03:11] [t=0:03:15]
   ⚠ Godot: VFX 씬에 OmniLight3D를 넣고 Tween으로 `light_energy`를 0 → 최대 → 0(0.2~0.5초)으로 움직인 뒤 `queue_free()`
   ```gdscript
   # ⚠ 예시 (영상 밖)
   func flash(light: OmniLight3D, peak := 4.0, time := 0.4):
       var t = create_tween()
       t.tween_property(light, "light_energy", peak, time * 0.25)
       t.tween_property(light, "light_energy", 0.0, time * 0.75)
   ```

## 9.2 카메라: 낮은 FOV로 멀리서
- 첫 프로토타입에서 "스케일이 안 맞아 보이는" 원인은 FOV였다. 카메라를 **아래로 20°** 기울이고, **FOV 35~45°**로 낮춰 멀리서 찍으면 원근 왜곡이 줄어 미니어처처럼 보인다 V8 [t=0:03:43] [t=0:03:52]
  화면값: SpringArm Absolute Rotation (0, -20, -90), Target Arm Length 3500 V8 [t=0:03:52]
- ⚠ Godot: 01 문서의 카메라(FOV 75)보다 훨씬 좁다. `Camera3D.fov = 35~45`로 낮추고, 그만큼 SpringArm 길이를 늘려 화면 속 캐릭터 크기를 유지한다. ⚠ FOV 수치를 입력하는 화면은 나오지 않았다(내레이션 기준).

## 9.3 포스트프로세스 스택 (옥토패스 기준값)
| 효과 | 옥토패스/영상 값 | ⚠ Godot 대응 |
|---|---|---|
| 컬러 그레이딩 | 채도와 대비를 1.0에서 **살짝** 올림(Contrast 1.1 화면, 채도 1.04~1.19 사이 드래그). 던전은 강한 감마로 어둡게 V8 [t=0:04:21]–[t=0:04:35] | Environment → Adjustments: Saturation 약 1.1, Contrast 약 1.1. 던전은 Brightness를 낮추거나 Color Correction LUT 사용 |
| Bloom | "많이 쓰되 과하지 않게": Intensity **1.6** V8 [t=0:04:39] [t=0:04:46] | Glow. 수치는 1:1이 아니다. 밝은 곳(촛불, 빛줄기) 주변만 번지게 맞춘다 |
| 렌즈 플레어 | **아주 약하게**. 사실상 해돋이와 해 질 녘에만 느껴지게 V8 [t=0:04:57] [t=0:05:05] | 내장 기능 없음 → 07 문서 7.3의 Compositor 플레어 애드온, 또는 태양 고도가 낮을 때만 켠다 |
| 앰비언트 큐브맵 | 햇빛이 닿지 않는 그늘을 따뜻하게 띄운다(Skylight 대신) V8 [t=0:05:09] [t=0:05:15] | Environment → Ambient Light: Source = **Color**, 따뜻한 색, Energy 0.3~0.6 (하늘과 분리된 "그림자 띄우기") |
| 비네트 | 기본값 0.4 → **0.2**로 낮춤 V8 [t=0:05:23] [t=0:05:36] | 비네트 셰이더 강도를 모서리 어둡기 20% 정도로 |
| DOF | HD-2D에서 **가장 중요한 설정**. 옥토패스는 Bokeh DOF(오각형 보케). UE5 화면값: Aperture F-stop **4.0**, Sensor Width **600**, Focal Distance는 카메라-캐릭터 거리 V8 [t=0:04:07]–[t=0:04:12] [t=0:05:41] [t=0:05:52] | CameraAttributesPractical: Near와 Far를 둘 다 켜고 초점을 캐릭터 거리에 맞춘다. Project Settings → Rendering → Camera → Depth of Field의 Bokeh Shape와 Quality를 올린다. 물리 카메라처럼 다루려면 CameraAttributesPhysical(초점 거리, 조리개) |
| 효과 비교 | "Base color only"와 "With post-processing"을 나란히 놓고 비교한다 V8 [t=0:06:10] | 07, 08 문서처럼 효과를 켜고 끄며 비교한다 |

- **맵별 프로파일**: 전역에 한 세트만 두지 않는다. 맵마다 값을 다르게 하고, 일부 효과는 옵션 메뉴에서 플레이어가 조절할 수 있게 했다 V8 [t=0:04:17]
  ⚠ Godot: 맵마다 `Environment`와 `CameraAttributes` 리소스(.tres)를 따로 만들고, 씬이 바뀔 때 `WorldEnvironment.environment`를 교체한다(구역 경계에서는 Area3D + Tween으로 섞는다).
- 자신이 없으면 잘 만든 맵의 설정을 가져다 시작한다 V8 [t=0:04:29]

## 9.4 환경 에셋: 캐릭터만 선명하게
- 옥토패스 개발진의 결론: "향수"식(로우폴리 + 텍스처 필터 없음)은 버렸다. "새로운" 방식은 **하이폴리 + 텍스처 필터 적용**이다. 로우폴리는 조명이 고르지 않게 떨어지고, 환경까지 픽셀이 날카로우면 너무 거칠어 보인다 V8 [t=0:06:50] [t=0:06:53] [t=0:07:05]
  ⚠ Godot: **캐릭터 Sprite3D만 Nearest**로 두고, 환경 머티리얼은 **Linear Mipmap**(또는 Anisotropic)으로 둔다. GridMap 블록도 모서리를 둥글게 하거나 폴리곤을 늘리면 조명이 매끈해진다. 다만 블록형 픽셀 스타일(01~02 문서)을 원한다면 Nearest도 유효한 선택이다. 스타일을 정하고 나서 통일한다.
- 마켓의 스타일라이즈드 에셋을 쓸 때는 텍스처 최대 크기를 **256(또는 128)**으로 낮추면 픽셀 느낌에 가까워진다. 다만 처음부터 이 스타일로 만든 에셋이 가장 좋다 V8 [t=0:06:36] [t=0:06:45]
  ⚠ Godot: 텍스처 Import → Process → **Size Limit = 256** → Reimport (여러 파일을 한꺼번에 선택해 바꿀 수 있다)
- **2.5D 소품**: 통, 자루, 과일은 평면 스프라이트를 **살짝 휘거나 꺾은 판**으로 만든다. 2D와 3D의 중간이라 캐릭터와 잘 어울리고, 픽셀 느낌과 조명을 둘 다 얻는다. 크기는 캐릭터와 비교하기 쉽게 맞춘다 V8 [t=0:07:17] [t=0:07:19]
  ⚠ Godot: 소품 텍스처를 QuadMesh 2~3장에 나눠 V자나 곡면으로 꺾어 배치한다. 빌보드가 아니라 고정 각도, Shaded, Alpha Scissor, Cast Shadow On.
- **블록 맵의 단점**(각져 보임, 데이터가 무거움, 손이 많이 감)은 **모듈러 에셋을 섞어서** 보완했다 V8 [t=0:07:46] [t=0:07:48]
  ⚠ Godot: GridMap 위에 일반 MeshInstance3D 소품과 지형을 섞어 블록 느낌을 깬다. 강은 Path3D + CSGPolygon3D(Path 모드)로 만든다.

## 9.5 연출 트릭
- **실내 축소 트릭**: 건물 외관은 작게 축소돼 있어서 실내에 캐릭터가 맞지 않는다. 그래서 문으로 들어갈 때 **캐릭터 크기와 카메라 거리를 동시에 절반으로** 바꾼다. 화면 속 캐릭터 크기는 같은데 실내 공간은 두 배가 된다 V8 [t=0:08:04] [t=0:08:16]
  ⚠ Godot: 문 Area3D의 `body_entered`에서, 페이드아웃 중에 `player.scale = Vector3.ONE * 0.5`, `spring_arm.spring_length *= 0.5`를 같은 프레임에 바꾼다. DOF 초점 거리도 함께 절반으로 한다.
- **전경 가림 마스크**: 캐릭터보다 카메라 쪽에 있는 오브젝트는 캐릭터 주변을 원형으로 투명하게 만든다 V8 [t=0:08:26] [t=0:08:34]
  ⚠ Godot: [../scripts/occlusion_fade.gdshader](../scripts/occlusion_fade.gdshader). Project Settings → Shader Globals에 `player_position`(vec3)을 추가하고, 플레이어 스크립트에서 매 프레임 `RenderingServer.global_shader_parameter_set("player_position", global_position)`을 호출한다.
- **흔들리는 오브젝트**: 빨래, 깃발, 풀은 버텍스 컬러를 칠한 부분만 흔든다. R/G/B 채널마다 다른 흔들림 세 종류를 섞어 쓴다 V8 [t=0:08:47]
  ⚠ Godot: [../scripts/sway_vertex_color.gdshader](../scripts/sway_vertex_color.gdshader). Blender에서 흔들릴 부분에 버텍스 컬러를 칠해 내보낸다.
