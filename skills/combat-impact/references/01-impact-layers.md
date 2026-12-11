# 1. 타격감 층 하나씩

구조: 데미지 계산만 하는 hit 함수 + 효과 노드 여러 개. hit 함수에 **층당 한 줄** `if layers[i]: $Node.method(crit, finisher)` I1 [t=0:00:33] [t=0:05:56]
화면 코드(I1 main.gd, 2D 원본 그대로) [t=0:05:56]:
```gdscript
func _on_hero_hit_frame(_combo_step: int, finisher: bool) -> void:
	$World/SwordTrail.emitting = false
	var crit := finisher or randf() < crit_chance
	var dmg := base_damage + randi_range(-6, 8)
	if finisher:
		dmg = finisher_damage
	elif crit:
		dmg *= 4
	enemy.apply_damage(dmg)
	if layers[0]: $HitStop.freeze(crit, finisher)
	if layers[1]: $Camera.shake(crit, finisher)
	if layers[1] and finisher: $ScreenFX.pulse()
	if layers[2]: $World/Enemy/HitFlash.flash()
	if layers[3]: $World/Enemy/Knockback.push(finisher)
	if layers[4]: $World/HitFX.spawn(enemy.get_hit_point(), dmg, crit, finisher)
```
HD-2D 3D 버전은 [../scripts/impact_fx.gd](../scripts/impact_fx.gd)의 `hit()` 하나로 묶었다.

## 1.1 히트스톱
- 접촉 순간 칼이 몇 프레임 "매달려" 있어야 충돌이 읽힌다. 끄면 칼날이 미끄러져 지나간다 I1 [t=0:01:46]
- 값: 일반 0.08, 크리 0.16, 피니셔 0.25초 I1 [t=0:01:29]
```gdscript
# I1 hit_stop.gd 그대로 [t=0:01:29]
func freeze(crit: bool, finisher: bool) -> void:
	var duration := normal_time
	if finisher:
		duration = finisher_time
	elif crit:
		duration = crit_time
	Engine.time_scale = 0.0
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
```
- ❌ `create_timer`의 마지막 `true`(ignore_time_scale)를 빼면 게임이 영원히 멈춘다 I1 [t=0:01:33]
- ❌ 이 코드는 스톱 중에 다시 불리면 먼저 건 타이머가 뒤의 스톱을 끊는다. 연타 스킬에는 impact_fx.gd의 `hit_stop`(끝 시각 연장)을 쓴다. 실제 게임의 프레임 수는 04 문서 4.1
- 모드 두 가지 I3 [t=0:09:25] [t=0:10:06]:
  - **고정(Freeze Frame)**: 확실한 끊김. 데모 0.3초
  - **곡선 회복(Gradual Recovery)**: 시간을 0 근처로 떨어뜨렸다가 곡선(Bounce 등)으로 1까지 회복. 0.5초. 많은 게임이 쓰는 부드러운 방식
- 대상: 전역(싱글), 공격자만, 피격자만, 둘 다 I3 [t=0:09:36]. ⚠ Godot에서 국소 정지는 해당 스프라이트의 `speed_scale = 0`(impact_fx.gd `local_stop`). 턴제 연출은 전역이 단순하다
- magnitude로 스케일할 때 0.05~0.3초로 클램프 I3 [t=0:09:45]

## 1.2 카메라 흔들림 (trauma²)
- 타격마다 trauma에 더하고(최대 1), 매 프레임 감쇠, 흔들림 = trauma² I1 [t=0:02:01] [t=0:02:05]
- 값: 감쇠 1.5/초, 일반 0.35, 크리 0.6, 피니셔 1.0, 2D 최대 60px I1 [t=0:01:59]
- 제곱이라 약타(0.35² ≈ 0.12)는 거의 안 흔들리고 큰 타격만 튄다 I1 [t=0:02:05]
- ⚠ HD-2D: Camera3D `h_offset`/`v_offset`에 넣는다(SpringArm 회전·줌과 부딪히지 않음, godot-hd2d 05 문서 5.2). 최대값은 미터 단위로 0.05~0.2에서 튜닝
- 흔들림은 갑작스러운 움직임·충격에만: 높은 곳 착지, 반동, 폭발·강공 I5 [t=0:08:06]
- 약하게 넣으면 공이 테니스공에서 "헬멧"이 되고, 세게 넣으면 "화물열차" I4 [t=0:12:15] [t=0:12:25]
- 옵션에 흔들림 0~100%를 두고 모든 진폭에 곱한다 I5 [t=0:08:46]

