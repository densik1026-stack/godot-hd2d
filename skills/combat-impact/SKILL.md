---
name: combat-impact
description: 전투 스킬의 타격감(임팩트)을 층층이 쌓는다 — 히트스톱(전역·국소, 일반 0.08/크리 0.16/피니셔 0.25초), trauma² 카메라 흔들림, HDR 히트 플래시, 넉백+squash, 임팩트 파티클(HDR 플래시·스파크·링·데칼), 데미지 숫자 팝, 3중 레이어 타격음, 피니셔 색수차 펄스, 임팩트 프레임, 강도 3단계(일반·크리·피니셔)와 magnitude 클램프, 효과를 태그 하나로 발사하는 피드백 구조, 레이어 토글로 튜닝, 저체력 지속 화면 효과, 가독성(텔레그래프·과잉 금지)과 흔들림 옵션, 실제 게임의 히트스톱 프레임 수(격투 9/11/13f, 스매시 공식, Nuclear Throne)와 연타·겹침 처리, 방향 카메라 킥, 브레이크·부스트·필살기 컷인 배분. Godot 4 Forward+ HD-2D(Sprite3D) 스크립트·셰이더 포함. Use when 사용자가 "타격감", "스킬 임팩트", "손맛", "히트스톱", "화면 흔들림", "피격 이펙트", "데미지 숫자", "스킬 연출이 약해", "juice", "game feel", "필살기 연출", "히트스톱 몇 프레임", "연타하면 멈춤이 이상해", "카메라 킥", "브레이크 연출", "부스트 연출", "컷인"을 말할 때. 공격 모션 자체(예비동작·스미어·타이밍)는 character-animation 스킬과 함께 쓴다.
---

# 전투 타격감 (Combat Impact)

