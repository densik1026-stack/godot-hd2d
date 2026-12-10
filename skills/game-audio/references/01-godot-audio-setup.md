# 01. Godot 4 오디오 구조: 버스, 플레이어, 3D 감쇠, 변주, 임포트

표기: [D]=Godot 클래스 레퍼런스/튜토리얼(검색 요약으로 확인), [F]=포럼·커뮤니티 글, ⚠=추론 또는 시작값(귀로 조정). 출처 목록은 SKILL.md Source.

## 1.1 버스 레이아웃

```
Master ← BGM        (음악. 덕킹 컴프레서가 여기에)
       ← SFX        (전투·월드 효과음. 덕킹의 사이드체인 소스)
       ← UI         (커서·확인·취소. 리버브·덕킹 없음, 일시정지 중에도 재생)
       ← Ambience   (바람·강·군중 루프. 구역 전환 때 크로스페이드)
       ← Reverb_*   (구역 리버브 전용. 02 문서 2.5, 필요할 때만)
```
- Audio 패널(에디터 하단)에서 만들면 `res://default_bus_layout.tres`에 저장된다. 이름이 코드와 한 글자라도 다르면 `AudioServer.get_bus_index()`가 **-1**을 돌려주고 `Index p_bus = -1 is out of bounds`가 난다 [F]
- 버스 순서는 `Master, BGM, SFX, UI, Ambience`. ⚠ send는 자기보다 왼쪽 버스로만 가능하고, 사이드체인 소스(SFX)는 BGM보다 오른쪽에 둔다(99 문서)
- **옵션 슬라이더는 이 버스의 볼륨을 통째로 바꾼다.** 그러므로 믹스 밸런스를 이 버스 페이더에 넣지 말 것. 밸런스는 스트림/플레이어 `volume_db`에 두고 버스는 0 dB로 남긴다(02 문서 2.7)
- Master 맨 끝에 리미터 하나(02 문서 2.6)

## 1.2 어떤 플레이어 노드를 쓰나

| 소리 | 노드 | 이유 |
|---|---|---|
| BGM, 징글, UI, 대사 블립 | `AudioStreamPlayer` | 위치 없음 |
| **턴제 전투의 타격음·스킬음** | `AudioStreamPlayer` | 화면이 고정이고 모두 화면 안에 있다. 위치 감쇠는 타격을 약하게 만들 뿐 ⚠ |
| 월드의 고정 음원(강, 모닥불, 분수, 대장간, 문) | `AudioStreamPlayer3D` | 걸어가면 가까워지는 느낌이 HD-2D 디오라마감의 일부 |
| 적·NPC 발소리, 필드 상호작용 | `AudioStreamPlayer3D` 또는 매니저의 `play_sfx_at` | |
| 플레이어 본인 발소리 | `AudioStreamPlayer` | 리스너가 플레이어 위에 있으니 위치 계산이 무의미 |
| `AudioStreamPlayer2D` | 쓰지 않는다 | 2D 캔버스 좌표 기준. 3D 월드의 Sprite3D에는 맞지 않음 |

- 3D에 넣는 음원은 **모노**로(임포트 `force/mono`). 스테레오 파일은 좌우 패닝이 흐려진다 ⚠
- 웹 내보내기: 기본 재생 방식이 Sample이라 버스 이펙트·Area3D 버스 라우팅 일부가 동작하지 않는다 [D]. 필요한 플레이어만 `playback_type = Stream`(실험 기능)으로, 또는 프로젝트 설정 `audio/general/default_playback_type`

## 1.3 HD-2D에서 3D 감쇠 설정

문제: 리스너는 기본이 현재 `Camera3D`다. HD-2D 카메라는 캐릭터에서 떨어져 비스듬히 내려다보므로, 화면 속 모든 음원이 리스너에서 비슷한 거리·비슷한 방향이 된다 → 거리 감쇠도 좌우 패닝도 거의 안 생긴다.

해결: **리스너를 파티 리더 위치에, 방향은 카메라와 같게.** ⚠ (우리 구성, 실행 검증 안 함)
```gdscript
# 플레이어 씬에 AudioListener3D를 자식으로 두고 top_level = true
@onready var ears: AudioListener3D = $AudioListener3D
func _ready() -> void:
	ears.make_current()
func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	ears.global_transform = Transform3D(cam.global_basis, global_position + Vector3.UP)
```
컷신에서 카메라가 플레이어를 떠나면 `ears.clear_current()`로 카메라 리스너로 돌린다.

