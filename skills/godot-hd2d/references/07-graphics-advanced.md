# 7. 그래픽 고급 기법 — 스프라이트를 장면에 녹이고 마감하기

원조 HD-2D 개발진이 꼽은 최대 과제는 "픽셀 캐릭터가 종이처럼 평평해 보이는 것"이었고, 조명과 그림자로 스프라이트를 장면에 녹이는 데 집중했다. ([Unreal 인터뷰](https://www.unrealengine.com/spotlights/octopath-traveler-s-hd-2d-art-style-and-story-make-for-a-jrpg-dream-come-true))
이 문서는 웹 자료에서 모았다. 출처 링크가 없는 ➕ 항목은 일반 Godot 지식이고, 실행 검증은 하지 않았다. 남이 만든 셰이더는 라이선스가 확인되지 않아 코드를 복사하지 않고 링크만 단다.

## 7.1 스프라이트 그림자가 카메라를 따라 도는 문제 고치기
- **증상**: Y-Billboard 스프라이트는 카메라를 향해 돌기 때문에, 그 그림자도 카메라 각도에 따라 모양과 폭이 바뀐다. 카메라를 돌리면 그림자가 얇아지거나 사라진다.
- **해결 (그림자 대리 메시)**: 보이는 스프라이트는 그림자를 끄고, 빌보드가 아닌 "그림자 전용" 사본이 그림자를 드리우게 한다. ([포럼](https://forum.godotengine.org/t/xr-billboard-with-y-axis/129518), [Unity 토론](https://discussions.unity.com/t/how-do-games-like-octopath-traveler-handle-the-angle-of-shadows-and-is-this-even-possible-in-unity-urp/246459))
  1. 보이는 `Sprite3D`: GeometryInstance3D → **Cast Shadow = Off** ➕
  2. 자식으로 `Sprite3D` 사본(`ShadowProxy`)을 둔다. 텍스처, Hframes, Vframes는 같게 하고 **Billboard = Disabled**, **Cast Shadow = Shadows Only**, Alpha Cut = Opaque Pre-Pass ➕
  3. 프레임을 바꾸는 코드에서 대리 메시의 frame도 같이 바꾼다: `$ShadowProxy.frame = $Sprite3D.frame` ➕
  4. 대리 메시의 Y 회전은 태양(DirectionalLight3D) 쪽을 향하게 고정한다. 그러면 그림자 폭이 항상 넓게 유지된다 ➕
  - ⚠ 대리 메시의 그림자가 본체 스프라이트 위에 떨어질 수 있다. 이때는 본체의 Shaded를 끄거나, 대리 메시를 살짝 뒤로 민다(Unity 토론에서 언급된 문제).

## 7.2 진짜 틸트시프트 (미니어처 느낌)
- 기본 DOF의 Near 블러는 카메라에 가까운 것만 흐린다. 그래서 위에서 내려다보는 시점에서는 미니어처 느낌이 잘 안 난다. ([튜토리얼 모음](https://godotforums.org/d/34758-tilt-shift-shader-for-godot-4))
- **깊이 기반 틸트시프트 셰이더** (Godot 4.3용): 화면 위아래를 깊이에 따라 흐린다. 화면 전체를 덮는 쿼드로 거는 방식이다(06 문서 6.3과 같다). 투명 물체는 흐려지지 않는다. ([Depth based Tilt-shift](https://godotshaders.com/shader/depth-based-tilt-shift/))
- 간단 버전: 화면 위아래 띠만 흐리는 캔버스 셰이더. 키가 큰 오브젝트가 띠에 걸리면 어색하다. ([Tilt-Shift (minimal)](https://godotshaders.com/shader/tilt-shift-shader-minimal/))
- 기본 DOF를 계속 쓴다면: CameraAttributesPractical의 **Far Transition = -1**로 두면, 블러 양을 거리로 제어하는 물리적인 블러가 된다. 보케 모양은 Circle이 가까운 물체에 더 잘 맞는다는 의견이 있다. ([포럼](https://forum.godotengine.org/t/godot-4-dof-blur-doesnt-look-good/133498))
- ⚠ Godot 4.3부터 깊이 버퍼 방식(reverse-Z)이 바뀌었다. 4.3 이전용 깊이 셰이더는 고쳐 써야 할 수 있다.

## 7.3 화면 공간 갓레이와 렌즈 플레어
- 파티클 갓레이(03 문서 3.5)보다 자연스럽다. 해 위치에서 방사형으로 번지는 빛줄기가 생긴다.
- [Screen Space God Rays (4.3)](https://godotshaders.com/shader/screen-space-god-rays-godot-4-3/): SubViewport 방식. 카메라 밖의 물체는 빛을 가리지 못하고, 해가 카메라 뒤에 있으면 빛줄기가 생기지 않는다.
- [Compositor Lens Flare + Godrays](https://store.godotengine.org/asset/arez/compositor-lens-flare-godrays/) (MIT, 4.4+): Godot의 [Compositor](https://docs.godotengine.org/en/4.5/tutorials/rendering/compositor.html) 기능으로 렌더링 파이프라인에 직접 끼워 넣는다.
- 고르는 기준: 실내나 숲처럼 부분적인 빛줄기는 볼류메트릭 포그(05 문서 5.3), 햇빛이 화면을 가로지르는 연출은 화면 공간 갓레이.

## 7.4 나뭇잎 사이로 드는 빛 무늬 (gobo)
- DirectionalLight3D에는 무늬 텍스처(projector)를 씌울 수 없다는 보고가 있다. ([Q&A](https://ask.godotengine.org/142390/how-to-implement-cloud-coverage-shadows-in-a-3d-scene))
- 대안: 무늬가 필요한 구역 위에 **SpotLight3D**를 높이 두고 아래를 향하게 한 뒤, **Projector** 속성에 나뭇잎 무늬 텍스처(흰 바탕에 검은 잎 실루엣)를 넣는다. Energy를 낮춰 해와 겹치게 쓴다. ([공식 문서](https://docs.godotengine.org/en/4.4/tutorials/3d/lights_and_shadows.html))
- ⚠ 최근 개발 버전에서 SpotLight3D Projector에 아티팩트가 생긴다는 보고가 있다. ([포럼](https://forum.godotengine.org/t/projector-texture-gets-funky-and-broken-cant-use-it-on-a-spotlight/145226))

## 7.5 물
- ➕ 바로 쓸 수 있는 자체 셰이더(깊이 색, 물가 거품, 굴절, 반짝임, reverse-Z 대응)와 값 표, 흔한 실수는 [13 문서](13-water.md).
- [Pixel Art Water Shader](https://godotshaders.com/shader/pixel-art-water-shader/) (MIT, Godot 4.x): 정점 물결, 두 가지 조명 모드(사실적/평면), 마스크로 그리는 거품.
- 텍스처 없이 2D로 처리하려면: [Pixel Water](https://store.godotengine.org/asset/fcidade/pixel-water-godot-shader/) (캔버스 셰이더, 모든 렌더러).
- ⚠ 4.3 이전 셰이더의 물가 거품(깊이 기반)은 reverse-Z 변경 때문에 깨진다. 셰이더 페이지 댓글의 수정법을 적용한다.
- 반사가 필요하면 Environment SSR이나 ReflectionProbe를 같이 쓴다(05 문서 5.3).

## 7.6 바닥 디테일: Decal
타일을 반복하면 바닥이 단조로워진다. Decal로 흙, 이끼, 물웅덩이, 낙엽, 얼룩을 메시 수정 없이 덧입힌다. ([공식 문서](https://docs.godotengine.org/en/4.6/tutorials/3d/using_decals.html))
- Decal은 로컬 **Y축** 방향으로 투사된다. 뒤집혀 보이면 180° 돌린다. 방향을 확인할 때는 Normal Fade를 0.5로 올려 본다.
- 투사 길이(Y 크기)는 짧게 한다. 그래야 컬링이 잘 된다.
- 멀리 있는 Decal은 **Distance Fade**로 끈다.
- Emission 텍스처를 쓰면 빛나는 Decal(마법진, 룬)도 만들 수 있다. 다만 알파는 Albedo에만 적용된다.
- Forward+와 Mobile에서만 동작한다. Mobile은 메시 하나에 Decal 8개까지만 된다.
- 픽셀아트 Decal은 Project Settings → Rendering → Textures → **Decals → Filter = Nearest** ➕

## 7.7 빛나는 것: Emission + Glow
- 램프, 창문, 횃불, 반딧불, 마법은 머티리얼 **Emission**을 켜고, **Emission Energy**를 Glow의 HDR Threshold(기본 1)보다 높게 둔다. 그래야 그 부분만 번진다 ➕
- 빛나는 오브젝트 옆에는 같은 색의 작은 OmniLight3D를 둔다. 주변 바닥과 벽까지 물들어야 "진짜 빛"처럼 보인다 ➕
- 반딧불: `GPUParticles3D` + 작은 QuadMesh(Billboard) + Emission 머티리얼. Gravity 0, 느린 Turbulence, 수명 길게 ➕

## 7.8 마감 디테일 체크리스트
장면이 "기본 프리셋 같다"고 느껴질 때 위에서부터 확인한다. 상세는 괄호 안의 문서에 있다.
- [ ] 에디터 프리뷰 Sun/Environment를 끄고, 실행 화면과 같은 조명에서 작업한다 (10.1)
- [ ] 스프라이트가 Shaded이고, 해가 카메라 쪽 대각선 앞에서 비춘다 (9.1)
- [ ] 스프라이트 그림자가 카메라를 따라 돌지 않는다 (7.1)
- [ ] 배경색과 Ambient를 분리했고, 앰비언트는 따뜻하거나 장소에 맞는 색이다 (10.1, 9.3)
- [ ] 대비를 양쪽에서 쌓았다: SSAO는 어둡게, Glow는 밝게, Contrast는 약 1.1~1.15 (10.1, 9.3)
- [ ] 원경이 하늘색 포그에 녹고, 전경은 선명하다 (10.1)
- [ ] DOF 초점이 캐릭터에 맞고, 화면 위아래가 흐려진다 (9.3, 7.2)
- [ ] 광원은 Emission과 OmniLight3D를 쌍으로 썼고, VFX에도 순간 라이트가 붙어 있다 (10.3, 9.1, 7.7)
- [ ] 라이트 카드로 시선이 갈 곳을 밝히고 가장자리를 눌렀다 (8.3)
- [ ] 바닥에 Decal(얼룩, 이끼, 길 자국)과 군락 단위 소품이 있다 (7.6, 8.6)
- [ ] 풀, 깃발, 빨래가 흔들린다 (9.5)
- [ ] 캐릭터를 가리는 전경 오브젝트가 투명해진다 (9.5)
- [ ] 캐릭터만 Nearest, 환경은 필터 적용 중 어느 스타일인지 정해 통일했다 (9.4)
- [ ] 맵마다 Environment 프로파일이 다르다. 던전은 어둡고, 바깥은 밝다 (9.3, 10.2, 10.4)
- [ ] 효과를 하나씩 on/off하며 비교했고, 과한 것은 반으로 줄였다 (10.1)
