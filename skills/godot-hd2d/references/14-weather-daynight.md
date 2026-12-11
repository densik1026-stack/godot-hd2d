# 14. 날씨(비·눈·안개)와 주야 전환

➕ 영상 출처 없음. 프로퍼티 이름과 기본값은 Godot 클래스 문서 원본(godot 저장소 doc/classes/*.xml, 2026-12-10 확인)에서 확인했다. 수치(Amount, 속도 등)는 문서 근거가 없는 시작값이고, **Godot에서 실행해 보지 않았다.**

대원칙: 날씨는 파티클만이 아니다. **파티클 + 조명 변화 + 바닥 반응**이 같이 바뀌어야 "비가 온다"로 읽힌다. 파티클만 얹으면 화면 위 필터처럼 보인다.

## 14.1 비
노드: `Weather(Node3D)` → `Rain(GPUParticles3D)` + `Splash(GPUParticles3D)` + `GPUParticlesCollisionHeightField3D`. `Weather`는 플레이어를 따라가게 한다(위치만, 회전은 따라가지 않는다).

**Rain (GPUParticles3D)**
| 프로퍼티 | 값 | 이유 |
|---|---|---|
| `amount` | 800~2000 | 카메라가 멀고 FOV가 낮아(09 문서 9.2) 화면에 보이는 부피가 크다 |
| `lifetime` | 1.0 | 떨어지는 높이 ÷ 속도 |
| `preprocess` | 1.0 | 씬 시작 때 이미 내리고 있게 한다. 0이면 첫 1초 동안 하늘이 비어 있다 |
| `local_coords` | **false** | true면 플레이어가 움직일 때 빗줄기 전체가 같이 끌려간다 |
| `transform_align` | **Y to Velocity** (`TRANSFORM_ALIGN_Y_TO_VELOCITY`) | 쿼드의 긴 축이 낙하 방향을 따른다. 바람을 넣으면 저절로 기운다 |
| `visibility_aabb` | 낙하 부피 전체를 덮게. 예: AABB(-15, -12, -15, 30, 24, 30) | 기본값은 8m 상자다. 화면이 이 상자를 벗어나면 **비 전체가 통째로 사라진다**. 충돌도 이 안에서만 일어난다 |
| `fixed_fps` | 30(기본), 지붕을 뚫으면 60 | 빠른 입자는 얇은 충돌체를 통과한다 |
| Draw Pass 1 | QuadMesh 0.02 × 0.5m | 화면에서 1~2픽셀 폭의 줄 |
| 머티리얼 | StandardMaterial3D: Shading **Unshaded**, Transparency Alpha, Albedo (0.8, 0.9, 1.0, **0.35**), **Vertex Color → Use as Albedo On** | Use as Albedo가 꺼져 있으면 `color_ramp`, `alpha_curve`가 보이지 않는다 |

**Process Material (ParticleProcessMaterial)**
- `emission_shape` = Box, `emission_box_extents` = (14, 0.5, 14) (반 크기다), 노드 위치는 플레이어 위 10m
- `direction` = (0, -1, 0), `spread` = 2, `initial_velocity_min/max` = 18 / 22, `gravity` = (0, 0, 0)
- 바람: `direction`을 (0.25, -1, 0)처럼 기울인다. 폭풍은 0.5까지.
- `collision_mode` = **Hide On Contact** (`COLLISION_HIDE_ON_CONTACT`). 이게 없으면 비가 지붕과 동굴 천장을 뚫고 실내에 내린다.

**충돌: GPUParticlesCollisionHeightField3D**
- `follow_camera_enabled` = true, `size` = (30, 24, 30), `resolution` = 512(기본 1024는 이 넓이에 과하다), `update_mode` = When Moved
- 위에서 내려다본 높이맵이라 **처마 밑, 다리 밑, 동굴 안은 표현하지 못한다**(위가 막혀 있으면 그 지붕 높이에서 비가 멈출 뿐이다). 실내 맵에서는 Rain 노드 자체를 끈다.
- 충돌이 안 될 때 확인 순서: ① `collision_mode`가 Disabled가 아닌가 ② `visibility_aabb`가 충돌 노드와 겹치는가 ③ 파티클의 Visibility Layer와 충돌 노드 Cull Mask가 겹치는가 ④ GPUParticles3D인가(CPUParticles3D는 충돌 불가)

**튀는 물방울: 서브 이미터**
1. `Splash`(GPUParticles3D): `amount` 300, `lifetime` 0.25, QuadMesh 0.08m, 흰 3×3px 텍스처(Nearest), `initial_velocity` 1~1.5 위쪽, `spread` 60, Gravity (0, -9.8, 0)
2. Rain 노드의 **Sub Emitter** = Splash 노드 경로
3. Rain의 Process Material → Sub Emitter → **Mode = At Collision**, `sub_emitter_amount_at_collision` = 1
- Splash는 서브 이미터로 지정되는 순간 스스로 방출하지 않는다. Emitting을 켜도 소용없다(정상).
- 물방울이 드문드문 나오면 Splash의 `amount`가 한도다. 그 값을 올린다.
- ⚠ Compatibility 렌더러에서 서브 이미터가 되는지 확인하지 못했다(`emit_particle()`은 Compatibility 미지원이라고 문서에 있다). 안 되면 Splash를 바닥 높이의 독립 Box 이미터로 돌린다.

**비 올 때 같이 바꾸는 것** (Tween 1.5~3초)
| 대상 | 맑음 → 비 |
|---|---|
| DirectionalLight3D `light_energy` | × 0.5~0.6, 색을 차갑게. `shadow_opacity`도 0.4로 낮춘다(흐린 날은 그림자가 옅다) |
| Environment `ambient_light_energy` | × 1.2 (그늘과 양지의 차이를 줄인다) |
| `adjustment_saturation` | 1.1 → 0.85 |
| 포그 | `fog_density`를 올리고 `fog_light_color`를 회청색으로 (14.3) |
| Glow | 그대로 둔다. 창문·랜턴의 Emission이 비 오는 날 더 돋보인다 (10 문서 10.3) |
| 바닥 | 물웅덩이 Decal(07 문서 7.6)을 알파 0 → 1로. Forward+면 SSR이 웅덩이에 걸린다 |
| 소리 | 빗소리 루프 볼륨을 같은 Tween으로 |

- 세기 조절과 시작·끝은 `amount_ratio`(0~1)를 Tween한다. `amount`를 바꾸면 파티클이 전부 리셋되고, `emitting`을 끄면 뚝 끊긴다.
- 번개: DirectionalLight3D `light_energy`를 3.0으로 0.05초, 0.1초 쉬고 한 번 더, 0.4초에 걸쳐 원래 값으로. 천둥 소리는 0.3~2초 뒤. 화면 플래시의 접근성 규칙은 **combat-impact** 스킬을 따른다.

## 14.2 눈
Rain과 같은 구조에서 바꾸는 값만 적는다.
- `amount` 300~600, `lifetime` 7, `preprocess` 7
- `initial_velocity_min/max` 0.8 / 1.5, `gravity` (0, -0.3, 0), `spread` 15
- `turbulence_enabled` = true, `turbulence_noise_strength` 0.5~1.0, `turbulence_noise_scale` 4, `turbulence_influence_min/max` 0.1 / 0.3 → 좌우로 흔들리며 내린다
- `scale_min/max` 0.6 / 1.6, `transform_align` = **Z-Billboard**
- Draw Pass: QuadMesh 0.05m, 흰 3×3px 또는 십자 5×5px 텍스처, **Nearest**, Unshaded, 알파 0.9
- `collision_mode` = Hide On Contact. 튀는 서브 이미터는 쓰지 않는다.
- 같이 바꾸는 것: 앰비언트를 푸른 흰색으로 밝게(`ambient_light_energy` × 1.3), `adjustment_saturation` 0.9, 원경 포그를 흰색으로. 쌓인 눈은 지형 타일을 바꾸거나 흰 Decal로 덮는다.
- 눈보라: `direction` (1, -0.3, 0), 속도 8~12, `amount` × 3, `fog_density`를 크게.

**꽃잎·낙엽·반딧불·먼지**는 눈의 변형이다(텍스처와 색, 속도만 바꾼다). 날씨가 없는 맑은 맵에도 이런 "공기 입자" 하나는 항상 띄운다. 화면 공간 낙엽은 03 문서 3.9, 반딧불은 07 문서 7.7.

## 14.3 안개
| 종류 | 설정 | 쓸 곳 |
|---|---|---|
| 원경 포그(거리) | Environment Fog: `fog_mode` = **Depth**, `fog_depth_begin` 15~25, `fog_depth_end` 60~100, `fog_depth_curve` 1, `fog_density` = 최대 농도(Depth 모드에서는 밀도가 아니라 상한이다) | 캐릭터 주변은 선명하고 먼 곳만 묻힌다. 기본 Exponential 모드는 가까운 곳부터 뿌예져서 HD-2D의 낮은 FOV·먼 카메라에서 캐릭터까지 흐려진다 |
| 하늘색에 녹이기 | `fog_aerial_perspective` 0.5~1.0 (Background Mode가 Sky일 때만) | 원경이 하늘과 이어진다. 10 문서 10.1의 원경 포그와 같은 목적 |
| 바닥 안개 | `fog_height` = 지면 + 0.5, `fog_height_density` 0.5~2 | 늪, 묘지, 새벽 |
| 덩어리 안개 | `FogVolume`(Shape Box/Ellipsoid) + `FogMaterial`: Density 0.2~1.0, Height Falloff 2~5, Edge Fade 0.3, Density Texture = NoiseTexture3D(**64³ 이하**). Environment → Volumetric Fog Enabled, 전역 `volumetric_fog_density` = **0** | 골짜기, 물 위, 동굴 입구. Forward+ 전용 |
| 빛줄기만 | 전역 `volumetric_fog_density` = 0.0001 + 라이트마다 Volumetric Fog Energy를 200~5000으로 | 안개 없이 창문·횃불 빛줄기만 (05 문서 5.3 보충) |

- FogVolume이나 라이트가 빠르게 움직이면 Temporal Reprojection 때문에 잔상이 끌린다. 움직이는 안개는 `volumetric_fog_temporal_reprojection_amount`를 0.9 → 0.7로 낮추고, 0.5초 안에 사라지는 VFX 라이트(09 문서 9.1)는 Volumetric Fog Energy = 0으로 둔다.
- **Godot 4.6부터 볼류메트릭 포그가 더 밝게 섞인다.** 4.5 이하에서 맞춘 값을 4.6에 가져오면 뿌옇다 → Density나 라이트의 Volumetric Fog Energy를 낮춘다.
- 스프라이트만 안개를 안 받게 하려면 머티리얼의 `disable_fog`를 켠다. ⚠ Sprite3D는 머티리얼을 직접 노출하지 않으므로 Material Override가 필요하다(15 문서 15.3 참고). 보통은 스프라이트도 안개를 받는 쪽이 장면에 잘 앉는다.
- Compatibility: 볼류메트릭 포그와 FogVolume이 없다. 덩어리 안개는 `light_card.gdshader`(08 문서 8.3)에 노이즈 마스크를 넣은 쿼드 2~3장을 다른 속도로 흘려 대신한다. ⚠ `fog_mode` = Depth가 Compatibility에서 동작하는지는 확인하지 못했다.

## 14.4 주야 전환
**먼저 방식을 고른다.** HD-2D에서는 연속 시계(해가 하늘을 한 바퀴 도는 방식)보다 **시간대 프리셋 전환**이 맞다.
- 해가 실제 궤도를 돌면 정오에는 머리 위에서 내리쬐어 그림자가 발밑에 뭉치고, 아침저녁에는 카메라 뒤나 옆으로 가서 빌보드 앞면이 그늘진다. 09 문서 9.1의 "해는 카메라 쪽 대각선 앞"을 하루 중 대부분 어기게 된다.
- 프리셋 방식은 시간대마다 아트 디렉터가 고른 각도·색을 쓴다. 낮/저녁/밤 3개면 충분하고, 버튼 한 번이나 이벤트로 바꾼다.
- 연속 시계가 꼭 필요하면(농사, 일정 시스템): 시각은 0~1 실수로 굴리되 화면은 여전히 프리셋 3~4개 사이를 보간한다. 해 고도는 **25°~60° 안에 가둔다.**

**구현**: [../scripts/day_night.gd](../scripts/day_night.gd)를 씬에 붙이고 `sun`, `world_env`를 지정한 뒤 `set_phase(&"night")`를 부른다. 하는 일:
1. 해의 `light_energy`를 0까지 내린다 → 꺼진 순간 회전을 새 각도로 바꾼다 → 다시 올린다. **켜진 채로 회전시키지 않는다.** 그림자가 바닥을 쓸고 지나가고, 그림자 캐스케이드가 프레임마다 다시 그려져 일렁인다.
2. 환경 값(`ambient_light_color`, `ambient_light_energy`, `background_energy_multiplier`, `fog_light_color`, `adjustment_saturation`)은 전체 시간에 걸쳐 따로 Tween한다. 해가 0인 순간에도 화면이 꺼지지 않는다.
3. 끝나면 `phase_changed` 시그널을 낸다. 여기에 아래 반응을 연결한다.

**밤이 될 때 같이 바꾸는 것** (값은 10 문서 10.3)
- 창문·가로등·횃불: `night_lights` 그룹의 OmniLight3D `light_energy`와 머티리얼 Emission Energy를 0 → 목표값으로 Tween. 한꺼번에 켜지 말고 0.1~0.3초씩 어긋나게 켠다.
- 반딧불 파티클 켜기, 새소리 → 벌레 소리, NPC 배치 교체.
- 하늘: **PanoramaSkyMaterial은 두 장을 섞을 수 없다.** `background_energy_multiplier`만 낮춰 어둡게 하고, 밤 전용 파노라마가 필요하면 화면이 가장 어두운 순간(해 에너지 0)에 `sky_material.panorama`를 바꾼다. ProceduralSkyMaterial이면 `sky_top_color`, `sky_horizon_color`를 Tween하고 별은 `sky_cover`(등장방형 텍스처, 색이 더해진다)에 넣고 `sky_cover_modulate`를 검정 → 흰색으로 Tween한다.
- Environment를 통째로 갈아 끼우지 않는다(`world_env.environment = night_env`). 한 프레임에 튄다. 프리셋을 리소스로 관리하고 싶으면 두 Environment의 같은 프로퍼티를 읽어 Tween한다.

**실수**
- 밤을 `light_energy`만 낮춰 만든다 → 그냥 어두운 낮이다. 달빛은 **색을 푸르게, 방향을 낮과 다르게**, 앰비언트는 남색으로, 채도는 조금 낮춘다.
- 밤에 캐릭터가 안 보인다 → 앰비언트 0.3 이상을 유지하고, 캐릭터 랜턴(09 문서 9.1의 4번)을 켠다.
- 실내 맵까지 바깥 시간대를 적용한다 → 실내·던전은 자기 프로파일을 쓰고(10 문서 10.4), 창밖 빛의 색만 시간대를 따른다.
- 전환 중에 SDFGI가 한참 뒤에야 따라온다 → 전환을 2초 이상으로 늘리거나 SDFGI 대신 앰비언트 색으로 처리한다.

## 근거
- [GPUParticles3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/GPUParticles3D.xml): `amount_ratio`, `preprocess`, `visibility_aabb`(기본 8m 상자, 충돌도 이 안에서만), `transform_align`, `collision_base_size`, `emit_particle`의 Compatibility 미지원
- [ParticleProcessMaterial.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/ParticleProcessMaterial.xml): `collision_mode`, `sub_emitter_mode`, `turbulence_*`, `color_ramp`/`alpha_curve`에 Use as Albedo가 필요한 것
- [GPUParticlesCollisionHeightField3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/GPUParticlesCollisionHeightField3D.xml), [Particle collision](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/3d/particles/collision.rst): `follow_camera_enabled`, 해상도, 터널링, 높이맵의 한계
- [Sub-emitters](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/3d/particles/subemitters.rst): 서브 이미터는 스스로 방출하지 않는다, 자식 `amount`가 한도
- [Environment.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/Environment.xml): `fog_mode`, `fog_depth_*`, `fog_aerial_perspective`, `volumetric_fog_*`
- [Volumetric fog](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/3d/volumetric_fog.rst): FogVolume, FogMaterial, 전역 밀도 0, 0.0001 + 라이트 에너지 기법, 잔상
- [Upgrading to 4.6](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/migrating/upgrading_to_godot_4.6.rst): 볼류메트릭 포그가 밝아진 것
- [ProceduralSkyMaterial.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/ProceduralSkyMaterial.xml), [Light3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/Light3D.xml)
- 14.4의 "프리셋 방식이 맞다"는 09 문서 9.1에서 끌어낸 ➕ 추론이다. 실제 HD-2D 게임의 주야 구현을 다룬 글은 읽지 못했다(99 문서).
