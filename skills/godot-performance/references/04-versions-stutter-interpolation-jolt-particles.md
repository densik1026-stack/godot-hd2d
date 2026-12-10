# 04. 버전별 변화(4.4~4.7), 셰이더 끊김 대책, 3D 물리 보간, Jolt, 파티클 선택

> 2026-12-10 추가. 이 세션에서는 docs.godotengine.org·godotengine.org를 **열 수 없어** WebSearch 결과 요약으로만 확인했다(문서 끝 Source). 요약에 없던 프로퍼티 키·기억 기반 내용은 ⚠ + [99](99-uncertainties.md). 프로젝트에 적용하기 전에 에디터의 설정 이름과 대조한다. 실측 수치 없음.

## 4.1 버전별 성능 관련 변화 — 프로젝트의 Godot 버전부터 확인한다

| 버전 | 변화 | 이 스킬에서 달라지는 행동 |
|---|---|---|
| 4.4 | **Ubershader + 파이프라인 사전 컴파일**(Forward+/Mobile). **Jolt** 엔진 내장(실험적, 선택). **3D 물리 보간**(선택) | 4.3 이하의 "머티리얼을 카메라 앞에 한 번씩 보여 주기" 꼼수는 RD 렌더러에선 기본 불필요. Compatibility는 여전히 필요(4.2) |
| 4.5 | **Shader Baker**(내보내기 옵션). 3D 물리 보간이 SceneTree로 이동(3D 물리 성능↑). 스텐실 버퍼. 웹 WASM SIMD | 로딩이 긴 플랫폼(D3D12·Metal)은 Shader Baker를 켠다. TPS 데모 로딩 20배 단축 사례(D3D12/Metal 한정 수치) |
| 4.6 | **새 프로젝트** 기본 3D 물리 = Jolt. **새 프로젝트** Windows 기본 드라이버 = D3D12. Glow 재작업(톤매핑 **전** 합성, 기본값 변경). SSR 재작성(반해상도/전체 해상도 모드). 2D 렌더러 배칭 개선(GPU 바운드에서 1.1~7배, dev 스냅숏 수치) | 기존 프로젝트는 물리·드라이버 **그대로**(자동 전환 없음). 4.5→4.6 업그레이드 후 **Glow 룩 전/후 스크린샷 비교**(HD-2D 핵심 룩, godot-hd2d와 함께). SSR 전체 해상도는 더 비쌈 → 티어 Low/Medium은 반해상도 |
| 4.7 | 뷰포트 **Nearest 스케일링** 추가(비용 ≈ Bilinear). 패스별 environment uniform 풀로 렌더 제출 개선. AreaLight3D | `scaling_3d_mode` Nearest는 **4.7부터** → 4.4~4.6 프로젝트에서 쓰지 않는다(02 문서 2.3의 ⚠ 해소). AreaLight3D 비용은 미측정 → 쓰기 전 A/B |

- Windows 드라이버 확인/전환: `rendering/rendering_device/driver.windows` = `vulkan` | `d3d12`. 기존 4.5 프로젝트를 d3d12로 바꾸려면 수동. **드라이버가 다르면 벤치 결과를 비교하지 않는다** — before/after는 같은 드라이버로, perf_probe 태그에 드라이버를 적는다.
- D3D12는 셰이더 변환 때문에 첫 로딩이 길 수 있다 → 4.6 새 프로젝트의 Windows 빌드는 Shader Baker를 기본으로 검토(4.2).
- 버전을 올린 직후의 성능 비교는 "엔진만 바꾼 상태"로 같은 벤치를 먼저 잰다(SKILL 규칙 3: 한 번에 하나).

## 4.2 셰이더(파이프라인) 컴파일 끊김 — 4.4+ 대응 순서

1. **셰이더 문제인지 먼저 확인.** 모니터 5개(디버거 Monitors 탭, 또는 `scripts/shader_warmup.gd`의 `snapshot()`):

