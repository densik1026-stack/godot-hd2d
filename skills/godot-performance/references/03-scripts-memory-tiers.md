# 03. 스크립트·메모리·로딩·빌드·품질 티어

확인 출처(2026-12-08): [CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html), [Background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html), [Importing images](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html), [Pipeline compilations](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html), [Node](https://docs.godotengine.org/en/stable/classes/class_node.html), [ResourceLoader](https://docs.godotengine.org/en/stable/classes/class_resourceloader.html), [Command line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html), [Using multiple threads](https://docs.godotengine.org/en/stable/tutorials/performance/using_multiple_threads.html)

## 3.1 스크립트 (CPU) — Profiler의 **Self** 시간 큰 함수부터
| 하지 말 것 | 대신 |
|---|---|
| 가만히 있는 액터가 매 프레임 `_process`/`_physics_process` | 필요 없을 땐 `set_process(false)` / `set_physics_process(false)`(해당 콜백만 끔). 전체를 끄려면 `process_mode = Node.PROCESS_MODE_DISABLED`. 깨울 때 시그널·`Timer`로 켠다 |
| 화면 밖 NPC 전부 갱신 | `VisibleOnScreenEnabler3D`(02 문서 2.2), 거리 기준 틱 분산(매 프레임 N마리만) |
| 매 프레임 `get_node("A/B")`, `get_tree().get_nodes_in_group()` | `@onready var` 로 캐시, 그룹은 변할 때만 다시 조회 |
| 핫 루프에서 `Array`/`Dictionary`/`Vector` 새로 만들기, 문자열 연결·`str()`·`print` | 멤버 변수 재사용, 타입 지정(`var x: int`, `Array[Node3D]`, `PackedVector3Array`), 로그는 디버그 플래그로 |
| 폴링(`if hp <= 0` 을 프레임마다) | 값이 바뀔 때만 시그널 emit |
| 총알·이펙트·데미지 숫자를 `instantiate()`/`queue_free()` 반복 | **오브젝트 풀**: 미리 N개 만들어 숨기고(`visible=false`, `process_mode=DISABLED`) 재사용. 풀 크기와 반환 누락(고아 노드)을 모니터로 확인 |
| 물리 쿼리 남발(`Area3D` 수백 개, 매 프레임 `RayCast3D` 여러 개) | 필요할 때만 `force_raycast_update()`, 겹침 감지는 한 곳으로 모으고 충돌 레이어·마스크를 좁힌다. `PHYSICS_3D_COLLISION_PAIRS`로 확인 |
| 물리 틱을 낮춰 CPU 절약 | 문서: 60Hz→30/20Hz는 지터·입력 지연 위험, 실시간 플레이어 이동엔 기본 60Hz 유지 권장. 대신 **물리 보간**(`physics/common/physics_interpolation`, 문서: 물리 틱보다 훨씬 쌈)과 단순한 충돌 도형 |
| 노드를 숨기기만 하고 트리에 방치 | 문서: 수가 매우 많으면 `remove_child`/`add_child`가 숨기기·일시정지보다 나을 수 있다. 측정해서 결정 |
| 구간 시간을 감으로 추정 | `Time.get_ticks_usec()`로 1,000회+ 반복 측정(문서 권장) |

스크립트를 줄이다가 **게임 규칙이 바뀌면**(예: 적이 화면 밖에서 멈춤) 사용자에게 먼저 묻는다.

## 3.2 메모리·텍스처
- **3D 텍스처는 기본이 VRAM Compressed**(Detect 3D). VRAM 4~6배 절약이지만 **픽셀아트는 3D에서도 깨진다**(문서도 "Disable VRAM compression for pixel art, even in 3D"). godot-hd2d 1장의 픽셀 스프라이트 Lossless + Compress To Disabled가 그 이유다. 즉 **스프라이트는 Lossless 유지**(VRAM 많이 씀), 대신 다른 곳에서 줄인다:
  - 지형·벽·소품의 **일반 3D 텍스처(비 픽셀아트)**: VRAM Compressed 유지(기본값), 큰 텍스처는 해상도를 줄인다.
  - 스프라이트시트는 **빈 칸 없이 패킹**하고 방향/프레임을 한 시트에. 4096² Lossless RGBA+밉맵 ≈ 85MiB, 2048² ≈ 21MiB(문서 표). 안 보이는 큰 시트가 있는지 **Video RAM 탭**에서 확인.
  - 밉맵은 먼 거리 3D에서 성능에 유리하지만 메모리 +33%. 카메라가 고정 거리라면 스프라이트는 밉맵 끄기(−25%) ⚠ 룩(축소 시 반짝임) 확인 후.
  - 알파 없는 텍스처는 RGB8로(−25%).
  - 트레이드오프: 스프라이트 Lossless는 건드리지 않는다. 용량이 문제면 "시트 크기·불필요 프레임·사용하지 않는 방향"을 줄이는 쪽을 먼저 제안하고, VRAM 압축 허용은 사용자 확인 후.
- 누수 확인: `OBJECT_ORPHAN_NODE_COUNT`, `OBJECT_COUNT`, `OBJECT_RESOURCE_COUNT`, `MEMORY_STATIC`(디버그만)을 맵 이동 전후로 perf_probe 두 번 돌려 비교.

## 3.3 로딩·스톨
- `load()`/`preload` 동기 로딩은 그 프레임을 멈춘다. 큰 씬·맵은 **`ResourceLoader.load_threaded_request(path, type_hint, use_sub_threads, cache_mode)`** → 매 프레임 `ResourceLoader.load_threaded_get_status(path, progress_array)`로 진행률 → 끝나면 `load_threaded_get(path)`(안 끝났는데 부르면 `load()`처럼 막힌다. 문서). 상태 열거형 이름(`THREAD_LOAD_LOADED` 등)은 클래스 문서에서 쓰기 전에 확인 ⚠.
- 자주 쓰는 작은 씬은 `preload`(컴파일 타임) 후 풀링. 큰 씬 `instantiate()` 자체가 스톨을 만들 수 있으니 로딩 화면 뒤에서 하거나 프레임 분산 ⚠(측정).
- **셰이더/파이프라인 컴파일 스톨**(4.4+): 처음 보이는 순간 끊김. 대응(문서): 내보내기 프리셋의 **Shader Baker** 사용, 플레이 중 처음 생기는 이펙트는 **숨겨둔 인스턴스를 미리 두기**, 기능(MSAA 변경, VoxelGI 추가)은 로딩 화면 뒤에서 전환, Compatibility는 로딩 중 머티리얼·파티클을 한 프레임 이상 화면에 표시. `PIPELINE_COMPILATIONS_DRAW`가 플레이 중 오르면 사전 컴파일 누락. 모니터 5종 읽는 법·대응 순서·`shader_warmup.gd`는 04 문서 4.2.

## 3.4 내보내기·빌드
- 측정은 **릴리스 내보내기**(`--export-release <preset> <path>`)로 한 번 더. 디버그 템플릿/에디터 실행은 디버거·프로파일러 오버헤드가 있다 ⚠(문서에서 이 비교 문장을 찾지 못함, 일반 지식). `MEMORY_STATIC`은 디버그 빌드만 값이 있다(Performance 문서).
- `print()`/`push_warning` 매 프레임 호출은 느리다(출력·문자열 생성 비용). 디버그 전용 로그는 `if OS.is_debug_build():`로 감싸거나 지운다 ⚠(비용 크기는 미측정).
- `--print-fps`는 릴리스에서도 동작(문서), 프레임 상한은 `--max-fps` 또는 프로젝트 `application/run/max_fps`.
- 스레드: 프로젝트 `rendering/driver/threads/thread_model`, `physics/3d/run_on_separate_thread`가 있다. ⚠ 값의 의미와 안정성은 확인하지 못했다 — 바꾸기 전에 해당 설정 설명을 읽고 한 번에 하나만 A/B. 독립 계산(경로탐색·절차 생성)을 `Thread`/`WorkerThreadPool`로 빼는 건 문서가 권하나 공유 데이터 동기화 주의.

## 3.5 품질 티어 (저사양 PC용, High는 아트 그대로)
`scripts/quality_tiers.gd`: 낮은 티어는 **작성된 값에서 내리기만** 하고 High는 원래 값 복원(값은 노드 메타에 기억). 헤드리스 스모크 테스트로 Low→Medium→High 복원을 확인했다(렌더 효과는 실측 안 함).

| 항목 | Low | Medium | High |
|---|---|---|---|
| SSAO | 끔 | 켬(작성값) | 작성값 |
| SSIL, SDFGI, SSR, 볼류메트릭 포그 | 끔 | 끔 | 작성값 |
| 3D 해상도 스케일 | 0.75 | 1.0 | 작성값 |
| 위치 그림자 아틀라스 | ≤2048 | ≤2048 | 작성값 |
| 방향광 그림자 거리 | ×0.5 | ×0.75 | 그대로 |
| 소품 라이트 그림자 | 끔(그룹 `tier_shadow_optional`) | 켬 | 켬 |
| 파티클 `amount_ratio` | ×0.4 | ×0.7 | 1.0 |
| Glow | 유지 | 유지 | 유지 |

사용: `const Tiers := preload("res://quality_tiers.gd")` → `Tiers.apply(Tiers.Tier.LOW, get_tree(), $WorldEnvironment.environment)`. 그룹은 선택(없으면 건너뜀). 설정 메뉴 값은 `user://` ConfigFile로 저장하고, **기본 티어는 첫 실행 때 perf_probe 벤치(5~10초) 결과 p95로 제안**하되 사용자가 바꿀 수 있게 한다.
수치(0.75, ×0.5 등)는 시작값이다. 각 티어를 대상 저사양 기기에서 p95 < 16.7ms인지 재서 조정하고, 룩이 크게 달라지면 사용자에게 보여 준다.
