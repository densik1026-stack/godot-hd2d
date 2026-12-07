# Attack / skill motion helpers for Godot 4 (AnimatedSprite3D characters in a 3D world).
# Principles come from the character-animation skill's videos; the code and default values are ours, not run-tested.
# Usage: keep this file in the project; class_name makes AttackAnim.apply_timing(...) etc. callable anywhere.
class_name AttackAnim
extends RefCounted

## Give every frame of an animation its own length in milliseconds.
## SpriteFrames frame time = duration / fps, so with fps 1.0 the duration is plain seconds.
## e.g. AttackAnim.apply_timing(sprite.sprite_frames, &"slash", [250, 70, 70, 45, 400, 120])
static func apply_timing(frames: SpriteFrames, anim: StringName, ms: Array) -> void:
	assert(ms.size() == frames.get_frame_count(anim), "one ms value per frame")
	frames.set_animation_speed(anim, 1.0)
	for i in ms.size():
		frames.set_frame(anim, i, frames.get_frame_texture(anim, i), ms[i] / 1000.0)

## Call `on_hit` once when the animation reaches its contact frame (damage, hit stop, shake go there).
## Connect once per sprite; it checks the animation name so one sprite can carry many attacks.
static func on_frame(sprite: AnimatedSprite3D, anim: StringName, frame_idx: int, on_hit: Callable) -> void:
	sprite.frame_changed.connect(func():
		if sprite.animation == anim and sprite.frame == frame_idx:
			on_hit.call())

## Short step toward the target and back: weight on attack (attacker) or knockback (victim, negative dir).
static func lunge(body: Node3D, dir: Vector3, dist := 0.35, out_t := 0.06, back_t := 0.18) -> Tween:
	var home := body.position
	var tw := body.create_tween()
	tw.tween_property(body, "position", home + dir.normalized() * dist, out_t) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "position", home, back_t) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return tw

## Squash or stretch the sprite only (never the collision) and spring back.
## The node origin must sit at the feet (see 03 doc 3.4) or the feet leave the ground.
static func squash(sprite: Node3D, amount := Vector2(1.25, 0.8), time := 0.18) -> Tween:
	sprite.scale = Vector3(amount.x, amount.y, 1.0)
	var tw := sprite.create_tween()
	tw.tween_property(sprite, "scale", Vector3.ONE, time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw

## Leave a fading copy of the current frame behind (afterimage trail for dashes and fast swings).
static func ghost(sprite: AnimatedSprite3D, life := 0.2, alpha := 0.45, tint := Color(0.55, 0.6, 1.0)) -> void:
	var g := Sprite3D.new()
	g.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	g.pixel_size = sprite.pixel_size
	g.offset = sprite.offset
	g.centered = sprite.centered
	g.flip_h = sprite.flip_h
	g.billboard = sprite.billboard
	g.texture_filter = sprite.texture_filter
	g.shaded = false
	g.modulate = Color(tint, alpha)
	sprite.get_parent().add_child(g)
	g.global_transform = sprite.global_transform
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, life)
	tw.tween_callback(g.queue_free)
