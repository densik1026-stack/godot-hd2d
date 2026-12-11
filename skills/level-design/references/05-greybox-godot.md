# 5. 그레이박스 → 플레이테스트 → 아트 패스, 그리고 Godot 4 실무

블록 씬·MeshLibrary 만드는 법과 GridMap 단축키는 godot-hd2d 02 문서. 여기서는 **그레이박스 단계에서 무엇을 어떤 순서로 하는가**와 씬 분할·전환.

## 5.1 순서 (건너뛰지 않는다)
| 단계 | 산출물 | 통과 조건 |
|---|---|---|
| 0. 메트릭 | 속도·카메라 고정, `metrics.md`, 메트릭 씬(5.2) | 04 문서 4.1 표가 채워짐 |
| 1. 종이 | 방 그래프(JSON), 시간 예산, 맵당 한 줄 의도("탑이 처음 보이는 고갯길") | `dungeon_graph.py` 에러 0, `level_budget.py` 값이 04 문서 표 안 |
| 2. 그레이박스 | 회색 블록 + **최종 카메라 + 최종 이동 속도** + 문·스폰·세이브·상자 자리 표시 | 걸어서 끝까지 갈 수 있다 |
| 3. 플레이테스트 | 5.6의 측정표 | 06 체크리스트 A~D 통과 |
| 4. 아트 패스 | MeshLibrary 교체 → 조명 → 세트 드레싱 | 아트 뒤 06 체크리스트 A를 **다시** |

- 블록메시 단계의 플레이테스트가 가장 중요하다. 좋은 블록메시는 아트·조명 없이도 플레이어를 이끈다 [L4]. 그레이박스는 겉모습을 다듬기 전에 게임플레이를 확인하는 플레이 가능한 초안이고 [L14], 대부분의 레벨은 최종 배치 전에 큰 수정을 두 번 이상 거친다 [L14] → **통과 전에 타일·소품을 만들지 않는다**.
- 아트 패스는 레이아웃의 상당 부분이 정해졌다고 느낄 때 시작한다 [L14]. 맵 전체가 아니라 **한 화면만 먼저 최종 품질로**(vertical slice) 만들어 스케일을 확인하는 것은 괜찮다.
- 아트가 가독성을 깨는 일이 잦다(나무가 길을 가림, 강조색이 배경에 묻힘). 그래서 4단계 뒤에 A를 다시 본다.
- 그레이박스 색 규칙(색이 블록메시에 맥락을 주고 협업을 빠르게 한다 [L4]) ⚠ 배색은 임의:

| 색 | 의미 |
|---|---|
| 밝은 회색 | 걸을 수 있는 바닥 |
| 흰색/밝은 베이지 | 주 경로 |
| 어두운 회색 | 벽·절벽·못 가는 곳 |
| 노랑 | 상호작용(문, 상자, 스위치, 세이브) |
| 빨강 | 위험(함정, 보스, 고레벨 구역) |
| 파랑 | 물·낙하 |
| 초록 반투명 | 전경 가림 예정 덩어리(나무·지붕) — **그레이박스부터 넣는다** |

## 5.2 메트릭 씬 (`metrics_zoo.tscn`, 한 번 만들어 계속 쓴다)
최종 플레이어·카메라를 넣고 다음을 한 줄로 늘어놓는다 [L5]: 폭 1/2/3/4칸 복도, 높이 0.25/0.5/1/2칸 단차, 계단·경사, 문 개구부, 1칸·2칸 틈, 건물 외관 박스 1개, 전경 박스(카메라 쪽) 1개, 10m 직선(속도 측정). 여기서 "오를 수 있는 높이", "막는 높이", "가림 허용 폭"을 정해 `metrics.md`에 적는다.

## 5.3 그레이박싱 — CSG와 GridMap
| | CSG | GridMap |
|---|---|---|
| 쓸 때 | 첫 1시간, 형태·크기를 찾을 때. 비정형(강, 곡선 절벽) | 셀 크기가 정해진 뒤. 최종 레벨이 GridMap일 때 |
| 장점 | 크기를 숫자로 바로 바꿈, 빼기 연산으로 문·창 | 아트 패스 = 라이브러리 교체 |

