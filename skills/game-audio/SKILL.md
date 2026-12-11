---
name: game-audio
description: Godot 4 HD-2D RPG의 소리를 짠다 — AudioBus 레이아웃(Master/BGM/SFX/UI/Ambience), AudioStreamPlayer/3D 선택과 HD-2D 카메라에 맞춘 3D 감쇠·리스너 배치, AudioStreamRandomizer 피치·볼륨 변주, AudioStreamInteractive/Synchronized/Playlist(4.3+)로 BGM 전환·레이어, 전투 진입·승리 팡파레·필드곡 복귀, 사이드체인 컴프레서 덕킹, Area3D 리버브 구역, 바닥 재질별 발소리, UI 사운드 규칙, 믹싱 기준(LUFS·dBTP 목표, 상대 밸런스, max_polyphony·보이스 한도), 임포트 설정(WAV vs Ogg, 루프 지점), 볼륨 슬라이더 저장(linear_to_db), JRPG 사운드 디자인 원칙. 오토로드 오디오 매니저 GDScript 포함. Use when 사용자가 "사운드", "오디오", "효과음", "BGM", "배경음악", "음악 전환", "전투 음악", "승리 팡파레", "발소리", "UI 소리", "버튼 소리", "볼륨 설정", "볼륨 슬라이더", "오디오 버스", "덕킹", "리버브", "소리가 너무 커/작아", "소리가 겹쳐", "음악이 끊겨", "루프가 튀어", "소리가 반복적이야", "audio bus", "sfx", "mixing"을 말할 때. 타격음의 층 구성(저·중·고 3중, 티어별 값)은 combat-impact 스킬, UI 모션 타이밍은 game-ui-design과 함께 쓴다.
---

# 게임 오디오 (Game Audio)

> Verification: not verified by execution (2026-12-10, 이 머신에 Godot 없음). 코드는 직접 작성했고 실행·파싱하지 않았다. Godot 문서 사이트에 직접 접속할 수 없어 API 이름·기본값은 **검색 요약**으로 확인했다. ⚠는 추론 또는 귀로 조정할 시작값. 상세는 [references/99-uncertainties.md](references/99-uncertainties.md). **2026-12-10 갱신**: Godot 4.7.2(xvfb, Compatibility 렌더러)에서 scripts/ 전체가 오류 없이 로드·컴파일됐고, `tests/smoke/run.sh` 런타임 스모크 통과 — `scripts/audio_manager.gd`(`Audio.self_test()`). 문서 속 코드 조각과 Forward+ 전용 동작은 여전히 실행 검증 안 함.

결과물: 버스 5개로 나뉜 믹스, 전투에 들어가고 나올 때 끊기지 않는 음악, 반복해도 기계적이지 않은 효과음, 재시작해도 유지되는 볼륨 설정, 그리고 "소리 없는 행동"이 없는 게임.

## 원칙 네 줄
1. **모든 소리는 버스를 거친다.** `bus`가 Master인 플레이어가 있으면 볼륨 설정도 덕킹도 그 소리를 놓친다
2. **빈도가 음량을 정한다.** 자주 듣는 소리(커서, 발소리)는 작고 짧게, 드문 소리(필살기, 팡파레)에 예산을 몰아준다 ⚠
3. **반복되는 원샷은 변주한다, UI는 변주하지 않는다.** 전자는 `AudioStreamRandomizer`, 후자는 같은 행동 = 같은 소리
4. **`play()`를 불렀다는 것은 소리가 좋다는 증거가 아니다.** 듣고, 무엇을 들었고 무엇을 못 들었는지 구분해 보고한다

## 진단

