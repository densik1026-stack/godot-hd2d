# 99. 확인하지 못한 것

## 조사 방식의 한계 (2026-12-10)
- 이 세션에서는 `docs.godotengine.org`, `forum.godotengine.org`에 **직접 접속할 수 없었다**(네트워크 허용 목록 밖). Godot 문서·포럼 내용은 전부 **WebSearch가 돌려준 요약**으로 확인했다. 원문 페이지를 열어 읽지 않았다. 다른 글 자료(니시키 발언 보도, 라우드니스, UI 사운드 가이드)도 같다.
- 영상은 보지 않았고 인용하지 않았다.
- 이 머신에 Godot이 없다. `scripts/audio_manager.gd`와 문서의 모든 코드 조각은 **실행·파싱 검증을 하지 않았다.**

## 검색 요약으로 확인한 API (이름·기본값·범위)
AudioStreamRandomizer(`random_pitch` 배율·기본 1.0, `random_volume_offset_db`, `playback_mode`, `add_stream`), AudioStreamPlayer3D(`unit_size` 10, `max_distance` 0, `attenuation_filter_cutoff_hz` 5000·20500이면 꺼짐, `attenuation_filter_db` -24, `panning_strength` 1.0, 기본 감쇠 모델 INVERSE_DISTANCE), `max_polyphony` 기본 1·오래된 것부터 끊김, `playback_type`(실험·웹 Sample), AudioStreamInteractive(`add_transition`, `CLIP_ANY`, from/to/fade 종류), AudioStreamPlaybackInteractive(`switch_to_clip`, `switch_to_clip_by_name`, `get_current_clip_index`), AudioStreamSynchronized(`stream_count`, `set_sync_stream`, `set_sync_stream_volume`, 최대 32), AudioStreamPlaylist(`shuffle`, `loop`, `fade_time` 0.3, 최대 64), AudioEffectCompressor(`sidechain`, `threshold` -60~0, `ratio` 1~48·기본 4, `attack_us` 20~2000, `release_ms` 20~2000·기본 250), Area3D(`audio_bus_override`, `audio_bus_name`, `reverb_bus_enabled`, `reverb_bus_name`, `reverb_bus_amount`, `reverb_bus_uniformity`), WAV/Ogg 임포터(`edit/loop_mode`, `edit/loop_begin`, `edit/loop_end`, `compress/mode`, `loop`, `loop_offset`, `bpm`, `beat_count`, `bar_beats`).

## 기억으로 쓴 것 (이번에 문서로 확인하지 못함)
- 열거형 상수의 정확한 철자: `TRANSITION_FROM_TIME_*`, `TRANSITION_TO_TIME_*`, `FADE_*`, `AUTO_ADVANCE_*`, `PLAYBACK_RANDOM_NO_REPEATS`, `ATTENUATION_*`. `add_transition`의 인자 순서, `set_clip_auto_advance*`, `initial_clip`, `get_clip_name`
- `AudioListener3D.make_current()` / `clear_current()`, `Node3D.global_basis`(4.2 미만에는 없음), `AudioStreamPlayer3D.max_db` 기본 3.0, `area_mask` 기본 1
- `AudioServer`의 `add_bus`, `set_bus_name`, `set_bus_send`, `add_bus_effect`, `get_bus_effect`, `get_bus_effect_count`, `set_bus_effect_enabled`, `set_bus_mute`, `is_bus_mute`
- `AudioEffectHardLimiter`(4.3+)와 `ceiling_db`, `AudioEffectRecord`, `AudioEffectReverb`의 `room_size`/`damping`/`wet`/`dry`
- 임포트 키 `force/mono`, `force/max_rate`, `force/8_bit`, `edit/trim`의 정확한 표기
- `GridMap.local_to_map`, `get_cell_item`, `INVALID_CELL_ITEM`, `MeshLibrary.get_item_name`
- `AudioServer.set_bus_volume_linear`가 들어온 버전(4.4로 추정)

## 동작을 확인하지 못한 것
- AudioStreamInteractive에서 **전환 규칙이 없는 클립 조합**으로 `switch_to_clip`을 부르면 어떻게 되는지. 그래서 `CLIP_ANY → CLIP_ANY` 규칙을 항상 넣으라고 썼다
- 음원에 `bpm`이 0일 때 `NEXT_BEAT` / `NEXT_BAR` 전환의 동작
- `set_sync_stream_volume()`이 **재생 중**에 즉시 반영되는지(02 문서 2.3.1의 트윈 예시가 이것에 의존)
- AudioStreamInteractive 재생 중 `get_playback_position()`의 의미. `push_bgm`/`pop_bgm`의 위치 복귀는 단일 Ogg/WAV 스트림에서만 믿을 것
- 사이드체인 소스 버스가 BGM보다 오른쪽(인덱스가 큼)이어야 한다는 것은 "버스는 마지막 인덱스부터 처리된다"는 기억에 근거한 추론
- `ATTENUATION_INVERSE_DISTANCE`의 설명이 문서 버전마다 다르다(선형/로그). 감쇠 곡선의 실제 모양은 듣고 정할 것
- Area3D의 버스 override·리버브가 "음원이 구역 안에 있을 때" 적용된다는 것과 `area_mask`와 Area3D collision layer의 대응
- `Engine.time_scale`이 오디오 재생 속도에 영향을 주지 않는다는 것, 일시정지 시 PAUSABLE 플레이어가 자동으로 멈춘다는 것
- 24-bit WAV 임포트 실패, "Forward로 바꾸면 내장 루프 포인트 무시"는 포럼 글 한 건의 보고다

## 수치의 성격
- 라우드니스 목표(-24 / -18 / -16 LUFS, -1 dBTP)는 2차 자료(Audiokinetic 블로그, GANG IESD 2015, ITU-R BS.2434) 인용이며 Sony 원문(ASWG-R001)은 보지 못했다. "PC·휴대 겸용은 -18"은 이 스킬의 선택이다
- 01 문서 1.3의 HD-2D 감쇠 값, 1.5의 보이스 수, 02 문서 2.4 컴프레서 시작값, 2.5 리버브 값, 2.6 상대 밸런스 표, 03 문서의 UI 길이·발소리 음량은 **시작값**이다. 검색한 자료들끼리도 수치가 어긋났다. 귀로 조정한다
- 03 문서 3.3의 "추론" 목록은 출처가 없다