`AudioStreamPlayer3D` 값 (기본값은 [D], 권장값은 ⚠ 시작값):

| 프로퍼티 | 기본 | HD-2D 시작값 | 메모 |
|---|---|---|---|
| `attenuation_model` | `ATTENUATION_INVERSE_DISTANCE` | 그대로 | 완전히 끄려면 `ATTENUATION_DISABLED`(패닝만 남김) |
| `unit_size` | 10.0 | 4~6 | 클수록 멀리까지 들린다. 화면 가로 절반쯤(m) |
| `max_distance` | 0.0 (끔) | 25~30 | 0보다 클 때만 작동, 그 거리에서 **선형으로** 완전히 끊긴다. 화면 밖 음원 정리용 |
| `max_db` | 3.0 | 0.0 | 음원 바로 위에 섰을 때 튀는 것 방지 |
| `panning_strength` | 1.0 | 0.5~0.7 | 화면 안 2~3 m 옆 음원이 한쪽 귀로 쏠리지 않게 |
| `attenuation_filter_cutoff_hz` | 5000.0 | 20500(끔) | 거리 로우패스. 미니어처 스케일에서는 먹먹해지기만 한다. 20500이면 꺼짐 [D] |
| `attenuation_filter_db` | -24.0 | — | 위를 끄면 무관 |
| `area_mask` | 1 | 리버브 Area3D 레이어 | 02 문서 2.5 |
| `doppler_tracking` | 꺼짐 | 꺼짐 | |

확인법: 음원 하나(모닥불 루프) 옆에서 화면 끝까지 걸어가며 ①음량이 서서히 줄고 ②좌우가 화면 위치와 일치하고 ③화면 밖 한 화면쯤에서 사라지는지 듣는다.

## 1.4 AudioStreamRandomizer: 피치·볼륨 변주

반복되는 모든 원샷(발소리, 타격, UI 커서 제외 대부분)은 `AudioStreamRandomizer` 리소스로 감싼다. 플레이어의 `stream`에 넣으면 `play()`마다 하나를 뽑는다.

| 프로퍼티 | 값 | 메모 |
|---|---|---|
| `playback_mode` | `PLAYBACK_RANDOM_NO_REPEATS` | 같은 샘플 연속 금지. 샘플이 1개면 항상 그것만 [D] |
| `random_pitch` | 발소리 1.08~1.12, 타격 1.06~1.1, 목소리·음정 있는 소리 1.0~1.03 | **배율**이다(반음 아님). 1.0=변주 없음, 범위는 `1/x ~ x` [D]. 1.1 ≈ ±1.65반음 |
| `random_volume_offset_db` | 1~2 | 위아래로 최대 이 값 [D] |
| `add_stream(index, stream, weight=1.0)` | `-1`이면 끝에 추가 | weight가 클수록 자주 |

- 샘플 수: 발소리 4~6개, 타격 3~4개, 그 밖 2~3개 ⚠. 1개뿐이면 피치만으로는 금방 들킨다
- 4.0 문서에는 `random_volume_offset_db` 기본이 5.0으로 적혀 있었다(현재 0.0). 값을 직접 넣을 것
- 개발 브랜치 문서에는 `random_pitch_semitones`가 있다(서로 연동). 4.3~4.6에서는 `random_pitch`만 쓴다
- combat-impact 01 문서 1.7의 3중 타격음(저·중·고)은 **층마다 Randomizer 하나**로 만들면 `pitch_scale = randf_range(...)` 줄이 필요 없다. 층 구성·티어별 값은 그쪽 문서를 따른다
- UI 소리는 변주하지 않는다(03 문서 3.2). 같은 행동 = 같은 소리

## 1.5 동시 재생 수: max_polyphony와 보이스 한도

