extends SceneTree
## 헤드리스 자체 테스트.
## timeout 120 godot --headless --script <이 파일의 절대 경로>
## 전부 통과하면 exit 0, 하나라도 실패하면 exit 1.

const Battle = preload("battle_systems.gd")
const CritRoll = preload("crit_roll.gd")

var _fail := 0


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		_fail += 1


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _actors() -> Array:
	return [
		{"id": 1, "speed": 200.0, "counter": Battle.ctb_delay(200.0)},
		{"id": 2, "speed": 100.0, "counter": Battle.ctb_delay(100.0)},
	]


func _init() -> void:
	# 1) 상성 배율: 브레이크가 약점을 덮어쓴다. CritRoll.resolve의 resist로 연결
	var m_weak := Battle.affinity_mult(true, false)
	var m_break := Battle.affinity_mult(true, true)
	var d_weak: Dictionary = CritRoll.resolve({"base": 100.0, "resist": Battle.affinity_as_resist(m_weak)}, _rng(1), null)
	var d_break: Dictionary = CritRoll.resolve({"base": 100.0, "resist": Battle.affinity_as_resist(m_break)}, _rng(1), null)
	_check("affinity mult -> resolve",
		is_equal_approx(Battle.affinity_mult(false, false), 1.0) and is_equal_approx(m_weak, 1.3)
			and is_equal_approx(m_break, 2.0) and int(d_weak["damage"]) == 130 and int(d_break["damage"]) == 200,
		"weak=%d break=%d" % [d_weak["damage"], d_break["damage"]])

	# 2) 실드: 비약점은 안 깎임, 0에서 브레이크, 브레이크 중 추가 히트 무시, 회복 시 +bonus
	var sh := Battle.new_shield(3)
	var a := Battle.hit_shield(sh, false)
	var b := Battle.hit_shield(sh, true, 2)
	var c := Battle.hit_shield(sh, true)
	var d := Battle.hit_shield(sh, true)
	Battle.recover_shield(sh, 1)
	_check("shield break / recover",
		not a and not b and c and not d and int(sh["shield"]) == 4 and not sh["broken"],
		"state=%s" % sh)

	# 3) CTB: 속도 2배 = 턴 2배, 미리보기는 원본을 안 바꾸고 결정적
	var actors := _actors()
	var before := str(actors)
	var order := Battle.ctb_preview(actors, 300)
	var fast := order.count(1)
	_check("ctb speed 2x -> turns 2x", fast >= 198 and fast <= 202, "fast=%d slow=%d" % [fast, 300 - fast])
	_check("ctb preview pure + deterministic",
		str(actors) == before and order == Battle.ctb_preview(_actors(), 300),
		"first=%s" % str(order.slice(0, 6)))
	_check("ctb quantization documented", Battle.ctb_delay(200.0, 3.0, 1.0, 100.0) == 2
		and Battle.ctb_delay(100.0, 3.0, 1.0, 100.0) == 3 and Battle.ctb_delay(100.0, 3.0, 0.5) == 15,
		"scale 100: 2 vs 3 ticks")

	# 4) 라운드제: 같은 시드 = 같은 순서, 속도 120이 100보다 대부분 먼저(jitter 0.1 -> 이론 99.6%)
	var round_actors := [{"id": 1, "speed": 100.0}, {"id": 2, "speed": 120.0}]
	var same := Battle.round_order(round_actors, _rng(5)) == Battle.round_order(round_actors, _rng(5))
	var rng4 := _rng(6)
	var faster_first := 0
	for _i in range(2000):
		if Battle.round_order(round_actors, rng4)[0] == 2:
			faster_first += 1
	_check("round order seeded + speed wins", same and faster_first > 1900, "faster first %d/2000" % faster_first)

	# 5) 상태이상 확률
	_check("status chance",
		is_equal_approx(Battle.status_chance(0.5, 0.2, 0.25), 0.45)
			and Battle.status_chance(1.0, 5.0, 1.0) == 0.0
			and is_equal_approx(Battle.status_chance(0.9, 1.0, 0.0, 0.8), 0.8)
			and is_equal_approx(Battle.resist_after_hits(0.0, 2), 0.75),
		"0.5*(1.2)*(0.75)=%.3f" % Battle.status_chance(0.5, 0.2, 0.25))

	# 6) 경험치 곡선·TTK
	var mono := true
	for lv in range(1, 99):
		if Battle.xp_to_next(lv + 1) <= Battle.xp_to_next(lv):
			mono = false
	_check("xp curve / ttk",
		mono and Battle.xp_to_next(10) == 3000 and Battle.enemy_xp(10, 12.0) == 250
			and Battle.hp_for_ttk(180.0, 2.5) == 450
			and Battle.hits_to_kill(100, 34) == 3 and Battle.hits_to_kill(100, 33) == 4,
		"xp10=%d" % Battle.xp_to_next(10))

	# 7) 브레이크 주기 평균 배율: (3*1.15 + 1.5*2.0) / 4.5 = 1.4333
	var cyc := Battle.break_cycle_mult(3.0, 1.5, 0.5)
	_check("break cycle mult", absf(cyc - 1.43333) < 0.001, "%.4f" % cyc)

	print("RESULT: %s" % ("ALL PASS" if _fail == 0 else "%d FAILED" % _fail))
	quit(0 if _fail == 0 else 1)
