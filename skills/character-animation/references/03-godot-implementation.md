# 3. Godot 4 구현 (AnimatedSprite3D)

➕ 이 문서는 영상이 아니라 Godot 4 API(SpriteFrames, AnimatedSprite3D, Tween)로 01·02 문서의 원칙을 옮긴 것이다. 코드는 실행해 보지 않았다.
도우미: [../scripts/attack_anim.gd](../scripts/attack_anim.gd) (`class_name AttackAnim`)

## 3.1 프레임별 길이 (01 문서 1.4의 ms 표)
- SpriteFrames의 프레임 시간 = `프레임 duration ÷ 애니메이션 FPS`. FPS를 1.0으로 두면 duration이 곧 초다.
- 에디터: SpriteFrames 패널에서 프레임을 고르고 Frame Duration을 넣는다(상대값). 코드:
  ```gdscript
  AttackAnim.apply_timing($Sprite.sprite_frames, &"slash", [250, 70, 70, 45, 400, 120])
  # 예비 250 → 인비트윈 70, 70 → 스미어 45 → 접촉 정점 400 → 회복 120
  ```
- Aseprite에서 프레임별 ms를 정했다면 같은 숫자를 그대로 옮긴다. 균일 FPS로 바꿔 넣지 않는다(타이밍이 사라진다).

## 3.2 타격 프레임에 판정 붙이기
- 데미지, 히트스톱, 흔들림, 히트 플래시는 **애니메이션 접촉 프레임**에서 시작한다. 공격 시작 시점에 바로 데미지를 주면 모션과 판정이 따로 논다.
  ```gdscript
  AttackAnim.on_frame($Sprite, &"slash", 4, func(): impact.hit(target, 1.0))
  ```
- AnimationPlayer로 시트를 돌린다면 Call Method 트랙에 `_on_hit()` 키를 접촉 프레임 위치에 둔다. 설정·안 불릴 때·히트박스는 [04-buffer-hitbox-sync.md](04-buffer-hitbox-sync.md) 4.4
- 히트스톱 중에는 `speed_scale`만 0으로 → 공격자와 피격자만 멈추는 국소 히트스톱(combat-impact 스킬 참고).

## 3.3 캔슬 창
- 각 공격 애니메이션에 "캔슬 가능 시작 프레임"을 하나 정한다(보통 접촉 직후). 그 전에는 입력을 버퍼에 담고, 그 뒤에는 회피, 다음 공격 입력을 즉시 받는다.
  ```gdscript
  const CANCEL_FROM := {&"slash": 5, &"thrust": 4}
  var buffered := &""
  func _unhandled_input(e):
      if e.is_action_pressed("dodge") or e.is_action_pressed("attack"):
          buffered = &"dodge" if e.is_action_pressed("dodge") else &"attack"
  func _process(_d):
      var anim: StringName = $Sprite.animation
      if buffered != &"" and $Sprite.frame >= CANCEL_FROM.get(anim, 0):
          _start(buffered)
          buffered = &""
  ```
- ❌ 위 코드는 버퍼에 만료가 없다. 실제로는 04 문서 4.1의 `take_buffered()`(130ms 만료, 쓰면 비움)로 바꾼다.
- 02 문서 2.4: 입력→첫 반응 프레임은 100ms 이하. 예비 첫 프레임이 250ms여도 **누르는 즉시 그 프레임이 보이면** 반응은 즉시다.

## 3.4 발밑 기준 squash와 런지
- AnimatedSprite3D는 기본으로 가운데 기준이다. `centered = true`인 채 `offset.y = 프레임 높이(px) ÷ 2`를 주면 그림의 발이 노드 원점에 온다. 그다음 노드 `scale`을 바꾸면 발이 땅에 붙어 있다.
- 크기 변화는 스프라이트에만, 콜리전에는 주지 않는다(godot-hd2d 05 문서 5.2).
- 정수 배가 아닌 scale은 픽셀 크기를 흔든다 → 0.1~0.2초 안에 되돌린다(`AttackAnim.squash`).
- 공격자 전진: `AttackAnim.lunge(self, to_target, 0.35)`. 피격자 넉백: 반대 방향으로, 무기가 클수록 멀리(combat-impact 스킬).

## 3.5 이동 가속·감속과 걷기 속도 맞추기
```gdscript
# ⚠ 예시 값. 02 문서 2.3의 "짧은 램프" 설정.
const MAX_SPEED := 3.2      # m/s (걷기)
const ACCEL := 22.0         # 0 → MAX 약 0.15초
const DECEL := 28.0         # MAX → 0 약 0.11초
func _physics_process(delta):
    var input := Input.get_vector("left", "right", "up", "down")
    var target := Vector3(input.x, 0, input.y) * MAX_SPEED   # 카메라 기준 변환은 godot-hd2d 01 문서
    var rate := ACCEL if input != Vector2.ZERO else DECEL
    velocity = velocity.move_toward(target, rate * delta)
    move_and_slide()
    var speed := Vector2(velocity.x, velocity.z).length()
    $Sprite.speed_scale = clamp(speed / MAX_SPEED, 0.4, 1.2)   # 발이 미끄러지지 않게
```
- 램프를 0으로(ACCEL을 매우 크게) 하면 뻣뻣하고, 0.3초를 넘기면 굼뜨다고 느낀다(02 문서 2.4의 240ms).

## 3.6 잔상과 스미어 보조
- 손으로 그린 스미어 프레임이 가장 좋다(01 문서 1.3).
- 대시, 빠른 이동에는 `AttackAnim.ghost($Sprite)`를 0.03~0.05초 간격으로 2~3번 → 잔상 트레일(A2의 어두운 잔상). 색은 장면의 그림자색 쪽으로.
- ⚠ 잔상은 `shaded = false`라 조명을 받지 않는다. 야간 맵에서 너무 밝으면 alpha를 낮춘다.
