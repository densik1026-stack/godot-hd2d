# 1. 픽셀 플레이어와 카메라

## 1.1 플레이어 노드 구성 [V1]
1. 새 씬, 루트 **CharacterBody3D** [t=0:01:30]
2. **CollisionShape3D** 추가 → Shape = **CapsuleShape3D** (없으면 경고가 뜨고 바닥/벽을 통과함) [t=0:01:33]–[t=0:01:43]
3. **Sprite3D** 추가 → Texture에 스프라이트시트 [t=0:01:45]
4. Animation: **Hframes 5**, **Vframes 5** (5×5 시트) [t=0:01:55]
5. 시트에 왼쪽 방향만 있으면 오른쪽은 **Flip H** 로 처리 [t=0:02:02]
6. 화면값: Pixel Size 0.01, Axis Z-Axis [t=0:02:05]

✔ Success: Inspector에서 Frame 값을 바꾸면 캐릭터 포즈가 바뀐다 [t=0:02:03]

변형 [V2]: 루트 아래 `CollisionShape3D`, `Sprite3D`, `AnimationPlayer`, `AnimationTree`를 두고 AnimationTree(Tree Root = StateMachine) 안 `Locomotion` 상태머신에 `Start → Idle`, `Idle ↔ Walk`, `Idle ↔ Run`, `Walk ↔ Run` 전이를 만든다. Play Mode: Travel V2 [t=0:01:16]. 걷기/달리기/대기 상태가 여럿일 때 사용한다.

## 1.2 걷기 애니메이션 — 상대 프레임 트랙 [V1]
1. **AnimationPlayer** 추가 → New Animation `walk` [t=0:02:15]
2. 루트에 스크립트를 붙이고 선언: `@export var animation_frame = 0` [t=0:03:00]
3. 트랙: `animation_frame` 프로퍼티. Snap 0.15, 프레임당 **0.15초**, 키 7개의 Value = 0~6 [t=0:02:21] [t=0:03:11]
4. 길이 **1.05**(= 7 × 0.15), **Loop** 켜기 [t=0:02:49]

이유: 방향마다 애니메이션을 따로 만들면 반복 작업이 된다. 0~6 상대 프레임만 애니메이션하고 방향 오프셋은 코드가 더한다 [t=0:02:55]

## 1.3 방향 처리 코드 V1 [t=0:03:13]
시트 순서: 앞쪽(화면 쪽) 걷기 7프레임 → 뒤쪽 7 → 왼쪽 7 [t=0:03:34]

```gdscript
var facing = 0  # ➕ added: 영상에는 선언이 보이지 않음

func handle_walk_animation(direction):

    # Start and Stop animation based on input
    if direction == Vector2(0,0):
        $AnimationPlayer.stop()
        animation_frame = 0
    else:
        $AnimationPlayer.play("walk")

    # Set Facing and Horizontal Flip depending on input direction
    if direction.y == 1: # Move Down
        facing = 0
    elif direction.y == -1: # Move Up
        facing = 1
    elif direction.x == -1: # Move Left
        $Sprite3D.flip_h = false
        facing = 2
    elif direction.x == 1: # Move Right
        $Sprite3D.flip_h = true
        facing = 2

    const FRAMES = 7
    # Update the frame dynamically for animation
    $Sprite3D.frame = animation_frame + (facing * FRAMES)
```
호출: CharacterBody3D 기본 템플릿의 `_physics_process`에서 `var input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")` 다음 줄에 호출 [t=0:05:07]
⚠ 화면의 호출 이름은 `update_facing(input_dir)`이지만 함수 이름은 `handle_walk_animation`이다 → 둘 중 하나로 통일한다.
⚠ `direction.y == 1` 같은 정확한 비교는 아날로그 입력(대각선, 스틱)에서 맞지 않는다. 키보드 4방향 기준 코드다. ➕ 스틱을 쓴다면 `abs(direction.y) > abs(direction.x)`로 주축을 고른다.
➕ 위 템플릿은 `ui_*` 기본 액션을 쓴다. 1번에서 만든 `move_*` 액션을 쓰려면 이름을 바꾼다.

## 1.4 SpringArm3D 카메라 리그 [V1]
1. 플레이어 → **SpringArm3D** → 자식 **Camera3D**, SpringArm3D에 스크립트 [t=0:04:05] [t=0:04:11]
2. ❌ 즉시 회전(`rotate_y`)은 화면이 확 바뀌어 플레이 경험을 해친다 [t=0:04:18]
3. 트윈으로 90° 회전 [t=0:04:31]–[t=0:04:47]:

```gdscript
extends SpringArm3D

func _process(_delta):  # ➕ added: 호출 위치는 화면에 없음
    handle_camera()
    handle_zoom()

func rotate_to(target_y):
    var tween = create_tween()
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "rotation:y", target_y, 0.5)

func handle_camera():
    # ➕ reset을 먼저 검사: 영상 순서(just_pressed 분기 뒤)면 reset 분기가 거의 실행되지 않음
    if Input.is_action_pressed("rotate_right") and Input.is_action_pressed("rotate_left"):
        rotate_to(PI)
    elif Input.is_action_just_pressed("rotate_left"):
        rotate_to(self.rotation.y + PI/2)
    elif Input.is_action_just_pressed("rotate_right"):
        rotate_to(self.rotation.y - PI/2)

func handle_zoom():
    var newlength = spring_length
    if Input.is_action_just_pressed("zoom_in"):
        newlength = spring_length - 1
    elif Input.is_action_just_pressed("zoom_out"):
        newlength = spring_length + 1
    else:
        return
    newlength = clamp(newlength, 1, 4)  # 영상: 길이 1~4로 제한 [t=0:04:57]
    var tween = create_tween()  # 영상 화면엔 "# Tween Setup Code"로 생략됨
    tween.set_trans(Tween.TRANS_SINE)
    tween.set_ease(Tween.EASE_OUT)
    tween.tween_property(self, "spring_length", newlength, 0.5)
```
(영상 코드를 공통 함수로 정리했다. 트윈 값 TRANS_SINE / EASE_OUT / 0.5초와 회전 PI/2는 화면값 그대로다.)

4. 카메라에 높이 오프셋을 준다. 그래야 길이가 0이어도 1인칭 시점이 되지 않는다 [t=0:04:58]. ⚠ 오프셋 값과 SpringArm 기울기는 화면에 없다
5. 카메라가 회전하므로 이동 방향도 카메라 기준으로 바꾼다 [t=0:05:07]. ⚠ 코드는 화면에 없다. ➕ 예: `var direction = (camera_arm.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)); direction.y = 0; direction = direction.normalized()`
⚠ 트윈이 도는 중에 키를 다시 누르면 중간 각도에서 ±90°가 더해진다. ➕ 목표 각도를 변수에 따로 저장해 두고 그 값에 더하면 각도가 어긋나지 않는다.

## 1.5 8방향 캐릭터 + 카메라 기준 이동 [V4]
같은 작가의 Godot 4.0 캐릭터 코드 영상이다. 1.3의 4방향 코드보다 확장된 버전이고, 1.4에서 빠져 있던 **카메라 기준 이동**이 화면에 나온다.

**노드**: `Player`(CharacterBody3D) → `CollisionShape3D`, `Sprite3D`, `PlayerSpringArm`(SpringArm3D) → `Camera`, `AnimationPlayer` V4 [t=0:02:08]
- Sprite3D: Billboard **Y-Billboard**, Shaded On, Alpha Cut **Opaque Pre-Pass**(그림자), Texture Filter **Nearest** V4 [t=0:00:42]–[t=0:00:58]
- 일반 Billboard(Enabled)를 쓰면 위에서 내려다볼 때 스프라이트가 눕는다. 그래서 Y-Billboard를 쓴다 V4 [t=0:00:47]
- 애니메이션: `@export var animation_column = 0`을 키 3개(0, 0.2, 0.4초)로 애니메이션하고, 길이 0.6초에 루프를 건다. `_ready()`에서 `$AnimationPlayer.play("movement")` V4 [t=0:01:57]–[t=0:02:08]

**이동 (화면 그대로, 기본 템플릿에서 바뀐 줄)** V4 [t=0:02:09]
```gdscript
@export var SPEED = 5.0
@export var JUMP_VELOCITY = 4.5
var input_dir = Input.get_vector("move_left", "move_right", "move_front", "move_back")
var direction = ($PlayerSpringArm.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
```
핵심은 템플릿의 `transform.basis`(캐릭터 자신)를 **`$PlayerSpringArm.transform.basis`**로 바꾸는 것이다. 이렇게 하면 카메라를 돌려도 "앞"이 항상 화면 위쪽이 된다. 이 줄은 화면 아래쪽에 걸쳐 글자의 윗절반만 보였다(⚠). 그 아래 코드(velocity 적용, `move_and_slide()`, `update_facing(input_dir)`와 `update_animation()` 호출)는 화면에 나오지 않는다. ➕ 템플릿 그대로 `if direction: velocity.x = direction.x * SPEED; velocity.z = direction.z * SPEED`, `else`면 감속, 그 뒤 `move_and_slide()`로 이어지고, 마지막에 두 함수를 호출하면 된다.

