# Combat impact layers for an HD-2D Godot 4 game (Camera3D + Sprite3D characters).
# Structure and tier values follow I1 "How to Make Hits Feel Powerful in Godot (6 Layers)" (one line per layer,
# normal / crit / finisher) and I3's magnitude clamps; the 3D port and anything marked "ours" are not run-tested.
# Setup: add as an autoload named ImpactFX (Project Settings > Globals), then set `camera` from your battle scene.
extends Node

enum Tier { NORMAL, CRIT, FINISHER }

# Per-tier values. Hit stop seconds are I1's [t=0:01:29]; trauma amounts are I1's [t=0:01:59];
# knockback metres and number sizes are ours (I1's pixel values do not carry over to 3D).
const TIERS := {
	Tier.NORMAL:   {"stop": 0.08, "trauma": 0.35, "push": 0.25, "num_px": 32, "kick": 0.04},
	Tier.CRIT:     {"stop": 0.16, "trauma": 0.6,  "push": 0.4,  "num_px": 44, "kick": 0.07},
	Tier.FINISHER: {"stop": 0.25, "trauma": 1.0,  "push": 0.7,  "num_px": 56, "kick": 0.12},
}

## One switch per layer, so each can be judged on its own (I1 [t=0:01:00], I4 [t=0:02:25]).
var layers := {"stop": true, "shake": true, "flash": true, "push": true, "vfx": true, "number": true, "screen": true}

@export var camera: Camera3D
@export var max_shake := 0.12          # metres of h/v offset at trauma 1.0 (ours; I1 used 60 px in 2D)
@export var shake_decay := 1.5         # trauma per second (I1)
@export var shake_option := 1.0        # player setting 0..1, multiply every shake (I5 [t=0:08:46])
@export var flash_time := 0.12         # I1 [t=0:02:59]
@export var hit_vfx: PackedScene       # e.g. the GPUParticles3D + Decal scene from 01 doc 1.6
@export var rgb_split: ColorRect       # optional full-screen ColorRect with rgb_split.gdshader, Mouse Filter Ignore

var trauma := 0.0
var _last_us := 0
var _flash_tweens := {}
var _stop_until := 0          # msec; one shared deadline so overlapping stops extend instead of cutting each other
var _kick := Vector2.ZERO     # directional camera shove, decays on real time (04 doc 4.2)
var _push := {}               # sprite -> [tween, home] so rapid knockbacks do not drift

## Everything a contact frame needs, fired on the same frame (I1 [t=0:03:14]).
## `victim` is the AnimatedSprite3D that was hit, `from` the attacker position, `point` the world hit point.
func hit(victim: AnimatedSprite3D, from: Vector3, point: Vector3, amount: int, tier := Tier.NORMAL) -> void:
	var t: Dictionary = TIERS[tier]
	if layers.stop: hit_stop(t.stop)
	if layers.shake:
		add_trauma(t.trauma)
		kick(victim.global_position - from, t.kick)
	if layers.flash: flash(victim)
	if layers.push: knockback(victim, from, t.push)
	if layers.vfx and hit_vfx: spawn_vfx(point)
	if layers.number: number(point + Vector3.UP * 0.4, str(amount), t.num_px, tier != Tier.NORMAL)
	if layers.screen and tier == Tier.FINISHER: screen_pulse()

# ---------- layers ----------

## Freeze the whole game. The timer must ignore time_scale or the game never resumes (I1 [t=0:01:33]).
## Safe to call again while a stop is running: the later deadline wins (multi-hit skills).
func hit_stop(seconds: float) -> void:
	var now := Time.get_ticks_msec()
	var until := now + int(seconds * 1000.0)
	if until <= _stop_until:
		return                      # a longer stop is already running
	var running := _stop_until > now
	_stop_until = until
	if running:
		return                      # the loop below is already waiting and sees the new deadline
	Engine.time_scale = 0.0
	while Time.get_ticks_msec() < _stop_until:
		await get_tree().process_frame   # process_frame keeps firing at time_scale 0
	Engine.time_scale = 1.0

## Freeze only some sprites (attacker + victim) and let the rest of the scene run (I3 [t=0:09:36]).
func local_stop(sprites: Array, seconds: float) -> void:
	for s in sprites: s.speed_scale = 0.0
	await get_tree().create_timer(seconds, true, false, true).timeout
	for s in sprites: s.speed_scale = 1.0

