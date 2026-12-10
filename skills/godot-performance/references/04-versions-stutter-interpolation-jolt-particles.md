# 04. 버전별 변화(4.4~4.7), 셰이더 끊김 대책, 3D 물리 보간, Jolt, 파티클 선택

> 2026-12-10 추가. 4.2~4.6절의 API·설정 이름은 GitHub의 godot-docs `.rst`와 godot `doc/classes/*.xml`(master)을 읽어 대조했다. 4.1의 릴리스별 변화는 godotengine.org를 열 수 없어 WebSearch 요약 기반이다. 남은 ⚠는 [99](99-uncertainties.md). 실측 수치 없음(Godot 실행 안 함).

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

| `Performance.PIPELINE_COMPILATIONS_*` | 언제 (문서) | 판단 |
|---|---|---|
| `_CANVAS` | 2D 노드가 그려질 때. **2D는 사전 컴파일이 없다** | UI·2D 이펙트는 첫 등장 때 끊길 수 있음 → 로딩 화면에서 한 번 그린다 |
| `_MESH` | 3D 메시가 로드될 때 | 플레이 중 메시를 로드하면 끊김. 로딩 화면 뒤 또는 **스레드 로딩**(03 문서 3.3)으로 |
| `_SURFACE` | 3D 오브젝트가 씬 트리에 처음 추가될 때(렌더 전 서피스 캐시 구축) | 추가된 **첫 프레임만** 끊김. 로딩 화면 직후면 무해, 플레이 중 스폰이면 3번 |
| `_DRAW` | 사전 컴파일이 없어 그리는 순간 컴파일 | **4.4 이전과 같은 끊김.** 나오면 안 되는 값(문서: 버그 리포트 요청) |
| `_SPECIALIZATION` | 백그라운드 최적화 컴파일 | 끊김 아님. 한 프레임에 많으면 프레임률만 잠깐 낮아짐 |

   끊기는 순간 이 값들이 안 오르면 셰이더가 아니다 → 동기 `load()`·`instantiate()`(03 문서 3.3)를 본다. V-Sync/VRR 조정은 이런 큰 스톨에 효과 없다(문서).
2. **플레이 중 처음 로드·스폰되는 것을 없앤다**: 이펙트·적 씬은 로딩 단계에서 로드(`preload` 또는 `load_threaded_request`).
3. **숨겨둔 인스턴스**(문서의 권장 해법, Forward+/Mobile): 씬이 **한 번이라도 인스턴스화**되면 보이지 않거나 카메라 밖이어도 파이프라인이 사전 컴파일된다. 플레이 중 동적으로 생기는 이펙트는 숨긴 복사본(`visible = false`)을 항상 존재하는 노드(플레이어 등)에 붙여 둔다. 복사본의 스크립트는 꺼 둔다(소리·로직이 돌지 않게).
4. **사전 컴파일이 못 잡는 것**(문서):
   - 렌더 기능은 "처음 만났을 때"부터 추적된다. **플레이 중 기능을 바꾸면 즉시 끊김** → MSAA 등은 설정 메뉴·로딩에서만. 품질 티어(`quality_tiers.gd`)도 플레이 중 적용 금지.
   - **뷰포트마다 MSAA 수준이 다르면 끊김**(한 번에 한 수준만 추적). HD-2D의 SubViewport(godot-hd2d 06)와 메인 뷰포트의 `msaa_3d`를 맞춘다.
   - VoxelGI·ReflectionProbe는 노드가 씬에 놓일 때 감지된다 → 쓰는 게임이면 대부분의 에셋을 로드하기 **전에** 그 노드가 든 단순한 씬을 한 번 렌더(화면 밖이어도 됨).
   - `material_override` 같은 노드 쪽 수정자는 메시 로드 단계에서 컴파일하지 못한다 → 피격 플래시용 override 머티리얼을 쓰는 액터는 3번의 숨긴 인스턴스에 **override가 걸린 상태로** 넣는다.
