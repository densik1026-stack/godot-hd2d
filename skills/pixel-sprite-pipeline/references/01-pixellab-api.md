# 1. PixelLab API — 무엇을 어떤 순서로 부르나

> **근거**: 이 문서의 REST 내용은 PixelLab이 배포한 `llms.txt`와 `/v2/openapi.json` 사본을 원문 그대로 대조한 것이다 **[스펙 확인 2026-12-10]**. 표기가 없는 줄은 전부 이 등급이다. 예외만 따로 표시한다:
> - **[추론]** 스펙에 없는, 이 스킬의 판단
> - **[미확인]** 스펙 사본에 없어 확인 못 한 것(주로 MCP 도구 — `api.pixellab.ai/mcp/docs`는 받지 못했다)
>
> 스펙은 배포 때마다 다시 생성된다(`llms.txt`: "generated from the live API on every deploy"). 날짜가 오래됐으면 1.1로 다시 읽는다. 생성 호출은 이 문서를 쓰는 동안 0회 — 아래는 스키마 대조이지 실행 결과가 아니다.

## 1.1 호출 전에 (무료, 필수)
1. 스펙을 읽는다: `https://www.pixellab.ai/llms.txt`(엔드포인트 목록), `https://api.pixellab.ai/v2/openapi.json`(스키마). `llms.txt`의 지시: **"파라미터와 enum 값은 추측하지 말고 OpenAPI 스펙에서 가져와라."**
2. **묻고 생성한다.** `llms.txt`: "Generations spend the account's generations or credits. **Ask the user before running a large batch.**" 이 스킬의 규칙: 방향 8개·애니메이션 묶음처럼 여러 장을 만드는 호출은 **예상 비용(1.8)을 계산해 사용자에게 보여 주고 승인받은 뒤** 실행한다. 한 장 시험도 사용자가 생성을 요청했을 때만.
3. 인증: 모든 요청에 `Authorization: Bearer <token>`. 토큰은 `pixellab.ai/account`. 키를 코드·저장소·채팅에 적지 않는다.
4. 연결 시험(무료): `GET /v2/balance` → `{credits: {usd}, subscription: {status, plan, generations, total}}`.
5. 호스트가 막혀 있으면(`ENOTFOUND`) 세션 네트워크에 `api.pixellab.ai`를 허용해야 한다. 우회하지 않는다.

## 1.2 표면
| 표면 | 주소 | 쓰는 때 |
|---|---|---|
| REST v2 | `https://api.pixellab.ai/v2` | 스크립트로 묶음 생성 |
| MCP 서버 | `https://api.pixellab.ai/mcp` (호스팅형, 설치 없음, 같은 토큰). 도구 문서 `api.pixellab.ai/mcp/docs` | 코딩 에이전트가 대화 중 생성. `llms.txt`가 에이전트에게 권하는 경로 |
| Python SDK | `pip install pixellab`, `pixellab.Client(secret=...)` | 메서드 이름이 경로와 다를 수 있다: `/create-image-pixflux` → `client.generate_image_pixflux`, `/create-image-pixen` → `client.generate_image_pixen` (스펙의 예제 기준) |

## 1.3 동기 / 비동기
- **동기**(응답에 바로 그림): `create-image-pixen`, `create-image-pixflux`, `create-image-bitforge`, `rotate`, `inpaint`, 옛 `animate-with-skeleton`·`animate-with-text`, Cleanup 도구들. 응답 `{image: {type:"base64", base64, format}, usage}`.
- **비동기**(작업 ID): 그 밖의 거의 전부. 응답에 `background_job_id`(애니메이션은 방향당 하나씩 `background_job_ids`). **HTTP 상태 코드로 구분하지 않는다** — `create-character-v3`는 200으로 작업 ID를 준다. 응답 스키마를 본다.
- 폴링: `GET /v2/background-jobs/{job_id}` → `{id, status, created_at, last_response, usage}`. `status`는 `processing` / `completed` / `failed`. 결과는 `last_response`(그림은 `last_response.images` 또는 `.image.base64`). 간격은 5~10초(v3 애니메이션·8회전은 2~5초). 대기 중에는 `last_response.queue_position`, `estimated_wait_seconds`. 취소: `DELETE /v2/background-jobs/{job_id}`.
- 캐릭터는 `GET /v2/characters/{character_id}`의 `status`(`pending`→`completed`/`failed`)로도 본다. 아직 만드는 중이면 ZIP·스프라이트시트가 **423**.
- 오류: 401 토큰, 402 크레딧 부족, 422 검증, 429 동시 작업 수 초과, 529 요율 제한.
- 이미지 입력은 `{"type": "base64", "base64": "...", "format": "png"}`(`base64`만 필수). 로컬 파일을 URL로 넘겨야 하는 엔드포인트는 `POST /uploads` → `upload:<id>`(3일 뒤 삭제).

