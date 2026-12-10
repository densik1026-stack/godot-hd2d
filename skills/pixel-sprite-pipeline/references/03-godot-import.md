# 3. Godot 4 임포트

> 이 문서의 Godot 프로퍼티 이름은 모델 기억 기준이다(이 세션에서 docs.godotengine.org를 열지 못했고 Godot 실행 파일도 없다). 인스펙터에서 이름이 다르면 99 문서에 적힌 항목부터 의심한다.

## 3.1 시트 규격 (sprite_post.py 출력 그대로)
- 한 칸 = 캔버스 크기(예: 64×64), 칸 사이 여백 0, 칸 안에 사방 1텍셀 이상 빈 테두리(옆 프레임 번짐·텍셀 외곽선용).
- 애니메이션 하나 = 시트 하나(가로 한 줄). 파일 이름: `<캐릭터>_<방향>_<애니>.png` 예 `hero_se_walk.png`. 방향 약자: s, se, e, ne, n, nw, w, sw.
- 거대한 한 장에 전부 몰아넣지 않는다. 애니메이션을 다시 생성할 때 그 시트만 바꾸면 된다.
- 텍스처 한 변 ≤ 4096(안전), 2의 거듭제곱일 필요 없음.

## 3.2 텍스처 임포트 설정 (Import 독)
| 항목 | 값 | 이유 |
|---|---|---|
| Compress > Mode | **Lossless** | VRAM Compressed는 블록 압축이라 팔레트가 깨진다 |
| Mipmaps > Generate | **Off** | 밉맵은 축소 때 색을 섞는다. 원경에서 흐려지고 알파 가장자리가 녹는다 |
| Detect 3D > Compress To | **Disabled** | 기본값이 "VRAM Compressed": 텍스처를 3D(Sprite3D)에서 쓰는 순간 Godot이 자동으로 재임포트해 압축과 밉맵을 켠다. 픽셀 스프라이트가 "어느 날 갑자기 흐려지는" 원인 |
| Process > Fix Alpha Border | On(기본) | 투명 픽셀 RGB를 이웃 색으로 채워 테두리 번짐 방지 |

`.import` 파일의 대응 키: `compress/mode=0`, `mipmaps/generate=false`, `detect_3d/compress_to=0`, `process/fix_alpha_border=true`. 한 장을 맞춘 뒤 Import 독의 Preset > "Set as Default for 'Texture2D'"로 기본값을 바꾸거나, 스프라이트 폴더의 `.import`를 스크립트로 일괄 수정 후 재임포트한다. 환경 텍스처(지형·건물)는 밉맵이 필요하니 폴더를 나눠 적용한다(godot-hd2d 09 문서: 캐릭터만 Nearest).

## 3.3 Sprite3D / AnimatedSprite3D 설정
| 프로퍼티 | 값 | 메모 |
|---|---|---|
| `texture_filter` | `BaseMaterial3D.TEXTURE_FILTER_NEAREST` | 기본은 Linear Mipmap. 프로젝트 설정의 2D 기본 필터는 3D 스프라이트에 적용되지 않는다 — **노드마다** 설정 |
| `pixel_size` | 프로젝트 상수 하나 (pixel-outline 예시 `0.049`) | 3.4 |
| `alpha_cut` | `SpriteBase3D.ALPHA_CUT_DISCARD` | 깊이 버퍼에 쓰고 정렬 문제·DOF 문제 없음, 그림자 가능. 알파가 0/255뿐이어야 깔끔(02 문서 2.1) |
| `alpha_scissor_threshold` | 0.5 | 이진화했으면 어떤 값이든 같다 |
| `centered` / `offset` | `true` / `Vector2(0, H/2 − margin)` | 발이 노드 원점. H=64, margin=1 → `(0, 31)` |
| `billboard` | `BaseMaterial3D.BILLBOARD_FIXED_Y` 또는 프로젝트 방식 | godot-hd2d 01·05 문서를 따른다 |
| `shaded` | 프로젝트 결정 | 켜면 조명을 받아 팔레트 색이 변한다(HD-2D에서는 의도된 효과) |

Sprite3D에 시트를 직접 쓸 때: `hframes = 프레임 수`, `vframes = 1`, `frame`으로 선택.