| 증상 | 원인 | 고칠 곳 |
|---|---|---|
| 볼륨 슬라이더가 일부 소리에 안 먹힘 | 플레이어 `bus`가 Master | [01](references/01-godot-audio-setup.md) 1.1 |
| `Index p_bus = -1 is out of bounds` | 버스 이름 오타, 레이아웃에 버스 없음 | 01 문서 1.1 |
| 연타하면 앞 소리가 뚝 잘림 | `max_polyphony` 1(기본) | 01 문서 1.5 |
| 전체 공격·다단 히트에서 소리가 터질 듯 커짐 | 같은 스트림이 같은 프레임에 N번 | 01 문서 1.5, `same_sound_gap_ms` |
| 같은 소리가 기계적으로 반복 | Randomizer 없음, 샘플 1개 | 01 문서 1.4 |
| 월드 음원이 어디서나 같은 크기, 좌우가 안 갈림 | 리스너가 먼 카메라에 있음 | 01 문서 1.3 |
| 멀어지면 소리가 먹먹함 | 거리 로우패스(5000 Hz 기본) | 01 문서 1.3 |
| BGM 루프에서 틱 소리, 인트로가 매번 다시 나옴 | 루프 지점·`loop_offset` | 01 문서 1.6 |
| WAV 루프 포인트가 무시됨 | loop_mode를 Forward로 바꿈 | 01 문서 1.6 |
| 전투가 끝날 때마다 필드곡이 처음부터 | 위치 저장 안 함 | [02](references/02-bgm-and-mix.md) 2.3, `push_bgm`/`pop_bgm` |
| 전투 전환이 뚝 끊기거나 박자가 어긋남 | 전환 규칙 없음 | 02 문서 2.2 |
| `switch_to_clip_by_name`이 없다고 나옴 | 리소스에 호출함(재생 객체에 해야 함) | 02 문서 2.2 |
| 타격음이 음악에 묻힘 | 덕킹 없음, 저역 충돌 | 02 문서 2.4, 2.6 |
| 음악이 계속 눌려 펌핑됨 | 컴프레서 release·threshold, 발소리가 소스 버스에 있음 | 02 문서 2.4 |
| 동굴인데 소리가 야외 같음 | 리버브 구역 없음 / 비위치 플레이어라 Area3D가 안 먹음 | 02 문서 2.5 |
| 게임이 다른 게임보다 훨씬 크거나 작음 | 라우드니스 목표 없음 | 02 문서 2.6 |
| 슬라이더 아래쪽 절반이 무음 | dB를 슬라이더에 직접 연결 | 02 문서 2.7 |
| 발소리가 발과 안 맞음, 어디서나 같은 소리 | 타이머 구동, 재질 분기 없음 | [03](references/03-sfx-rules.md) 3.1 |
| 메뉴가 시끄럽고 피곤함 | UI 소리 과다·과대, 코드 포커스 이동에도 소리 | 03 문서 3.2 |
| 웹 빌드에서 이펙트·리버브 구역이 안 먹음 | Sample 재생 방식 | 01 문서 1.2 |

## 공략 순서

| 순서 | 할 일 | 핵심 값 |
|---|---|---|
| 1 | 버스 5개 + 오토로드 매니저 | Master ← BGM, SFX, UI, Ambience |
| 2 | 임포트 정리 | 효과음 WAV 16-bit(3D용 모노), 음악 Ogg + `loop` + `loop_offset`(초) |
| 3 | UI 최소 세트 | 커서·확인·취소·오류·열기/닫기. 변주 없음, 30~250 ms |
| 4 | 반복 원샷을 Randomizer로 | NO_REPEATS, `random_pitch` 1.06~1.12(배율), 볼륨 ±1~2 dB, 샘플 3~6개 |
| 5 | 전투 음악 흐름 | 진입 0.2초 컷 → 팡파레 → 결과 루프 → 필드곡 끊긴 위치에서 1.5초 페이드 인 |
| 6 | 타격음 | 층 구성과 티어 값은 **combat-impact 01 문서 1.7**. 여기서는 버스(SFX)와 변주·동시 재생만 |
| 7 | 발소리 | 접지 프레임 구동, RayCast3D + `surface` 메타, 재질 4~6개 |
| 8 | 월드 음원·Ambience | 리스너를 파티 리더에, `unit_size` 4~6, `max_distance` 25~30, 장소마다 루프 하나 |
| 9 | 덕킹 | BGM에 컴프레서, `sidechain = "SFX"`, threshold -24, ratio 3~4, release 300~400 ms |
| 10 | 리버브 구역, BGM 레이어 | 필요한 장소에만 |
| 11 | 믹스 측정 | -18 LUFS ±2(PC·휴대) / -24(거치형), 피크 ≤ -1 dBTP, Master 리미터 |
| 12 | 볼륨 옵션 | 슬라이더 0~1 → `linear_to_db`, 0이면 mute, `user://audio.cfg` |

