---
name: pixel-fx
description: 코드로 그리는 픽셀 이펙트를 만들어 Godot 4에 넣는다 — 오픈소스 pixelfx(patch-gg/pixelfx, MIT, 이펙트 244개: 불·폭발·얼음·번개·근접·타격·신성·암흑·상태이상·날씨·UI·화면 전환)의 소스를 받아, 있는 이펙트를 고르거나 색(팔레트)을 바꾸거나 새 이펙트 파일을 써서 "렌더 → 눈으로 보기 → 고치기"를 반복하고, 투명 스프라이트 시트로 구워 SpriteFrames(.tres)로 바꿔 AnimatedSprite3D/2D로 재생한다. 시트에 든 히트 타이밍(예비동작·히트스톱 초)을 combat-impact에 넘긴다. Use when 사용자가 "픽셀 이펙트", "도트 이펙트", "pixelfx", "픽셀FX", "이펙트 만들어줘", "스킬 이펙트", "타격 이펙트 스프라이트", "폭발/불/번개/얼음/힐 이펙트", "이펙트 색 바꿔", "이펙트 시트"를 말할 때. 픽셀이 아닌 부드러운 이펙트·파티클·셰이더는 game-vfx, 타격 순간의 화면 연출은 combat-impact 스킬.
---

# pixel-fx — 코드로 그리는 픽셀 이펙트

> Verification: `scripts/sheet_to_godot.py --selftest` 통과, 만든 `.tres`를 Godot 4.7.2에서 로드해 프레임 수·속도·영역 확인(2026-12-14). **pixelfx의 `node tools/*.mjs`는 이 스킬을 쓴 환경에서 실행이 막혀 돌려 보지 못했다** — 아래 명령·옵션·JSON 구조는 저장소 커밋 `5294518`의 소스(`tools/render.mjs`, `tools/lib/fxlib.mjs`, `docs/AUTHORING.md`)를 읽고 적은 것이다. 처음 쓸 때 1단계 끝의 확인을 꼭 한다.

이펙트가 그림 파일이 아니라 **작은 JS 코드**라서: 프레임 간 색 흔들림이 없고, 색·크기·타이밍을 숫자로 고치고, 같은 시드면 항상 같은 결과가 나온다. AI 이미지 생성(PixelLab)은 캐릭터에, 이것은 이펙트에 쓴다.

## 1. 소스 받기 (프로젝트당 한 번)

게임 저장소 **밖**이나 `.gitignore`된 폴더에 받는다(27MB, 게임에는 구운 PNG만 넣는다).

```bash
git clone https://github.com/patch-gg/pixelfx.git tools/pixelfx   # Node 18+ 필요, npm install 불필요
cd tools/pixelfx && node tools/render.mjs impacts/crit-hit --sheet
```

출력 줄에 만든 파일 경로가 찍힌다: `records/impacts/crit-hit/{contact.png, crit-hit.png, crit-hit.json}`. `contact.png`를 Read로 본다. 안 나오면 Node 버전을 확인한다.

## 2. 고르기 → 색 바꾸기 → 새로 만들기 (이 순서로, 앞에서 되면 멈춘다)

| 단계 | 명령 | 언제 |
|---|---|---|
| 고르기 | `docs/CATALOG.md`를 Grep, `node tools/render.mjs <분류>` (분류 전체의 contact sheet) | 먼저. 244개 중에 있을 확률이 높다 |
| 색 바꾸기 | `--opts '{"palette":["#102","#215","#43a","#8cf","#cff","#fff"]}'` (어두운 색 → 밝은 색) | 모양은 맞고 색만 다를 때. 코드는 안 건드린다. 게임 팔레트(game-polish 06)에서 램프를 가져온다 |
| 좌우·시드 | `--opts '{"flip":true}'`, `--seed 7` | 방향이나 파편 모양이 마음에 안 들 때 |
| 고쳐 쓰기 | `src/fx/<분류>/<이름>.js`를 `my-<이름>.js`로 복사해 숫자 수정 | 크기·개수·길이가 다를 때 |
| 새로 만들기 | `node tools/new.mjs <분류>/<이름>` (`--loop`는 반복형) | 비슷한 것도 없을 때 |

분류: `moves fire explosions water ice lightning scifi melee impacts projectiles spawn arcane holy shadow status nature weather ui pickups transitions critters`.

## 3. 새 이펙트를 만드는 고리

```bash
node tools/new.mjs arcane/my-spell      # 틀 생성 + 1회 렌더
node tools/render.mjs arcane/my-spell   # records/arcane/my-spell/contact.png
node tools/check.mjs arcane/my-spell    # 캔버스 밖으로 샘, 이음매, 시드 없는 난수, 느린 프레임
```

1. **쓰기 전에 `docs/AUTHORING.md`와 기준작 3개**(`melee/sword-slash.js`, `ice/frost-nova.js`, `explosions/small-explosion.js`)를 읽는다. 그리기 API는 거기서만 가져온다(추측 금지).
2. contact sheet를 **Read로 보고**, 가장 나쁜 것 하나만 고치고, 다시 렌더한다. 3~5바퀴. 움직임은 샘플로 안 보이니 `--all`(모든 프레임)이나 `--gif`(ffmpeg 필요)로 본다.
3. 사용자에게는 2~3개 안을 contact sheet로 보여 주고 고르게 한다(`--seed`, 팔레트, 크기만 바꾼 변형).

