---
name: turn-battle
description: Godot 4에서 턴제 JRPG 전투의 뼈대를 만든다 — 라운드제(옥토패스형) 전투 루프, 속도순 턴 순서, 약점·실드·브레이크, 행동 선택을 메뉴(플레이어)·AI(적)에 묻고 결과를 연출에 넘기는 구조, 승패 판정, 시드 하나로 전투 재현. 규칙(이 스킬)·수치(combat-math)·메뉴(game-ui-design)·연출(combat-impact)을 서로 모르게 나눈다. Use when 사용자가 "턴제 전투", "전투 시스템 만들어줘", "JRPG 배틀", "턴 순서", "브레이크 시스템 구현", "전투 루프", "battle system", "전투 상태 머신"을 말할 때.
---

# 턴제 전투 뼈대 (라운드제)

> Verification: 2026-12-10 Godot 4.7.2(headless)로 `scripts/test_battle_loop.gd` 실행 — 10개 체크 ALL PASS(같은 시드 재현, 승·패, 죽은 액터 무행동, 1라운드 브레이크 → 2라운드까지 행동 없음 → 3라운드 맨 앞 복귀, 약점 ×1.3·브레이크 ×2.0 피해값, 프레임을 기다리는 choose). 실제 메뉴·연출을 붙인 전투 씬으로는 돌려 보지 않았다. 영상 자료는 보지 못했다(Source 참고).

## 원칙: 네 층을 서로 모르게

| 층 | 어디 | 아는 것 |
|---|---|---|
| 규칙 | `scripts/battle_loop.gd` (이 스킬) | 누가 언제 행동하고, 맞으면 무슨 일이 생기는가 |
| 수치 | combat-math `battle_systems.gd`, `crit_roll.gd` | 피해·치명타·실드·순서 공식 |
| 입력 | `battle.choose` Callable | 플레이어 메뉴(game-ui-design 05 문서) 또는 적 AI |
| 연출 | `battle.present` Callable, 시그널 | 모션·히트스톱·숫자(combat-impact 03 문서) |

규칙 층은 노드 경로, 애니메이션 이름, 버튼을 모른다. 그래서 화면 없이 헤드리스로 전투 전체를 테스트할 수 있고, 연출을 바꿔도 결과가 안 바뀐다.

## 빠른 시작

1. `battle_loop.gd`, combat-math의 `battle_systems.gd`·`crit_roll.gd` 세 파일을 **한 폴더**(예: `res://combat/`)에 복사한다(`battle_loop.gd`가 같은 폴더에서 preload한다).
2. 전투 씬 스크립트:

```gdscript
var battle: Node = preload("res://combat/battle_loop.gd").new()

func _ready() -> void:
	add_child(battle)
	battle.choose = _choose
	battle.present = _present
	battle.battle_ended.connect(_on_end)
	battle.start([
		{"id": 1, "name": "오베릭", "team": "party", "hp": 300, "max_hp": 300, "atk": 40, "speed": 90.0, "crit_chance": 0.1},
		{"id": 2, "name": "슬라임", "team": "enemy", "hp": 200, "max_hp": 200, "atk": 15, "speed": 70.0,
			"weaknesses": [&"fire", &"sword"], "max_shield": 3},
	], randi())   # 이 시드를 저장하면 전투를 그대로 다시 돌릴 수 있다

func _choose(actor: Dictionary, b: Node) -> Dictionary:
	if actor["team"] == "enemy":
		return {"target": b.alive("party").pick_random()["id"]}   # 적 AI: 전역 난수 대신 b.rng 를 쓰면 재현된다
	return await command_menu.ask(actor)    # {target, mult, element, hits} 를 돌려줄 때까지 기다린다

func _present(r: Dictionary) -> void:
	await play_attack(r["actor"], r["target"])    # 타격 프레임에서 ImpactFX.hit(...) (character-animation 04)
	show_damage(r["target"], r["damage"], r["crit"], r["weak"])
	if r["broke"]:
		await play_break(r["target"])
```

`choose`와 `present`는 `await`해도 된다. 루프가 끝날 때까지 기다리므로 메뉴 입력 중이나 연출 중에 다음 턴이 시작되지 않는다.

