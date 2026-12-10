# 5. 화면 전환과 상호작용 피드백

근거 표기: [W#]는 SKILL.md Source의 글 자료(검색 결과 요약으로만 읽음, 원문 미열람), ⚠는 이 스킬의 추론. 코드는 이 스킬에서 새로 썼고 **실행 검증 안 함**(Godot 없음).

## 5.1 전환 규칙
| 규칙 | 값 | 근거 |
|---|---|---|
| 전환 하나를 게임 전체가 공유(씬마다 복제 금지) | 오토로드 `CanvasLayer` + 전체 화면 `ColorRect` | W1 |
| 오버레이는 HUD·대화창 위 | `layer = 100` (godot-hd2d 12.3 층 표와 같음) | W1 |
| 씬 교체는 화면이 완전히 가려진 뒤 | 페이드아웃 `finished` → 교체 → 페이드인 | W1 |
| 길이 | 문·실내 0.2~0.3초씩, 지역 이동 0.5초씩, 1.5초를 넘기지 않음 | W1(0.5초), W2(상한 1.5초), godot-hd2d 12.7(0.3초) |
| 페이드아웃 곡선 | 천천히 시작해 검정으로 감속. 선형은 뚝 끊겨 보임 | W2 |
| 깜빡임(새 씬이 한 프레임 보였다가 가려짐) | 새 씬을 넣기 **전에** 덮개를 불투명으로 | W3 |
| 로딩은 페이드 뒤에 숨김 | `ResourceLoader.load_threaded_request()`를 페이드아웃과 동시에 시작 | W4 |

- 전환 중에는 입력을 막는다. `mouse_filter = STOP`은 마우스만 막으므로 트리를 일시정지한다(오버레이는 `PROCESS_MODE_ALWAYS`, 트윈은 `set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)`) ⚠
- 전환을 겹치지 않는다. 진행 중 두 번째 요청은 무시(`busy`) ⚠
- 새 씬은 `change_scene_to_packed()` 뒤 그 프레임 끝에 들어온다 → 1~2프레임 기다린 뒤 페이드인. 첫 프레임 셰이더 컴파일 끊김도 덮개 밑에서 끝난다 ⚠

## 5.2 쓰는 법 ([../scripts/scene_transition.gd](../scripts/scene_transition.gd))
1. Project Settings → Globals → Autoload에 `scene_transition.gd`를 이름 `Transition`으로 등록
2. 씬 이동: `Transition.change_scene("res://maps/inn.tscn")`
3. 같은 씬 안 이동(문, 계단, 시간 건너뛰기): `Transition.through(func(): player.global_position = door_exit)`
4. 끝날 때까지 기다리려면 `await Transition.change_scene(...)`. 가려진 순간에 할 일은 `Transition.covered` 시그널
5. 아이리스: `Transition.shader = preload("res://fx/scene_wipe.gdshader")`, 중심을 플레이어로:
   ```gdscript
   var uv := cam.unproject_position(player.global_position) / Vector2(get_viewport().get_visible_rect().size)
   Transition.rect.material.set_shader_parameter("center", uv)
   ```
- 음악·환경음 노드는 `process_mode = PROCESS_MODE_ALWAYS`로 두어야 전환 중 끊기지 않는다 ⚠

## 5.3 어떤 전환을 어디에 ⚠
전환 종류가 "무슨 일이 일어났나"를 말한다. 종류는 3개 이하로 고정한다.
| 상황 | 전환 | 길이(아웃/인) | 메모 |
|---|---|---|---|
| 문, 계단, 실내 출입 | 검은 페이드 | 0.2 / 0.3초 | 문 소리는 페이드아웃 시작에, 새 공간 환경음은 페이드인 시작에 |
| 지역 이동, 장 전환 | 검은 페이드 + 0.2~0.4초 정지 | 0.5 / 0.5초 | 정지 구간에 지명 표시 |
| 전투 진입 | 흰 플래시 80ms → 아이리스 또는 줌인 + 페이드 | 0.3~0.5 / 0.3초 | 필드와 다른 전환이어야 "전투다"가 읽힌다. 상세는 combat-impact 03 |
| 잠들기, 시간 경과 | 느린 검은 페이드 | 0.8 / 0.8초 | 유일하게 긴 전환 |
| 사망·게임오버 | 느린 페이드(색 빼기 포함) | 1.0초 / — | 입력 대기 |
- ❌ 자주 쓰는 문에 0.5초 넘는 전환: 열 번째부터 짜증이 된다. 빈도가 높을수록 짧게
- ❌ 페이드인 직후 바로 조작 불가 구간: 페이드인이 절반쯤 됐을 때 이미 움직일 수 있어야 반응이 빠르게 느껴진다 → `tree.paused` 복원을 페이드인 **전에** 한다(스크립트 기본)
- 전환 후 플레이어는 들어온 방향을 보고, 카메라는 이미 제자리여야 한다(스무딩 켠 카메라는 순간이동 직후 한 프레임 미끄러진다 → 덮개 밑에서 카메라 위치를 직접 대입)

## 5.4 상호작용 대상 피드백
| 규칙 | 근거 |
|---|---|
| 하이라이트는 **상호작용 거리 안에서만**. 멀리서 회색 → 가까이서 흰색처럼 두 단계로 바꾸면 헷갈린다 | W5 |
| 한 번에 **하나만**: 지금 버튼을 누르면 반응할 그 대상. 프롬프트·하이라이트·실행 대상이 같은 노드여야 한다 | W6 |
| 전부 강조하면 아무것도 안 띈다. 눈에 띄되 상시 켜 두지 않는다 | W5 |
| 조건부로 꺼지는 하이라이트는 이유를 보여 준다(쿨다운, 잠김) | W5 |
| 거부된 행동은 무반응 금지: 거부음 + 대상의 잠김 애니메이션 | W7 |
| 의문 하나에 시각 답 하나 + 소리 답 하나, 첫 답은 HUD가 아니라 **대상 근처**에 | W7 |
| 점검: 소리 끄고 한 번, 화면 일부를 가리고 한 번 | W7 |
| 공유 재질을 바꾸지 않는다(같은 재질의 다른 물체까지 켜짐) | W6 |

대상 고르기(가장 가까운 하나) ⚠:
```gdscript
# Player 밑 Area3D "Reach"(SphereShape3D 반지름 1.2~1.5). 대상은 "interactable" 그룹의 Area3D, set_focus(bool) 구현
var target: Node3D
func _physics_process(_d: float) -> void:
	var best: Node3D = null
	var best_d := INF
	for a in $Reach.get_overlapping_areas():
		var d := global_position.distance_squared_to(a.global_position)
		if a.is_in_group("interactable") and d < best_d:
			best_d = d
			best = a
	if best != target:
		if is_instance_valid(target):
			target.set_focus(false)
		target = best
		if target:
			target.set_focus(true)
```
HD-2D에서 `set_focus(true)`가 할 일 ⚠ (싼 것부터, 둘까지만):
1. 대상 위 `Label3D`/`Sprite3D` 프롬프트(버튼 아이콘), 0.15초 팝 + 위아래 2텍셀 보브. 월드 UI 규칙은 godot-hd2d 12.6
2. Sprite3D 소품: `modulate`를 1.15~1.25배 밝게(Sprite3D마다 따로라 공유 재질 문제 없음)
3. 텍셀 외곽선: pixel-outline의 `outline_sprite()` + `fixed_color`(팔레트 강조색). 건물 선보다 밝아야 한다
4. 3D 메시 소품: `material_overlay`에 약한 가산 재질(원 재질을 건드리지 않음)
- 상호작용 직후 반응: 대상이 6~8% 스쿼시 후 0.12초에 복귀 + 소리. 상자·레버·문은 상태가 **바뀐 채로 남아야** 한다(열린 상자) — 02 문서 2.7의 월드 반응과 같은 원리

## 5.5 카메라 연출은 여기서 다루지 않는다
- 리그·따라가기: godot-hd2d 01 문서 1.4~1.6, 룩어헤드·프레이밍·흔들림 원칙: bettermakegame `feedback-flow-techniques.md` Camera 절, 전투 카메라: combat-impact
- 폴리시 관점에서 볼 것 하나 ⚠: 대표 순간(SKILL.md 0단계)에 들어설 때만 카메라가 움직인다(0.6~1.0초 줌아웃으로 전경 공개 후 복귀). 평소 카메라는 가만히 있어야 그 순간이 산다
