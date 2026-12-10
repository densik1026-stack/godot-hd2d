extends RefCounted
## 전투 시스템 수학: 약점/브레이크(실드 포인트), 턴 순서(CTB·라운드), 상태이상 확률, 경험치 곡선, TTK.
## 전부 static, 상태는 호출부의 Dictionary에 둔다. 난수는 rng 인자로만 받는다(전역 randf 금지).
## 사용: const Battle = preload("res://combat/battle_systems.gd")
## 데미지 계산은 crit_roll.gd의 CritRoll.resolve가 한다. 여기 배율은 그 "resist" 키로 넘긴다:
##   params["resist"] = Battle.affinity_as_resist(Battle.affinity_mult(weak, shield.broken))

# --- 약점 / 브레이크 ---
## 브레이크 배율은 약점 배율을 덮어쓴다(곱하지 않는다). 기본값 1.3 / 2.0.
static func affinity_mult(weak: bool, broken: bool, weak_mult: float = 1.3, break_mult: float = 2.0) -> float:
	if broken:
		return break_mult
	return weak_mult if weak else 1.0


## CritRoll.resolve는 resist를 -1.0..0.9로 자른다 -> 배율 상한 2.0. 더 큰 배율이 필요하면 skill_mult에 곱한다.
static func affinity_as_resist(mult: float) -> float:
	return 1.0 - mult


static func new_shield(max_shield: int) -> Dictionary:
	return {"shield": max_shield, "max_shield": max_shield, "broken": false}


## 약점 히트 1회당 실드 1. 방금 브레이크됐으면 true(호출부가 그 액터의 대기 행동을 취소하고 턴 순서에서 뺀다).
static func hit_shield(state: Dictionary, weak: bool, hits: int = 1) -> bool:
	if state["broken"] or not weak or hits <= 0:
		return false
	state["shield"] = maxi(0, int(state["shield"]) - hits)
	if int(state["shield"]) == 0:
		state["broken"] = true
		return true
	return false


## 브레이크가 끝날 때 호출. bonus > 0이면 재브레이크가 점점 어려워진다(영구 브레이크 방지).
static func recover_shield(state: Dictionary, bonus: int = 0) -> void:
	state["max_shield"] = int(state["max_shield"]) + bonus
	state["shield"] = state["max_shield"]
	state["broken"] = false


## 브레이크 한 주기(깨기까지 rounds_to_break + 브레이크 중 broken_rounds)의 평균 피해 배율.
## weak_share = 브레이크 전 파티 피해 중 약점 피해 비율. 적 HP 예산에 이 값을 곱해야 TTK가 맞는다.
static func break_cycle_mult(rounds_to_break: float, broken_rounds: float, weak_share: float,
		weak_mult: float = 1.3, break_mult: float = 2.0) -> float:
	var pre := 1.0 + weak_share * (weak_mult - 1.0)
	return (rounds_to_break * pre + broken_rounds * break_mult) / (rounds_to_break + broken_rounds)


# --- 턴 순서: CTB (카운터가 가장 작은 액터가 행동, 난수 없음 -> 미리보기 가능) ---
## 행동 후 다음 턴까지의 틱. rank: 가벼운 행동 2, 보통 3, 무거운 행동 4+. status_mult: 헤이스트 0.5, 슬로우 2.0.
## scale이 작으면 ceil 양자화로 속도 차이가 뭉개진다(scale 100, rank 3: 속도 200이 2틱, 100이 3틱 -> 1.5배).
static func ctb_delay(speed: float, rank: float = 3.0, status_mult: float = 1.0, scale: float = 1000.0) -> int:
	return maxi(1, int(ceil(scale * rank * status_mult / maxf(speed, 1.0))))


static func _ctb_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["counter"]) != int(b["counter"]):
		return int(a["counter"]) < int(b["counter"])
	if float(a["speed"]) != float(b["speed"]):
		return float(a["speed"]) > float(b["speed"])
	return int(a["id"]) < int(b["id"])  # 마지막 동률은 id: 정렬 안정성·난수에 기대지 않는다


