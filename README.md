# godot-hd2d — Claude Code 플러그인

> **스킬 21개를 한 장으로 정리한 목록: [SKILLS.md](SKILLS.md)** (무엇을 하는지, 어떤 말에 켜지는지, 자주 쓰는 조합)

Godot 4(Forward+)에서 HD-2D 씬(3D 월드 위 2D 픽셀 캐릭터, GridMap 레벨, 그림자, Glow, DOF, 비네트, 갓레이), 8방향 캐릭터·카메라 기준 이동, 떨림 제거·손맛 같은 모션 개선, 볼류메트릭 포그·GI 같은 그래픽 품질, 3D 픽셀화 셰이더, 그래픽 마감(라이트 카드, 그림자 프록시, 데칼, 전경 가림, 흔들리는 풀, 주간·야간·던전 조명 레시피), Compatibility 렌더러 대체 기법, UI/UX(픽셀 폰트, 테마, 대화창, 패드 조작)까지 Claude에게 가르치는 스킬이다. 튜토리얼 영상 여덟 편과 공식 문서·포럼 자료에서 추출했다(출처는 `skills/godot-hd2d/SKILL.md` 끝).

함께 들어 있는 **game-ui-design** 스킬은 촌스러운 게임 UI를 다듬는 과정(장르 관습 조사, 정보 표, 위계, 팔레트, 모양 언어, Godot Theme 레시피, UI 모션)을 담았다. 출처는 `skills/game-ui-design/SKILL.md` 끝.

1.5.0에서 세 스킬이 추가됐다(영상 15편에서 추출, 출처는 각 SKILL.md 끝):
- **combat-impact**: 전투 스킬 타격감. 히트스톱, trauma 흔들림, HDR 히트 플래시, 넉백, 3D 임팩트 파티클·데칼, 데미지 숫자, 3중 타격음, 피니셔 색수차, 일반·크리·피니셔 3단계, 피드백 구조
- **character-animation**: 이동·공격·스킬 모션. 예비동작과 실루엣 반전, 스미어 프레임, 프레임별 ms 타이밍, 걷기·아이들, 가속·감속, 입력 100ms, 캔슬 창, AnimatedSprite3D 구현
- **game-polish**: 게임 전체 퀄리티와 그래픽 디테일. 정체성 먼저, 마감 5패스, 앰비언트 파티클, 흔들리는 풀, 움직임 예산, 월드 반응, 세트 드레싱, 픽셀 디테일, 페이싱

1.6.0에서 **game-check**(`/godot-hd2d:game-check`)가 추가됐다: 명령어 하나로 위 스킬 전부와, 설치돼 있으면 kill-game-slop·bettermakegame·game-vfx까지 영역별로 돌려 전체를 검사한다. 영역 난이도를 판단해 Haiku(수집)·Sonnet(체크리스트)·Opus(원인 분석)·Fable(종합 판단)에 나눠 맡기고, graphify 그래프가 있으면 그것으로 읽어 토큰을 아낀다. 기본은 보고만, `--fix`로 확정 결함만 고친다.

