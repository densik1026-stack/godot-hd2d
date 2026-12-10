# 99. 확인하지 못한 것

## 2026-12-10 추가분 (04 문서, scripts/shader_warmup.gd)
- **원문을 열지 못했다.** 이 세션에서 docs.godotengine.org·godotengine.org가 차단되어 04 문서의 모든 사실은 WebSearch 결과 요약에 근거한다. 요약이 인용한 문장은 그대로 옮겼지만 페이지 전체 맥락은 보지 못했다.
- `scripts/shader_warmup.gd`: **Godot에서 실행 안 함**(작업 환경에 Godot 없음). gdtoolkit `gdparse` 구문 검사만 통과. 가정 두 가지 — (1) `PIPELINE_COMPILATIONS_*` 모니터가 누적값이다(프레임별 값이면 `delta()`가 틀린다), (2) 불투명 2D UI 뒤에 가려진 3D도 실제로 그려져 컴파일을 유발한다(문서의 Compatibility 권장 방식이라 맞을 가능성이 높다).
- 파이프라인 모니터 5개의 "언제" 설명 중 `_SURFACE`의 정확한 시점과 "사전 컴파일이 여전히 못 잡는 기능 목록"은 요약에 없었다(문서의 해당 절이 검색 결과에서 비어 있었다).
- Shader Baker의 내보내기 옵션 키 이름, "20배"는 TPS 데모·D3D12/Metal 사례이며 Vulkan에서의 효과는 확인 못 함.
- 설정 **키 경로**는 UI 이름만 확인: Jolt의 Areas Detect Static Bodies / Generate All Kinematic Contacts / Enable Ray Cast Face Index(`physics/jolt_physics_3d/...` 아래일 것으로 추정), `physics/3d/physics_engine`.
- 기억 기반(이번에 확인 못 함): `Node3D.get_global_transform_interpolated()`, `physics_interpolation_mode` Off로 카메라를 직접 보간하는 패턴, `physics/common/physics_jitter_fix = 0` 권장, `GPUParticles3D.finished` 시그널, MultiMesh `use_colors`/`use_custom_data`를 `instance_count` 전에 설정, 디버그 드로우 Occlusion Culling Buffer, 오클루전 버퍼 래스터화의 CPU 비용.
- 4.6 Glow: "톤매핑 전 합성"은 서드파티 요약 1건, 기본 블렌드 모드가 무엇으로 바뀌었는지는 미확인. 2D 배칭 1.1~7배는 dev 스냅숏 수치(정식 릴리스 수치 아님).
- 4.6의 D3D12 기본값: dev 스냅숏은 "새 프로젝트만"이라고 했고 한 기사는 Vulkan이 유지된다고 써 엇갈린다. `project.godot`의 `rendering/rendering_device/driver.windows`를 직접 본다.
- CPUParticles3D 변환 시 사라지는 기능 목록은 서드파티(godotlab) 출처.
- "HD-2D 야외에서 오클루전 컬링 이득이 작다", "HD-2D RPG는 물리 부하가 작다"는 추론이다. 측정으로 확인할 것.

## 기존 (SKILL.md에서 옮김)
`TIME_PROCESS` 헤드리스 값이 벽시계와 안 맞음, Viewport `get_render_info` 호출 실행 미검증, `thread_model`·`run_on_separate_thread` 값의 의미, 파티클 충돌 종류별 비용 순서, Omni 그림자 비용 비교, `amount` 변경 시 재시작, 디버그 vs 릴리스 성능 차 공식 문장, `THREAD_LOAD_*` 열거형 이름, 각 포스트 효과의 절대 비용(GPU마다 달라 직접 측정). Nearest 3D 스케일링은 4.7 릴리스 노트에 신기능으로 올라 있어 4.4~4.6에는 없는 것으로 본다(요약 기반).
