---
name: game-ui-design
description: 게임 UI/UX를 "촌스러움"에서 "다듬어진" 수준으로 끌어올린다 — 장르 관습 조사, 정보 표(어떤 결정을 돕나, 언제 필요한가), 정보 위계와 시선 위치, 종이 와이어프레임, 감정에서 고르는 모양 언어, 60-30-10 팔레트와 의미색, 폰트, 일관성 규칙, Godot 4 Theme(Type Variation, StyleBoxFlat 입체 버튼, 9-slice, focus 상태), 스태거 등장·팝업 안착·메뉴별 공간 같은 UI 모션과 사운드. Use when 사용자가 "UI가 촌스러워", "UI 디자인", "UX", "메뉴 예쁘게", "HUD 배치", "Godot 테마", "버튼 스타일", "인벤토리 UI", "UI 애니메이션", "UI 폴리싱", "전투 메뉴", "전투 HUD", "턴 순서 표시", "장비 화면", "상점 UI", "한글 픽셀 폰트", "Galmuri", "둥근모", "UI 크기 옵션", "접근성", "색약", "패드 포커스", "버튼 아이콘 전환", "버튼 프롬프트"를 말할 때. JRPG 전투·인벤토리·장비·상점 화면 패턴, 한글 폰트 크기와 Import, 접근성 체크리스트, 포커스 레시피, 입력 장치별 버튼 안내, Godot 4.4~4.6 Control 변경점도 다룬다. HD-2D 픽셀아트 화면 설정(정수 스케일, 픽셀 폰트 Import, 대화창, 패드 포커스)은 godot-hd2d 스킬 12 문서와 함께 쓴다.
---

# 게임 UI/UX 디자인

