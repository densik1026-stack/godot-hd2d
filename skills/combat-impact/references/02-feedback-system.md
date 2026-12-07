# 2. 피드백 구조 — 값을 한곳에서 튜닝하기

스킬이 수십 개가 되면 "이 스킬은 흔들림 조금, 저 스킬은 히트스톱 길게"를 매번 코드로 고칠 수 없다. I3는 효과를 데이터로 빼는 구조를 보여 준다(UE5 플러그인, 구조와 값만 사용).

## 2.1 태그 + magnitude 하나로 발사
1. 설정 자산 하나에 두 배열: **Event Configs**(발사할 효과 묶음), **Event Triggers**(언제 자동 발사할지) I3 [t=0:01:56]
2. Event Config = 태그 하나(예: `Event.Damage`) + 효과 배열. 효과 타입: Audio / Camera Shake / Haptics / Hit Stop / Impact Frame / Post Process(일회성) / Post Process(지속) I3 [t=0:02:15] [t=0:12:39]
3. 게임 코드는 `trigger(tag, magnitude)` 한 줄만 부른다. magnitude는 모든 효과를 스케일하는 단일 강도값, 실제 데미지를 그대로 넣는다 I3 [t=0:07:03] [t=0:07:13]
4. 위치가 필요한 효과(VFX)는 컨텍스트(맞은 지점, 공격자, 피격자)를 함께 넘긴다 I3 [t=0:11:35]
5. 피드백 데이터에 애니메이션·게임플레이 로직을 섞지 않는다 I3 [t=0:02:44]
- 태그 조합 예: `Damage.Slash` → 피 튀김 + 흔들림 / `Explosion` → 화면 플래시 + 히트스톱 / `Spell.Lightning` → 전기 효과 + 시간 정지 I3 [t=0:12:17]

⚠ Godot 대응(추론):
```gdscript
# skill_feedback.gd — 스킬 리소스마다 하나
class_name SkillFeedback
extends Resource
@export var tier := 0                       # 0 일반 1 크리 2 피니셔 (impact_fx.gd TIERS)
@export var stop_scale := 1.0               # TIERS 값에 곱함
@export var shake_scale := 1.0
@export var vfx: PackedScene
@export var sfx: AudioStream
@export var light_flash := 0.0              # OmniLight3D energy 펄스, 0이면 없음
@export var screen := &""                   # &"" / &"rgb_split" / &"flash" / &"impact_frame"
```
스킬 데이터에는 이 리소스만 꽂고, 연출 매니저(ImpactFX)가 해석한다.

## 2.2 클램프와 곡선
- 흔들림: magnitude 연동, Min 0.2 / Max 2.0배 I3 [t=0:02:35]
- 히트스톱: Min 0.05 / Max 0.3초 I3 [t=0:09:45]
- 퍼센트 값(0~100)은 0.01을 곱해 0~1로 I3 [t=0:06:25]
- 곡선 프리셋(정규화 시간 0~1): Sharp Impact, Blood Splatter, Screen Flash, Smooth Pulse, Lingering Effect, Custom I3 [t=0:05:35]
- 히트스톱 회복 곡선: Sharp / Smooth / Ease Out / Bounce / Delayed Snap I3 [t=0:10:15]
- ⚠ Godot: `Curve` 리소스를 @export로 두고 `curve.sample(t)`로 읽으면 에디터에서 곡선을 그려 튜닝할 수 있다

## 2.3 지속 화면 효과 (저체력, 상태이상, 날씨)
- 지속형: Fade In 0.5~1.0, Fade Out 0.5, 루프 1.5초, Smooth Pulse I3 [t=0:07:50] [t=0:08:05]
- 자동 발사 조건: 체력 < 임계값이면 켜고, 임계값 + 히스테리시스(5) 위로 회복하면 끔(깜빡임 방지) I3 [t=0:14:26] [t=0:13:56]
- 예: 체력 < 25% → 붉은 비네트, 스태미나 < 10% → 탈진 효과 I3 [t=0:13:56]
- 서리는 천천히 들어와 약 10초 머물고, 화상은 즉시 + 히트스톱 I3 [t=0:13:15]
```gdscript
# ⚠ 예시 (추론)
func _on_health_changed(hp: float, max_hp: float) -> void:
	var p := hp / max_hp * 100.0
	if p < 25.0 and not low_hp_active:
		low_hp_active = true
		low_hp_fx.begin()      # fade in 0.5, 1.5초 펄스 루프
	elif p > 25.0 + 5.0 and low_hp_active:
		low_hp_active = false
		low_hp_fx.end()        # fade out 0.5
```
- 화면 효과는 월드 Environment를 동적으로 바꾸지 말고 플레이어 카메라 단위(CanvasLayer 쿼드)로 I3 [t=0:04:08] [t=0:04:28]

## 2.4 튜닝 도구
- 효과마다 체크박스, 수치는 슬라이더. 마지막에 전부 끔/전부 켬을 이어서 비교 I4 [t=0:02:25] [t=0:05:00] [t=0:14:07]
- 효과 정의를 "무엇을 하는가 + when(어떤 이벤트에서)" 한 줄로 쓴다. 예: "카메라를 잠깐 확 밀기 (when: 사격, 높은 곳 착지)" I5 [t=0:00:49] [t=0:08:08]
- 숫자 키로 레이어 토글, 0으로 전체 반전 I1 [t=0:01:00]
- 처음엔 과장(흔들림 3.0, 지속 3초, 플래시 5프레임)해 보이게 만든 뒤 줄인다 I3 [t=0:03:55] [t=0:05:38] [t=0:10:54]
