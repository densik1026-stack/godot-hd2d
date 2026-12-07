# 2. 레벨 만들기 — GridMap 블록과 빌보드 소품 [V1]

## 2.1 베이스 블록 씬
1. 루트 **MeshInstance3D**, Mesh = **New BoxMesh** [t=0:05:58]
2. 자식 **StaticBody3D** → **CollisionShape3D** (Shape = BoxShape3D) [t=0:06:00] [t=0:06:03]
3. Surface Material Override → **StandardMaterial3D** → Albedo Texture에 픽셀 타일 [t=0:06:09] [t=0:06:13]
4. 패턴이 이상하면 **UV1 → Scale x 3, y 2, z 1** [t=0:06:18]
5. Sampling → **Filter = Nearest** (기본값 Linear Mipmap) [t=0:06:25]
6. 머티리얼을 파일로 저장해 두고, 새 타일마다 Duplicate해서 텍스처만 바꾼다 [t=0:06:26]
7. 베이스 씬에서 **New Inherited Scene** → Material Override에 머티리얼을 드래그 → 저장. 블록 수만큼 반복한다 [t=0:06:35]–[t=0:06:46]
   이유: 크기와 속성이 일관되게 유지되고, 베이스를 고치면 모든 블록에 반영된다 [t=0:07:53]

## 2.2 경사/계단 블록
1. Mesh = **New PrismMesh**, **Left to Right = 1** [t=0:06:51]
2. Prism 모양의 콜리전 셰이프는 없으므로 뷰포트 상단 **Mesh → Create Trimesh Static Body**로 만든다 [t=0:06:54]

## 2.3 MeshLibrary → GridMap
1. 새 씬에 블록 씬을 모두 드래그 → **Scene → Export As... → MeshLibrary...** [t=0:07:04]–[t=0:07:12]
2. 레벨 씬에 **GridMap** → Mesh Library 지정 [t=0:07:14]
3. Shift + 드래그로 영역 선택 → **Ctrl+F**로 활성 타일 채우기 [t=0:07:18]–[t=0:07:27]
4. 회전: Cursor Rotate X/Y/Z = **A/S/D**, 역회전 Shift+A/S/D, 회전 초기화 **W** [t=0:07:34]
5. 뷰포트 이동: 우클릭 유지 + WASD, Shift로 가속 [t=0:07:37]
6. 블록 사이 틈 → GridMap **Cell → Size**를 블록 크기에 맞춘다 [t=0:07:46] (⚠ 화면 값은 판독 불가)

✔ Success: 블록이 틈 없이 붙고 계단을 오를 수 있다.

## 2.4 Y-빌보드 스프라이트 소품 (나무 등)
1. 루트 **Sprite3D** + 텍스처 [t=0:08:09]
2. Flags: **Billboard = Y-Billboard**, **Shaded = On**, **Alpha Cut = Opaque Pre-Pass**, **Texture Filter = Nearest** [t=0:08:12]–[t=0:08:20]
3. 필요하면 콜리전 추가 [t=0:08:20]

✔ Success: 카메라를 돌려도 나무가 정면을 보고, 바닥에 그림자가 생긴다 [t=0:08:16]

## 2.5 Blender 모델 (바위 등)
1. Project Settings → Filesystem → Import → **Blender → Enabled** [t=0:08:31] (➕ Blender가 설치돼 있어야 하고, Editor Settings에 Blender 경로를 지정해야 할 수 있음)
2. .blend 파일을 열고 메시를 씬으로 저장 → **Mesh → Create Trimesh Static Body** [t=0:08:35]–[t=0:08:45]

## 2.6 대안 — Crocotile 3D로 타일 기반 모델링 [V2]
원작 2D 타일을 그대로 써서 플랫폼과 소품을 만들 때 쓴다. 자세한 흐름은 [04-remake-workflow.md](04-remake-workflow.md)를 본다.
- 설정: `UV Tilesize: 16 16`, `UV Padding: 0 0 0 0`, `3D Tilescale: 1 1` V2 [t=0:03:26]
- 형태가 같고 무늬만 다르면 메시 1개를 만들고 텍스처만 바꾼다 V2 [t=0:03:10]
- 펜스는 알파가 있는 평면 하나로 충분하다. 램프처럼 평면이면 어색한 것은 입체로 모델링한다 V2 [t=0:03:36] V2 [t=0:03:48]

## 2.7 추가 팁 [V3] [V4]
- 블록을 **Duplicate**해서 텍스처를 바꾸기 전에, MeshInstance3D를 우클릭 → **Make Unique (Recursive)**를 먼저 한다. 복제본은 원본과 같은 머티리얼을 공유해서, 그냥 바꾸면 두 블록이 함께 바뀐다 V3 [t=0:00:49] [t=0:00:57]
- UV1 Scale (3, 2, 1)이 맞는 이유: BoxMesh 기본 UV는 6면을 3×2 아틀라스로 펼친다. 그래서 이 값이면 면마다 타일 한 장이 꽉 찬다 V3 [t=0:00:42]
- 타일 PNG는 모두 같은 크기(예: 32×32)로 잘라 둔다. 그래야 블록 크기와 GridMap 셀 크기가 일관된다 V3 [t=0:00:17]
- Export As → MeshLibrary 대화상자의 "Merge With Existing" 옵션을 켜면 기존 라이브러리에 블록을 더할 수 있다 V3 [t=0:01:05]
- 소품은 모두 `Props`(Node3D) 부모 아래에 넣는다. 그러면 높이를 한 번에 조정할 수 있다 V3 [t=0:03:05]
- 레벨을 빨리 시험하려면 **CSGBox3D**로 바닥과 벽을 놓고 `Use Collision`을 켠다 V4 [t=0:01:09]
- 소품 콜리전: 기둥은 BoxShape3D, 나무는 CapsuleShape3D(가는 반지름) V3 [t=0:02:59] [t=0:03:03]
