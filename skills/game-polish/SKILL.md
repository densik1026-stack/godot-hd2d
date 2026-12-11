---
name: game-polish
description: 아트 방향은 좋은데 "디테일이 부족한" 게임을 출시 품질로 끌어올린다 — 게임만의 분위기(정체성) 먼저 정하기, 폴리시 범위와 우선순위(확실한 것은 지금 최종 품질로), 마감 5패스(깊이·빛·생기·단일 팔레트·손맛)와 before/after 비교, 정지 테스트, 앰비언트 파티클 층, 바람 흔들림(셰이더 vs 손 애니메이션), 물, 움직임 예산, 월드 반응, 세트 드레싱(Large/Medium/Fine 패스, 밀도·크기 그라디언트, 거주자 이야기 소품, 클러스터, 직선 죽이기, 접지 풀, 반복 깨기), 픽셀 디테일(RotSprite, sharpen, 디더, 웅덩이 반사, 정수 배율, 팔레트 잠금, 노멀맵+광원), 페이싱, 회귀 테스트, 화면 전환(페이드·아이리스 오토로드, 길이·입력 잠금·로딩 숨김), 상호작용 대상 피드백(거리 안 하나만 하이라이트, 프롬프트, 거부 반응), 팔레트 짜기(색 램프, hue shifting, 제한 팔레트, 흑백 값 검사로 캐릭터·배경 분리), 환경 스토리텔링(사건의 사슬, 날짜 통일). Godot 4 HD-2D 적용 포함. Use when 사용자가 "퀄리티 올리기", "폴리싱", "디테일 부족", "장면이 죽어 보여", "그래픽 디테일", "분위기", "세트 드레싱", "소품 배치", "환경이 밋밋해", "생기", "출시 전 다듬기", "화면 전환", "트랜지션", "페이드", "씬 넘어갈 때 뚝 끊겨", "상호작용 표시", "뭘 누를 수 있는지 모르겠어", "팔레트", "색이 탁해", "hue shift", "캐릭터가 배경에 묻혀", "환경 스토리텔링"을 말할 때. 전투 타격감은 combat-impact, 캐릭터 모션은 character-animation, 조명·포스트 수치는 godot-hd2d 스킬과 함께 쓴다.
---

# 게임 폴리싱과 그래픽 디테일

> Verification: not verified by execution (2026-12-08, 2026-12-10 보강 모두 이 머신에 Godot 없음). P# 값은 영상 화면에서 옮겼다. W# 값은 글 자료의 검색 요약에서 옮겼다(원문 미열람). ⚠ 표시는 출처 밖 추론이다. `scripts/scene_transition.gd`·`scene_wipe.gdshader`는 실행 안 함(마스크 식만 Python 확인). **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/scene_transition.gd`·`scene_wipe.gdshader`(`Transition.through`). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

목표: 모두를 만족시키는 게임이 아니라, **사서 하는 사람에게 확실한 재미와 이 게임만의 분위기가 전해지는** 게임. 폴리시 작업은 모두 이 기준으로 넣고 뺀다.
출처 영상 여섯 편: [P1] 2D 게임 마감 5패스, [P2] 게임에 생기 넣기(파티클·셰이더·애니메이션), [P3] 인디 폴리시 전략, [P4] 픽셀 팁 30, [P5] Quixel 세트 드레싱, [P6] 게임 필의 과학(페이싱).

## 0단계 — 우리 게임의 분위기를 먼저 못박는다 ⚠
영상들은 "무엇을 넣나"를 가르치지만, 무엇을 뺄지는 정체성이 정한다(추론, P3 M5의 "타깃이 원하는 축에 집중"을 확장).
1. 플레이어가 느껴야 할 감정·분위기를 단어 2~3개로 쓴다 (예: "쓸쓸한 / 따뜻한 등불 / 오래된 탑")
2. 대표 순간 3~5곳을 고른다 (첫 마을 진입, 탑 입구, 첫 보스, 주인공 필살기). 연출 예산을 여기에 몬다
3. 모든 효과·소품·색에 묻는다: 이게 그 단어를 강화하나? 아니면 뺀다
4. 핵심 재미 루프(전투, 탐색)를 한 문장으로 쓰고, 폴리시가 그 루프를 강화하는지 본다. 조작·맥락 없이 폴리싱만 있으면 장식이다 P6 [t=0:02:40]

## 진단

| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 캐릭터를 멈추면 장면이 그림 같음 | 환경에 움직임 없음 | [references/02-world-alive.md](references/02-world-alive.md) 2.1 |
| 장소마다 공기가 같음 | 지역별 파티클·포그·색 없음 | 02 문서 2.2, 2.3 |
| 풀·덤불이 플라스틱 같음 | 흔들림 없음, 또는 기계적인 sin 흔들림 | 02 문서 2.4 |
| 효과가 많아 산만함 | 움직임 예산 없음 | 02 문서 2.6 |
| 세계가 캐릭터를 무시함 | 월드 반응 없음 | 02 문서 2.7 |
| 건물이 땅에 안 붙어 보임 | 주변 자연·접지 디테일 없음 | [references/03-set-dressing.md](references/03-set-dressing.md) 3.2, 3.7 |
| 소품이 아무렇게나 놓임 | 이야기 없음, 단독 배치 | 03 문서 3.3, 3.4 |
| 블록 모서리·이음매가 CG 같음 | 직선이 그대로 | 03 문서 3.6 |
| 같은 바닥 타일이 반복됨 | 반복 깨기 없음 | 03 문서 3.8 |
| 픽셀이 들쭉날쭉, 기울인 소품이 깨짐 | 비정수 배율, 기본 회전 | [references/04-pixel-detail.md](references/04-pixel-detail.md) 4.1 |
| 새 에셋이 기존 아트와 따로 놂 | 팔레트 잠금 없음 | 04 문서 4.4 |
| 씬이 뚝 끊겨 바뀜, 새 씬이 한 프레임 번쩍 보임, 전환 중 캐릭터가 움직임 | 공용 전환 없음, 덮기 전에 교체 | [references/05-transitions-interaction.md](references/05-transitions-interaction.md) 5.1, 5.2 |
| 무엇을 누를 수 있는지 모름, 전부 반짝여서 산만 | 대상 피드백 규칙 없음 | 05 문서 5.4 |
| 색이 탁하거나 분필 같음, 그림자가 회색 | 밝기만 바꾼 직선 램프 | [references/06-palette-color.md](references/06-palette-color.md) 6.1, 6.4 |
| 캐릭터가 배경에 묻힘 | 값·채도 분리 없음 | 06 문서 6.3 (선은 pixel-outline 05) |
| 소품은 많은데 아무 말도 안 함 | 사건·날짜 없음 | 03 문서 3.10 |
| 어디부터 할지, 언제 멈출지 모름 | 폴리시 전략 없음 | [references/01-polish-strategy.md](references/01-polish-strategy.md) |

## 마감 5패스 (한 번에 하나씩, 매번 before/after)

| 패스 | 할 일 | HD-2D에서 | 근거 |
|---|---|---|---|
| 0 | "평평한 상태"를 before로 캡처 | 같은 카메라 위치 스크린샷 | P1 [t=0:00:13] |
| 1 깊이 | 레이어별 스크롤, **먼 것은 어둡고 푸르게** | 3D라 시차는 공짜. 포그·색으로 원경을 차갑게 | P1 [t=0:00:41] [t=0:00:44] |
| 2 빛 | 실제 광원 + 노멀맵, 밤 틴트 | godot-hd2d 09·10 문서 레시피 | P1 [t=0:00:49] [t=0:00:55] |
| 3 생기 | "화면에 완전히 정지한 것이 없게" | 02 문서 | P1 [t=0:01:46] |
| 4 단일 팔레트 | 스타일 그림 하나 + 팔레트 하나로 재채색 | 04 문서 4.4 | P1 [t=0:02:11] |
| 5 손맛 | 팝 VFX + 흰 플래시 + **작은** 흔들림 | combat-impact 스킬 | P1 [t=0:02:25] |

- 무엇부터 할지 모르면 빛이 가장 크다 P1 [t=0:00:49]
- 아트를 다시 그리는 것부터 시작하지 않는다. 같은 아트로도 5패스로 완성도가 바뀐다 P1 [t=0:02:38]

