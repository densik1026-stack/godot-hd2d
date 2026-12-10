# 99. 확인하지 못한 것

## 2026-12-10 추가분 (04 문서, scripts/shader_warmup.gd)
- 04 문서 4.2~4.6의 API·설정 이름은 GitHub의 godot-docs `.rst`·`doc/classes/*.xml`(**master** 브랜치)로 대조했다. master는 4.7 이후 내용일 수 있어 4.4~4.6 프로젝트에서는 이름이 다를 수 있다. **4.1(릴리스별 변화)은 godotengine.org를 열지 못해 WebSearch 요약 기반**이다.
- `scripts/shader_warmup.gd`: **Godot에서 실행 안 함**(작업 환경에 Godot 없음). gdtoolkit `gdparse` 구문 검사만 통과. 가정 두 가지 — (1) `PIPELINE_COMPILATIONS_*` 모니터가 누적값이다(프레임별 값이면 `delta()`가 틀린다), (2) 불투명 2D UI 뒤에 가려진 3D도 실제로 그려져 컴파일을 유발한다(문서의 Compatibility 권장 방식이라 맞을 가능성이 높다).
- `PIPELINE_COMPILATIONS_*`가 누적인지 프레임별인지 Performance.xml에 명시가 없다.
- Shader Baker "20배"는 TPS 데모·D3D12/Metal 사례(릴리스 노트 요약).
- Jolt 설정은 UI 경로로 확인했고 `project.godot` 키 전체 경로(`physics/jolt_physics_3d/...`, `physics/3d/physics_engine`)는 추정(ProjectSettings.xml이 길어 해당 부분을 읽지 못함). Area3D↔StaticBody3D 기본 미감지는 WebSearch 요약 + rst의 `simulation/areas_detect_static_bodies` 키 언급으로 확인.
- 기억·추론 기반: `_process`로 움직이는 일반 노드도 보간 Off, 디버그 드로우 Occlusion Culling Buffer, 오클루전 버퍼 래스터화의 CPU 비용, 숨긴 인스턴스에 override 머티리얼을 걸어 두면 그 파이프라인도 잡힌다는 것. `physics_jitter_fix`를 0으로 두라는 안내는 quick start·advanced 문서에서 찾지 못해 본문에서 뺐다.
- 4.6 Glow: "톤매핑 전 합성"은 서드파티 요약 1건, 기본 블렌드 모드가 무엇으로 바뀌었는지는 미확인. 2D 배칭 1.1~7배는 dev 스냅숏 수치(정식 릴리스 수치 아님).
- 4.6의 D3D12 기본값: dev 스냅숏은 "새 프로젝트만"이라고 했고 한 기사는 Vulkan이 유지된다고 써 엇갈린다. `project.godot`의 `rendering/rendering_device/driver.windows`를 직접 본다.
- CPUParticles3D 변환 시 사라지는 기능 목록은 서드파티(godotlab) 출처.
- "HD-2D 야외에서 오클루전 컬링 이득이 작다", "HD-2D RPG는 물리 부하가 작다"는 추론이다. 측정으로 확인할 것.

## 기존 (SKILL.md에서 옮김)
`TIME_PROCESS` 헤드리스 값이 벽시계와 안 맞음, Viewport `get_render_info` 호출 실행 미검증, `thread_model`·`run_on_separate_thread` 값의 의미, 파티클 충돌 종류별 비용 순서, Omni 그림자 비용 비교, 디버그 vs 릴리스 성능 차 공식 문장, `THREAD_LOAD_*` 열거형 이름, 각 포스트 효과의 절대 비용(GPU마다 달라 직접 측정). Nearest 3D 스케일링은 4.7 릴리스 노트에 신기능으로 올라 있어 4.4~4.6에는 없는 것으로 본다(요약 기반).
