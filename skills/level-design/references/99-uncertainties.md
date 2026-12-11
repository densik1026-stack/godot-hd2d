# 99. 확인 못 한 것

## 조사 한계
- 이 세션에서 WebFetch가 막혔다(boristhebrave.com, medium.com, gamedeveloper.com, github.io 모두 DNS 차단). **모든 출처는 WebSearch가 돌려준 요약·발췌로만 확인했고 원문 전체를 읽지 못했다.** SKILL.md Source의 각 항목은 "검색 요약"이다. 원문에서 맥락이 다를 수 있다.
- GDC 발표 영상, Boss Keys 영상은 보지 않았다. Boss Keys 내용은 2차 글의 검색 요약에 의존한다.
- 옥토패스 개발진이 전경 가림·숨은 길·필드 설계를 직접 설명한 자료는 찾지 못했다([L1]은 "고정 카메라, 한 화면에 가고 싶은 곳"까지만). 01 문서 1.1~1.3의 방향·가림 규칙은 **고정 카메라 기하에서 이끈 추론**이다.
- 드래곤 퀘스트 마을의 시설 배치 규칙을 다룬 분석 글은 찾지 못했다. 02 문서 2.2~2.4의 배치 순서·NPC 수는 경험칙이다.
- 드래곤 퀘스트·옥토패스의 걸음 수 기준 조우율 공식은 확인하지 못했다. 옥토패스 II의 22초/10초는 Game8의 5회 표본이다.

## ⚠ 수치 (전부 출발값, 근거 약함)
- 길 폭(3~4칸 / 1.5~2칸), 가림 1초, 층 3개, 모호한 단차 범위, 랜드마크 1.5배
- 마을 시간 예산, NPC·건물 수
- 던전 걷기 시간, 가지 15초, 열쇠 30초, 상자 밀도, 세이브 간격 10~15분, `MAX_RETURN_ROOMS = 4`
- 화면 횡단 3~6초, 주 경로 길이 ≈ 맵 한 변 × 1.5~2.5

## Godot (실행 검증 안 함 — 이 머신에 Godot 없음)
- `scene_router.gd`, `door.gd`, `level.gd`, 03 문서의 조우 거리 예산 스니펫은 직접 작성했고 실행하지 않았다. API 이름(`change_scene_to_file`, `Callable.call_deferred`, `get_nodes_in_group`, `Area3D.body_entered`, `Control.set_anchors_preset`)은 기억과 검색 요약 기준.
- "GridMap의 `mesh_library`를 같은 아이템 ID의 다른 라이브러리로 바꾸면 전체가 교체된다"는 GridMap이 셀에 인덱스만 저장한다는 사실에서 이끈 것으로, 에디터에서 해 보지 않았다. 회전값·충돌 셰이프도 새 라이브러리 것을 따르는지 확인 필요.
- CSG → Bake Mesh Instance 메뉴는 4.4+ 문서 요약 기준. 4.3 이하는 메뉴가 없다(GLTF 내보내기나 수동 재제작).
- `SceneTree.scene_changed` 시그널(최신 문서에 보임)은 버전 확인을 못 해 쓰지 않았다. 대신 새 씬 `_ready`에서 배치한다.
- CSGCombiner3D 루트의 `use_collision`이 자식 전체 결과에 충돌을 만드는 동작, Configure Snap 메뉴 위치는 기억 기준.
- 직교 카메라 `size`가 Keep Height에서 세로 길이라는 것은 기억 기준.

## 스크립트 한계
- `dungeon_graph.py`: 이름 있는 비소모 열쇠만. 소프트락 검사는 "모든 열쇠를 얻은 최종 상태에서 입구 복귀 가능"만 본다(열쇠를 얻기 전에 일방통행으로 갇히는 경우는 못 잡는다). 방 단위라 거리(초)는 모른다.
- `level_budget.py screen`: 평지, 카메라 롤 0, 초점 = 플레이어 발밑 가정. 바닥 범위는 화면 세로 중앙선 기준이라 모서리는 더 넓다.
