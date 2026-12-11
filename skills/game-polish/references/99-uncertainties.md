# 99. 확인하지 못한 것

## 영상별
- [P1] 자사 생성 도구(Ludo) 홍보가 섞여 있다. 도구 명령은 설명란 기준이다. 코드는 2D(CanvasTexture, PointLight2D)라 HD-2D 대응은 추론이다.
- [P2] 셰이더 코드가 하나도 나오지 않는다(원리만). 예시 게임 이름 일부(Chicory, Gris 등)는 자막 오인식을 추정으로 고쳤다.
- [P3] 토킹헤드라 시각 예시가 없다.
- [P4] 일부 단축키는 자막 발화 기준이다. 스프레이 값 32/19 같은 작은 글씨는 저해상도로 읽었다 [t=0:08:55].
- [P5] UE4 도구(PFV, Foliage Painter, 스플라인 블루프린트)는 원리만 옮겼다. 폴리지 밀도 20.0, 스케일 0.8~1.1 같은 값은 저해상도로 읽어 생략했다. 자막 오인식 몇 곳("control plus D", "hearts")이 있다.
- [P6] 이 스킬에서는 페이싱과 필의 3요소만 썼다. 나머지는 combat-impact, character-animation 스킬에 있다.

## 스킬에서 새로 쓴 것
- SKILL.md의 "0단계 정체성"과 HD-2D JRPG 구매자 기대는 영상 밖 추론이다.
- 02 문서 2.2의 GPUParticles3D 시작값 표는 추정값이다(영상에 수치 없음).
- `scripts/sprite_sway.gdshader`는 새로 쓴 것이고 실행하지 않았다. Y-빌보드 행렬은 StandardMaterial3D 생성 코드를 기억으로 옮겼다.
- 각 절의 "⚠ HD-2D 적용"은 2D/UE 원리를 Godot 3D로 옮긴 추론이다.

## 2026-12-10 보강분(05·06 문서, 03 문서 3.10, scripts/scene_transition.gd, scene_wipe.gdshader)
- 이 세션은 WebFetch가 모든 호스트에서 막혀(docs.godotengine.org 포함) **글 원문을 열지 못했다**. W1~W19는 WebSearch가 돌려준 요약·인용만 읽었다. 수치(칸당 20°, 9칸, 0.5초, 1.5초 상한 등)는 그 요약에 나온 것이고 원문 대조는 안 했다.
- `scene_transition.gd`, `scene_wipe.gdshader`는 실행하지 않았다(Godot 없음). 아이리스 마스크 식만 Python으로 확인(progress 0 = 전부 열림, 1 = 전부 덮임, 중심 이동 포함).
- 기억으로 쓴 Godot API(공식 문서 대조 못 함): `ResourceLoader.load_threaded_request/get_status/get`, `THREAD_LOAD_IN_PROGRESS`, `SceneTree.change_scene_to_packed`(새 씬이 프레임 끝에 들어옴), `SceneTree.create_timer(t, process_always)`, `Tween.set_pause_mode(TWEEN_PAUSE_PROCESS)`, `Control.PRESET_FULL_RECT`, `Image.convert(FORMAT_L8)`, `GeometryInstance3D.material_overlay`, `Camera3D.unproject_position`.
- canvas_item 셰이더에서 `COLOR.a *= …` 뒤에 노드 `modulate`가 곱해지는 순서는 4.x 동작을 기억으로 적었다.
- 05 문서 5.3의 상황별 전환 길이 표, 5.4의 스쿼시 수치, 06 문서의 색 수 기준과 "조명 받는 스프라이트는 색조 이동을 절반으로"는 추론이다.
- W5·W6은 itch.io 플레이어 댓글과 개인 프로젝트 이슈 티켓이라 근거가 약하다(여러 곳에서 같은 말이 나온 것만 채택).
- 슬린야드(Slynyrd) 원문, Lospec 글, ddrkirby "Shader-based Transitions", Smith·Worch 슬라이드 원문은 호스트가 막혀 못 읽었다. 열리면 06 문서 6.1 수치와 03 문서 3.10을 원문과 대조할 것.
- 인디 게임 폴리싱 사후 분석 글, 카메라 연출 글은 쓸 만한 자료를 찾지 못해 추가하지 않았다(카메라는 다른 스킬 링크만).
