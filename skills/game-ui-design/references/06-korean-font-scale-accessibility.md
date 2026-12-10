# 6. 한글 픽셀 폰트, UI 크기, 접근성

출처: Galmuri와 Neo둥근모 저장소 README [R1][R2], Godot 문서 원본(Using Fonts, Multiple resolutions, FontFile 클래스) [R3][R4][R6]. 실행 검증은 하지 않았다.
픽셀 폰트 Import 기본값(Antialiasing Disabled, Hinting None, Nearest 필터)과 stretch 설정은 godot-hd2d 12 문서 12.1에 있다. 여기서는 그 문서에 없는 것만 적는다.

## 6.1 한글 픽셀 폰트 고르기

| 폰트 | 설계 크기(`font_size`) | 한글 범위 | 라이선스 | 쓰임 |
|---|---|---|---|---|
| Galmuri11 | **12** | 한글 음절 + 한자 | OFL 1.1 | 대화, 본문(기본 추천) |
| Galmuri11 Bold | 12 | 한글 음절(한자 없음) | OFL 1.1 | 이름표, 강조 |
| Galmuri11 Condensed | 12 | 한글 음절 | OFL 1.1 | 폭이 좁은 목록 |
| Galmuri9 | **10** | 한글 음절 + 한자 | OFL 1.1 | 수치, 작은 라벨 |
| Galmuri7 | **8** | 한글 **4,358자만** | OFL 1.1 | 영문/숫자 전용으로만 |
| Galmuri14 | **15** | 한글 음절 + 한자 | OFL 1.1 | 제목 |
| Neo둥근모 | 16 ⚠ | README에 범위 없음 | OFL 1.1 | 90년대 PC 느낌의 제목, 대화 |
| Neo둥근모 Pro | 16 ⚠ | 〃 | OFL 1.1 ⚠ | 가변폭 본문 |

- **이름의 숫자가 크기가 아니다.** Galmuri11은 12px, Galmuri9는 10px, Galmuri7은 8px, Galmuri14는 15px이다 [R1]. `font_size`에는 px 값(또는 그 정수배)을 넣는다.
- Galmuri7로 한국어 문장을 쓰지 않는다. 없는 글자가 다른 폰트로 대체되어 섞여 보인다 [R1]
- Neo둥근모의 16px는 README에 없다(원본 둥근모꼴이 16×16 비트맵이라는 일반 지식, 99 문서). 프로젝트에 넣은 뒤 16과 12로 찍어 보고 획이 고른 쪽을 쓴다.
- OFL 1.1: 게임에 넣어 상용 배포할 수 있다. 폰트 파일만 따로 파는 것은 금지다 [R1][R2]. 크레딧 화면에 폰트 이름과 저작권자를 적고 라이선스 파일을 함께 둔다.
- 한 게임에 폰트는 2종까지: 본문(Galmuri11) + 수치나 작은 라벨(Galmuri9). 제목만 다른 폰트를 하나 더 쓸 수 있다.

### 기준 해상도별 실제 크기
`canvas_items` + integer 스케일일 때 화면에 찍히는 크기 = 설계 px × 배율.

| 기준 해상도 | 1080p 배율 | 8px | 10px | 12px | 16px |
|---|---|---|---|---|---|
| 640×360 | ×3 | 24 | 30 | 36 | 48 |
| 480×270 | ×4 | 32 | 40 | 48 | 64 |

- 640×360에서는 **본문 12px, 최소 10px**. 8px는 한글 획이 뭉개지고 1080p에서 24px라 TV 거리에서 작다(6.4).
- 480×270에서는 본문 10px, 대화 12px. 12px 한글은 한 줄에 약 30자가 한계다.
- 대화창 폭은 12px 폰트 기준 한 줄 24~28자, 최대 3줄로 잡는다 ⚠

