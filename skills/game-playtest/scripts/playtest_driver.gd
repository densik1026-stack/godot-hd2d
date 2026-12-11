extends SceneTree
## 게임을 대신 조작하는 드라이버. 게임 프로젝트를 고치지 않고 밖에서 끼워 넣는다:
##   godot --path <프로젝트> --write-movie out/run.avi --fixed-fps 30 --script <절대경로>/playtest_driver.gd -- plan.json out 30
## 보통은 playtest.py 가 이 줄을 만들어 실행한다. 표식은 엔진 오류와 순서가 섞이지 않게 stderr 로 낸다.

var plan := {}
var out := ""
var fps := 30.0
var t := 0.0
var fails := 0
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[1]
	fps = float(args[2])
	plan = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	DirAccess.make_dir_recursive_absolute(out.path_join("shots"))
	_run.call_deferred()


func _process(delta: float) -> bool:
	t += delta
	return false


func _say(msg: String) -> void:
	printerr("[playtest] t=%.2f %s" % [t, msg])


func _fail(msg: String) -> void:
	fails += 1
	_say("FAIL " + msg)


## 게임 시간(타이머)이 아니라 프레임을 센다: 히트스톱(time_scale 0)·일시정지 중에도 계획이 멈추지 않는다.
func _wait(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * fps)):
		await process_frame


func _action(name: String, pressed: bool) -> bool:
	if not InputMap.has_action(name):
		if pressed:
			_fail("없는 액션 '%s' (있는 것: %s)" % [name, ", ".join(_user_actions())])
		return false
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = pressed
	Input.parse_input_event(ev)   # 상태(is_action_pressed)와 이벤트(_input, 버튼 포커스) 둘 다 흐른다
	return true


func _user_actions() -> Array:
	return InputMap.get_actions().filter(func(a: StringName) -> bool: return not String(a).begins_with("ui_"))


func _run() -> void:
	await process_frame   # 오토로드가 트리에 들어온 뒤
	var scene: String = plan.get("scene", ProjectSettings.get_setting("application/run/main_scene", ""))
	if scene == "" or change_scene_to_file(scene) != OK:
		_fail("씬을 열 수 없다: '%s'" % scene)
	await _wait(0.2)
	var steps: Array = plan.get("steps", [])
	for i in steps.size():
		_say("step %d %s" % [i, JSON.stringify(steps[i])])
		await _step(steps[i])
	await _wait(0.1)
	_say("orphans %d" % int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	_say("DONE fails=%d" % fails)
	quit(1 if fails else 0)


func _step(s: Dictionary) -> void:
	if s.has("wait"):
		await _wait(float(s["wait"]))
	elif s.has("press") or s.has("tap"):
		var a: String = s.get("press", s.get("tap", ""))
		if _action(a, true):
			await _wait(float(s.get("for", 0.1)))
			_action(a, false)
			await _wait(1.0 / fps)
	elif s.has("hold"):
		_action(s["hold"], true)
	elif s.has("release"):
		_action(s["release"], false)
	elif s.has("key"):
		var code := OS.find_keycode_from_string(s["key"])
		if code == KEY_NONE:
			_fail("모르는 키 '%s'" % s["key"])
			return
		for down in [true, false]:
			var k := InputEventKey.new()
			k.keycode = code
			k.physical_keycode = code
			k.pressed = down
			Input.parse_input_event(k)
			await _wait(float(s.get("for", 0.1)) if down else 1.0 / fps)
	elif s.has("click"):
		var pos := Vector2(s["click"][0], s["click"][1])
		var mv := InputEventMouseMotion.new()
		mv.position = pos
		mv.global_position = pos
		Input.parse_input_event(mv)
		await _wait(2.0 / fps)
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.position = pos
			b.global_position = pos
			b.pressed = down
			Input.parse_input_event(b)
			await _wait(2.0 / fps)
	elif s.has("shot"):
		await RenderingServer.frame_post_draw
		var path := out.path_join("shots").path_join("%s.png" % s["shot"])
		if root.get_texture().get_image().save_png(path) != OK:
			_fail("스크린샷 저장 실패 " + path)
	elif s.has("expect") or s.has("log"):
		_probe(s.get("expect", s.get("log", {})), s.has("expect"))
	elif s.has("monkey"):
		await _monkey(float(s["monkey"]), int(s.get("seed", 1)), s.get("actions", []))
	elif s.has("dump"):
		_dump()
	else:
		_fail("모르는 단계 %s" % JSON.stringify(s))


func _probe(q: Dictionary, check: bool) -> void:
	var node := root.get_node_or_null(NodePath(String(q.get("node", ""))))
	var op: String = q.get("op", "exists")
	if node == null:
		if check and op != "missing":
			_fail("노드 없음 %s" % q.get("node", ""))
		return
	if op == "missing":
		_fail("없어야 할 노드가 있다 %s" % q["node"])
		return
	if not q.has("prop"):
		return
	var v: Variant = node.get_indexed(NodePath(String(q["prop"])))
	_say("value %s:%s = %s" % [q["node"], q["prop"], v])
	if not check or op == "exists":
		return
	var want: Variant = q.get("value")
	var ok := false
	match op:
		"==": ok = v == want
		"!=": ok = v != want
		">": ok = v > want
		"<": ok = v < want
		">=": ok = v >= want
		"<=": ok = v <= want
		_: _fail("모르는 op '%s'" % op)
	if not ok:
		_fail("expect %s:%s %s %s 인데 실제 %s" % [q["node"], q["prop"], op, want, v])


## 무작위 입력으로 충돌·스크립트 오류를 찾는다. 같은 seed 면 같은 입력열이라 다시 재현된다.
func _monkey(seconds: float, p_seed: int, actions: Array) -> void:
	rng.seed = p_seed
	if actions.is_empty():
		actions = _user_actions() + ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right"]
	var end := t + seconds
	var n := 0
	while t < end:
		var a := String(actions[rng.randi() % actions.size()])
		_say("monkey %s" % a)
		_action(a, true)
		await _wait(rng.randf_range(0.05, 0.4))
		_action(a, false)
		await _wait(rng.randf_range(0.0, 0.2))
		n += 1
	_say("monkey 입력 %d회" % n)


func _dump() -> void:
	var lines: Array = ["# actions"]
	for a in _user_actions():
		var evs: Array = InputMap.action_get_events(a).map(func(e: InputEvent) -> String: return e.as_text())
		lines.append("%s : %s" % [a, ", ".join(evs)])
	lines.append("# tree (깊이 5)")
	_tree(root, 0, lines)
	var f := FileAccess.open(out.path_join("dump.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	_say("dump %d줄 -> dump.txt" % lines.size())


func _tree(n: Node, depth: int, lines: Array) -> void:
	var extra := ""
	if n is Control or n is Node2D:
		extra = "  pos=%s" % n.global_position
		if n is Control and (n as Control).is_visible_in_tree():
			extra += " size=%s" % (n as Control).size
	elif n is Node3D:
		extra = "  pos=%s" % (n as Node3D).global_position
	lines.append("%s%s [%s]%s" % ["  ".repeat(depth), n.name, n.get_class(), extra])
	if depth < 5:
		for c in n.get_children():
			_tree(c, depth + 1, lines)