## 1.4 엔드포인트 지도 (캐릭터 스프라이트에 쓰는 것만)
섹션마다 스펙이 "기본"으로 지정한 것을 먼저 적었다. 스펙은 옛 엔드포인트를 "여전히 동작하고 제거 예정 없음, 새 통합의 출발점은 아님"으로 둔다.

| 하려는 일 | 엔드포인트 | 크기 제한 | 방식 |
|---|---|---|---|
| **재사용할 캐릭터(8방향)** — 스펙의 권장 진입점 | `POST /create-character-v3` | 참조 그림 최대 256×256. 처음부터: `image_size` 32~256(기본 64×64), 정사각형으로 패딩되어 저장 | 비동기 |
| 캐릭터에 애니메이션 | `POST /animate-character` (`/characters/animations`도 같은 요청) | 캐릭터 캔버스를 따름. 커스텀 시작 프레임 최대 256×256 | 비동기, 방향당 작업 1개 |
| 템플릿 뼈대 캐릭터(옛 방식) | `POST /create-character-with-8-directions` / `-4-directions` | `image_size` 16~128 | 비동기 |
| 한 장 → 8방향 | `POST /generate-8-rotations-v3` (기본) | 참조 최대 256×256 | 비동기, 30~180초 |
| 한 장 → 8방향(Pro) | `POST /generate-8-rotations-v2` | `image_size` 32~168, 참조 최대 168×168, 컨셉 아트 최대 1024×1024 | 비동기 |
| 한 장 → 한 방향·시점 | `POST /rotate` | **16×16, 32×32, 64×64, 128×128**(설명문). 스키마 축 범위는 16~200이나 설명문의 네 크기를 쓴다 | 동기 |
| 한 프레임 + 글 → 애니메이션 | `POST /animate-with-text-v3` (기본) | 최대 256×256, `폭×높이×frame_count ≤ 524,288` | 비동기, 30~180초 |
| 긴 애니메이션 | `POST /animate-pixminimax` | 4의 배수 프레임, 최대 40 (animate-character 설명 기준) | 비동기 |
| 포즈로 애니메이션 | `POST /estimate-skeleton` → `POST /animate-with-skeleton-v3`(베타) | 둘 다 최대 256×256. 프레임 3~15 | 추정은 동기(0.1 생성), v3는 비동기 |
| 옛 뼈대 애니메이션 | `POST /animate-with-skeleton` | 16, 32, 64, 128, 256 정사각형 | 동기 |
| 옛 글 애니메이션 | `POST /animate-with-text` | 64×64만 | 동기 |
| 글 → 그림(빠름) | `POST /create-image-pixen` | 한 변 16 이상, **4의 배수**, 최대 넓이 512×512(축 최대 768), 한 변이 32 미만이면 정사각형 | 동기 |
| 글 → 그림(최고 품질) | `POST /generate-image-v2` (Pro) | 스펙 참조 | 비동기 |
| 글 → 그림(옛) | `POST /create-image-pixflux` (`-background`는 같은 인자의 비동기판) | 넓이 최소 32×32, 최대 400×400(축 16~400) | 동기 |
| **참조 그림체로 새 그림** | `POST /generate-with-style-v2` (Pro) | 스타일 그림 1~4장. 출력 크기는 스타일 그림에서 결정(가장 큰 변의 정사각형, 16~512) — `image_size`는 제거됨 | 비동기 |
| 스타일 참조(옛) | `POST /create-image-bitforge` | 최대 넓이 200×200(축 16~200) | 동기 |
| 글 지시로 부분 수정 | `POST /edit-images-v2` (Pro, 기본) | 32×32~512×512, 입력 각 최대 512×512. 여러 장을 일관되게 수정 | 비동기 |
| 마스크 인페인팅 | `POST /inpaint-v3` (Pro) | 32×32~512×512 | 비동기 |
| 마스크 인페인팅(옛) | `POST /inpaint` | 최대 넓이 200×200 | 동기 |
| 내보내기 | `GET /characters/{id}/zip`, `/spritesheet`, `/aseprite`, `/gif` | — | 1.7 |
| 뒷정리(싸다) | `POST /unzoom`, `/correct-pixelart`, `/reduce-colors`, `/remove-background`, `/resize` | 1.9 | 동기 |

