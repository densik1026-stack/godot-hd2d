# 4. 비용 측정과 룩 판단

## 4.1 GPU 비용 재는 법
- 외곽선은 거의 전부 GPU 필레이트(픽셀당 텍스처 14회 + 분기)다. CPU·draw call은 쿼드 1개뿐.
- 측정은 `test_outline.gd`의 `gpu_ms()`와 같은 방식: 
  ```gdscript
  var rid := get_viewport().get_viewport_rid()
  RenderingServer.viewport_set_measure_render_time(rid, true)
  # 10프레임 버린 뒤 120프레임 평균
  var ms := RenderingServer.viewport_get_measured_render_time_gpu(rid)
  ```
  고정 카메라에서 `po.strength = 0` → 측정 → `po.strength = 2` → 측정. 차이가 비용.
- 게임 전체 흐름 측정은 godot-performance 스킬의 `perf_probe.gd`(고정 벤치 경로, p95)로 before/after JSON을 만들고 `frame_ms.p95`를 비교. 한 번에 하나만 바꾼다.
- 실측(2026-12-08, RTX 2070, Godot 4.7.2, test 장면 1280×720, SSAO·Glow·그림자 켬):
  | 경우 | 끔 | 켬(strength 2) | 차이 |
  |---|---|---|---|
  | 원근 풀해상도 | 0.62~0.67 ms | 0.79 ms | +0.12~0.17 ms |
  | 직교 풀해상도 | 0.63 ms | 0.81 ms | +0.18 ms |
  | 1/4 픽셀화 SubViewport(320×180) | 0.145 ms | 0.18 ms | +0.04 ms |
  1회 측정이라 방향만 믿는다. 픽셀 수에 비례하므로 1080p는 약 2.25배, 4K는 9배로 추정(⚠ 미측정). 저사양에서 1ms를 넘으면 Low 티어에서 strength 1 또는 0.
- 줄이는 법(룩 유지 순서): 선 없는 픽셀은 이미 `discard` → `masked` 모드는 stencil 실패 픽셀에서 프래그먼트 자체가 안 돈다 → 해상도 스케일(FSR)·픽셀화가 있으면 저해상도에서 돈다 → 마지막으로 strength 낮추기(룩 변경, 사용자 확인).

## 4.2 셰이더 컴파일 끊김
- 첫 프레임에 쿼드 셰이더가 컴파일된다. 레벨 로딩 중에 `PixelOutline`을 미리 붙여 두고 `strength = 0`으로 숨겼다가 켜면 게임 중 끊김이 없다(⚠ 추론: Godot 4.4+ 파이프라인 사전 컴파일 동작에 따라 다름, godot-performance 03 문서 3.3).

## 4.3 룩 판단: 언제 선이 HD-2D를 해치나
HD-2D의 주인공은 **조명·그림자·DOF가 만드는 깊이감**이다. 외곽선은 형태를 읽히게 하는 보조다. 선이 분위기를 깎는 신호:
| 신호 | 판단 | 조치 |
|---|---|---|
| 스크린샷을 축소했을 때 선이 먼저 보인다 | 과함 | strength 한 단계 낮춤 |
| 틸트시프트로 흐린 원경에도 선이 또렷 | DOF 착시를 깸 | `fade_*`를 DOF far 시작 거리 근처로 |
| 밤·던전에서 선이 어둠보다 진함 | 조명 연출을 덮음 | 밤 프로파일에서 strength 1 이하, `outline_darken`↓ |
| 캐릭터 외곽선보다 건물 선이 진함 | 시선이 배경으로 감 | 배경은 strength 1~2, 캐릭터 텍셀 외곽선은 그보다 진하게 — 캐릭터가 항상 이긴다 |
| 풀·나뭇잎·잔돌에 선이 빽빽 | 노이즈 | 그 재질은 mark 안 함 |
| 모서리마다 블룸 | Glow 충돌 | `highlight_max_luma` |
| 이동 중 선이 기어간다(crawl) | 풀해상도에서 1px 계단은 움직이며 흔들림 | 정상 범위. 거슬리면 `line_px`를 스프라이트 텍셀에 맞추고(같이 흔들려 덜 튐), 원경 페이드 |
- 정하는 순서: 대표 장면 3개(낮 마을, 실내, 밤)를 strength 0·1·2로 찍어 나란히 비교 → 사용자에게 보여 주고 고른다. 숫자만으로 정하지 않는다.
- 우리 게임 출발점 추천(⚠ 실제 장면 미확인): masked, strength 1, `sprite_pixel_size = 0.049`(1080p 2px), fade 40/60m(DOF far 50m), 캐릭터는 `outline_sprite(..., outer=false)`.
