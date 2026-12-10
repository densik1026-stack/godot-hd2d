# 99. 확인하지 못한 것

## 영상별
- [U1] 최종 font_color가 `9d9d9d`인지 `747487`인지, hover 글자색의 정확한 값을 화면에서 읽지 못했다 [t=0:11:08]. focus StyleBox의 Expand Margins 4px가 실제로 적용됐는지 불확실하다 [t=0:06:06]. pressed의 Texture Margins 값은 나오지 않았다 [t=0:10:40]. 벡터 UI 기준이라 픽셀아트의 Nearest 필터와 정수 스케일은 다루지 않는다.
- [U2] 내레이션이 없어 화면 값과 캡션만 썼다. 버튼 Shadow 색 hex와 Label 그림자 알파가 화면에 없다 [t=0:03:45] [t=0:11:57]. hover의 아래 테두리 2px는 [t=0:04:52] 프레임에서 확인했다. Godot 4.2.2 화면이라 4.7에서는 메뉴 위치가 다를 수 있다. pressed 상태는 영상에 없어 03 문서 3.3의 pressed 안은 추론이다.
- [U3] 화면 예시, 색, 폰트, 여백 수치가 전혀 없다(토킹헤드). "when they die" 자막은 "체력이 크게 깎일 때"로 해석했다 [t=0:02:04].
- [U4] 애니메이션 길이, 이징, 이동량 수치가 하나도 없다. 시연이 슬로모션이라 화면 시간으로 역산할 수 없다. "ten frames or so"는 화자의 추정이다 [t=0:05:55]. Godot 대응은 전부 추론이다.
- [U5] 자동 자막의 이름을 화면으로 고쳤다("Glow Spec" → Lospec, "Furbucci" → Febucci, "UI FX for wire" → UIFX for uGUI) [t=0:17:19] [t=0:29:38] [t=0:25:33]. 화면 도구는 Unity 에셋이라 Godot 대응(StyleBoxFlat, AudioStreamRandomizer)은 추론이다. 색각 이상 비율("12명 중 1명")은 화자도 확신하지 않았다 [t=0:16:55].

## 스킬에서 새로 쓴 것
- `scripts/ui_motion.gd`의 수치(시간차 0.04초, 길이 0.22초, 팝업 8px 등)는 U5의 0.15~0.5초 규칙 안에서 정한 추정값이다. Godot에서 실행해 보지 않았다.
- 한국어 픽셀 폰트, HD-2D JRPG 창 스타일 권고는 영상 밖 일반 지식이다.

## 2026-12-10 보강분 (05~07 문서, input_prompts.gd)
- **접근 못 한 사이트**: 이 환경에서는 github.com만 열렸다. docs.godotengine.org, godotengine.org, gameaccessibilityguidelines.com, learn.microsoft.com(Xbox 접근성 지침), gameuidatabase.com, siliconera, vulkk, 위키백과는 열지 못했다. Godot 문서는 GitHub의 godot-docs 원본(.rst, master 브랜치)으로 읽었다. master는 4.6 이후 개발판을 포함하므로 4.6 stable과 다를 수 있다.
- **옥토패스·페르소나 5 화면 구성**(05 문서 5.1): 검색 결과 요약만 봤고 원문도 게임 화면도 직접 확인하지 못했다. `?` 약점 칸, 약점 정보의 지속, 파티가 오른쪽이라는 배치는 기억에 의존한다.
- **인벤토리·장비·상점 패턴**(5.3~5.5): 읽을 수 있는 분석 글을 찾지 못해 장르 관행으로 썼다. 수량 선택의 상하 ±10 등은 게임마다 다르다.
- **글자 크기 수치**(06 문서 6.4): "콘솔 1080p 최소 28px 안팎"은 Xbox 접근성 지침에 대한 기억이며 원문 확인 실패. 검색 요약에는 2015년 발표의 "본문 32px, 자막 46px" 권고도 있었다. 스킬의 30px/36px 기준은 그 사이에서 정한 값이다.
- **Neo둥근모 16px, 한글 범위, Neo둥근모 Pro의 라이선스**: README에 없다. 사용 지침 페이지(neodgm.dalgona.dev)는 열지 못했다.
- **Galmuri의 한글 음절 수**: README 표는 "Hangul Syllables"라고만 하고 11,172자 전부인지 밝히지 않는다(Galmuri7만 4,358자 명시).
- **도입 버전**: `focus_behavior_recursive`, `mouse_behavior_recursive`, `FOCUS_ACCESSIBILITY`, `accessibility_*`, FoldableContainer가 4.5에서 들어왔다는 것은 기억이다(프로퍼티 존재는 master 클래스 문서로 확인). `pivot_offset_ratio`의 4.6은 검색 요약의 4.6 dev 스냅샷 목록 근거.
- **`JOY_BUTTON_A` = 아래 버튼**이라는 설명과 Kenney Input Prompts의 CC0는 기억이다.
- **integer Scale Mode + `content_scale_factor`가 정수가 아닐 때**의 반올림, 비활성(`disabled`) Button이 포커스를 받는지, 한글 타자 효과의 끊김이 글자 래스터화 때문인지는 확인하지 못했다. 실행해서 본다.
- **Autowrap**의 한국어 줄바꿈 동작, 격자 자동 이웃 추측, `ui_*` echo 반복은 문서로 확인하지 않은 경험칙이다.
- `scripts/input_prompts.gd`와 05·07 문서의 GDScript는 실행하지 않았다(Godot 없음). 대비율 식만 파이썬으로 검산했다.
