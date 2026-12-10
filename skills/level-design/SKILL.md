---
name: level-design
description: HD-2D/JRPG 맵을 "무엇을 어디에 왜 두는가"로 설계한다 — 고정 카메라 가독성(카메라가 못 보는 면, 문·계단 방향, 높낮이 층 구분, 전경 가림 관리), 길 안내(길 폭·길 타일·빛·강조색·랜드마크·유도선·빵부스러기, 도착 화면 3초 테스트), 마을 레이아웃(광장 허브, 시설 배치 순서, NPC 위치, 시간 예산), 던전 구조(척추+가지, 루프백 지름길, 잠금-열쇠 그래프, 보물 갈림길, 세이브 포인트 간격), 필드, 인카운터·보상 페이싱(거리 예산 조우, 조우 없는 구역), 이동 속도·카메라 FOV로 화면 폭과 맵 크기·소요 시간 계산, 그레이박스 → 플레이테스트 → 아트 패스 순서, Godot 4 그레이박싱(CSG, GridMap 라이브러리 교체)과 씬 분할·전환(문 Area3D, 스폰 Marker3D, 오토로드 라우터), 맵 검사 체크리스트. 계산기·던전 그래프 검사 스크립트 포함. Use when 사용자가 "맵 만들어줘", "레벨 디자인", "맵 구성", "마을 배치", "던전 설계", "필드 맵", "길을 못 찾겠어", "맵이 너무 넓어/좁아", "맵 크기", "그레이박스", "블록아웃", "씬 전환", "문 이동", "스폰 포인트", "세이브 포인트 위치", "인카운터 빈도", "보물상자 배치", "level design", "greybox"를 말하거나 새 맵 씬을 만들기 시작할 때. GridMap 블록 제작법은 godot-hd2d, 소품 배치는 game-polish 스킬.
---

# 레벨 디자인 (Level Design) — HD-2D/JRPG 맵 설계

