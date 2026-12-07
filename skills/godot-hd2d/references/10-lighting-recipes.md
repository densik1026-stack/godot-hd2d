# 10. 조명 레시피 — 한 겹씩 쌓아 "완성된" 룩 만들기 (주간, 야간, 실내) [V6]

출처는 Kay Lousberg(KayKit)의 "Basic Environment and Lighting Setup in Godot"다. 화면은 Godot 4.7, Forward+.
⚠ 차이점: 작가는 **Tonemap을 건드리지 않았고(기본 Linear로 추정) SDFGI와 SSR도 쓰지 않는다**. 이 스킬의 03 문서(Filmic/ACES)에 값을 그대로 옮기면 Glow와 Contrast를 다시 맞춰야 한다. **순서와 판단 기준**을 가져가고, 수치는 시작점으로만 쓴다.
대원칙은 세 가지다. 대비는 어두운 쪽(SSAO)과 밝은 쪽(Glow)에서 함께 쌓는다. 모든 효과는 약하게 건다. 분위기는 에너지보다 **색**으로 바꾼다 V6 [t=0:11:25] [t=0:17:20] [t=0:21:27]

## 10.1 쌓는 순서 (주간)
각 단계를 켤 때마다 on/off로 비교한다. 마지막에는 WorldEnvironment를 끄고 전체 before/after를 본다 V6 [t=0:17:08]

| # | 단계 | 화면값 |
|---|---|---|
| 0 | 에디터 상단의 **프리뷰 Sun / 프리뷰 Environment 토글을 끈다**. 켜져 있으면 에디터와 실행 화면이 다르게 보인다 V6 [t=0:01:13] [t=0:01:28] | — |
| 1 | DirectionalLight3D를 추가하고 **Shadow를 먼저 켠다**. 그림자가 보여야 각도를 맞출 수 있다 V6 [t=0:02:17] [t=0:02:28] | Rotation (-44.8, 72.5, -0.2), Energy 1.145, Color 흰색, Bias 0.1, Normal Bias 2.0 V6 [t=0:03:26] |
| 2 | AA: Project Settings → Rendering → Anti Aliasing V6 [t=0:04:31] | Screen Space AA = **FXAA (Fast)**, **Use TAA = On**, MSAA는 Disabled |
| 3 | WorldEnvironment → Background Mode = **Custom Color** V6 [t=0:05:42] [t=0:06:00] | 옅은 하늘색 `acd4f6` |
| 4 | Ambient Light **Source = Color**로 배경과 분리한다. 그대로 Background로 두면 하늘색이 모든 에셋에 얇게 깔린다 V6 [t=0:06:07] [t=0:06:45] | 흰색, Energy **0.75** V6 [t=0:07:10] |
| 5 | SSAO On. 반경은 그대로 두고 강도만 올린다 V6 [t=0:09:24] [t=0:09:28] | Radius 1.0, **Intensity 3.0**, Power 1.5, Detail 0.5, Horizon 0.06, Sharpness 0.98 |
| 6 | SSIL On, 기본값 그대로 V6 [t=0:09:44] | Radius 5.0 m, Intensity 1.0 |
| 7 | SDFGI: 카툰 스타일이면 **끈다**("much too fiddly"). 사실적인 조명을 원할 때만 쓴다 V6 [t=0:10:28] [t=0:10:55] | Off |
| 8 | Glow On, **Normalized On**(나중에 Emission을 쓰기 위해) V6 [t=0:11:08] [t=0:11:45] | Intensity 0.3, Strength 1.0, **Bloom 0.15**, Blend Mode **Screen**, HDR Threshold 1.0, HDR Scale 2.0 |
| 9 | Fog On → **Light Color = 하늘색**, Density는 반씩 줄여 가며 원경만 하늘에 녹게 맞춘다 V6 [t=0:12:24] [t=0:12:51] [t=0:13:47] | Exponential, Light Energy 1.25, **Density 0.0025**, Sky Affect 1.0, Sun Scatter 0 |
| 10 | WorldEnvironment → Camera Attributes = CameraAttributesPractical → **Far DOF**. 경계선이 날카로우면 거리를 멀리, Amount를 낮게 V6 [t=0:14:55] [t=0:15:03] | Far Distance **25 m**, Far Transition **15**, Amount **0.1**, Near Off V6 [t=0:16:58] |
| 11 | Adjustments On V6 [t=0:16:25] | Brightness 1.0, **Contrast 1.15**, Saturation 1.0 |