1.7.0에서 외부 스킬 세 개를 함께 담았다(모두 MIT, 원저작자 Ddrubok, 각 폴더의 LICENSE 유지, 수정 없음):
- **kill-game-slop** — 군더더기 문구, 실제 상태와 다른 안내, 어긋난 연출 점검 ([원본](https://github.com/Ddrubok/kill-game-slop))
- **bettermakegame** — 조작감·타격감·UI/HUD 설계와 개선 ([원본](https://github.com/Ddrubok/bettermakegame))
- **game-vfx** — 게임풍에 맞는 이펙트 제작·내보내기·연결 ([원본](https://github.com/Ddrubok/game-vfx), Three.js 고지는 NOTICE.md)

1.8.0에서 두 스킬이 추가됐다(둘 다 Godot 4.7.2에서 자체 테스트 통과):
- **combat-math** — 치명타 확률·배율·상한, 데미지 파이프라인 순서, 스탯→확률 체감 곡선, 연속 불운 방지 PRD(C를 이분법으로 계산), 방어 공식, 시드 RNG, 몬테카를로 밸런스 회귀 테스트
- **godot-performance** — 측정 먼저(perf_probe.gd로 프레임 p95·draw call JSON 리포트), 병목 분류, draw call·조명·파티클·스크립트·메모리 최적화, Low/Medium/High 품질 티어. 합의한 룩은 묻지 않고 깎지 않는다

1.9.0에서 난이도별 모델 분배가 플러그인에 들어왔다(클라우드 세션·다른 기기에서도 동작):
- **에이전트 5개** `godot-hd2d:route-t0`(Fable) · `route-t1`(Opus) · `route-t2`(Sonnet high) · `route-t3`(Sonnet medium) · `route-t4`(Haiku). T0이 가장 어렵다
- **model-route** 스킬 — 작업을 T0~T4로 판정해 위 에이전트에 맡기고, 어려우면 ESCALATE로 한 단계 올린다. game-check도 이 에이전트를 쓴다

1.10.0에서 **pixel-outline** 스킬이 추가됐다(Godot 4.7.2 창 모드 자체 테스트 40/40 통과): 건물·소품 픽셀 테두리. 깊이/노멀 후처리 외곽선과 볼록 모서리 하이라이트, selout 색 규칙(검은 선 대신 한 단계 어두운 색), 먼 바닥 가짜 선 제거(깊이 비례 임계값), 원근·직교 카메라, stencil로 건물만 켜기(캐릭터 무변경), Sprite3D 텍셀 외곽선. GPU 비용 약 +0.1~0.2ms(720p)

1.11.0에서 스킬 네 개가 추가되고 기존 스킬 열 개가 보강됐다(글 자료 조사 기반. 이번에는 영상을 보지 못했다 — 클라우드에서 YouTube가 막힘):
- **game-audio** — 오디오 버스, 효과음 변주·동시 재생, BGM 전환(전투 진입·승리·복귀), 덕킹, 리버브 구역, 음량 기준, 오디오 매니저 스크립트
- **level-design** — 고정 카메라 맵 가독성, 마을·던전·필드 구조, 조우·세이브 간격, 맵 크기 계산기·던전 그래프 검사기(Python), 씬 전환 스크립트
- **pixel-sprite-pipeline** — PixelLab API(공식 스펙 대조) → 후처리(`sprite_post.py`: 팔레트 통일·외톨이 픽셀·발 기준 정렬) → Godot 임포트 → 검수표
- **watch-video** — 영상 URL·파일을 시간표시 프레임 시트와 자막으로 바꿔 Claude가 직접 보고 타이밍을 잰다(YouTube는 PC에서, 클라우드에서는 파일로)
- 보강: godot-hd2d(물·날씨·주야·정렬·4.4~4.7 버전 보정), combat-impact(실측 히트스톱 수치, `impact_fx.gd` 버그 3건 수정), character-animation(입력 버퍼·판정 동기화·픽셀 제작), game-polish(화면 전환·상호작용·팔레트), pixel-outline(가독성·버전 메모), game-ui-design(JRPG 화면·한글 픽셀 폰트·접근성·포커스), combat-math(약점/브레이크·턴 순서·상태이상·성장), godot-performance(셰이더 끊김·물리 보간·Jolt·파티클), game-check(오디오·맵·스프라이트 영역 추가)
- `tests/smoke/run.sh <godot>` — 스킬 스크립트를 임시 프로젝트로 모아 돌리는 런타임 스모크 테스트(Godot 4.7.2 통과)

1.12.0 — Godot 4.7.2 호환 검증과 **turn-battle** 스킬:
- **turn-battle** — 라운드제(옥토패스형) 턴 전투 뼈대. 규칙 루프 `battle_loop.gd`가 수치(combat-math)·메뉴·연출과 분리돼 있어 헤드리스로 전투 전체를 테스트한다(4.7.2에서 10개 체크 통과: 시드 재현, 브레이크로 턴 상실, 복귀 시 선행동 등)
- `tests/snippets/run.sh <godot>` — 스킬 문서의 GDScript 조각 58개를 전부 뽑아 4.7.2에서 컴파일. 엔진 API 오류 1건(`assert` 메시지에 NodePath)을 찾아 고쳤고 나머지는 통과(문맥이 없는 조각이라 타입을 모르는 변수의 멤버 호출은 검사되지 않는다)

1.13.0 — **game-playtest**: Claude가 게임을 직접 돌려 본다. 입력 계획(JSON)을 게임에 넣어 조작하고, 엔진 녹화를 시간표시 프레임 시트로 바꿔 화면을 보고, 스크립트 오류·충돌·멈춤을 "어느 조작 직후, 영상 몇 초"로 묶은 보고서를 만든다. 무작위 입력(몽키) 포함, 게임 프로젝트는 고치지 않는다. Godot 4.7.2에서 자체 테스트 통과. watch-video의 프레임 시각 라벨도 정확해졌다(전에는 훑어보기에서 간격의 절반까지 어긋남).

1.14.0 — 영상 자막에서 뽑은 두 가지: **game-work-rules**(AI와 게임 만들 때 작업 규칙 네 가지를 게임 프로젝트 CLAUDE.md에 넣는 스킬: 모르면 묻기, 동의부터 하지 않기, 직접 실행해 확인, 배운 점 기록)와 pixel-sprite-pipeline 05 문서(PixelLab 외 오픈소스 도구). watch-video는 영상이 막혀도 자막만 받아 남긴다(3회 재시도).

1.15.0 — **pixel-fx**: 오픈소스 pixelfx(MIT, 코드로 그리는 픽셀 이펙트 244개)에서 고르기·색 바꾸기·새로 만들기 → 스프라이트 시트 → `sheet_to_godot.py`로 SpriteFrames(.tres). 변환기는 자체 테스트와 Godot 4.7.2 로드로 확인했고, pixelfx 도구 자체는 실행해 보지 못했다. game-work-rules에 선택 블록 "설계 규칙"(SOLID의 Godot 번역) 추가. 전체 목록은 `SKILLS.md`.

## 설치 (Claude 데스크톱 앱 Code 탭 / Claude Code)

메시지 입력창에 입력:

```
/plugin install godot-hd2d --marketplace densik1026-stack/godot-hd2d
```

(Claude Code 2.1.275 이전 버전: `/plugin marketplace add densik1026-stack/godot-hd2d` 다음 `/plugin install godot-hd2d@godot-hd2d`)

설치 후 새 세션부터 "HD-2D", "옥토패스 스타일" 같은 말을 하면 자동으로 쓰이고, `/godot-hd2d:godot-hd2d`로 직접 부를 수도 있다.

업데이트: `/plugin marketplace update godot-hd2d` · 삭제: `/plugin uninstall godot-hd2d`

## 수동 설치 (플러그인 없이 스킬만)

```powershell
git clone https://github.com/densik1026-stack/godot-hd2d.git "$env:TEMP\godot-hd2d"
Copy-Item -Recurse "$env:TEMP\godot-hd2d\skills\godot-hd2d" "$HOME\.claude\skills\godot-hd2d"
```

## 주의

- 스킬의 scripts/는 Godot 4.7.2에서 로드·스모크 테스트를 통과했지만(Compatibility 렌더러), 문서 속 코드 조각과 수치 대부분은 실행·화면 검증을 하지 않았다. 확인하지 못한 값은 각 스킬의 `references/99-uncertainties.md`에 있다.
- `skills/godot-hd2d/scripts/vignette.gdshader`는 godotshaders.com의 "Color vignette"를 Godot 4용으로 고친 것이다. 원본 라이선스는 확인하지 않았다.
