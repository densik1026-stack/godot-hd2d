---
name: game-check
description: 명령어 하나로 Godot 4 HD-2D 게임 전체를 검사한다 — 이 플러그인의 스킬 열 개(godot-hd2d 조명·포스트, game-ui-design, combat-impact, character-animation, game-polish, combat-math 전투 수치, godot-performance 성능, game-audio 오디오, level-design 맵 구성, pixel-sprite-pipeline 스프라이트)와 함께 담긴 kill-game-slop(AI 티·군더더기·잘못된 안내), bettermakegame(조작감·UI), game-vfx(이펙트)를 영역별 점검자로 돌리고, 영역 난이도를 자동 판단해 Haiku·Sonnet·Opus·Fable 서브에이전트에 나눠 맡기며, graphify 그래프와 ponytail 원칙으로 토큰을 아낀다. 기본은 보고만, --fix를 붙이면 확정 결함만 고친다. Use when 사용자가 "/game-check", "게임 전체 검사", "전체 점검", "한 번에 다 검사", "출시 전 점검", "퀄리티 검사 돌려줘"를 말할 때.
---

# 게임 전체 검사 (한 번에)

> Verification: 스킬 구조와 링크만 확인(2026-12-08). 실제 게임에 끝까지 돌린 기록은 아직 없다.

사용: `/godot-hd2d:game-check [경로] [--fix] [--only 영역,영역] [--quick]`
- 경로 생략 시 현재 폴더의 `project.godot`가 있는 곳.
- 기본은 **보고만** 한다. `--fix`는 "확정 결함"만, 영역 범위 안에서, 테스트를 지키며 고친다.
- `--quick`: T4 수집 + 문구 점검(A)만. `--only ui,copy` 처럼 영역을 골라도 된다.
- 보고는 한국어.

## 1. 토큰 아끼기 (처음에 한 번)

1. **ponytail 원칙**: 점검자는 필요한 파일만 읽고, 찾은 것만 짧게 보고한다. 칭찬·요약·재진술 금지. ponytail 플러그인이 켜져 있으면 그 규칙을 따르고, 없으면 이 줄이 대신한다.
2. **graphify**: `graphify-out/graph.json`이 있으면 파일을 통째로 읽지 말고 `graphify query "<질문>" --budget 1500`으로 필요한 연결만 가져온다. 없으면 `grep`/`Glob`로 찾고, 스크립트가 30개 이상이면 그래프를 만들지 사용자에게 한 줄로 제안만 한다(자동으로 만들지 않는다).
3. 점검자에게는 **파일 목록과 확인할 질문만** 넘긴다. 내 대화 내용을 통째로 넘기지 않는다.
4. 점검자 보고는 **결과 15줄 이하**, 아래 기록 형식으로만.

## 2. 수집 (T4, Haiku)

서브에이전트 하나(`route-t4`, 없으면 `model: haiku`)에 맡긴다. 읽기만 한다.
- `project.godot`: 렌더러, 해상도·스트레치, 입력 매핑
- 씬·스크립트·셰이더 목록과 줄 수, WorldEnvironment·Camera3D·라이트 노드 위치
- 화면에 나오는 문자열 전부(`text =`, `Label`, `Label3D`, 대화 데이터)와 파일:줄
- Godot 실행 파일이 있으면 game-playtest의 `playtest.py <프로젝트> --inspect`와 `{"monkey": 20}` 계획을 한 번 돌려 `report.md`를 첨부(실행 중 오류·충돌 수집)
- 테스트가 있으면(`tests/`) 실행 명령과 결과. Godot 실행 시 반드시 `timeout`을 건다(스크립트 오류 시 멈춤)
- 결과는 `game-check-out/inventory.md` 한 파일로

## 3. 영역별 점검 — 난이도에 따라 모델 분배

