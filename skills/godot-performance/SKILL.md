---
name: godot-performance
description: Godot 4(4.4~4.7) 게임, 특히 스프라이트가 있는 HD-2D 3D 씬의 성능을 "측정 → 병목 분류(CPU 스크립트/렌더 제출/GPU/물리/메모리/로딩) → 하나만 변경 → 재측정" 순서로 최적화한다. Profiler·Visual Profiler·Performance 모니터, 프레임 시간(ms)과 p95, 고정 벤치 카메라, perf_probe.gd 리포트, draw call(MultiMesh·머티리얼 공유·Visibility Range·오클루전 컬링), Forward+ 조명·SSAO·SDFGI·그림자 비용, GPUParticles, 스크립트 _process 정리와 오브젝트 풀, 텍스처 VRAM·스레드 로딩·셰이더 컴파일 끊김, 릴리스 빌드, Low/Medium/High 품질 티어. 합의한 룩은 묻지 않고 깎지 않는다. Use when 사용자가 "성능 최적화", "프레임 드랍", "렉", "FPS", "드로우콜", "최적화", "저사양", "로딩 느림", "메모리", "끊김", "stutter", "optimize", "profiling"을 말할 때. 연출 예산은 game-polish, 조명·포스트 룩 수치는 godot-hd2d 스킬과 함께 쓴다.
---

# Godot 4 성능 최적화 (측정 먼저)

> Verification: 2026-12-08 Godot 4.7.2 `scripts/test_perf_probe.gd`를 `--headless`로 5회 실행 PASS(JSON 키·avg≤p95≤max 단언), `--rendering-method forward_plus`(RTX 2070)에서 1회 PASS — 200개 박스 draw calls: 고유 머티리얼 289 / 공유 90 / MultiMesh 90, 프레임 avg 1.64 / 1.05 / 0.97ms(1회 측정, 방향만 신뢰). `scripts/quality_tiers.gd`는 헤드리스 스모크 PASS(렌더 효과는 실측 안 함). API 이름은 docs.godotengine.org/en/stable(4.7) 클래스·튜토리얼 페이지로 대조. 미확인은 ⚠.

## 규칙 (이 스킬의 전부)
1. **측정 없이 고치지 않는다.** 감으로 고친 최적화는 대개 룩만 깎는다.
2. 병목을 분류한다: **CPU 스크립트 / CPU 렌더 제출(draw call) / GPU(필레이트·포스트·그림자) / 물리 / 메모리 / 로딩 스톨**. 분류법: [01 문서 1.4](references/01-measuring.md).
3. **한 번에 하나만 바꾸고 같은 벤치로 재측정**한다. 이득이 노이즈(약 5%) 이내면 되돌린다.
4. **합의한 아트 룩(HD-2D 포스트, 픽셀 Lossless, 그림자 모양 등)은 사용자 확인 없이 깎지 않는다.** 룩이 바뀌는 최적화는 전/후 스크린샷을 보여 주고 묻는다. 먼저 룩이 안 바뀌는 것(공유, 컬링, 정지 액터 끄기, 풀링)부터.
5. **FPS가 아니라 프레임 시간(ms)**, avg가 아니라 **p95·max**. 예산: 60fps=16.67ms, 144fps=6.9ms. CPU/GPU 각각이 그 안에 들어와야 한다.

## 빠른 시작
1. `scripts/perf_probe.gd`를 프로젝트에 복사해 autoload로 등록(또는 `add_child`).
2. **고정 벤치 경로**를 만든다: 카메라가 가장 무거운 장면(숲, 도시, 이펙트 전투)을 지나는 Tween/AnimationPlayer. V-Sync 끔.
3. `probe.start("user://perf/before.json", 20.0, 0, "before")` 또는 `godot --path . -- --perf-out=C:/tmp/before.json --perf-sec=20 --perf-quit`.
4. 디버거 Profiler/Visual Profiler로 병목 분류 → 아래 표에서 한 가지 수정 → `after.json`과 비교(`frame_ms.p95`, `draw_calls_avg`, `video_mem_mb_avg`).
5. 이득 있으면 유지, 없으면 되돌린다. 기록: 무엇을, 얼마(ms)를.
6. 마지막에 **릴리스 내보내기**로 한 번 더 확인하고 저사양 기기에서 Low 티어 점검([03 문서 3.5](references/03-scripts-memory-tiers.md)).