| `Performance.PIPELINE_COMPILATIONS_*` | 언제 | 판단 |
|---|---|---|
| `_CANVAS` | 2D 캔버스 렌더러가 유발 | UI·2D 이펙트 첫 등장 |
| `_MESH` | 메시 로딩 시 | 정상. **로딩 화면 뒤에서** 일어나게만 한다 |
| `_SURFACE` | 서피스가 캐시될 때 ⚠(정확한 시점 미확인) | 플레이 중 오르면 끊김 가능 → 그 리소스를 로딩 때 미리 올린다 |
| `_DRAW` | 그리는 순간 | **끊김의 직접 원인.** Ubershader에서는 일어나면 안 됨(문서: 보이면 버그 리포트) |
| `_SPECIALIZATION` | 백그라운드 최적화 컴파일 | 끊김 아님. 무시 |

   끊기는 순간 이 값들이 안 오르면 셰이더가 아니다 → 동기 `load()`·`instantiate()`(03 문서 3.3)를 본다. V-Sync/VRR 조정은 이런 큰 스톨에 효과 없다(문서).
2. **Forward+/Mobile**: 리소스를 게임 시작이 아니라 **씬 로딩 중에 로드**하면(스레드 로딩 포함) 사전 컴파일이 로딩 화면 뒤에서 끝난다. 플레이 중 처음 `load()`되는 이펙트·적이 남은 원인 1순위 → `preload`하거나 로딩 단계의 목록에 넣는다. 코드로 만드는 머티리얼(`ShaderMaterial.new()` + 런타임 셰이더 교체)도 로딩 때 만든다.
3. 그래도 `_SURFACE`/`_DRAW`가 플레이 중 오르는 이펙트는 **숨겨둔 인스턴스를 씬에 미리 두거나**(03 문서 3.3), `shader_warmup.gd`의 `warm()`으로 로딩 화면 뒤에서 몇 프레임 보여 준다.
4. **렌더 기능을 플레이 중에 켜지 않는다**: MSAA 변경, 새 GI 종류(VoxelGI 등) 추가 같은 전환은 파이프라인을 다시 만든다 → 설정 메뉴·로딩 화면에서만. 품질 티어(`quality_tiers.gd`)도 플레이 중이 아니라 메뉴에서 적용.
5. **Shader Baker**(4.5+, 내보내기 프리셋 옵션): 내보낼 때 씬·리소스의 셰이더를 대상 드라이버 형식으로 미리 컴파일. **로딩 시간** 대책이며 사전 컴파일을 **보완**(대체 아님). 효과는 D3D12·Metal에서 가장 큼. `--headless` 내보내기에서는 **동작 안 함**(GPU 필요) → CI가 헤드리스 export면 베이크가 빠진 빌드가 나온다. 릴리스 빌드는 GPU 있는 머신에서 내보내거나, 빠졌음을 알고 측정한다.
6. **Compatibility 렌더러**: Ubershader 없음(OpenGL 한계). 레벨 로딩 때 모든 메시·이펙트를 카메라 앞에 **최소 1프레임** 그린다, 불투명 2D UI 뒤에서. `warm()`이 이 용도 — 파티클은 `emitting`을 켜야 컴파일된다(스크립트가 처리).

```gdscript
var warmup := preload("res://shader_warmup.gd").new()
add_child(warmup)                                    # 불투명 로딩 CanvasLayer가 이미 떠 있어야 한다
var cam := get_viewport().get_camera_3d()
var report: Dictionary = await warmup.warm(FX_SCENES, cam.global_position - cam.global_basis.z * 5.0)
# 플레이 구간: var a := warmup.snapshot() ... warmup.delta(a, warmup.snapshot()) 의 "draw"/"surface"가 0이어야 통과
```
⚠ `shader_warmup.gd`는 Godot에서 실행해 보지 않았다(gdparse 구문 검사만). 모니터가 누적값이라고 가정한다.

## 4.3 3D 물리 보간 (4.4+)

물리 60Hz인데 모니터가 144Hz일 때의 떨림을 고친다. 틱을 올리는 것보다 훨씬 싸다. HD-2D에서는 카메라가 캐릭터를 따라갈 때 **스프라이트가 덜덜 떨리는 증상**의 1순위 해법.

