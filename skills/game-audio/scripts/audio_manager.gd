# Small audio manager for a Godot 4.3+ HD-2D RPG. Written for this skill; NOT run-tested (no Godot on the authoring machine).
# Setup: Project Settings > Globals > Autoload, name it `Audio`. Buses Master/BGM/SFX/UI/Ambience are created if missing,
# but prefer authoring them in the Audio panel (default_bus_layout.tres) so effects are visible in the editor.
# Scope: BGM crossfade + battle push/pop + jingle, pooled SFX (flat and positional), UI sounds, volume save/load.
extends Node

const BUSES: Array[StringName] = [&"BGM", &"SFX", &"UI", &"Ambience"]  # order matters, see ensure_buses()
const SAVE_PATH := "user://audio.cfg"
const SILENT_DB := -60.0

@export var sfx_voices := 12            # flat one-shots playing at once; the 13th steals a voice
@export var sfx3d_voices := 8
@export var same_sound_gap_ms := 50     # the same stream within this window is dropped (multi-hit skills stack +6 dB per copy)
@export var duck_source := &"SFX"       # bus whose level pushes BGM down; &"" = no ducking compressor
# HD-2D positional defaults: assumes the AudioListener3D sits on the party leader, not on the far camera (01 doc 1.3).
@export var unit_size := 5.0
@export var max_distance := 28.0
@export var panning_strength := 0.6

var _bgm: Array[AudioStreamPlayer] = []
var _cur := 0
var _fade: Tween
var _stack: Array = []                  # [stream, position] saved by push_bgm
var _sfx: Array[AudioStreamPlayer] = []
var _sfx3d: Array[AudioStreamPlayer3D] = []
var _ui: AudioStreamPlayer
var _rr := 0
var _last_ms := {}                      # stream instance id -> last play time
var _volume := {}                       # bus name -> linear 0..1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # BGM and UI keep playing while the tree is paused
	ensure_buses()
	for i in 2:
		_bgm.append(_add(AudioStreamPlayer.new(), &"BGM"))
	for i in sfx_voices:
		var p: AudioStreamPlayer = _add(AudioStreamPlayer.new(), &"SFX")
		p.process_mode = Node.PROCESS_MODE_PAUSABLE  # world sounds stop with the world
		_sfx.append(p)
	for i in sfx3d_voices:
		var p3: AudioStreamPlayer3D = _add(AudioStreamPlayer3D.new(), &"SFX")
		p3.process_mode = Node.PROCESS_MODE_PAUSABLE
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = unit_size
		p3.max_distance = max_distance
		p3.panning_strength = panning_strength
		p3.attenuation_filter_cutoff_hz = 20500.0    # 20500 disables the distance low-pass (class reference)
		_sfx3d.append(p3)
	_ui = _add(AudioStreamPlayer.new(), &"UI")
	_ui.max_polyphony = 4                            # fast cursor repeats overlap instead of cutting each other
	load_settings()


func _add(p: Node, bus: StringName) -> Node:
	p.bus = bus
	add_child(p)
	return p


## Creates missing buses (all sending to Master) and one sidechain compressor on BGM.
## Bus order BGM < SFX is deliberate: buses are assumed to be processed from the last index down, so the
## sidechain source is ready when BGM is processed (assumption, see 99-uncertainties).
func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, &"Master")
	var bgm := AudioServer.get_bus_index(&"BGM")
	if duck_source == &"" or AudioServer.get_bus_index(duck_source) == -1:
		return
	for e in AudioServer.get_bus_effect_count(bgm):
		if AudioServer.get_bus_effect(bgm, e) is AudioEffectCompressor:
			return                                   # authored in the editor already, leave it alone
	var c := AudioEffectCompressor.new()
	c.sidechain = duck_source
	c.threshold = -24.0                              # trial values, tune by ear (02 doc 2.4)
	c.ratio = 4.0
	c.attack_us = 2000.0
	c.release_ms = 350.0
	AudioServer.add_bus_effect(bgm, c)


# ---------- BGM ----------

## Crossfades to `stream` (null = fade out). Same stream already playing is a no-op, so calling it on every
## scene load is safe. `from` is the start position in seconds.
func play_bgm(stream: AudioStream, fade := 1.0, from := 0.0) -> void:
	var prev := _bgm[_cur]
	if prev.stream == stream and prev.playing:
		return
	_cur = 1 - _cur
	var next := _bgm[_cur]
	if _fade:
		_fade.kill()
	_fade = create_tween().set_parallel()
	next.stop()
	next.stream = stream
	if stream:
		# shortcut: fades are linear in dB (in from -30, out to -60), not equal-power; upgrade if crossfades dip audibly.
		next.volume_db = -30.0 if fade > 0.0 else 0.0
		next.play(from)
		_fade.tween_property(next, "volume_db", 0.0, fade).set_ease(Tween.EASE_OUT)
	_fade.tween_property(prev, "volume_db", SILENT_DB, fade)
	_fade.chain().tween_callback(prev.stop)