스펙의 Inpaint 섹션 안내: "마스크 영역을 직접 지정해야 하는 경우가 아니면 Edit를 써라."

## 1.5 공통 스타일 파라미터 (pixflux 스키마 기준)
| 파라미터 | 값 | 메모 |
|---|---|---|
| `description` | 글 | 필수 |
| `image_size` | `{"width": 64, "height": 64}` | 필수. 제한은 1.4 |
| `no_background` | bool. **기본값이 엔드포인트마다 다르다**: pixflux·pixen·bitforge·inpaint는 `false`, `create-character-v3`·`generate-with-style-v2`·`generate-8-rotations-v2`·`animate-with-skeleton-v3`는 `true` | 캐릭터는 항상 명시적으로 `true`. pixen은 넓이 65,536px(256×256)까지만. pixflux는 넓이 200×200 초과에서 드물게 배경이 남은 채 돌아온다(같은 요금) → 모서리 색을 플러드필로 지운다 |
| `background_removal_task` | `remove_simple_background`(기본) / `remove_complex_background` | 가장자리가 지저분하면 complex |
| `outline` | `single color black outline` / `single color outline` / `selective outline` / `lineless` | "weakly guiding". 우리 게임은 `lineless`(+ Godot 텍셀 외곽선) 또는 `selective outline`(02 문서 2.5) |
| `shading` | `flat shading` / `basic shading` / `medium shading` / `detailed shading` / `highly detailed shading` | pixen에는 없음 |
| `detail` | `low detail` / `medium detail` / `highly detailed` | pixen 기본값은 `highly detailed` → 작은 스프라이트는 낮춰 지정. 옛 캐릭터 엔드포인트의 설명문은 `high detail`이라고 적어 표기가 어긋난다(그쪽은 enum이 아닌 문자열) |
| `view` | `side` / `low top-down` / `high top-down` | 8-rotations-v2 설명: `low top-down` ≈ 20°("RPG에 가장 흔함"), `high top-down` ≈ 35°, `side` = 횡스크롤 눈높이. 캐릭터 엔드포인트 기본값도 `low top-down`. 우리 HD-2D는 `low top-down` [추론: 카메라 각에 맞춰 조정] |
| `direction` | `north` `north-east` `east` `south-east` `south` `south-west` `west` `north-west` | "weakly guiding" — 결과를 02 문서 2.6으로 검수 |
| `init_image`, `init_image_strength` | 그림, 1~999(기본 300) | pixflux·bitforge·rotate·inpaint |
| `color_image` | 그림 | "Forced color palette" — 그림 안의 색을 팔레트로 |
| `text_guidance_scale` | 1~20(기본 8) | 글을 따르는 정도 |
| `seed` | 정수 | 있다. 8-rotations-v3·animate-with-text-v3·skeleton-v3에서는 `0` = 무작위 |
| `isometric`, `oblique_projection` | bool | HD-2D 캐릭터에는 쓰지 않는다 |

Bitforge 추가: `style_image` + `style_strength`(0~100, **기본 0** → 반드시 지정, 50이 균형), `inpainting_image` + `mask_image`, `coverage_percentage`(0~100), `skeleton_keypoints`(16·32·64 외 크기는 품질 저하 경고).