지킬 계약(AUTHORING.md 요약):
- 좌표 (0,0)은 기준점(발밑·타격점). x 오른쪽, y 아래, 1단위 = 1px. 방향 있는 것은 **오른쪽을 본다**.
- 기본 캐릭터는 24×38px. 우리 캐릭터 크기가 다르면 `meta.size`와 반경을 그 비율로 잡는다(확대해서 쓰면 텍셀이 안 맞는다 — pixel-sprite-pipeline 03).
- 1회성은 `t = duration`에 **아무것도 안 그린다**(마지막 프레임이 빈 화면). 반복형은 이음매 없이.
- `Math.random()`·`Date` 금지, `o.seed`의 `Rng`만. `o.palette`를 `fit(o.palette, n)`으로 받는다.
- Hugo Duprez의 레시피를 옮겨 쓴 파일은 맨 위 2줄 출처 표기를 지우지 않는다.

## 4. Godot에 넣기

```bash
node tools/render.mjs arcane/my-spell --sheet --no-actor --bg none
python3 <이 스킬>/scripts/sheet_to_godot.py records/arcane/my-spell/my-spell.json fx
```

- `--no-actor`: 미리보기용 인형을 뺀다. 시트에는 이펙트만 있어야 한다. (몸 위에 그려지는 이펙트 — 빙결·독 — 는 인형에 칠해지므로 우리 캐릭터에는 셰이더(combat-impact `sprite_flash`)나 다시 만든 것을 쓴다.)
- 변환기는 `my-spell.tres`(SpriteFrames: 프레임별 AtlasTexture, fps, loop)를 만들고 `offset_2d`/`offset_3d`와 `act`(히트 타이밍)를 출력한다. `my-spell.png`와 `.tres`를 `res://fx/`에 복사한다.
- PNG Import: Filter Nearest, Mipmaps 끔, Lossless, Detect 3D 끔(pixel-sprite-pipeline 03과 같다).

```gdscript
# 타격점에 1회 재생하고 스스로 사라진다
func play_fx(frames: SpriteFrames, at: Vector3, offset_3d: Vector2, flip := false) -> void:
	var s := AnimatedSprite3D.new()
	s.sprite_frames = frames
	s.offset = offset_3d                      # 변환기가 출력한 값: 기준점이 at에 오게
	s.flip_h = flip                           # 이펙트는 오른쪽을 본다
	s.pixel_size = 0.01                       # 캐릭터 Sprite3D와 같은 값(텍셀 밀도 통일)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false                          # 불·번개는 조명을 받지 않는다
	add_child(s)
	s.global_position = at
	s.animation_finished.connect(s.queue_free)
	s.play(&"default")
```

- 밝은 이펙트가 Glow를 타게 하려면 `s.modulate = Color(2, 2, 2)`처럼 HDR로 올린다(godot-hd2d 05의 Glow 임계값과 함께).
- 캐릭터 뒤/앞 층이 따로 필요한 이펙트(고리의 뒤쪽 절반)는 시트 한 장에 합쳐져 나온다. 층 분리가 꼭 필요하면 그 이펙트는 두 번 굽지 말고 `sorting_offset`으로 캐릭터 앞에 둔다(godot-hd2d 15).

## 5. 타이밍을 combat-impact에 넘기기

변환기 출력의 `act`(시트 JSON의 `meta.pixelfx.act`)에 `windup`, `recovery`, `hits[{t, freeze}]`가 있다(캐릭터가 있는 이펙트만).

- 캐릭터의 예비동작을 이펙트 시작 **`windup`초 전**에 시작한다(character-animation 01).
- 각 `hits[i].t`초에 `ImpactFx.hit()`을 부르고, 히트스톱 길이는 `freeze`를 출발값으로 쓴다(우리 티어 값 0.08/0.16/0.25와 다르면 **우리 값이 우선**, combat-impact 01).
- 히트스톱 동안 이펙트도 멈춘다: `s.speed_scale = 0` → 끝나면 1.

## 하지 말 것

- 이펙트를 확대(scale)해서 크기 맞추기. 텍셀이 캐릭터와 달라진다. `meta.size`·반경을 고쳐 다시 굽는다.
- pixelfx 저장소 전체를 게임 저장소에 커밋하기. 구운 PNG·`.tres`와, 새로 쓴 이펙트 `.js`(다시 굽기용)만 남긴다.
- `gallery/fonts`의 글꼴 쓰기(MIT가 아니다, `gallery/fonts/NOTICE.md`).
- 안 보고 넘기기. contact sheet를 Read로 본 뒤에만 "됐다"고 한다.

## 라이선스

pixelfx는 MIT(Copyright 2026 Patch, Hugo Duprez). 소스를 고쳐 쓰거나 배포하면 `LICENSE`와 `NOTICE.md`를 함께 둔다. 구운 시트(출력물)를 게임에 넣는 데는 표기 의무가 없지만 크레딧에 적어 주는 것이 예의다.

## Source

- https://github.com/patch-gg/pixelfx 커밋 `5294518` — `README.md`, `NOTICE.md`, `docs/AUTHORING.md` 1~90행, `tools/render.mjs`, `tools/new.mjs` 머리, `tools/lib/fxlib.mjs`의 `spriteSheet`를 읽음. 실행은 못 함.
- 4·5절의 Godot 코드와 `sheet_to_godot.py`는 이 스킬에서 쓴 것이다.