## 규칙 (코드에 들어 있는 것)

- **라운드**: 라운드마다 행동 가능한 전원이 1회. 순서는 `speed × 난수(±10%)` 내림차순(`Battle.round_order`).
- **약점**: 행동의 `element`가 대상의 `weaknesses`에 있으면 피해 ×1.3, 실드를 `hits`만큼 깎는다.
- **브레이크**: 실드 0이 되면 그 라운드의 남은 턴과 **다음 라운드 전체**를 잃고, 브레이크 중 받는 피해 ×2.0(약점 배율을 덮어쓴다).
- **복귀**: 그다음 라운드에 실드를 채우고 **라운드 맨 앞**에서 행동한다. 속도순 그대로 두면 빠른 파티가 행동 전에 다시 깨서 적이 영원히 못 움직인다(테스트가 이 경우를 잡는다).
- **승패**: 행동 하나가 끝날 때마다 검사. 한쪽이 전멸하면 `battle_ended(victory)`.
- **난수**: `battle.rng` 하나만 쓴다. 전역 `randf()`·`pick_random()`을 규칙에 섞으면 같은 시드로 재현되지 않는다.

시그널: `round_started(round_no, order)`(턴 순서 바 갱신), `turn_started(actor)`(행동자 강조), `action_resolved(result)`(로그·HP 바), `battle_ended(victory)`.

## 늘릴 때

| 필요 | 방법 |
|---|---|
| 방어·아이템·도주 | `choose`가 돌려주는 action에 `type`을 넣고 `resolve()`에서 분기. 도주는 `battle.stop()` |
| 상태이상(독·수면) | actor에 `statuses` 배열, `_round()` 시작에서 틱. 확률은 `Battle.status_chance` (combat-math 05) |
| 부스트(BP) | actor에 `bp`, 라운드 시작 +1, action의 `hits`·`mult`에 반영 |
| 속도가 행동 횟수를 늘리게 | 라운드제 대신 CTB: `Battle.ctb_pick/ctb_delay/ctb_preview` (combat-math 04) |
| 다음 라운드 순서 미리보기 | 라운드 시작에 다음 라운드 순서까지 굴려 저장한다. 보여 준 순서를 다시 굴리지 않는다 |
| 전체 공격 | action의 `target`을 id 배열로 바꾸고 `resolve()`를 대상마다 호출 |

## 하지 말 것

- 규칙 안에서 `await get_tree().create_timer()`로 연출 시간을 기다리기. 기다림은 `present`가 한다.
- HP 바·데미지 숫자 노드가 `actor["hp"]`를 직접 깎기. 상태는 `resolve()`만 바꾼다.
- 버튼의 `pressed`에서 바로 피해 계산. 메뉴는 action 딕셔너리만 돌려준다.
- 브레이크 복귀를 일반 속도순에 넣기(위 "복귀").
- 턴마다 `rng.randomize()`. 시드는 전투 시작에 한 번.

## 스크립트

- [scripts/battle_loop.gd](scripts/battle_loop.gd) — 규칙 루프(약 110줄)
- [scripts/test_battle_loop.gd](scripts/test_battle_loop.gd) — 헤드리스 테스트. 세 파일을 한 폴더에 두고 `timeout 120 godot --headless --script <절대경로>/test_battle_loop.gd`

## Source

- 규칙과 코드는 이 스킬에서 직접 작성하고 Godot 4.7.2에서 테스트했다. 배율·브레이크 규칙의 출처는 combat-math `references/04-weakness-break-turn-order.md`의 Source 절(검색 요약 기반).
- 참고하려던 영상(미시청 — 클라우드에서 YouTube를 받지 못함, 제목만 확인): "JRPG Turn Based Combat Tutorial in Godot 4"(16BitDev, https://www.youtube.com/watch?v=HEexLmt7enc), "How Conditional Turn Based Combat Works? | Godot 4"(16BitDev, https://www.youtube.com/watch?v=Envh07viSOY), "How to create a Turn-based Combat System in Godot"(Jon Topielski, https://www.youtube.com/watch?v=ifXGvlAn0bY). 영상을 보게 되면 이 스킬과 대조해 보강한다.
