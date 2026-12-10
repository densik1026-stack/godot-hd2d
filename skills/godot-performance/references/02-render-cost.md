# 02. 렌더 비용 — 제출(draw call), 조명·포스트, 파티클

확인 출처(2026-12-08): [Optimizing 3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html), [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html), [MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html), [Visibility ranges](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html), [Occlusion culling](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html), [Lights and shadows](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html), [Environment](https://docs.godotengine.org/en/stable/classes/class_environment.html), [GPUParticles3D](https://docs.godotengine.org/en/stable/classes/class_gpuparticles3d.html), [ProjectSettings](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html)

## 2.1 Draw call (CPU 렌더 제출)이 병목일 때 — 효과 큰 순서
1. **머티리얼·메시 공유**: 같은 `mesh` + 같은 `material`인 MeshInstance3D는 **Forward+에서 자동 인스턴싱**(문서). 우리 측정에서 200개 박스가 289콜 → 공유만으로 90콜(01 문서 1.5). 머티리얼이 다르면 호출이 늘고, 텍스처가 다르면 **아틀라스**로 합친다. 코드로 `StandardMaterial3D.new()`를 인스턴스마다 만들고 있지 않은지 먼저 본다.
2. **자동 인스턴싱 조건**: 불투명 또는 알파 테스트(Alpha Scissor/Alpha Hash)만 된다. **알파 블렌드와 Opaque Pre-Pass는 인스턴싱 안 됨**(문서). godot-hd2d가 소품에 쓰는 Alpha Cut = Opaque Pre-Pass는 인스턴싱 대상이 아니다.
   - ⚠ 후보: 픽셀아트는 알파가 0/1이라 **Alpha Scissor**로 바꿔도 모양이 같을 가능성이 높고 그림자도 드리운다. 단 가장자리·그림자 모양이 바뀔 수 있으니 **전/후 스크린샷을 비교해 사용자에게 확인**받고 적용한다(실행해 보지 않음).
3. **MultiMeshInstance3D**: 같은 메시 수백~수천 개(풀, 돌, 나무, 군중). 순서: `transform_format = MultiMesh.TRANSFORM_3D`를 **먼저** → `mesh` → `instance_count` → `set_instance_transform(i, xf)`. 최대치를 할당해 두고 `visible_instance_count`로 조절. **인스턴스별 컬링이 없다**(전부 그려지거나 전부 안 그려짐) → 맵 구역별로 MultiMesh를 쪼갠다. 4.7 문서 페이지가 아직 최신 갱신 전이라는 표시가 있으니 이름은 클래스 문서와 대조한다.
4. **정적 메시 병합**: 정적 소품은 미리(에디터/임포트 시) 합친다. 런타임 병합은 비싸다. 합치면 개별 컬링이 안 되니 먼 곳·저폴리에만 이득(문서).
5. **GridMap**은 청크 단위로 합쳐 그리지만 한 맵이 거대하면 컬링이 거칠다. 구역을 나눠 로딩한다 ⚠(일반 지식, 미측정).
6. **투명도 최소화**: 투명 오브젝트는 정렬·인스턴싱이 안 되고 뒤→앞으로 그려 필레이트를 먹는다. 라이트 카드·안개 카드·갓레이 쿼드가 많이 겹치면 GPU 쪽 병목이다. 부분 투명이면 그 부분만 별도 서피스/머티리얼로 분리(문서).

## 2.2 보이지 않는 것을 안 그리기
| 수단 | 설정 | 메모 |
|---|---|---|
| 프러스텀 컬링 | 자동 | 카메라 FOV를 줄이면(HD-2D 낮은 FOV) 보이는 양도 줄어든다 |
| **Visibility Range(HLOD)** | GeometryInstance3D의 `visibility_range_begin/end`, `_begin_margin/_end_margin`, `visibility_range_fade_mode`(Disabled/Self/Dependencies) | **Fade Mode Disabled가 가장 싸다**. Self는 투명 렌더링을 강제해 비용↑. 먼 곳 파티클·소품·장식을 끄는 데 쓴다. 자식의 Visibility Parent로 묶으면 계층 LOD |
| 자동 메시 LOD | 임포트 시 자동 생성. 전환 임계값은 `rendering/mesh_lod/lod_change/threshold_pixels`(프로젝트), `Viewport.mesh_lod_threshold`(런타임), 노드별 `GeometryInstance3D.lod_bias` | 높이면 LOD가 일찍 낮아진다 → 낮은 티어에서 사용 |
| **오클루전 컬링** | Project Settings `rendering/occlusion_culling/use_occlusion_culling` 켜기 → 씬에 `OccluderInstance3D` → 에디터 **Bake Occluders**(불투명 MeshInstance3D만 구움). MultiMesh/CSG는 `QuadOccluder3D`/`BoxOccluder3D` 등으로 수동 | 실내·방이 많은 맵에 효과. Occluder를 **움직이지 않는다**(BVH 재구축). 가려진 대상의 `extra_cull_margin`은 0 근처로 |
| **VisibleOnScreenNotifier3D / VisibleOnScreenEnabler3D** | `screen_exited`/`screen_entered`, `is_on_screen()`; Enabler는 `enable_mode`, `enable_node_path`로 대상 `process_mode`를 자동 전환 | 화면 밖 NPC의 AI·스키닝 애니메이션·파티클을 멈춘다(문서가 스키닝 비용 절감에 권장) |
| Light/Decal `distance_fade_*` | `distance_fade_enabled/begin/shadow/length` | 먼 라이트와 그 그림자를 끈다 |

## 2.3 조명·포스트 (Forward+ 기준, GPU)
**원칙**: 비용은 해상도·화면에 닿는 라이트 수에 비례한다. 기능마다 **끄고/켜고 A/B**(perf_probe 같은 벤치 경로로 ms 차이) → 차이가 작으면 룩을 그대로 둔다. 절대 비용 순위는 문서에 없고 GPU마다 달라서 **직접 잰 값만** 쓴다.

| 항목 | 줄이는 법 (문서 확인된 것) | 룩 영향 |
|---|---|---|
| 그림자 캐스팅 라이트 수 | 작은 `OmniLight3D`/`SpotLight3D`는 `shadow_enabled = false`(문서: 잃는 게 적다). Omni는 큐브맵이라 방향광보다 비싸다 ⚠(일반 지식) | 횃불·장식등은 대개 티 안 남. 주인공 키라이트는 유지 |
| DirectionalLight3D PSSM | `directional_shadow_max_distance`를 **장면에 맞게 줄이기**(문서: 줄이면 품질·성능 둘 다 이득), 스플릿 4→2(`directional_shadow_mode`), `directional_shadow_blend_splits` 끄기(문서: 비용↑). 한 방향광 그림자는 최대 5번(분할4+본 패스) 오브젝트를 다시 그린다 | HD-2D의 블록형 그림자(Split 1=0)를 쓰는 경우 룩이 달라질 수 있으니 전후 비교 |
| 그림자 아틀라스/필터 | `rendering/lights_and_shadows/positional_shadow/atlas_size`(기본 4096, 저사양 2048), `directional_shadow/size`(기본 4096), `…/soft_shadow_filter_quality`(기본 2=Soft Low) | 블러 경계가 거칠어질 수 있음 |
| 정적 라이트 베이크 | `light_bake_mode = Static` + LightmapGI. 방향광은 Dynamic, 나머지 Omni/Spot은 Static이 흔한 균형(문서) | 베이크 후 그림자는 정적 |
| SSAO / SSIL | `ssao_enabled`/`ssil_enabled`. 프로젝트 `rendering/environment/ssao/quality`·`ssao/half_size`·`ssil/quality`·`ssil/half_size`(half_size 기본 true). 런타임 `RenderingServer.environment_set_ssao_quality(quality, half_size, adaptive_target, blur_passes, fadeout_from, fadeout_to)`, 품질 상수 `ENV_SSAO_QUALITY_VERY_LOW..ULTRA`(0~4) | SSAO는 HD-2D 접지감의 핵심. 먼저 quality/half_size를 낮추고 끄는 건 마지막 |
| SDFGI | 문서: GPU 부담이 커 저사양 부적합. `sdfgi_cascades`를 1~4로(작은 맵), `rendering/global_illumination/gi/use_half_resolution`=true(기본 false), 레이 수 `ENV_SDFGI_RAY_COUNT_*` | 가장 먼저 티어에서 끄는 후보. 끄면 간접광이 사라지므로 Ambient/라이트 카드로 보정(godot-hd2d 09·10) |
| SSR | `ssr_max_steps` 낮추기(문서: 높을수록 느림), `rendering/environment/screen_space_reflection/half_size` | 물·바닥 반사 쓸 때만 켠다 |
| 볼류메트릭 포그 | `volumetric_fog_enabled`, `rendering/environment/volumetric_fog/volume_size`·`volume_depth`(기본 64), `use_filter`; 문서: `volumetric_fog_ambient_inject`>0은 약간의 비용 | 갓레이 대용 카드·파티클(godot-hd2d 11.2)로 대체 가능 |
| Glow | `glow_enabled`. 비용은 보통 작은 편 ⚠(미측정) | HD-2D 룩의 핵심, 끄지 않고 마지막에 |
| 해상도 스케일 | `Viewport.scaling_3d_mode`(0 Bilinear, 1 FSR, 2 FSR2, 5 Nearest — Nearest는 **4.7 신기능**, 4.4~4.6에서는 쓰지 않는다 → 04 문서 4.1), `scaling_3d_scale`, `rendering/scaling_3d/scale` | 3D만 줄고 UI는 그대로. 픽셀 룩이면 Nearest 모드를 검토 ⚠(미측정) |
| MSAA | `Viewport.msaa_3d`(0 끔, 1=2x, 2=4x) | Forward+/Mobile. 픽셀 스프라이트엔 영향 적음 |

라이트 상한(문서): Forward+ 클러스터 요소 기본 512(`rendering/limits/cluster_builder/max_clustered_elements`), 방향광 최대 8, 그림자 방향광이 늘면 아틀라스 해상도가 쪼개진다. Compatibility는 메시당 Omni 8+Spot 8.

## 2.4 필레이트 vs 지오메트리 구분 (HD-2D 특수 사정)
- 큰 반투명 쿼드(카드·안개·갓레이·그림자 프록시) 겹침은 **오버드로**다. 해상도를 줄이면 ms가 크게 줄 때 의심한다. 카드 크기를 줄이고 겹침을 줄인다.
- 스프라이트 많은 장면은 Sprite3D 하나가 draw call 하나다(알파 블렌드면 정렬·인스턴싱 불가). 군중·풀은 MultiMesh + 커스텀 셰이더(바람, 프레임)로.
- 정수 배율 픽셀 룩(godot-hd2d 06 SubViewport)은 SubViewport 크기를 줄여 렌더 비용 자체가 줄지만, 룩이 달라지므로 별개 결정이다.

## 2.5 파티클
| 설정 | 효과 | 주의 |
|---|---|---|
| `amount` / `amount_ratio` | 입자 수. `amount_ratio`는 런타임에 안전하게 줄일 수 있다(티어에 사용) | `amount`를 바꾸면 시스템이 재시작된다(GPUParticles3D.xml 확인) |
| `lifetime` | 수명이 짧으면 동시 입자 수↓ | |
| `visibility_aabb` | 이 박스가 화면에 보일 때만 활성(`extra_cull_margin` 가산). **충돌·어트랙터도 이 영역 안에서만 작동**. 너무 크면 항상 켜짐, 너무 작으면 사라짐 | 기본 (-4,-4,-4,8,8,8). 에디터 Generate AABB로 맞춘다 |
| `fixed_fps` | 기본 30. 시뮬레이션이 아니라 표시 프레임이 고정(문서). 낮추면 GPU 비용↓ | `interpolate`(기본 true)가 부드럽게 보정 |
| 충돌(GPUParticlesCollision3D) | SDF/Heightfield/Box/Sphere 순으로 비싸다 ⚠(일반 지식, 미측정) | 꼭 필요한 곳(물·바닥)에만, 큰 SDF는 베이크 해상도 주의 |
| `trail_enabled`, `draw_order`(Depth Sort) | 트레일·깊이 정렬은 추가 비용 | 필요 없으면 Index/Lifetime |
| CPUParticles3D | Compatibility·웹·저가 모바일의 입자 수십 개짜리 이펙트용. Forward+ 데스크톱에서는 바꾸지 않는다 → 04 문서 4.5 | 트레일·서브이미터·터뷸런스·SDF 충돌이 없다 |

## 2.6 Compatibility 렌더러
SSIL/SDFGI/볼류메트릭 포그/카메라 DOF/Decal/SSR/FXAA·TAA가 없다(godot-hd2d 11.1). 이 기능들을 끄는 비용 절감은 이미 자동이고, 메시당 라이트 상한(Omni 8+Spot 8)과 그림자 라이트 수가 병목이 되기 쉽다. 쉐이더 컴파일 사전 워밍(문서: 로딩 중 한 프레임 이상 화면에 표시)이 특히 중요하다. 대체 기법 상세는 `../../godot-hd2d/references/11-compatibility-renderer.md`.
