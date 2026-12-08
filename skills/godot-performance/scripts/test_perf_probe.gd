# Self-test for perf_probe.gd. Run (always under a timeout; a script error can hang Godot):
#   timeout 120 godot --headless --script <abs path>/test_perf_probe.gd
#   timeout 120 godot --rendering-method forward_plus --script <abs path>/test_perf_probe.gd   # real draw-call numbers
# Builds 200 boxes three ways (unique materials / one shared material / one MultiMesh), probes each for 120 frames.
# Draw-call numbers are only printed, never asserted: they are 0 headless and renderer-dependent otherwise.
extends SceneTree

const N := 200
const FRAMES := 120
const REQUIRED := ["tag", "godot", "renderer", "frames", "duration_sec", "frame_ms", "fps_avg", "process_ms_avg",
	"physics_ms_avg", "draw_calls_avg", "primitives_avg", "objects_avg", "video_mem_mb_avg", "node_count_avg"]
const FRAME_KEYS := ["avg", "min", "p50", "p95", "p99", "max"]

var _errors: Array[String] = []

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # no-op headless; makes frame time reflect work
	OS.low_processor_usage_mode = false
	print("vsync=", DisplayServer.window_get_vsync_mode(), " max_fps=", Engine.max_fps, " low_proc=", OS.low_processor_usage_mode, " sleep_us=", OS.low_processor_usage_mode_sleep_usec)
	_run()

func _check(ok: bool, msg: String) -> void:
	if not ok:
		_errors.append(msg)

func _build(variant: String) -> Node3D:
	var world := Node3D.new()
	var cam := Camera3D.new()
	cam.position = Vector3(0, 12, 30)
	world.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0))
	world.add_child(DirectionalLight3D.new())
	var box := BoxMesh.new()
	var shared := StandardMaterial3D.new()
	var grid := func(i: int) -> Vector3: return Vector3((i % 20 - 10) * 2.0, 0, (i / 20 - 5) * 2.0)
	if variant == "multimesh":
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D  # must be set before instance_count
		mm.mesh = box
		mm.instance_count = N
		for i in N:
			mm.set_instance_transform(i, Transform3D(Basis(), grid.call(i)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		world.add_child(mmi)
	else:
		for i in N:
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.position = grid.call(i)
			if variant == "unique_material":
				mi.material_override = StandardMaterial3D.new()
			elif variant == "shared_material":
				mi.material_override = shared
			world.add_child(mi)
	return world

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _run() -> void:
	var probe_script: GDScript = load(get_script().resource_path.get_base_dir().path_join("perf_probe.gd"))
	var dir := OS.get_temp_dir().path_join("godot_perf_probe_test")
	var reports := {}
	for variant in ["unique_material", "shared_material", "multimesh"]:
		var world := _build(variant)
		root.add_child(world)
		var probe: Node = probe_script.new()
		probe.warmup_frames = 10
		probe.sample_every = 5
		root.add_child(probe)
		var path := dir.path_join(variant + ".json")
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		probe.start(path, 60.0, FRAMES, variant)
		var rep: Dictionary = await probe.finished
		var j: Variant = _read_json(path)
		_check(rep.get("write_ok", false), "%s: report not written" % variant)
		_check(j is Dictionary, "%s: report file missing or not JSON (%s)" % [variant, path])
		if j is Dictionary:
			for k in REQUIRED:
				_check(j.has(k), "%s: missing key %s" % [variant, k])
			if j.has("frame_ms"):
				for k in FRAME_KEYS:
					_check(j["frame_ms"].has(k), "%s: missing frame_ms.%s" % [variant, k])
				var f: Dictionary = j["frame_ms"]
				_check(f["min"] <= f["avg"] and f["avg"] <= f["p95"] and f["p95"] <= f["max"],
					"%s: order min<=avg<=p95<=max violated %s" % [variant, f])
				_check(f["p50"] <= f["p95"] and f["p95"] <= f["p99"] and f["p99"] <= f["max"], "%s: percentile order" % variant)
			_check(int(j.get("frames", 0)) == FRAMES, "%s: frames %s != %d" % [variant, j.get("frames"), FRAMES])
			reports[variant] = j
		print("--- %s ---\n%s" % [variant, JSON.stringify(j, "  ")])
		world.queue_free()
		probe.queue_free()
		await process_frame
		await process_frame
	if reports.has("unique_material") and reports.has("multimesh"):  # node count is a non-render monitor, valid headless
		_check(reports["unique_material"]["node_count_avg"] > reports["multimesh"]["node_count_avg"] + N / 2.0,
			"node_count: 200 MeshInstance3D should exceed MultiMesh scene")
	var dc := []
	for v in reports:
		dc.append("%s draws=%.0f prims=%.0f avg=%.3fms p95=%.3fms" % [v, reports[v]["draw_calls_avg"],
			reports[v]["primitives_avg"], reports[v]["frame_ms"]["avg"], reports[v]["frame_ms"]["p95"]])
	print("SUMMARY (%s, %s): %s" % [DisplayServer.get_name(), RenderingServer.get_current_rendering_method(), " | ".join(dc)])
	if _errors.is_empty():
		print("PASS test_perf_probe")
		quit(0)
	else:
		for e in _errors:
			printerr("FAIL: " + e)
		quit(1)