> Verification: not verified by execution (2026-12-08, 이 머신에 Godot 없음). 값과 코드는 영상 화면에서 옮겼다. ⚠ 표시는 영상 밖 추론이나 화면에서 확인하지 못한 부분이다. 05~07 문서(2026-12-10)는 영상이 아니라 글 자료([R1]~[R13])로 썼고 역시 실행 검증 안 함. **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/input_prompts.gd`(오토로드 로드, 내장 assert). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 장르 관습과 플레이어의 결정에 근거한 레이아웃, 하나의 시스템으로 읽히는 시각 언어, Theme 하나로 관리되는 Godot UI, 짧고 소리가 붙은 모션.
출처 영상 다섯 편: [U1] KobeDev(Godot 테마, 9-slice, Type Variation), [U2] 16BitDev(픽셀아트 StyleBoxFlat 버튼, 인벤토리와 파티 UI), [U3] Tim Ruswick(정보 위계, 시선 위치), [U4] Jonas Tyroller(Blizzard식 UI 폴리싱), [U5] Christina Creates Games(디자이너의 UI 설계 과정).

## 촌스러움 진단 — 먼저 원인을 찾는다

| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 기본 폰트, 기본 회색 버튼 | 테마 없음, 노드마다 개별 설정 | 03 문서 3.1, 02 문서 2.3 |
| 패널 모서리가 늘어나 뭉개짐 | 9-slice 없이 텍스처를 늘림 | 03 문서 3.4 |
| 화면이 정보로 빽빽함 | 결정을 돕지 않는 정보까지 상시 노출 | 01 문서 1.2 |
| 무엇이 중요한지 모르겠음 | 모든 글자가 같은 크기와 색 | 01 문서 1.3 |
| 패널마다 모양, 테두리, 그림자가 다름 | 도형 가족과 효과 규칙이 없음 | 02 문서 2.1, 2.4, 2.5 |
| 색이 많고 산만함 | 팔레트 비율 없음, 강조색 남용 | 02 문서 2.2 |
| UI가 월드와 따로 놂 | 월드 아트의 선과 색을 안 가져옴 | 02 문서 2.1 |
| 버튼을 눌러도 반응이 없음 | hover, pressed, focus 상태와 소리 없음 | 03 문서 3.2, 04 문서 4.3 |
| 메뉴가 툭툭 나타남 | 등장 모션 없음 | 04 문서 4.2, 4.3 |
| 글씨가 배경에 묻힘 | 그림자, 외곽선, 바탕 패널 없음 | 03 문서 3.6 |

## 공략 순서

| 단계 | 할 일 | 상세 |
|---|---|---|
| 1 | 장르 관습 조사(Game UI Database, 종이 메모) | [references/01-design-process.md](references/01-design-process.md) 1.1 |
| 2 | 정보 표: 어떤 결정을 돕나, 언제 필요한가 → 상황별 HUD | 01 문서 1.2 |
| 3 | 위계(크기 순서)와 시선 위치 | 01 문서 1.3 |
| 4 | 종이 와이어프레임, 화면마다 대안 여러 개 | 01 문서 1.4 |
| 5 | 감정 → 모양 언어, 60-30-10 팔레트, 의미색, 폰트 | [references/02-visual-language.md](references/02-visual-language.md) |
| 6 | Godot Theme 하나로 구현(상태, 9-slice, Type Variation) | [references/03-godot-theme.md](references/03-godot-theme.md) |
| 7 | 모션과 소리(0.15~0.5초, 스태거, 팝업 안착, 메뉴별 공간) | [references/04-motion-polish.md](references/04-motion-polish.md), [scripts/ui_motion.gd](scripts/ui_motion.gd) |
| 8 | 실제 전체 화면 해상도에서 확인, 플레이어 테스트, 반복 | 01 문서 1.5 |

화면별·주제별 문서(필요할 때만 읽는다):

| 만들 것 | 상세 |
|---|---|
| 전투 HUD, 명령 메뉴, 대상 선택, 인벤토리, 장비, 상점 | [references/05-jrpg-screens.md](references/05-jrpg-screens.md) |
| 한글 픽셀 폰트 선택과 Import, UI 크기 옵션, 접근성 체크리스트 | [references/06-korean-font-scale-accessibility.md](references/06-korean-font-scale-accessibility.md) |
| 포커스 순환·잠금, 버튼 안내 아이콘 전환, Godot 4.4~4.6 변경점 | [references/07-focus-prompts-versions.md](references/07-focus-prompts-versions.md), [scripts/input_prompts.gd](scripts/input_prompts.gd) |

픽셀아트 게임이면 6단계 전에 godot-hd2d 스킬 12 문서(정수 스케일, 픽셀 폰트 Import, 화면 층 순서, 대화창, 패드 포커스)를 먼저 적용한다.

## 핵심 규칙
- 모든 요소에 이유가 있어야 한다: 장르 관습, 플레이어의 결정, 감정 방향 U5 [t=0:01:15]
- 결정을 돕지 않는 정보는 메인 화면에서 뺀다 U5 [t=0:06:01]
- 중요할수록 크게, 플레이어가 보는 곳에. 시선 밖이면 효과로 끌어온다 U3 [t=0:01:15] [t=0:02:45] [t=0:03:44]
- 한 도형 가족, 한 팔레트, 같은 테두리·모서리·그림자·효과 U5 [t=0:15:23] [t=0:23:01]
- 색만으로 뜻을 전하지 않는다 U5 [t=0:16:55]
- 여백은 넉넉하게 U5 [t=0:23:08]
- 스타일은 Theme에, 예외만 Overrides에 U1 [t=0:01:02]
- 상태 간 차이는 작게, 한두 속성만 U2 [t=0:04:09]
- 이미지 UI는 반드시 9-slice U1 [t=0:07:53]
- 모션은 0.15~0.5초, 자주 누르는 것일수록 짧게, 늘 소리와 짝지어 U5 [t=0:26:56] U4 [t=0:05:25]
- 한글 픽셀 폰트는 이름이 아니라 설계 px로 쓴다: Galmuri11 = 12, Galmuri9 = 10. 640×360 기준 본문 12, 최소 10. Allow System Fallback은 끈다 [R1][R6]
- 글자 대비 4.5:1 이상을 06 문서의 `contrast()`로 검사한다. `#3a4466` 위 `#9d9d9d`는 3.52로 불합격
- 전투 명령은 깊이 3단 이하, 취소는 한 단계씩, 패널마다 마지막 포커스를 기억한다. 쓸 수 없는 기술도 포커스는 받는다(05 문서 5.2)
- 목록·격자·대상 선택의 포커스 이웃은 직접 잇고, 팝업 뒤 패널은 잠근다(07 문서 7.1)
- 버튼 안내는 액션 이름에서 그림을 찾고 마지막 입력 장치에 맞춘다. 마우스 이동과 스틱 드리프트는 무시한다(07 문서 7.2)
- 질서가 만들어지는 과정을 보여 준다: 요소가 제자리로 들어간다 U4 [t=0:04:23] [t=0:05:09]

