# 3. Godot 테마로 구현하기

출처: [U1] KobeDev(Godot 4.7, Kenney 벡터 UI), [U2] 16BitDev(Godot 4.2.2, 픽셀아트 UI, 내레이션 없음 → 화면 값만).
핵심: 노드마다 Theme Overrides를 달지 않는다. **Theme 하나**에 정의하고 상속시킨다 U1 [t=0:01:02] [t=0:02:19]

## 3.1 테마 우선순위와 적용
- 컨트롤이 스타일을 고르는 순서: ① 노드의 Theme Overrides → ② 노드의 Theme → ③ 부모의 Theme(상속) → ④ 프로젝트 커스텀 테마 U1 [t=0:01:28] [t=0:02:30]
- Theme Overrides는 정말 한 곳만 다른 예외에만 쓴다 U1 [t=0:01:38]
- 만들기: FileSystem 우클릭 → Create New → Resource → **Theme** (`main.tres`). 하단 Theme 에디터에서 모든 컨트롤을 미리 본다 U1 [t=0:03:07] [t=0:03:23]
- 프로젝트 전체 적용: Project Settings → GUI → Theme → **Custom** = `res://main.tres` → Save & Restart U1 [t=0:11:40] [t=0:11:48]
- 프로젝트 기본 폰트: Project Settings(Advanced Settings On) → GUI → Theme → **Custom Font** U2 [t=0:02:24] [t=0:02:34]
- 쓰는 컨트롤(Button, Label, RichTextLabel, Panel, LineEdit)마다 테마 타입을 미리 만들어 두면 나중에 시간이 절약된다 U1 [t=0:12:17]

## 3.2 버튼 상태
- 늘 만드는 것: **normal, hover, pressed**, 패드나 키보드를 지원하면 **focus**. mirrored 같은 희귀 상태는 쓸 때만 U1 [t=0:05:36] [t=0:05:43]
- 상태 간 차이는 **작게, 한두 속성만**(그림자, 아래 테두리 두께). 같은 버튼이 눌리는 느낌이 난다 U2 [t=0:04:09] [t=0:04:14]
- StyleBox를 복사했으면 **링크를 끊는다**(Make Unique / Paste as Unique). 링크된 채면 하나를 고치면 다 바뀐다 U1 [t=0:09:49] [t=0:13:24]
- StyleBox는 `.tres` 파일로 저장해 두면 복제해서 상태별 변형을 만들기 쉽다 U2 [t=0:02:55] [t=0:03:54]
- focus 처리 두 가지:
  - 패드/키보드 게임: StyleBoxFlat, **Draw Center Off**, 테두리 4px 흰색(Expand Margins 4px) U1 [t=0:06:06]. Draw Center를 켜면 normal 텍스처를 덮는다 U1 [t=0:05:58]
  - 마우스 전용: **StyleBoxEmpty**로 기본 외곽선을 없앤다 U2 [t=0:04:42]. ⚠ 패드 게임에서는 포커스 표시가 사라지니 쓰지 않는다.

## 3.3 레시피 A: 값으로 만든 입체 픽셀 버튼 (StyleBoxFlat)
U2 [t=0:03:04]–[t=0:04:52], 화면값 그대로

| 속성 | normal | hover |
|---|---|---|
| BG Color | `#3a4466` | 같음 |
| Border Width | Bottom **4**만 (L/T/R 0) | Bottom **2** |
| Border Color | `#262b44` (같은 색조, 더 어둡게) | 같음 |
| Border Blend | On | 같음 |
| Corner Radius | 4 (네 모서리) | 같음 |
| Content Margins | L 4, T 2, R 4, B -1 | 같음 |
| Shadow Size | 2 (반투명) | **0** |
| font_size | 8 (8px 픽셀 폰트) | — |

- 원리: 아래쪽만 두꺼운 어두운 띠가 버튼의 옆면처럼 읽혀 "올라와 있는" 버튼이 된다. hover에서 그 두께를 줄이면 눌리는 느낌이 난다 U2 [t=0:03:25]
- ⚠ pressed 상태는 영상에 없다. Bottom 0 + Content Margin Top을 +2 해서 글자가 내려가게 하는 것이 자연스러운 연장이다(추론).

