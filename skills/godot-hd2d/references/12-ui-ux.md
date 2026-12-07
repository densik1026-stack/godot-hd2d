# 12. UI/UX — HD-2D 게임의 화면 위 요소

➕ 이 문서는 영상이 아니라 Godot 공식 문서(2026-12-08, 4.7 stable)와 일반적인 게임 UI 관행으로 썼다. 코드는 실행해 보지 않았다. UI 요소는 **Forward+와 Compatibility 모두에서 똑같이 동작**한다.
디자인 과정(정보 표, 위계, 팔레트, 모양 언어, 테마 레시피, 모션)은 같은 플러그인의 **game-ui-design** 스킬을 본다. 이 문서는 HD-2D 화면 설정에 집중한다.
대원칙: 3D 월드는 부드럽고 풍부하게, UI는 **선명한 픽셀과 일관된 규칙**으로 만든다. UI가 화면 효과(비네트, 틸트시프트, Glow)에 묻히지 않게 층을 나눈다.

## 12.1 해상도와 픽셀 선명도
- 기준 해상도: Display → Window → Size를 **640×360**(또는 480×270)으로 두면 720p, 1080p, 1440p, 4K로 정수배가 된다. ([Multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html))
- Stretch 설정 고르기:
  - **Mode = `canvas_items`, Aspect = `keep`(여러 화면비면 `expand`), Scale Mode = `integer`** → 3D는 고해상도 그대로, UI만 정수배로 커져 선명하다. HD-2D에 기본으로 권한다.
  - Mode = `viewport` → 3D까지 저해상도로 렌더링된다. 06 문서의 픽셀화 3D 스타일일 때만 쓴다.
  - `integer` Scale Mode는 Godot **4.2+**다. 전체 화면은 Exclusive Fullscreen을 권한다.
