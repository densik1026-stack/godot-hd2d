extends Node
## 주야 전환: 시간대 프리셋 사이를 Tween으로 섞는다. references/14-weather-daynight.md 참고.
## 새로 쓴 코드이며 Godot에서 실행해 보지 않았다.

signal phase_changed(phase: StringName)

@export var sun: DirectionalLight3D
@export var world_env: WorldEnvironment
@export var transition_sec := 2.0

# 값은 시작점이다. adjustment_saturation은 Environment의 Adjustments가 Enabled일 때만 보인다.
# 맵의 Environment에 맞춰 고친다. 키는 Environment / Light3D 프로퍼티 이름 그대로.
const PHASES := {
	&"day": {
		"sun": {"light_color": Color(1.0, 0.96, 0.88), "light_energy": 1.0},
		"env": {"ambient_light_color": Color(0.75, 0.8, 0.9), "ambient_light_energy": 0.5,
			"background_energy_multiplier": 1.0, "fog_light_color": Color(0.7, 0.8, 0.9),
			"adjustment_saturation": 1.1},
		"yaw_deg": 35.0, "pitch_deg": -50.0,
	},
	&"dusk": {
		"sun": {"light_color": Color(1.0, 0.6, 0.35), "light_energy": 0.8},
		"env": {"ambient_light_color": Color(0.6, 0.45, 0.55), "ambient_light_energy": 0.45,
			"background_energy_multiplier": 0.7, "fog_light_color": Color(0.9, 0.6, 0.45),
			"adjustment_saturation": 1.15},
		"yaw_deg": 60.0, "pitch_deg": -20.0,
	},
	&"night": {
		"sun": {"light_color": Color(0.55, 0.65, 1.0), "light_energy": 0.2},
		"env": {"ambient_light_color": Color(0.2, 0.25, 0.45), "ambient_light_energy": 0.35,
			"background_energy_multiplier": 0.15, "fog_light_color": Color(0.1, 0.13, 0.25),
			"adjustment_saturation": 0.9},
		"yaw_deg": -35.0, "pitch_deg": -55.0,
	},
}

var phase: StringName = &"day"
var _tween: Tween
var _env_tween: Tween


func _ready() -> void:
	set_phase(phase, 0.0)


func set_phase(to: StringName, duration := transition_sec) -> void:
	assert(PHASES.has(to), "unknown phase: %s" % to)
	var p: Dictionary = PHASES[to]
	var env := world_env.environment
	var target_rot := Vector3(deg_to_rad(p.pitch_deg), deg_to_rad(p.yaw_deg), 0.0)
	if _tween:
		_tween.kill()
	if _env_tween:
		_env_tween.kill()
	phase = to
	if duration <= 0.0:
		for k in p.sun:
			sun.set(k, p.sun[k])
		for k in p.env:
			env.set(k, p.env[k])
		sun.rotation = target_rot
		phase_changed.emit(to)
		return

	_tween = create_tween()
	var half := duration * 0.5
	# 해를 켠 채 돌리면 그림자가 바닥을 쓸고 지나간다. 전반에 0까지 끄고, 꺼진 순간 방향을 바꾼 뒤, 후반에 다시 켠다.
	_tween.tween_property(sun, "light_energy", 0.0, half)
	_tween.tween_callback(func() -> void: sun.rotation = target_rot)
	_tween.tween_property(sun, "light_energy", p.sun.light_energy, half)
	for k in p.sun:
		if k != "light_energy":
			_tween.parallel().tween_property(sun, k, p.sun[k], half)
	# 환경은 전체 시간에 걸쳐 섞는다. 해가 0인 순간에도 앰비언트가 남아 화면이 꺼지지 않는다.
	_env_tween = create_tween().set_parallel()
	for k in p.env:
		_env_tween.tween_property(env, k, p.env[k], duration)
	_tween.finished.connect(func() -> void: phase_changed.emit(to))