## 증상 → 원인 → 고칠 곳
| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 해상도를 줄이면 빨라짐 | GPU 필레이트·포스트·그림자 | A/B 끄기 → [02 문서 2.3](references/02-render-cost.md) (SDFGI·SSAO quality·그림자 거리, 겹친 투명 카드 2.4) |
| 해상도 줄여도 ms 그대로, draw calls 수백+ | 머티리얼·메시가 제각각, 소품마다 노드 | 머티리얼 공유, MultiMesh, 정적 병합 → 02 문서 2.1 |
| 소품에 Opaque Pre-Pass를 쓰는데 draw call이 많음 | Pre-Pass·알파 블렌드는 자동 인스턴싱 제외 | Alpha Scissor 검토(그림자·가장자리 룩 확인 필수) → 02 문서 2.1 |
| 카메라 방향에 따라 급락 | 한 방향에 소품·그림자 몰림, 컬링 부재 | Visibility Range, 오클루전 컬링, VisibleOnScreenEnabler3D → 02 문서 2.2 |
| 라이트를 늘리면 급락 | 그림자 캐스팅 Omni/Spot 과다 | 작은 라이트 `shadow_enabled=false`, `distance_fade` → 02 문서 2.3 |
| 파티클 이펙트 때 끊김 | amount 과다, 큰 `visibility_aabb`, 충돌, 첫 등장 시 컴파일 | 02 문서 2.5, 03 문서 3.3 |
| 가만히 서 있어도 CPU 높음 | 모든 액터가 `_process` 상시 실행 | `set_process(false)`, 시그널/Timer, Enabler → [03 문서 3.1](references/03-scripts-memory-tiers.md) |
| 전투·스폰 순간만 끊김 | 인스턴스화/해제, 동기 `load()` | 오브젝트 풀, `load_threaded_request` → 03 문서 3.1, 3.3 |
| 어떤 이펙트/적이 처음 나올 때만 끊김 | 셰이더·파이프라인 컴파일 | Shader Baker, 숨겨둔 사전 인스턴스, `PIPELINE_COMPILATIONS_DRAW` 확인 → 03 문서 3.3 |
| 물리 시간 큼, `COLLISION_PAIRS` 많음 | Area/RayCast 과다, 복잡한 충돌 도형 | 레이어·마스크, 단순 도형, 쿼리 통합 → 03 문서 3.1 |
| VRAM·로딩 큼 | 큰 Lossless 시트, 안 쓰는 텍스처, 풀 크기 | Video RAM 탭, 시트 패킹; 스프라이트 Lossless는 유지 → [03 문서 3.2](references/03-scripts-memory-tiers.md) |
| 오래 플레이하면 느려짐/메모리 증가 | 고아 노드, 풀 반환 누락 | `OBJECT_ORPHAN_NODE_COUNT`·`OBJECT_COUNT` 추이 → 03 문서 3.2 |
| 에디터에서만 느림 | 에디터·디버거 오버헤드 | 릴리스 내보내기로 측정 → 03 문서 3.4 |
| 저사양 PC에서만 느림 | 모든 기능이 한 설정 | Low/Medium/High 티어 → 03 문서 3.5 |
| 헤드리스에서 draw call 0, 프레임 6.9ms 고정 | 헤드리스는 렌더 안 함·대기 | 헤드리스는 로직 검증용, 성능은 창 모드 → 01 문서 1.5 |

## 스크립트
| 파일 | 용도 |
|---|---|
| [scripts/perf_probe.gd](scripts/perf_probe.gd) | Node/autoload. 매 프레임 ms를 기록하고 `sample_every`프레임마다 모니터 샘플. avg/min/p50/p95/p99/max, 16.7ms 초과 비율, draw calls·primitives·objects·VRAM·노드 수 평균을 JSON으로 저장. 시그널 `finished(report)`. `show_label`(F3 토글)로 화면 표시. 헤드리스는 렌더 모니터 0 |
| [scripts/test_perf_probe.gd](scripts/test_perf_probe.gd) | `extends SceneTree` 자체 테스트(박스 200개: 고유 머티리얼 / 공유 / MultiMesh, 각 120프레임). 키·정렬 단언, 결과 출력, 통과 시 `quit(0)` |
| [scripts/quality_tiers.gd](scripts/quality_tiers.gd) | Low/Medium/High 프리셋. 낮은 티어는 작성값에서 내리기만 하고 High는 원복 |

테스트 실행(항상 `timeout`, 스크립트 오류 시 Godot이 멈출 수 있다):
```
timeout 120 godot --headless --script <절대경로>/test_perf_probe.gd
timeout 120 godot --rendering-method forward_plus --script <절대경로>/test_perf_probe.gd   # 실제 draw call
```

## 하지 말 것
- 병목 확인 전에 SDFGI/SSAO부터 끄기. 기능마다 ms 차이를 재서 **비싼 것부터**, 룩 영향이 작은 것부터 깎는다.
- 물리 틱을 30Hz로 낮춰 CPU를 아끼기(지터·입력 지연, 문서 경고). 먼저 보간과 충돌 단순화.
- 픽셀 스프라이트에 VRAM 압축 허용(깨짐). 허용은 사용자 확인 후, 기본은 Lossless 유지.
- 헤드리스 숫자나 에디터 안 숫자로 "빨라졌다"고 결론.
- "움직임 예산"류 연출 판단(game-polish)과 섞기: 이 스킬은 비용만 다룬다.

## 확인 못 한 것 (⚠)
`TIME_PROCESS` 헤드리스 값이 벽시계와 안 맞음, Viewport `get_render_info` 호출 실행 미검증, `thread_model`·`run_on_separate_thread` 값의 의미, 파티클 충돌 종류별 비용 순서, Omni 그림자 비용 비교, `amount` 변경 시 재시작, 디버그 vs 릴리스 성능 차 공식 문장, `THREAD_LOAD_*` 열거형 이름, Nearest 3D 스케일링의 4.4~4.6 지원, 각 포스트 효과의 절대 비용(GPU마다 달라 직접 측정). 출처 목록은 각 references 첫 줄.
