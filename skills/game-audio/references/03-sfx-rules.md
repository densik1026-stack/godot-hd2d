# 03. 발소리 재질 분기, UI 사운드 규칙, JRPG 사운드 디자인 원칙

표기: [F]=커뮤니티 글, [U]=UI 사운드 가이드(Microsoft, Material, Audiokinetic), [N]=니시키 야스노리 발언 보도, ⚠=추론 또는 시작값. 이 문서의 JRPG 원칙 절은 글 자료가 얇아 추론 비중이 높다.

## 3.1 발소리: 바닥 재질별 분기

**언제 울리나** — 타이머가 아니라 **걷기 애니메이션의 접지 프레임**에서. 타이머는 속도가 바뀌면 발과 어긋난다.
```gdscript
const STEP_FRAMES := [1, 5]                  # 8프레임 걷기에서 발이 닿는 프레임 (스프라이트 시트 보고 정함)
func _on_sprite_frame_changed() -> void:     # AnimatedSprite3D.frame_changed
	if sprite.animation.begins_with("walk") and sprite.frame in STEP_FRAMES:
		_step()
```
프레임 신호 연결은 character-animation 03 문서 3.2를 따른다.

**무슨 바닥인가** — 아래로 쏜 RayCast3D의 콜라이더에서 태그를 읽는다 [F]. 메시 머티리얼을 뒤지는 방식은 임포트한 메시에서 `get_material()`이 null을 돌려주는 등 함정이 많다 [F] → 쓰지 않는다.

| 지형 구성 | 태그 읽는 법 |
|---|---|
| StaticBody3D 조각들 | 인스펙터 Metadata에 `surface = "stone"` → `col.get_meta("surface", "default")` |
| GridMap | 콜라이더가 GridMap 자신이다. 셀의 아이템 이름을 접두어로 매핑 |
| 넓은 한 덩어리 지형 | 재질 경계마다 Area3D를 깔고 진입 시 현재 재질 변수를 바꾼다 ⚠ |

```gdscript
@export var step_sounds: Dictionary = {}     # "grass" -> AudioStreamRandomizer, 반드시 "default" 포함
@onready var ray: RayCast3D = $FloorRay       # target_position (0, -0.5, 0), 원점은 발밑 +0.1

func _surface() -> String:
	var col := ray.get_collider()
	if col == null:
		return "default"
	if col is GridMap:
		var cell: Vector3i = col.local_to_map(col.to_local(ray.get_collision_point() - Vector3(0, 0.05, 0)))
		var item: int = col.get_cell_item(cell)
		if item == GridMap.INVALID_CELL_ITEM:
			return "default"
		return col.mesh_library.get_item_name(item).get_slice("_", 0)   # "grass_corner_02" -> "grass"
	return col.get_meta("surface", "default")

func _step() -> void:
	Audio.play_sfx(step_sounds.get(_surface(), step_sounds["default"]), -12.0)
```
- 재질 수는 4~6개로 시작: grass, stone, wood, dirt/sand, water(얕은 물), snow. 타일셋에 없는 재질은 만들지 않는다
- 재질마다 `AudioStreamRandomizer` 하나, 샘플 4~6개, `random_pitch` 1.08~1.12, `random_volume_offset_db` 1.5 (01 문서 1.4)
- 플레이어 발소리는 비위치(`play_sfx`), NPC·적은 `play_sfx_at(stream, global_position, -14.0)`. 화면에 NPC가 5명 넘으면 NPC 발소리는 끈다 — 군중 루프(Ambience)가 낫다 ⚠
- 달리기는 같은 샘플에 +2 dB, 접지 프레임만 다르게. 별도 샘플 세트는 나중에
- 발소리가 BGM을 덕킹하면 안 된다(02 문서 2.4). 음량은 "끄면 허전하고 켜면 의식 안 됨" 수준(-14~-10 dB)
- 파티원이 줄지어 따라오는 구성: 리더만 소리를 낸다. 4명분이 겹치면 말발굽 소리가 된다 ⚠
- 착지·점프·문턱은 발소리와 다른 소리로. 물 재질은 진입 시 첨벙 1회 + 이후 찰박

## 3.2 UI 사운드 규칙

