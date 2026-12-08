# 3. 오브젝트별 켜기/끄기와 다른 효과와의 충돌

## 3.1 왜 마스크가 필요한가 (테스트 근거)
- 우리 게임의 캐릭터·NPC는 `Sprite3D` + `ALPHA_CUT_DISCARD` + `BILLBOARD_FIXED_Y`(tower_gate `plaza.gd`, `npc_art.gd`). DISCARD는 **불투명 패스**라 깊이·노멀 버퍼에 들어간다 → 후처리 외곽선이 캐릭터 둘레에도 **화면 px 굵기** 선을 그린다. 텍셀이 2~4px인 스프라이트에 1px 선이 붙어 밀도가 어긋난다(test 스크린샷 `persp_1_on_all`, 캐릭터 영역 변경 픽셀 21 → masked 0).
- 바닥·지형·풀도 형태 선이 필요 없다(접지 선 = 떠 보임).
- 그래서 기본은 **opt-in**: 선을 원하는 건물·소품에만 stencil 1을 쓴다.

## 3.2 stencil opt-in (Godot 4.5+, 4.7.2에서 테스트)
- 표시: `PixelOutline.mark(node)` — 아래 모든 `GeometryInstance3D`의 material_override, surface override, 메시 기본 재질 중 `BaseMaterial3D`에 `stencil_mode = STENCIL_MODE_CUSTOM`, `stencil_flags = STENCIL_FLAG_WRITE`, `stencil_compare = STENCIL_COMPARE_ALWAYS`, `stencil_reference = 1`. 해제는 `mark(node, false)`.
- **재질 리소스 자체를 바꾼다**: 같은 재질을 쓰는 다른 물체도 함께 켜진다. 일부만 원하면 그 물체의 재질을 `duplicate()` 후 mark.
- 직접 만든 ShaderMaterial: 셰이더에 `stencil_mode write, compare_always, 1;` 한 줄. (`mark()`는 경고만 출력)
- 셰이더 쪽: `pixel_outline_masked.gdshader`의 `stencil_mode read, compare_equal, 1;` → stencil이 1인 픽셀에서만 쿼드가 그려진다. 선은 앞쪽(표시된) 물체 픽셀에 생기므로 표시 안 된 바닥·하늘을 배경으로 한 실루엣도 정상(test: masked에서 상자 선 유지, 캐릭터·바닥 변경 0).
- 에디터 인스펙터에서 하려면: 재질 → Stencil → Mode **Custom**, Flags **Write**, Compare **Always**, Reference **1**.
- ⚠ stencil 값 1을 다른 효과(X-Ray, 내장 Outline 모드)와 같이 쓰면 충돌한다. 다른 값이 필요하면 셰이더와 `STENCIL_REF`를 같이 바꾼다.
- 참고: BaseMaterial3D의 내장 `STENCIL_MODE_OUTLINE`은 메시를 미터 단위로 부풀리는 두꺼운 외곽선이라 픽셀 선이 아니다.

## 3.3 다른 효과와의 순서 (Forward+)
| 대상 | 무슨 일이 생기나 | 처리 |
|---|---|---|
| 알파 블렌드 Sprite3D·파티클·데칼 카드 | 깊이/노멀에 안 써서 선이 안 생김. 쿼드가 그 뒤에 그려지면 선이 그 위를 덮음 | 쿼드 `render_priority = -128`(투명 중 가장 먼저) → 그 위로 덮임(스크립트 기본) |
| DISCARD/불투명 Sprite3D | 화면 px 선이 붙음 | masked 모드(3.2) + 3.4 텍셀 외곽선 |
| 투명 물·유리 | 선 없음(davidhol.land도 같은 한계: 투명 패스 물체는 외곽선이 빠짐) | 필요하면 그 메시를 불투명 + Alpha Scissor로 |
| UI(CanvasLayer), 비네트 | 3D 패스 뒤에 2D로 그려져 영향 없음 | 없음 |
| Glow | 선은 Glow 전에 그려짐 → 밝은 하이라이트는 블룸 | `highlight_max_luma` < `glow_hdr_threshold` (02 문서 2.3) |
| DOF(틸트시프트) | 선도 같이 흐려짐(의도대로). 흐린 원경의 선은 의미 없이 지글거림만 | `fade_start/end`를 DOF far 시작 근처로(우리 게임 far 50m → fade 40/60 정도) |
| SSAO·SSIL | 깊이/노멀만 공유, 충돌 없음 | 없음 |
| Fog | 쿼드에 포그가 또 먹지 않게 `fog_disabled` | 없음 |
| 다른 화면 읽기 셰이더(물 굴절 등) | `hint_screen_texture`는 투명 패스 시작 시점 사본 | 쿼드보다 늦게 그려지는 투명 물체는 선이 안 보이는 사본을 읽음 — 보통 문제 없음 |

## 3.4 Sprite3D 텍셀 외곽선 (캐릭터·스프라이트 소품)
- `PixelOutline.outline_sprite(sprite, outer := true)` → `sprite_pixel_outline.gdshader`를 material_override로 붙인다.
- **Godot는 Sprite3D 텍스처를 material_override에 넘겨주지 않는다**(4.7.2 테스트: 하얀 사각형). 그래서 함수가 `texture_albedo`를 직접 넣고 `texture_changed`(Sprite3D) / `frame_changed`·`animation_changed`(AnimatedSprite3D)에서 다시 넣는다. AtlasTexture 프레임은 `.atlas`를 넣는다(메시 UV가 이미 아틀라스 좌표).
- 빌보드는 커스텀 재질에서 꺼지므로 셰이더가 BaseMaterial3D의 빌보드 행렬(Enabled / Fixed Y)을 재현한다. `billboard` 값은 스프라이트 설정을 복사.
- 선 판정은 **텍셀 중심**에서 이웃 텍셀 알파를 본다 → 선이 스프라이트 픽셀 격자에 정확히 맞고 크기도 스프라이트와 같이 변한다.
  - `outer = true`: 투명 텍셀 중 불투명 이웃이 있는 곳 = 선. **프레임마다 투명 여백 1텍셀 필요**(없으면 테두리에서 잘림, hframes 시트에서는 옆 프레임이 번짐).
  - `outer = false`: 불투명 가장자리 텍셀을 어둡게. 여백 불필요, 실루엣 크기 유지. 작은 캐릭터(16px 이하)에 권장.
- 색은 selout: 이웃 텍셀 색 × tint × (1 − `outline_darken`). 팀 색 같은 단색은 `fixed_color.a > 0`.
- `modulate`(피격 플래시 등)는 정점 COLOR로 곱해진다.
- 가장 싼 대안: 아트에서 외곽선을 미리 그려 넣기(Aseprite). 런타임 비용 0, 대신 켜고 끄기 불가.
- 그림자: 커스텀 재질도 그림자를 드리운다. outer 모드면 외곽선 텍셀까지 그림자에 들어갈 것으로 추정(⚠ 미측정, 1텍셀 차이).

## 3.5 Godot 4.4 이하 / stencil을 못 쓸 때
- 대안 A (godot-hd2d 06, V5 영상): 빼고 싶은 물체 재질의 **Roughness = 0**을 표시로 쓰고, 셰이더에서 `texture(normal_tex, uv).a`(roughness)가 0이면 선 없음. 대가: 그 물체의 반사광이 바뀐다.
- 대안 B: 캐릭터를 `ALPHA_CUT_DISABLED`(알파 블렌드)로 바꿔 깊이 버퍼에서 빼기. 대가: 그림자·정렬 동작이 바뀐다 — godot-hd2d 스킬의 스프라이트 설정을 먼저 확인.