## 6.2 Godot에서 한글 폰트 설정 (12.1에 없는 것)
1. **Allow System Fallback = Off** (Import 독). 기본값은 켜짐이고, 폰트에 없는 글자가 OS 폰트(부드러운 고딕)로 조용히 대체된다 [R6]. 끄면 빠진 글자가 빈칸으로 드러나 테스트에서 잡힌다.
2. 빠진 글자를 메울 폰트는 직접 지정한다: Advanced Import Settings → **Fallbacks** → Add Element [R3]. 예: Galmuri11 Bold(한자 없음)의 Fallback에 Galmuri11.
3. **글자 미리 굽기**: Advanced Import Settings → **Pre-render Configurations** → `+` → 크기 12 → **Glyphs from the Translations** → "Shape All Strings in the Translations and Add Glyphs" [R3]. 번역 파일을 크게 고치면 다시 누른다. 번역 파일이 없으면 **Glyphs from the Text**에 대사 전체를 붙여 넣는다.
   - 이유: 한글은 글자 수가 많아 처음 나오는 글자를 그릴 때마다 래스터화가 일어난다. 타자 효과 중에 끊기면 이것부터 의심한다 ⚠
4. **Subpixel Positioning = Disabled** [R3]. `keep_rounding_remainders`(기본 true)는 서브픽셀이 꺼져 있을 때만 동작하며 글자 위치를 픽셀에 맞춘다 [R6]. 건드리지 않는다.
5. Label3D나 축소된 Control에 쓸 때만 Generate Mipmaps를 켠다 [R3]. 2D UI에서는 끈다.
6. 굵게, 기울임이 필요하면 `FontVariation`의 Embolden(0.5~1.2), Transform `yx`(0.2~0.4) [R3]. ❌ 픽셀 폰트에는 쓰지 않는다. 획이 깨진다. Bold 폰트 파일을 따로 쓴다.
7. 프로젝트 설정의 GUI → Theme → Default Font Antialiasing 등은 **엔진 내장 기본 폰트에만** 적용된다 [R3]. 가져온 폰트는 Import 독에서 설정해야 한다.
8. 외곽선: 픽셀 폰트는 Label의 `outline_size`를 1~2(기준 해상도 px)로, MSDF는 끈다. 틀어지면 그림자(`font_shadow_color`, offset 1,1)로 바꾼다 ⚠
9. 줄바꿈: Label의 Autowrap Mode = Word(Smart)면 한국어는 띄어쓰기 단위로 넘어간다. 좁은 칸에서 긴 어절이 통째로 넘어가 빈 공간이 크면 Arbitrary로 바꾼다 ⚠

## 6.3 UI 크기 옵션과 화면비
- 런타임 배율: `get_tree().root.content_scale_factor` (프로젝트 설정의 Stretch Scale과 같은 값) [R4]. 옵션 메뉴의 "UI 크기"는 이 값을 바꾼다.
  ```gdscript
  # ⚠ 실행 안 함. 기준 640×360, integer 스케일
  func set_ui_scale(step: int) -> void:          # step: 0 = 기본, 1 = 크게
      get_tree().root.content_scale_factor = 1.0 + step
  ```
  - 배율을 올리면 기준 해상도가 사실상 줄어든다(2.0이면 320×180에 그리는 셈). **모든 화면이 가장 큰 배율에서 넘치지 않는지** 확인하고, 안 되면 그 단계를 옵션에서 뺀다.
  - 픽셀 UI에는 정수만 준다. 1.5 같은 값이 integer Scale Mode에서 어떻게 반올림되는지는 확인하지 못했다(99 문서).
- 화면비: Aspect = `expand`면 21:9에서 화면이 가로로 넓어진다 [R4]. HUD는 **모서리 앵커**로 붙이고, 가운데 메뉴는 Center 앵커 + 고정 폭으로 둔다. Full Rect에 퍼지게 만들면 울트라와이드에서 양끝으로 찢어진다.
- 전체 화면은 Exclusive Fullscreen. 일반 Fullscreen은 1px 띠가 남아 integer 배율이 한 단계 작게 잡힐 수 있다 [R4]
- `GUI → Theme → Default Theme Scale`은 시작할 때 한 번만 읽혀 런타임에 못 바꾼다 [R4]. 옵션용으로 쓰지 않는다.
- 창 모드 최소 크기: `get_window().min_size = Vector2i(640, 360)` [R4]
- 3D 뷰포트만 해상도를 낮추고 UI는 그대로 두려면 `canvas_items` 모드를 유지한다(`viewport` 모드는 UI까지 저해상도가 된다) [R4]