## 1.3 히트 플래시
- 1에서 바로 시작해 약 0.1초에 0으로. 한 프레임 번쩍임으로 읽힌다 I1 [t=0:02:55]
- 값: 색 `vec3(1.6, 1.6, 1.6)`(1 초과라 글로우), 0.12초 I1 [t=0:02:33] [t=0:02:59]
- 2D 셰이더(I1 원본) [t=0:02:37]:
```glsl
shader_type canvas_item;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_color = vec3(1.6, 1.6, 1.6);
void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color, flash);
}
```
- ⚠ Sprite3D용: [../scripts/sprite_flash.gdshader](../scripts/sprite_flash.gdshader)(spatial, Y-빌보드 재현, EMISSION으로 밤에도 번쩍) + `ImpactFX.bind_sprite()`로 프레임 텍스처 공급
- 더 싼 대안 ⚠: `sprite.modulate = Color(3, 3, 3)` → 0.1초 뒤 `Color.WHITE`. 순백은 아니지만 셰이더 없이 된다
- 플래시는 맞은 대상만이 아니라 공에도(맞을 때마다 흰색으로 번쩍) I4 [t=0:06:55]

## 1.4 넉백과 squash
- 뒤로 밀림 + 납작해짐 + 탄성 복귀가 겹쳐 힘의 방향이 읽힌다 I1 [t=0:03:51]
- 값: squash `Vector2(1.25, 0.75)` → `TRANS_ELASTIC`/`EASE_OUT` 0.4초, 힘 700 / 피니셔 1260(2D px/s), 피격 텍스처(아픈 얼굴) 0.35초 I1 [t=0:03:40] [t=0:03:36]
- 무기 크기에 따라 넉백 양을 달리한다: 단검은 최소, 창은 크게 → 무기마다 느낌이 구분된다 I5 [t=0:05:58]
- 적은 맞으면 가로로 찌그러뜨린다 I5 [t=0:06:55]
- 공격자도 앞으로 짧게 움직이고 반동으로 밀린다 I5 [t=0:01:35]
- ⚠ HD-2D 턴제: 실제 물리 이동보다 "0.08초 밀림 → 0.25초 복귀" 트윈이 다루기 쉽다(impact_fx.gd `knockback`). 크기 변화는 스프라이트에만
- **피격 포즈 프레임**(아픈 얼굴)을 hurt_time 동안 보여 준다 I1 [t=0:03:36] — 스프라이트 시트에 피격 1프레임을 꼭 넣는다

## 1.5 타격점 VFX 묶음 (2D, I1)
- 플래시·링·스파크·먼지·숫자가 한 지점에서 한 번에 I1 [t=0:04:37]
- HDR 색: impact `Color(3.0, 2.6, 2.0)`, spark `Color(3.0, 2.2, 1.0)`, dust `Color(0.6, 1.8, 1.6)`, ring `Color(0.4, 1.0, 0.9)` I1 [t=0:04:45]
- 텍스처 없는 링 셰이더(I1 원본) [t=0:04:15]:
```glsl
shader_type canvas_item;
uniform vec4 ring_color : source_color = vec4(0.4, 1.0, 0.9, 1.0);
uniform float intensity = 2.5;
uniform float thickness : hint_range(0.0, 0.5) = 0.06;
void fragment() {
	float d = distance(UV, vec2(0.5)) * 2.0;
	float inner = smoothstep(1.0 - thickness * 2.0, 1.0 - thickness, d);
	float outer = 1.0 - smoothstep(1.0 - thickness * 0.6, 1.0, d);
	COLOR = vec4(ring_color.rgb * intensity, ring_color.a * inner * outer * COLOR.a);
}
```
  ⚠ 3D에서는 `shader_type spatial; render_mode unshaded, blend_add;` + 빌보드 QuadMesh로 옮기고 `ALBEDO`/`ALPHA`에 쓰며, scale을 0.3 → 1.5로 0.25초 트윈