**색 고정 — `target_palette`** (신형 엔드포인트: animate-character, generate-8-rotations-v2, generate-with-style-v2, create-character-with-8-directions의 pro 모드):
```json
{"colors": ["#081820", "#346856", "#88c070", "#e0f8d0"], "name": "Game Boy", "max_colors": 4}
```
`colors`(2~256개 hex)를 주면 **모든 방향의 모든 프레임의 모든 픽셀**이 그 색 중 하나가 된다. `max_colors`(2~64)만 주면 "방향마다 다른 색을 고른다"고 스펙이 경고한다 → **항상 `colors`를 준다.** `sprite_post.py`가 출력하는 `palette` 배열에 `#`만 붙이면 된다. 옛 엔드포인트는 `color_image` + `force_colors: true`.

## 1.6 마스크 형식
- **흰색 = 다시 그릴 곳, 검정 = 보존.** `inpaint`, `inpaint-v3`, `bitforge`, `rotate`(rotate는 `init_image` 필요) 모두 같다. 흑백 그림, 대상 그림과 같은 크기.
- `inpaint`(옛): 필수 `description`, `image_size`, `inpainting_image`, `mask_image`. `text_guidance_scale` 1~10(기본 3).
- `inpaint-v3`: 필수 `description`, `inpainting_image`, `mask_image` — 여기서는 각각 `{"image": {"base64": ...}, "size": {"width", "height"}}` 꼴(크기를 함께 넣는다). `crop_to_mask`(기본 true)가 결과를 마스크 경계로 잘라 가장자리를 지킨다. `context_image`·`bounding_box`는 deprecated.

## 1.7 캐릭터 흐름 (REST, 권장)
1. **기준 장(남쪽) 확정.** `create-image-pixen`으로 뽑거나 직접 그린 것. 02 문서로 후처리해 팔레트를 뽑는다. 스펙: "참조 그림은 남쪽을 봐야 결과가 가장 좋다 — v3 모델이 남향 입력으로 학습됐다."
2. **8방향.** `create-character-v3`에 `reference_image`(남향) + `description`. `n_directions` 8(기본) 또는 4. `view` 기본 `low top-down`. `template_id` 기본 `mannequin`(두 발), 네 발은 `bear`/`cat`/`dog`/`horse`/`lion`. `humanoid`는 template id가 **아니다**. 응답에 `character_id`(즉시)와 `background_job_id`.
   - 이미 그린 방향은 `direction_images`로 넣으면 그대로 쓰이고 나머지만 생성된다(모든 그림이 `reference_image`와 같은 캔버스여야 함). 전부 채우면 생성 없이 가져오기만(0.25 생성).
   - `reference_image`를 빼면 pixen이 글로 남쪽 장을 만든 뒤 회전한다(`outline`·`detail` 사용, 참조 모드에서는 무시). 그림체 통제를 위해 **참조 모드를 쓴다**.
3. **8방향 검수**(02 문서 2.6). 틀린 방향은 손으로 고쳐 `direction_images`로 다시 넣거나 `generate-8-rotations-v3`의 `first_frame` + `direction_images`(최대 6장, `view` 필수).
4. **애니메이션.** `animate-character`에 `character_id` + 아래 중 하나. `directions`로 방향을 고른다. 응답의 `animation_group_id`를 다음 호출에 넘기면 **같은 애니메이션에 방향을 추가**한다.