5. **Shader Baker**(4.5+): Export 대화상자의 프리셋별 **Shader Baker > Enabled**. 첫 실행 **로딩 시간** 대책이며 끊김을 고치지는 않는다(중간 형식까지만 굽고 사전 컴파일을 대체하지 않음). 효과는 초기 컴파일이 느린 **D3D12·Metal**에서 가장 큼. 구울 수 있는 드라이버는 호스트 OS에 달림(Windows: Vulkan+D3D12, macOS: Vulkan+Metal, Linux·Android: Vulkan만). **미지원: Compatibility, 웹, `--headless` 내보내기**(GPU 접근 불가) → CI가 헤드리스 export면 베이크 없는 빌드가 나온다. 내보내기 시간이 늘고 PCK가 몇 MB 커진다.
6. **Compatibility 렌더러**: 사전 컴파일 없음 → 문서의 "레거시 방식": 레벨 로딩 중 머티리얼·셰이더·파티클을 **뷰 프러스텀 안에 최소 1프레임** 표시(불투명 로딩 UI 뒤). `shader_warmup.gd`의 `warm()`이 이 용도 — 파티클은 `emitting`을 켠다.

```gdscript
var warmup := preload("res://shader_warmup.gd").new()
add_child(warmup)                                    # 불투명 로딩 CanvasLayer가 이미 떠 있어야 한다
var cam := get_viewport().get_camera_3d()
var report: Dictionary = await warmup.warm(FX_SCENES, cam.global_position - cam.global_basis.z * 5.0)
# 플레이 구간: var a := warmup.snapshot() ... warmup.delta(a, warmup.snapshot()) 의 "draw"/"surface"가 0이어야 통과
```
Forward+/Mobile에서는 3번(숨긴 인스턴스)만으로 충분하고 `warm()`은 측정·Compatibility용이다. ⚠ `shader_warmup.gd`는 Godot에서 실행해 보지 않았다(gdparse 구문 검사만). 모니터가 누적값이라고 가정한다(Performance.xml은 집계 구간을 명시하지 않음).

## 4.3 3D 물리 보간 (4.4+)

물리 60Hz인데 모니터가 144Hz일 때의 떨림을 고친다. 틱을 올리는 것보다 훨씬 싸다. HD-2D에서는 카메라가 캐릭터를 따라갈 때 **스프라이트가 덜덜 떨리는 증상**의 1순위 해법.

1. `physics/common/physics_interpolation` = true.
2. 움직임·게임 로직을 `_process`가 아니라 **`_physics_process`** 에서. `_process`에서 transform을 바꾸는 노드가 보간 대상이면 오히려 떨린다.
3. 순간이동·스폰·풀에서 꺼낼 때: **transform을 먼저 넣고** `reset_physics_interpolation()`. 안 하면 이전 위치에서 새 위치로 한 틱 동안 미끄러지는 줄무늬가 보인다. 오브젝트 풀(03 문서 3.1)을 쓰면 **꺼낼 때마다** 필요.
4. 검사: 물리 틱을 잠깐 **10 TPS**로 낮추면 보간이 빠진 노드가 뚝뚝 끊겨 바로 보인다(문서 권장). 끝나면 60으로 복구.
5. **카메라는 수동 보간이 권장**(문서): `set_physics_interpolation_mode(Node.PHYSICS_INTERPOLATION_MODE_OFF)`(인스펙터에서도 가능)로 끄고, `_process`에서 `target.get_global_transform_interpolated()`를 따라간다. 이 함수는 카메라 같은 특수한 경우에 **한두 번만** 쓴다(문서). `_process` 주기로 움직이는 다른 노드(카메라 셰이크 등)도 Off ⚠(추론).
6. MultiMesh는 인스턴스별: 순간이동 시 `MultiMesh.reset_instance_physics_interpolation(i)`, 일괄 갱신은 `set_buffer_interpolated`, 품질은 `physics_interpolation_quality`(Fast는 뒤틀림 가능).

