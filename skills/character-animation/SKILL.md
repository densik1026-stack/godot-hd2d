---
name: character-animation
description: 픽셀 스프라이트 캐릭터의 움직임·공격·스킬 모션을 "밋밋함"에서 "힘 있음"으로 바꾼다 — 예비동작(안티시페이션)과 실루엣 반전, 1프레임 스미어(늘이기형·멀티플형·잔상), 타이밍과 스페이싱(긴 예비·짧은 동작·정점 홀드·프레임별 ms), 팔로스루와 회복, 2프레임 걷기, 아이들의 생기, 이동 가속·감속(ADSR), 입력 반응 100ms 예산, 캔슬 창, Godot 4 AnimatedSprite3D 프레임별 길이·타격 프레임 신호·발밑 기준 squash·전진 런지·잔상, 입력 버퍼(4~9프레임)와 코요테 타임, 발동·지속·경직과 히트박스 타이밍, AnimationPlayer Call Method 트랙으로 타격 이벤트 동기화, 걷기·공격 프레임 수, 서브픽셀 애니메이션, 12원칙의 픽셀 적용. Use when 사용자가 "공격 모션이 약해", "스킬 모션", "캐릭터 움직임이 어색해", "애니메이션 타이밍", "스미어 프레임", "예비동작", "걷기 애니메이션", "이동이 미끄러워/굼떠", "아이들 모션", "타격 프레임", "입력이 씹혀", "선입력", "입력 버퍼", "코요테 타임", "히트박스 타이밍", "메서드 트랙", "몇 프레임으로 그려", "서브픽셀", "애니메이션 12원칙"을 말할 때. 타격 순간의 화면 연출(히트스톱·흔들림·플래시)은 combat-impact 스킬, 3D 위 스프라이트 지터와 카메라는 godot-hd2d 스킬과 함께 쓴다.
---

# 캐릭터 애니메이션 — 움직임, 공격, 스킬 모션