| `mode` | 넣는 것 | 프레임 | 기본 방향 | 비용(방향당) |
|---|---|---|---|---|
| `template` | `template_animation_id` | 템플릿이 정함 | **모든 방향** | 1 생성. 캔버스 ~100px 초과는 배치당 1(128px 최대 3, 180px 5, 256px는 프레임당) |
| `skeleton-v3`(베타) | `template_animation_id`(+ `motion_adjustments`) 또는 `action_description` | 글 모드 3~15 | — | 2~4 생성, 2~3분. 색이 template보다 캐릭터에 가깝게 유지 |
| `v3` (템플릿 없으면 자동) | `action_description`, `frame_count` 4~16 짝수(기본 8) | 지정 | **남쪽만** | 1.8 |
| `pixminimax`(베타) | `action_description` 또는 `template_action`, `frame_count` 4의 배수 4~40 | 지정 | 남쪽만 | 64×64에서 4/8/16/40프레임 = 1/1/2/6 생성, 1~7분 |
| `pro`(옛) | `action_description` | — | 남쪽만 | 10~25 생성 |

   - `template_action` enum(웹사이트 프리셋, 프레임 수 고정): `walking`·`running`·`full sprinting`(8프레임, v3 또는 pixminimax), `idle breathing`·`punch`·`left punch`·`high kick`·`swoop kick`·`uppercut`(8프레임, pixminimax만), `two punch combo`(16프레임, pixminimax만).
   - `template_animation_id`는 스펙이 앞 10개만 보여 준다(`angry`, `attack`, `attack-back`, `attack-left`, `attack-right`, `backflip`, `bark`, `breathing-idle`, `cross-punch`, `crouched-walking`, …). 전체 목록은 [미확인].
   - `keep_first_frame`(기본 true): v3·pixminimax는 참조 프레임을 0번으로 **붙여서** 저장한다 → `frame_count=8`이 9프레임이 된다. 방향마다 프레임 수를 맞추려면 값을 통일한다.
   - `target_palette.colors`에 프로젝트 팔레트(1.5). `direction_prompts`로 방향별 글 8개를 줄 수 있다.
5. **무료 보조.** 좌우 대칭이면 `POST /characters/{id}/animations/{animation_group_id}/mirror`(`source_direction`: east↔west, south-east↔south-west, north-east↔north-west; 남·북은 불가, 생성 없음). 캔버스 통일은 `POST /characters/{id}/canvas`(여백만 더하거나 뺌, 그림은 확대·자르기 없음, 변은 4의 배수 8~256, **애니메이션은 만들어진 캔버스를 유지**).
6. **내려받기.**
   - `GET /characters/{id}/zip`: `rotations/<direction>.png`, `animations/{animation_type}/{direction}/frame_000.png…`, `metadata.json`(모든 프레임의 키포인트). 낱장 PNG가 필요하면 이것 → `sprite_post.py`의 입력으로 그대로 쓴다.
   - `GET /characters/{id}/spritesheet`: 균일 격자 시트 PNG + 배치 JSON. 0행 = 회전본, 이후 애니메이션-방향마다 한 행. 칸 크기 = 시트에서 가장 큰 프레임, **프레임은 칸 가운데 정렬, 피벗 = 칸 중심**(발이 아니다). 인증 없이 캐릭터 ID만으로 받을 수 있다 → ID를 공개 저장소·로그에 남기지 않는다.
   - 회전본 URL도 공개 주소다(`.../pixellab-characters/{user_id}/{character_id}/rotations/{direction}.png`).

**방향 순서는 엔드포인트마다 다르다 — 인덱스로 가정하지 말고 이름으로 매핑한다.** `generate-8-rotations-v3`: `first_frame_direction`부터 south, south-east, east, north-east, north, north-west, west, south-west. `generate-8-rotations-v2`: South, South-West, West, North-West, North, North-East, East, South-East. 캐릭터 엔드포인트는 방향 이름을 키로 한 dict.

**애니메이션 캔버스는 회전본과 다를 수 있다**("Animations get their own larger canvas when the motion needs room"). PixelLab의 피벗은 칸 중심이므로, 받은 프레임은 반드시 `sprite_post.py --canvas …`로 발 기준 캔버스에 다시 올린다(02 문서 2.4).

## 1.8 비용 (스펙에 적힌 것만)
| 호출 | 비용 |
|---|---|
| `create-character-v3` 참조 모드 | `ceil(w×h×8 / 65536)` 생성 → 64×64 = 1, 128×128 = 2, 256×256 = 8 |
| `create-character-v3` 처음부터 | 1(pixen) + `ceil(s×s×8 / 65536)`, s = max(w, h) |
| `create-character-with-8-directions` | standard 1, pro 10~25 |
| `animate-character` | 1.7의 표. **방향 수만큼 곱한다** |
| `estimate-skeleton` | 0.1 |
| `resize` | 1 |
| `enhance_prompt: true` | +0.05 (pixen 기준) |
| mirror, canvas 변경, import, balance, 내보내기 | 무료 |