효과 확인은 숫자가 아니라 눈이다: 같은 벤치 경로를 144Hz(또는 `--max-fps 144`)로 녹화해 전/후 비교. 프레임 ms는 거의 안 변해야 정상(4.5에서 SceneTree로 옮겨 더 싸짐).

## 4.4 Jolt Physics (4.4 선택 → 4.6 새 프로젝트 기본)

- 설정: Project Settings > Physics > 3D > Physics Engine = `Jolt Physics`(`physics/3d/physics_engine`). 4.6에서 **새로 만든** 프로젝트만 기본. 업그레이드한 프로젝트는 GodotPhysics 그대로 → `project.godot`에서 확인하고 추측하지 않는다.
- 전환은 "성능 변경 1건"으로 취급: 같은 벤치로 `TIME_PHYSICS_PROCESS`, `PHYSICS_3D_ACTIVE_OBJECTS`, `PHYSICS_3D_COLLISION_PAIRS`, p95를 전/후 비교. HD-2D RPG는 물리 부하가 작은 편이라 이득이 노이즈 안이면 굳이 바꾸지 않는다.
- 전환 시 **동작이 달라지는 것**(성능보다 이게 사고 난다):

| 차이 | 영향 | 대응 |
|---|---|---|
| `Area3D`가 `StaticBody3D`(및 FREEZE_MODE_STATIC으로 얼린 RigidBody3D)와의 겹침을 **기본으로 감지 안 함**(성능 때문) | 지형·벽을 감지하던 트리거·센서가 조용히 안 울림 | Physics > Jolt Physics 3D > Simulation > **Areas Detect Static Bodies** 켜기(비용↑), 또는 감지 대상을 AnimatableBody3D/CharacterBody3D로 |
| 얼린 kinematic RigidBody3D가 static/kinematic과의 접촉을 보고 안 함 | `body_entered` 누락 | … > Simulation > **Generate All Kinematic Contacts** |
| `intersect_ray()`·`RayCast3D`의 `face_index`가 기본 −1 | 면 인덱스로 지형 재질(발소리) 판별하던 코드 | Physics > Jolt Physics 3D > Queries > **Enable Ray Cast Face Index**(ConcavePolygonShape3D 메모리 약 +25%) 또는 다른 방식 |
| 조인트의 소프트 리밋류 프로퍼티 다수 미지원(Pin/Hinge/Slider/ConeTwist/Generic6DOF), 기본값이 아니면 경고 | 물리 소품 튜닝값이 무시됨 | 경고 확인 후 다시 튜닝 |
| 단일 바디 조인트: 지정한 바디가 항상 node_b, 월드가 node_a | 방향 의존 조인트 | "World Node" 설정으로 예전 동작 복원 |
| 충돌 마진·Baumgarte 처리 방식 다름(위치만 보정) | 쌓기·끼임 느낌 | 플레이테스트 |
| SoftBody3D가 Area3D의 `body_entered` 등을 **발생시킨다**(GodotPhysics는 안 함). master 문서 기준, 4.6 문서는 "미지원"이라 버전 확인 | 트리거가 천·깃발에 반응 | 마스크로 제외하거나 핸들러에서 걸러 냄 |
| `WorldBoundaryShape3D`의 유효 평면 크기가 훨씬 작다 | 큰 맵의 바닥·낙사 판정 | "World Boundary Shape Size" 설정 |
| 접촉 임펄스가 사전 추정값 | 충격량 기반 데미지 | 두 바디가 다른 것과 닿아 있으면 부정확 |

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
- 타격 이펙트처럼 자주 터지는 one-shot은 종류별 **풀**(03 문서 3.1): `finished` 시그널(one_shot 이미터만 발생)에서 반환하고 `restart()`로 재사용. GPU 계산이라 `finished` 직후 잠깐은 `emitting = true`가 안 먹을 수 있다(문서) → 풀 크기에 여유를 둔다. `amount`를 바꾸면 재시작되므로 티어 조절은 `amount_ratio`(문서 확인). 꺼낼 때 4.3의 `reset_physics_interpolation()`. 첫 사용 끊김은 4.2.
- 항상 떠 있는 장식 입자(반딧불, 먼지)는 화면 밖에서도 도는지 `visibility_aabb`로 확인(02 문서 2.5), 먼 것은 Visibility Range로 끈다(02 문서 2.2).

