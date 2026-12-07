# 5. 모션 개선과 그래픽 품질 올리기 (영상 외 자료)

이 문서는 영상이 아니라 공식 문서, 포럼, 개발자 인터뷰에서 모았다. 그래서 `[t=…]` 대신 출처 링크를 단다. 링크가 없는 항목은 ➕(일반적인 Godot 지식)이고 실행 검증은 하지 않았다.

## 5.1 떨림(지터) 없애기

**원인**: 물리 틱(기본 60Hz)과 화면 프레임이 어긋나거나, 카메라가 서브픽셀 단위로 움직이는데 스프라이트는 픽셀 단위로 움직일 때 떨린다. ([포럼](https://forum.godotengine.org/t/pixel-art-jittering/75305))

1. **물리 보간 켜기 (Godot 4.4+)**: Project Settings → Physics → Common → **Physics Interpolation = On**. 이동 코드는 `_physics_process()`에 둔다. ([공식 문서](https://docs.godotengine.org/en/4.4/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html))
   - 점검법: 잠깐 **Physics Ticks per Second = 10**으로 낮춰서 실행해 보면 보간이 안 되는 곳이 바로 보인다.
   - 순간이동(방 전환, 리스폰) 직후에는 `reset_physics_interpolation()`을 호출한다. 그래야 이전 위치에서 늘어지는 잔상이 생기지 않는다. ([문서](https://docs.godotengine.org/en/4.6/tutorials/physics/interpolation/using_physics_interpolation.html))
   - 특정 노드만 끄기: `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF`
2. **카메라가 플레이어 자식(SpringArm3D)이라 계속 떨릴 때**: 카메라 리그를 CharacterBody3D 밖으로 빼서 플레이어를 따라가게 한다. 포럼에서 확인된 해결법이다. ([포럼](https://forum.godotengine.org/t/camera-jitter-persists-through-physics-interpolation/112804))
   ```gdscript
   # CameraRig.gd — 씬에서 플레이어와 형제 노드로 둔다 (➕ 예시)
   extends Node3D
   @export var target: Node3D
   @export var follow_speed := 10.0

   func _process(delta):
       var goal = target.get_global_transform_interpolated().origin
       global_position = global_position.lerp(goal, 1.0 - exp(-follow_speed * delta))
   ```
   ⚠ 4.6에서도 해결되지 않았다는 보고가 있다. 어느 경우든 먼저 1번의 점검법(틱 10)으로 원인이 무엇인지 확인한다. ([포럼](https://forum.godotengine.org/t/camera-jitter-with-physics-interpolation/112186))
3. 2D 픽셀 게임이라면 카메라 위치를 반올림하는 것이 가장 간단하다. 다만 HD-2D(3D 카메라)에서는 원근 투영이라 같은 방식이 그대로 통하지 않는다. ([포럼](https://forum.godotengine.org/t/pixel-art-jittering/75305))

## 5.2 손맛(Game Feel)

> 이 절은 기본만 담았다. 층별 타격감(강도 3단계, 3D 임팩트 파티클, 타격음, 피드백 구조)은 같은 플러그인의 **combat-impact** 스킬, 공격 모션(예비동작, 스미어, 프레임별 타이밍)은 **character-animation** 스킬을 본다.

공통 규칙 ([체크리스트](https://forum.godotengine.org/t/game-feel-checklist-for-godot-4-hit-stop-trauma-shake-coyote-time-and-more/145340), [GameAnalytics](https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design)):
- 효과는 실제 행동(착지, 점프, 피격, 공격)에만 붙인다. 과하면 오히려 피로하다.
- 같은 속성에 트윈과 다른 효과를 동시에 걸지 않는다. 서로 덮어쓴다.
- 크기 변화는 **스프라이트에만** 주고 콜리전에는 주지 않는다.

**찌그러짐·늘어남 (squash & stretch)**: 착지할 때 넓게 찌그러뜨렸다가 탄성 있게 되돌린다.
```gdscript
func squash():  # Sprite3D용 (➕ 3D로 옮긴 예시; 원 레시피는 Vector2(1.3, 0.7))
    $Sprite3D.scale = Vector3(1.3, 0.7, 1)
    var t = create_tween()
    t.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
    t.tween_property($Sprite3D, "scale", Vector3.ONE, 0.4)
```
⚠ Sprite3D는 기본적으로 중심을 기준으로 크기가 바뀐다. 그대로 찌그러뜨리면 발이 땅에서 뜨므로 `offset`을 조정해 발밑을 기준점으로 맞춘다.
⚠ 정수가 아닌 배율이면 픽셀 크기가 들쭉날쭉해진다. 0.1~0.2초 안팎으로 짧게만 쓴다.

**화면 흔들림 (trauma shake)**: `Camera3D.h_offset` / `v_offset`을 흔든다. 그러면 SpringArm3D의 회전·줌 트윈과 부딪히지 않는다. ➕
```gdscript
var trauma := 0.0
func add_trauma(a): trauma = min(trauma + a, 1.0)
func _process(delta):
    trauma = max(trauma - delta * 1.5, 0.0)
    var s = trauma * trauma * 0.15
    $Camera3D.h_offset = randf_range(-s, s)
    $Camera3D.v_offset = randf_range(-s, s)
```

**히트스톱**: 맞은 순간 `Engine.time_scale = 0.05`로 낮췄다가 0.05~0.1초 뒤 1로 되돌린다. 되돌리는 타이머는 `get_tree().create_timer(0.08, true, false, true)`처럼 time_scale을 무시하게 만든다. ➕

**착지 먼지**: 발밑에 `GPUParticles3D`를 두고 `one_shot = true`로 설정한 뒤, 착지할 때 `restart()`한다. ([GxD Game Feel](https://medienwissenschaft.uni-bayreuth.de/wp-content/uploads/GxD-10-Game-Feel.pdf))

**예비 동작(anticipation)**: 공격 전에 1~2프레임 정도 몸을 움츠리는 준비 동작을 넣는다. 그래야 플레이어가 무슨 행동인지 읽을 수 있다. ([GameAnalytics](https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design))

애드온으로 대신하려면: [Game Feel Flow](https://www.godotengine.org/asset-library/asset/5373) (MIT, Godot 4.6+), Juicee, Impact.

## 5.3 그래픽 품질

### 원조 HD-2D에서 배울 점 ([Unreal 인터뷰](https://www.unrealengine.com/spotlights/octopath-traveler-s-hd-2d-art-style-and-story-make-for-a-jrpg-dream-come-true), [Wikipedia](https://en.wikipedia.org/wiki/HD-2D))
- 점광원을 장면에 두어 캐릭터와 오브젝트가 그림자를 드리우게 한다. 램프, 횃불, 마법 이펙트에 OmniLight3D를 단다.
- 카메라 회전은 제한한다. 원작은 전투에서 약 90°, 이벤트 장면에서 약 180°까지만 돌린다. 스프라이트가 평면이라는 게 드러나지 않는 범위까지만 돌리는 것이다.
- 낮과 밤에 따라 조명을 바꾸는 것이 후속작의 큰 업그레이드였다. DirectionalLight3D의 각도와 색, Environment의 색을 시간에 따라 트윈한다.

### 볼류메트릭 포그 = 진짜 빛줄기 ([공식 문서](https://docs.godotengine.org/en/stable/tutorials/3d/volumetric_fog.html))
- Environment → **Volumetric Fog Enabled** (Forward+ 전용).
- 빛줄기만 원하면 Density를 아주 낮게 두고 각 라이트의 **Volumetric Fog Energy**를 올린다. 파티클 갓레이(03 문서 3.5)보다 자연스럽다.
- 특정 구역에만 안개(숲의 아지랑이, 동굴)를 깔려면 **FogVolume** 노드를 쓴다. ([글](https://godotengine.org/article/fog-volumes-arrive-in-godot-4))
- ⚠ Density가 높으면 줄무늬(밴딩)가 생긴다. 이때는 Project Settings의 volumetric fog volume size/depth를 올리거나 Density를 낮춘다.

### 전역 조명(GI) ([포럼 튜토리얼](https://forum.godotengine.org/t/tutorial-realistic-lighting-in-godot-4/87219))
- 열린 공간 → **SDFGI** (WorldEnvironment에서 켠다)
- 작은 레벨·실내 → **VoxelGI** (품질이 더 좋고, 베이크가 필요하다)
- 움직이지 않는 레벨이면 → LightmapGI로 베이크하면 가장 가볍다 ➕
- 톤맵: 스타일화된 룩에는 Filmic이나 Reinhard, 사실적인 룩에는 Linear나 ACES.

### 색 보정 ➕
- Environment → **Adjustments**: Brightness / Contrast / Saturation, **Color Correction**에 LUT 텍스처를 넣는다. 따뜻한 오후, 푸른 밤처럼 장면마다 분위기를 통일할 때 쓴다.

### 스프라이트에 노멀맵 (입체감) ➕
- Sprite3D에는 노멀맵을 바로 넣기 어렵다는 보고가 있다. ([포럼](https://forum.godotengine.org/t/pixel-perfect-cell-shading-with-normal-maps/103199))
- 대안: **MeshInstance3D + QuadMesh**에 StandardMaterial3D를 쓴다. Albedo와 Normal Map 텍스처를 넣고, Billboard Mode = **Y-Billboard**, Billboard Keep Scale = On, Texture Filter = Nearest, Transparency = Alpha Scissor로 설정한다.
- 노멀맵 만드는 법 예: 스프라이트를 상하좌우 등 여러 방향에서 비춘 버전으로 그린 뒤 SpriteLamp 같은 툴로 합친다. Laigter 같은 자동 생성 툴도 있다. ([튜토리얼](https://eliornadir.github.io/gamedev/GodotSprite3DNormal))

### 안티에일리어싱과 그림자 ➕
- 픽셀아트에는 **TAA와 FXAA를 쓰지 않는다**. 둘 다 픽셀을 뭉갠다. 필요하면 3D용 MSAA만 쓴다(Project Settings → Rendering → Anti Aliasing).
- 그림자를 칼같이 떨어지는 픽셀풍으로: Project Settings → Rendering → Lights and Shadows → Directional Shadow / Positional Shadow의 **Soft Shadow Filter Quality = Hard**. 부드럽게 하고 싶으면 Soft Low 이상으로 올린다.

### 물 반사 ➕
- 바닥이나 물이 반사되게 하려면 Environment → **SSR**(Screen Space Reflections)을 켜거나, 해당 구역에 **ReflectionProbe**를 둔다.

## 5.4 대체 스타일: 픽셀화된 3D
2D 스프라이트 대신 3D 모델 자체를 저해상도 픽셀아트처럼 렌더링하는 방식은 [06-pixelated-3d.md](06-pixelated-3d.md)를 본다.