**최소 세트 (JRPG UI 팩들의 공통 구성 [F])**

| 이벤트 | 성격 ⚠ | 길이 |
|---|---|---|
| 커서 이동 | 짧고 건조한 틱, 가장 작게 | 30~80 ms |
| 확인 | 밝고 상승하는 2음 | 100~250 ms |
| 취소/뒤로 | 확인보다 낮고 하강 | 100~200 ms |
| 불가/오류(MP 부족, 장비 불가) | 둔탁한 저음 버즈. 확인과 절대 헷갈리지 않게 | 150~300 ms |
| 메뉴 열기 / 닫기 | 짝을 이루는 상승/하강 스윕 | 150~300 ms |
| 저장, 장비 변경, 구매/판매, 아이템 획득, 레벨업 | 각각 고유. 보상성 소리는 길어도 된다 | 0.3~1.5 s |
| 대사 글자 블립 | 화자별 음높이 | 20~40 ms |

**규칙**
- **같은 행동 = 항상 같은 소리.** UI는 피치 랜덤을 쓰지 않는다. UI 소리는 정보다 — 확인과 오류의 구분이 소리만으로 되어야 한다 [F]
- 주파수는 중고역(대략 600 Hz~2 kHz)에, 길이는 1초 미만으로, 놀라거나 거슬리지 않게 [U]. BGM의 멜로디 음역과 겹치면 UI 쪽을 옥타브 올리거나 어택을 날카롭게 ⚠
- 소리마다 다른 주파수 대역을 주면 서로 가리지 않고 피로도 준다 [U]
- 장식용 소리는 빈도를 제한한다 [U]. 포커스 이동마다 긴 소리가 나면 메뉴가 느리게 느껴진다. 메뉴 소리가 크거나 날카로우면 인벤토리 경험 전체를 망친다 [F]
- 길이는 짝이 되는 UI 애니메이션보다 0.3초 넘게 길지 않게 [U]. game-ui-design 04 문서의 모션 길이와 맞춘다
- 커서를 누르고 있어 빠르게 반복될 때: `max_polyphony 4`로 겹치게 두되, 반복 간격이 60 ms 미만이면 소리를 건너뛴다(`same_sound_gap_ms`는 UI에 적용되지 않으니 입력 반복 속도를 8~12회/초로 제한) ⚠
- **소리가 나지 않아야 하는 경우**: 코드가 포커스를 옮길 때(`grab_focus()`로 메뉴 첫 항목 선택), 마우스가 스쳐 지나갈 때의 hover 연발, 비활성 버튼 ⚠
- UI 버스는 덕킹·리버브 없음, 일시정지 중에도 재생(`process_mode = ALWAYS`)
- 연결은 한 곳에서. 버튼마다 손으로 달지 않는다:
```gdscript
# 오토로드에서: 트리에 들어오는 모든 버튼에 연결
func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(Audio.play_ui.bind(confirm_sfx))
		n.focus_entered.connect(_on_focus.bind(n))
func _on_focus(_n: Control) -> void:
	if Input.is_action_pressed("ui_up") or Input.is_action_pressed("ui_down") \
			or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right"):
		Audio.play_ui(cursor_sfx)            # 사용자의 방향 입력으로 옮겨졌을 때만
```
- 취소 소리는 버튼이 아니라 `ui_cancel` 입력을 처리하는 곳에서. "취소" 역할 버튼은 메타(`set_meta("sfx", "cancel")`)로 구분 ⚠

## 3.3 JRPG 사운드 디자인 원칙

