# 확인하지 못한 것과 건너뛴 구간

## 불확실 (화면에 없거나 읽을 수 없음)
- [V1] 걷기 애니메이션 길이: 내레이션은 "1.5초", 화면은 1.05 → 화면값(7 × 0.15)을 채택 [t=0:02:37] [t=0:02:49]
- [V1] 카메라 기준 이동 코드, 카메라 높이 오프셋, SpringArm 각도/길이 초기값, 원근/직교 선택 → 화면에 없음. FOV 75 원근만 확인 [t=0:04:58] [t=0:05:07]
- [V1] GridMap Cell Size 값 판독 불가 [t=0:07:46]
- [V1] DirectionalLight 회전값 일부 판독 불확실 [t=0:09:15]
- [V1] 갓레이 Lifetime, QuadMesh Size y, Box Extents 판독 불가. Blend Mode는 화면 Mix / 내레이션 Add [t=0:11:48] [t=0:12:05] [t=0:12:12]
- [V1] Canvas Textures 기본 필터는 3D에 적용되지 않을 수 있음 → 스킬에서는 3D 노드마다 Nearest를 따로 설정하라고 안내
- [V2] WorldEnvironment·카메라·텍스처 필터 설정은 V2에 나오지 않음 → V1 값을 사용
- [V2] 캐릭터 이동, 램프 깜빡임, 문 bounce 트윈 코드 미공개 (Patreon) [t=0:01:25] [t=0:04:15] [t=0:04:58]
- [V2] `skew.gdshader`는 파일명만 보이고 내용은 나오지 않음 [t=0:01:16]
- [V2] 배경 셰이더의 uniform 선언과 `shader_type canvas_item`은 추정 [t=0:02:19]
- [V2] 노멀맵 제작 툴, 빛 기둥 제작법은 설명 없음 [t=0:04:04] [t=0:05:53]

## 건너뜀
- [V1 0:00–0:05] 완성 데모 인트로, [V1 12:35–12:56] Buy Me a Coffee 홍보
- [V2 0:00–1:10] 다른 HD-2D 게임 소개 + Patreon, [V2 5:45–6:05] 결과 시연, [V2 6:05–6:38] 아웃트로

## 검증
- 실행 검증 없음: 이 머신에 Godot가 설치돼 있지 않다. GDScript/셰이더 코드는 문법만 눈으로 검토했다.

## 추가 영상 (V3, V4, V5)
- [V3] GridMap Cell Size의 z값, `animation_column`을 어떻게 증가시키는지, 하늘 회전 코드, 낙엽 Gravity X 값, 렌더러와 Import 설정은 화면에 없다. Camera3D Scale (5,5,5)의 의도를 알 수 없다. 소품 Texture Filter는 화면상 Linear Mipmap이지만, 픽셀아트라면 Nearest를 권한다.
- [V4] Player.gd의 카메라 기준 이동 줄은 윗절반만 보였다. 그 아래 코드(velocity, move_and_slide, 함수 호출 위치)와 줌 함수 본문은 화면에 없다. 회전은 내레이션이 "30도", 코드가 PI/32라 코드를 따랐다.
- [V5] Flip Faces의 최종 상태, Use Lighting의 실제 값(내레이션은 on, 화면은 off로 보임)이 불확실하다. 셰이더에 의도가 의심스러운 줄이 있다(06 문서 6.4). 팔레트 양자화, 툰 셰이딩, HD-2D 스프라이트와 섞는 법은 영상에서 다루지 않는다.
- 05 문서(모션·품질)는 영상이 아니라 웹 자료다. 링크가 없는 ➕ 항목은 일반 Godot 지식으로 썼고, 실행 검증은 하지 않았다.

## 추가 영상 (V6, V7, V8)과 07 문서
- [V6] 포그, 사막, 야간 색의 hex는 색 선택기를 조작하는 중에 찍혔다. 최종값과 다를 수 있다 [t=0:12:25] [t=0:19:44] [t=0:21:56]. 달빛 Energy는 화면 0.2, 내레이션 "0.2 or maybe 0.1"이다 [t=0:22:26]. AreaLight3D의 Area 섹션은 접혀 있어 값을 보지 못했다 [t=0:27:49]. Tonemap 섹션이 내내 접혀 있어 모드를 확인하지 못했다(기본값으로 추정). 그래서 03 문서의 Filmic/ACES 위에서는 Glow와 Contrast를 다시 맞춰야 한다.
- [V7] Unity/Blender 화면이다. 라이트 카드 셰이더(scripts/light_card.gdshader)와 시작값(alpha 0.1~0.4)은 영상에 수치가 없어 추론으로 만들었다. 8.6 체크리스트는 내레이션이 아니라 게임 화면을 보고 읽은 패턴이다.
- [V8] Unreal 화면이다. Godot 대응은 전부 추론이며 단위가 1:1로 바뀌지 않는다(Bloom 1.6, Sensor Width 600, Intensity 11531 등). FOV 35~45와 Ambient Cubemap은 내레이션과 슬라이드 기준이고 입력하는 화면은 없다. occlusion_fade.gdshader와 sway_vertex_color.gdshader는 기법만 영상에서 가져왔고 코드는 새로 썼다.
- 07 문서는 웹 자료다. 링크된 셰이더는 버전(특히 Godot 4.3의 reverse-Z)에 따라 고쳐야 할 수 있다.
- 새 셰이더 3개(light_card, occlusion_fade, sway_vertex_color)는 Godot에서 실행해 보지 않았다.

