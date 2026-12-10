---
name: combat-math
description: 전투 숫자를 설계하고 Godot 4에 구현한다 — 치명타 확률 vs 배율, 기대 데미지 = base × (1 + p × (m − 1)), 확률 상한(cap), 데미지 파이프라인 순서(base→공격 스탯→스킬→크리→방어→저항→최소 데미지→반올림, 랜덤은 1번만), 스탯→확률 변환(stat/(stat+K) 체감 수익, 선형+상한, K 고르기), 확률 보정 PRD(P(n)=C×n, 이분법으로 C 계산)와 일반 랜덤·백(shuffle) 비교, 방어 공식(차감형 vs 100/(100+armor))과 크리 상호작용, 시드 RandomNumberGenerator 재현성, 몬테카를로 밸런스 검증과 헤드리스 회귀 테스트, 크리 플래그 결과 구조체로 combat-impact 연출 연결, 숫자의 데이터화(Resource/JSON), 속성 약점·브레이크(실드 포인트, 약점 ×1.3/브레이크 ×2.0), 턴 순서(라운드제·CTB·ATB, 속도 공식, 턴 순서 미리보기), 상태이상 확률·저항·지속·DoT, 경험치 곡선과 적 경험치 역산, TTK(처치 타수) 기반 적 HP·공격력, 장비 스탯 예산. 실행 가능한 GDScript와 자체 테스트 포함. Use when 사용자가 "치명타 확률", "크리티컬", "크리 데미지", "데미지 공식", "방어력 공식", "확률 보정", "연속 불운", "크리 안 뜸", "크리 몰빵", "밸런스 시뮬레이션", "몬테카를로", "crit chance", "damage formula", "pseudo-random", "PRD", "RNG 시드", "약점", "속성 상성", "브레이크", "실드 포인트", "턴 순서", "속도 스탯", "CTB", "ATB", "상태이상 확률", "독 데미지", "스턴 저항", "경험치 곡선", "레벨 곡선", "레벨업 필요 경험치", "적 HP", "TTK", "몇 대에 죽", "스탯 예산", "장비 밸런스"를 말할 때. 타격 연출은 combat-impact, 데미지 숫자 UI는 game-ui-design 스킬과 함께 쓴다.
---

# 전투 숫자 설계 (Combat Math)

