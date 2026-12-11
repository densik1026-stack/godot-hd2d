# 5. JRPG 화면 패턴 — 전투 HUD, 인벤토리, 장비, 상점

근거 수준을 먼저 밝힌다: 옥토패스 전투 화면 구성과 페르소나 5 관련 내용은 **검색 결과 요약으로만 확인**했다(원문 사이트는 이 환경에서 열리지 않음, [R7]~[R9]). 나머지는 장르 관행을 정리한 것으로 ⚠ 표시한다. 특정 게임의 수치가 아니다. Godot API 이름은 클래스 레퍼런스로 확인했다([R3]~[R5]). 코드는 실행하지 않았다.
연출(히트스톱, 데미지 숫자 타이밍)은 combat-impact 스킬, 화면 층 순서는 godot-hd2d 12 문서 12.3을 본다.

## 5.1 전투 화면: 영역 나누기 (기준 해상도 640×360)

| 영역 | 내용 | 규칙 |
|---|---|---|
| 위쪽 띠 | 턴 순서: 초상화 줄, **이번 라운드 + 다음 라운드** | 옥토패스 2는 현재와 다음 턴을 화면 위에 둔다 [R7]. 행동을 고르는 중에 순서가 바뀌면(방어, 브레이크) **확정 전에** 미리 반영해 보여 준다 ⚠ |
| 적 근처 | 이름, 실드 수(방패 아이콘 위 숫자), 약점 칸 | 옥토패스: 약점 칸의 **순서는 고정**이라 하나만 드러나도 나머지를 추리할 수 있다 [R7]. 모르는 칸은 `?`, 한 번 밝혀진 약점은 같은 종의 적에게 계속 보인다 ⚠ |
| 오른쪽(파티 쪽) | 파티 상태 행 ×4: 이름, HP, SP, 자원 점 | 지금 행동하는 캐릭터의 행만 옆으로 8px 밀고 강조색 테두리 ⚠ |
| 행동 캐릭터 옆 | 명령 메뉴 | 구석이 아니라 **시선이 있는 캐릭터 옆**에 둔다(01 문서 1.3). 페르소나 5도 주요 행동을 캐릭터 둘레에 배치한다 [R8] |
| 아래 한 줄 | 포커스된 명령/기술 설명 + 버튼 안내 | 설명은 포커스가 옮겨질 때마다 바뀐다(`focus_entered`) |

- 값의 표현: HP처럼 큰 수는 숫자 + 바, 5개 이하의 이산 자원(BP)은 **점**으로 그린다. 옥토패스의 BP는 캐릭터 상태 칸의 점이고 채워진 것만 주황색이다 [R7]
- 숫자는 오른쪽 정렬, 자릿수 폭이 같은 폰트. HP가 줄 때 글자가 좌우로 흔들리면 안 된다 ⚠
- HP 바는 즉시 줄이고, 뒤에 깔린 밝은 "잔상 바"를 0.3~0.5초 늦게 따라 줄인다 ⚠ (얼마나 깎였는지 보인다)
- 빈사 표시는 색 + 깜빡임이나 아이콘을 같이 쓴다(06 문서 6.4)
- 화려함보다 읽힘이 먼저다. 페르소나 5의 메뉴도 처음에는 "읽을 수 없는" 수준이었다고 디렉터가 말했다 [R9]. 기울인 글자, 강한 대비 배경을 쓰려면 정보가 놓이는 쪽의 바탕색을 하나로 고정한다(P5는 HP/MP 외에 보조색을 쓰지 않았다 [R8])

## 5.2 명령 메뉴 규칙 ⚠
1. 깊이는 최대 3단: 명령 → 기술 목록 → 대상. `ui_cancel`은 언제나 **한 단계만** 뒤로 간다.
2. 캐릭터마다 마지막으로 고른 명령과 기술을 기억해 다음 턴에 그 자리에 포커스를 둔다. 옵션으로 끌 수 있게 한다("커서 기억").
3. 기술 행에는 이름 + 비용 + 속성 아이콘을 한 줄에. 비용이 모자란 행은 **숨기지 말고** 흐리게 두고, 포커스는 받게 해서 설명 줄에 이유("SP 부족")를 띄운다.
   - ❌ `Button.disabled = true`로 처리. `pressed`가 오지 않아 "안 됨" 소리를 낼 수 없다. Type Variation(`DimButton`)으로 흐리게만 하고 핸들러에서 막는다.