**CSG**
- 루트 `CSGCombiner3D`(이름 `Greybox`)에 **`use_collision = true`**, 자식으로 `CSGBox3D`(바닥·벽·건물), `CSGPolygon3D`(불규칙 땅, Mode = Depth / 강·길은 Mode = Path + Path3D), `CSGCylinder3D`(탑·기둥). 자식의 `operation = Subtraction`으로 문·동굴 입구를 판다. 충돌은 static body처럼 동작한다 [L11].
- 스냅을 셀 크기에 맞춘다(뷰포트 상단 Transform → Configure Snap, 이동 스냅 = 셀 크기). 크기는 Inspector `size`에 셀 배수로.
- 색 규칙은 `material`에 StandardMaterial3D 5~6개를 만들어 돌려 쓴다.
- CSG는 프로토타이핑 전용이다: CPU 비용이 크다 [L11]. 그레이박스 통과 뒤 GridMap/메시로 다시 만들거나, Godot 4.4+에서는 뷰포트 상단 **CSG → Bake Mesh Instance / Bake Collision Shape**로 굽는다 [L11]. 스크립트로는 `bake_static_mesh()`, `bake_collision_shape()`이고 CSG 갱신이 한 프레임 늦으므로 `_ready`에서는 `await get_tree().process_frame` 뒤에 호출한다 [L11].

**GridMap**
- 그레이박스 전용 MeshLibrary(`greybox.meshlib`)를 만든다: 바닥, 주 경로 바닥, 벽, 경사/계단, 반 칸, 상호작용 표시 — 5.1 색으로 6~8개.
- **아이템 ID를 최종 라이브러리와 같게 유지**하면 아트 패스 때 GridMap의 `mesh_library`만 바꿔 끼워 전체가 교체된다 ⚠(GridMap은 셀마다 아이템 인덱스만 저장한다). 그래서 최종 타일셋도 "바닥/벽/경사/반 칸" 같은 **역할 단위**로 ID를 잡고, 변형 타일은 나중에 추가 ID로 덧칠한다.
- `cell_size`는 최종 블록 크기로 처음부터(기본값 (2, 2, 2)) [L11]. 높이 반 칸 단차를 쓰려면 Y만 절반으로.
- GridMap을 역할별로 나눈다: `Ground`(걷는 면), `Walls`, `Foreground`(가림 덩어리 — 통째로 숨기거나 가림 셰이더 재질을 줄 수 있게). 층이 많은 던전은 층별 GridMap.
- 상자·문·세이브·NPC 자리는 GridMap이 아니라 노랑 `CSGBox3D`나 `Marker3D`로 — 나중에 실제 씬으로 바꿔 끼운다.
- 스크립트로 깔 때: `set_cell_item(Vector3i(x, y, z), item_id)`, 지우기는 item에 `GridMap.INVALID_CELL_ITEM`, 조회는 `get_used_cells()`, 좌표 변환은 `local_to_map(to_local(global_pos))` [L11].

## 5.4 씬 분할
- 단위: **마을 외부 1, 실내마다 1(또는 실내 묶음 1), 필드 구역마다 1, 던전 층마다 1**. 전투는 별도 씬.
- 나누는 기준 ⚠: (a) 카메라 설정·조명·포그가 달라지는 곳(실내/실외, 층), (b) 주 경로 걷기 90초를 넘는 맵, (c) 문·동굴 입구·화면 가장자리처럼 페이드가 자연스러운 곳. 한 화면 안에서 보이는 두 지점 사이는 나누지 않는다.
- 맵 씬 구조(스크립트 [../scripts/level.gd](../scripts/level.gd)):
```
Level (Node3D, level.gd)
├─ Geometry      GridMap ×N 또는 Greybox(CSGCombiner3D)
├─ Props         game-polish 세트 드레싱
├─ Spawns        Marker3D ×N — 그룹 "spawn", 노드 이름 = 스폰 ID
├─ Doors         Area3D(door.gd) ×N
├─ Zones         Area3D — 조우 danger, 카메라 제한
├─ WorldEnvironment / DirectionalLight3D   맵마다 따로(값은 godot-hd2d 10 문서)
└─ Player        씬마다 인스턴스. 파티·진행 상태는 오토로드에
```

