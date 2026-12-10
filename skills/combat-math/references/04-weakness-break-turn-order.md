# 04. 약점·브레이크(실드 포인트)와 턴 순서

> 구현: `scripts/battle_systems.gd`. 산술은 Python 이식으로 검산했고 GDScript는 gdparse 구문 검사만 통과 — **Godot 실행 검증 안 함**(이 환경에 Godot 없음). 외부 게임 수치는 WebSearch 요약으로만 확인(원문 열람 불가) → 출처는 문서 끝, 불확실한 것은 [99](99-uncertainties.md).

## 4.1 약점/브레이크 수치 (옥토패스 1 기준)

| 상황 | 배율 | 메모 |
|---|---|---|
| 비약점 | ×1.0 | 실드 안 깎임 |
| 약점 적중 | ×1.3 | 히트 1회당 실드 −1 (다단 히트 = 히트 수만큼) |
| 브레이크 상태 | ×2.0 | **약점 배율을 덮어쓴다**(1.3×2.0이 아님). 약점이 아닌 공격도 ×2.0 |
| 치명타 | ×1.25 | 브레이크와는 곱: 40 → 40×2×1.25 = 100 |

- 브레이크된 적은 진행 중인 라운드의 남은 행동과 **다음 턴**을 잃는다. 회복하면 실드가 최대치로 돌아온다.
- 같은 시리즈의 모바일판(CotC)은 약점 ×2.5, 브레이크 ×2, 둘이 곱해져 ×5 — **배율이 덮어쓰기인지 곱인지가 게임 성격을 바꾼다.** 덮어쓰기: 브레이크 중엔 약점을 신경 안 써도 됨(아무 최고 화력이나 몰아넣기). 곱: 브레이크 중에도 약점 속성 딜러가 필수.
- 기본 추천: **덮어쓰기 1.3 / 2.0.** 이 스킬의 `resolve()`는 `resist`를 −1.0에서 자르므로 ×2.0이 딱 상한이다. 더 큰 배율은 `skill_mult`에 곱한다.

파이프라인 위치: 상성 배율은 **저항 단계**(방어 뒤)다. 새 랜덤 없음.

```gdscript
const Battle = preload("res://combat/battle_systems.gd")
var weak: bool = skill.element in enemy.weaknesses
var mult := Battle.affinity_mult(weak, enemy.shield.broken)          # 1.0 / 1.3 / 2.0
params["resist"] = Battle.affinity_as_resist(mult)                   # 1 - mult
var res := CritRoll.resolve(params, rng, attacker.crit_prd)
if Battle.hit_shield(enemy.shield, weak, skill.hits):                # 방금 깨졌으면 true
    turn_queue.remove_actor(enemy); enemy.pending_action = null      # 연출: combat-impact의 브레이크 티어
```

순서 주의: **배율을 먼저 읽고 실드를 깎는다.** 실드를 0으로 만든 그 히트는 ×1.3(약점), 다음 히트부터 ×2.0. 다단 히트 스킬은 히트마다 이 두 줄을 반복해야 "4타 중 2타째에 깨지면 3·4타는 ×2.0"이 된다.

## 4.2 실드 수와 브레이크 주기 설계

브레이크는 "깨기 → 몰아치기"의 리듬이다. 숫자로는 주기 평균 배율로 본다.

`평균 배율 = (R_b × (1 + w × 0.3) + R_k × 2.0) / (R_b + R_k)`
- R_b = 깨는 데 걸리는 라운드 = `ceil(실드 / 라운드당 약점 히트 수)`, R_k = 브레이크 지속(깨진 라운드의 나머지 + 다음 라운드 ≈ 1.5), w = 깨기 전 피해 중 약점 비율.
- 예: R_b 3, R_k 1.5, w 0.5 → (3×1.15 + 1.5×2.0)/4.5 = **1.43**. `Battle.break_cycle_mult(3, 1.5, 0.5)`.
- **적 HP 예산에 이 값을 곱한다**(05 문서 5.4). 안 곱하면 브레이크를 쓰는 파티에게 보스가 30~40% 빨리 죽는다.
- 플레이어는 브레이크 직전에 BP·버프를 모아 뒀다가 쏟으므로 실제 브레이크 라운드 피해는 ×2.0보다 훨씬 크다. 부스트류 자원이 있으면 R_k 쪽 가중을 시뮬레이션으로 잰다(03 문서 방식).

| 대상 | 실드 ⚠ | 약점 수 ⚠ | 의도 |
|---|---|---|---|
| 잡몹 | 1~3 | 2~4 | 한 라운드 안에 깨져 "약점 찾기"만 가르친다 |
| 엘리트 | 3~5 | 2~3 | 파티 전원이 한 라운드 협력해야 깸 |
| 보스 | 5~10 | 2~3, 페이즈마다 변경 | R_b 2~4라운드. 깨는 타이밍 = 위험 기술 차단 |

(⚠ 표 수치는 설계 출발값, 출처 없음.)

영구 브레이크 방지(하나 이상 필수):
- 회복한 적은 **그 라운드에 가장 먼저 행동**(CotC 방식)한다 → 회복 직후 다시 깨기 전에 한 대 맞는다.
- 회복할 때 실드 최대치 +1~2: `Battle.recover_shield(state, 1)`.
- 페이즈 전환 시 약점 교체 또는 일부 잠금.
- 브레이크는 "차단" 도구이기도 하다: 보스의 대기 행동(텔레그래프된 강공격)을 취소시킨다 → 02 문서 2.3의 "즉사급 공격은 텔레그래프"와 짝.

약점 정보: 처음엔 `?`로 가리고 적중 시 공개, 공개 상태는 적 종류별로 세이브. 표시는 game-ui-design.

## 4.3 턴 순서 — 세 모델