## 핵심 규칙
- 턴제 전투의 소리는 비위치 `AudioStreamPlayer`. 3D 플레이어는 월드에 자리가 있는 음원에만. `AudioStreamPlayer2D`는 쓰지 않는다
- 옵션 슬라이더가 버스 볼륨을 통째로 바꾸므로, 믹스 밸런스는 버스 페이더가 아니라 스트림/플레이어 `volume_db`에 둔다
- `random_pitch`는 반음이 아니라 배율이다(1.0 = 변주 없음, 범위 `1/x~x`). 음정 있는 소리·목소리는 1.03 이하
- `attack_us`는 마이크로초(20~2000), `release_ms`는 밀리초. `loop_begin/end`는 샘플, `loop_offset`은 초
- Interactive 전환은 `get_stream_playback() as AudioStreamPlaybackInteractive`에서, 재생을 시작한 뒤에. `CLIP_ANY → CLIP_ANY` 기본 규칙을 꼭 하나 둔다 ⚠
- 일반 전투는 박자를 맞추지 않고 즉시 끊는다. 보스전은 대사 중 인트로 루프 → 플레이어가 대사를 넘기는 순간 마디에 맞춰 보스곡(옥토패스 "Battle Extend")
- BGM 페이드는 히트스톱(`Engine.time_scale`) 중에 시작하지 않는다 ⚠. 같은 소리 간격 판정은 실시간(`Time.get_ticks_msec`)으로
- 발소리·앰비언스가 BGM을 덕킹하면 안 된다. 대사 음성처럼 깊은 덕킹은 컴프레서 대신 `volume_db` 트윈 ⚠
- 일시정지: 월드 SFX는 `PROCESS_MODE_PAUSABLE`, BGM·UI는 `ALWAYS`
- 수치는 시작값이다. 최종 판단은 노트북 스피커와 이어폰 두 가지로 듣고

## 빠른 시작 (Godot 4.3+)
1. [scripts/audio_manager.gd](scripts/audio_manager.gd)를 오토로드 `Audio`로 등록. 버스가 없으면 만들지만, Audio 패널에서 `Master, BGM, SFX, UI, Ambience` 순서로 직접 만들어 `default_bus_layout.tres`에 저장하는 편이 낫다
2. 음악: `Audio.play_bgm(preload("res://bgm/town.ogg"))` — 씬 로드마다 불러도 같은 곡이면 그대로 이어진다
3. 전투: `Audio.push_bgm(battle)` → 승리 `Audio.play_jingle(fanfare, result_loop)` → 결과 닫기 `Audio.pop_bgm()`
4. 효과음: `Audio.play_sfx(hit_randomizer)`, 월드 위치가 있으면 `Audio.play_sfx_at(stream, global_position)`, 메뉴는 `Audio.play_ui(cursor)`
5. 플레이어 씬에 `AudioListener3D`(01 문서 1.3 코드)
6. 옵션 화면: `Audio.set_volume(&"BGM", slider.value)` → 닫을 때 `Audio.save_settings()`
7. 디버그 빌드에서 `Audio.self_test()` 한 번(dB 변환·버스 존재·음소거 확인)
8. 03 문서 3.4 점검 목록을 **직접 들으며** 통과

`audio_manager.gd`가 하지 않는 것: Ambience 구역 전환, 음성 덕킹, 리버브 구역, Interactive 리소스 구성(에디터에서), 등가 전력 크로스페이드(dB 선형 페이드로 대신함).

## Troubleshooting
- 첫 0.1초가 최대 음량 → 볼륨 로드가 타이틀 BGM보다 늦다. 오토로드 `_ready`에서 로드(매니저가 그렇게 한다)
- `get_stream_playback()`이 에러 → 아직 `play()` 전이다
- 박자 전환이 즉시 일어나거나 전혀 안 일어남 → 음원 임포트에 `bpm`/`beat_count`/`bar_beats`가 비어 있다
- 3D 음원이 한쪽 귀로만 들림 → `panning_strength`를 0.5~0.7로, 음원 파일이 모노인지 확인
- 3D 음원이 아예 안 들림 → `max_distance`가 리스너 거리보다 작다. 리스너가 카메라에 있는지 플레이어에 있는지 확인
- 리버브 구역에 들어가도 변화 없음 → 그 소리가 `AudioStreamPlayer`(비위치)이거나 `area_mask`와 Area3D 레이어가 다르다
- 팡파레 뒤에 아무 곡도 안 나옴 → 팡파레 파일에 loop가 켜져 있어 `finished`가 오지 않는다
- 타격음 어택이 뭉개짐 → WAV `compress/mode`를 PCM으로, `edit/trim` 켜기
- 내보낸 빌드에서만 소리가 안 남 → 스트림을 `load()` 문자열 경로로 불러 내보내기에서 빠졌거나, 버스 레이아웃 파일이 프로젝트 설정 경로와 다르다 ⚠

