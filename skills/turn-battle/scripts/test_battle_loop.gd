extends SceneTree
## 자체 테스트. battle_loop.gd, battle_systems.gd, crit_roll.gd 를 한 폴더에 두고:
##   timeout 120 godot --headless --script <이 파일의 절대 경로>
## 전부 통과하면 exit 0.

const Loop = preload("battle_loop.gd")
var _fail := 0


func _check(name: String, ok: bool, detail := "") -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		_fail += 1


func _party(hp := 100) -> Dictionary:
	return {"id": 1, "name": "hero", "team": "party", "hp": hp, "max_hp": hp, "atk": 20, "speed": 120.0}


func _enemy(hp := 60, shield := 0) -> Dictionary:
	return {"id": 2, "name": "slime", "team": "enemy", "hp": hp, "max_hp": hp, "atk": 5, "speed": 80.0,
		"weaknesses": [&"fire"], "max_shield": shield}


## 전투를 끝까지 돌리고 "라운드:행동자>대상 피해" 로그를 돌려준다.
func _run(actors: Array, battle_seed: int, element := &"", hits := 1, max_rounds := 50) -> Dictionary:
	var b: Node = Loop.new()
	var log: Array = []
	var out := {"log": log, "victory": null, "broke_round": 0, "enemy_turns": []}
	b.choose = func(a: Dictionary, bb: Node) -> Dictionary:
		if a["team"] == "enemy":
			out["enemy_turns"].append(bb.round_no)
			return {"target": 1}
		return {"target": 2, "element": element, "hits": hits}
	b.action_resolved.connect(func(r: Dictionary) -> void:
		log.append("%d:%d>%d %d" % [b.round_no, r["actor"]["id"], r["target"]["id"], r["damage"]])
		if r["broke"] and out["broke_round"] == 0:
			out["broke_round"] = b.round_no)
	b.battle_ended.connect(func(v: bool) -> void: out["victory"] = v)
	b.round_started.connect(func(n: int, _o: Array) -> void:
		if n > max_rounds:
			b.stop())
	b.start(actors, battle_seed)   # choose/present 가 동기라서 여기서 끝까지 돈다
	b.free()
	return out


func _init() -> void:
	var a := _run([_party(), _enemy()], 7)
	var b := _run([_party(), _enemy()], 7)
	_check("same seed, same battle", a["log"] == b["log"] and a["log"].size() > 0, "%d actions" % a["log"].size())
	_check("party wins", a["victory"] == true, str(a["log"]))
	_check("dead enemy never acts after death", a["log"][-1].contains(">2"), a["log"][-1])

	var lose := _run([_party(1), _enemy(100000)], 3)
	_check("party can lose", lose["victory"] == false, str(lose["log"]))

	# 실드 2, 약점 2타 -> 1라운드에 브레이크. 적은 1라운드 남은 턴과 2라운드를 잃고 3라운드에 복귀
	var br := _run([_party(100000), _enemy(100000, 2)], 5, &"fire", 2, 4)
	_check("break on round 1", br["broke_round"] == 1, str(br["broke_round"]))
	_check("broken enemy skips rounds 1-2", not (1 in br["enemy_turns"]) and not (2 in br["enemy_turns"]), str(br["enemy_turns"]))
	_check("enemy back on round 3", 3 in br["enemy_turns"], str(br["enemy_turns"]))
	var dmg: Array = br["log"].filter(func(l: String) -> bool: return l.contains(">2")).map(
		func(l: String) -> int: return int(l.get_slice(" ", 1)))
	# 2타: 약점 20*1.3=26 x2=52, 브레이크 중 20*2.0=40 x2=80 (armor 0, crit 0)
	_check("weak x1.3 then break x2.0", dmg[0] == 52 and dmg[1] == 80, str(dmg))
	_check("recovered enemy acts before being re-broken", br["log"][2] == "3:2>1 5", str(br["log"]))

	# 플레이어 메뉴처럼 choose 가 프레임을 기다려도 순서가 유지된다
	var loop: Node = Loop.new()
	var seen: Array = []
	loop.choose = func(act: Dictionary, _b: Node) -> Dictionary:
		await process_frame
		seen.append(act["id"])
		return {"target": 2 if act["team"] == "party" else 1}
	var done := [false]
	loop.battle_ended.connect(func(_v: bool) -> void: done[0] = true)
	loop.start([_party(), _enemy()], 7)
	var frames := 0
	while not done[0] and frames < 200:
		await process_frame
		frames += 1
	_check("async choose finishes", done[0] and seen[0] == 1, "frames=%d seen=%s" % [frames, seen.slice(0, 4)])
	loop.free()

	print("RESULT: %s" % ("ALL PASS" if _fail == 0 else "%d FAILED" % _fail))
	quit(1 if _fail else 0)