## 5.5 전환 — 문, 출입구, 스폰 포인트
1. [../scripts/scene_router.gd](../scripts/scene_router.gd)를 오토로드 `SceneRouter`로 등록(Project Settings → Globals → Autoload).
2. 출입구마다 `Area3D` + `CollisionShape3D`(BoxShape3D, 통로 폭 전체 × 깊이 1m) + [../scripts/door.gd](../scripts/door.gd). `target_scene`, `target_spawn` 지정. Area3D **Collision Mask에 플레이어 레이어**, 플레이어는 그룹 `player`.
3. 도착 지점마다 `Marker3D`를 그룹 `spawn`에 넣고 이름을 ID로(`from_town_south`). **문 Area3D 밖으로 1.5m 이상**, -Z가 걸어 나오는 방향.
4. 맵 루트에 `level.gd`, `player` 지정.

규칙과 흔한 실수:
- 스폰 ID는 "어디서 왔는가"로 짓는다(`from_<상대 씬>_<방위>`). 문과 마커는 항상 쌍 — A의 문 → B의 마커, B의 문 → A의 마커. 한쪽만 만들면 돌아올 때 엉뚱한 곳에 선다. ID가 없으면 `scene_router.gd`가 `push_error`를 낸다.
- **왕복 튕김**: 마커가 문 Area3D 안에 있으면 도착 즉시 다시 발동한다 → 마커를 밖에 두고, 라우터의 `busy` + 도착 후 0.4초 쿨다운이 이중으로 막는다.
- `body_entered`(물리 콜백) 안에서 씬을 바로 바꾸지 않는다 → `change_scene_to_file.call_deferred()` [L11]. `body_entered`는 두 번 올 수 있다 → `busy` 플래그 [L11].
- `change_scene_to_file()` 직후에는 새 씬에 접근할 수 없다(다음 프레임에 추가됨) [L11] → 배치는 새 씬의 `_ready`(level.gd)에서.
- 도착 프레임에 카메라가 원점에서 날아오지 않게: 카메라 보간이 있으면 배치 직후 목표 위치로 스냅.
- 들어간 방향과 나온 방향을 맞춘다 ⚠: 북쪽 문으로 들어갔으면 실내에서는 남쪽 아래에서 위로 걸어 들어온다(고정 카메라에서 "문 = 화면 아래 가장자리"가 실내 관례). 좌우 출구는 좌우 그대로.
- 맵 가장자리 출구는 Area3D를 화면 밖 1~2m에 두어, 캐릭터가 화면을 벗어나는 순간 페이드되게.
- 도착 화면 테스트(01 문서 1.5)를 마커마다.
- 문 열림 연출·실내 축소는 godot-hd2d 09 문서 9.5, 페이드 0.25초가 길게 느껴지면 0.15초까지.
- 큰 씬 로딩이 끊기면 문 근처 진입 시 `ResourceLoader.load_threaded_request(path)`로 미리 읽고 `change_scene_to_packed(ResourceLoader.load_threaded_get(path))` ⚠ 필요할 때만.

## 5.6 플레이테스트에서 재는 것
혼자 할 때는 하루 묵힌 뒤, 가능하면 처음 보는 사람에게 말없이 시킨다. 블록메시가 통하는지는 플레이테스트만이 알려 준다 [L4].
| 측정 | 방법 | 기준 |
|---|---|---|
| 입구→출구 걷기 시간 | 스톱워치(조우 끔) | 04 문서 표의 ±30% |
| 첫 방문 총 시간 | 조우 켬 | 세이브 사이 10~15분 이하 |
| 멈춰 선 곳 | 3초 이상 정지·되돌아간 지점 표시 | 갈림길이 아닌 곳에서 멈추면 안내 실패(01 문서 1.4) |
| 놓친 상자 | 끝난 뒤 획득 수 | 주 경로 상자 100%, 가지 상자 50% 이상 발견 |
| 벽 비빔 | 못 가는 곳으로 걸어간 횟수 | 맵당 2회 이하 → 넘으면 모호한 높이·가짜 문(01 문서 1.2, 02 문서 2.2) |
| 가려진 시간 | 캐릭터가 안 보인 구간 | 주 경로에서 1초 이하 |
