# 02. BGM 전환·레이어, 덕킹, 리버브 구역, 믹싱 기준, 볼륨 저장

표기: [D]=Godot 클래스 레퍼런스(검색 요약으로 확인), [F]=포럼, [N]=니시키 야스노리 발언 보도, [L]=라우드니스 자료, ⚠=추론 또는 시작값.

## 2.1 세 가지 4.3+ 스트림 중 무엇을 쓰나

| 필요 | 리소스 | 핵심 |
|---|---|---|
| 곡 A → 곡 B를 **박자·마디에 맞춰** 넘기기, 인트로 → 루프, 전투 → 승리 | `AudioStreamInteractive` | 클립 + 전환 표 |
| 같은 곡의 **층**을 켜고 끄기(마을 낮/밤 악기, 위기 시 타악기 추가) | `AudioStreamSynchronized` | 여러 스트림을 같은 시각에 동시 재생 |
| 곡 목록을 순서대로/섞어서(마을 주점, 크레딧) | `AudioStreamPlaylist` | 자동 넘김 + 페이드 |
| 그냥 다른 곡으로 페이드 | 플레이어 2개 크로스페이드 | `audio_manager.gd` `play_bgm()` |

세 리소스는 서로 중첩된다(Interactive의 클립 하나가 Synchronized일 수 있음). 플레이어는 `AudioStreamPlayer` 하나.

## 2.2 AudioStreamInteractive

에디터: 리소스를 만들고 `clip_count` 지정 → 클립마다 이름·스트림 → 하단 **Transitions 편집기**에서 from/to 칸을 채운다. 박자 기준 전환을 쓰려면 각 음원 임포트에 `bpm`, `beat_count`, `bar_beats`를 넣어야 한다(01 문서 1.6).

전환 한 칸의 설정 [D]:

| 항목 | 값 | 뜻 |
|---|---|---|
| from_time | `TRANSITION_FROM_TIME_IMMEDIATE` / `_NEXT_BEAT` / `_NEXT_BAR` / `_END` | 지금 곡을 언제 떠날지 |
| to_time | `TRANSITION_TO_TIME_START` / `_SAME_POSITION` (+ 이전 위치 복귀, 버전 확인) | 다음 곡의 어디서 시작할지 |
| fade_mode | `FADE_DISABLED` / `FADE_IN` / `FADE_OUT` / `FADE_CROSS` / `FADE_AUTOMATIC` | 문서 권장은 AUTOMATIC |
| fade_beats | 박 수 | 페이드 길이 |
| filler clip | 클립 인덱스 | 두 곡 사이에 끼우는 짧은 연결구(스팅어) |
| `CLIP_ANY` | from 또는 to 자리 | "어느 곡에서든" 규칙 |

코드로 만들 때는 `add_transition(from_clip, to_clip, from_time, to_time, fade_mode, fade_beats, use_filler_clip, filler_clip, hold_previous)`. 에디터의 표와 같은 일을 한다 [F].
클립 자동 진행: `set_clip_auto_advance(i, AUTO_ADVANCE_ENABLED)` + `set_clip_auto_advance_next_clip(i, next)` → 인트로 클립이 끝나면 루프 클립으로.

**런타임 전환** — 리소스가 아니라 **재생 객체**에서 부른다 [F][D]:
```gdscript
$Bgm.play()                                  # 먼저 재생 중이어야 playback이 있다
var pb := $Bgm.get_stream_playback() as AudioStreamPlaybackInteractive
pb.switch_to_clip_by_name(&"battle")         # 또는 switch_to_clip(index)
```
- `get_stream_playback()`은 범용 `AudioStreamPlayback`을 돌려주므로 캐스팅해야 메서드가 보인다
- 재생 전에 부르면 실패한다. 첫 클립은 `initial_clip`으로 정하거나 `play()` 직후 전환
- 현재 클립: `pb.get_current_clip_index()` → `stream.get_clip_name(i)`
- ⚠ 전환 규칙이 없는 조합의 동작은 확인하지 못했다. **`CLIP_ANY → CLIP_ANY` 기본 규칙을 반드시 하나 넣는다**(NEXT_BAR, START, AUTOMATIC, 1박)

## 2.3 전투 진입·승리 BGM (JRPG 표준 흐름)