> Verification: not verified by execution (2026-12-10, 이 머신에 Godot 없음). 값과 코드는 영상 화면에서 옮겼고, 3D(HD-2D)로 옮긴 부분은 ⚠ 또는 "추론"으로 표시했다. W 출처는 웹 검색 요약만 읽었다(원문 미열람). **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/impact_fx.gd`(겹친 히트스톱 연장, 연타 넉백 원위치 복귀, 카메라 킥). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 접촉 프레임 한 번에 6~8개 층이 같은 프레임에 터지고, 강도가 일반·크리·피니셔로 갈리며, 하나씩 켜고 끄며 튜닝할 수 있고, 정보를 가리지 않는 타격.
출처 영상 여섯 편: [I1] Godot 6레이어 타격감(코드 전체), [I2] Godot 3D 히트 이펙트(파티클·데칼), [I3] UE5 피드백 시스템(히트스톱·임팩트 프레임·곡선), [I4] "Juice it or lose it", [I5] 게임 필 10가지, [I6] 게임 필의 과학.

## 원칙 세 줄
1. **최소 입력에 최대 출력**: 행동 하나에 여러 반응을 연쇄로 묶는다 I4 [t=0:00:55] [t=0:01:25]
2. **같은 프레임에**: 히트스톱·흔들림·플래시가 같은 프레임에 떨어져야 무게가 생긴다 I1 [t=0:03:14]
3. **필은 조작과 맥락 위의 층**: 조작·맥락 없이 폴리싱만 있으면 장식이다. 정보를 가리면 뺀다 I6 [t=0:02:40] [t=0:15:03]

## 진단

| 증상 | 빠진 층 | 고칠 곳 |
|---|---|---|
| 칼이 허공을 스치듯 미끄러짐 | 히트스톱 | [references/01-impact-layers.md](references/01-impact-layers.md) 1.1 |
| 맞았는지 모르겠음 | 히트 플래시 | 01 문서 1.3 |
| 무게가 없음, 가벼움 | 흔들림, 넉백, 저음 | 01 문서 1.2, 1.4, 1.7 |
| 힘이 어디로 갔는지 안 보임 | 넉백 방향 + squash | 01 문서 1.4 |
| 타격점이 밋밋함 | HDR 플래시, 스파크, 링, 데칼 | 01 문서 1.5, 1.6 |
| 일반 공격과 필살기가 똑같음 | 강도 3단계 없음 | 01 문서 1.9 |
| 같은 소리 반복이 기계적 | 피치 랜덤, 3중 레이어 | 01 문서 1.7 |
| 값 바꾸려면 파일 여러 개를 고침 | 피드백 구조 없음 | [references/02-feedback-system.md](references/02-feedback-system.md) |
| 효과가 많아 정신없음, 무슨 공격인지 안 읽힘 | 가독성 규칙 없음 | [references/03-jrpg-battle.md](references/03-jrpg-battle.md) 3.4 |
| 연타 스킬이 뚝뚝 끊기거나 멈춤이 일찍 풀림 | 타수와 무관한 스톱 길이, 겹친 타이머 | [references/04-real-game-numbers.md](references/04-real-game-numbers.md) 4.1 |
| 흔들리긴 하는데 어느 쪽에서 맞았는지 모름 | 방향 킥 없음 | 04 문서 4.2 |
| 이펙트는 다 있는데 여전히 약함 | 적이 너무 여러 대를 버팀 | 04 문서 4.3 |
| 브레이크·부스트·필살기가 일반 공격과 같은 무게 | 시스템 고비에 연출 배분 없음 | 03 문서 3.6 |

## 공략 순서 (I1·I5의 추가 순서 + 비용 대비 효과)

| 순서 | 층 | 핵심 값 | 근거 |
|---|---|---|---|
| 0 | 역할 색 구분(아군·적·배경) | — | I4 [t=0:02:15] |
| 1 | 히트스톱 | 0.08 / 0.16 / 0.25초, 타이머는 time_scale 무시 | I1 [t=0:01:29] |
| 2 | 카메라 흔들림 | trauma 0.35 / 0.6 / 1.0, 흔들림 = trauma², 감쇠 1.5/초 | I1 [t=0:01:59] |
| 3 | 히트 플래시 | HDR 흰색 1.6, 0.12초, 이전 트윈 kill | I1 [t=0:02:33] [t=0:02:59] |
| 4 | 넉백 + squash | squash (1.25, 0.75) → ELASTIC 0.4초, 무기 클수록 멀리 | I1 [t=0:03:40] I5 [t=0:05:58] |
| 5 | 타격점 VFX | HDR 플래시 RAW (8, 0.8, 0)→(1, 0.5, 0.2), 수명 0.25, Explosiveness 1 | I2 [t=0:05:52] [t=0:06:35] |
| 6 | 데미지 숫자 | 1.8배 → 0.15초 BACK, 0.7초 상승, 0.25초 페이드 | I1 [t=0:04:31] |
| 7 | 타격음 3중 | 저·중·고 동시, 피치 0.9~1.1, 피니셔만 붐 0.55~0.62 | I1 [t=0:06:54] |
| 8 | 피니셔 화면 효과 | 색수차 0.025 → 0, 0.35초 | I1 [t=0:08:05] |
| 9 | 조명 반짝임, 표면 자국, 잔해 | 절제 | I5 [t=0:03:29] [t=0:04:45] |

## 핵심 규칙
- 모든 층은 `일반 / 크리 / 피니셔` 3단계 값을 갖는다. 피니셔는 새 효과가 아니라 "모든 층의 볼륨을 올린 것" I1 [t=0:07:05]
- magnitude 하나로 스케일하되 층마다 최소·최대를 둔다(흔들림 0.2~2.0배, 히트스톱 0.05~0.3초) I3 [t=0:02:35] [t=0:09:45]
- 효과의 "모양"은 0~1 곡선, "길이"는 Duration으로 분리한다. 길이만 바꿔도 성격이 유지된다 I3 [t=0:05:35]
- 처음엔 과장된 값으로 보이게 만든 뒤 줄인다 I3 [t=0:03:55]
- 레이어마다 토글을 둬서 켜고 끄며 기여도를 본다 I1 [t=0:01:00] I4 [t=0:02:25]
- 연타 대비: 트윈을 쓰는 효과는 새로 시작하기 전에 `kill()` I1 [t=0:02:55]
- 1을 넘는 HDR 색 + Glow로 임팩트를 빛나게 I1 [t=0:04:48] I2 [t=0:05:25]
- 사운드가 가장 싼 손맛이다. 겹치는 순간 소리만 넣어도 부딪힌 것처럼 보인다 I4 [t=0:07:45] [t=0:08:15]
- 흔들림은 강력하니 아껴 쓰고, 옵션에서 줄이거나 끌 수 있게 I4 [t=0:12:37] I5 [t=0:08:46]
- 적을 그냥 지우지 않는다. 처치에는 무언가 일어나야 한다 I5 [t=0:06:35]
- 큰 기술일수록 텔레그래프(예비)에 프레임을 더 준다 I6 [t=0:14:51]
- 히트스톱 길이는 타수가 정한다: 1타 스킬은 0.13~0.23초까지, 연타의 중간 타는 1~3프레임, 마지막 타만 길게. 등급 차이는 2프레임 이상 W1 W2 W3 ⚠
- 흔들림(크기)과 킥(방향)은 다른 층이다. `ImpactFX.hit()`이 둘 다 낸다 W3

## 빠른 시작 (Godot 4, HD-2D)
1. [scripts/impact_fx.gd](scripts/impact_fx.gd)를 오토로드 `ImpactFX`로 등록, 전투 씬에서 `ImpactFX.camera = $Camera3D`
2. 캐릭터·적 AnimatedSprite3D마다 `ImpactFX.bind_sprite(sprite, preload("res://sprite_flash.gdshader"))` ([scripts/sprite_flash.gdshader](scripts/sprite_flash.gdshader)). 스프라이트 원점은 발밑(character-animation 03 문서 3.4)
3. WorldEnvironment Glow 켜기(HDR 플래시가 번지게)
4. 공격 애니메이션의 접촉 프레임에서 `ImpactFX.hit(victim_sprite, attacker.global_position, hit_point, dmg, ImpactFX.Tier.CRIT)` (프레임 신호는 character-animation 03 문서 3.2)
5. 01 문서 1.6대로 `hit_vfx.tscn`(플래시+스파크+데칼+AnimationPlayer)을 만들어 `ImpactFX.hit_vfx`에 넣기
6. 피니셔용: CanvasLayer + 전체 ColorRect(Mouse Filter Ignore) + [scripts/rgb_split.gdshader](scripts/rgb_split.gdshader) → `ImpactFX.rgb_split`
7. 디버그 키로 `ImpactFX.layers`를 하나씩 끄고 켜며 비교 I1 [t=0:08:24]

## Troubleshooting (I1 [t=0:08:36] 점검표 + HD-2D)
- 히트스톱 후 게임이 영원히 멈춤 → `create_timer(d, true, false, true)`의 마지막 `true`(ignore_time_scale)
- 아무것도 빛나지 않음 → 3D는 WorldEnvironment Glow, 파티클은 Color Ramp **Use HDR** I2 [t=0:05:25]
- 전체 화면 ColorRect가 클릭을 막음 → Mouse Filter = Ignore
- 히트스톱 중 흔들림도 멈춤 → 흔들림을 실시간(`Time.get_ticks_usec`)으로 계산(impact_fx.gd)
- Align Y 스파크가 이상하게 돌아감 → 빌보드를 끈 셰이더 사용 I2 [t=0:09:05]
- 데칼이 스파크 위에도 찍힘 → Decal Cull Mask에서 이펙트 전용 레이어(3) 제외 I2 [t=0:12:38]
- 임팩트 쿼드가 바닥을 자르는 직선이 보임 → ProximityFade 0.2 I2 [t=0:14:17]
- 스프라이트 플래시를 넣으니 빌보드가 사라짐 → material_override가 원래 설정을 덮음, sprite_flash.gdshader의 `y_billboard` 사용
- 연타 중 히트스톱이 일찍 풀림 → 먼저 건 타이머가 뒤의 스톱을 끊는다. 끝 시각 하나를 늘리는 방식으로(impact_fx.gd `hit_stop`, 04 문서 4.1)
- 히트스톱 중 데미지 숫자·UI 트윈도 멈춤 → Godot 4.4+ `Tween.set_ignore_time_scale(true)` W6
- 숙련 플레이어가 효과를 끄고 싶어 함 → 효과가 정보를 가린다는 신호 I6 [t=0:15:03]

## Source
- [I1] "How to Make Hits Feel Powerful in Godot (6 Layers)" — MrWonderHow — https://www.youtube.com/watch?v=g5MILloyWIk (8:48). 영어 원본 자막. Godot 2D 코드 화면 그대로. 약 8분 유용
- [I2] "GODOT 4 - Hits and Impact Effects Tutorial" — Le Lu — https://www.youtube.com/watch?v=GeParYI2J6I (18:06). 영어 원본 자막. Godot 3D GPUParticles3D, 비주얼 셰이더, 데칼. 약 16.5분 유용
- [I3] "Game Feel Made Simple: Screen Effects + Hit Stop + Impact Frames | Agentic FeedbackFX | UE5.7" — Insodimension — https://www.youtube.com/watch?v=h04ctTuJqEo (23:12). 영어 원본 자막. UE5 유료 플러그인 시연 → 구조와 값만 사용, Godot 대응은 추론. 약 17분 유용 / 6분 건너뜀(홍보)
- [I4] "Juice it or lose it" — Martin Jonasson & Petri Purho — https://www.youtube.com/watch?v=Fy0aCDmgnxg (15:36). 영어 원본 자막. 약 14.5분 유용
- [I5] "10 Ways to Improve Game Feel" — Design Diary — https://www.youtube.com/watch?v=qCj9CZoAvFY (10:36). 영어 원본 자막. 약 9.5분 유용
- [I6] "The Art and Science of Game Feel" — The Game Overanalyser — https://www.youtube.com/watch?v=EDElfx2qo_M (22:24). 영어 원본 자막. 약 21분 유용
- 아래 W는 2026-12-10 웹 검색 **결과 요약만** 읽음(이 세션은 페이지 열람이 차단됨). 수치는 원문 재확인 필요
- [W1] SmashWiki "Hitlag" — https://www.ssbwiki.com/Hitlag (멜레 공식, 상한) / 사용자 초안 https://www.ssbwiki.com/User:CanvasK/Sandbox (15% 예시)
- [W2] Sonic Hurricane "Impact Freeze" — https://sonichurricane.com/?p=1043 / Critpoints "Hitstop/Hitfreeze/Hitlag/Hitpause" — https://critpoints.net/2017/05/17/hitstophitfreezehitlaghitpausehitshit/ / 사쿠라이 칼럼 기사 — https://mynintendonews.com/2015/11/12/sakurai-talks-about-the-term-hitstop-used-in-fighting-games/
- [W3] Infovore "Making Game Feel"(RPS 2013 Nijman 인터뷰 인용) — https://infovore.org/?p=5275 / https://makegamessa.com/discussion/1344/vlambeer-s-jn-talks-about-nuclear-throne-juice
- [W4] Bevy 예제 "2D Screen Shake"(Eiserloh GDC 2016 기반) — https://bevy.org/examples/camera/2d-screen-shake/ / GDC Vault — https://gdcvault.com/play/1023146/Math-for-Game-Programmers-Juicing
- [W5] Godot 포럼 "Game feel checklist for Godot 4" — https://forum.godotengine.org/t/game-feel-checklist-for-godot-4-hit-stop-trauma-shake-coyote-time-and-more/145340 / "Hit-stop and screen shake in Godot 4" — https://forum.godotengine.org/t/tutorial-hit-stop-and-screen-shake-in-godot-4-autoload-trauma-camera-mit/145240 / https://dev.to/saltmire/godot-4-screen-shake-and-hit-stop-in-one-script-11eh
- [W6] Godot 포럼 "How to make a tween independent of time_scale?" — https://forum.godotengine.org/t/how-to-make-a-tween-independent-of-time-scale/53656 / https://uhiyama-lab.com/en/notes/godot/hit-feedback-hitstop/
- [W7] Unreal Engine 개발자 인터뷰(Octopath Traveler II) — https://www.unrealengine.com/developer-interviews/octopath-traveler-ii-builds-a-bigger-bolder-world-in-its-stunning-hd-2d-style / Vooks 인터뷰 — https://www.vooks.net/rapid-fire-interview-chatting-with-the-developers-of-octopath-traveler-2/ / https://gonintendo.com/contents/17880-square-enix-aimed-to-inject-more-drama-with-octopath-traveler-ii-s-battles / 부스트 규칙 — https://www.destructoid.com/break-and-boost-system-guide-octopath-traveler-2/
- [W8] Megami Tensei Wiki "All-Out Attack" — https://megamitensei.fandom.com/wiki/All-Out_Attack / 재현 기록 — https://note.com/gom/n/n639040d5f920
- [W9] Game Developer "Vlambeer co-founder shares advice on building better action games" — https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games / 강의 자료 — https://medienwissenschaft.uni-bayreuth.de/wp-content/uploads/GxD-10-Game-Feel.pdf
- 2026-12-08 video-to-skill로 추출, 컨택트 시트 전부 검토(I1 21, I2 34, I3 34, I4 12, I5 11, I6 22)
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
