# 1. PixelLab API — 무엇을 어떤 순서로 부르나

> **신뢰도 주의**: 이 문서를 쓴 세션에서는 `api.pixellab.ai`, `www.pixellab.ai`가 네트워크 허용 목록 밖이라 공식 문서를 **직접 읽지 못했다**. 아래는 WebSearch가 돌려준 요약(공식 페이지 요약 + 제3자 저장소 요약)이다. 표기:
> - **[공식요약]** 공식 페이지(pixellab.ai docs, api.pixellab.ai, pixellab-code 저장소)를 검색 엔진이 요약한 것
> - **[제3자]** 다른 사람의 저장소·스킬 문서(Shilo/pixellab-pip, railstracks/animus-package-pixellab 등)
> - **[기억]** 모델 기억. 가장 약함
>
> 파라미터 이름·범위는 전부 **호출 전에 1.1로 다시 확인**한다. 틀린 파라미터는 422로 거절되지만, 맞는 이름에 틀린 의미로 넣으면 크레딧만 쓴다.

## 1.1 첫 호출 전에 (무료, 필수)
1. 스펙을 읽는다: `https://api.pixellab.ai/v2/llms.txt`(LLM용 요약), `https://api.pixellab.ai/v2/openapi.json`(정확한 스키마) [공식요약: 두 URL 존재]. MCP를 쓰면 `https://api.pixellab.ai/mcp/docs`와 서버의 도움말 도구(`search_help(tool="create_character")` [제3자]).
2. 호스트가 막혀 있으면(`ENOTFOUND`) 세션 네트워크 설정에 `api.pixellab.ai`를 허용해야 한다. 우회하지 않는다.
3. 키는 `Authorization: Bearer <token>` [공식요약]. 키를 코드·저장소·채팅에 적지 않는다(환경 변수나 자격 증명 저장소).
4. 잔액 확인 엔드포인트로 연결만 먼저 시험한다: v1은 `GET /v1/balance` [제3자]. v2 경로는 스펙에서 확인 ⚠.
5. **모든 생성 호출은 크레딧을 쓴다.** 사용자가 생성을 요청했을 때만, 가장 작은 크기 1장으로 시험한 뒤 묶음 생성.

## 1.2 표면 세 가지
| 표면 | 주소 | 쓰는 때 |
|---|---|---|
| REST v2 | `https://api.pixellab.ai/v2` [공식요약] | 스크립트로 묶음 생성. 새 작업의 기본 |
| REST v1 | `https://api.pixellab.ai/v1` — "legacy, deprecated" [공식요약] | 옛 SDK 예제가 가리키는 곳. 새로 쓰지 않는다 |
| MCP 서버 | 저장소 `pixellab-code/pixellab-mcp`, 문서 `api.pixellab.ai/mcp/docs` | Claude가 대화 중 캐릭터 1개를 만들고 애니메이션을 붙일 때 |
| SDK | `pixellab-code/pixellab-python`(`pip install pixellab`), `pixellab-code/pixellab-js` | v1 메서드 이름일 수 있음(`generate_image_pixflux` vs v2 `create-image-pixflux`) ⚠ |

## 1.3 엔드포인트 지도 (v2 기준, 경로 이름은 스펙으로 재확인)
| 하려는 일 | 엔드포인트 | 알려진 제한 | 근거 |
|---|---|---|---|
| 글 → 이미지(중~큰 크기) | `POST /create-image-pixflux` (v1: `/generate-image-pixflux`) | 넓이 32×32 이상, 최대 400×400. 요금제별 상한: 무료 200×200, tier1 320×320, tier2+ 400×400 | 공식요약 |
| 참조 그림의 **스타일을 따라** 생성 | Bitforge (`/create-image-bitforge` ⚠, v1 `/generate-image-bitforge`) | 최대 넓이 200×200 | 공식요약 |
| 한 장 → 다른 방향/시점 | rotate (`/rotate`) | 공식 API 페이지: 최대 128×128. 제3자: 16~200 — **충돌** | 공식요약 / 제3자 |
| 8방향 한 번에(Pro) | 8-rotations (UI 이름 "Create 8-directional sprite (Pro)") | 3×3 격자(8방향 + 가운데 참조). 회전 방식의 참조는 **한 방향 한 장, 최대 168×168**. 제3자: 32~168 | 공식요약 / 제3자 |
| 캐릭터 객체(4/8방향 + 애니메이션 묶음) | create-character-with-4/8-directions ⚠, MCP `create_character` | 제3자 탐침: 16~128. 16×16 요청 → 24×24 캔버스(요청 크기 ≠ 결과 캔버스) | 제3자 |
| 뼈대 애니메이션 | `/animate-with-skeleton`(legacy), v3 skeleton(신규 권장 [제3자]), `/estimate-skeleton` | 공식 API 페이지: 최대 128×128. 제3자: 16~256 — **충돌**. legacy는 뼈대 포즈 3개로 4프레임 창 [제3자] | 공식요약 / 제3자 |
| 글 → 애니메이션 | `/animate-with-text` | v1은 64×64 고정 [제3자] | 제3자 |
| 프레임 사이 채우기 / 애니 편집 / 의상 옮기기 | Interpolate, Edit animation, Transfer outfit | 이름만 확인 | 공식요약 |
| 인페인팅 | `/inpaint`, Pro 인페인트, `inpaint-pixpatch-v2`(패치 방식) | 마스크 형식 미확인 ⚠ | 공식요약 |

