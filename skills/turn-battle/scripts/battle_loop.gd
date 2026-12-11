extends Node
## 라운드제(옥토패스형) 턴 전투의 규칙 루프. 화면·연출·메뉴는 모른다: 시그널로 알리고 Callable로 묻는다.
## combat-math 의 battle_systems.gd, crit_roll.gd 와 같은 폴더에 둔다(예: res://combat/).
##
##   var battle := preload("res://combat/battle_loop.gd").new()
##   add_child(battle)
##   battle.choose = func(actor: Dictionary, b: Node) -> Dictionary: ...   # await 가능(플레이어 메뉴)
##   battle.present = func(result: Dictionary) -> void: ...                # await 가능(공격 모션·히트스톱)
##   battle.start(actors, seed)
##
## actor: {id:int, name, team:"party"|"enemy", hp, max_hp, atk, armor, speed, crit_chance,
##         weaknesses:Array[StringName], max_shield:int(0 = 실드 없음)}
## action: {target:int(id), mult:float(1.0), element:StringName(&""), hits:int(1)}

const Battle = preload("battle_systems.gd")
const CritRoll = preload("crit_roll.gd")

signal round_started(round_no: int, order: Array)   ## order = 이번 라운드에 행동할 id (빠른 순)
signal turn_started(actor: Dictionary)
signal action_resolved(result: Dictionary)          ## {actor, target, damage, crit, weak, broke, killed}
signal battle_ended(victory: bool)

var rng := RandomNumberGenerator.new()
var actors: Array = []
var choose: Callable     ## func(actor, battle) -> action. 필수
var present: Callable    ## func(result). 선택. 루프가 끝날 때까지 기다리므로 연출이 겹치지 않는다
var round_no := 0
var running := false


func start(p_actors: Array, battle_seed: int) -> void:
	assert(choose.is_valid(), "battle.choose 를 먼저 넣는다")
	rng.seed = battle_seed   # 시드 하나로 전투 전체가 재현된다(버그 리포트·리플레이)
	actors = p_actors
	for a in actors:
		a["shield"] = Battle.new_shield(int(a.get("max_shield", 0)))
		a["broken_round"] = 0
	round_no = 0
	running = true
	while running:
		await _round()


func stop() -> void:
	running = false


func actor(id: int) -> Dictionary:
	for a in actors:
		if a["id"] == id:
			return a
	return {}


func alive(team: String) -> Array:
	return actors.filter(func(a: Dictionary) -> bool: return a["team"] == team and a["hp"] > 0)


func can_act(a: Dictionary) -> bool:
	return a["hp"] > 0 and not a["shield"]["broken"]


func _round() -> void:
	round_no += 1
	var recovered: Array = []
	for a in actors:   # 브레이크된 라운드의 남은 턴 + 다음 라운드 전체를 잃고, 그다음 라운드에 복귀
		if a["shield"]["broken"] and round_no > int(a["broken_round"]) + 1:
			Battle.recover_shield(a["shield"])
			if a["hp"] > 0:
				recovered.append(a["id"])
	# 복귀한 액터는 그 라운드 맨 앞에서 행동한다. 속도순 그대로면 빠른 쪽이 행동 전에 다시 깨서 영구 브레이크가 된다
	var order: Array = recovered + Battle.round_order(
		actors.filter(func(a: Dictionary) -> bool: return can_act(a) and not a["id"] in recovered), rng)
	round_started.emit(round_no, order)
	for id in order:
		var a := actor(id)
		if not can_act(a):   # 이번 라운드 중에 죽었거나 브레이크됐다
			continue
		turn_started.emit(a)
		var act: Dictionary = await choose.call(a, self)
		if not running:      # 메뉴를 기다리는 사이 stop() (도주·씬 종료)
			return
		var res := resolve(a, act)
		action_resolved.emit(res)
		if present.is_valid():
			await present.call(res)
		for team in ["enemy", "party"]:
			if alive(team).is_empty():
				running = false
				battle_ended.emit(team == "enemy")
				return


## 규칙만 계산한다. 숫자 공식은 전부 combat-math 에 있다.
func resolve(a: Dictionary, act: Dictionary) -> Dictionary:
	var t := actor(int(act["target"]))
	var hits := int(act.get("hits", 1))
	var weak: bool = act.get("element", &"") in t.get("weaknesses", [])
	var was_broken: bool = t["shield"]["broken"]
	var total := 0
	var crit := false
	for i in hits:
		var r: Dictionary = CritRoll.resolve({
			"base": a["atk"], "skill_mult": act.get("mult", 1.0),
			"crit_chance": a.get("crit_chance", 0.0), "armor": t.get("armor", 0.0),
			"resist": Battle.affinity_as_resist(Battle.affinity_mult(weak, was_broken)),
		}, rng)
		total += int(r["damage"])
		crit = crit or bool(r["crit"])
	var broke := int(t["shield"]["max_shield"]) > 0 and Battle.hit_shield(t["shield"], weak, hits)
	if broke:
		t["broken_round"] = round_no
	t["hp"] = maxi(0, int(t["hp"]) - total)
	return {"actor": a, "target": t, "damage": total, "crit": crit, "weak": weak, "broke": broke, "killed": t["hp"] == 0}