- 생성된 노드는 트윈 끝에서 스스로 `queue_free` I1 [t=0:04:31]

## 1.6 3D 임팩트 파티클 (I2, Godot 3D 그대로)
**공용 셰이더 `simple_shader`**(VisualShader, Spatial, Unshaded) I2 [t=0:01:51] [t=0:02:07]
- Vertex: `GetBillboardMatrix`(Billboard Type = Particles, Keep Scale On) → Model View Matrix I2 [t=0:02:40]
- Fragment: color.rgb → Albedo, color.alpha × 텍스처.red → Alpha. 텍스처는 흑백 한 장, 색은 파티클 Color Ramp가 정한다 I2 [t=0:03:46] [t=0:03:10]
- 바닥과 교차하는 직선 → Alpha에 ProximityFade(0.2)를 한 번 더 곱한다 I2 [t=0:14:17]

**임팩트 플래시** GPUParticles3D I2 [t=0:01:38] [t=0:04:48] [t=0:05:05] [t=0:06:35]
| 항목 | 값 |
|---|---|
| Amount / Gravity | 1 / (0, 0, 0) |
| Spawn Angle | -180 ~ 180 |
| Scale | 0.8 ~ 1.5, Scale Curve 크게 → 0 |
| Color Ramp | **Use HDR**, RAW (8, 0.8, 0) → (1, 0.5, 0.2) |
| Alpha Curve | 0 → 1 → 0 종 모양 |
| Lifetime / Explosiveness | 0.25 / 1, One Shot |

**스파크** I2 [t=0:08:00] [t=0:08:31] [t=0:08:55] [t=0:09:40] [t=0:10:30]
| 항목 | 값 |
|---|---|
| QuadMesh Size | (0.05, 0.3) |
| Direction / Spread | (0, 1, 0) / 180 |
| Initial Velocity | 8 ~ 12 |
| Particle Flags | **Align Y** |
| 셰이더 | simple_shader 복제, Billboard **Disabled**, Cull Disabled(양면) |
| Color / Scale | RAW (2.5, 2, 0.5) / 0.3 ~ 0.5 |
| Amount / Lifetime | 25 / 0.25, One Shot |

**데칼**(바닥 파임 자국) I2 [t=0:12:45] [t=0:13:15]
- Decal의 Cull Mask에서 레이어 3 끄기, 파티클의 VisualInstance3D Layers = 3 → 데칼이 스파크에 찍히지 않음
- 표면에서 멀면 사라짐 → Vertical Fade 곡선 조정

**씬으로 묶기** I2 [t=0:14:29] [t=0:15:31] [t=0:16:42]
1. `HIT VFX` Node3D → Save Branch as Scene → `hit_vfx.tscn`
2. AnimationPlayer `hit`(0.7초, Autoplay on Load): 0초에 두 파티클 `emitting` On, Decal `Albedo Mix` 0 → 0.05초 1 → 0.4초 1 → 0.7초 0
3. 충돌 지점에 인스턴스(impact_fx.gd `spawn_vfx`)
- 변형은 텍스처·색·속도만 바꿔 만든다(파란 펀치, 분홍 링, 금색 스파크) I2 [t=0:17:35]

## 1.7 타격음 3중 레이어
- 저음(몸통 Thump 0dB) + 중음(Crack -3dB) + 고음(Swish -8dB)을 동시에, 각각 피치 `randf_range(0.9, 1.1)`. 피니셔만 Boom(+3dB, 피치 0.55~0.62) I1 [t=0:06:36] [t=0:06:54]
```gdscript
# I1 hit_sfx.gd 그대로 [t=0:06:54]
func play(finisher: bool) -> void:
	for p in [thump, crack, swish]:
		p.pitch_scale = randf_range(0.9, 1.1)
		p.play()
	if finisher:
		boom.pitch_scale = randf_range(0.55, 0.62)
		boom.play()
```
- 매번 피치가 달라 "두 타격이 같은 소리가 나지 않는다" I1 [t=0:06:55]
- 추가 순서 예: 벽 → 블록 → 패들 → 음악(마지막이지만 매우 중요) I4 [t=0:08:34] [t=0:09:04]
- ⚠ Godot의 `AudioStreamRandomizer`로 피치·볼륨 랜덤을 리소스 하나에 담을 수도 있다