## 빠른 시작: 기본 Godot UI를 30분 안에 벗기기
1. 픽셀 폰트(또는 게임에 맞는 폰트)를 Project Settings → GUI → Theme → Custom Font에 지정한다 U2 [t=0:02:24]
2. `main.tres` Theme을 만들고 GUI → Theme → Custom에 지정한다 U1 [t=0:11:40]
3. Button 타입에 03 문서 3.3의 StyleBoxFlat 레시피(normal, hover)를 넣고, 팔레트에 맞게 색만 바꾼다 U2 [t=0:03:04]
4. focus는 Draw Center Off + 밝은 테두리로 U1 [t=0:06:06]
5. Panel(또는 PanelContainer) 타입에 같은 팔레트의 어두운 바탕 + 1~2px 테두리 StyleBoxFlat을 넣는다 ⚠ 영상 레시피의 연장
6. Label 타입에 `font_shadow_color`를 준다 U2 [t=0:11:45]
7. 위험 버튼용 Type Variation 하나를 만든다 U1 [t=0:12:41]
8. 메뉴가 열릴 때 `UIMotion.stagger_in(버튼들)`, 확인창은 `UIMotion.popup_in(창, 8, 0.18, 효과음)`

## Troubleshooting
- 9-slice 버튼 가장자리에 희미한 선 → 경계를 각 변에서 조금 안쪽으로 U1 [t=0:12:05]
- hover를 고쳤더니 normal도 바뀜 → StyleBox 링크를 끊는다(Make Unique) U1 [t=0:09:49]
- 클릭하면 기본 포커스 외곽선이 생김 → focus에 StyleBoxEmpty(마우스 전용 게임만) U2 [t=0:04:42]
- 짧은 설명에 스크롤바 → RichTextLabel Scroll Active Off U2 [t=0:11:38]
- 슬롯에 마우스를 올려도 반응 없음 → 자식이 이벤트를 막음, Mouse Filter = Pass U2 [t=0:12:40]
- 메뉴를 연타하면 상태가 꼬임 → 애니메이션 중 입력 무시 U2 [t=0:18:32]
- 한글 일부만 부드러운 다른 글꼴로 나옴 → 폰트에 없는 글자가 OS 폰트로 대체됨. Allow System Fallback Off + Fallbacks에 직접 지정(06 문서 6.2)
- 팝업이 떠 있는데 뒤 메뉴가 움직임 → `focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED`(4.5+)(07 문서 7.1)
- 아이템을 쓴 뒤 패드가 먹통 → 포커스된 행을 지웠다. 지우기 전에 이웃으로 포커스를 옮긴다(05 문서 5.3)
- 패드를 쥐었는데 키보드 아이콘이 깜빡임 → 마우스 이동이나 스틱 드리프트를 장치 전환으로 셈(07 문서 7.2)
- 에디터에서는 괜찮은데 실제 화면에서 위치가 어긋남 → 실제 전체 화면으로 확인 U5 [t=0:27:56]