- `max_polyphony` 기본 **1**: 재생 중에 다시 `play()`하면 앞 소리가 잘린다. 한도를 넘으면 가장 오래된 소리부터 끊는다 [D]
- 한 노드에서 겹쳐 울려야 하면(연타, 빠른 커서 이동) 3~4로. 무한정 올리지 말 것 — 같은 소리 N개가 겹치면 +6 dB씩 커지고 위상이 뭉친다
- 같은 스트림이 **같은 프레임에 여러 번**(다단 히트, 전체 공격) 불리면 한 번만 내거나 20~60 ms씩 어긋나게 한다. `audio_manager.gd`의 `same_sound_gap_ms`(50)가 첫 번째 방식
- 전체 한도 ⚠ 시작값: 평면 SFX 12, 3D SFX 8, UI 4, BGM 2(크로스페이드용). 프로파일러 Audio 항목이 아니라 **귀로** 뭉침을 판단
- 압축 음원(Ogg/MP3)을 수십 개 동시에 틀면 모바일·웹에서 CPU 부담 [D] → 원샷은 WAV

## 1.6 임포트 설정

| 용도 | 포맷 | 임포트 설정 |
|---|---|---|
| 짧고 반복되는 효과음 | **WAV** 16-bit, 44.1 kHz, 3D용은 모노 | `compress/mode`: 4.3+ 기본은 Quite OK Audio(손실, 가벼움). 타격·UI처럼 어택이 중요한 소리가 뭉개지면 PCM으로 |
| BGM, 긴 앰비언스, 음성 | **Ogg Vorbis** | `loop`, `loop_offset`, (인터랙티브 음악이면) `bpm` / `beat_count` / `bar_beats` |
| CPU가 빠듯한 플랫폼의 긴 음원 | MP3 | Ogg보다 디코딩이 가볍다 [D] |

근거 [D]: WAV는 재생 비용이 낮아 수백 개 동시 재생도 괜찮고 용량이 크다. Ogg/MP3는 작지만 CPU를 더 쓴다.

**WAV 루프**
- `edit/loop_mode`: Detect From WAV(기본) / Disabled / Forward / Ping-Pong / Backward. `edit/loop_begin`, `edit/loop_end`는 **샘플 단위**, `loop_end = -1`이면 파일 끝 [D]
- 함정 [F]: DAW에서 WAV에 루프 포인트(smpl 청크)를 넣었다면 **Detect From WAV로 둔다.** Forward로 바꾸면 파일 안의 포인트를 무시하고 처음부터 끝까지 돈다(begin/end를 직접 넣지 않는 한)
- 함정 [F]: 24-bit WAV가 안 열렸다는 보고(4.7). 16-bit로 내보낸다
- IMA ADPCM은 탐색 불가, Forward 루프만 [D] → 쓰지 않는다
- `force/max_rate`로 원본을 두고 샘플레이트만 낮출 수 있다. `force/8_bit`는 쓰지 말 것 [D]
- `edit/trim`(앞뒤 무음 제거)은 효과음에 켠다. 앞 무음 10 ms도 타격 타이밍을 흐린다 ⚠

**Ogg 루프 (인트로 + 루프 한 파일)**
- `loop = true`, `loop_offset` = 인트로 길이(**초**). 끝에 닿으면 그 지점으로 돌아간다. 0이면 전체 반복 [D]
- 루프 끝은 "파일 끝" 또는 `beat_count`가 가리키는 마지막 박의 끝 [D]. 그러므로 파일을 루프 끝 지점에서 정확히 자르거나(리버브 꼬리는 루프 머리에 미리 섞어 넣음), `bpm`+`beat_count`를 넣고 꼬리를 파일에 남긴다
- `loop_offset` 계산: `인트로 마디 수 × bar_beats × 60 / bpm`. 예: 120 BPM 4/4에서 인트로 4마디 = 8.0초
- Advanced Import Settings 창에서 재임포트 없이 루프 미리듣기가 된다 [D]
- 런타임에서 바꾸려면 `AudioStreamOggVorbis.loop` / `.loop_offset`, `AudioStreamWAV.loop_mode` / `.loop_begin` / `.loop_end`

**루프 이음매 점검**: 루프 지점 2초 전으로 `play(pos)` 해서 넘어가는 순간을 듣는다. 클릭이 나면 자른 지점이 제로 크로싱이 아니거나, 꼬리가 잘린 것이다.
