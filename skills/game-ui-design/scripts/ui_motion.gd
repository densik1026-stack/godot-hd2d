# UI motion helpers for Godot 4. Not from a video (principles from Jonas Tyroller / Christina Creates Games,
# values are ours), not run-tested. Durations stay within 0.15-0.5 s.
# Usage: keep this file in the project; class_name makes UIMotion.stagger_in(...) etc. callable anywhere.
# Call after layout (e.g. `await get_tree().process_frame`) so Control.size is known for the pivot.
class_name UIMotion
extends RefCounted

## Fade + slide items into place one after another (grid "wave").
## Works inside Containers: it animates modulate and scale, which Containers do not overwrite.
static func stagger_in(items: Array, step := 0.04, time := 0.22) -> Tween:
	if items.is_empty():
		return null
	var tw: Tween = items[0].create_tween().set_parallel()
	for i in items.size():
		var c: Control = items[i]
		c.pivot_offset = c.size * 0.5
		c.modulate.a = 0.0
		c.scale = Vector2(0.9, 0.9)
		tw.tween_property(c, "modulate:a", 1.0, time).set_delay(i * step)
		tw.tween_property(c, "scale", Vector2.ONE, time).set_delay(i * step) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw

## Small panel drops a few pixels into place while fading in. Pair it with a sound.
## Use on panels NOT managed by a Container (their position would be overwritten).
static func popup_in(panel: Control, drop_px := 8, time := 0.18, sfx: AudioStreamPlayer = null) -> Tween:
	var end_pos := panel.position
	panel.position = end_pos - Vector2(0, drop_px)
	panel.modulate.a = 0.0
	panel.show()
	if sfx:
		sfx.play()
	var tw := panel.create_tween().set_parallel()
	tw.tween_property(panel, "position", end_pos, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, time * 0.7)
	return tw

## Quick scale "pop" when a button gains focus. Connect: button.focus_entered.connect(func(): UIMotion.focus_pop(button))
static func focus_pop(c: Control, amount := 0.08, time := 0.15) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + amount), time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Slide a whole panel out in one direction, then another in (menu -> inventory). Awaitable.
static func swap_panels(out_panel: Control, in_panel: Control, out_dir := Vector2.RIGHT, distance := 64.0, time := 0.25) -> void:
	var out_home := out_panel.position
	var tw := out_panel.create_tween().set_parallel()
	tw.tween_property(out_panel, "position", out_home + out_dir * distance, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(out_panel, "modulate:a", 0.0, time)
	await tw.finished
	out_panel.hide()
	out_panel.position = out_home
	out_panel.modulate.a = 1.0
	var in_home := in_panel.position
	in_panel.position = in_home - out_dir * distance
	in_panel.modulate.a = 0.0
	in_panel.show()
	var tw2 := in_panel.create_tween().set_parallel()
	tw2.tween_property(in_panel, "position", in_home, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw2.tween_property(in_panel, "modulate:a", 1.0, time)
	await tw2.finished