## 핵심 규칙
- 확정된 것은 지금 최종 품질로, 들어갈지 모르는 것은 싸게 P3 [t=0:04:15] [t=0:04:55]
- 아트 스타일과 팔레트가 고정됐으면 지금 만드는 맵·시스템을 최종처럼 마감한다 P3 [t=0:07:15]
- 완벽주의는 출시를 막는다. "폴리시된 프로토타입"만 남기지 않는다 P3 [t=0:05:25]
- 움직임은 양념이다. 스스로 주목을 끌지 않게, 전경·상호작용·서사 디테일에만 P2 [t=0:02:41] [t=0:06:31]
- 투자 대비 효과 순서: 앰비언트 파티클(10분) → 셰이더 몇 개 → 환경 애니메이션 P2 [t=0:09:26] [t=0:09:35] [t=0:10:06]
- 모든 것을 그라디언트로: 밀도, 크기, 높이, 계층 P5 [t=0:13:55] [t=0:14:11]
- 직선을 죽인다. "아무리 강조해도 부족하다" P5 [t=0:08:24]
- 소품은 이야기에서 나온다(직업 → 종류, 상태 → 흐트러짐) P5 [t=0:02:43]
- 페이싱은 고요 → 전투 → 서사 → 고요 → 세트피스를 교차하고, 던전 안에서도 같은 모양으로 반복 P6 [t=0:19:20] [t=0:19:45]
- 전환은 공용 오토로드 하나로, 가려진 뒤에 교체, 자주 쓰는 문일수록 짧게(0.2~0.3초) W1 W3
- 상호작용 하이라이트는 거리 안의 대상 하나에만 W5 W6
- 색 램프는 밝을수록 따뜻하게·어두울수록 차갑게, 칸당 색조 20° 이하 W9. 캐릭터 분리는 값 → 채도 → 선 순서, 흑백 스크린샷으로 검사 W14
- 마지막에 처음부터 다시 돌며 엉뚱한 입력, 해상도 변경으로 두들긴다 P3 [t=0:08:15] [t=0:08:25]

## 빠른 시작: 맵 하나를 하루 안에 "살아 있게"
1. 캐릭터를 멈추고 10초 본다(정지 테스트). 움직이는 것을 센다 P2 [t=0:00:05]
2. 지역에 맞는 앰비언트 파티클 2층: 크고 느린 것(안개, 먼지) + 작고 빠른 것(반딧불, 불씨, 꽃잎) P2 [t=0:02:49]. 광원 주변에 작은 입자 P2 [t=0:03:02]
3. 덤불·풀 덩어리에 흔들림 셰이더([scripts/sprite_sway.gdshader](scripts/sprite_sway.gdshader)), 줄기 하나짜리 꽃은 손 애니메이션 3프레임 P2 [t=0:05:15]
4. 물이 있으면 반드시 움직임(반짝임 파티클이라도) P2 [t=0:05:50]
5. 세트 드레싱 Fine 패스: 벽 밑, 통 밑, 울타리 기둥 밑에 풀 2~3개, 길 가장자리에 잔해 P5 [t=0:11:41] [t=0:12:30]
6. 직선 한 줄씩 깨기: 벽-바닥 이음매에 기초석·이끼, 울타리 위에 물건 P5 [t=0:08:41]
7. 캐릭터가 풀을 지나가면 흔들리고 발밑 재질별 파티클 P2 [t=0:08:33] [t=0:08:45]
8. 줌아웃해서 전체 점검, before 스크린샷과 나란히 비교 P5 [t=0:13:42] P1 [t=0:02:33]

## Troubleshooting
- 효과를 넣을수록 더 지저분함 → 움직임 예산(02 문서 2.6), 배경은 정지로 P2 [t=0:06:05]
- 흔들리는 식물이 기계적 → 위치별 위상차·노이즈를 섞거나 손 애니메이션 P2 [t=0:04:45] [t=0:05:02]
- 물 셰이더가 너무 시선을 끎 → 반짝임 파티클만으로 절제 P2 [t=0:05:35]
- 숲 경계가 칼로 자른 듯 → 중간 밀도 띠 하나 P5 [t=0:02:08]
- 소품이 벽을 관통해 인공적 → 겹침을 최소로 P5 [t=0:03:42]
- 폴리시가 끝나지 않음 → 타깃이 원하는 축(전투? 아트?)에 집중, 나머지는 기준선만 P3 [t=0:10:25]

## 레퍼런스
- [01 폴리시 전략](references/01-polish-strategy.md) · [02 살아 있는 세계](references/02-world-alive.md) · [03 세트 드레싱 + 환경 스토리텔링](references/03-set-dressing.md) · [04 픽셀 디테일](references/04-pixel-detail.md)
- [05 화면 전환과 상호작용 피드백](references/05-transitions-interaction.md) — [scripts/scene_transition.gd](scripts/scene_transition.gd), [scripts/scene_wipe.gdshader](scripts/scene_wipe.gdshader)
- [06 팔레트와 색](references/06-palette-color.md)