## 11, 12 문서 (Compatibility, UI/UX)
- 영상이 아니라 Godot 4.7 공식 문서와 일반 관행으로 썼다. Compatibility에서 SSAO가 되는 것은 4.7 문서 기준이며, 낮은 버전에서는 다를 수 있다.
- Compatibility의 깊이 NDC 변환식(`vec3(SCREEN_UV, depth) * 2.0 - 1.0`)은 공식 문서 Advanced post-processing의 기억에 따른 것으로, 이번에 페이지를 다시 확인하지 않았다.
- tilt_shift_compat.gdshader, dialogue_box.gd는 새로 썼고 실행해 보지 않았다. 12.2의 창 스타일 값은 관행이며 특정 게임의 수치가 아니다.

## 13, 14, 15 문서 (물, 날씨·주야, 정렬·버전 변경) — 2026-12-10
- 실행 검증 없음(`which godot` 결과 없음). `water_hd2d.gdshader`, `day_night.gd`는 문법을 눈으로만 검토했다.
- docs.godotengine.org, godotengine.org, forum.godotengine.org가 이 세션에서 막혀 있어, 같은 내용의 원본인 GitHub 저장소(godotengine/godot의 doc/classes XML, godotengine/godot-docs의 rst)를 읽었다. 릴리스 노트 페이지(4.4/4.5/4.6)는 읽지 못했고, 버전별 차이는 브랜치별 클래스 문서를 비교해 확인했다. 그래서 AgX가 4.4에서 "추가"됐다는 것은 4.4 문서에 있다는 것까지만 확인했고 4.3 문서와 대조하지는 않았다.
- 물 셰이더: 굴절 배경을 EMISSION에 더할 때 StandardMaterial3D가 하듯 노출 보정(`EXPOSURE`)을 곱해야 하는지 확인하지 못했다(spatial shader 문서의 fragment 표에 `EXPOSURE`가 없어 넣지 않았다). CameraAttributes의 Exposure Multiplier를 1이 아닌 값으로 쓰면 비쳐 보이는 바닥의 밝기가 어긋날 수 있다.
- 물 셰이더: `hint_depth_texture`만 읽는 머티리얼이 투명 패스로 가는지는 문서에 없다(`hint_screen_texture`는 명시돼 있고, 이 셰이더는 둘 다 쓴다). Compatibility에서 3D 셰이더의 깊이·화면 텍스처 읽기도 확인하지 못했다.
- 13.2의 장면별 값, 14 문서의 파티클 수치(amount, 속도, 크기), 14.4의 프리셋 색은 전부 시작값이며 화면에서 맞춘 적이 없다.
- Compatibility에서 파티클 서브 이미터와 `fog_mode` = Depth가 동작하는지 확인하지 못했다.
- 15.1의 "투명 Sprite3D는 깊이를 쓰지 않아 DOF가 뒤 배경 깊이로 블러한다"는 투명 패스의 일반 동작에서 끌어낸 추론이고, Godot DOF 문서에서 직접 확인한 문장이 아니다.
- 15.3 스텐실을 빌보드 쿼드 캐릭터에 쓰는 조합은 시도해 보지 않았다.
- 실제 HD-2D 게임(옥토패스 2, 드래곤 퀘스트 3 HD-2D, 트라이앵글 스트래티지)의 아트 분석·개발자 인터뷰는 **읽지 못했다**. 검색으로 글 목록은 찾았으나(Unreal Engine 인터뷰, PlayStation Blog, Square Enix, Nintendo Everything) 해당 호스트가 모두 막혀 있었다. 이 주제로는 아무 내용도 추가하지 않았다. 14.4의 "프리셋 전환이 맞다"는 실제 게임의 구현을 근거로 한 것이 아니다.
- YouTube 영상은 이번에 찾지도 인용하지도 않았다.