func add_trauma(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)

## One shove of the camera along the hit direction (Nuclear Throne kicks 6 px per pistol shot; metres are ours).
func kick(world_dir: Vector3, metres: float) -> void:
	if camera == null or world_dir.is_zero_approx():
		return
	var local := camera.global_transform.basis.inverse() * world_dir.normalized()
	_kick += Vector2(local.x, local.y) * metres * shake_option

## Needs sprite_flash.gdshader as the sprite's material_override, wired once with bind_sprite().
func flash(sprite: AnimatedSprite3D) -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat == null:
		return
	var old: Tween = _flash_tweens.get(sprite)
	if old and old.is_valid():
		old.kill()   # rapid hits must not stack tweens (I1 [t=0:02:55])
	mat.set_shader_parameter("flash", 1.0)
	var tw := sprite.create_tween()
	tw.tween_property(mat, "shader_parameter/flash", 0.0, flash_time)
	_flash_tweens[sprite] = tw

## Feed the current frame texture to sprite_flash.gdshader (the override hides the sprite's own texture).
func bind_sprite(sprite: AnimatedSprite3D, shader: Shader) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	sprite.material_override = mat
	var feed := func():
		mat.set_shader_parameter("sprite_tex", sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame))
	sprite.frame_changed.connect(feed)
	sprite.animation_changed.connect(feed)
	feed.call()

## Short push away from the attacker, squash, elastic return (I1 [t=0:03:33] adapted to a turn-based stage).
func knockback(sprite: Node3D, from: Vector3, dist: float) -> void:
	var dir := sprite.global_position - from
	dir.y = 0.0
	var home := sprite.position
	var old: Array = _push.get(sprite, [])
	if old and old[0].is_valid():
		old[0].kill()          # hit again mid-push: keep the first home or the sprite creeps away
		old[2].kill()
		home = old[1]
	sprite.scale = Vector3(1.25, 0.75, 1.0)   # I1 squash_scale (1.25, 0.75); origin must be at the feet
	# scale gets its own tween: in one parallel tween the return would wait for the 0.4 s elastic to finish
	var sq := sprite.create_tween()
	sq.tween_property(sprite, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var tw := sprite.create_tween()
	tw.tween_property(sprite, "position", home + dir.normalized() * dist, 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "position", home, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_push[sprite] = [tw, home, sq]

func spawn_vfx(point: Vector3) -> void:
	var fx := hit_vfx.instantiate() as Node3D
	get_tree().current_scene.add_child(fx)
	fx.global_position = point
	get_tree().create_timer(1.5).timeout.connect(fx.queue_free)

## Damage number pop: 1.8x -> 1.0 in 0.15 s, rise, fade (I1 [t=0:04:31]; rise distance converted to metres).
func number(point: Vector3, text: String, px: int, big: bool) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = px
	l.outline_size = 10
	l.modulate = Color(1.0, 0.85, 0.3) if big else Color(0.95, 1.0, 0.97)
	l.outline_modulate = Color(0.06, 0.05, 0.12)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.pixel_size = 0.004
	get_tree().current_scene.add_child(l)
	l.global_position = point
	l.scale = Vector3.ONE * 1.8
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y + 0.5, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)

## Finisher-only chromatic split (I1 [t=0:07:58], amount 0.025 over 0.35 s).
func screen_pulse(amount := 0.025, time := 0.35) -> void:
	if rgb_split == null:
		return
	var mat := rgb_split.material as ShaderMaterial
	rgb_split.visible = true
	mat.set_shader_parameter("amount", amount)
	var tw := rgb_split.create_tween()
	tw.tween_property(mat, "shader_parameter/amount", 0.0, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): rgb_split.visible = false)

# ---------- shake: trauma squared, on real time so it keeps moving through a hit stop ----------

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := 0.0 if _last_us == 0 else (now - _last_us) / 1_000_000.0
	_last_us = now
	if camera == null:
		return
	trauma = maxf(trauma - shake_decay * dt, 0.0)
	var s := trauma * trauma * max_shake * shake_option
	camera.h_offset = _kick.x + randf_range(-s, s)
	camera.v_offset = _kick.y + randf_range(-s, s)
	_kick = _kick.lerp(Vector2.ZERO, minf(dt * 12.0, 1.0))   # gone in about 0.25 s; decay after use so a slow frame still shows the kick
