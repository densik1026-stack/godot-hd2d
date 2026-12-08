extends SceneTree
## 헤드리스 자체 테스트.
## timeout 120 godot --headless --script <이 파일의 절대 경로>
## 전부 통과하면 exit 0, 하나라도 실패하면 exit 1.

const CritRoll = preload("crit_roll.gd")
const ROLLS := 100000
const SEED := 20261208

var _fail := 0


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		_fail += 1


func _rng(s: int = SEED) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


## 연속 실패 최대 길이
func _longest_drought(roller: Callable, rolls: int) -> int:
	var cur := 0
	var longest := 0
	for _i in range(rolls):
		if roller.call():
			cur = 0
		else:
			cur += 1
			longest = maxi(longest, cur)
	return longest


func _init() -> void:
	# 1) compute_c: 시뮬레이션 발동률이 목표 +-0.5%p
	for p in [0.1, 0.25, 0.5]:
		var prd := CritRoll.new(p)
		var rng := _rng()
		var hits := 0
		for _i in range(ROLLS):
			if prd.roll(rng):
				hits += 1
		var rate := float(hits) / ROLLS
		_check("PRD rate p=%.2f" % p, absf(rate - p) <= 0.005,
			"C=%.5f simulated=%.4f" % [prd.c, rate])

	# 2) 가뭄: PRD < 일반 랜덤 (p=0.25)
	var prd25 := CritRoll.new(0.25)
	var r1 := _rng()
	var d_prd := _longest_drought(func() -> bool: return prd25.roll(r1), ROLLS)
	var r2 := _rng()
	var d_plain := _longest_drought(func() -> bool: return CritRoll.roll_plain(r2, 0.25), ROLLS)
	_check("PRD drought < plain drought (p=0.25)", d_prd < d_plain,
		"prd=%d plain=%d" % [d_prd, d_plain])

	# 3) 기대 데미지 공식 vs 시뮬레이션 (오차 1% 이내), PRD / plain 둘 다
	var params := {"base": 1000.0, "crit_chance": 0.3, "crit_mult": 2.0, "armor": 0.0, "resist": 0.0}
	var expected := 1000.0 * CritRoll.expected_multiplier(0.3, 2.0)
	for use_prd in [true, false]:
		var rng3 := _rng(7)
		var prd3 := CritRoll.new(0.3) if use_prd else null
		var total := 0.0
		for _i in range(ROLLS):
			total += float(CritRoll.resolve(params, rng3, prd3)["damage"])
		var avg := total / ROLLS
		_check("expected damage (%s)" % ("PRD" if use_prd else "plain"),
			absf(avg - expected) / expected <= 0.01,
			"formula=%.1f simulated=%.1f" % [expected, avg])

	# 4) 파이프라인: 최소 데미지 >= 1, 상한/하한 clamp
	var rng4 := _rng(1)
	var min_ok := true
	for mode in [CritRoll.ArmorMode.RATIO, CritRoll.ArmorMode.SUBTRACT]:
		for _i in range(1000):
			var res: Dictionary = CritRoll.resolve(
				{"base": 1.0, "armor": 1000000.0, "armor_mode": mode, "resist": 0.9, "crit_chance": 0.5},
				rng4, null)
			if int(res["damage"]) < 1:
				min_ok = false
	_check("min damage >= 1", min_ok, "huge armor + 90% resist")

	var always := CritRoll.resolve({"base": 100.0, "crit_chance": 5.0, "crit_mult": 2.0}, _rng(2), null)
	var never := CritRoll.resolve({"base": 100.0, "crit_chance": -1.0, "crit_mult": 2.0}, _rng(2), null)
	var rng5 := _rng(3)
	var capped_crits := 0
	for _i in range(2000):  # crit_cap 0.75: 기대 1500회 안팎, 2000회 전부는 불가능
		if CritRoll.resolve({"base": 100.0, "crit_chance": 1.0, "crit_cap": 0.75}, rng5, null)["crit"]:
			capped_crits += 1
	var capped_ok := absf(float(capped_crits) / 2000.0 - 0.75) < 0.05
	_check("chance clamp 0..1 and cap",
		always["crit"] == true and always["damage"] == 200 and never["crit"] == false and capped_ok,
		"always=%s never=%s" % [always, never])

	# 5) 순서: 크리 -> 방어(비율). 100 * 2 * 100/(100+100) = 100
	var ord := CritRoll.resolve({"base": 100.0, "crit_chance": 1.0, "crit_mult": 2.0, "armor": 100.0}, _rng(4), null)
	_check("pipeline order crit->armor", ord["damage"] == 100, "damage=%d" % ord["damage"])

	print("RESULT: %s" % ("ALL PASS" if _fail == 0 else "%d FAILED" % _fail))
	quit(0 if _fail == 0 else 1)
