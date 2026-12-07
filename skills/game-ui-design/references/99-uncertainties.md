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
