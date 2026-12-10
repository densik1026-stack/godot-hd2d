# 15. Sprite3D 투명 정렬과 Godot 4.4~4.6 렌더링 변경

➕ 영상 출처 없음. Godot 문서 원본(godot 저장소 doc/classes/*.xml의 4.4 / 4.5 / 4.6 / master 브랜치, godot-docs 저장소 rst, 2026-12-10 확인)을 버전별로 비교해 썼다. 실행 검증은 하지 않았다.

## 15.1 Sprite3D가 어느 패스에서 그려지는가 — 먼저 이것부터 고친다
Sprite3D 기본값은 `transparent = true`, `alpha_cut = Disabled`다. 즉 **기본 Sprite3D는 투명 물체**다. 투명 물체는
- 불투명 물체가 다 그려진 뒤에, **노드 원점의 카메라 거리** 순으로(먼 것부터) 그려진다. 픽셀 단위가 아니다.
- 깊이를 쓰지 않는다. 그래서 DOF·틸트시프트·깊이 거품·SSAO가 스프라이트를 **그 뒤에 있는 바닥의 깊이**로 취급한다.
- 화면 텍스처(`hint_screen_texture`)에 없다. 물 굴절, 전체 화면 쿼드 후처리에서 빠진다.

| 증상 | 원인 |
|---|---|
| 나무 뒤로 간 캐릭터가 나무 앞에 그려진다 / 두 스프라이트가 엇갈릴 때 깜빡인다 | 원점 거리로만 정렬. 큰 스프라이트끼리 겹치면 순서가 틀린다 |
| 초점이 맞아야 할 캐릭터가 배경처럼 흐리다 | 깊이를 안 써서 DOF가 뒤쪽 깊이로 블러한다 |
| 물속 캐릭터가 굴절에서 사라진다, 둘레에 거품이 없다 (13 문서) | 화면·깊이 텍스처에 없다 |
| 틸트시프트/외곽선 쿼드를 켜면 스프라이트나 파티클이 사라지거나 효과를 안 받는다 | 쿼드는 불투명 패스 뒤의 화면 복사본을 그린다 |

**해결: 픽셀아트 스프라이트는 전부 `alpha_cut = Discard`** (`ALPHA_CUT_DISCARD`). 픽셀아트는 반투명 픽셀이 없으므로 잃는 것이 없다. 불투명 패스로 가서 깊이를 쓰고, 정렬 문제가 사라지고, 그림자도 드리운다.
- 스프라이트 가장자리에 부드러운 반투명 픽셀(그림자 번짐, 안티에일리어싱된 외곽)이 있을 때만 **Opaque Pre-Pass**를 쓴다. 느리고, 반투명 부분은 여전히 투명 정렬을 탄다.
- SKILL.md와 02 문서가 소품에 Opaque Pre-Pass를 쓰는 것은 영상(V1) 그대로다. 그림자는 Discard에서도 드리워지므로, 새로 만들 때는 **Discard를 기본**으로 한다.
- `texture_filter`는 Nearest. Linear면 잘린 가장자리에 어두운 테두리가 생긴다.
- MSAA는 알파로 잘린 가장자리를 부드럽게 하지 않는다. 픽셀아트는 그대로 두는 것이 맞다. `alpha_antialiasing_mode`는 켜지 않는다.

## 15.2 반투명이 꼭 필요한 것들의 순서 정하기
유령, 그림자 블롭, VFX, 물, 라이트 카드, 빛줄기는 투명 패스에 남는다. 이들끼리의 순서는 아래 도구로 정한다.

| 도구 | 어디에 | 동작 | 쓸 때 |
|---|---|---|---|
| `sorting_offset` (VisualInstance3D) | 노드마다 | 정렬용 깊이를 m 단위로 보정. **값이 클수록 위에 그려진다.** 주변 물체와의 거리보다 큰 값을 줘야 확실하다 | 물(-5), 발밑 그림자 블롭(-1), 캐릭터에 붙은 이펙트(+1) |
| `render_priority` (Material) | 머티리얼마다 | 높은 값이 항상 낮은 값 위에. 거리와 무관한 강제 층 | 라이트 카드(+1), 화면을 덮는 날씨 파티클(+2), 후처리 쿼드(최대값) |
| `draw_order` = View Depth (GPUParticles3D) | 파티클 | 한 시스템 안의 입자끼리 뒤에서 앞으로 | 연기처럼 겹치는 Mix 블렌딩 입자. Add 블렌딩은 순서가 상관없으니 필요 없다 |
| `sorting_use_aabb_center` | 노드마다 | 끄면 AABB 중심 대신 노드 위치로 정렬 | 파티클의 순서를 노드 위치로 직접 잡고 싶을 때 |

규칙과 함정:
- **Sprite3D의 `render_priority`는 `alpha_cut = Disabled`일 때만 동작한다**(클래스 문서 명시). Discard로 바꾼 스프라이트에는 의미가 없고, 필요도 없다.
- `render_priority`와 `sorting_offset`은 **투명 물체끼리만** 순서를 바꾼다. 투명 물체를 불투명 물체 앞으로 끌어낼 수는 없다. 벽 뒤 캐릭터를 보이게 하려면 09 문서 9.5의 가림 마스크나 15.3의 스텐실을 쓴다.
- 벽이나 나무를 서서히 투명하게 할 때는 알파 대신 **디더**를 쓴다: StandardMaterial3D → Distance Fade → **Pixel Dither** 또는 Object Dither, 셰이더라면 `ALPHA_HASH_SCALE`/Alpha Hash. 불투명 패스에 남으므로 정렬 문제와 그림자 문제가 없다. 픽셀아트와도 어울린다.
- 메시의 일부만 투명하면 그 부분만 별도 머티리얼(서피스)로 나눈다. 전체를 투명으로 두면 메시 전체가 그림자를 못 드리우고 정렬을 탄다.
- Add 블렌딩 이펙트(빛줄기, 불꽃)는 `no_depth_test`를 켜지 않는다. 켜면 벽을 뚫고 보인다.
- Godot에는 순서 무관 투명(OIT)이 없다. 위 도구로 안 풀리면 구도를 바꾸는 것이 답이다(반투명 두 장이 서로를 관통하지 않게).

**전체 화면 쿼드 후처리(틸트시프트 7.2, 픽셀화 외곽선 06 문서)와 투명 물체**
- 쿼드 셰이더가 읽는 화면에는 불투명 물체만 있다. 쿼드가 그 복사본으로 화면을 덮으면 먼저 그려진 투명 물체(파티클, 물, 기본 Sprite3D)가 지워지거나 효과를 받지 못한다.
- 고치는 순서: ① 스프라이트를 Discard로(15.1) ② 남은 투명 이펙트는 쿼드보다 **위**에 그려지게 `render_priority`를 쿼드보다 높인다(효과는 안 받지만 사라지지 않는다) ③ 투명 물체까지 포함해 후처리해야 하면 **Compositor 효과**(15.5)나 SubViewport(06 문서 6.1) + CanvasLayer 셰이더로 옮긴다.

## 15.3 스텐실 (Godot 4.5+, 실험 기능)
- 4.5부터 BaseMaterial3D에 `stencil_mode`(Disabled / **Outline** / **X-Ray** / Custom), `stencil_flags`, `stencil_compare`, `stencil_reference`, `stencil_color`, `stencil_outline_thickness`가 있다. 4.4에는 없다. 문서에 "실험적, 이후 렌더링 변경에 영향받을 수 있음"이라고 표시돼 있다.
- 쓸 곳: 벽 뒤에 가린 캐릭터 실루엣(X-Ray), 선택한 오브젝트 외곽선(Outline). Outline과 X-Ray는 next pass 머티리얼을 자동으로 만든다.
- ⚠ Sprite3D는 내부 머티리얼을 노출하지 않는다. 스텐실을 쓰려면 QuadMesh + StandardMaterial3D(Albedo = 스프라이트 시트, Billboard Fixed Y, Alpha Scissor)로 캐릭터를 다시 짜야 한다. 이 조합을 실행으로 확인하지 못했다. 2D 스프라이트 외곽선은 **pixel-outline** 스킬이 우선이다.

## 15.4 버전별로 달라진 것 — 이 스킬의 옛 수치를 쓸 때 보정
이 스킬의 영상 기반 수치는 Godot 4.0~4.3 화면에서 옮긴 것이 많다. 프로젝트 버전이 높으면 아래를 먼저 적용한다.

| 버전 | 바뀐 것 | 이 스킬에서 할 일 |
|---|---|---|
| 4.3 | 깊이 버퍼가 reverse-Z(가까운 쪽 1.0) | 옛 깊이 셰이더는 고친다. 식은 13 문서의 `scene_depth()` |
| 4.4 | Tonemap에 **AgX** 추가(`TONE_MAPPER_AGX`). 파라미터는 없다(White가 16.29로 고정) | 15.4 아래 "톤매퍼 고르기" |
| 4.4 | 3D 물리 보간, 파티클 `restart(keep_seed)` | 05 문서 5.1 |
| 4.5 | 스텐실(`stencil_*`), `depth_test` Inverted | 15.3 |
| 4.5까지 | SSAO는 Forward+ 전용 | Compatibility + 4.5 이하면 11 문서의 SSAO ✅는 틀리다. AO를 텍스처에 굽는다 |
| 4.6 | **Glow 기본값 변경**: Blend Mode Softlight → **Screen**, Intensity 0.8 → **0.3**, Levels 3·5 켜짐 → 2(0.8)·3(0.4)·4(0.1) | 아래 "Glow 보정" |
| 4.6 | AgX에 `tonemap_agx_contrast`(1.25), `tonemap_agx_white`(16.29) 추가 | 대비를 Adjustments가 아니라 여기서 올린다 |
| 4.6 | SSR 재작성, `ssr_depth_tolerance` 0.2 → 0.5 | 03 문서 3.7의 SSR 값(Depth Tolerance 0.2)은 옛 기본값이다. 새 프로젝트는 기본값에서 시작한다 |
| 4.6 | 볼류메트릭 포그가 더 밝게 섞임 | 14 문서 14.3. Density를 낮춘다 |
| 4.6 | Compatibility에 간이 SSAO(Radius, Intensity만) | 11 문서 11.1 |
| 4.6 | Mobile 렌더러 Glow 재작성(모양이 달라짐) | Mobile에서는 Glow를 화면 보며 다시 맞춘다 |
| 4.6 | 새 프로젝트 기본: Windows는 Direct3D 12, 3D 물리는 Jolt | 렌더링 버그를 의심할 때 `rendering/rendering_device/driver.windows`를 vulkan으로 바꿔 비교한다 |

**Glow 보정 (4.6+)**
- 03 문서 3.2의 레시피(Additive, Bloom 0.04, Intensity 0.8)는 4.1 기본값 위에서 Blend Mode와 Bloom만 바꾼 것이다. 4.6+에서 새 Environment를 만들면 Intensity가 0.3, Levels가 다르게 시작한다 → **같은 룩을 원하면 Intensity 0.8, Levels는 3과 5만 1.0으로 직접 입력**한다. 아니면 새 기본값(Screen, 0.3)에서 Bloom만 0.03~0.06으로 시작해 화면을 보고 맞춘다.
- 03 문서 3.7(V3)은 Softlight를 명시했으니 그대로 고르면 된다. 다만 문서상 Softlight는 톤매핑된 뒤의 이미지에 더해지고, 가장 약한 모드다.
- 4.5 이하 프로젝트를 4.6으로 올리면 저장된 값은 유지되지만 기본값에 기대던 항목이 바뀐다. 올린 직후 Glow 섹션의 모든 값을 한 번 확인한다.
- Compatibility의 Glow는 Levels, Normalized, Strength, Blend Mode, Mix, Map이 없고 항상 Screen이다.

**톤매퍼 고르기** (클래스 문서의 설명 기준)
| 모드 | 성격 | HD-2D에서 |
|---|---|---|
| Linear | 변형 없음, 밝은 곳이 잘린다 | 픽셀아트 팔레트를 그린 그대로 보여야 하고 조명이 약한 스타일(Unshaded 스프라이트 위주) |
| Filmic | Reinhard보다 대비 좋음 | 03 문서 3.2의 부드러운 기본 룩. 그대로 둔다 |
| ACES | 고대비, **밝은 값의 채도를 뺀다** | 03 문서 3.7의 쨍한 룩. 불·마법 같은 밝은 Emission이 흰색으로 날아가기 쉽다 |
| AgX (4.4+) | 밝은 영역에서 **색상을 더 잘 유지**, 가장 느림 | 횃불·용암·마법진처럼 색이 있는 강한 빛이 많은 장면. 기본 상태는 밋밋해 보일 수 있으니 4.6+에서는 `tonemap_agx_contrast`를 1.25 → 1.4~1.6으로, 4.4~4.5에서는 Adjustments Contrast 1.1~1.2로 올린다 ⚠ 수치는 시작값 |
- 톤매퍼는 스프라이트 색도 바꾼다. 톤매퍼를 바꾼 뒤에는 캐릭터 팔레트(특히 피부색과 흰색)가 원화와 얼마나 달라졌는지 원본 PNG와 나란히 놓고 본다.
- Filmic과 ACES는 내부적으로 노출에 2.0, 1.8이 곱해진다. 모드를 바꾸면 Exposure도 다시 본다.
- 맵마다 톤매퍼를 바꾸지 않는다. 캐릭터 색이 맵마다 달라 보인다. 톤매퍼는 게임 전체에 하나, 맵별 차이는 Adjustments·앰비언트·포그로 낸다(09 문서 9.3).
- Mobile 렌더러: `tonemap_white`는 2.0 이하여야 밝게 나오고, HDR 2D가 꺼져 있으면 `tonemap_agx_white`는 무시된다.

## 15.5 Compositor 효과를 써야 할 때
- `CompositorEffect`를 상속한 리소스를 `Compositor` 리소스의 Effects 배열에 넣고, 그 Compositor를 **WorldEnvironment**(모든 뷰포트) 또는 **Camera3D**(그 카메라만)에 지정한다. Forward+와 Mobile만 된다.
- `effect_callback_type`으로 끼어들 단계를 고른다. `EFFECT_CALLBACK_TYPE_POST_TRANSPARENT`는 투명 물체까지 다 그려진 뒤다. 전체 화면 쿼드와 달리 **투명 스프라이트·파티클·물이 포함된 화면**을 처리할 수 있다.
- `_render_callback(effect_callback_type, render_data)`는 렌더 스레드에서 매 프레임 불린다. 컴퓨트 셰이더(GLSL)를 직접 써야 하고, 게임 스레드와 데이터를 나눌 때 Mutex가 필요하다.
- 판단: HD-2D에 필요한 효과 대부분(비네트, 틸트시프트, 색 보정)은 CanvasLayer 셰이더나 쿼드로 충분하다. **15.2의 "투명 물체가 후처리에서 빠진다"를 다른 방법으로 못 풀 때만** Compositor로 간다. 직접 짜기보다 07 문서 7.3의 애드온처럼 검증된 것을 먼저 찾는다.

## 근거
- 정렬 규칙과 권장 해법: [3D rendering limitations](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/3d/3d_rendering_limitations.rst)
- Sprite3D 기본값, `alpha_cut` 모드, `render_priority`의 조건: [SpriteBase3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/SpriteBase3D.xml)
- [VisualInstance3D.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/VisualInstance3D.xml)(`sorting_offset`), [Material.xml](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/Material.xml)(`render_priority`)
- 화면 텍스처에 투명 물체가 없는 것: [Screen-reading shaders](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/shaders/screen-reading_shaders.rst)
- 스텐실: BaseMaterial3D.xml의 [4.4](https://raw.githubusercontent.com/godotengine/godot/4.4/doc/classes/BaseMaterial3D.xml)(없음), [4.5](https://raw.githubusercontent.com/godotengine/godot/4.5/doc/classes/BaseMaterial3D.xml)(있음, 실험)
- 톤매퍼·Glow·SSAO의 버전별 차이: Environment.xml의 [4.4](https://raw.githubusercontent.com/godotengine/godot/4.4/doc/classes/Environment.xml), [4.5](https://raw.githubusercontent.com/godotengine/godot/4.5/doc/classes/Environment.xml), [4.6](https://raw.githubusercontent.com/godotengine/godot/4.6/doc/classes/Environment.xml), [master](https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/Environment.xml)
- 4.6 기본값 변경표: [Upgrading to 4.6](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/migrating/upgrading_to_godot_4.6.rst). 4.4, 4.5 업그레이드 문서도 읽었으나 이 스킬에 영향을 주는 렌더링 동작 변경은 없었다.
- 톤매퍼 설명, Exposure 배수, Compatibility Glow 제한: [Environment and post-processing](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/3d/environment_and_post_processing.rst)
- Compositor: [The Compositor](https://raw.githubusercontent.com/godotengine/godot-docs/master/tutorials/rendering/compositor.rst)
- "깊이를 안 써서 DOF가 뒤쪽 깊이로 블러한다", `sorting_offset`·`render_priority`의 구체적 수치, "HD-2D에서" 열의 판단은 문서에 직접 쓰여 있지 않은 ➕ 추론이다.