## Source
조사 2026-12-10. **아래 전부 WebSearch 요약으로 읽었다. 원문 페이지는 이 세션의 네트워크에서 열 수 없었다.** 영상 자료는 쓰지 않았다.
- Godot 클래스 레퍼런스(4.3~4.7, stable): AudioStreamInteractive, AudioStreamPlaybackInteractive, AudioStreamSynchronized, AudioStreamPlaylist, AudioStreamRandomizer, AudioStreamPlayer, AudioStreamPlayer3D, AudioEffectCompressor, Area3D, ResourceImporterWAV, ResourceImporterOggVorbis — https://docs.godotengine.org/en/stable/classes/ (예: class_audiostreaminteractive.html)
- Godot 문서 "Importing audio samples" — https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_audio_samples.html
- Godot 문서 "Audio streams"(웹 Sample 재생 제약) — https://docs.godotengine.org/en/4.4/tutorials/audio/audio_streams.html
- 포럼 "How do I switch AudioStreamInteractive clips in code?" — https://forum.godotengine.org/t/how-do-i-switch-audiostreaminteractive-clips-in-code/78954
- 포럼 "Music loops in Godot 4 with no code (WAV loop points + one import setting to watch out for)" — https://forum.godotengine.org/t/music-loops-in-godot-4-with-no-code-wav-loop-points-one-import-setting-to-watch-out-for/145246
- 포럼 "Index p_bus = -1 is out of bounds" — https://forum.godotengine.org/t/index-p-bus-1-is-out-of-bounds/62829 · GDQuest "Volume Slider" — https://www.gdquest.com/library/volume_slider
- 발소리 재질: bugnet.io — https://bugnet.io/blog/how-to-fix-godot-footstep-sound-not-matching-surface-material · 포럼 "Getting Material of object in a 3d scene via raycast" — https://forum.godotengine.org/t/getting-material-of-object-in-a-3d-scene-via-raycast/79706
- 라우드니스: Audiokinetic "Mastering a Game with Wwise, Part 1" — https://audiokinetic.com/en/mastering-a-game-with-wwise-part1 · GANG IESD Mix Reference Levels v03.02 — https://www.audiogang.org/wp-content/uploads/2015/04/IESD-Mix-Ref-Levels-v03.02.pdf · ITU-R BS.2434 — https://www.itu.int/dms_pub/itu-r/opb/rep/R-REP-BS.2434-2018-PDF-E.pdf
- UI 사운드: Microsoft "Sound"(Windows UX guide) — https://learn.microsoft.com/en-us/windows/win32/uxguide/vis-sound · Material Design "Applying sound to UI" — https://m2.material.io/design/sound/applying-sound-to-ui.html · Audiokinetic "Approaching UI Audio from a UI Design Perspective" — https://blog.audiokinetic.com/approaching-ui-audio-ui-design-perspective-1/ · UX Planet "Do's and Don'ts of Sound in UX" — https://uxplanet.org/dos-and-don-ts-of-sound-in-ux-766178f1ae95 · OpenGameArt "JRPG-style UI sounds" — https://opengameart.org/content/jrpg-style-ui-sounds
- 옥토패스 트래블러 음악(니시키 야스노리 "Battle Extend"): Siliconera — https://www.siliconera.com/2018/08/18/octopath-travelers-composer-shares-a-few-thoughts-on-various-music-tracks/ · Kotaku — https://kotaku.com/the-octopath-traveler-musical-cue-i-cant-stop-thinking-1827924426
- 그 밖: Wikipedia "Music of the Final Fantasy series", Game Informer Sea of Stars 사운드트랙 기사(03 문서 3.3에 한 줄씩)
- 확인 못 한 것: [references/99-uncertainties.md](references/99-uncertainties.md)