**8방향 facing** V4 [t=0:02:14]–[t=0:02:21]
```gdscript
func update_facing(input_dir):
	if input_dir == Vector2(0,-1): facing = 8   # 카메라에서 멀어짐
	if input_dir == Vector2(0,1):  facing = 12  # 카메라 쪽
	if input_dir == Vector2(1,0):  facing = 10  # 오른쪽
	if input_dir == Vector2(-1,0): facing = 14  # 왼쪽
	if input_dir.x > 0 and input_dir.y > 0: facing = 11  # SE
	if input_dir.x < 0 and input_dir.y > 0: facing = 13  # SW
	if input_dir.x > 0 and input_dir.y < 0: facing = 9   # NE
	if input_dir.x < 0 and input_dir.y < 0: facing = 15  # NW
```
(영상 코드를 한 줄씩으로 줄였다. 값은 화면 그대로다.) 입력이 0이면 어느 분기에도 걸리지 않으므로 마지막 방향이 그대로 유지된다.
⚠ 상하좌우는 정확한 좌표가 들어와야 걸린다. 패드 스틱처럼 대각선이 섞인 입력에서는 대각선 분기만 걸린다.

**frame 계산 — 시트 배치에 따라 공식이 다르다** V4 [t=0:02:29] [t=0:02:35]
- 같은 방향의 애니메이션 프레임이 **세로(열)**로 쌓인 시트(Hframes 8): `$Sprite3D.frame = animation_column * 8 + facing`
- **가로(행)**로 이어진 시트(방향당 4프레임): `$Sprite3D.frame = animation_column + facing*4`
- [V3] 1줄 12프레임(4방향 × 3프레임) 시트: `$Sprite3D.frame = animation_column + (facing * 3)`, facing은 down 0 / right 1 / up 2 / left 3 V3 [t=0:01:41]
- 일반식: 가로 배치면 `column + facing * 방향당프레임수`, 세로 배치면 `column * Hframes + facing`

**카메라 회전 두 가지** V4 [t=0:02:57]
- 스냅 회전: `is_action_just_pressed("rotate_snap_left/right")` → `y ± PI/2`, 0.5초 (1.4와 같다)
- 연속 회전: `is_action_pressed("rotate_left/right")`(누르고 있는 동안) → `y ± PI/rotation_divisor`(32), 0.2초. 트윈 설정은 둘 다 `TRANS_SINE` / `EASE_OUT`
- ⚠ 내레이션은 "30도"라고 하지만 코드는 PI/32(약 5.6°)다. 화면을 따른다.
- 줌: `camera_distance` 1~`CAMERA_MAX_DISTANCE`(5), 3인칭일 때만. 함수 본문(increase_zoom/decrease_zoom)은 화면에 나오지 않는다 V4 [t=0:02:50]

**1인칭/3인칭 전환** V4 [t=0:03:11]–[t=0:03:27]
```gdscript
var TPS_POSITION = Vector3(0,0,1)
const FPS_POSITION = Vector3(0,0,0)

func update_camera():
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	if current_perspective == 0:
		tween.tween_property($Camera,"position", TPS_POSITION, 0.5).from_current()
		self.spring_length = camera_distance
	if current_perspective == 1:
		tween.tween_property($Camera,"position", FPS_POSITION, 0.5).from_current()
		self.spring_length = 0

func _unhandled_input(event: InputEvent) -> void:
	if current_perspective == 1:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif current_perspective == 0:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseMotion:
			rotate_y(-event.relative.x * 0.001)
			$Camera.rotate_x(-event.relative.y * 0.001)
			$Camera.rotation.x = clamp($Camera.rotation.x, deg_to_rad(-30), deg_to_rad(60))
```
3인칭으로 돌아올 때는 `rotation.y = 0`, `$Camera.rotation.x = 0`으로 리셋한다. 그러지 않으면 카메라가 틀어진 채로 남는다 V4 [t=0:03:11]

## 1.6 더 단순한 카메라: SpringArm 없이 [V3]
회전·줌이 필요 없으면 `Camera3D`를 플레이어 자식으로 바로 둔다. 화면값: Projection Perspective, FOV 75, Position (0, 0.2, 1.25), Rotation (-10, 0, 0) V3 [t=0:03:23]
⚠ 같은 화면에 Scale (5, 5, 5)도 보이지만 의도는 알 수 없다. 플레이어의 크기 배율에 맞춘 값일 수 있다.