> Verification: 2026-12-08 Godot 4.7.2(headless)로 `scripts/test_crit_math.gd` 실행 — 9개 체크 전부 PASS, exit 0 (PRD 발동률 p=0.1/0.25/0.5 ±0.5%p, p=0.25 최장 가뭄 PRD 10 vs 일반 35, 기대 데미지 공식 vs 시뮬레이션 1% 이내, 최소 데미지 ≥ 1, 확률 clamp/cap, 파이프라인 순서). 공식 산술은 직접 계산·시뮬레이션으로 확인. 외부 게임의 사례와 "권장 수치"는 ⚠ 표시(기억·관행 기반). 2026-12-10 추가분(10장, 04·05 문서, `scripts/battle_systems.gd`·`test_battle_systems.gd`)은 **Godot 실행 검증 안 함**: gdparse 구문 검사 통과 + 테스트 기대값을 Python 이식으로 검산. 외부 게임 수치는 WebSearch 요약으로만 확인 → [99](references/99-uncertainties.md). **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/test_battle_systems.gd` 9개 체크 ALL PASS. 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 치명타가 **이해 가능한 숫자**(툴팁의 20%가 정말 20%)이고, 연속 불운/연속 행운이 통제되고, 시드를 주면 재현되고, 밸런스를 바꾸면 **테스트가 먼저 알려 주는** 전투 계산.

## 원칙 다섯 줄
1. **판정은 한 번**: 치명타 롤은 파이프라인에서 딱 1회. 연출·UI는 결과(`crit`)만 읽고 다시 굴리지 않는다.
2. **기대값과 분산을 같이 본다**: 같은 기대 배율 1.3이어도 (p 0.3, m 2.0)과 (p 0.1, m 4.0)은 체감이 다르다.
3. **난수는 주입한다**: 로직은 `RandomNumberGenerator`를 인자로 받는다. 전역 `randf()`는 테스트·리플레이를 깨뜨린다.
4. **숫자는 데이터로**: cap, K, 방어 상수, 배율은 Resource/JSON 한 곳에.
5. **밸런스는 시뮬레이션으로 확인**: 감으로 "대충 맞다"고 하지 않는다.

## 진단

| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 크리가 20 연속 안 뜸 / 3연속으로 터짐 | 순수 랜덤의 분산 | PRD → [02](references/02-prd-and-seeded-rng.md) 2.2 |
| 크리 스탯을 올릴수록 별 차이 없음 / 너무 강함 | 스탯→확률 곡선 | [01](references/01-crit-and-damage-formulas.md) 1.4 |
| 후반에 방어가 무의미 / 적이 면역 | 차감형 방어 | 01 문서 1.5 |
| 크리 몰빵 빌드가 기대 DPS를 초과 | p×m 곱 구조, cap 없음 | 01 문서 1.1, 1.2 |
| 같은 시드인데 결과가 다름 | 전역 RNG, 호출 순서, `Array.shuffle()` | 02 문서 2.4 |
| 이펙트 옵션을 끄니 전투 결과가 바뀜 | 연출이 로직 RNG를 소비 | 02 문서 2.4, [03](references/03-verification-and-data.md) 3.3 |
| 데미지 0 / 음수 | min_damage 단계 없음, 순서 오류 | 아래 파이프라인 |
| 밸런스 수정 후 어디가 깨졌는지 모름 | 회귀 테스트 없음 | 03 문서 3.1, 3.2 |
| 브레이크 쓰면 보스가 순식간에 죽음 / 영구 브레이크 | HP 예산에 브레이크 주기 배율 누락, 회복 규칙 없음 | [04](references/04-weakness-break-turn-order.md) 4.2 |
| 속도 스탯이 사기 / 속도 차이가 체감 안 됨 | CTB에서 속도는 행동 횟수에 선형 / delay 양자화 | 04 문서 4.3 |
| 턴 순서 UI와 실제 순서가 다름 | 미리보기가 실제 카운터·RNG를 소비, 동률 규칙 없음 | 04 문서 4.3 |
| 상태이상이 보스에 전부 면역 / 무한 스턴 | 이진 면역, 재적용 감쇠 없음 | [05](references/05-status-progression-ttk.md) 5.1, 5.2 |
| 잡몹전이 지루하게 김 / 레벨업이 너무 빠름·느림 | 스탯부터 정하고 TTK·처치 수 목표가 없음 | 05 문서 5.3, 5.4 |
| 공격력 +10% 장비가 체감 0 | 타수 브레이크포인트를 못 넘음 | 05 문서 5.4 |

## 1. 기대 데미지

`E = base × (1 + p × (m − 1))`  (p = 크리 확률, m = 크리 배율, m = 1.5면 +50%)

- p는 `clamp(p, 0, cap)`. cap은 설계 선택: 1.0이면 크리가 이벤트가 아니라 상시 배율이 된다. 연출을 가치 있게 하려면 0.75~0.8 안팎 ⚠ (관행적 선택).
- m은 1.0 이상, 추가 피해는 **가산**으로 쌓고(m = 1.5 + Σ보너스) 다른 버킷과 곱한다. 곱 합성은 폭주한다.
- 한계 이득: ∂E/∂p = base(m−1), ∂E/∂m = base·p. 한쪽 스탯만 키우는 빌드가 최적이 되지 않도록 둘의 비용을 맞춘다.

## 2. 파이프라인 순서

```
base → × 공격 스탯 → × 스킬 배율 → [크리 롤 1회] × m → 방어 → × (1−저항) → max(min_damage) → round
```

- 랜덤은 크리 롤 하나(분산 ±%를 쓰면 그 위치에서 별도 롤 1회로 문서화).
- 반올림은 맨 마지막. min_damage(≥1)는 방어·저항 **뒤**.
- 비율형 방어는 크리 앞뒤 순서가 결과에 무관, 차감형은 크리를 방어 앞에 두면 크리가 훨씬 강해진다(01 문서 1.5).
- 구현: [scripts/crit_roll.gd](scripts/crit_roll.gd)의 `CritRoll.resolve(params, rng, prd)` → `{damage:int, crit:bool}`.

## 3. 스탯 → 확률

- **체감 수익** `p = stat / (stat + K)`: stat = K일 때 50%, 한계 이득 `K/(stat+K)²`. K 고르기: 후반 목표 스탯 `s_t`에서 목표 확률 `p_t`를 주려면 `K = s_t × (1−p_t)/p_t`. 예: 스탯 100에서 25% → K = 300.
- **선형 + 상한** `p = min(cap, stat × per_point)`: UI가 직관적이지만 상한 도달 시 죽은 스탯.
- 스탯 0, 50, 100, 200, 400, 800의 확률 표를 뽑아 첫 10점과 마지막 10점의 가치를 눈으로 비교한다.
- 함수: `CritRoll.chance_diminishing(stat, k)`, `CritRoll.chance_linear(stat, per_point, cap)`.

## 4. 확률 보정 (PRD)

`P(n) = min(1, n × C)`, n은 마지막 크리 이후 시도 횟수, 크리가 터지면 n = 0.

- C는 표를 외우지 말고 **계산**한다: `CritRoll.compute_c(p)` — 이분법으로 장기 발동률 = p인 C를 구함. (실행값: p 0.10 → C 0.01475, 0.25 → 0.08474, 0.50 → 0.30210.)
- 롤러는 **액터(× 롤 종류)마다 하나**. p가 바뀌면 `set_target(p)`로 C 재계산(n 리셋).
- 사용법:
  ```gdscript
  const CritRoll = preload("res://combat/crit_roll.gd")
  var rng := RandomNumberGenerator.new(); rng.seed = battle_seed
  var prd := CritRoll.new(0.25)          # 플레이어 치명타
  var r := CritRoll.resolve({"base": 120.0, "atk_mult": 1.2, "crit_chance": 0.25,
          "crit_mult": 1.8, "armor": 40.0}, rng, prd)   # {damage, crit}
  ```

| | 일반 랜덤 | PRD | 백(shuffle) |
|---|---|---|---|
| 최장 가뭄 | 무제한(p=0.25, 100k에서 35) | 유한(같은 조건 10) | N−k |
| 예측 가능성 | 불가 | 낮음 | 높음(백을 세면 보임) |
| p 변경 | 즉시 | C 재계산+리셋 | 백 재구성 |

- **플레이어 크리: PRD.** 툴팁의 확률이 정직하게 유지되고 불운 불만이 줄어든다.
- **적 크리**: 공정성이 핵심. 순수 랜덤은 "3연속 크리 즉사"가 가능 → PRD로 억제하거나, 치명적인 공격은 확률 대신 텔레그래프된 패턴으로. PRD를 적에게 쓰면 플레이어가 "크리 직후는 안전"을 학습할 수 있으니 의도적으로 선택.
- **백**: 비율 보장이 목적인 카드/덱형. `Array.shuffle()`은 시드 RNG를 쓰지 않으므로 직접 피셔-예이츠(02 문서 2.3).
- Warcraft III·Dota 2의 PRD와 같은 개념으로 알고 있다 ⚠ (기억 기반, 출처 URL 생략).

## 5. 방어 공식

| | 차감형 `dmg − armor` | 비율형 `dmg × 100/(100+armor)` |
|---|---|---|
| 장점 | 직관적, 저수치 구간에서 존재감 | 면역 없음, 한 점의 가치 안정 |
| 단점 | armor ≥ dmg면 0(면역) → min_damage 필수, 후반 붕괴 | 직관성 낮음, 고방어 한계효용 작음 |
| 크리 순서 | 민감(방어 앞이면 크리 강력) | 무관 |

비율형의 `100`은 방어 스탯 규모의 척도(K와 같은 문제). 방어 관통은 `armor × (1−pen)`, 방깎 음수는 하한을 둔다. 상세 01 문서 1.5.

## 6. 시드 RNG

- 전투/액터마다 `RandomNumberGenerator`, `seed`를 **명시**. 로직에서 전역 `randf()`/`randi()`/`pick_random()`/`Array.shuffle()` 금지(전역 RNG 사용 — `Array.shuffle()`은 확인함).
- 시드 분리: 액터 시드 = `hash([battle_seed, actor_id])` → 한 액터의 롤이 다른 액터의 순서에 끼어들지 않음.
- 저장: `rng.state`와 PRD의 `n`을 함께 저장. `state` 복원으로 중간부터 재개됨(확인).
- 연출용 랜덤은 별도 RNG. 이펙트 옵션이 전투 결과를 바꾸면 안 된다.

## 7. 밸런스 검증 (몬테카를로)

[scripts/test_crit_math.gd](scripts/test_crit_math.gd): 100k 롤, 고정 시드.

| 체크 | 기준 |
|---|---|
| 크리 비율 ≈ 목표 | ±0.5%p |
| 최장 가뭄 | PRD < 일반 랜덤 |
| 기대 데미지 vs 시뮬레이션 | 1% 이내 |
| 최소 데미지 | ≥ 1 |
| p clamp / cap, 파이프라인 순서 | 정확히 일치 |

```
timeout 120 "<godot>" --headless --script "<절대경로>/skills/combat-math/scripts/test_crit_math.gd"
```
- 모든 체크가 `PASS/FAIL`로 출력되고 exit 0/1. 스크립트 오류 시 Godot이 멈출 수 있어 `timeout` 필수.
- 프로젝트로 가져갈 땐 임계값 대신 실제 밸런스 데이터를 읽어 목표 p·m과 비교하게 바꾼다 → 데이터 수정이 곧 회귀 검사. 허용 오차는 표준오차의 3σ 이상(√(p(1−p)/N)). 상세 03 문서 3.1~3.2.

## 8. 연출 연결

판정 결과를 구조체로 돌려주고, 연출은 `crit`만 읽는다.

```gdscript
var res := CritRoll.resolve(params, rng, prd)             # 판정은 여기서 끝
var tier := ImpactFX.Tier.CRIT if res.crit else ImpactFX.Tier.NORMAL
ImpactFX.hit(victim_sprite, from_pos, hit_point, res.damage, tier)
```

- `crit` 하나가 **combat-impact** 스킬의 티어(일반/크리)를 고른다. 히트스톱·흔들림·플래시·타격음의 수치와 구현은 combat-impact에서 — 여기서 복제하지 않는다.
- 피니셔 티어는 확률이 아니라 스킬 데이터/처치 이벤트로 결정(구조체에 `finisher` 추가).
- 데미지 숫자에서 크리를 구분(크기·색·모양)하는 일은 combat-impact와 **game-ui-design** 스킬. 색만으로 구분하지 않는다.

## 9. 데이터 주도

```gdscript
class_name CombatTuning extends Resource
@export var crit_cap := 0.75
@export var crit_mult_base := 1.5
@export var crit_k := 300.0
@export var armor_scale := 100.0
@export var min_damage := 1
```
- 전역 튜닝(cap, K, 방어 상수)과 개별 데이터(스킬 배율, 무기 기본값)를 분리. JSON도 같은 키로 가능. 로드 시 범위 검증(p/cap 0..1, m ≥ 1, K > 0). ⚠ 스니펫은 실행 확인 안 함. 상세 03 문서 3.4.

## 10. 전투 시스템 확장 (약점·턴 순서·상태이상·성장)

[scripts/battle_systems.gd](scripts/battle_systems.gd) — 전부 static, `resolve()`는 그대로 쓰고 배율만 넘긴다. 테스트: [scripts/test_battle_systems.gd](scripts/test_battle_systems.gd)(9개 체크, 실행 명령은 7장과 같음).

| 주제 | 핵심 숫자·규칙 | 함수 | 상세 |
|---|---|---|---|
| 약점/브레이크 | 약점 ×1.3, 브레이크 ×2.0(**덮어쓰기**, 곱 아님), 약점 히트당 실드 −1, 브레이크 = 남은 행동 + 다음 턴 상실. 배율은 저항 단계: `params["resist"] = 1 − mult` | `affinity_mult`, `affinity_as_resist`, `hit_shield`, `recover_shield` | 04 문서 4.1 |
| 브레이크 주기 | 평균 배율 `(R_b(1+0.3w) + 2R_k)/(R_b+R_k)`, 예 1.43 → 적 HP에 곱한다. 회복 시 선행동 또는 실드 +1로 영구 브레이크 방지 | `break_cycle_mult` | 04 문서 4.2 |
| 턴 순서 | 라운드제(속도=순서만, 키 = speed×(1±0.1)) / CTB(`delay = ceil(1000×rank/speed)`, 속도=행동 횟수, 난수 없음) / ATB(CTB+실시간). 동률은 (counter, speed, id). 미리보기는 복사본 | `round_order`, `ctb_delay`, `ctb_pick`, `ctb_preview` | 04 문서 4.3 |
| 상태이상 | `base×(1+acc)×(1−res)`, 저항 ≥ 1 면역. 보스는 면역 대신 걸릴 때마다 통과율 ×0.5. % HP DoT는 보스 상한 | `status_chance`, `resist_after_hits` | 05 문서 5.1, 5.2 |
| 경험치 | `round(base×L^2)`, 적 경험치 = 필요 경험치 / 레벨당 목표 처치 수(수작업 입력 금지) | `xp_to_next`, `enemy_xp` | 05 문서 5.3 |
| TTK | 적 HP = 파티 라운드당 기대 피해 × 목표 라운드(잡몹 1.5~3, 보스 10~20 ⚠) × 브레이크 배율. 초반은 타수 `ceil(HP/피해)` 표로 | `hp_for_ttk`, `hits_to_kill` | 05 문서 5.4 |
| 스탯 예산 | 스탯을 "기대 피해 +1%" 단가로 환산해 합 ≤ 예산. 크리 1%p ≈ 공격 0.45%(m 1.5, p 0.2), CTB 속도는 최고가 | — | 05 문서 5.5 |

순서: **목표(라운드 수·처치 수)를 먼저 정하고 → 식으로 수치를 유도 → 03 문서의 시뮬레이션으로 확인.** 스탯 표부터 채우지 않는다.

## Troubleshooting
- `class_name` 클래스를 못 찾음(헤드리스 테스트) → `preload("crit_roll.gd")` 상수로 불러온다(이 스킬이 쓰는 방식).
- 헤드리스 테스트가 끝나지 않음 → 스크립트 오류. `timeout`으로 끊고 출력의 SCRIPT ERROR 확인. `quit()`을 호출했는지 확인.
- PRD 발동률이 목표보다 낮음 → 호출마다 롤러를 새로 만들고 있지 않은지(상태 소실), p가 매 판정 바뀌어 매번 리셋되지 않는지.
- 크리 비율 테스트가 가끔 실패 → 시드 고정 + 허용 오차 3σ 이상.
- 낮은 base에서 DPS 공식과 시뮬레이션이 어긋남 → 정수 반올림 오차. base를 키우거나 허용치에 포함(01 문서 1.6).

## 참조
- [references/01-crit-and-damage-formulas.md](references/01-crit-and-damage-formulas.md) — 용어, cap, 파이프라인, 스탯→확률, 방어 공식, DPS
- [references/02-prd-and-seeded-rng.md](references/02-prd-and-seeded-rng.md) — PRD 유도·주의점, 세 방식 비교, 백 구현, 시드 설계
- [references/03-verification-and-data.md](references/03-verification-and-data.md) — 몬테카를로, 회귀 테스트, 연출 연결, 데이터화
- [references/04-weakness-break-turn-order.md](references/04-weakness-break-turn-order.md) — 약점·브레이크 수치와 주기 설계, 라운드제/CTB/ATB
- [references/05-status-progression-ttk.md](references/05-status-progression-ttk.md) — 상태이상, 경험치 곡선, TTK, 장비 스탯 예산
- [references/99-uncertainties.md](references/99-uncertainties.md) — 실행·출처 미확인 목록
- 연출: combat-impact(타격감 티어·히트스톱), game-ui-design(데미지 숫자 UI) 스킬

## 확인 못 한 것 ⚠
- 10장 스크립트는 Godot에서 실행하지 않았다(구문 검사 + Python 검산만). 처음 쓸 때 테스트를 한 번 돌린다.
- 외부 게임 수치(옥토패스 배율, FFX CTB, PRD 사용 사례, LoL 방어 공식)는 요약·기억 기반, ⚠ 권장 수치는 설계 출발값. 전체 목록은 [99](references/99-uncertainties.md).
- `--path` 테스트, Resource/JSON 로더 스니펫, n 유지 PRD 변형은 실행 확인 안 함.

## Source
실제 읽은 것은 WebSearch 결과 요약뿐이다(이 세션에서 원문 fetch 불가). URL은 04·05 문서 끝의 Source 절.
