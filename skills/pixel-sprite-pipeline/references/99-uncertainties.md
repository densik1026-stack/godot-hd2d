# 99. 확인 못 한 것과 건너뛴 것

## PixelLab
- 2026-12-10에 공식 `llms.txt` 전문과 `/v2/openapi.json`에서 뽑은 경로·스키마로 01 문서를 대조했다. 초안의 [제3자]/[기억]/충돌 항목은 스펙 기준으로 확정했고, 스펙에 없는 것은 지웠다.
- **유료 생성 호출은 한 번도 하지 않았다.** 01 문서는 스키마 대조이지 실행 결과가 아니다. 실제 PixelLab 출력물로 `sprite_post.py`를 시험하지 않았다(합성 이미지만).
- 스펙은 배포 때마다 다시 생성된다. 01 문서의 날짜가 오래됐으면 다시 읽는다.

### 스펙으로 확정된 것(초안에서 바뀐 점)
- 권장 진입점은 pixflux·rotate가 아니라 `create-character-v3` → `animate-character`. pixflux·bitforge·rotate·inpaint·animate-with-skeleton·animate-with-text는 옛 엔드포인트(동작하나 새 통합의 출발점은 아님).
- 크기 충돌 해소: rotate는 16/32/64/128, 옛 skeleton은 16/32/64/128/256, 8-rotations-v2는 32~168(참조 최대 168), 8-rotations-v3·v3 캐릭터·v3 애니메이션은 최대 256.
- `outline` enum 네 값, `seed`, 이미지 인코딩(`{type:"base64", base64, format}`), 마스크(흰색 = 다시 그림), 작업 폴링(`/background-jobs/{id}`, `processing`/`completed`/`failed`) 모두 확인.
- 초안의 "요금제별 상한(무료 200×200, tier1 320×320…)", "16×16 요청 → 24×24 캔버스"는 스펙에 없어 지웠다.

### 아직 모르는 것 ⚠
- **MCP 도구**: 서버 주소와 인증만 확인. 도구 이름·인자·비용은 `api.pixellab.ai/mcp/docs`를 받지 못해 미대조.
- `template_animation_id` 전체 목록: 스펙이 앞 10개만 보여 주고 `...`로 끊는다.
- `/rotate`의 크기: 설명문은 네 가지 정사각형, 스키마 축 범위는 16~200. 설명문을 따랐다. 그 사이 크기가 실제로 거절되는지는 호출해 봐야 안다.
- `detail` 값 표기가 엔드포인트마다 다르다(`highly detailed` enum vs 옛 캐릭터 엔드포인트 설명문의 `high detail`). 캐릭터 v3는 enum이 아닌 문자열이라 틀려도 422가 안 날 수 있다.
- 호출당 실제 USD, 요금제별 동시 작업 한도, 429/529의 대기 시간.
- ZIP의 `{animation_type}` 폴더 이름 규칙과 `metadata.json` 필드, 스프라이트시트 JSON의 정확한 키 → 03 문서의 파일 이름 규격으로 옮기는 스크립트는 실제 ZIP을 받아 보고 쓴다.
- 스펙에서 읽지 않은 엔드포인트: `generate-image-v2`, Pro Flash 계열, `create-character-pro`, `create-character-state`, 장비(equipment), 오브젝트, 타일·맵·UI·오디오.
- `view: low top-down`이 우리 카메라 각에 맞는지(스펙은 약 20°라고만 한다), 색 수 시작값(12~16)은 추론.

## Godot
- Godot 실행 파일이 없어(`which godot` 없음) 03 문서의 EditorScript와 검사 코드는 **실행 검증 안 함**.
- 03 문서의 프로퍼티·임포트 키 이름은 기억 기준(문서 사이트를 열지 못함). 특히 다시 볼 것: `.import`의 `detect_3d/compress_to`, `compress/mode` 숫자 값, `SpriteFrames.add_frame`/`set_frame`의 인자 순서, `DirAccess.get_files_at`이 내보낸 빌드에서 `.png` 대신 `.import`만 보이는 점(EditorScript에서는 무관).
- `alpha_cut = DISCARD` + `shaded`일 때 그림자·DOF 동작은 pixel-outline 03 문서의 설명을 따랐고 따로 측정하지 않았다.
- 실제 게임 프로젝트에는 적용해 보지 않았다.

## 스크립트(sprite_post.py)의 한계
- 검증: `--selftest`(합성 3프레임: 색 흔들림 ±3, 반투명 가장자리, 고아 픽셀, 팔 뻗은 프레임, 4배 확대본, 시트 왕복)와 Bilinear로 뭉갠 합성 4프레임 CLI 실행. Pillow 13.0.0, Python 3.
- `pixel_scale`은 그림 전체가 균일하게 확대된 경우만 잡는다. **부분 혼합 해상도는 못 잡는다.**
- 색 거리는 RGB 유클리드(지각 균등 아님). 어두운 색끼리 과하게 합쳐지면 `--merge`를 낮추거나 `--palette`로 직접 지정.
- 몸 안의 색 고아, 2px 외곽선, 깨진 계단은 고치지 않는다.
- 발 중앙은 "맨 아래 2줄"이라 한 발을 든 프레임(`each` 모드)에서는 디딘 발 쪽으로 치우친다 → 애니메이션은 `group`.
- 순수 Python 루프라 큰 시트(수백 프레임 × 128px)에서는 수 초~수십 초.

## 건너뛴 것
- 타일셋·맵 생성(PixelLab의 tileset/map 도구): 이 스킬은 캐릭터·소품 스프라이트만.
- Aseprite 연동(.aseprite 임포트 플러그인), 노멀맵 생성.
- YouTube 영상은 찾지도 인용하지도 않았다.
