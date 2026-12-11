# 7. 패드 포커스 레시피, 버튼 안내 아이콘, Godot 4.4~4.6 변경점

출처: Godot 문서 원본(Keyboard/Controller Navigation and Focus, Control / ScrollContainer / Viewport / Input 클래스, Upgrading 4.4·4.5·4.6) [R3][R5][R12]. 코드는 직접 썼고 실행하지 않았다.
기본(첫 포커스 `grab_focus.call_deferred()`, `focus_neighbor_*`, `ui_*` 액션은 UI 전용)은 godot-hd2d 12 문서 12.5에 있다. 여기는 그 다음 단계다.

## 7.1 포커스 레시피

| 하고 싶은 것 | 방법 |
|---|---|
| 목록 끝에서 처음으로 순환 | 첫 항목 `focus_neighbor_top` = 마지막 항목, 마지막 `focus_neighbor_bottom` = 첫 항목 |
| 목록 끝에서 **멈추기**(옆 패널로 새지 않게) | 끝 항목의 그 방향 이웃을 **자기 자신**으로 |
| 이동 소리, 커서 이동을 한 곳에서 | `get_viewport().gui_focus_changed.connect(func(c): ...)` [R5] |
| 지금 포커스된 노드 | `get_viewport().gui_get_focus_owner()` [R5] |
| 긴 목록이 포커스를 따라 스크롤 | `ScrollContainer.follow_focus = true` [R5] |
| 팝업 뒤 메뉴 잠그기 | 4.5+: 뒤 패널 `focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED`, `mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED` [R5] |
| 마우스와 패드의 강조를 하나로 | `btn.mouse_entered.connect(btn.grab_focus)` 후 hover 스타일 = focus 스타일 |
| 마우스로 눌렀을 때 포커스 테두리 숨기기 | 4.6+: `grab_focus(true)` (`hide_focus`) [R12] |
| 탭 전환(L1/R1) | 전용 액션을 만들고 `_unhandled_input`에서 처리. 전환 뒤 새 탭의 첫 항목에 `grab_focus` |

```gdscript
# 세로 목록을 순환으로 잇는다. ⚠ 실행 안 함
static func wire_vertical(items: Array[Control], wrap := true) -> void:
    for i in items.size():
        var c: Control = items[i]
        var up: Control = items[i - 1] if (i > 0 or wrap) else c
        var down: Control = items[(i + 1) % items.size()] if (i < items.size() - 1 or wrap) else c
        c.focus_neighbor_top = c.get_path_to(up)
        c.focus_neighbor_bottom = c.get_path_to(down)
        c.focus_neighbor_left = c.get_path()     # 좌우로는 새지 않는다
        c.focus_neighbor_right = c.get_path()
```

- 이웃을 지정하지 않으면 엔진이 화면 위치로 추측한다. 복잡한 화면에서는 엉뚱한 곳으로 간다 [R3]. 목록, 격자, 대상 선택은 **직접 잇는다**.
- 포커스된 노드가 숨겨지면 포커스를 잃는다 [R3]. 패널을 숨기기 전에 다음 포커스를 정한다.
- `focus_next` / `focus_previous`는 Tab 키용이다 [R3]. 패드 게임에서는 방향 이웃만 챙기면 된다.
- 격자(GridContainer)는 자동 추측이 대체로 맞는다. 마지막 줄이 덜 찬 경우만 아래 이웃을 손으로 잇는다 ⚠
- 길게 누르면 반복 이동은 `ui_up` 등의 echo 이벤트로 이미 된다. 따로 만들지 않는다 ⚠
- 이동 소리를 `gui_focus_changed`에 달면 메뉴를 열 때의 첫 `grab_focus`에도 소리가 난다. 여는 프레임에는 플래그로 한 번 건너뛴다.

## 7.2 버튼 안내 아이콘 전환
[../scripts/input_prompts.gd](../scripts/input_prompts.gd) (Autoload 이름 `InputPrompts`)

1. 마지막 입력 장치를 `_input`에서 추적한다: 키/마우스 **버튼** → 키보드, 패드 버튼 → 패드, 스틱은 `abs(axis_value) > 0.5`일 때만. 마우스 **이동**과 작은 스틱 값은 무시한다(드리프트로 아이콘이 깜빡인다).
2. 패드 종류는 `Input.get_joy_name(device)`(SDL 컨트롤러 DB의 이름)에 든 단어로 가른다 [R5]: `ps4/ps5/dualsense/sony` → PlayStation, `nintendo/switch` → Nintendo, 그 밖은 Xbox 그림.
3. 패드가 뽑히면 `Input.joy_connection_changed(device, connected)`에서 키보드로 되돌린다 [R5]
4. 아이콘은 **액션 이름 → 현재 장치의 바인딩 → 그림**으로 찾는다(`InputMap.action_get_events`). 그림 이름을 코드에 직접 박으면 키 재설정 때 틀린다.
5. 안내를 그리는 노드는 `InputPrompts.device_changed`에 연결해 다시 그린다.
   ```gdscript
   func _ready() -> void:
       InputPrompts.device_changed.connect(func(_k): _refresh())
       _refresh()

   func _refresh() -> void:
       $Icon.texture = InputPrompts.icon_for("ui_accept")
       $Icon.visible = $Icon.texture != null     # 그림이 없으면 숨긴다(빈 칸 금지)
   ```