## Source
- [P1] "How to Make Your 2D Game Look Good (Even If You Can't Draw)" — Ludo AI — https://www.youtube.com/watch?v=fLdvpvgbKn4 (3:00). 영어 원본 자막. Godot 2D 코드 화면. 약 2.6분 유용(일부 자사 도구 홍보)
- [P2] "How to make your Game come to LIFE | Particle effects | Shaders | 2D Animations" — Nonsensical 2D — https://www.youtube.com/watch?v=L_ErJWjulC0 (10:54). 영어 원본 자막. 셰이더 코드 없음(원리만). 약 9.8분 유용
- [P3] "Indie Game Polish - How I Go About Polishing My Game" — King Javo — https://www.youtube.com/watch?v=YiONsr1O534 (11:30). 영어 원본 자막. 토킹헤드. 약 9.5분 유용
- [P4] "30 Pixel Art Tips, Tricks & FX in 10 Minutes! (Part 1)" — Things Zone — https://www.youtube.com/watch?v=0aOd_rgukP4 (13:06). 영어 원본 자막. Aseprite/LibreSprite. 약 11분 유용
- [P5] "Part 5. Set Dressing: Medieval Game Environment in UE4" — Quixel — https://www.youtube.com/watch?v=ufoNrkv62go (15:24). 영어 자막. UE4 도구는 원리만 사용. 약 14분 유용
- [P6] "The Art and Science of Game Feel" — The Game Overanalyser — https://www.youtube.com/watch?v=EDElfx2qo_M (22:24). 영어 원본 자막. 페이싱·필 프레임워크만 사용
- 2026-12-08 video-to-skill로 추출, 컨택트 시트 전부 검토(P1 3, P2 16, P3 10, P4 27, P5 26, P6 22)
- 글 자료(2026-12-10, **WebSearch 요약으로만 읽음 — 이 세션에서 원문 페이지는 열리지 않았다**):
  - [W1] codingquests.io "Godot 4 Scene Transition Fade Tutorial" https://codingquests.io/blog/godot-4-scene-transitions-fade
  - [W2] Rockslider "Video Design Tips" https://halo.bungie.org/misc/rockslider_video_design_tips.html
  - [W3] Godot 포럼 "Fade Out Transition Glitch" https://forum.godotengine.org/t/fade-out-transition-glitch/136681
  - [W4] DEV "How to add a loading screen with a progress bar in Godot 4" https://dev.to/saltmire/how-to-add-a-loading-screen-with-a-progress-bar-in-godot-4-3pi7
  - [W5] Cattitude 데브로그 "Player Feedback" https://sarahmohr.itch.io/cattitude/devlog/376537/player-feedback, itch.io 플레이어 댓글 https://itch.io/post/11504082 https://itch.io/post/299302
  - [W6] 이슈 티켓 https://github.com/GhazaGG/Ngecor/issues/77, https://github.com/moenarch-games/mmorpg/issues/1649
  - [W7] Game Design Path "How to Design Feedback Signals for Your First Game" https://gamedesignpath.com/blog/how-to-design-feedback-signals-for-your-first-game/
  - [W8] GameDev.net "Color Palettes"(Raymond Schlitter) https://gamedev.net/tutorials/visual-arts/color-palettes-r4964
  - [W9] Slynyrd "Pixelblog 1 — Color Palettes" https://www.slynyrd.com/blog/2018/1/10/pixelblog-1-color-palettes
  - [W10] ziva.sh 팔레트 생성기 설명 https://ziva.sh/tools/pixel-art-palette-generator
  - [W11] the-pixel.art "Hue Shifting in Pixel Art" https://the-pixel.art/articles/hue-shifting-pixel-art-shading/, HaydenReeve 연구 노트 https://github.com/HaydenReeve/Aseprite-General-Scripts/blob/main/Compress%20Palette%20with%20Hue%20Shifting/research/02-hue-shifting-technique.md
  - [W12] Aseprite 커뮤니티(Pixel Parmesan 비판 인용) https://community.aseprite.org/t/how-do-i-make-cohesive-color-palettes-on-aseprite/7983
  - [W13] Lospec 팔레트 목록 https://lospec.com/palette-list
  - [W14] sprite-ai.art "2D pixel art style guide" https://www.sprite-ai.art/blog/2d-pixel-art-style-guide
  - [W15] toolify "Top Down Style Analysis & Tutorial" https://www.toolify.ai/gpts/master-the-art-of-pixel-art-top-down-style-analysis-tutorial-169581
  - [W16] edukatesg "The Gold Standard of Pixel Art" https://edukatesg.com/portfolio/the-gold-standard-of-pixel-art-readable-sprites-intentional-clusters-clean-scaling/
  - [W17] spritefy "How to Make a Pixel Art Character" https://spritefy.com/blog/how-to-make-a-pixel-art-character
  - [W18] Harvey Smith·Matthias Worch, GDC 2010 "What Happened Here? Environmental Storytelling" 노트 https://www.worch.com/files/gdc/What_Happened_Here_Web_Notes.pdf, Nieman Storyboard 정리 https://niemanstoryboard.org/2011/01/14/harvey-smith-on-environmental-storytelling-and-embedding-narrative/
  - [W19] gamedesign.gg "Environmental Storytelling in Level Design" https://gamedesign.gg/articles/environmental-storytelling-in-level-design/
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
