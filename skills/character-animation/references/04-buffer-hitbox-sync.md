# 4. 입력 버퍼, 코요테 타임, 타격 판정 동기화

02 문서 2.4(100ms 규칙)와 03 문서 3.2·3.3(타격 프레임, 캔슬 창)의 빈칸을 숫자와 Godot API로 채운다.
출처는 B 번호(SKILL.md Source). **모두 웹 검색 결과 요약으로 확인했고 원문 페이지는 열지 못했다.** 코드는 직접 썼고 실행하지 않았다(이 머신에 Godot 없음).

## 4.1 입력 버퍼 — 게임별 길이

| 게임 | 버퍼 | 60fps 환산 | 출처 |
|---|---|---|---|
| 스매시 멜레 | 0프레임 | 0 | B4 |
| 스트리트 파이터 6, 길티기어 | 4프레임 | 67ms | B4 |
| Rivals of Aether | 6프레임 | 100ms | B4 |
| 철권 8 | 8프레임 | 133ms | B4 |
| 스매시 얼티밋 | 9프레임(이전 작 10) | 150ms | B4 |
| Godot 점프 버퍼 예제 | 0.15초 | 150ms | B4 |
| 일반 권장(가이드) | 점프 버퍼 6~9프레임 | 100~150ms | B5 |

- 수치는 포럼 글의 목록이다(대략값). 경향만 믿는다: **정밀함을 파는 게임은 4프레임, 너그러운 게임은 8~9프레임.**
- 시작값: 필드 액션·메뉴 **0.1~0.15초**. RPG는 너그러운 쪽(0.13초 ≈ 8프레임) ⚠
- 프레임이 아니라 **시간(ms)** 으로 잰다. 프레임으로 세면 30fps 기기에서 버퍼가 두 배가 된다 B4
- 버퍼가 길면 엉뚱한 행동이 나간다. 예: 점프를 6프레임 담는데 2단 점프가 이륙 5프레임 뒤에 열리면, 점프 한 번이 매번 2단 점프까지 나간다 B4. → **쓴 입력은 즉시 비운다**, 행동마다 길이를 달리한다(회피는 길게, 아이템 사용은 0)
- 03 문서 3.3의 예시 코드는 버퍼에 **만료가 없다**(1초 전에 누른 회피가 캔슬 창에서 나간다). 아래로 바꾼다:
  ```gdscript
  const BUFFER_MS := 130                      # ≈ 8f @60fps
  var _buf := &""
  var _buf_at := -1000000
  func _unhandled_input(e: InputEvent) -> void:
      for a in [&"attack", &"dodge"]:
          if e.is_action_pressed(a):
              _buf = a
              _buf_at = Time.get_ticks_msec()
  ## 행동이 가능해진 순간(캔슬 창 시작, 착지, 회복 끝)에 부른다. 없거나 낡았으면 &"".
  func take_buffered() -> StringName:
      if _buf == &"" or Time.get_ticks_msec() - _buf_at > BUFFER_MS:
          return &""
      var a := _buf
      _buf = &""                               # 쓴 입력은 비운다
      return a
  ```
- 히트스톱 동안은 만료 시계를 멈춘다(스톱을 건 쪽에서 `_buf_at += 스톱_ms`). 격투 게임이 히트스톱 중에 캔슬 입력을 받는 것과 같은 효과다(combat-impact 04 문서 4.1) ⚠
- 턴제 메뉴에도 같다: 연출이 끝나기 전에 누른 확인·방향 입력을 0.1~0.15초 담아 두면 "메뉴가 씹힌다"가 사라진다 ⚠

## 4.2 코요테 타임과 그 친척들
- Celeste: 발판을 떠난 뒤 **5프레임**(83ms) 동안 점프 가능 B5. 일반 권장 5~8프레임(가이드), Godot 예제 0.1초 B5
- Celeste 개발자(Maddy Thorson)가 직접 든 것: 코요테 타임, 착지 직전에 누른 점프는 착지한 그 프레임에 나간다(점프 버퍼) B5. 길이는 본인 글의 요약에 없었다
- HD-2D RPG 필드에서 쓸 곳 ⚠(추론): 낭떠러지·사다리 가장자리의 상호작용 판정, 대시 직후의 방향 전환, 상호작용 키(대상에서 0.1초 전에 벗어났어도 인정)
  ```gdscript
  const COYOTE_MS := 85                       # ≈ 5f
  var _left_floor_at := 0
  func _physics_process(_d: float) -> void:
      if is_on_floor():
          _left_floor_at = Time.get_ticks_msec()
  func can_jump() -> bool:
      return Time.get_ticks_msec() - _left_floor_at <= COYOTE_MS
  ```
- ❌ 점프한 뒤에도 `_left_floor_at`이 살아 있으면 공중에서 한 번 더 뛴다. 점프하는 순간 `_left_floor_at = 0`

## 4.3 공격의 세 구간 — 발동·지속·경직
| 구간 | 뜻 | 애니메이션에서 | 수치 |
|---|---|---|---|
| 발동(startup) | 누른 뒤 판정이 생기기 전 | 예비동작 + 스미어 | SFV에서 가장 빠른 기술이 3프레임, 쓸 만한 기본기는 4~8프레임(67~133ms) B6 |
| 지속(active) | 판정이 살아 있는 프레임 | 접촉·정점 프레임 | 길수록 공간을 잘 막는다. SF6 표기 "10-12" = 10~12프레임에 판정 B6 |
| 경직(recovery) | 판정이 사라진 뒤 못 움직이는 시간 | 회복 포즈 | 큰 기술일수록 길게(01 문서 1.5) |