`usage` 필드는 `{type: "usd"|"generations", usd, generations}`. 예: walk 8프레임을 8방향 v3로 = 방향당 비용 × 8. 5방향만 만들고 3방향을 mirror하면 3/8이 준다(비대칭 디자인이면 못 쓴다). 묶음 전에 이 계산을 사용자에게 보여 준다(1.1).

## 1.9 PixelLab 쪽 뒷정리 도구 (Cleanup — "생성의 일부 요금")
| 엔드포인트 | 하는 일 | 제한 | 우리 파이프라인에서 |
|---|---|---|---|
| `/unzoom` | 확대된 픽셀아트를 네이티브 격자로 복원. `quantize`: 0 자동, -1 유지, 2~256 | 넓이 256×256 이상, 각 변 32+, 최대 2048×2048. **결과는 불투명**(투명이 흰색에 합성됨) → 뒤에 `/remove-background` | **참조로 넣을 그림이 확대본이면 먼저 이것.** 스펙: "확대된 픽셀아트는 모든 모델을 혼란시키며, 실망스러운 결과의 가장 흔한 원인" |
| `/reduce-colors` | 여러 프레임을 **하나의 공용 팔레트**로 양자화. `num_colors`(2~256) 또는 `palette_image`(최대 256색) 중 하나, `dithering` 기본 `none` | 모든 프레임 같은 크기, 합계 512×512 픽셀분(64×64 16장) | `sprite_post.py`와 같은 일. 로컬 스크립트가 무료·무제한이라 기본은 스크립트 |
| `/correct-pixelart` | 가장자리 정리, 떠돌이·안티에일리어싱 픽셀 제거. 팔레트 단계 없음, 크기 불변, 투명 보존. `strength` 0~1(기본 0.1부터) | 최대 넓이 1024×1024 | 몸 안의 색 고아처럼 스크립트가 못 고치는 것에. 높은 strength는 디테일을 바꾼다 |
| `/remove-background` | 투명 PNG로 | 최대 넓이 400×400 | 배경이 남아 돌아온 경우 |
| `/resize` | 픽셀아트 리사이즈(재생성). 한 번에 50% 축소 / 2배 확대까지 권장 | 원본·목표 넓이 16×16~200×200 | 정수배가 아닌 크기 변경이 꼭 필요할 때만. 1 생성 |

## 1.10 일관성 규칙 요약
1. 기준 장 한 장 → `create-character-v3` 참조 모드 → 같은 `character_id`에 애니메이션. 방향·애니메이션을 글로 따로 생성하지 않는다.
2. 다른 캐릭터를 같은 그림체로: `generate-with-style-v2`에 기준 장 1~4장 + `target_palette.colors`.
3. 팔레트는 `target_palette.colors`(신형) 또는 `color_image`(옛)로 생성 단계에서 고정하고, 그래도 `sprite_post.py --palette`를 거친다.
4. 틀린 한 프레임은 `edit-images-v2` 또는 마스크 인페인팅(흰색 = 고칠 곳)으로. 전체를 다시 뽑지 않는다.
5. `animate-with-text-v3`의 `drift_threshold`: 첫 프레임에서 색이 벗어난 프레임을 보정하는 de-flicker 감도(0 = 모든 프레임 보정).
6. 호출 인자 JSON과 `seed`, `character_id`, `animation_group_id`를 원본 옆에 저장한다.

## 1.11 MCP [미확인]
`https://api.pixellab.ai/mcp`에 같은 토큰으로 연결한다는 것만 스펙으로 확인했다. 도구 이름·인자(`create_character`, `animate_character`, `get_character` 등)는 MCP 도구 문서를 받지 못해 대조하지 못했다. MCP를 쓸 때는 서버가 알려 주는 도구 스키마를 그대로 따르고, 크기·모드·비용은 위 REST 규칙이 같은 백엔드라고 가정하지 말고 도구 설명을 읽는다.