글 자료에서 확인한 것:
- **대사와 전투를 음악으로 잇는다.** 옥토패스 트래블러는 보스전 직전 이벤트에 캐릭터별 인트로곡("Battle Extend")을 깔고, 플레이어가 텍스트를 넘기는 타이밍에 보스곡으로 끊김 없이 넘어간다. 작곡가는 3D 액션 게임의 매끄러운 전환을 턴제 RPG에 가져오려 했다고 말했다. 전환 시점을 플레이어가 정하므로 음악이 상호작용 요소가 된다 [N] → 구현은 02 문서 2.3
- 전환 뒤의 전투곡이 강한 도입부를 갖고 있으면 전환 자체에서 고조를 만들 필요가 없다 [N]
- 승리에는 팡파레. 파이널 판타지는 첫 10편 동안 전투 승리마다 같은 팡파레를 울렸다(Wikipedia "Music of the Final Fantasy series") → 팡파레는 시리즈의 서명이 될 만큼 자주 들린다. 3~6초 안에 끝나고 결과 루프로 넘어가게 ⚠
- 레트로를 "재현"하는 것이 목표가 아니다. 듣기 좋은 것이 목표다(Sea of Stars 사운드트랙 인터뷰, Game Informer — 검색 요약으로만 확인)
- 반복 재생되는 소리는 에셋과 파라미터를 랜덤화한다 [U]

추론(⚠ 전부 우리 판단, 출처 없음):
- **빈도가 음량을 정한다.** 한 시간에 1000번 듣는 소리(커서, 발소리, 기본 공격)는 작고 짧고 고역이 부드럽게. 10번 듣는 소리(필살기, 보스 등장, 레벨업)에 음량·길이·저역 예산을 몰아준다
- **턴제 전투의 한 행동 = 소리 3박자**: 시전(예비음, 텔레그래프) → 접촉(combat-impact 01 문서 1.7의 3중 타격음) → 결과(데미지 틱, 약점 적중 차임, 처치음). 접촉만 있고 앞뒤가 없으면 타격이 갑자기 튀어나온다
- **상태가 소리로 구분된다**: 약점 적중·브레이크·회복·버프·디버프·상태이상은 화면을 보지 않아도 알 수 있는 고유음. 회복·버프는 상승, 디버프·상태이상은 하강/불협
- **속성마다 음색 계열**을 고정한다(불=노이즈 저역 우르릉, 얼음=유리·고역, 번개=짧은 트랜지언트). 스킬이 늘어도 플레이어가 속성을 귀로 안다
- **무음도 연출이다.** 보스 등장 직전·중요 대사 직전에 BGM을 0.5~1초 끊으면 다음 소리가 커진다. BGM이 한 번도 멈추지 않는 게임은 평평하다
- **장소마다 Ambience 루프 하나**(마을 군중, 숲 새, 동굴 물방울, 바닷가 파도). HD-2D 디오라마의 "살아 있는 미니어처" 느낌은 화면 밖 소리에서 온다. BGM이 있는 장면에서도 -16 dB쯤으로 깔아 둔다
- **대사 블립**: 화자당 음높이 하나, 글자 2~3개마다 1회, 문장부호에서는 쉬기. 매 글자마다 내면 기관총이 된다
- 픽셀 캐릭터라고 칩튠 효과음만 쓸 필요는 없다. HD-2D는 실사 조명 + 픽셀 스프라이트의 혼합이므로, 효과음도 실제 녹음 질감 + 짧고 양식화된 형태가 어울린다

## 3.4 점검 목록 (소리를 실제로 듣고)
코드가 `play()`를 불렀다는 것은 소리가 좋다는 증거가 아니다. 보고할 때는 "라우팅 확인 / 재생 명령 확인 / 출력 녹음·분석 / 직접 청취"를 구분해 적는다(bettermakegame의 audio-haptics 문서와 같은 기준).

- [ ] 버스 5개가 있고 모든 플레이어의 `bus`가 Master가 아니다 (.tscn에서 `AudioStreamPlayer` 노드에 `bus = ` 줄이 없으면 Master다)
- [ ] BGM 음소거 상태로 5분 플레이: 무음 구간(소리 없는 행동)이 없는가
- [ ] SFX 음소거 상태로 전투: 음악만으로 어색한 전환이 없는가
- [ ] 같은 스킬 10연속: 기계적 반복이 들리는가(Randomizer), 음악이 계속 눌려 있는가(덕킹 release)
- [ ] 전투 20회 연속: 필드곡이 매번 처음부터 시작하지 않는가(`pop_bgm`)
- [ ] 루프 이음매 클릭 없음(01 문서 1.6)
- [ ] 볼륨 0 → 완전 무음, 재시작 후 설정 유지
- [ ] 일시정지: 월드 SFX 정지, UI 소리와 BGM 유지