## 6.4 접근성 체크리스트
수치는 WCAG 대비 공식과 01 문서 1.1의 대비율(작은 글자 4.5:1, 큰 글자 3:1)을 쓴다. 게임 접근성 가이드라인 원문은 이 환경에서 열지 못했다(99 문서).

**글자**
- [ ] 1080p에서 본문 글자가 실제 30px 이상(640×360 기준 10px 폰트). 대화는 36px(12px 폰트) ⚠ 콘솔 지침에서 자주 인용되는 최소치(28px 안팎)에 여유를 둔 값
- [ ] 글자와 바탕의 대비 4.5:1 이상. 아래 함수로 팔레트를 검사한다.
- [ ] 3D 월드 위 글자는 바탕 패널을 깐다. 대화창 바탕 알파는 0.8 이상(그림자만으로는 밝은 배경에서 대비가 안 나온다).
- [ ] 글자 속도 옵션(즉시 포함), 자동 넘김은 기본 꺼짐.

```gdscript
# WCAG 대비율. 식은 파이썬으로 검산함: 흰색/검정 = 21.0, 흰색/#3a4466 = 9.55
static func _lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

static func contrast(a: Color, b: Color) -> float:
    var la := 0.2126 * _lin(a.r) + 0.7152 * _lin(a.g) + 0.0722 * _lin(a.b)
    var lb := 0.2126 * _lin(b.r) + 0.7152 * _lin(b.g) + 0.0722 * _lin(b.b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)
```
- 03 문서 3.3 레시피의 바탕 `#3a4466` 위 글자: 흰색 9.55(통과), `#9d9d9d` **3.52(본문 불합격)**. 흐린 회색 글자는 비활성 표시에만 쓴다.

**색**
- [ ] 상태(독, 버프), 속성, 레어리티, 상승/하락은 색 + 아이콘/기호/글자. 속성 아이콘은 **윤곽 모양이 서로 달라야** 한다(불은 뾰족, 얼음은 육각, 번개는 지그재그).
- [ ] 화면을 흑백으로 바꿔도 구분되는지 본다. 확인용 필터(최상위 CanvasLayer의 ColorRect에 붙인다):
  ```glsl
  shader_type canvas_item;
  uniform sampler2D screen : hint_screen_texture, filter_nearest;
  void fragment() {
      vec3 c = texture(screen, SCREEN_UV).rgb;
      COLOR = vec4(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), 1.0);
  }
  ```
- [ ] 적록 조합(회복 초록 vs 피해 빨강)만으로 뜻을 나누지 않는다. `+120` / `-120` 부호와 위치(위로 뜸 / 아래로 튐)를 같이 쓴다.

**조작**
- [ ] 패드만으로, 키보드만으로 모든 메뉴를 쓸 수 있다(07 문서 7.1).
- [ ] 키/버튼 재설정. 확인과 취소를 바꿀 수 있다(07 문서 7.2의 닌텐도 배치).
- [ ] 연타, 길게 누르기를 요구하는 UI는 토글 대안을 둔다(대사 빨리 넘기기 = 누르고 있기 또는 토글).
- [ ] 시간 제한이 있는 선택지는 없거나 끌 수 있다.

**움직임과 소리**
- [ ] 화면 흔들림, 플래시 끄기/줄이기 옵션(combat-impact 스킬의 강도 값에 곱한다).
- [ ] 소리로만 알리는 것이 없다(턴 시작, 약점 적중은 화면 표시도 함께).
- [ ] 음량: 전체 / 음악 / 효과음 / 목소리 분리.

**스크린 리더 (Godot 4.5+)**
- Control에 `accessibility_name`, `accessibility_description` 프로퍼티가 있다 [R5]. 아이콘만 있는 버튼에는 `accessibility_name`을 채운다.
- `FOCUS_ACCESSIBILITY` 포커스 모드: 스크린 리더가 켜져 있을 때만 포커스를 받는다(읽어 줘야 하는 Label용) [R5]
- 4.5에서 데스크톱 스크린 리더 지원(AccessKit)이 들어왔다 [R11, 검색 요약]. 실험적 범위와 플랫폼은 확인하지 못했다.