1. `physics/common/physics_interpolation` = true.
2. 움직임·게임 로직을 `_process`가 아니라 **`_physics_process`** 에서. `_process`에서 transform을 바꾸는 노드가 보간 대상이면 오히려 떨린다.
3. 순간이동·스폰·풀에서 꺼낼 때: **transform을 먼저 넣고** `reset_physics_interpolation()`. 안 하면 이전 위치에서 새 위치로 한 틱 동안 미끄러지는 줄무늬가 보인다. 오브젝트 풀(03 문서 3.1)을 쓰면 **꺼낼 때마다** 필요.
4. 검사: 물리 틱을 잠깐 **10 TPS**로 낮추면 보간이 빠진 노드가 뚝뚝 끊겨 바로 보인다(문서 권장). 끝나면 60으로 복구.
5. 카메라는 문서가 "직접 보간이 필요할 수 있는 예"로 든다. 패턴 ⚠: 카메라의 `physics_interpolation_mode`를 Off로 두고 `_process`에서 `target.get_global_transform_interpolated()`를 따라간다. Tween·AnimationPlayer로 `_process` 주기에 움직이는 노드(카메라 셰이크, UI 3D 장식)도 Off.
6. ⚠ `physics/common/physics_jitter_fix`는 보간 사용 시 0으로 두라는 안내를 기억하지만 이번에 확인하지 못했다.

효과 확인은 숫자가 아니라 눈이다: 같은 벤치 경로를 144Hz(또는 `--max-fps 144`)로 녹화해 전/후 비교. 프레임 ms는 거의 안 변해야 정상(4.5에서 SceneTree로 옮겨 더 싸짐).

## 4.4 Jolt Physics (4.4 선택 → 4.6 새 프로젝트 기본)

- 설정: Project Settings > Physics > 3D > Physics Engine = `Jolt Physics`(`physics/3d/physics_engine`). 4.6에서 **새로 만든** 프로젝트만 기본. 업그레이드한 프로젝트는 GodotPhysics 그대로 → `project.godot`에서 확인하고 추측하지 않는다.
- 전환은 "성능 변경 1건"으로 취급: 같은 벤치로 `TIME_PHYSICS_PROCESS`, `PHYSICS_3D_ACTIVE_OBJECTS`, `PHYSICS_3D_COLLISION_PAIRS`, p95를 전/후 비교. HD-2D RPG는 물리 부하가 작은 편이라 이득이 노이즈 안이면 굳이 바꾸지 않는다.
- 전환 시 **동작이 달라지는 것**(성능보다 이게 사고 난다):

| 차이 | 영향 | 대응 |
|---|---|---|
| `Area3D`가 `StaticBody3D`(및 FREEZE_MODE_STATIC으로 얼린 RigidBody3D)와의 겹침을 **기본으로 감지 안 함**(성능 때문) | 지형·벽을 감지하던 트리거·센서가 조용히 안 울림 | Physics > Jolt Physics 3D > Simulation > **Areas Detect Static Bodies** 켜기(비용↑), 또는 감지 대상을 AnimatableBody3D/CharacterBody3D로 |
| 얼린 kinematic RigidBody3D가 static/kinematic과의 접촉을 보고 안 함 | `body_entered` 누락 | … > Simulation > **Generate All Kinematic Contacts** |
| `intersect_ray()`·`RayCast3D`의 `face_index`가 기본 −1 | 면 인덱스로 지형 재질(발소리) 판별하던 코드 | **Enable Ray Cast Face Index** 켜기(메모리↑) 또는 다른 방식 |
| 조인트 일부 프로퍼티 미지원(PinJoint3D bias/damping/impulse_clamp, HingeJoint3D bias/softness/relaxation, SliderJoint3D 일부) | 물리 소품 튜닝값이 무시됨 | 전환 후 소품을 다시 튜닝 |
| 단일 바디 조인트에서 node_a/node_b 구분 무시(월드가 node_a) | 방향 의존 조인트 | 재확인 |
| 충돌 마진·Baumgarte 처리 방식 다름(위치만 보정) | 쌓기·끼임 느낌 | 플레이테스트 |
| SoftBody3D ↔ Area3D 상호작용 | 문서가 버전마다 다르다(4.6: 미지원, latest: 지원) | 해당 버전 문서 확인 ⚠ |

## 4.5 GPUParticles3D vs CPUParticles3D

| | GPUParticles3D | CPUParticles3D |
|---|---|---|
| 규모 | 최신 하드웨어에서 수십만 | 그만큼 못 그림 |
| 기능 | 커스텀 파티클 셰이더, 어트랙터·충돌 노드, 트레일, 서브이미터, 터뷸런스 | 제어 옵션 적음. 변환 시 다중 드로우 패스·터뷸런스·SDF 충돌·서브이미터·리본 트레일이 사라진다(서드파티 정리) |
| 하드웨어 | 오래된 기기에서 안 돌 수 있음 | 넓은 범위(구형·저가 모바일) |
| 신규 기능 | 계속 추가 | 4.2부터 GPU 쪽에 대응 기능이 있는 것만 받음(사실상 동결) |

