extends RefCounted
## 치명타 롤 + 데미지 파이프라인 (Godot 4, 외부 의존 없음).
## 사용: const CritRoll = preload("res://combat/crit_roll.gd")  (class_name 없이 preload로 쓰면 import 캐시 문제가 없다)
##   var prd := CritRoll.new(0.25)            # 플레이어 치명타용 PRD 롤러 (액터별 1개)
##   var res := CritRoll.resolve(params, rng, prd)   # {damage:int, crit:bool}

# --- PRD (Pseudo-Random Distribution): n번째 시도의 확률 = min(1, n * C), 성공하면 n = 0 ---
var target: float = 0.0
var c: float = 0.0
var n: int = 0


func _init(p_target: float = 0.25) -> void:
	set_target(p_target)


func set_target(p_target: float) -> void:
	target = clampf(p_target, 0.0, 1.0)
	c = compute_c(target)
	n = 0


func reset() -> void:
	n = 0


## 반드시 같은 rng(전투/액터별 시드)를 넘긴다. 호출 1회 = 판정 1회.
func roll(rng: RandomNumberGenerator) -> bool:
	n += 1
	if rng.randf() < minf(1.0, float(n) * c):
		n = 0
		return true
	return false


## C로 PRD를 돌렸을 때의 장기 발동률. E = Σ_{k=0}^{N-1} Π_{i=1}^{k} (1 - i*C), 발동률 = 1/E.
static func long_run_rate(p_c: float) -> float:
	if p_c <= 0.0:
		return 0.0
	var max_n := int(ceil(1.0 / p_c))
	var survive := 1.0  # n번째까지 연속 실패할 확률
	var expected_trials := 0.0
	for k in range(max_n):
		expected_trials += survive
		survive *= maxf(0.0, 1.0 - float(k + 1) * p_c)
	return 1.0 / expected_trials


## 목표 발동률 p를 만드는 C를 이분법으로 구한다 (long_run_rate는 C에 대해 단조 증가).
static func compute_c(p: float) -> float:
	if p <= 0.0:
		return 0.0
	if p >= 1.0:
		return 1.0
	var lo := 0.0
	var hi := 1.0
	for _i in range(60):
		var mid := (lo + hi) * 0.5
		if long_run_rate(mid) < p:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


# --- 일반 랜덤 ---
static func roll_plain(rng: RandomNumberGenerator, p: float) -> bool:
	return rng.randf() < clampf(p, 0.0, 1.0)


# --- 스탯 -> 확률 ---
## 체감 수익: stat / (stat + K). K = 확률이 50%가 되는 스탯 값.
static func chance_diminishing(stat: float, k: float) -> float:
	return stat / (stat + k) if stat > 0.0 else 0.0


## 선형 + 상한.
static func chance_linear(stat: float, per_point: float, cap: float) -> float:
	return clampf(stat * per_point, 0.0, cap)


## 기대 데미지 배율 = 1 + p * (m - 1)
static func expected_multiplier(p: float, m: float) -> float:
	return 1.0 + clampf(p, 0.0, 1.0) * (m - 1.0)


# --- 데미지 파이프라인 ---
enum ArmorMode { RATIO, SUBTRACT }

## params 키(없으면 기본값):
##   base, atk_mult(1), skill_mult(1), crit_chance(0), crit_cap(1), crit_mult(1.5),
##   armor(0), armor_mode(RATIO), resist(0..0.9), min_damage(1)
## 순서: base -> 공격 스탯 -> 스킬 배율 -> 치명타(랜덤은 여기서 딱 1번) -> 방어 -> 저항 -> 최소 데미지 -> 반올림
## 반환: {damage:int, crit:bool}. 연출(combat-impact)은 crit만 보고 티어를 고른다.
static func resolve(params: Dictionary, rng: RandomNumberGenerator, prd: RefCounted = null) -> Dictionary:
	var dmg: float = float(params.get("base", 0.0))
	dmg *= float(params.get("atk_mult", 1.0))
	dmg *= float(params.get("skill_mult", 1.0))

	var chance := clampf(float(params.get("crit_chance", 0.0)), 0.0, float(params.get("crit_cap", 1.0)))
	var crit := false
	if prd != null:
		if absf(prd.target - chance) > 0.0001:
			prd.set_target(chance)  # 스탯이 바뀌면 C 재계산 (n은 초기화됨)
		crit = prd.roll(rng)
	else:
		crit = roll_plain(rng, chance)
	if crit:
		dmg *= float(params.get("crit_mult", 1.5))

	var armor := float(params.get("armor", 0.0))
	if int(params.get("armor_mode", ArmorMode.RATIO)) == ArmorMode.RATIO:
		dmg = dmg * 100.0 / (100.0 + maxf(armor, -90.0))  # 음수 방어는 -90에서 멈춤(0 나눗셈 방지)
	else:
		dmg -= armor

	dmg *= 1.0 - clampf(float(params.get("resist", 0.0)), -1.0, 0.9)
	dmg = maxf(dmg, float(params.get("min_damage", 1)))
	return {"damage": int(round(dmg)), "crit": crit}