| 순간 | 음악 동작 | 구현 |
|---|---|---|
| 필드 → 일반 전투 | 필드곡을 **즉시** 끊고(0.1~0.2초) 인카운터 효과음 + 전투곡을 처음부터. 박자 맞춤 없음 — 놀람이 목적 ⚠ | `Audio.push_bgm(battle, 0.2)` |
| 이벤트 대사 → 보스전 | 대사 중에 캐릭터별 인트로 루프가 깔리고, **플레이어가 대사를 넘기는 순간** 보스곡의 강한 도입부로 이어진다(옥토패스 "Battle Extend") [N] | Interactive: `extend` 클립(루프) → 대사 끝에서 `switch_to_clip_by_name(&"boss")`, 전환은 `NEXT_BAR`(느리면 `NEXT_BEAT`) + `START` |
| 전투 중 위기/브레이크 | 곡을 바꾸지 않고 층을 추가(2.3.1) | Synchronized |
| 마지막 적 처치 | 전투곡을 **즉시** 끊고 팡파레(비루프) → 결과 화면 루프. 처치 연출의 히트스톱이 끝난 직후 시작 | `Audio.play_jingle(fanfare, result_loop)` |
| 결과 화면 닫기 | 필드곡이 **끊겼던 위치에서** 1~1.5초 페이드 인. 처음부터 다시 틀면 짧은 전투가 잦을 때 곡 앞 10초만 듣게 된다 | `Audio.pop_bgm(1.5)` |
| 전멸 | 전투곡 2~3초 페이드 아웃 → 정적 1초 → 게임오버 곡 | `play_bgm(null, 2.5)` 후 타이머 |
| 여관·레벨업 | 짧은 징글 후 원래 곡으로 복귀 | `Audio.play_jingle(inn)` (then 없음 → pop) — 호출 전에 `push_bgm` 필요 없음: 아래 주의 |

- 주의: `play_jingle(j)`를 `then` 없이 쓰려면 직전에 `push_bgm(j)` 대신 **스택에 현재 곡을 올려 둔 상태**여야 한다. 전투가 아닌 곳(여관)에서는 `Audio.push_bgm(inn_jingle, 0.3)` 후 `finished` 대신 `await get_tree().create_timer(길이).timeout; Audio.pop_bgm()`이 가장 단순하다
- 보스곡 도입부가 스스로 충분히 강하면 전환 순간에 별도 고조 장치가 필요 없다 [N]. 반대로 일반 전투곡도 **첫 1초 안에 훅**이 있어야 한다 — 수백 번 듣는 구간이다 ⚠
- 인카운터 효과음(화면 전환 휙)은 SFX 버스. 전투곡 첫 박과 겹치지 않게 전투곡 시작을 화면 전환 길이만큼 늦추거나, 효과음을 전투곡 인트로에 미리 섞는다 ⚠
- combat-impact의 히트스톱은 `Engine.time_scale`을 낮춘다. 오디오 재생 속도는 그 영향을 받지 않지만 **Tween 페이드는 멈춘다** ⚠ → 피니셔 순간에 BGM 페이드를 시작하지 말고 히트스톱이 끝난 뒤에

### 2.3.1 레이어(Synchronized)
```gdscript
var layers := AudioStreamSynchronized.new()
layers.stream_count = 3                       # 최대 32 [D]
layers.set_sync_stream(0, base); layers.set_sync_stream(1, drums); layers.set_sync_stream(2, choir)
layers.set_sync_stream_volume(1, -60.0)       # 꺼 둔 층
# 켤 때: 메서드를 트윈한다
create_tween().tween_method(func(db): layers.set_sync_stream_volume(1, db), -60.0, 0.0, 1.0)
```
- 모든 층은 **길이·BPM·루프 지점이 같아야** 한다. 하나라도 루프면 재생이 계속되고, 마지막 층이 끝나면 끝난다 [D]
- 층 하나는 "있을 때와 없을 때가 분명히 다른" 악기군으로(타악기, 합창, 리드). 패드 한 줄 추가는 안 들린다 ⚠
- 용도: 마을 낮/밤, 던전 깊이, 전투 브레이크/부스트 상태, 보스 2페이즈

### 2.3.2 Playlist
`stream_count`(최대 64), `set_list_stream(i, s)`, `shuffle`(기본 false, 시작과 매 루프마다 다시 섞음), `loop`(기본 true), `fade_time`(기본 0.3초). 페이드가 되려면 각 곡 끝에 여분 소리가 조금 있어야 한다 [D].

## 2.4 덕킹: 사이드체인 컴프레서