각 행은 서브에이전트 하나. **서로 독립이므로 한 메시지에서 동시에 띄운다.** 이 플러그인에 든 `godot-hd2d:route-t0`~`route-t4` 에이전트(개인 설치본 `route-tN`이 있으면 그것도 같음)를 `subagent_type`으로 쓰고, 없으면 general-purpose에 Agent 도구의 `model` 값을 직접 지정한다. **T0이 가장 어렵고(Fable) T4가 가장 쉽다(Haiku).**

| 영역 | 기본 난이도 → 모델 | 쓰는 스킬 | 보는 것 |
|---|---|---|---|
| A 문구·안내 | T3 → sonnet medium | kill-game-slop(있으면), game-ui-design | 군더더기 설명, 이미 아는 걸 또 말하는 문구, 실제 상태와 다른 안내(잠김/열림/보상), 한 값을 여러 번 표시하는 HUD |
| B UI/UX | T3 → sonnet medium | game-ui-design, bettermakegame(있으면) | 해상도·픽셀 폰트·정수 스케일, 포커스·패드, 비네트가 UI를 덮는지 |
| C 조명·포스트 | T2 → sonnet high | godot-hd2d (07 문서 7.8 체크리스트, 10·11 문서) | 렌더러에 맞는 기능만 쓰는지, Glow·DOF·SSAO 과다, Emission+라이트 쌍, 지터 |
| D 폴리시·분위기 | T1 → opus | game-polish | 0단계 분위기 단어에 어긋나는 요소, 정지 테스트, 움직임 예산, 세트 드레싱 |
| E 모션 | T1 → opus | character-animation | 예비동작, 타이밍, 이동 가감속, 입력 반응 100ms |
| F 타격감·이펙트 | T1 → opus | combat-impact, game-vfx(있으면) | 히트스톱·흔들림·플래시 강도 단계, 텔레그래프 가독성, 이펙트 정리(취소·씬 종료) |
| H 전투 수치 | T2 → sonnet high | combat-math | 치명타 확률·배율·상한, 파이프라인 순서(랜덤 1회), 전역 randf 사용, 연속 불운(PRD 필요 여부), 숫자가 데이터로 분리됐는지. 있으면 `scripts/test_crit_math.gd` 방식 시뮬레이션 |
| I 성능 | T2 → sonnet high | godot-performance | 창 모드로 `perf_probe` 측정(헤드리스 수치 금지), 프레임 p95, draw call, 그림자 라이트 수, 상시 `_process`. 룩을 깎는 제안은 "선택 제안"으로만 |
| J 오디오 | T3 → sonnet medium | game-audio | 버스 구성(Master/BGM/SFX/UI), 같은 효과음 반복 변주, 동시 재생 상한, BGM 전환·루프 지점, 볼륨 저장 |
| K 맵 구성 | T1 → opus | level-design | 도착 화면 3초 테스트, 문·계단 방향, 전경 가림, 길 안내, 세이브·조우 간격. 있으면 `dungeon_graph.py`·`level_budget.py` |
| L 스프라이트 | T3 → sonnet medium | pixel-sprite-pipeline | `sprite_post.py --check`로 반투명·색 흔들림·기준선, 임포트 설정(Nearest·밉맵 끔), `pixel_size` 통일 |
| G 종합 판단 | T0 → fable | A~L 결과 전부 | 영역 간 충돌(예: "금빛은 길에만" 규칙 vs 이펙트), 우선순위, 고칠 순서 |

### 난이도 자동 판단 (영역마다, 띄우기 전에 즉시)

| 등급 | 기준 | 에이전트 / 모델 |
|---|---|---|
| T0 | 방향·우선순위·트레이드오프 결정, 영역 간 충돌, 종합 | route-t0 / fable |
| T1 | 원인 불명, 여러 시스템이 얽힘, 실행 화면 판단 필요 | route-t1 / opus |
| T2 | 파일 여러 개, 조사·판단이 조금 필요한 점검 | route-t2 / sonnet high |
| T3 | 체크리스트 대조, 범위가 분명 | route-t3 / sonnet medium |
| T4 | 목록·수집·문자열 추출, 정답이 하나 | route-t4 / haiku |

