# 01. 측정 — 병목을 찾기 전에는 아무것도 바꾸지 않는다

확인 출처(2026-12-08, Godot stable=4.7 문서): [The profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html), [Debugger panel](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html), [Performance 클래스](https://docs.godotengine.org/en/stable/classes/class_performance.html), [Command line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html), [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html), [CPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html)

## 1.1 도구 4개와 용도
| 도구 | 보는 것 | 주의 |
|---|---|---|
| 디버거 **Profiler** 탭 | 함수별 Self/Inclusive 시간, Frame/Physics 시간 | 켜는 것 자체가 느리다(Start를 눌러야 동작). Self 시간으로 진짜 느린 함수를 찾는다. C#은 미지원 |
| 디버거 **Visual Profiler** 탭 | 렌더 단계별 CPU/GPU 시간 그래프 | **렌더 CPU만**(스크립트·물리 제외). 뷰포트 크기가 같아야 비교 가능. macOS Compatibility 미지원 |
| 디버거 **Monitors** 탭 | FPS·메모리·노드 수 등 그래프 | 자동 기록이라 나중에 열어도 된다. 커스텀 모니터: `Performance.add_custom_monitor("Game/Enemies", callable)` |
| 디버거 **Video RAM** 탭 | VRAM을 쓰는 리소스 목록과 총량 | 텍스처 다이어트 1순위 확인 |
| `scripts/perf_probe.gd` | 구간 평균/p95/최대 프레임 ms + 드로우콜·프리미티브·오브젝트·VRAM 평균을 JSON으로 | 수치 비교(전/후)용. 에디터 밖(릴리스 빌드)에서도 돈다 |

## 1.2 Performance 모니터 (전부 `Performance.get_monitor(Performance.X)`, 반환 float)
| 상수 | 단위 | 용도 |
|---|---|---|
| `TIME_FPS` | fps | 1초마다 갱신. 결론은 이걸로 내리지 않는다 |
| `TIME_PROCESS` / `TIME_PHYSICS_PROCESS` | **초** | 프레임당 처리 시간. ms로 보려면 ×1000 |
| `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` | 개 | 제출(CPU) 부하. 컬링된 건 제외 |
| `RENDER_TOTAL_PRIMITIVES_IN_FRAME` | 개 | 깊이·그림자 패스 때문에 부풀려 보인다 |
| `RENDER_TOTAL_OBJECTS_IN_FRAME` | 개 | 그려진 오브젝트 수 |
| `RENDER_VIDEO_MEM_USED` / `RENDER_TEXTURE_MEM_USED` | 바이트 | 텍스처+버텍스 / 텍스처만 |
| `MEMORY_STATIC` | 바이트 | **디버그 빌드만** 의미 있음 |
| `OBJECT_NODE_COUNT`, `OBJECT_ORPHAN_NODE_COUNT` | 개 | 노드 누수(고아 노드)는 후자가 계속 늘면 의심 |
| `PHYSICS_3D_ACTIVE_OBJECTS`, `PHYSICS_3D_COLLISION_PAIRS` | 개 | 물리 병목 확인 |
| `PIPELINE_COMPILATIONS_DRAW` 등 | 개 | 플레이 중 갑자기 늘면 첫 등장 시 셰이더 컴파일 스톨(4.4+, 문서 pipeline_compilations) |

뷰포트별 분해(보이는 패스 vs 그림자 패스): `get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)` (타입: `RENDER_INFO_TYPE_VISIBLE`/`_SHADOW`, 정보: `RENDER_INFO_OBJECTS_IN_FRAME`/`_PRIMITIVES_IN_FRAME`/`_DRAW_CALLS_IN_FRAME`; 클래스 문서에서 이름만 확인, 호출은 실행해 보지 않았다 ⚠).

## 1.3 측정 절차 (매번 같은 조건)
1. **고정 벤치 경로**: 카메라를 Tween/AnimationPlayer로 정해진 길(가장 무거운 장면 포함)을 돌게 한다. 손으로 걸으면 비교가 안 된다. 같은 시드, 같은 창 크기, 같은 렌더러.
2. **FPS가 아니라 프레임 시간(ms)**: 60fps 예산 = **16.67ms**, 144fps = 6.9ms. FPS 변화는 비선형이라 개선량이 왜곡된다. avg가 아니라 **p95·max**(끊김)를 본다.
3. V-Sync를 끄고 잰다(`--disable-vsync` 또는 `DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)`), 안 끄면 16.67ms에 붙어서 여유가 안 보인다. `OS.low_processor_usage_mode = false`도 확인(켜져 있으면 프레임당 6.9ms를 잔다 — 아래 1.5).
4. 워밍업 10프레임 이상 버린다(셰이더 컴파일·로딩). perf_probe의 `warmup_frames` 기본 10.
5. **한 번에 한 가지만** 바꾸고 3회 이상 재측정, 이득이 노이즈(avg 기준 약 5%) 안이면 되돌린다.
6. **릴리스 빌드나 최소 `--print-fps`로 최종 확인**. 에디터 안에서 돌린 숫자는 에디터 부하가 섞인다.

CLI(문서 확인): `--print-fps`(릴리스 빌드에서도 동작), `--disable-vsync`, `--max-fps <n>`, `--fixed-fps <n>`, `--rendering-method forward_plus|mobile|gl_compatibility`, `--headless`, `--script`.
perf_probe 자동 모드(autoload로 등록 시): `godot --path . -- --perf-out=C:/tmp/r.json --perf-sec=20 --perf-quit` (`--` 뒤가 사용자 인자).

## 1.4 병목 가르기 (위에서부터)
| 확인 | 결과 | 병목 |
|---|---|---|
| 창을 아주 작게 줄이거나 `scaling_3d_scale`을 0.5로 → ms가 크게 줄어듦 | 해상도에 비례 | **GPU(필레이트/포스트)** — 문서의 fill-rate 테스트와 같은 방식 |
| 해상도를 줄여도 ms 그대로, Profiler의 `_process`/`_physics_process` Self가 큼 | | **CPU 스크립트** |
| 해상도 무관 + 스크립트 시간 작음 + draw calls 수백~수천 | | **CPU 렌더 제출**(Visual Profiler의 CPU 쪽 큼) |
| `TIME_PHYSICS_PROCESS` 큼, `PHYSICS_3D_COLLISION_PAIRS` 많음 | | **물리** |
| 가끔 한 프레임만 20~100ms | | **스톨**: 셰이더 컴파일(`PIPELINE_COMPILATIONS_DRAW`↑), `load()` 동기 로딩, 인스턴스화, GC성 스파이크 |
| 시간이 갈수록 `OBJECT_NODE_COUNT`/`ORPHAN`/VRAM이 증가 | | **누수**(free 안 한 노드, 풀 미반환) |

## 1.5 perf_probe.gd와 테스트에서 실제로 확인한 것
- Godot 4.7.2, `--headless`: 렌더 모니터(draw calls·primitives·objects·video mem)는 **0**. 프레임 시간은 **6.9ms에 고정**된다(헤드리스는 그릴 수 없을 때 `low_processor_usage_mode_sleep_usec`=6900µs를 잔다). 헤드리스 숫자로 성능을 비교하지 않는다. 헤드리스는 JSON 구조/로직 검증용.
- Forward+ 창 모드(RTX 2070, V-Sync 끔, low_processor 끔, 200개 박스, 1회 측정): 박스마다 고유 머티리얼 draw calls 289 / avg 1.64ms, 머티리얼 공유 90 / 1.05ms, MultiMeshInstance3D 90 / 0.97ms. (기본 장면이 이미 약 90콜이라 순증은 +199.) → 같은 메시+머티리얼 공유만으로 Forward+ 자동 인스턴싱이 걸려 MultiMesh와 비슷해진다. 작은 장면의 1회 측정이라 **방향만 믿고** 실제 게임에서 다시 잰다.
- ⚠ `TIME_PROCESS`/`TIME_PHYSICS_PROCESS` 값은 헤드리스에서 벽시계 프레임 시간과 맞지 않았다(수 ms~20ms로 요동). 프레임 시간 판단은 perf_probe의 `frame_ms`(실측 간격)로 하고, 처리 시간은 Profiler로 본다.
- ⚠ 통계 주의: 스파이크가 전체의 5%를 넘으면 avg가 p95보다 커질 수 있다(수학적으로 보장되지 않음). 테스트는 정상 구간 120프레임에서 `min ≤ avg ≤ p95 ≤ max`를 단언하고, 스파이크가 많은 실제 게임 데이터에서는 p95·p99·`frames_over_16_7ms_pct`를 따로 읽는다.
