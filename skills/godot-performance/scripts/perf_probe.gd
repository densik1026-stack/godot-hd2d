# Frame-time / render-load probe for Godot 4 (4.4+). Add as a child node or as an autoload (Project Settings -> Globals).
# Measures wall-clock frame time every frame (ms, not FPS) and samples Performance monitors every `sample_every` frames.
# Writes a JSON report. Headless note: Performance.RENDER_* monitors (draw calls, primitives, objects, video mem) are 0
# with --headless (dummy renderer); frame time / node count / process time still work, but frame time is not GPU-bound.
#
#   var probe := preload("res://perf_probe.gd").new()
#   add_child(probe)
#   probe.finished.connect(func(r): print(r.frame_ms.p95))
#   probe.start("user://perf/forest_before.json", 20.0, 0, "forest_before")
#
# No code needed: as an autoload, run `godot --path . -- --perf-out=C:/tmp/r.json --perf-sec=20 --perf-quit`
extends Node

signal finished(report: Dictionary)

@export var sample_every := 5      ## sample Performance monitors every N frames
@export var warmup_frames := 10    ## frames dropped at the start (shader compile, scene settle)
@export var show_label := false: set = set_show_label
@export var toggle_key: Key = KEY_F3  ## toggles the on-screen label (only while the node is in the tree)

var running := false
var _tag := ""
var _path := ""
var _max_frames := 0
var _duration_usec := 0
var _start_usec := 0
var _last_usec := 0
var _warm_left := 0
var _frame_ms := PackedFloat64Array()
var _sums := {}
var _samples := 0
var _quit_when_done := false
var _layer: CanvasLayer
var _label: Label
var _label_next_usec := 0
var _ema_ms := 16.7

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep measuring while the game is paused
	var out := ""
	var sec := 20.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf-out="): out = a.substr(11)
		elif a.begins_with("--perf-sec="): sec = float(a.substr(11))
		elif a == "--perf-quit": _quit_when_done = true
		elif a == "--perf-label": show_label = true
	if out != "":
		start(out, sec, 0, "cmdline")

## report_path: absolute or user:// path. duration_sec and max_frames: whichever hits first stops it (max_frames 0 = no limit).
func start(report_path: String, duration_sec := 10.0, max_frames := 0, tag := "") -> void:
	_path = report_path
	_max_frames = max_frames
	_duration_usec = int(duration_sec * 1_000_000.0)
	_tag = tag
	_frame_ms.clear()
	_sums.clear()
	_samples = 0
	_warm_left = warmup_frames
	_start_usec = Time.get_ticks_usec()
	_last_usec = _start_usec
	running = true

func set_show_label(v: bool) -> void:
	show_label = v
	if v and _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 128
		_label = Label.new()
		_label.position = Vector2(8, 8)
		_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_label.add_theme_constant_override("outline_size", 4)
		_layer.add_child(_label)
		add_child(_layer)
	if _layer:
		_layer.visible = v

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == toggle_key:
		show_label = not show_label

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt_ms := (now - _last_usec) / 1000.0
	_last_usec = now
	_ema_ms = lerpf(_ema_ms, dt_ms, 0.1)
	if show_label and now >= _label_next_usec:
		_label_next_usec = now + 250_000
		_label.text = "%.1f ms (%d fps)  draws %d  prims %d  objs %d  vram %.0f MB  nodes %d" % [
			_ema_ms, roundi(1000.0 / maxf(_ema_ms, 0.001)),
			_mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			_mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), _mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			_mon(Performance.OBJECT_NODE_COUNT)]
	if not running:
		return
	if _warm_left > 0:
		_warm_left -= 1
		if _warm_left == 0:
			_start_usec = now
		return
	_frame_ms.append(dt_ms)
	if _frame_ms.size() % sample_every == 0:
		_sample()
	if (_max_frames > 0 and _frame_ms.size() >= _max_frames) or now - _start_usec >= _duration_usec:
		_finish(now)

func _mon(m: Performance.Monitor) -> float:
	return Performance.get_monitor(m)

func _add(key: String, v: float) -> void:
	_sums[key] = _sums.get(key, 0.0) + v

func _sample() -> void:
	_samples += 1
	_add("draw_calls", _mon(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_add("primitives", _mon(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_add("objects", _mon(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_add("video_mem_mb", _mon(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	_add("process_ms", _mon(Performance.TIME_PROCESS) * 1000.0)          # seconds -> ms; script+engine CPU, not GPU wait
	_add("physics_ms", _mon(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	_add("static_mem_mb", _mon(Performance.MEMORY_STATIC) / 1048576.0)   # debug builds only (0 in release)
	_add("node_count", _mon(Performance.OBJECT_NODE_COUNT))

func _avg(key: String) -> float:
	return _sums.get(key, 0.0) / maxi(_samples, 1)

func _finish(now: int) -> void:
	running = false
	if _samples == 0:
		_sample()
	var s := _frame_ms.duplicate()
	s.sort()
	var n := s.size()
	var total := 0.0
	var over := 0
	for v in s:
		total += v
		if v > 16.667: over += 1
	var avg_ms := total / n
	var report := {
		"tag": _tag,
		"godot": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"display_driver": DisplayServer.get_name(),
		"headless": DisplayServer.get_name() == "headless",
		"debug_build": OS.is_debug_build(),
		"frames": n,
		"duration_sec": (now - _start_usec) / 1_000_000.0,
		"sample_every": sample_every,
		"samples": _samples,
		"frame_ms": {  # percentile = nearest-rank
			"avg": avg_ms, "min": s[0], "p50": s[clampi(ceili(0.50 * n) - 1, 0, n - 1)],
			"p95": s[clampi(ceili(0.95 * n) - 1, 0, n - 1)], "p99": s[clampi(ceili(0.99 * n) - 1, 0, n - 1)], "max": s[n - 1],
		},
		"fps_avg": 1000.0 / maxf(avg_ms, 0.0001),
		"frames_over_16_7ms_pct": 100.0 * over / n,
		"process_ms_avg": _avg("process_ms"),
		"physics_ms_avg": _avg("physics_ms"),
		"draw_calls_avg": _avg("draw_calls"),
		"primitives_avg": _avg("primitives"),
		"objects_avg": _avg("objects"),
		"video_mem_mb_avg": _avg("video_mem_mb"),
		"static_mem_mb_avg": _avg("static_mem_mb"),
		"node_count_avg": _avg("node_count"),
	}
	report["write_ok"] = _write(report)
	finished.emit(report)
	if _quit_when_done:
		get_tree().quit(0 if report["write_ok"] else 1)

func _write(report: Dictionary) -> bool:
	if _path == "":
		return false
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		push_error("perf_probe: cannot write %s (%s)" % [_path, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(report, "\t"))
	return true
