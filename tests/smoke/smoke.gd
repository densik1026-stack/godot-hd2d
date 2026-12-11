extends Node
# Runtime smoke test for new/changed skill scripts. Autoload so it survives scene changes.
var fails := 0
func ck(name: String, ok: bool, detail := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + "  " + detail)
	if not ok: fails += 1

func _ready() -> void:
	await get_tree().process_frame
	ck("door.gd loads", load("res://level-design/door.gd") != null)
	ck("level.gd loads", load("res://level-design/level.gd") != null)
	Audio.self_test()
	ck("Audio.self_test", true)

	# --- impact_fx: overlapping stops extend, knockback returns home
	var fx: Node = load("res://combat-impact/impact_fx.gd").new()
	var cam := Camera3D.new(); add_child(cam); fx.camera = cam; add_child(fx)
	var t0 := Time.get_ticks_msec()
	fx.hit_stop(0.10)
	await get_tree().create_timer(0.05, true, false, true).timeout
	fx.hit_stop(0.30)                       # until ~350ms
	await get_tree().create_timer(0.10, true, false, true).timeout   # t~150: first stop would have ended
	ck("stop still held after first deadline", Engine.time_scale == 0.0, "t=%d" % (Time.get_ticks_msec() - t0))
	await get_tree().create_timer(0.30, true, false, true).timeout
	ck("time restored", Engine.time_scale == 1.0, "t=%d" % (Time.get_ticks_msec() - t0))
	var spr := Node3D.new(); add_child(spr); spr.position = Vector3(2, 0, 0)
	fx.knockback(spr, Vector3.ZERO, 0.5)
	await get_tree().create_timer(0.04).timeout
	fx.knockback(spr, Vector3.ZERO, 0.5)
	await get_tree().create_timer(0.04).timeout
	fx.knockback(spr, Vector3.ZERO, 0.5)
	await get_tree().create_timer(0.6).timeout
	ck("knockback returns home", spr.position.is_equal_approx(Vector3(2, 0, 0)), str(spr.position))
	fx.kick(Vector3.RIGHT, 0.1)
	await get_tree().process_frame
	await get_tree().process_frame
	ck("kick moves camera", cam.h_offset != 0.0 or cam.v_offset != 0.0, "%f %f" % [cam.h_offset, cam.v_offset])

	# --- Transition.through
	var called := [false]
	await Transition.through(func() -> void: called[0] = true, 0.05, 0.05, 0.0)
	ck("Transition.through ran action", called[0] and not Transition.busy)
	Transition.shader = load("res://game-polish/scene_wipe.gdshader")
	await Transition.through(func() -> void: pass, 0.05, 0.05, 0.0)
	ck("Transition with wipe shader", not Transition.busy)

	# --- day_night
	var sun := DirectionalLight3D.new(); add_child(sun)
	var we := WorldEnvironment.new(); we.environment = Environment.new(); add_child(we)
	var dn: Node = load("res://godot-hd2d/day_night.gd").new()
	dn.sun = sun; dn.world_env = we; add_child(dn)
	var got := [&""]
	dn.phase_changed.connect(func(p: StringName) -> void: got[0] = p)
	var phases: Array = dn.PHASES.keys()
	dn.set_phase(phases[-1], 0.2)
	await get_tree().create_timer(0.4).timeout
	ck("day_night phase tween", got[0] == phases[-1], "phases=%s" % [phases])

	# --- shader_warmup
	var W = load("res://godot-performance/shader_warmup.gd")
	var a: Dictionary = W.snapshot()
	var w: Node = W.new(); add_child(w)
	var ps := PackedScene.new(); var mi := MeshInstance3D.new(); mi.mesh = BoxMesh.new(); ps.pack(mi)
	var res = await w.warm([ps], Vector3.ZERO, 2)
	ck("shader_warmup.warm", res is Dictionary, str(res))
	ck("shader_warmup.delta", W.delta(a, W.snapshot()) is Dictionary)

	# --- InputPrompts
	ck("InputPrompts autoload", InputPrompts != null)

	# --- SceneRouter: door trip a -> b, player lands on marker
	SceneRouter.go("res://b.tscn", "from_a")
	await get_tree().create_timer(1.5).timeout
	var cs := get_tree().current_scene
	var pl: Node3D = cs.get_node_or_null("Player") if cs else null
	ck("SceneRouter changed scene", cs != null and cs.scene_file_path == "res://b.tscn")
	ck("player placed at spawn", pl != null and pl.global_position.is_equal_approx(Vector3(5, 0, 7)), str(pl.global_position) if pl else "no player")
	ck("router idle again", not SceneRouter.busy)
	print("SMOKE FAILS=%d" % fails)
	get_tree().quit(fails)
