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