> Verification: 2026-12-10 `scripts/level_budget.py --selftest`, `scripts/dungeon_graph.py --selftest` 통과(Python 3.13). GDScript 3개(`scene_router.gd`, `door.gd`, `level.gd`)와 문서 속 스니펫은 **실행 검증 안 함**(이 머신에 Godot 없음). 출처는 전부 WebSearch 요약으로만 확인했고 원문은 열지 못했다(호스트 차단). ⚠ 표시 수치는 근거가 약한 출발값이다 → [references/99-uncertainties.md](references/99-uncertainties.md) **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/scene_router.gd`·`door.gd`·`level.gd`(씬 전환 후 스폰 지점 배치). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 회색 블록 상태에서 이미 길이 읽히고, 걷는 시간이 예산 안이며, 문·스폰이 쌍으로 연결된 맵. 그 뒤에 타일과 소품을 입힌다.
경계: 블록·MeshLibrary·GridMap 조작법 → godot-hd2d 02 문서. 조명 → godot-hd2d 03·10 문서. 소품·디테일 → game-polish 03 문서. 이 스킬은 그 **앞 단계**다.

## 원칙 다섯 줄
1. **아트 전에 회색 블록으로 통과시킨다**: 좋은 블록메시는 아트·조명 없이 플레이어를 이끈다 [L4]. 통과 전에 타일·소품을 만들지 않는다.
2. **속도와 카메라를 먼저 고정한다**: 맵 크기는 m가 아니라 초로 정하고, 초 × 속도로 환산한다 [L5].
3. **고정 카메라는 북쪽 면을 영원히 못 본다**: 문·계단·낭떠러지의 방향이 곧 가독성이다. 가고 싶어질 곳은 한 화면 안에 [L1].
4. **랜덤 인카운터에서는 되돌아가는 거리 = 전투 수**: 주 경로는 단순하게, 가지는 짧게, 막다른 길 끝에는 반드시 보상 [L8] [L9].
5. **세이브 간격은 거리가 아니라 시간(걷기 + 전투)** 으로 잰다. 던전 입구와 보스 앞은 필수 [L10].

## 작업 순서
| # | 단계 | 하는 일 | 문서 |
|---|---|---|---|
| 0 | 메트릭 | 속도·카메라 확정, `level_budget.py screen`으로 화면 폭, 메트릭 씬에서 단차·폭 결정, `metrics.md` 기록 | [04](references/04-metrics-size.md), [05](references/05-greybox-godot.md) 5.2 |
| 1 | 의도·종이 | 맵 한 줄 의도, 구조 패턴 선택, 방 그래프 JSON, 시간 예산 | [02](references/02-town.md), [03](references/03-dungeon-field-pacing.md) |
| 2 | 검사 | `dungeon_graph.py`, `level_budget.py area` | 04 문서 4.3 |
| 3 | 그레이박스 | CSG/GridMap 회색 블록 + 최종 카메라·속도, 문·스폰·세이브·상자·전경 덩어리 자리 | 05 문서 5.3~5.5 |
| 4 | 가독성 | 방향 규칙, 층, 가림, 길 안내, 도착 화면 테스트 | [01](references/01-readability-guidance.md) |
| 5 | 플레이테스트 | 시간·정지 지점·놓친 상자·벽 비빔 측정 → 수정 반복 | 05 문서 5.6 |
| 6 | 체크리스트 | A~D 통과 | [06](references/06-checklist.md) |
| 7 | 아트 패스 | 라이브러리 교체 → 조명 → 세트 드레싱 → 체크리스트 A 재검사 + E | godot-hd2d, game-polish |

## 진단
| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 어디로 가야 할지 모르겠다 | 주 경로와 가지가 같은 폭·타일·밝기, 랜드마크 없음 | 01 문서 1.4, 1.5 |
| 문·입구를 못 찾는다 | 문이 카메라 반대 면, 장식 문과 구분 없음 | 01 문서 1.1, 02 문서 2.2 |
| 오를 수 있는지 헷갈린다 / 벽에 비빈다 | 모호한 높이, 층 타일이 같음 | 01 문서 1.2 |
| 캐릭터가 자꾸 가려진다 | 높은 것이 남쪽에, 전경 띠에 길 | 01 문서 1.3 |
| 맵이 휑하다 / 걷기 지루하다 | 시간 예산 초과, 화면 횡단 6초 초과 | 04 문서 4.2, 4.3 |
| 맵이 답답하다 / 장난감 같다 | 화면 횡단 3초 미만, 길 폭 부족 | 04 문서 4.2, 4.4 |
| 맵 끝 허공이 보인다 | pitch ≤ fov/2 인데 북쪽이 안 막힘 | 04 문서 4.2 |
| 마을에서 가게 찾다 지친다 | 핵심 시설이 광장에서 두 번 이상 꺾임, 밀도 과다 | 02 문서 2.2, 2.5 |
| 던전이 다 똑같다 | 구조 A만 반복, 고유 장치 없음 | 03 문서 3.1, 3.5 |
| 전투가 너무 잦다 / 연속으로 걸린다 | 걸음마다 독립 확률, 맵 크기 대비 조우율 과다 | 03 문서 3.4 |
| 죽으면 너무 많이 잃는다 | 세이브 사이 15분 초과, 보스 앞 세이브 없음 | 03 문서 3.5 |
| 막다른 길에 아무것도 없다 | 빈 가지 | 03 문서 3.2 |
| 열쇠를 들고 헤맨다 / 갇혔다 | 열쇠를 자물쇠보다 먼저 봄, 일방통행 소프트락 | 03 문서 3.3, `dungeon_graph.py` |
| 문에 들어가자마자 다시 나온다 | 스폰 마커가 문 Area3D 안 | 05 문서 5.5 |
| 문으로 들어갔는데 엉뚱한 곳에 선다 | 스폰 ID 불일치, 쌍 누락 | 05 문서 5.5 |
| 아트 입혔더니 길이 안 보인다 | 아트 패스 뒤 가독성 재검사 누락 | 06 체크리스트 E |

## 핵심 수치 (자세한 근거와 ⚠ 여부는 각 문서)
| 항목 | 값 |
|---|---|
| 화면 가로폭 | 2 × 카메라 거리 × tan(fov/2) × 화면비 (Godot fov는 세로) |
| 화면 횡단 시간 | 3~6초 ⚠ |
| 최소 복도 폭 | 플레이어 폭 × 2 이상 [L5]. 주 경로 3~4칸, 가지 1.5~2칸 ⚠ |
| 단차 | 오름 ≤ 키의 1/4, 막음 ≥ 키. 사이 값 금지 ⚠ |
| 주 경로 가림 | 1초 이하 ⚠ |
| 마을 | 입구→광장 10초, 광장→핵심 시설 10초, 끝→끝 30초 ⚠ |
| 던전 주 경로 걷기 | 초반 60~90초, 중반 90~150초 ⚠ |
| 가지 길 | 편도 15초 이하, 끝에 보상 ⚠ |
| 조우 간격 | 기준점: 옥토패스 II 걷기 약 22초 / 달리기 약 10초 [L9]. 거리 예산 0.5~1.5배 랜덤 |
| 세이브 간격 | 걷기 + 전투 10~15분 이하 ⚠, 입구와 보스 앞 필수 [L10] |
| 스폰 마커 | 문 Area3D 밖 1.5m 이상, 도착 후 문 쿨다운 0.4초 |

## 빠른 시작
```bash
# 0. 화면이 몇 m인가 (fov·거리·기울기는 실제 카메라 값)
python3 scripts/level_budget.py screen --fov 40 --dist 14 --pitch 30
# 1. 걷기 90초 던전이면 길이·전투 수·총 시간은?
python3 scripts/level_budget.py area --speed 5 --walk 90 --encounter-every 12 --battle 60 --screen-w 18.1
# 2. 던전 그래프 검사 (형식은 스크립트 머리말)
python3 scripts/dungeon_graph.py my_dungeon.json
```
3. Godot: `CSGCombiner3D`(use_collision On) 아래 `CSGBox3D`로 바닥·벽·건물 덩어리, 또는 그레이박스 MeshLibrary로 GridMap. 색 규칙은 05 문서 5.1.
4. [scripts/scene_router.gd](scripts/scene_router.gd)를 오토로드 `SceneRouter`로, 출입구에 Area3D + [scripts/door.gd](scripts/door.gd), 도착 지점에 Marker3D(그룹 `spawn`), 맵 루트에 [scripts/level.gd](scripts/level.gd).
5. 스폰 마커마다 도착 화면 3초 테스트(01 문서 1.5) → 플레이테스트(05 문서 5.6) → [체크리스트](references/06-checklist.md).

## Troubleshooting
- `dungeon_graph.py`가 "도달 불가"를 낸다 → 열쇠가 자기 자물쇠 뒤에 있거나 간선 누락. `opens_from` 지름길은 그 방에 도달해야 열린다
- 문을 밟아도 반응 없음 → Area3D Collision Mask에 플레이어 레이어, 플레이어가 그룹 `player`, CollisionShape3D 높이가 플레이어 몸통에 닿는지
- 씬 전환 때 "Can't change this state while flushing queries" 류 에러 → 물리 콜백에서 직접 바꾸고 있다. `call_deferred` 경유(`scene_router.gd`)
- 화면이 검은 채 멈춤 → 새 씬 루트에 `level.gd`가 없어 `SceneRouter.place()`가 안 불림
- CSG 그레이박스가 편집할수록 느려짐 → CSG는 프로토타입 전용 [L11]. 구역별 CSGCombiner3D로 쪼개거나 GridMap으로 이행
- 라이브러리를 바꿨더니 타일이 뒤섞임 → 아이템 ID가 다르다. 역할 단위로 ID를 맞춘다(05 문서 5.3)
- 플레이테스터가 가지 길을 주 경로로 착각 → 가지에 길 타일을 깔았거나 가지가 더 밝다

## Source
전부 2026-12-10 WebSearch 요약·발췌로 확인(원문 미열람 — WebFetch 호스트 차단). 영상은 인용하지 않았다.
- [L1] Unreal Engine 개발자 인터뷰 "Octopath Traveler II builds a bigger, bolder world in its stunning HD-2D style" — https://www.unrealengine.com/developer-interviews/octopath-traveler-ii-builds-a-bigger-bolder-world-in-its-stunning-hd-2d-style (이동 중 고정 카메라, 가고 싶은 곳을 한 화면에)
- [L2] Square Enix "DRAGON QUEST XI S: how we built Heliodor in both 3D and 2D" — https://square-enix-games.com/en_US/news/harvestella-fall-preview (검색 결과에 표시된 URL 그대로. 청사진, 스케일 기준, 계단·눈에 띄는 건물, 밀도 문제)
- [L3] Square Enix "9 things we learned from Inside DRAGON QUEST III HD-2D Remake" — https://square-enix-games.com/news/inside-dragon-quest-iii-hd-2d-remake / PlayStation Blog DQ3 HD-2D 인터뷰 — https://blog.playstation.com/2024/11/08/dragon-quest-iii-hd-2d-remake-interview-how-the-classic-rpg-was-revamped-for-its-ps5-debut/ / Dragon Quest Wiki "Yuji Horii" — https://dragon-quest.org/wiki/Yuji_Hori
- [L4] GDC 2018 Level Design Workshop "Invisible Intuition: Blockmesh and Lighting Tips to Guide Players and Set the Mood"(David Shaver, Robert Yang) 슬라이드 — https://www.slideshare.net/slideshow/dshaverinvisibleintuitiondirectorscutpptx/258716962 / https://80.lv/articles/blockmesh-tips-from-david-shaver/ / https://www.blog.radiator.debacle.us/2018/03/gdc-2018-how-to-light-level-slides-and.html
- [L5] The Level Design Book "Metrics" — https://book.leveldesignbook.com/process/blockout/metrics (검색에는 프록시 URL로 표시) / Corey DeLorenzo "Level Design - Metrics" — https://coreydelorenzo.squarespace.com/designblog/2019/6/22/level-design-metrics / Drexel 석사 논문(메트릭·캐릭터 속도·FOV) — https://researchdiscovery.drexel.edu/esploro/outputs/graduate/991022059038804721
- [L6] Boris the Brave "Lock and Key Dungeons" — https://www.boristhebrave.com/2021/02/27/lock-and-key-dungeons / Game Informer의 Boss Keys 소개 — https://gameinformer.com/b/news/archive/2017/01/21/latest-boss-keys-video-dives-into-the-intricate-simplicity-of-twilight-princess-39-dungeons.aspx / "How to make a Zelda style dungeon for TTRPGs" — https://darkade.github.io/2021/02/13/zelda-dungeon.html
- [L7] Zelda Dungeon "Watch This Analysis of Zelda (NES) and Zelda II's Dungeons" — https://www.zeldadungeon.net/?p=27509 / Game Developer "Loopy design encourages longer play sessions" — https://www.gamedeveloper.com/design/loopy-design-encourages-longer-play-sessions
- [L8] 옥토패스 리뷰들의 던전·필드 구조 서술 — https://www.rpgsite.net/review/13824-octopath-traveler-ii-review / https://techraptor.net/content/octopath-traveler-review / https://kotaku.com/octopath-traveler-the-kotaku-review-1827537100
- [L9] 조우: Matthew Marchitto "Random encounters, less is more" — https://matthewmarchitto.substack.com/p/random-encounters-less-is-more / rpgmaker.net "What is the perfect encounter rate?" — https://rpgmaker.net/forums/topics/12955 / "The Zeboyd Games approach to JRPG design" — https://gamedeveloper.com/design/the-zeboyd-games-approach-to-jrpg-design / Dragon Quest Wiki "Encounter" — https://dragon-quest.org/wiki/Encounter / Game8 옥토패스 II 조우율 — https://game8.co/games/Octopath-Traveler-2/archives/404769
- [L10] 세이브·곡선: "Module 16: The Crystal Cavern, Dungeon Design" — https://jorge-d-robles.github.io/gemini-fantasy/16-crystal-cavern.html / Gfinity "Why Save Points Remain a Vital Part of Modern Video Game Design" — https://www.gfinityesports.com/article/why-save-points-remain-a-vital-part-of-modern-video-game-design / Wikipedia "Random encounter" — https://en.wikipedia.org/wiki/Random_encounter
- [L11] Godot 문서: CSGShape3D — https://docs.godotengine.org/en/stable/classes/class_csgshape3d.html / Prototyping levels with CSG — https://docs.godotengine.org/en/4.4/tutorials/3d/csg_tools.html / GridMap — https://docs.godotengine.org/en/stable/classes/class_gridmap.html / SceneTree — https://docs.godotengine.org/en/4.4/classes/class_scenetree.html / 포럼 "Moving between scenes" — https://forum.godotengine.org/t/moving-between-scenes/78112 , "Character spawn point when changing scenes" — https://forum.godotengine.org/t/character-spawn-point-when-changing-scenes/102194
- [L12] 마을: "The 5 Ingredients of Game Town Design"(린치 5요소, LinkedIn 게시물 요약) / Explorers Design "5 RPG Ideas from Urban Design" — https://www.explorersdesign.com/5-urban-design/ / rpgmaker.net "Adding depth to your games pt 2: a typical town" — https://rpgmaker.net/articles/326 , 포럼 — https://rpgmaker.net/forums/topics/24780
- [L13] 길 안내: Jonathon Wilson "Level design: Tricks of the trade" — https://gamedeveloper.com/design/level-design-tricks-of-the-trade / Unity "Level design basics: Guiding players without telling them" — https://unity.com/blog/level-design-basics
- [L14] 그레이박스: Epic "Greyboxing in Unreal Editor for Fortnite" — https://dev.epicgames.com/documentation/en-us/uefn/greyboxing-in-unreal-editor-for-fortnite / Robert Yang "How to graybox / blockout a 3D video game level" — https://www.blog.radiator.debacle.us/2017/09/how-to-graybox-blockout-3d-video-game.html / Game Developer "Opinion: Classic problems with level design" — https://gamedeveloper.com/design/opinion-classic-problems-with-level-design
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
