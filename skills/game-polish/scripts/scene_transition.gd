# Screen transition autoload (Godot 4.x). Written for this skill, NOT run-tested (no Godot on the authoring machine).
# Setup: Project Settings > Globals > Autoload > add this file as "Transition".
#   Transition.change_scene("res://maps/inn.tscn")             # fade out, load on a thread, swap, fade in
#   Transition.through(func(): player.global_position = door)  # same-scene door / teleport / day-night jump
#   Transition.shader = preload("scene_wipe.gdshader")         # optional: iris wipe instead of a plain fade
# The tree is paused while the screen is covered, so the player cannot walk or open menus mid-transition.
# Nodes that must keep running (music, this node) need process_mode = PROCESS_MODE_ALWAYS.
extends CanvasLayer

signal covered  ## screen is fully hidden: the swap happens right after this

var busy := false
var shader: Shader: set = set_shader
var rect := ColorRect.new()
var _p := 0.0  # 0 = scene visible, 1 = fully covered

func _ready() -> void:
	layer = 100  # above HUD and dialogue (godot-hd2d 12.3 layer table)
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect.color = Color.BLACK
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	_set_p(0.0)

func set_shader(s: Shader) -> void:
	shader = s
	if s == null:
		rect.material = null
	else:
		var m := ShaderMaterial.new()
		m.shader = s
		rect.material = m
	_set_p(_p)

func _set_p(v: float) -> void:
	_p = v
	if rect.material:
		rect.modulate.a = 1.0
		(rect.material as ShaderMaterial).set_shader_parameter("progress", v)
	else:
		rect.modulate.a = v

func _run(to: float, t: float, ease_type: Tween.EaseType) -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(_set_p, _p, to, maxf(t, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	await tw.finished

## Cover, run `action` while nothing is visible, reveal. `action` may be a coroutine.
func through(action: Callable, out_t := 0.25, in_t := 0.3, hold := 0.05) -> void:
	if busy:
		return  # never stack transitions: a second door press during a fade is ignored
	busy = true
	var tree := get_tree()
	var was_paused := tree.paused
	tree.paused = true
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	await _run(1.0, out_t, Tween.EASE_IN)
	covered.emit()
	await action.call()
	await tree.process_frame  # one hidden frame: the new view renders (and compiles shaders) under cover
	await tree.process_frame
	if hold > 0.0:
		await tree.create_timer(hold, true).timeout  # process_always timer: runs while paused
	tree.paused = was_paused
	await _run(0.0, in_t, Tween.EASE_OUT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false

func change_scene(path: String, out_t := 0.25, in_t := 0.3) -> void:
	if busy:
		return
	ResourceLoader.load_threaded_request(path)  # loading starts now and overlaps the fade-out
	var swap := func() -> void:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		var scene := ResourceLoader.load_threaded_get(path) as PackedScene
		if scene == null:
			push_error("Transition: could not load %s, staying in the current scene" % path)
		else:
			get_tree().change_scene_to_packed(scene)  # new scene enters the tree at the end of this frame
	await through(swap, out_t, in_t)