BGM 버스에 `AudioEffectCompressor`를 넣고 `sidechain`에 **소스 버스 이름**을 적는다. 소스 버스의 음량이 threshold를 넘으면 BGM이 눌린다. 빈 값이면 사이드체인 꺼짐 [D].

| 프로퍼티 | 기본 [D] | 범위 [D] | 시작값 ⚠ |
|---|---|---|---|
| `sidechain` | "" | 버스 이름 | `SFX` (음성이 있으면 `Voice`) |
| `threshold` | 0.0 dB | -60~0 | -24 (작은 소리엔 반응 없고 타격·스킬에만) |
| `ratio` | 4.0 | 1~48 | 3~4 (BGM이 2~4 dB 내려가는 정도) |
| `attack_us` | 20 | 20~2000 **마이크로초** | 2000 |
| `release_ms` | 250 | 20~2000 | 300~400 (짧으면 펌핑, 길면 음악이 계속 눌림) |
| `gain` | 0 | | 0 |

- 발소리·앰비언스가 BGM을 건드리면 안 된다 → 그것들은 Ambience 버스로 보내거나, SFX 아래에 `Impact` 하위 버스를 만들어 그것만 사이드체인 소스로 쓴다
- 듣고 확인: 연타 구간에서 음악이 **계속** 눌려 있으면 release를 줄이거나 threshold를 올린다. 연타가 끝난 뒤 0.5초 안에 음악이 돌아와야 한다
- 대사 음성·컷신 내레이션은 컴프레서보다 깊게(6~9 dB) 눌러야 하고 시작·끝이 명확하다 → 사이드체인 대신 BGM 플레이어 `volume_db`를 트윈하는 편이 예측 가능 ⚠
- 덕킹이 사용자 볼륨 설정을 덮지 않는지 확인(컴프레서는 버스 페이더와 독립이라 안전)

## 2.5 리버브 구역 (Area3D)

동굴·성당·지하수로에 들어간 **음원**의 소리를 리버브 버스로 보낸다. Area3D 프로퍼티 [D]:

| 방식 | 프로퍼티 | 동작 |
|---|---|---|
| A. 버스 통째 교체 | `audio_bus_override = true`, `audio_bus_name = &"Reverb_Cave"` | 구역 안 3D 음원이 그 버스로 나간다 |
| B. 리버브 보내기 | `reverb_bus_enabled = true`, `reverb_bus_name`, `reverb_bus_amount` 0~1, `reverb_bus_uniformity` 0~1 | 원래 버스는 유지하고 일부를 리버브 버스로 |

설정 순서:
1. 버스 `Reverb_Cave` 추가(send → Master), `AudioEffectReverb`: 동굴 ⚠ `room_size 0.8, damping 0.3, wet 0.35, dry 1.0` / 성당 `room_size 0.95, damping 0.2, wet 0.45` / 작은 실내 `room_size 0.3, wet 0.15`
2. 구역에 Area3D + CollisionShape3D. Area3D의 collision layer를 오디오 전용 레이어(예: 10)로
3. 3D 음원의 `area_mask`에 그 레이어를 켠다
4. 방식 A면 `Reverb_Cave`의 send를 `SFX`로 두면 SFX 볼륨 슬라이더가 그대로 먹는다 ⚠

**HD-2D 함정**: 이 기능은 `AudioStreamPlayer3D`에만 적용된다. 플레이어 발소리·전투음을 비위치 `AudioStreamPlayer`로 냈다면 구역에 들어가도 변하지 않는다. → 구역의 `body_entered/exited`에서 **SFX 버스의 리버브 이펙트를 켜고 끄는** 쪽이 단순하다:
```gdscript
# SFX 버스 0번 슬롯에 AudioEffectReverb를 미리 넣고 꺼 둔다
func _on_cave_body_entered(b): if b.is_in_group("player"): AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"SFX"), 0, true)
func _on_cave_body_exited(b):  if b.is_in_group("player"): AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"SFX"), 0, false)
```
- BGM·UI에는 리버브를 걸지 않는다
- Ambience는 구역마다 루프 자체를 바꾼다(동굴 물방울 루프에 이미 공간이 녹음되어 있다)
- 웹(Sample 재생)에서는 Area3D 버스 라우팅이 지원되지 않는다 [D]

## 2.6 믹싱 기준

**최종 음량 목표** [L]