4. 대상 선택의 기본 포커스: 직전에 때린 적 → 없으면 첫 번째 적. 회복 기술이면 HP 비율이 가장 낮은 아군.
5. 대상에 포커스가 가면 그 적의 약점 칸 중 지금 기술과 맞는 칸을 강조한다. 전체 대상 기술은 모든 대상에 커서를 동시에 띄운다.
6. 명령이 6개 이하이고 깊이가 얕으면 목록 대신 **버튼 직결**(공격 = 아래 버튼, 기술 = 왼쪽 버튼 등)도 가능하다. 이때는 화면에 버튼 아이콘을 늘 그린다(07 문서 7.2).
7. 배속, 자동 진행 같은 전투 옵션은 메뉴 안이 아니라 전투 화면에서 한 버튼으로 바꾸게 한다(옥토패스 2는 전투 화면에 게임 속도 설정이 있다 [R7]).

### 노드 구성
```
BattleUI (CanvasLayer, layer 10)
└ Root (Control, Full Rect, theme = ui_theme.tres, mouse_filter = Ignore)
  ├ TurnOrder   (HBoxContainer, Top Wide)
  ├ PartyStatus (VBoxContainer, Right) ─ PartyRow.tscn ×4
  ├ CommandMenu (PanelContainer > VBoxContainer > Button ×N)
  ├ SkillList   (PanelContainer > ScrollContainer[follow_focus = true] > VBoxContainer)
  ├ TargetLayer (Control, Full Rect) ─ TargetButton(빈 Button, focus 스타일만) 적마다 1개
  └ HelpBar     (PanelContainer > HBoxContainer > Label + 버튼 안내)
```

### 메뉴 스택 (한 단계씩 뒤로)
```gdscript
# ⚠ 직접 작성, 실행 안 함
var _stack: Array[Control] = []          # 열린 패널들
var _last_focus := {}                    # 패널 -> 마지막 포커스 노드

func push(panel: Control, first: Control) -> void:
    if not _stack.is_empty():
        var cur: Control = _stack.back()
        _last_focus[cur] = get_viewport().gui_get_focus_owner()
        cur.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED  # 4.5+: 아래 패널로 포커스가 새지 않게
    _stack.push_back(panel)
    panel.show()
    first.grab_focus.call_deferred()

func pop() -> void:
    if _stack.size() <= 1:
        return
    (_stack.pop_back() as Control).hide()   # 숨기면 포커스가 사라진다 → 아래에서 되돌린다
    var cur: Control = _stack.back()
    cur.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
    (_last_focus.get(cur) as Control).grab_focus.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
    if e.is_action_pressed("ui_cancel"):
        pop()
        get_viewport().set_input_as_handled()
```
- Godot 4.4 이하에는 `focus_behavior_recursive`가 없다. 아래 패널의 버튼들을 `focus_mode = FOCUS_NONE`으로 돌렸다가 되돌린다.

### 대상 버튼을 3D 적 위에 놓고 좌우로 잇기
```gdscript
# ⚠ 직접 작성, 실행 안 함. targets: Array[Button], enemies: Array[Node3D] (같은 순서)
func layout_targets(cam: Camera3D) -> void:
    for i in targets.size():
        var p := cam.unproject_position(enemies[i].global_position + Vector3.UP * 0.8)
        targets[i].position = (p - targets[i].size * 0.5).round()
    var order := targets.duplicate()
    order.sort_custom(func(a, b): return a.position.x < b.position.x)
    for i in order.size():               # 화면 x 순서로 좌우 이웃을 순환 연결
        var b: Button = order[i]
        b.focus_neighbor_left = b.get_path_to(order[i - 1])
        b.focus_neighbor_right = b.get_path_to(order[(i + 1) % order.size()])
        b.focus_neighbor_top = b.get_path()      # 위아래 입력으로 다른 UI로 새지 않게
        b.focus_neighbor_bottom = b.get_path()
```