## 3.4 레시피 B: 이미지 버튼과 패널 (9-slice)
1. normal 슬롯에 **StyleBoxTexture**, 한 장짜리 장식 패널이면 **NinePatchRect** U1 [t=0:06:35] U2 [t=0:00:54]
2. Edit Region: **점선(Patch/Texture Margin)은 테두리 안쪽, 실선(Region)은 바깥**. 모서리는 고정되고 가운데만 늘어난다 U1 [t=0:07:13] U2 [t=0:01:16]
3. 그림자나 두께가 있는 쪽은 더 크게 잡는다. 예: Texture Margins L6, T6, R6, **B10** U1 [t=0:07:47]
4. **Axis Stretch**: 단색이면 Stretch, 패턴이나 장식(리벳)이 있으면 **Tile** 또는 **Tile Fit**(끝이 맞게) U1 [t=0:08:28] [t=0:09:25] U2 [t=0:01:32] [t=0:01:40]
   - 한 축으로만 반복되는 텍스처(세로 그라디언트)는 그 축만 Stretch U1 [t=0:10:23]
5. hover와 pressed는 같은 프레임에 텍스처만 바꾼다(그라디언트 버전, 그림자 없는 평평한 버전) U1 [t=0:10:08] [t=0:10:32]
6. 크게 키웠을 때 가장자리에 희미한 선이 보이면 9-slice 경계를 각 변에서 조금 안쪽으로 다시 잡는다(이웃 픽셀 샘플링 때문) U1 [t=0:11:56] [t=0:12:05]
7. 패널은 **Center 앵커** 등으로 화면 크기에 맞게 고정한다 U2 [t=0:06:25]
- ❌ 9-slice 없이 텍스처를 그대로 늘리기. 늘어진 모서리가 "아마추어 티"의 핵심 원인이다 U1 [t=0:06:54] [t=0:14:13]
- ⚠ 픽셀아트 텍스처는 Texture Filter = Nearest(godot-hd2d 스킬 12 문서 12.1). U1은 벡터 UI라 다루지 않았다.

## 3.5 변형: Type Variation
U1 [t=0:12:41]–[t=0:13:57]
1. Theme 에디터 `+` → 이름 `RedButton` → Add Type
2. 렌치 탭 → Base Type = `Button`. 폰트와 크기는 Button에서 물려받고 바꿀 것만 덮어쓴다.
3. Button 스타일을 복사 → RedButton에 **Paste as Unique** → 텍스처나 색만 교체
4. 버튼 인스펙터 → Theme → **Theme Type Variation** = `RedButton`
5. 빨간 바탕에는 글자색을 흰색으로 덮어써 대비를 맞춘다.
- 쓰임: 위험(종료, 삭제), 긍정(확인), 제목 라벨(`TitleLabel`), 작은 설명(`HintLabel`).

## 3.6 글자 가독성
- Label과 RichTextLabel 타입에 `font_shadow_color`를 준다. 예: `#0000008e` → 밝은 패널 위에서도 픽셀 글자 윤곽이 산다 U2 [t=0:11:45] [t=0:12:28]
- 상태별 글자색: font_color, font_hover_color, font_pressed_color 3종 U1 [t=0:11:16]
- 짧은 설명 RichTextLabel은 **Scroll Active Off**. 켜 두면 스크롤바가 보인다 U2 [t=0:11:38]
- 큰 캐릭터 그림 TextureRect는 Stretch Mode = **Keep Aspect Centered** U2 [t=0:14:13]

## 3.7 데이터와 연결 (인벤토리, 파티)
U2 [t=0:05:31]–[t=0:14:13]
- 아이템과 캐릭터는 `Resource` 스크립트(`class_name Item`, `@export var title/icon/description`)로 만들고 `.tres`로 저장한다.
- 슬롯은 별도 씬(PanelContainer + TextureRect 2개)으로 만들고 GridContainer(Columns 4)에 인스턴스한다.
- 슬롯의 `mouse_entered`에서 `owner.set_description(item)`으로 설명 패널을 갱신한다. 빈 슬롯은 `if item != null`.
- 자식이 이벤트를 가로채면 슬롯의 Mouse Filter = **Pass** U2 [t=0:12:40]
- ⚠ 패드 게임이면 `mouse_entered`만으로는 부족하다. `focus_entered`에도 같은 함수를 연결한다(godot-hd2d 스킬 12 문서 12.5).