## 3.4 텍셀 밀도 통일
- 규칙: **게임 안 모든 픽셀 스프라이트의 `pixel_size`가 같다.** 크기를 키우고 싶으면 `scale`이나 `pixel_size`를 건드리지 말고 더 큰 캔버스로 다시 그린다/생성한다. 캐릭터마다 텍셀 크기가 다르면 한 화면에 해상도가 섞여 보인다(04 문서 "혼합 해상도").
- 월드 높이(m) = 그림 높이(px) × `pixel_size`. 예: `pixel_size 0.049`, 키 40px → 1.96m. 반대로 목표 키 1.8m, 캐릭터 그림 36px → `pixel_size = 0.05`.
- 한 곳에 상수로: `const SPRITE_PIXEL_SIZE := 0.049` (오토로드나 공용 스크립트), 모든 스프라이트 생성 코드가 이것을 쓴다. pixel-outline의 `po.sprite_pixel_size`도 같은 값.
- 타격 squash 같은 순간 `scale` 연출은 괜찮다(짧고 의도적). 상시 scale ≠ 1은 금지.
- 화면 픽셀과 텍셀의 정수배 맞춤(지글거림)은 godot-hd2d 05·06 문서.
- 검사 한 줄:
  ```gdscript
  for s in get_tree().root.find_children("*", "SpriteBase3D", true, false):
      assert(is_equal_approx(s.pixel_size, SPRITE_PIXEL_SIZE) and s.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, str(s.get_path()))
  ```

## 3.5 SpriteFrames 자동 생성
`res://sprites/<캐릭터>/` 아래 `hero_se_walk.png` 같은 가로 한 줄 시트들에서 `.tres` 하나를 만든다. 에디터에서 File > Run(EditorScript). ⚠ 실행 검증 안 함.
```gdscript
@tool
extends EditorScript
const DIR := "res://sprites/hero/"
const CELL := Vector2i(64, 64)          # sprite_post.py --canvas 와 같은 값
const LOOPS := ["idle", "walk", "run"]  # 나머지는 한 번 재생

func _run() -> void:
    var sf := SpriteFrames.new()
    sf.remove_animation(&"default")
    for file in DirAccess.get_files_at(DIR):
        if not file.ends_with(".png"):
            continue
        var tex: Texture2D = load(DIR + file)
        assert(tex.get_height() == CELL.y and tex.get_width() % CELL.x == 0, file + ": 시트 크기가 CELL과 안 맞음")
        var anim := StringName(file.get_basename().split("_", false, 1)[1])   # "se_walk"
        sf.add_animation(anim)
        sf.set_animation_speed(anim, 1.0)   # FPS 1 → 프레임 duration이 곧 초(character-animation 03 문서 3.1)
        sf.set_animation_loop(anim, LOOPS.has(String(anim).get_slice("_", 1)))
        for i in tex.get_width() / CELL.x:
            var at := AtlasTexture.new()
            at.atlas = tex
            at.region = Rect2(i * CELL.x, 0, CELL.x, CELL.y)
            sf.add_frame(anim, at, 0.1)     # 기본 100ms. 공격은 프레임별로 고친다
    ResourceSaver.save(sf, DIR + "hero_frames.tres")
```
- 재생: `$AnimatedSprite3D.play(&"%s_%s" % [dir_name, "walk"])`. 방향 이름은 PixelLab 방향 이름을 약자로 매핑한 표 하나로만 변환한다.
- 프레임 길이를 0.1로 일괄로 두지 않는다. 공격은 character-animation 01 문서 1.4의 ms 표를 `set_frame(anim, idx, texture, duration)`으로 넣는다.
- 좌우 반전으로 서쪽을 대체한다면: 애니메이션은 `e_*`만 만들고 `flip_h = true`. `offset.x`가 0이 아니면 반전 때 부호도 뒤집는다.

## 3.6 넣은 뒤 확인
1. 게임 해상도로 실행해 캐릭터 옆에 다른 스프라이트를 세운다 → 픽셀 크기가 같은가.
2. 카메라를 멀리 → 스프라이트가 흐려지면 밉맵/필터(3.2, 3.3).
3. idle ↔ walk ↔ 방향 전환을 반복 → 발이 튀면 기준선(02 문서 2.4) 또는 `offset`.
4. 가장자리에 밝은/어두운 테두리 → 알파 이진화 안 됨 또는 Fix Alpha Border 꺼짐.
5. 그림자가 네모 → `alpha_cut`이 Disabled.