6. 문장 안 아이콘: RichTextLabel BBCode `[img=12]res://ui/prompts/xbox/0.png[/img]`. 높이는 폰트 설계 크기와 같게 한다.

- **버튼 위치 주의**: Godot의 `JOY_BUTTON_A`(0)는 이름이 아니라 **아래쪽 버튼**이다(Xbox A, PS ✕, Nintendo B). `JOY_BUTTON_B`(1)는 오른쪽(Xbox B, PS ○, Nintendo A) ⚠ 클래스 문서 기억. 그래서 그림 파일은 버튼 번호별로 브랜드마다 따로 둔다.
- 닌텐도식 확인(오른쪽 버튼)을 지원하려면 옵션 "확인/취소 바꾸기"에서 `ui_accept`와 `ui_cancel`의 패드 바인딩을 맞바꾼다(`InputMap.action_erase_event` / `action_add_event`).
- 아이콘 원천: Kenney "Input Prompts"(CC0 ⚠ 기억, 내려받을 때 라이선스 확인). 픽셀아트 게임이면 UI 픽셀 크기에 맞는 판을 고르거나 다시 그린다.
- 더 많은 기능(세부 기종 구분, 재설정 저장)이 필요하면 MIT 라이선스 애드온 Godot Input Helper(`device_changed(device, device_index)` 시그널, `guess_device_name()`)를 쓴다 [R13]. 같은 문서에 따르면 Windows에서 Joy-Con은 패드로 잡히지만 입력 이벤트를 보내지 않는다.

## 7.3 Godot 4.4 ~ 4.6 UI 변경점

| 버전 | 바뀐 것 | 영향 |
|---|---|---|
| 4.2 | Stretch **Scale Mode = integer** [R4] | 픽셀 UI의 전제. 4.1 이하는 직접 계산해야 한다 |
| 4.4 | `RichTextLabel.push_meta(…, tooltip)`, `set_table_column_expand(…, shrink)` 선택 인자 추가 [R12] | GDScript는 그대로 동작 |
| 4.5 | `Font`/`CanvasItem`의 `draw_string`, `draw_char` 등 6종에 선택 인자 `oversampling` 추가 [R12] | GDScript 호환. 직접 `_draw()`로 글자를 그리는 코드만 해당 |
| 4.5 | `RichTextLabel.add_image` / `update_image`: `size_in_percent` → `width_in_percent` + `height_in_percent` [R12] | **동작 변경**: 옛 인자 값은 폭에만 적용되고 높이는 false가 된다. 높이도 %였다면 `height_in_percent`를 명시한다 |
| 4.5 | `add_image`에 `alt_text`, `push_underline`/`push_strikethrough`에 `color`, `push_table`에 `name` [R12] | 선택 인자 |
| 4.5 ⚠ | `focus_behavior_recursive`, `mouse_behavior_recursive`, `FOCUS_ACCESSIBILITY`, `accessibility_name`/`accessibility_description`, FoldableContainer | 프로퍼티는 클래스 문서로 확인 [R5]. **도입 버전(4.5)은 기억**이다(99 문서) |
| 4.6 | `Control.grab_focus(hide_focus = false)`, `has_focus(ignore_hidden_focus = false)`, `LineEdit.edit(hide_focus)` [R12] | 마우스 클릭으로 생긴 포커스의 테두리를 숨길 수 있다. `has_focus()`로 "패드 포커스가 보이는 중인가"를 따질 때는 `has_focus(true)` |
| 4.6 | `Control.pivot_offset_ratio`(Vector2, 기본 (0,0)) [R5][R11] | `Vector2(0.5, 0.5)`로 두면 크기가 바뀌어도 가운데 기준. 4.5 이하는 `pivot_offset = size / 2`를 레이아웃 뒤에 다시 넣어야 한다(`ui_motion.gd`가 이 방식) |
| 4.6 | `PopupMenu.submenu_popup_delay` 기본 0.3 → 0.2 [R12] | 체감만 다름 |
| 4.6 | 에디터 기본 테마가 "Modern"으로 [R11, 검색 요약] | **에디터만** 해당. 게임의 기본 Theme과 무관 |

- 버전을 모르면 코드에서 가린다: `if Engine.get_version_info().hex >= 0x040600:` 또는 `"pivot_offset_ratio" in control`.
- 4.4~4.6의 Upgrading 문서에 Theme 리소스나 StyleBox의 파괴적 변경은 없다 [R12]. 03 문서의 테마 레시피는 4.2~4.6에서 그대로 쓴다.
