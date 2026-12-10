# 99. 확인 못 한 것과 건너뛴 것

## 가장 큰 구멍: PixelLab 공식 문서를 직접 읽지 못했다 ⚠
- 이 세션(2026-12-10)에서 `api.pixellab.ai`, `www.pixellab.ai`는 네트워크 허용 목록 밖(`ENOTFOUND`)이었다. 01 문서의 API 내용은 전부 **WebSearch 요약**(공식 페이지 요약 + 제3자 저장소 요약)이고, 원문 대조를 못 했다.
- 해결: 세션 네트워크에 `api.pixellab.ai`(필요하면 `www.pixellab.ai`)를 허용한 뒤 `https://api.pixellab.ai/v2/llms.txt`와 `/v2/openapi.json`을 읽어 01 문서를 고친다.
- 유료 생성 호출은 한 번도 하지 않았다. 실제 PixelLab 출력물로 후처리 스크립트를 시험하지 않았다(합성 이미지만).

### 항목별
- v2 경로 이름: `create-image-pixflux`만 확인. bitforge·rotate·inpaint·animate-*·estimate-skeleton·8-rotations·캐릭터 생성의 v2 정확한 경로는 미확인.
- 크기 제한 충돌: rotate(공식 API 페이지 요약 "최대 128" vs 제3자 "16~200"), skeleton(공식 "최대 128" vs 제3자 "16~256"), 8-rotations(공식 "참조 최대 168" / 제3자 "32~168"), 캐릭터 생성 16~128과 "16 요청 → 24 캔버스"는 제3자 한 명의 탐침.
- `outline` enum 중 `single color outline`, `selective outline`, `lineless`는 모델 기억. `seed`, `text_guidance_scale`, `isometric`, `oblique_projection`, `coverage_percentage` 같은 그 밖의 파라미터도 있을 수 있으나 확인 못 해 적지 않았다.
- 이미지 인코딩(`{"type":"base64","base64":...}`)과 응답 모양(`image.base64`, 사용 크레딧 필드)은 기억.
- 인페인팅 마스크 형식(흰색=다시 그림? 알파?), rotate의 from/to 파라미터 이름, skeleton 키포인트 형식은 미확인.
- v2의 비동기 작업(작업 ID, 상태 필드, 폴링 간격), 요율 제한, 호출당 크레딧은 미확인. MCP의 "4방향 2~3분, 8방향 3~5분"은 제3자 문서.
- MCP `animate_character`의 인자 이름이 공식 README(`animation=`)와 제3자(`template_animation_id=`, `mode=`)가 다르다.
- MCP ZIP의 폴더 구조·파일 이름 규칙은 미확인 → 03 문서의 파일 이름 규격으로 직접 바꿔야 할 수 있다.
- `view` 추천값(`low top-down`)과 색 수 시작값(12~16)은 추론.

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