| | 라운드제(옥토패스형) | CTB(FFX형) | ATB(실시간 게이지) |
|---|---|---|---|
| 규칙 | 라운드마다 전원 1회, 속도순 | 카운터가 최소인 액터가 행동, 행동이 다음 대기 시간을 정함 | 게이지 += 속도×dt, 가득 차면 행동 |
| 속도의 가치 | 순서만(선공). 횟수는 동일 | **행동 횟수에 선형** | 행동 횟수에 선형 |
| 미리보기 | 이번·다음 라운드 | N턴 앞까지 정확 | 불가(게이지 바만) |
| 브레이크와 궁합 | 좋음("다음 라운드 통째로 잃음"이 명확) | 카운터에 페널티 틱을 더한다 | 게이지 0 + 정지 시간 |
| 난수 | 라운드당 액터별 1회(선택) | 없음 | 없음 |

**라운드제** `Battle.round_order(actors, rng, jitter)`: 정렬 키 = `speed × randf_range(1−j, 1+j)`.
- j = 0.1이면 속도 120은 100보다 99.6% 먼저(2000회 중 1990회, Python 검산). j = 0이면 완전 결정적 → 속도 1 차이가 영원히 선공. 0.05~0.15에서 고른다 ⚠.
- 다음 라운드 순서를 UI에 보여 주려면 **라운드 시작이 아니라 이전 라운드 시작 때** 미리 굴려 저장한다(보여 준 순서를 다시 굴리면 거짓말이 된다).
- 속도가 횟수를 안 늘리므로 속도 스탯 예산이 싸다. 선공 스킬·"반드시 먼저/나중" 행동으로 순서 조작의 재미를 따로 만든다.

**CTB** `Battle.ctb_delay / ctb_pick / ctb_preview`: `delay = ceil(scale × rank × status / speed)`.
- FFX: 카운터 = 틱 속도(민첩 표에서) × 행동 랭크 × 상태(헤이스트 ½, 슬로우 2). 일반 공격 랭크 3, 빠른 행동 1~2.
- **양자화 함정**: scale이 작으면 ceil이 속도 차를 뭉갠다. scale 100·rank 3에서 속도 200 → 2틱, 100 → 3틱(2배가 아니라 1.5배). FFX도 민첩 170에서 틱 속도가 바닥나 그 이상은 무의미. 기본 scale 1000(속도 100 → 30틱)을 쓰고, 설계 속도 범위의 양 끝에서 delay 표를 뽑아 본다.
- **속도는 가장 비싼 스탯**: 행동 2배 = 피해·회복·버프·아이템 전부 2배. 대책 중 하나: (a) 파티 내 최고/최저 속도 비를 1.5~2 이하로 ⚠, (b) `speed` 대신 `sqrt(speed)`를 넣어 압축, (c) 장비 스탯 예산에서 속도 단가를 높게(05 문서 5.5).
- 헤이스트 0.5는 "행동 2배"라 너무 강하다. 0.67~0.75(행동 +33~50%)부터 시작 ⚠.
- 동률 규칙을 코드에 고정: `(counter 오름, speed 내림, id 오름)`. `Array.sort_custom`은 안정 정렬이 아니므로(Array.xml 확인) 비교 함수가 동률을 남기면 순서가 실행마다 달라질 수 있다 — id까지 비교한다.
- 미리보기는 **복사본**으로(`ctb_preview`가 `duplicate(true)`). 실제 카운터·RNG를 건드리면 UI를 여는 것만으로 전투가 바뀐다. 행동 선택 중엔 "이 행동을 고르면 순서가 이렇게 바뀜"을 rank를 바꿔 다시 미리보기.

```gdscript
var i := Battle.ctb_pick(actors)                       # 다음 행동자, 경과 틱 차감
var act = await choose_action(actors[i])
actors[i]["counter"] = Battle.ctb_delay(actors[i]["speed"], act.rank, actors[i].get("haste", 1.0))
turn_bar.show_order(Battle.ctb_preview(actors, 8))    # 턴 순서 바
```

**ATB**: 수학은 CTB와 같다(게이지 100 = delay). 실시간 요소만 주의 — 연출·메뉴 중 게이지를 멈출지("웨이트")를 정한다. 안 멈추면 긴 연출이 빠른 캐릭터의 이득을 지워 속도 가치가 `1/(delay + 연출 시간)`으로 줄어든다. HD-2D 연출(combat-impact 히트스톱·카메라)이 길면 웨이트가 기본.

어느 것을 고르나: 브레이크/부스트 중심 → 라운드제. 속도 빌드·순서 조작이 재미 → CTB. 둘 다 원하면 라운드제 + "속도가 X배 이상이면 라운드에 2회 행동" 같은 임계 규칙 ⚠(직접 시뮬레이션해 볼 것).

## Source (WebSearch 요약으로 확인, 원문 미열람)
- Octopath 배율: https://octopathtraveler.fandom.com/wiki/Elemental_Break , https://gamefaqs.gamespot.com/boards/204212-octopath-traveler/76827623
- CotC 배율·회복 후 선행동: https://meowdb.com/db/octopath-traveler-cotc/damage-mechanics-explained
- 브레이크 = 턴 상실: https://en.wikipedia.org/wiki/Octopath_Traveler , https://www.destructoid.com/break-and-boost-system-guide-octopath-traveler-2/
- FFX CTB: https://grayfox96.github.io/FFX-Info/game-mechanics/ctb , https://gamefaqs.gamespot.com/ps2/197344-final-fantasy-x/faqs/31381 , https://gamefaqs.gamespot.com/boards/197344-final-fantasy-x/55473331
- `sort_custom` 비안정 정렬(직접 읽음): https://github.com/godotengine/godot/blob/master/doc/classes/Array.xml