- 표기 함정: SF식 "발동 5"는 **5번째 프레임에 맞는다**(첫 지속 프레임 포함). 그래서 발동 + 지속 + 경직을 더하면 실제 총 프레임보다 1 많다. 포함하지 않는 표기를 쓰는 게임도 있다 B6. → 프레임 표를 만들 때 어느 쪽인지 첫 줄에 적는다
- 플레이어 기본 공격의 발동은 02 문서의 100ms(6프레임) 안쪽이 기준이다. 01 문서 1.4의 "예비 200~300ms"는 **적의 공격과 큰 기술**용이다. 플레이어 약공격에 예비 250ms를 주면 굼뜨다 ⚠
- 판정(히트박스)은 그림보다 **조금 늦게 켜고 조금 일찍 끈다.** 스미어 프레임에 판정을 켜면 "안 닿았는데 맞았다"가 된다 ⚠
- 턴제 전투는 히트박스가 필요 없다. 접촉 프레임의 신호 하나(03 문서 3.2 또는 아래 4.4)면 끝이다. 히트박스는 필드 액션·심볼 인카운트 선제공격에만

## 4.4 Godot — AnimationPlayer 메서드 트랙으로 타격 이벤트 맞추기
언제 무엇을 쓰나:
| 상황 | 선택 |
|---|---|
| 턴제, 스프라이트 시트만 재생 | AnimatedSprite3D + `AttackAnim.on_frame`(03 문서 3.2). 가장 단순 |
| 한 타임라인에 판정·소리·이펙트·런지를 같이 놓고 싶다 | Sprite3D(`hframes`/`vframes`) + AnimationPlayer: `frame` 프로퍼티 트랙 + Call Method 트랙 + (필요하면) 히트박스 트랙 |

Call Method 트랙 B1 B2:
- 에디터: 트랙 추가 → Call Method Track → 대상 노드 선택 → 접촉 프레임 시각에 키 삽입 → 메서드 선택
- 코드(임포트한 애니메이션에 키를 심을 때). 키 값은 `{"method": 이름, "args": 배열}` 딕셔너리다 B2:
  ```gdscript
  static func add_hit_key(anim: Animation, time: float, method := &"_on_hit", args := []) -> void:
      var t := anim.add_track(Animation.TYPE_METHOD)
      anim.track_set_path(t, ^".")            # AnimationPlayer.root_node 기준. 기본 root_node는 부모("..")
      anim.track_insert_key(t, time, {"method": method, "args": args})
  ```
- `AnimationMixer.callback_mode_method`: 기본 `ANIMATION_CALLBACK_MODE_METHOD_DEFERRED`(0), 즉시는 `..._IMMEDIATE`(1) B1. 기본값이면 그 프레임의 끝에 불린다 ⚠(지연 시점은 문서 요약에 없었다). 타격 연출은 기본값으로 충분하다
- `AnimationMixer.callback_mode_process`: 기본 `ANIMATION_CALLBACK_MODE_PROCESS_IDLE`(1). 히트박스를 트랙으로 켜고 끈다면 `..._PHYSICS`(0)로 바꿔 물리 프레임과 맞춘다 B1
- `frame` 트랙의 Update Mode는 Discrete ⚠(Continuous면 프레임 번호가 보간된다)

메서드 트랙이 안 불릴 때 B3:
| 증상 | 원인·해결 |
|---|---|
| 에디터에서 재생하면 안 불림 | 에디터 미리보기는 메서드 트랙을 부르지 않는다(알려진 이슈 #75479). 게임을 실행해 확인 |
| 상속 씬·임포트한 glb의 AnimationPlayer에서 안 불림 | 노드를 로컬로 만든다(Make Local) |
| 캐릭터를 다른 부모로 옮긴 뒤 안 불림 | 트랙 경로가 깨졌다. 리페어런트하지 말고, 했다면 트랙을 다시 만든다 |
| `animation_finished`가 안 옴 | 루프 애니메이션은 끝나지 않는다. 공격 애니의 Loop를 끈다 |

히트박스(Area3D) B3:
- `monitoring`을 켠 **그 프레임**에 `get_overlapping_areas()`를 부르면 비어 있다. 겹침은 물리 프레임에 한 번 갱신된다. 물리 프레임을 1~2번 기다리거나, `area_entered` 신호로 받는다(권장)
- 신호 콜백·메서드 트랙 안에서 끌 때는 `hitbox.set_deferred("monitoring", false)`
- 지속 구간은 최소 **물리 프레임 2번(60Hz에서 33ms)** 이상 ⚠. 스미어 1프레임(40~60ms)이 대략 그 길이다
- 한 번의 휘두름이 같은 대상을 여러 번 때리지 않게, 공격 시작 때 비우는 `already_hit` 배열을 둔다
- 처음부터 겹친 채 생성되고 움직이지 않는 영역은 감지가 안 될 수 있다. 히트박스는 미리 두고 `monitoring`만 토글한다

히트스톱과의 관계:
- 전역 스톱(`Engine.time_scale = 0`)이면 AnimationPlayer도 같이 멈춘다. 국소 스톱은 `AnimationPlayer.speed_scale = 0`(AnimatedSprite3D도 같은 이름) ⚠
- 타격 메서드 키는 **접촉 프레임의 시작 시각**에 둔다. 프레임 중간에 두면 그림이 먼저 바뀌고 반 프레임 뒤에 터진다