## 1.4 pixflux 파라미터 (이름은 v1 문서·SDK 예제 요약 기준)
| 파라미터 | 값 | 메모 | 근거 |
|---|---|---|---|
| `description` | 글 | 방향·시점은 전용 파라미터로, 글에는 대상만 | 공식요약 |
| `image_size` | `{"width": 64, "height": 64}` | 넓이 규칙이 축별 최소(16)보다 우선: 16×16은 422 [제3자] | 공식요약 |
| `no_background` | bool, **기본 false** [제3자] | 캐릭터·소품은 항상 `true`. 안 넣으면 배경이 칠해져 나온다 | 공식요약 |
| `outline` | `"single color black outline"` 외. `"single color outline"`, `"selective outline"`, `"lineless"` [기억 ⚠] | 우리 게임은 selout: `selective outline`이 있으면 그것, 없으면 02 문서 2.5로 후처리 | 공식요약(첫 값만) |
| `shading` | `flat shading` / `basic shading` / `medium shading` / `detailed shading` / `highly detailed shading` | 작은 스프라이트(≤48px)는 basic~medium. 높을수록 색 수·노이즈 증가 | 공식요약 |
| `detail` | `low detail` / `medium detail` / `highly detailed` | 위와 같음 | 공식요약 |
| `view` | `side` / `low top-down` / `high top-down` | HD-2D(낮은 각도 카메라)는 `low top-down`부터 ⚠ 추론 | 공식요약(rotate 문서) |
| `direction` | `north` `north-east` `east` `south-east` `south` `south-west` `west` `north-west` | "weakly guiding" — 약한 유도일 뿐, 결과를 02 문서 2.6으로 검수 | 공식요약 |
| `init_image`, `init_image_strength` | base64 그림, 1~999 | 대략 고정한 프레임을 출발점으로 | 공식요약 |
| `color_image` | base64 그림 | **강제 팔레트**. 프로젝트 팔레트 PNG를 넣으면 색 흔들림이 생성 단계에서 준다. 그래도 02 문서 양자화는 한다 | 공식요약 |
| `seed` | 정수 ⚠ | 스키마 발췌에서 못 찾음(UI에는 있음) | 미확인 |

Bitforge 추가: `style_image`, `style_strength` [공식요약: JS SDK 예제의 `styleImage`, `styleStrength`]. 이미지 인코딩은 `{"type": "base64", "base64": "..."}` 꼴 [기억 ⚠], 응답은 `image.base64` + 사용 크레딧 [기억 ⚠].

## 1.5 일관성 — 캐릭터 하나를 같은 그림체로
1. **기준 한 장**을 먼저 확정한다(남쪽 또는 남동, idle). 이 장을 02 문서로 후처리해 팔레트를 뽑는다 → 프로젝트 팔레트.
2. 나머지 방향은 **새 글 생성이 아니라** 기준 장에서 rotate / 8-rotations로 만든다. 글로 8번 따로 생성하면 옷·비율·색이 매번 달라진다.
3. 다른 캐릭터를 같은 그림체로: Bitforge `style_image`에 기준 장 + `color_image`에 프로젝트 팔레트.
4. 애니메이션은 방향별 기준 장을 참조로(skeleton 또는 캐릭터 객체의 animate). 한 프레임만 틀리면 그 프레임만 인페인팅.
5. 공식 Rotate 문서의 권장 흐름 [공식요약]: "대략 고정한 프레임을 init image로 새 프레임을 생성하고, **바뀌면 안 되는 부분은 인페인팅으로 얼린다**."
6. 모든 호출에서 `outline`·`shading`·`detail`·`view`·크기를 **같은 값**으로. 호출 인자를 JSON으로 저장해 재생성할 수 있게 한다.

## 1.6 MCP 캐릭터 흐름 (대화형)
- `create_character(description=..., n_directions=8)` → 즉시 작업 ID 반환. 4방향 2~3분, 8방향 3~5분 [제3자]. 전체 인자 [제3자]: `description, body_type("humanoid" 기본 | "quadruped" + template 필요: bear/cat/dog/horse/lion), template, n_directions(4|8), proportions, size, outline, shading, detail`. Pro 8방향은 최대 128px [제3자].
- `get_character(character_id)` 를 완료될 때까지 폴링 → 상세, **방향별 그림 URL, 애니메이션 목록과 상태, 대기 작업, ZIP 다운로드 링크** [공식요약]. 다운로드 경로 꼴: `/mcp/characters/{id}/download` [제3자].
- `animate_character(character_id, animation="walk")` [공식요약: 공식 README]. 제3자 문서는 `template_animation_id="walk-8-frames", mode="template"`와 `mode="pixminimax"`를 적는다 — 인자 이름이 버전마다 다름 ⚠. 템플릿 ID 목록은 `get_character` 응답에서 본다(전용 목록 엔드포인트 없음 [제3자]).
- 프레임 수 [제3자]: v3 모드 짝수 4~16, pixminimax 4의 배수 4~40(기본 8). 템플릿 모드는 기본으로 **모든 방향**, 커스텀 모드는 **남쪽만** → 방향 수만큼 작업·크레딧이 곱해진다. 방향당 30~60초, pixminimax 1~7분.
- 8방향 순서(이름으로 매핑, 인덱스로 가정하지 말 것): south, south-east, east, north-east, north, north-west, west, south-west [제3자]. 4방향: south, west, east, north.

## 1.7 크레딧 아끼는 순서
1. 32~64px 한 장으로 글·옵션을 먼저 맞춘다 → 2. 기준 장 확정 → 3. 8방향 → 4. idle·walk만 → 5. 게임에서 본 뒤 공격·스킬.
- 좌우 대칭 캐릭터는 서쪽 3방향을 동쪽의 좌우 반전으로 대체할 수 있다(Godot `flip_h`). 한 손 무기·비대칭 머리·그림자 방향이 뒤집히므로 주인공급은 8방향 다 만든다 ⚠ 일반 관행.
- 실패작도 지우지 말고 인자 JSON과 함께 둔다. 같은 실패를 다시 사지 않는다.