## 1.8 화면 전체 효과
- **피니셔 색수차 펄스**: 0.025 → 0, 0.35초, CUBIC/EASE_OUT. 셰이더는 [../scripts/rgb_split.gdshader](../scripts/rgb_split.gdshader) I1 [t=0:07:25] [t=0:08:05]
- **화면 플래시 곡선**: Sharp Impact = 5% 안에 0→1, 30% 유지, 65%에 걸쳐 1→0. Screen Flash = 즉시 1, 빠른 페이드 I3 [t=0:05:35] [t=0:05:31]
  ⚠ Godot: `t<0.05: t/0.05; t<0.35: 1; else: 1-(t-0.35)/0.65`를 셰이더 `intensity`에. WorldEnvironment를 건드리지 말고 CanvasLayer 쿼드에 I3 [t=0:04:28]
- **임팩트 프레임**: 지속을 초가 아니라 **프레임 수**로. 1프레임은 잘 안 보여 데모는 5프레임 I3 [t=0:10:54]. 화면 색 플래시 또는 VFX 스폰 두 방식 I3 [t=0:10:44]
  ⚠ 흑백 실루엣 임팩트 프레임은 영상에 설정이 없다. 화면 셰이더에 1-bit threshold 모드를 N프레임 켜는 방식으로 구현할 수 있다(추론)
- **조명 플래시**: 빛나는 것은 조명과 연결(발사 시 주변 후광, 화면 플래시). 과하면 방향감을 잃는다 I5 [t=0:03:29] [t=0:03:55]
  ⚠ HD-2D: 타격·시전 순간 OmniLight3D energy를 튀게 하고 트윈으로 끈다(godot-hd2d 09 문서의 VFX OmniLight)

## 1.9 강도 3단계 표 (impact_fx.gd `TIERS`)

| 층 | 일반 | 크리 | 피니셔 | 출처 |
|---|---|---|---|---|
| 히트스톱 | 0.08초 | 0.16초 | 0.25초 | I1 [t=0:01:29] |
| trauma | 0.35 | 0.6 | 1.0 | I1 [t=0:01:59] |
| 넉백(2D) | 700 | 700 | 1260 | I1 [t=0:03:40] |
| 데미지 | 24 ±(−6~+8) | ×4 | 고정 9999 | I1 [t=0:01:02] |
| 화면 효과 | — | — | 색수차 + 큰 임팩트 + 초승달 | I1 [t=0:04:37] [t=0:08:06] |
| 타격음 | 3중 | 3중 | 3중 + 붐 | I1 [t=0:06:54] |

## 1.10 이벤트 하나에 화면 전체가 반응
- 한 번의 충돌을 맞은 대상만이 아니라 모든 블록, 벽까지 반응하게 한다(블록 젤리, 출렁이는 선) I4 [t=0:07:15] [t=0:07:25]
- 사라지는 것은 그냥 지우지 말고: 페이드 → 떨어짐 → 밀림 → 회전 → 어둡게(남은 것과 구분) I4 [t=0:10:25] [t=0:10:55]
- 피격: 흰 플래시 → 넉백 → 튀는 파티클(표면에 흔적) → 시체/소멸 연출 I5 [t=0:05:35] [t=0:06:05] [t=0:06:25]
- 단순한 효과를 많이 겹치는 편이 복잡한 효과 하나보다 낫다. 공들인 파편 효과는 아무도 차이를 모른다 I4 [t=0:10:55] [t=0:11:25]
- 파티클 엔진을 직접 만들지 말 것. 있는 것을 쓴다 I4 [t=0:09:55]