## 4.6 MultiMesh·오클루전 — 02 문서 보충

- MultiMesh의 `use_colors`/`use_custom_data`는 `instance_count`가 0일 때만 바꿀 수 있다(문서: 이후에 형식·플래그를 설정해도 효과 없음). 스프라이트 군중은 `set_instance_custom_data(i, Color(frame, …))` → 셰이더 `INSTANCE_CUSTOM`으로 프레임 선택.
- MultiMesh는 통째로 컬링되므로 AABB가 실제 분포를 덮는지 확인(`custom_aabb` — 수동 지정하면 런타임 AABB 재계산 비용도 없어진다, 문서). 버텍스 셰이더로 바람에 흔들면 원래 AABB 밖으로 나가 가장자리에서 통째로 사라질 수 있다 → `extra_cull_margin` 또는 `custom_aabb` 확대.
- 오클루전 컬링은 **HD-2D 야외(높은 고정 카메라)에서는 이득이 작다**: 가릴 벽이 거의 없고, 알파 스프라이트는 오클루더로 굽히지 않는다(가려지기만 한다). 실내·골목·성 내부에서만 굽고, 굽기 전후를 같은 벤치로 잰다. 이득이 노이즈 안이면 설정을 끈다(오클루전 버퍼 래스터화 자체가 CPU 비용).
- 확인: 뷰포트 디버그 드로우의 Occlusion Culling Buffer ⚠, `RENDER_TOTAL_OBJECTS_IN_FRAME`이 벽 뒤를 볼 때 줄어드는지.

## Source
직접 읽음(GitHub, master):
- https://github.com/godotengine/godot-docs/blob/master/tutorials/performance/pipeline_compilations.rst
- https://github.com/godotengine/godot-docs/blob/master/tutorials/physics/using_jolt_physics.rst
- https://github.com/godotengine/godot-docs/blob/master/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.rst , …/advanced_physics_interpolation.rst
- https://github.com/godotengine/godot/blob/master/doc/classes/Performance.xml , GPUParticles3D.xml , MultiMesh.xml

WebSearch 요약으로만 확인(원문 미열람):
- 파이프라인 컴파일·Shader Baker·Compatibility 워밍업: https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html , https://github.com/godotengine/godot/pull/102125 , https://docs.godotengine.org/en/stable/tutorials/rendering/jitter_stutter.html
- 모니터 이름: https://docs.godotengine.org/en/4.6/classes/class_performance.html
- 물리 보간: https://docs.godotengine.org/en/4.4/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html , https://docs.godotengine.org/en/4.4/tutorials/physics/interpolation/using_physics_interpolation.html
- Jolt: https://docs.godotengine.org/en/4.6/tutorials/physics/using_jolt_physics.html
- 릴리스: https://godotengine.org/releases/4.5/ , https://godotengine.org/releases/4.6/ , https://godotengine.org/releases/4.7/ , https://godotengine.org/article/dev-snapshot-godot-4-6-dev-5/ , https://www.gdquest.com/library/godot_4_6_workflow_changes/ , https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.6.html , https://devclass.com/2025/03/05/godot-4-4-released-open-source-game-engine-adds-jolt-physics-net-8-and-more/
- 파티클: https://docs.godotengine.org/en/stable/tutorials/3d/particles/index.html , https://docs.godotengine.org/en/stable/classes/class_cpuparticles3d.html , https://gamefromscratch.com/the-future-of-godot-particles/ , https://godotlab.org/en/tutorials/3d-particle-systems (서드파티)