## Battle start: remember the field track and where it was, then cut to the battle theme.
func push_bgm(stream: AudioStream, fade := 0.2) -> void:
	var p := _bgm[_cur]
	_stack.append([p.stream, p.get_playback_position() if p.playing else 0.0])
	play_bgm(stream, fade)


## Battle end: the field track resumes where it stopped instead of restarting.
func pop_bgm(fade := 1.5) -> void:
	if _stack.is_empty():
		return
	var saved: Array = _stack.pop_back()
	play_bgm(saved[0], fade, saved[1])


## Non-looping jingle. With `then` (victory fanfare -> result loop) the stack is untouched, so a later pop_bgm()
## still returns to the field track. Without `then` (inn, level up) the current track resumes when the jingle ends.
func play_jingle(jingle: AudioStream, then: AudioStream = null) -> void:
	if then:
		play_bgm(jingle, 0.1)
	else:
		push_bgm(jingle, 0.1)
	var p := _bgm[_cur]
	p.finished.connect(_jingle_done.bind(p, jingle, then), CONNECT_ONE_SHOT)


func _jingle_done(p: AudioStreamPlayer, jingle: AudioStream, then: AudioStream) -> void:
	if p.stream != jingle or p != _bgm[_cur]:
		return                                       # another track took over before the jingle ended
	if then:
		play_bgm(then, 0.0)
	else:
		pop_bgm(0.5)


## Switches the clip of a playing AudioStreamInteractive (transition rules live in the resource).
func bgm_clip(clip: StringName) -> void:
	var p := _bgm[_cur]
	if not p.playing:
		return
	var pb := p.get_stream_playback() as AudioStreamPlaybackInteractive
	if pb:
		pb.switch_to_clip_by_name(clip)


# ---------- SFX ----------

func play_sfx(stream: AudioStream, volume_db := 0.0, pitch := 1.0) -> void:
	if not _gate(stream):
		return
	var p: AudioStreamPlayer = _voice(_sfx)
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


## Positional one-shot for things that have a place in the world (doors, chests, enemy steps, waterfalls use their own node).
func play_sfx_at(stream: AudioStream, pos: Vector3, volume_db := 0.0) -> void:
	if not _gate(stream):
		return
	var p: AudioStreamPlayer3D = _voice(_sfx3d)
	p.global_position = pos
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func play_ui(stream: AudioStream) -> void:
	if stream:
		_ui.stream = stream
		_ui.play()


func _gate(stream: AudioStream) -> bool:
	if stream == null:
		return false
	var now := Time.get_ticks_msec()                 # real time: unaffected by hit stop (Engine.time_scale)
	var id := stream.get_instance_id()
	if now - int(_last_ms.get(id, -1000000)) < same_sound_gap_ms:
		return false
	_last_ms[id] = now
	return true


func _voice(pool: Array) -> Node:
	for p in pool:
		if not p.playing:
			return p
	_rr = (_rr + 1) % pool.size()                    # all busy: steal round-robin
	return pool[_rr]


# ---------- Volume settings ----------

## Slider value 0..1 -> dB. 0 gives -inf, so the bus is also muted at 0.
static func to_db(linear: float) -> float:
	return linear_to_db(clampf(linear, 0.0, 1.0))


func set_volume(bus: StringName, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		push_warning("Audio: no bus named %s" % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	_volume[bus] = linear
	AudioServer.set_bus_mute(i, linear <= 0.001)
	AudioServer.set_bus_volume_db(i, maxf(to_db(linear), -80.0))


func get_volume(bus: StringName) -> float:
	return _volume.get(bus, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in _volume:
		cfg.set_value("volume", bus, _volume[bus])
	cfg.save(SAVE_PATH)


## set_volume replaces the bus volume, so do not author mix levels on these four buses:
## balance with player/stream volume_db or sub-buses, and leave the buses at 0 dB for the player's sliders.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not cfg.has_section("volume"):
		return
	for bus in cfg.get_section_keys("volume"):
		set_volume(bus, float(cfg.get_value("volume", bus, 1.0)))


## Call once from a debug build: Audio.self_test()
func self_test() -> void:
	assert(is_equal_approx(to_db(1.0), 0.0))
	assert(absf(to_db(0.5) + 6.02) < 0.01)
	assert(is_inf(to_db(0.0)))
	for b in BUSES:
		assert(AudioServer.get_bus_index(b) != -1, "missing bus %s" % b)
	var before := get_volume(&"BGM")
	set_volume(&"BGM", 0.0)
	assert(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"BGM")))
	set_volume(&"BGM", before)
	assert(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"BGM")))
	print("Audio.self_test OK")
