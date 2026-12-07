# 6. 대체 스타일: 3D를 픽셀아트처럼 렌더링하기 [V5]

HD-2D가 "2D 스프라이트 + 고해상도 3D"라면, 이 방식은 **3D 장면 전체를 저해상도로 렌더링**해서 픽셀아트처럼 보이게 한다(t3ssel8r 스타일). 배경을 스프라이트와 같은 픽셀 밀도로 맞추고 싶을 때도 쓸 수 있다.
3단계 구성: ① 저해상도 렌더링 ② 외곽선 셰이더 ③ 서브픽셀 카메라 V5 [t=0:00:16]

## 6.1 SubViewport로 저해상도 렌더링
1. 트리: `Node3D > SubViewportContainer > SubViewport` V5 [t=0:00:26] [t=0:00:31]
2. 카메라, 라이트, WorldEnvironment, 메시 등 **렌더링할 것은 모두 SubViewport 안에** 넣는다. 밖에 두면 렌더링되지 않는다 V5 [t=0:00:36] [t=0:04:02]
3. SubViewportContainer: **Stretch = On**, Anchor preset **Full Rect** V5 [t=0:00:55]
4. SubViewportContainer → CanvasItem → Texture → **Filter = Nearest** V5 [t=0:02:15]
5. **Stretch Shrink**로 픽셀 크기를 정한다(화면에서 2와 8을 시험). 값이 클수록 픽셀이 굵다 V5 [t=0:02:05] [t=0:02:15]

✔ Success: 게임 화면이 굵고 선명한 픽셀로 보인다.

## 6.2 픽셀 친화적인 카메라
- Camera3D(SubViewport 안): Projection **Orthogonal**, Size 7.81, Rotation **(-45, 45, 0)** V5 [t=0:01:15] [t=0:01:35]
- 45° 같은 둥근 각도를 쓰면 모서리 계단이 일정하게 떨어진다. 원근 투영도 괜찮다 V5 [t=0:01:15] [t=0:01:27]

## 6.3 화면 전체 후처리 (QuadMesh)
1. SubViewport 안에 `MeshInstance3D`를 두고 Mesh = **QuadMesh**, Size **2 × 2**(22가 아니다), Flip Faces를 토글한다 V5 [t=0:03:05] [t=0:03:14]
2. Geometry → **Extra Cull Margin = 16384**(최대, 컬링 방지), **Cast Shadow = Off** V5 [t=0:03:25]
3. Surface Material Override → ShaderMaterial → [../scripts/edge_detection.gdshader](../scripts/edge_detection.gdshader) V5 [t=0:03:35]
   셰이더의 `vertex()`에서 `POSITION = vec4(VERTEX.xy, 1.0, 1.0);`로 쿼드를 화면 전체에 붙인다 V5 [t=0:04:29]
4. 에디터 뷰에서 쿼드가 안 보이는 것은 정상이다 V5 [t=0:02:58]

## 6.4 외곽선과 모서리 하이라이트 (깊이 + 노멀 엣지 검출)
- 깊이 차이로 바깥 윤곽을 찾아 **어둡게**, 노멀 차이로 안쪽 모서리를 찾아 **밝게** 칠한다 V5 [t=0:04:29]
- 파라미터(화면값): Light Intensity 1.25, Line Alpha 0.7, Line Highlight 0.2, Line Shadow 0.55, Use Lighting(라이트가 외곽선에 영향을 줄지) V5 [t=0:04:05] [t=0:04:15]
- 특정 오브젝트를 외곽선에서 빼려면 그 머티리얼의 **Roughness = 0** V5 [t=0:04:29]
- ❌ `hint_normal_roughness_texture`는 **Forward+ 전용**이다. Mobile/Compatibility에서는 에러가 난다 V5 [t=0:04:27]
- ⚠ 원본 코드에는 의도가 의심스러운 줄이 있다(`smoothstep(0.9, 0.9, …)`, `clamp(0.1, lineAlpha, …)`의 인자 순서, `normal * 2.0 - 1.0 * mask`). 영상 화면 그대로 옮겼고, 작성자 예시에서는 정상 동작했다 V5 [t=0:04:29]

## 6.5 서브픽셀 카메라 (픽셀 떨림 방지)
- 저해상도 렌더링에서 카메라가 움직이면 픽셀이 기어가듯 떨린다(pixel creep) V5 [t=0:04:50]
- 영상은 직접 구현하지 말고 David Holland의 "How my 3D PIXEL ART Camera Works" 영상과 공개 소스를 쓰라고 권한다. 구현 순서: 텍셀 격자 정의 → 텍셀 단위 스냅 → 이동 스무딩 → 움직이는 오브젝트 스냅 V5 [t=0:05:06] [t=0:05:17]

## HD-2D와 섞을 때 (⚠ 영상 밖 추론)
- Stretch Shrink 배율을 캐릭터 스프라이트의 픽셀 크기와 맞추면, 배경과 캐릭터의 픽셀 밀도가 같아진다.
- 이 경우 HD-2D 효과 중 DOF와 Glow는 SubViewport 안 WorldEnvironment에 넣는다. 저해상도에서는 효과가 거칠게 보일 수 있다.