## actors: [{id:int, speed:float, counter:int}, ...] (비어 있으면 안 됨). 다음 행동자의 인덱스를 돌려주고
## 모든 카운터에서 경과 틱을 뺀다. 호출부는 행동 후 actors[i]["counter"] = ctb_delay(...)로 다시 채운다.
static func ctb_pick(actors: Array) -> int:
	var best := 0
	for i in range(1, actors.size()):
		if _ctb_before(actors[i], actors[best]):
			best = i
	var elapsed := int(actors[best]["counter"])
	for a in actors:
		a["counter"] = int(a["counter"]) - elapsed
	return best


## 앞으로 turns번의 행동자 id. 복사본으로 돌리므로 실제 카운터·RNG를 건드리지 않는다(턴 순서 UI용).
static func ctb_preview(actors: Array, turns: int, rank: float = 3.0, scale: float = 1000.0) -> Array:
	var sim: Array = actors.duplicate(true)
	var out: Array = []
	for _i in range(turns):
		var k := ctb_pick(sim)
		out.append(int(sim[k]["id"]))
		sim[k]["counter"] = ctb_delay(float(sim[k]["speed"]), rank, 1.0, scale)
	return out


# --- 턴 순서: 라운드제 (라운드마다 속도 x 난수로 정렬) ---
## 롤은 actors 배열 순서대로 1회씩. 브레이크된 액터는 호출 전에 뺀다. 반환: id 배열(빠른 순).
static func round_order(actors: Array, rng: RandomNumberGenerator, jitter: float = 0.1) -> Array:
	var keyed: Array = []
	for a in actors:
		keyed.append([float(a["speed"]) * rng.randf_range(1.0 - jitter, 1.0 + jitter), int(a["id"])])
	keyed.sort_custom(func(x: Array, y: Array) -> bool:
		return x[0] > y[0] if x[0] != y[0] else x[1] < y[1])
	var out: Array = []
	for k in keyed:
		out.append(k[1])
	return out


# --- 상태이상 ---
## 부여 확률 = base x (1 + 명중 보너스) x (1 - 저항). resist >= 1은 면역(항상 0). 판정 롤은 호출부에서 1회.
static func status_chance(base: float, accuracy: float = 0.0, resist: float = 0.0, cap: float = 1.0) -> float:
	if resist >= 1.0:
		return 0.0
	return clampf(base * (1.0 + accuracy) * (1.0 - resist), 0.0, cap)


## 같은 상태이상에 걸릴 때마다 통과율(1 - resist)이 step배. 보스의 무한 스턴 방지용.
static func resist_after_hits(base_resist: float, times_applied: int, step: float = 0.5) -> float:
	return 1.0 - (1.0 - base_resist) * pow(step, float(times_applied))


# --- 성장 / TTK ---
## level -> level+1에 필요한 경험치. 다항식: base x level^exponent.
static func xp_to_next(level: int, base: float = 30.0, exponent: float = 2.0) -> int:
	return int(round(base * pow(float(maxi(level, 1)), exponent)))


## 같은 레벨 적 1마리의 경험치 = 필요 경험치 / 목표 처치 수. 곡선을 바꾸면 적 경험치가 따라온다.
static func enemy_xp(level: int, kills_per_level: float, base: float = 30.0, exponent: float = 2.0) -> int:
	return maxi(1, int(round(float(xp_to_next(level, base, exponent)) / maxf(kills_per_level, 1.0))))


## 적 HP = 파티의 라운드당 기대 피해 x 목표 라운드 수.
static func hp_for_ttk(party_damage_per_round: float, rounds: float) -> int:
	return maxi(1, int(round(party_damage_per_round * rounds)))


## 처치까지 타수. 수치가 작으면 TTK는 연속값이 아니라 이 정수 경계(브레이크포인트)로 움직인다.
static func hits_to_kill(hp: int, damage: int) -> int:
	return int(ceil(float(hp) / float(maxi(damage, 1))))