## 5.3 인벤토리 ⚠
- **목록이냐 격자냐**: 이름을 읽어야 구분되는 아이템(포션 소/중/대)은 `아이콘 + 이름 + 개수` 목록, 그림만으로 구분되면 격자. JRPG 소모품은 목록이 기본이다.
- 화면 3분할: 왼쪽 분류 탭(소모품 / 장비 / 재료 / 중요) · 가운데 목록 · 오른쪽 설명과 "누가 쓸 수 있나".
- 분류 탭은 어깨 버튼(L1/R1)으로 넘긴다. `ui_*`에 해당 액션이 없으므로 `menu_tab_prev` / `menu_tab_next` 액션을 따로 만든다.
- 개수는 오른쪽 정렬 `×12`. 새로 얻은 것은 `NEW` 배지(색만 쓰지 않는다).
- 아이템을 써도 **메뉴를 닫지 않는다.** 개수가 0이 되어 행이 사라지면 같은 인덱스의 다음 행에 포커스를 준다(없으면 마지막 행). 포커스된 노드를 `queue_free()`하면 포커스가 사라지므로 **먼저 옮기고** 지운다.
- 긴 목록: `ScrollContainer.follow_focus = true` [R5]. 행을 같은 프레임에 추가했으면 `await get_tree().process_frame` 뒤에 `ensure_control_visible()`을 부른다 [R5].
- 버리기 등 되돌릴 수 없는 행동만 확인창(기본 포커스 "아니오", godot-hd2d 12 문서 12.8).

## 5.4 장비 ⚠
- 왼쪽: 캐릭터 + 장비 칸 목록(무기, 방패, 머리, 몸, 장신구) / 가운데: 그 칸에 낄 수 있는 후보 / 오른쪽: 능력치 표.
- 후보에 **포커스만 가도** 능력치 표가 `현재 → 장착 후`로 바뀐다. 확정을 눌러야 보이면 늦다.
- 변화 표시는 색 + 기호: `공격 120 → 134 ▲`(상승색), `▼`(하락색), 변화 없으면 흐리게. 색만 쓰지 않는다. 능력치를 고르면 그 능력치를 올리거나 내리는 아이템에 +/- 아이콘을 다는 방식도 있다 [R10]
- 다른 캐릭터가 끼고 있는 장비는 행에 그 캐릭터 표시(`E` + 작은 초상화). 고르면 맞바꾼다.
- 후보 목록 맨 위에 "해제". "최강 장비" 자동 버튼은 한 키로.
- 캐릭터 전환은 L1/R1로, 장비 화면을 나가지 않고.

## 5.5 상점 ⚠
- 사기 / 팔기를 탭으로 나누고 같은 슬롯 씬과 목록 씬을 인벤토리와 공유한다(02 문서 2.5).
- 늘 보이는 것: 소지금, 가격, **보유 수**. 살 수 없는 행은 흐리게 + 가격 글자에 표시.
- 장비 상점: 포커스된 물건에 대해 파티원 초상화마다 ▲ / ▼ / `E`(장착 중) / 착용 불가(흐리게)를 띄운다.
- 수량 선택: 좌우 ±1, 상하 ±10, 합계 금액과 "구입 후 소지금"을 함께. 최대치는 `min(살 수 있는 수, 소지 한도)`.
- 장비를 샀으면 "바로 장착할까요?"를 묻는다(기본 포커스 "예").
- 팔기: 장착 중인 것과 중요 아이템은 목록에서 빼거나 잠금 아이콘으로 막는다.

## 5.6 흔한 실수
- 메뉴를 닫았다 열면 커서가 맨 위로 돌아간다 → 패널마다 마지막 포커스를 저장한다(5.2 스택).
- 포커스된 버튼을 지워서 패드 입력이 먹통 → 지우기 전에 이웃으로 옮긴다.
- 팝업 뒤의 메뉴로 포커스가 빠져나간다 → `focus_behavior_recursive`(4.5+) 또는 `focus_mode` 토글.
- 대상 버튼이 3D 카메라가 움직인 뒤에도 옛 위치에 있다 → 카메라 연출이 끝난 뒤 `layout_targets()`를 다시 부른다.
- 설명 줄이 마우스 호버에만 반응 → `focus_entered`에도 연결하고, `mouse_entered.connect(grab_focus)`로 둘을 하나로 합친다.
