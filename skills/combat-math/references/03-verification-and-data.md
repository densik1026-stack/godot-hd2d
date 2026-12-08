# 03. 검증, 데이터 주도, 연출 연결

> 3.1~3.2는 scripts/test_crit_math.gd로 실행 확인. 3.4의 Resource/JSON 스니펫은 ⚠ 실행 확인 안 함(문법은 Godot 4 기준으로 작성).

## 3.1 몬테카를로 검증

무엇을 재는가:

| 지표 | 기대 | 허용 오차 |
|---|---|---|
| 실제 크리 비율 | 목표 p | ±0.5%p (100k 롤). 표준오차 √(p(1−p)/N): p=0.25, N=100k → 0.14%p → 0.5%p ≈ 3.6σ |
| 최장 가뭄 | PRD: ceil(1/C) 이하. 일반 랜덤은 ≈ ln(N·p)/−ln(1−p) | PRD < 일반 (p=0.25에서 10 vs 35) |
| 평균 데미지 | `base × (1 + p(m−1)) × 방어 계수` | 1% 이내 (base 1000, 반올림 영향 무시 가능한 크기) |
| 최소 데미지 | ≥ 1 (극단 방어·저항에서도) | 정확히 0 위반 |
| 시나리오 DPS | 공식 기대 DPS | 1~2% |

방법:
- **시드를 고정**한다. 그러면 "통계적으로 통과"가 아니라 결정적 통과/실패가 되어 CI에서 깜빡이지 않는다. 허용 오차는 3σ 이상으로 둬서, 시드를 바꿔도 거의 통과하는 값으로 정한다(시드를 바꿔 몇 번 돌려 본다).
- 발동률 검사에는 **프로덕션 코드 경로 그대로**(`CritRoll.resolve`)를 호출한다. 테스트용 복제 구현으로 재면 실제 코드의 버그를 못 잡는다.
- 새 스킬·장비·밸런스 변경 시 스탯 세트별로 (a) 기대 DPS 표 (b) 시뮬레이션 DPS를 나란히 출력해 편차가 큰 조합을 찾는다.
- 단일 기대값만 보지 말고 **분포**도 본다: 전투 1회(예: 20타) 총 데미지의 5/50/95 백분위. 기대값이 같아도 분산이 다르면 체감이 다르다.

## 3.2 회귀 테스트로 쓰기

`scripts/test_crit_math.gd`가 그 형태다.
- `extends SceneTree`, `_init()`에서 체크 실행, 체크마다 `PASS/FAIL` 출력, 마지막에 `quit(0)`(전부 통과) 또는 `quit(1)`.
- 실행: `timeout 120 <godot> --headless --script <절대경로>/test_crit_math.gd` — 스크립트 오류가 나면 Godot이 멈추므로 `timeout`을 감싼다. 이 스크립트는 `project.godot` 없이도 돌았다(Godot 4.7.2 확인). 프로젝트의 autoload·class_name이 필요한 코드를 테스트하려면 `--path <프로젝트>`를 붙인다 ⚠ (이 조합은 확인 안 함).
- 의존 스크립트는 `preload("crit_roll.gd")`(상대 경로)로 불러 class_name 캐시 문제를 피했다.
- 프로젝트에 가져갈 때: 두 파일을 `res://combat/`에 복사, 테스트의 임계값 대신 **실제 밸런스 데이터**(3.4)를 읽어 목표 p·m과 비교하게 바꾸면, 데이터 수정이 곧 회귀 검사가 된다.
- CI: 위 명령의 exit code만 보면 된다.

## 3.3 연출 연결 (결과 구조체)

판정 로직은 연출을 모른다. 결과만 돌려준다:

```gdscript
var result := CritRoll.resolve(params, battle_rng, attacker.crit_prd)
# result = {damage: int, crit: bool}
# 호출부(전투 매니저)가 연출에 넘긴다 — 판정은 여기서 끝, 연출이 다시 굴리지 않는다
var tier := ImpactFX.Tier.CRIT if result.crit else ImpactFX.Tier.NORMAL
ImpactFX.hit(victim_sprite, attacker.global_position, hit_point, result.damage, tier)
```

- `crit` 플래그 하나가 **combat-impact 스킬**의 강도 티어(일반/크리)를 고른다. 히트스톱·흔들림·플래시·타격음의 구체 수치와 구현은 combat-impact에 있다 — 여기서 복제하지 않는다.
- 피니셔 티어는 확률 계산이 아니라 **스킬 데이터/처치 이벤트**(`finisher: true`, 적 HP 0)로 정한다. 구조체에 `finisher`를 추가해 호출부에서 합치면 된다.
- 데미지 숫자에서 크리를 구분(크기·색·접미 표기·팝 강도)하는 것은 combat-impact(데미지 숫자 팝)와 **game-ui-design 스킬**의 영역이다. 색만으로 구분하지 말고 크기/모양도 다르게(접근성).
- 연출은 로직 RNG를 소비하지 않는다(02 문서 2.4). 연출 끄기 옵션이 결과를 바꾸면 안 된다.
- 결과 구조체에 `damage`(int)와 `crit`(bool) 외에 필요하면 `blocked`, `missed`, `resisted` 같은 플래그를 더한다. 문자열 상태보다 bool/enum이 안전하다.

## 3.4 데이터 주도

숫자를 `const`로 흩뿌리지 않고 한 곳에 둔다. 밸런스 패스가 코드 수정 없이 가능해지고, 테스트가 같은 데이터를 읽는다.

Resource 방식(에디터에서 수정, 타입 안전):

```gdscript
class_name CombatTuning extends Resource
@export var crit_cap: float = 0.75
@export var crit_mult_base: float = 1.5
@export var crit_k: float = 300.0            # p = stat / (stat + K)
@export var armor_scale: float = 100.0       # 비율형 방어 상수
@export var min_damage: int = 1
@export var use_prd_for_player: bool = true
@export var use_prd_for_enemy: bool = true
```

JSON 방식(외부 툴·스프레드시트 파이프라인에 유리): 같은 키를 `{"crit_cap": 0.75, ...}`로 두고 `JSON.parse_string(FileAccess.get_file_as_string(path))`로 읽어 `resolve()` params에 병합. 스킬/무기별 값(`skill_mult`, `crit_mult` 보너스)은 스킬 데이터 쪽에 둔다.

규칙:
- 전역 튜닝(cap, K, 방어 상수)과 개별 데이터(스킬 배율, 무기 기본값)를 분리한다.
- 코드에 매직 넘버를 남기지 않는다. 불가피한 상수는 이름과 단위를 붙인다(`CRIT_CAP`).
- 로드 시 검증: p/cap은 0..1, m ≥ 1, K > 0, min_damage ≥ 1. 잘못된 데이터는 조용히 보정하지 말고 에러로 알린다.
- 데이터에 **버전**이나 변경 로그를 남기면 "왜 이 값인가"를 추적할 수 있다.