> Verification: not verified by execution (2026-12-10, 이 머신에 Godot 없음). 값은 영상 화면에서 옮겼다. B 출처는 웹 검색 요약만 읽었다(원문 미열람). ⚠ 표시는 영상 밖 추론이거나 화면에서 확인하지 못한 부분이다. **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/attack_anim.gd`(로드만). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 무엇을 할지 읽히고(예비동작), 빠르게 느껴지고(스미어·스페이싱), 무게가 실리며(정점 홀드·회복), 입력에 바로 답하는(100ms·캔슬) 캐릭터 모션.
출처 영상 여덟 편: [A1] 스미어 프레임, [A2] 픽셀 타이밍·스페이싱, [A3] 적 애니메이션(예비동작+공격), [A4] 공격 프레임 생성·덧칠 흐름, [A5] 게임 필의 과학(입력 지연·ADSR·캔슬), [A6] 픽셀 팁 30(타이밍 표), [A7] 게임 필 10가지(반동·squash), [A8] 2D 게임 마감(아이들의 생기).

## 진단 — 무엇이 아쉬운지 먼저 짚는다

| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 공격이 갑자기 튀어나옴, 무슨 기술인지 안 읽힘 | 예비동작 없음, 예비와 공격 실루엣이 비슷함 | [references/01-attack-motion.md](references/01-attack-motion.md) 1.2 |
| 휘두르기가 순간이동처럼 끊김 | 가장 빠른 구간에 스미어 없음 | 01 문서 1.3 |
| 모든 프레임이 같은 길이라 힘이 없음 | 균일 타이밍(예: 전 프레임 100ms) | 01 문서 1.4 |
| 맞는 순간이 안 느껴짐 | 정점(접촉) 프레임이 짧음, 회복 없이 바로 아이들 | 01 문서 1.4, 1.5 |
| 걷기가 통통 튀기만 함 | 몸만 위아래, 다리 접촉 포즈 없음 | [references/02-movement-idle.md](references/02-movement-idle.md) 2.1 |
| 서 있으면 종이 인형 | 아이들에 숨·깜빡임·2차 움직임 없음 | 02 문서 2.2 |
| 이동이 뻣뻣하거나 미끄러움 | 가속·감속(A/R) 램프가 0이거나 너무 김 | 02 문서 2.3 |
| 버튼을 눌러도 굼뜸 | 시작 애니가 길고 끝까지 잠김 | 02 문서 2.4 |
| 눌렀는데 안 나감(입력이 씹힘), 가장자리에서 억울하게 떨어짐 | 입력 버퍼·코요테 타임 없음 | [references/04-buffer-hitbox-sync.md](references/04-buffer-hitbox-sync.md) 4.1, 4.2 |
| 안 닿았는데 맞음, 판정이 애니와 어긋남, 메서드 트랙이 안 불림 | 판정 구간·콜백 모드·겹침 갱신 시점 | 04 문서 4.3, 4.4 |
| 몇 장을 그려야 할지 모름, 숨쉬기가 덜컥거림, 망토가 몸과 한 덩어리 | 프레임 수·서브픽셀·팔로스루 | [references/05-pixel-craft.md](references/05-pixel-craft.md) |
| Godot에 넣으니 느낌이 사라짐 | 프레임별 길이 무시, 타격 판정이 애니와 따로 놂 | [references/03-godot-implementation.md](references/03-godot-implementation.md) |

## 공격·스킬 모션 한 장 요약 (공략 순서)

| 단계 | 할 일 | 근거 |
|---|---|---|
| 1 | 기술의 키 포즈 2개를 먼저: **예비(모으기)** 와 **공격(내뻗기)**, 실루엣 방향이 정반대가 되게 | A3 [t=0:07:30] |
| 2 | FPS를 1로 낮춰 포즈를 한 장씩 실루엣으로 검사 | A3 [t=0:06:48] |
| 3 | 타이밍: 예비는 길게, 동작은 짧게, 정점(접촉)은 오래 머문다 | A6 [t=0:06:15] |
| 4 | 가장 빠른 두 그림 사이 **한 칸**에만 스미어 1프레임 | A1 [t=0:03:19] [t=0:02:35] |
| 5 | 무기 궤적 이펙트에 고대비 강조색(주황·빨강) | A4 [t=0:03:15] |
| 6 | 회복(팔로스루) 포즈로 낮게 마무리하고 아이들로 | A4 [t=0:03:34] A5 [t=0:05:20] |
| 7 | 실제 재생 FPS(6~12)로 확인, 스미어가 "안 보이면" 성공 | A3 [t=0:08:14] A1 [t=0:11:45] |
| 8 | Godot: 프레임별 길이, 타격 프레임 신호로 판정·히트스톱 | 03 문서 |

## 핵심 규칙
- 예비동작이 있어야 보는 사람이 다음 행동을 읽는다. 큰 기술일수록 예비에 프레임을 더 준다 A3 [t=0:05:25] A5 [t=0:14:51]
- 프레임 수가 적을수록 예비와 공격 포즈의 실루엣 차이를 키운다 A3 [t=0:07:30]
- 스미어는 1프레임, 키가 아니고, 홀드하지 않는다. 느껴져야지 보이면 안 된다 A1 [t=0:02:55] [t=0:00:15]
- 스미어는 이미 좋은 애니메이션에 얹는 것. 포즈 사이 땜질용이 아니다 A1 [t=0:06:25]
- 간격이 클수록 빠르다. 같은 프레임 길이에서 이동 거리가 곧 속도다 A2 [t=0:01:16]
- 타이밍은 균일하게 두지 않는다: 긴 예비, 짧은 동작, 정점 홀드, 가장 밝은 정점은 짧게 A6 [t=0:06:15] [t=0:12:05]
- 형태는 아무리 바꿔도 아크(경로)는 지킨다 A2 [t=0:01:05]
- 입력→반응은 100ms 이하, 전체 루프 240ms 미만 A5 [t=0:03:15] [t=0:03:20]
- 시작 동작을 끝까지 잠그지 않는다. 회피 캔슬을 열면 반응성과 숙련 천장이 함께 오른다 A5 [t=0:04:52]
- 화면에 완전히 정지한 것이 없게: 아이들에 숨, 깜빡임, 매달린 소품의 흔들림 A8 [t=0:01:35] [t=0:01:46]
- 요구를 채웠으면 일단 끝내고 나중에 다듬는다 A3 [t=0:07:35]
- 입력은 0.1~0.15초 담아 두고, 쓰면 비우고, 시간이 지나면 버린다. 프레임이 아니라 ms로 잰다 B4
- 플레이어 약공격의 발동은 100ms 안쪽. 긴 예비(200ms 이상)는 적과 큰 기술에만 B6 ⚠
- 턴제 전투에 히트박스는 필요 없다. 접촉 프레임의 신호(프레임 신호 또는 Call Method 키) 하나로 판정과 연출을 터뜨린다
- 장수를 늘리기 전에 프레임 길이를 먼저 만진다. 걷기 표준 8장, 작은 스프라이트는 4~6장 B8

## 빠른 시작: 기존 공격 모션 하나를 30분 안에 살리기
1. 현재 공격 시트에서 "예비"와 "타격" 프레임을 고른다. 없으면 예비 1장을 새로 그린다: 무기를 뒤로, 몸을 낮추고 뒤로 기울임 A3 [t=0:05:37] A4 [t=0:01:28]
2. 좌우 반전해서 기울어짐을 확인하고 1px 단위로 고친다 A3 [t=0:02:07] [t=0:02:23]
3. 프레임 길이를 다시 준다(Aseprite 프레임 속성 → Godot 03 문서 3.1로 옮김). 시작값 ⚠: 예비 200~250ms, 동작 50~70ms, 타격 정점 250~480ms, 회복 100ms A6 [t=0:06:15] [t=0:02:09]
4. 예비와 타격 사이에 스미어 1장: 무기 궤적을 따라 늘인 띠 + 꼬리는 어둡고 가늘게 A2 [t=0:03:05] [t=0:03:16]
5. 궤적 이펙트에 주황·빨강 강조선 몇 줄 A4 [t=0:01:14]
6. Godot에서 타격 프레임에 `hit_frame` 신호 → 데미지, 히트스톱, 흔들림(combat-impact 스킬)
7. 공격 시작에 공격자를 앞으로 짧게 런지, 끝에 복귀 A7 [t=0:01:35] ⚠ HD-2D 턴제 적용은 추론

## Troubleshooting
- 스미어가 눈에 띄어 어색함 → 2프레임 이상 노출됐거나 홀드됨. 1프레임으로 A1 [t=0:02:45]
- 스미어를 넣었는데 더 느려 보임 → 키가 아닌 가장 간격 넓은 가운데 칸에만, 출발 포즈를 편애해 늘인다 A1 [t=0:05:45] [t=0:03:55]
- 작은 식물·끝부분이 진자처럼 흔들림 → 끝은 진행 반대쪽으로 끌리게(드래그) A1 [t=0:04:35]
- 공격이 무게 없음 → 정점 프레임을 길게, 회복을 낮은 자세로 A6 [t=0:06:15] A4 [t=0:03:34]
- 걷기가 통통 튀기만 → 복제 프레임에서 몸 1px 내리고 다리를 앞뒤로 벌린다 A3 [t=0:03:48] [t=0:03:53]
- Sprite3D squash 후 발이 뜸 → 발밑 기준 offset 보정(03 문서 3.4, godot-hd2d 05 문서 5.2)
- Call Method 트랙이 에디터에서 안 불림 → 에디터 미리보기는 부르지 않는다. 게임 실행으로 확인. 상속 씬이면 Make Local(04 문서 4.4) B3
- 히트박스를 켠 프레임에 `get_overlapping_areas()`가 비어 있음 → 물리 프레임 뒤에 갱신된다. `area_entered` 신호로 받는다 B3
- 옛 입력이 한참 뒤에 튀어나감 → 버퍼에 만료가 없다(04 문서 4.1)
- 모든 걸 고치고 싶어 끝이 안 남 → 걷기+예비+공격이 되면 저장하고 다음으로 A3 [t=0:08:44]

## Source
- [A1] "How To Animate with Smear Frames!" — Jesse J. Jones — https://www.youtube.com/watch?v=iiMClU3uBNE (12:53). 영어 원본 자막. 약 11.5분 유용 / 1분 건너뜀. fps 미표시
- [A2] "How to Animate Pixel Art: Timing & Spacing (Beginner Tutorial)" — Urzan Prod — https://www.youtube.com/watch?v=5S2-dGYg5RE (4:52). 영어 원본 자막. Aseprite v1.2.39. 약 4.5분 유용(일부 음악만)
- [A3] "Pixel Art - Enemy Animation (Class 2.1.3)" — Clayton Donnan — https://www.youtube.com/watch?v=Gy5KxIdNBik (10:54). 영어 원본 자막. Piskel 24×24. 약 8분 유용
- [A4] "How to create attack animations for pixel art characters" — PixelLab — https://www.youtube.com/watch?v=lf49lGl-2Kk (3:44). **내레이션 없음**, 유료 도구 시연(홍보). 도구 무관 원리만 사용
- [A5] "The Art and Science of Game Feel" — The Game Overanalyser — https://www.youtube.com/watch?v=EDElfx2qo_M (22:24). 영어 원본 자막. 약 21분 유용
- [A6] "30 Pixel Art Tips, Tricks & FX in 10 Minutes! (Part 1)" — Things Zone — https://www.youtube.com/watch?v=0aOd_rgukP4 (13:06). 영어 원본 자막. 타이밍 표만 이 스킬에서 사용(나머지는 game-polish)
- [A7] "10 Ways to Improve Game Feel" — Design Diary — https://www.youtube.com/watch?v=qCj9CZoAvFY (10:36). 영어 원본 자막
- [A8] "How to Make Your 2D Game Look Good (Even If You Can't Draw)" — Ludo AI — https://www.youtube.com/watch?v=fLdvpvgbKn4 (3:00). 영어 원본 자막
- 아래 B는 2026-12-10 웹 검색 **결과 요약만** 읽음(이 세션은 페이지 열람이 차단됨). 수치·API는 원문 재확인 필요
- [B1] Godot 문서 AnimationMixer — https://docs.godotengine.org/en/4.2/classes/class_animationmixer.html
- [B2] Godot 문서 "Animation Track types" — https://docs.godotengine.org/en/stable/tutorials/animation/animation_track_types.html
- [B3] Godot 포럼: https://forum.godotengine.org/t/problems-with-hit-boxes-and-attack-animation/143974 / https://forum.godotengine.org/t/tool-functions-through-animation-player/147784 / https://forum.godotengine.org/t/imported-glb-model-call-method-track-in-animation-player-not-being-run/76229 / https://forum.godotengine.org/t/animationplayer-method-track-stops-calling-after-owner-reparented/137331 / https://forum.godotengine.org/t/need-to-wait-two-physics-frames-when-using-getoverlappingareas-sometimes/125215 / https://forum.godotengine.org/t/area3d-has-overlapping-areas-not-working-correctly/75064
- [B4] Godot 포럼 "Where to start when making an input buffer system?" — https://forum.godotengine.org/t/where-to-start-when-making-an-input-buffer-system/141330 / SmashWiki "Buffer" — https://www.ssbwiki.com/Buffer / "Buffered Input System" — https://bakana808.github.io/gamedev/godot/Buffered%20Input%20System / https://dgmiwiki.wpi.edu/mechanic/input_buffer
- [B5] Maddy Thorson "Celeste & Forgiveness" — https://maddymakesgames.com/articles/celeste_and_forgiveness/ / https://gamerant.com/celeste-coyote-time-mechanic-platforming-impact-hidden-mechanics/ / https://gamejuice.pages.dev/articles/coyote-time-input-buffering
- [B6] Capcom "SF Seminar" — https://game.capcom.com/cfn/sfv/column/131432?lang=en / Prima SFV "Reading Frame Data" — https://primagames.com/eguides/street-fighter-v-eguide/primer/reading-frame-data
- [B7] "Animator Techniques: Sub-Pixel Animation" — https://someanimatorwannabe.substack.com/p/animator-techniques-sub-pixel-animation / https://pixeljoint.com/forum/printer_friendly_posts.asp?TID=16389 / https://itch.io/t/2489389/pixel-tutorial-hero-idle-animation
- [B8] Slynyrd Pixelblog 50 "Human Walk Cycle" — https://slynyrd.com/blog/2024/5/24/pixelblog-50-human-walk-cycle / https://www.sprite-ai.art/blog/sprite-animation-frames / https://dev.to/nitin_808a59e08de0d0385ab/how-many-frames-does-a-sprite-animation-need-24k9
- 2026-12-08 video-to-skill로 추출, 컨택트 시트 전부 검토
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