결정 규칙:
- **Forward+/Mobile 데스크톱(이 플러그인의 기본 대상) → 전부 GPUParticles3D.** CPU로 바꾸는 "최적화"는 하지 않는다.
- **Compatibility·웹·저가 모바일** → 입자 수십 개짜리 단순 이펙트(먼지, 스파크)는 CPUParticles3D. 코드: `cpu.convert_from_particles(gpu_node)`(ParticleProcessMaterial이 있는 GPU 노드의 설정을 복사). 변환 후 위 표의 사라지는 기능을 쓰던 이펙트인지 눈으로 확인하고, 룩이 바뀌면 사용자에게 보여 준다.
- 판단이 애매하면 재지 않고 바꾸지 않는다: 같은 이펙트 20개를 동시에 터뜨리는 벤치로 GPU/CPU 버전 p95를 비교.
- 타격 이펙트처럼 자주 터지는 one-shot은 종류별 **풀**(03 문서 3.1): `restart()`로 재사용하고 `finished` 시그널 ⚠에서 반환. 꺼낼 때 4.3의 `reset_physics_interpolation()`. 첫 사용 끊김은 4.2.
- 항상 떠 있는 장식 입자(반딧불, 먼지)는 화면 밖에서도 도는지 `visibility_aabb`로 확인(02 문서 2.5), 먼 것은 Visibility Range로 끈다(02 문서 2.2).

## 4.6 MultiMesh·오클루전 — 02 문서 보충

- MultiMesh의 `use_colors`/`use_custom_data`도 `instance_count` **전에** 설정한다(`transform_format`과 같은 이유: 버퍼 형식이 바뀜) ⚠. 스프라이트 군중은 `set_instance_custom_data(i, Color(frame, …))` → 셰이더 `INSTANCE_CUSTOM`으로 프레임 선택.
- MultiMesh는 통째로 컬링되므로 AABB가 실제 분포를 덮는지 확인(`custom_aabb`). 버텍스 셰이더로 바람에 흔들면 원래 AABB 밖으로 나가 가장자리에서 통째로 사라질 수 있다 → `extra_cull_margin` 또는 `custom_aabb` 확대.
- 오클루전 컬링은 **HD-2D 야외(높은 고정 카메라)에서는 이득이 작다**: 가릴 벽이 거의 없고, 알파 스프라이트는 오클루더로 굽히지 않는다(가려지기만 한다). 실내·골목·성 내부에서만 굽고, 굽기 전후를 같은 벤치로 잰다. 이득이 노이즈 안이면 설정을 끈다(오클루전 버퍼 래스터화 자체가 CPU 비용).
- 확인: 뷰포트 디버그 드로우의 Occlusion Culling Buffer ⚠, `RENDER_TOTAL_OBJECTS_IN_FRAME`이 벽 뒤를 볼 때 줄어드는지.

## Source (전부 WebSearch 결과 요약으로 확인, 원문 미열람)
- 파이프라인 컴파일·Shader Baker·Compatibility 워밍업: https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html , https://github.com/godotengine/godot/pull/102125 , https://docs.godotengine.org/en/stable/tutorials/rendering/jitter_stutter.html
- 모니터 이름: https://docs.godotengine.org/en/4.6/classes/class_performance.html
- 물리 보간: https://docs.godotengine.org/en/4.4/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html , https://docs.godotengine.org/en/4.4/tutorials/physics/interpolation/using_physics_interpolation.html
- Jolt: https://docs.godotengine.org/en/4.6/tutorials/physics/using_jolt_physics.html
- 릴리스: https://godotengine.org/releases/4.5/ , https://godotengine.org/releases/4.6/ , https://godotengine.org/releases/4.7/ , https://godotengine.org/article/dev-snapshot-godot-4-6-dev-5/ , https://www.gdquest.com/library/godot_4_6_workflow_changes/ , https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html , https://devclass.com/2025/03/05/godot-4-4-released-open-source-game-engine-adds-jolt-physics-net-8-and-more/
- 파티클: https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html , https://docs.godotengine.org/en/stable/classes/class_cpuparticles3d.html , https://gamefromscratch.com/the-future-of-godot-particles/ , https://godotlab.org/en/tutorials/3d-particle-systems (서드파티)