| 플랫폼 | 통합 라우드니스 | 트루 피크 | 출처 |
|---|---|---|---|
| 거치형 콘솔·TV | -24 LUFS ±2 | ≤ -1 dBTP | Sony ASWG 권고(Audiokinetic 글 인용), ITU-R BS.2434 |
| 휴대 기기(Switch 휴대, Steam Deck) | -18 LUFS ±2 | ≤ -1 dBTP | 위와 같음 |
| 모바일 | -16 LUFS | ≤ -1 dBTP | GANG IESD |

- 이 스킬의 기본 선택 ⚠: PC·휴대 겸용 인디 RPG는 **-18 LUFS ±2, 피크 -1 dBTP**. 측정은 30분 이상 플레이 구간이 원칙(Sony), 최소한 필드 5분 + 전투 5분
- Godot에는 LUFS 미터가 없다. OS 루프백 녹음이나 Master 버스의 `AudioEffectRecord`로 WAV를 뽑아 `ffmpeg -i capture.wav -af ebur128=peak=true -f null -`의 `I:` 값과 `Peak:` 값을 본다
- Master 끝에 `AudioEffectHardLimiter`(4.3+) `ceiling_db = -1.0` ⚠. 리미터가 상시 걸리면 믹스가 너무 큰 것이다 — 소스를 내린다

**상대 밸런스 시작값** ⚠ (자료마다 수치가 다르다. 기준은 "가장 중요한 소리 = 0", 나머지를 그 아래에)

| 층 | 기준 대비 | 메모 |
|---|---|---|
| 전투 타격·스킬(가장 큰 SFX) | 0 dB | 기준 |
| 대사 블립·음성 | -2 ~ 0 | |
| UI | -8 ~ -6 | 가장 자주 들리는 소리. 음악보다 살짝 위 |
| BGM | -10 ~ -8 | 전투곡과 필드곡의 체감 음량을 맞춘다(곡마다 마스터링이 다르면 스트림별 `volume_db`로) |
| 발소리 | -14 ~ -10 | 들리되 의식되지 않게 |
| Ambience | -18 ~ -14 | 음악이 멈췄을 때 비로소 들리는 정도 |

- 값은 **스트림/플레이어 쪽**에 둔다. 에셋을 임포트할 때 종류별로 음량을 맞춰 두면(같은 종류 = 같은 체감 음량) 코드의 `volume_db` 인자가 거의 0으로 남는다
- 점검 순서: ①BGM 음소거 상태에서 SFX끼리 밸런스 ②BGM을 올려 가며 타격이 묻히기 직전에서 2 dB 내림 ③노트북 스피커·이어폰 두 가지로 확인 ④볼륨 슬라이더 50%에서도 UI가 들리는지
- 저역(100 Hz 이하)은 BGM의 베이스와 타격 Thump가 겹친다. 덕킹(2.4)이 이 충돌을 푸는 장치다

## 2.7 볼륨 설정 저장

```gdscript
Audio.set_volume(&"BGM", slider.value)   # slider: min 0, max 1, step 0.05
Audio.save_settings()                    # user://audio.cfg (ConfigFile)
```
- 슬라이더 값(0~1 선형)을 `linear_to_db()`로 바꿔 `AudioServer.set_bus_volume_db()`에 넣는다. 읽을 때는 `db_to_linear()` [F]. dB를 슬라이더에 직접 물리면 아래쪽 절반이 무음이다
- `linear_to_db(0.0)`은 `-inf` → 0에서는 `set_bus_mute(idx, true)`를 같이 건다(`audio_manager.gd`)
- 저장은 **선형 값**으로. 슬라이더 4개: Master, BGM, SFX(+Ambience 묶음 가능), UI는 SFX에 묶어도 된다 ⚠. 기본값 1.0이 아니라 0.8로 두면 사용자가 "더 크게"를 고를 여지가 있다 ⚠
- 슬라이더를 움직일 때: BGM은 그대로 들리니 불필요, **SFX·UI 슬라이더는 놓는 순간(`drag_ended`) 샘플 소리를 한 번** 낸다. `value_changed`마다 내면 드르륵 소리가 난다
- 4.4+에는 `AudioServer.set_bus_volume_linear()`가 있다(도입 버전 미확인) → 4.3 호환을 위해 스크립트는 `linear_to_db`를 쓴다
- 게임 시작 시 `load_settings()`를 타이틀 BGM보다 **먼저**(오토로드 `_ready`) — 그렇지 않으면 첫 0.1초가 최대 음량으로 나온다
- 창이 포커스를 잃으면 음소거하는 옵션: `NOTIFICATION_APPLICATION_FOCUS_OUT`에서 Master mute ⚠