판단 규칙:
- 포그가 가까운 물체까지 뿌옇게 만들면 Density가 과하다. 목표는 "포그"가 아니라 먼 곳에서만 하늘과 섞이는 것이다 V6 [t=0:13:14] [t=0:13:19]
- 화면을 줌아웃했을 때 주요 오브젝트까지 흐려지면 DOF 거리가 모자라다. 탑다운이면 훨씬 멀리 둔다 V6 [t=0:15:26]
- SSAO를 끄면 평평해진다. 접지면(나무 밑동, 울타리 밑)이 어두워지는 것이 "이건 집, 이건 바닥"을 구분하게 해 준다 V6 [t=0:08:35] [t=0:08:55]
- ⚠ HD-2D 적용: 01 문서의 근접 3인칭 카메라에서는 Far DOF 25 m가 거의 보이지 않는다. 틸트시프트 느낌을 원하면 03 문서와 07 문서 7.2의 값을 쓰고, 이 표는 넓은 탑다운 뷰에 쓴다.

## 10.2 바이옴 변주: 색만 바꾼다
- 같은 설정을 유지하고 **배경색, 포그색, 앰비언트색**만 바꿔 다른 장소를 만든다 V6 [t=0:18:27]
- 사막은 포그 Light Color를 탄(tan)색으로 바꾼다. Sky Affect 1.0이면 하늘도 그 색으로 보인다 V6 [t=0:19:01] [t=0:19:08]
- 폭염은 앰비언트 색을 **아주 약간** 따뜻하게 한다(살구색 계열). 작은 변화로도 효과가 크다 V6 [t=0:19:44]
- ⚠ HD-2D: 09 문서 9.3의 맵별 프로파일과 같은 생각이다. 맵마다 Environment .tres를 따로 저장한다.

## 10.3 야간
1. 전부 끈다: DirectionalLight 숨김, Ambient Energy 0, 하늘 검정 V6 [t=0:20:27]–[t=0:20:55]
2. 앰비언트를 다시 올리되 **밝기 대신 어두운 파랑 색**으로 가독성을 준다. 밝기를 올리면 낮처럼 보인다 V6 [t=0:21:18] [t=0:21:27]
   화면값: Ambient Energy 0.64, 파란색. 하늘 `606882`, 포그 Light Color `5367e9` V6 [t=0:21:56] [t=0:22:00]
3. 달빛: DirectionalLight를 다시 켜고 **Energy 0.2(또는 0.1)**로 둔다. 그림자 형태만 살리는 용도다 V6 [t=0:22:05] [t=0:22:26]
4. 빛나는 창문은 **Emission과 OmniLight3D를 반드시 쌍으로** 쓴다. 하나만 있으면 어색하다 V6 [t=0:24:39] [t=0:25:00]
   - 창문 머티리얼: Emission On, 주황, **Energy Multiplier 16.0**, Operator Add V6 [t=0:24:23]
   - 근처 OmniLight3D: 주황, **Energy 2.0, Range 2.0 m**, Shadow On, Shadow Mode Cube V6 [t=0:22:50]
   - 에셋에 창문 머티리얼 슬롯이 없으면 Emission 머티리얼을 준 Plane을 창 위에 겹친다. Sphere로 만들면 전구나 촛불 불꽃이 된다 V6 [t=0:23:34] [t=0:24:00]
- 차가운 파랑 환경광 위에 따뜻한 주황 국소광을 두는 것이 대비의 핵심이다 V6 [t=0:22:36]

## 10.4 실내와 던전
1. 태양 대신 촛불이나 횃불처럼 **실제로 빛이 날 위치**에 OmniLight3D를 둔다. 주황, **Energy 5.0**, Shadow On. 위치를 옮겨 가며 재미있는 그림자를 만든다 V6 [t=0:26:07] [t=0:26:25] [t=0:26:43]
2. 넓은 방은 천장 중앙에 **AreaLight3D** 하나를 둔다(흰색, Energy 8.0, Size 0.5 m, Shadow Off). 천창이나 큰 창에도 쓴다 V6 [t=0:27:20] [t=0:27:49]
   ⚠ AreaLight3D는 영상의 Godot 4.7에서 쓰였다. 이전 버전에 없으면 OmniLight3D 여러 개나 큰 Range의 SpotLight3D로 대신한다.
3. 방마다 조명 방식을 다르게 섞어 탐험이 지루하지 않게 한다 V6 [t=0:27:54] [t=0:28:04]
4. Background = **검정**, 던전 바깥은 **검은 마스크 메시**로 벽 옆면을 가린다. 탑다운과 아이소메트릭 뷰에서 특히 효과적이다 V6 [t=0:28:44] [t=0:28:56]
5. 국소광에 의존할수록 앰비언트를 낮춘다: Source Color 흰색, **Energy 0.4** V6 [t=0:29:35] [t=0:29:45]
6. 포그는 원경용이 아니라 **바닥 안개**로 쓴다: Light Color 검정, Density 0.01, Sky Affect 0, **Height 1.35 m, Height Density 0.6**. 공포 게임이라면 Height Density를 12까지 올려 시야를 좁힌다 V6 [t=0:30:05] [t=0:30:29]