## Source
- [U1] "How to Make Your Games UI Look 10x BETTER | Godot" — KobeDev — https://www.youtube.com/watch?v=5ek3e423sHw (15:00). 영어 원본 자막. 약 14분 유용 / 1분 건너뜀
- [U2] "How to Make Pretty UI with Theme Editor in Godot 4" — 16BitDev — https://www.youtube.com/watch?v=7RXm0-TSJMw (20:00). **내레이션 없음**(화면 값과 화면 캡션만). Godot 4.2.2. 약 19분 유용
- [U3] "UI Design Tips - Using Information Hierarchy And Visual Direction" — Tim Ruswick — https://www.youtube.com/watch?v=2o4yqh0b1KE (5:19). 영어 원본 자막. 화면 예시 없음(토킹헤드). 약 4.3분 유용
- [U4] "UI Polishing - Have you ever noticed Blizzard games do this?" — Jonas Tyroller — https://www.youtube.com/watch?v=h8TCvumB2Yk (6:53). 영어 원본 자막. 약 5.5분 유용. 엔진 구현 없음 → Godot 대응은 ⚠
- [U5] "The process of creating your game's UI (without AI)" — Christina Creates Games — https://www.youtube.com/watch?v=kDyA_VtrkrU (30:55). 영어 원본 자막. 화면은 Unity. 약 26분 유용 / 5분 건너뜀(인트로, 스폰서, 아웃트로)
- 글 자료(2026-12-10에 읽음, 05~07 문서와 `input_prompts.gd`의 근거). Godot 문서는 docs 사이트가 막혀 GitHub의 원본으로 읽었다.
  - [R1] Galmuri README — https://github.com/quiple/galmuri
  - [R2] Neo둥근모 README — https://github.com/neodgm/neodgm
  - [R3] Godot docs: Using Fonts, Keyboard/Controller Navigation and Focus, Using Containers — https://github.com/godotengine/godot-docs/blob/master/tutorials/ui/gui_using_fonts.rst , https://github.com/godotengine/godot-docs/blob/master/tutorials/ui/gui_navigation.rst , https://github.com/godotengine/godot-docs/blob/master/tutorials/ui/gui_containers.rst
  - [R4] Godot docs: Multiple resolutions — https://github.com/godotengine/godot-docs/blob/master/tutorials/rendering/multiple_resolutions.rst
  - [R5] Godot 클래스 문서: Control, ScrollContainer, Viewport, Input — https://github.com/godotengine/godot-docs/blob/master/classes/class_control.rst , https://github.com/godotengine/godot-docs/blob/master/classes/class_scrollcontainer.rst , https://github.com/godotengine/godot-docs/blob/master/classes/class_viewport.rst , https://github.com/godotengine/godot/blob/master/doc/classes/Input.xml , https://github.com/godotengine/godot/blob/master/doc/classes/Control.xml
  - [R6] Godot 클래스 문서: FontFile — https://github.com/godotengine/godot-docs/blob/master/classes/class_fontfile.rst
  - [R12] Godot docs: Upgrading to 4.4 / 4.5 / 4.6 — https://github.com/godotengine/godot-docs/blob/master/tutorials/migrating/upgrading_to_godot_4.6.rst (같은 폴더의 4.5, 4.4)
  - [R13] Godot Input Helper README, docs/Devices.md — https://github.com/nathanhoad/godot_input_helper
  - **검색 결과 요약만 본 것(원문 미열람)**: [R7] 옥토패스 트래블러 2 전투 가이드 https://vulkk.com/2023/02/24/how-combat-works-in-octopath-traveler-2-beginners-guide/ · [R8] 페르소나 5 시각 디자인 분석 https://mechanicsofmagic.com/2022/04/23/visual-design-of-games-persona-5/ , https://www.siliconera.com/what-makes-the-ui-and-menus-in-persona-games-so-good/ · [R9] 하시노 인터뷰 기사 https://www.gamesradar.com/games/jrpg/persona-director-and-jrpg-veteran-says-the-amazing-menus-in-metaphor-refantazio-were-really-annoying-to-make-just-as-persona-5s-were-impossible-to-read-at-first · [R10] Equipment Explained https://cliffordius.itch.io/equipment-explained · [R11] Godot 4.5 / 4.6 릴리스 페이지와 dev 스냅샷 https://godotengine.org/releases/4.5/ , https://godotengine.org/article/dev-snapshot-godot-4-6-dev-2/
- 2026-12-08 video-to-skill로 추출. 컨택트 시트 111장 전부 검토(U1 28, U2 34, U3 6, U4 9, U5 34)
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