- 올리는 규칙: 해당 영역 파일이 많거나(스크립트 10개 이상) 이전 검사에서 같은 문제가 반복됐으면 한 단계 어렵게(숫자 −1) 잡는다. 애매하면 한 단계 어렵게.
- 내리는 규칙: `--quick`이거나 영역에 해당 코드가 거의 없으면(예: 전투 없음 → F는 "해당 없음" 한 줄로 끝, 에이전트 띄우지 않음).
- T1~T4 점검자 프롬프트에는 반드시 넣는다: "예상보다 어려우면 멈추고 `ESCALATE: <이유>`만 답하라." ESCALATE가 오면 한 단계 어렵게(숫자 −1) **한 번만** 다시 띄운다.
- 사용자가 모델을 직접 지정하면 그것이 우선한다.
- 스킬이 설치돼 있지 않으면(kill-game-slop 등) 그 영역은 이 플러그인 스킬만으로 점검하고 보고에 "○○ 미설치로 범위 축소"를 한 줄 적는다.

### 점검자 프롬프트 틀

```
<영역 이름> 점검. 프로젝트: <절대경로>. 읽기 전용(--fix가 아니면 아무것도 고치지 마라).
먼저 읽을 것: <스킬 SKILL.md 경로>와 필요한 references 한두 개만. 수집 결과: game-check-out/inventory.md.
graphify-out/graph.json이 있으면 graphify query로 찾아라.
확인할 질문: <표의 "보는 것">.
보고: 아래 형식, 15줄 이하, 한국어. 확인 못 한 것은 "미확인"으로.
예상보다 어려우면 ESCALATE: <이유>만 답하라.
```

## 4. 기록 형식 (모든 점검자 공통)

```
[영역-번호] 판정: 확정 결함 | 가설 | 선택 제안 | 유지
근거: 파일:줄 / 스크린샷 / 테스트 출력 (근거 종류를 섞지 않는다)
영향: 플레이어가 겪는 일 한 줄
고칠 것: 가장 작은 변경 한 줄 (가설이면 "확인 방법")
```

- 스크린샷 한 장으로 타이밍·소리·입력 반응을 판정하지 않는다.
- 의도된 연출(과장, 일부러 둔 중복 표시, 접근성용 중복 신호)은 "유지".
- 문제가 없으면 "확정 결함 없음"이 정답이다. 개수를 채우지 않는다.

## 5. 종합 (T0, Fable)

G 점검자(`route-t0`, 없으면 `model: fable`)에 A~F, H, I 보고만 넘긴다(원본 파일 X). 결과:
1. **지금 고칠 것** — 확정 결함, 영향 큰 순, 최대 10개
2. **확인 필요** — 가설과 확인 방법
3. **선택 제안** — 분위기 단어 기준으로 득실 한 줄씩
4. 영역 간 충돌과 결정이 필요한 것(사용자에게 물을 것)

최종 보고서: `game-check-out/REPORT.md`. 사용자에게는 1번 목록과 4번 질문만 짧게 전한다.

## 6. --fix 일 때

- 1번 "지금 고칠 것"만, 항목마다 같은 난이도 표로 모델을 골라 맡긴다. 같은 파일을 두 에이전트가 동시에 고치지 않는다(파일이 겹치면 순서대로).
- 고치기 전 기준 테스트·스크린샷을 남기고, 고친 뒤 같은 조건으로 다시 돌린다. 테스트가 하나라도 깨지면 그 변경을 되돌린다.
- 규칙·밸런스·스토리 결정은 고치지 않고 4번 질문으로 넘긴다.

## 7. 마무리 보고 (한 줄씩)

- 어떤 영역을 어떤 모델이 맡았는지 (ESCALATE 포함)
- 확인 못 한 것: 실제 플레이, 소리, 기기 성능 등