- 픽셀 폰트 Import(폰트 파일 선택 → Import 독):
  - Antialiasing = **Disabled**, Hinting = **None**, Subpixel Positioning = **Disabled**, Multichannel Signed Distance Field = Off
  - 폰트 크기는 폰트가 설계된 크기의 **정수배**(예: 8px 폰트면 8, 16, 24)로만 쓴다.
  - Rendering → Textures → Canvas Textures → Default Texture Filter = **Nearest**
  ([Using Fonts](https://docs.godotengine.org/en/stable/tutorials/ui/gui_using_fonts.html))
- ❌ UI 노드를 1.5배처럼 소수 배율로 키우지 않는다. 픽셀 두께가 들쭉날쭉해진다.

## 12.2 테마 하나로 전부
1. 새 Theme 리소스(`ui_theme.tres`)를 만들고, **최상위 Control의 Theme**에만 지정한다. 자식은 자동으로 물려받는다.
2. 창 테두리: Panel과 Button의 StyleBox를 **StyleBoxTexture**로 두고, 테두리 이미지의 Texture Margin(9-slice)을 테두리 두께만큼 준다. 한 장짜리 장식이면 NinePatchRect를 쓴다.
3. HD-2D에 어울리는 창(⚠ 관행이며 특정 게임의 수치가 아니다):
   - 반투명한 어두운 남색 바탕(알파 0.75~0.85) + 1~2px 밝은 테두리 + 위에서 아래로 살짝 어두워지는 그라디언트
   - 모서리 장식은 작게, 색은 2~3개(바탕, 테두리, 강조색 하나)
4. 상태별 스타일(normal, hover, focus, pressed, disabled)을 모두 테마에 정의한다. 특히 **focus**를 비워 두지 않는다(12.5).
5. 색 이름을 테마의 Type Variation으로 만든다(예: `TitleLabel`, `DangerButton`). 노드마다 직접 색을 덮어쓰지 않는다.

## 12.3 화면 층 순서
화면 효과가 글씨를 흐리거나 어둡게 하지 않도록 CanvasLayer로 나눈다.

| layer | 내용 |
|---|---|
| (3D 월드) | WorldEnvironment의 Glow, DOF, 포그는 3D에만 걸린다 |
| 1 | 화면 효과 ColorRect: 틸트시프트(11 문서), 비네트(03 문서) |
| 5 | 월드 위 UI: 이름표, 상호작용 표시, 데미지 숫자(Control 방식일 때) |
| 10 | HUD: 체력, 미니맵, 대화창 |
| 20 | 메뉴, 일시정지 |
| 100 | 화면 전환 페이드 |

- 화면 효과 ColorRect와 HUD는 **Mouse Filter = Ignore**로 둬서 클릭을 가로채지 않게 한다.

## 12.4 대화창 (타자 효과)
[../scripts/dialogue_box.gd](../scripts/dialogue_box.gd)
- Label(또는 RichTextLabel)의 `visible_ratio`를 Tween으로 0 → 1로 올린다. 시간은 글자 수 × 0.03초 정도로 한다.
- 확인 키를 누르면: 타자 중이면 **바로 전부 표시**, 다 보였으면 다음 줄로 넘긴다. 한 번에 두 단계를 건너뛰지 않는다.
- 다 보이면 오른쪽 아래 ▼ 표시를 위아래로 까딱인다(진행 가능 신호).
- 화자 이름표를 창 왼쪽 위에 따로 둔다. 초상화가 있으면 창 왼쪽에 둔다.
- 옵션에 **글자 속도**(느림, 보통, 즉시)를 둔다.

## 12.5 키보드와 패드 조작
([Keyboard/Controller Navigation and Focus](https://docs.godotengine.org/en/stable/tutorials/ui/gui_navigation.html))
1. 메뉴를 열 때 첫 버튼에 포커스를 준다: `$StartButton.grab_focus.call_deferred()`. 이것이 없으면 패드로 메뉴를 조작할 수 없다.
2. 자동 이동이 어색한 곳은 `focus_neighbor_left / top / right / bottom`을 직접 지정한다.
3. 글자만 있는 노드(Label)는 `focus_mode = FOCUS_NONE`(기본값)이다. 선택할 수 있어야 하면 Button을 쓴다.
4. 포커스 표시는 눈에 잘 띄게 한다: 테마의 focus StyleBox와, 선택 항목 왼쪽에서 좌우로 까딱이는 ▶ 커서.
5. 메뉴를 닫았다 열면 **마지막으로 고른 항목**에 포커스를 되돌린다.
6. `ui_*` 액션(ui_accept, ui_cancel, ui_up 등)은 UI에만 쓰고, 게임플레이 입력은 따로 정의한다(공식 문서 경고).
7. 확인과 취소 버튼은 게임 전체에서 같은 키로 유지한다.

## 12.6 월드 위 UI (이름표, 데미지 숫자)
- **Label3D**: 3D 공간에 바로 놓는다. Billboard = Enabled, Texture Filter = Nearest, Outline Size 4~8(배경과 분리), 가려지면 안 되면 No Depth Test = On, 카메라 거리와 상관없이 같은 크기가 필요하면 Fixed Size = On. DOF, 포그를 함께 받으므로 월드에 녹아든다.
- **Control 방식**: 레이어 5에 Label을 두고 매 프레임 위치를 옮긴다. 늘 선명하고 테마를 그대로 쓴다.
  ```gdscript
  # ⚠ 예시 (공식 문서의 메서드 이름으로 작성, 실행 안 함)
  func _process(_d):
      var cam := get_viewport().get_camera_3d()
      var world_pos: Vector3 = target.global_position + Vector3.UP * 1.2
      visible = not cam.is_position_behind(world_pos)
      position = cam.unproject_position(world_pos) - size * 0.5
  ```
- 데미지 숫자: 생길 때 scale 0.5 → 1.2 → 1.0(0.15초), 위로 0.5 떠오르며 0.6초 뒤 페이드. 치명타는 크게, 색을 다르게, 05 문서의 히트스톱과 함께.

## 12.7 손맛
- 포커스가 옮겨질 때: 버튼 scale 1.0 → 1.08 → 1.0 (0.1초). `pivot_offset = size / 2`를 먼저 설정해야 가운데 기준으로 커진다.
- 소리 세 가지를 구분한다: 이동(짧고 작게), 확인, 취소(낮게). 소리 없는 메뉴는 반응이 없다고 느껴진다.
- 메뉴 열고 닫기는 0.15~0.25초 슬라이드 + 페이드. **애니메이션 중에도 입력을 받는다**(막으면 답답하다).
- 화면 전환은 검은 페이드 0.3초 안팎. 실내 축소 트릭(09 문서 9.5)도 이 페이드 안에서 한다.

## 12.8 UX 규칙
- 탐험 중 HUD는 최소로. 체력은 전투나 피해를 입을 때만 보여도 된다.
- 정보는 필요한 순간에: 상호작용할 수 있는 물체 가까이 갔을 때만 버튼 아이콘을 띄운다.
- 입력 장치에 맞는 버튼 아이콘(키보드, 패드)을 마지막으로 입력한 장치에 따라 바꾼다.
- 글씨는 3D 배경 위에서 늘 읽혀야 한다: 바탕 패널, 외곽선, 그림자 중 하나는 반드시 쓴다.
- 색만으로 정보를 전하지 않는다(색약). 아이콘이나 글자를 같이 쓴다.
- 옵션 메뉴: 글자 속도, UI 크기(정수배), 화면 효과 켜고 끄기(09 문서 9.3: 옥토패스도 일부 효과를 옵션으로 뒀다), 음량, 키 설정.
- 되돌릴 수 없는 선택(아이템 버리기, 덮어쓰기 저장)은 확인 창을 띄우고, 기본 포커스는 "아니오"에 둔다.

## 12.9 UI 체크리스트
- [ ] 1080p와 1440p에서 UI 픽셀이 고르고 흐리지 않다 (12.1)
- [ ] 모든 UI가 Theme 하나를 쓰고, focus 스타일이 있다 (12.2)
- [ ] 비네트와 틸트시프트가 글씨를 덮지 않는다 (12.3)
- [ ] 마우스 없이 패드만으로 모든 메뉴를 쓸 수 있다 (12.5)
- [ ] 대화창은 확인 키 한 번에 한 단계만 진행한다 (12.4)
- [ ] 이동, 확인, 취소 소리가 있다 (12.7)
