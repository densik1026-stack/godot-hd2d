# test_outline.gd — self-test for pixel-outline (Godot 4.5+, tested on 4.7.2). Copy the scripts/ folder into a project.
#
# Logic test (headless):
#   godot --headless --path <project> -s res://<dir>/test_outline.gd
# Render test (needs a window + Forward+; writes PNGs and metrics.json):
#   godot --path <project> --resolution 1280x720 -s res://<dir>/test_outline.gd -- --render --out=C:/tmp/outline_shots
#
# Render checks (all on the same test scene: floor to the horizon, box, stairs, cylinder, house, Sprite3D):
#   - far grazing floor (60-80 m): debug masks < 0.5 % of the patch, also while the camera pans (no false lines/shimmer)
#   - box silhouette present; lines change pixels in the box area
#   - masked mode: marked buildings outlined; Sprite3D and floor pixels identical with lines on/off
#   - sprite_pixel_outline: figure kept, texel outline drawn (via PixelOutline.outline_sprite)
#   - also run at 1/4 resolution in a SubViewport (pixelated 3D, godot-hd2d 06)
#   - lines never added to sky; GPU ms with lines on/off reported (perf)
# Exit code 0 = PASS, 1 = FAIL. Last line prints "PASS" or "FAIL: ...".
extends SceneTree

const PixelOutlineScript := preload("pixel_outline.gd")

var fails: PackedStringArray = []
var out_dir := ""

func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	var render := false
	for a in OS.get_cmdline_user_args():
		if a == "--render":
			render = true
		elif a.begins_with("--out="):
			out_dir = a.substr(6)
	await process_frame
	await logic_tests()
	if render:
		await render_tests(false, 1)
		await render_tests(true, 1)
		await render_tests(false, 4) # pixelated: SubViewport at 1/4 resolution, nearest upscale
	print("PASS" if fails.is_empty() else "FAIL: " + "; ".join(fails))
	quit(0 if fails.is_empty() else 1)

# ---------------------------------------------------------------- logic
func logic_tests() -> void:
	print("[logic]")
	var s1: Shader = load((get_script() as Script).resource_path.get_base_dir() + "/pixel_outline.gdshader")
	var s2: Shader = load((get_script() as Script).resource_path.get_base_dir() + "/pixel_outline_masked.gdshader")
	check(s1 != null and s1.get_mode() == Shader.MODE_SPATIAL, "pixel_outline.gdshader loads as spatial")
	check(s2 != null and "stencil_mode read, compare_equal, 1" in s2.code, "masked shader reads stencil == 1")

	var world := Node3D.new()
	root.add_child(world)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 24.5
	world.add_child(cam)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -40, 0)
	world.add_child(sun)
	var po = PixelOutlineScript.new()
	po.camera = cam
	po.sun = sun
	po.sprite_pixel_size = 0.049
	world.add_child(po)
	await process_frame
	await process_frame
	check(po.quad.get_parent() == cam, "quad is parented to the camera")
	check(po.material.render_priority == Material.RENDER_PRIORITY_MIN, "render_priority = -128 (sprites draw over lines)")
	check(po.line_px_for(1080) == 2 and po.line_px_for(2160) == 4, "line width follows sprite texel: 1080p=2px, 2160p=4px")
	po.sprite_pixel_size = 0.0
	check(po.line_px_for(1080) == 1, "no reference -> 1 px")
	po.reference_height = 360
	check(po.line_px_for(1080) == 3 and po.line_px_for(500) == 1, "reference_height 360 -> 1080p=3px, tiny window>=1px")
	po.reference_height = 0
	var ld: Vector3 = po.material.get_shader_parameter("light_dir_world")
	check(ld.is_equal_approx(-sun.global_transform.basis.z), "light_dir_world follows the sun")
	po.strength = 0
	check(not po.quad.visible, "strength 0 hides the quad (zero cost)")
	po.strength = 3
	check(po.quad.visible and is_equal_approx(po.material.get_shader_parameter("outline_darken"), 0.75), "strength 3 preset applied")

	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	box.mesh.surface_set_material(0, m)
	var child := MeshInstance3D.new()
	child.mesh = BoxMesh.new()
	child.material_override = StandardMaterial3D.new()
	box.add_child(child)
	check(PixelOutlineScript.mark(box) == 2, "mark() reaches mesh + override materials recursively")
	check(m.stencil_mode == BaseMaterial3D.STENCIL_MODE_CUSTOM and m.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE \
		and m.stencil_compare == BaseMaterial3D.STENCIL_COMPARE_ALWAYS and m.stencil_reference == 1, "mark() writes stencil 1")
	PixelOutlineScript.mark(box, false)
	check(m.stencil_mode == BaseMaterial3D.STENCIL_MODE_DISABLED, "mark(on=false) clears it")
	box.free()
	world.queue_free()
	await process_frame

# ---------------------------------------------------------------- render
var world: Node3D
var cam: Camera3D
var po: Node
var sprite: Sprite3D
var buildings: Node3D
var vp: Viewport  # the viewport being tested (root, or the pixelation SubViewport)

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func add_mesh(parent: Node, mesh: Mesh, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat(c)
	parent.add_child(mi)
	return mi

func build_scene(ortho: bool, parent: Node) -> void:
	world = Node3D.new()
	parent.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("7fa6cf")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8a86b8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-40, -40, 0)
	sun.light_color = Color("ffc88a")
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	world.add_child(sun)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(400, 400)
	add_mesh(world, floor_mesh, Vector3.ZERO, Color("6f8a5a"))
	buildings = Node3D.new()
	world.add_child(buildings)
	var box := BoxMesh.new()
	box.size = Vector3(2, 2, 2)
	add_mesh(buildings, box, Vector3(0, 1, 0), Color("c8844a"))
	for i in 4: # stairs
		var step := BoxMesh.new()
		step.size = Vector3(2, 0.4 * (i + 1), 0.6)
		add_mesh(buildings, step, Vector3(4.5, 0.2 * (i + 1), 0.9 - 0.6 * i), Color("b0a48c"))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.7
	cyl.bottom_radius = 0.7
	cyl.height = 3.0
	cyl.radial_segments = 16
	add_mesh(buildings, cyl, Vector3(-4, 1.5, 1), Color("9aa7b5"))
	var house := BoxMesh.new()
	house.size = Vector3(5, 3, 4)
	add_mesh(buildings, house, Vector3(-1, 1.5, -9), Color("d9c9a3"))
	var roof := PrismMesh.new()
	roof.size = Vector3(5.6, 1.8, 4.4)
	var r := add_mesh(buildings, roof, Vector3(-1, 3.9, -9), Color("8c3b32"))
	r.rotation_degrees.y = 90
	for i in 6: # far props: distance shimmer check
		add_mesh(buildings, box, Vector3(-12 + i * 5, 1, -35 - i * 6), Color("a08060"))

	sprite = Sprite3D.new() # same settings as the game: discard, fixed-Y billboard, nearest
	var img := Image.create(18, 26, false, Image.FORMAT_RGBA8)
	for y in range(1, 25):
		for x in range(1, 17):
			var dx := (x - 8.5) / 7.5
			var dy := (y - 12.5) / 11.5
			if dx * dx + dy * dy * 0.6 < 1.0:
				img.set_pixel(x, y, Color("3b6ea8") if y > 10 else Color("f0c8a0"))
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.pixel_size = 0.08
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.position = Vector3(1.3, 1.04, 2.2)
	world.add_child(sprite)

	cam = Camera3D.new()
	if ortho:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 16.0
	else:
		cam.fov = 30.0
	cam.far = 500.0
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 9, 24), Vector3(0, 1, -6))
	cam.make_current()

func frames(n: int) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw

func grab() -> Image:
	await frames(6)
	return vp.get_texture().get_image()

func save(img: Image, name: String, scale := 1) -> void:
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var im := img
		if scale > 1:
			im = img.duplicate()
			im.resize(img.get_width() * scale, img.get_height() * scale, Image.INTERPOLATE_NEAREST)
		im.save_png(out_dir.path_join(name + ".png"))

func rect_around(points: Array, pad: int) -> Rect2i:
	var r := Rect2(cam.unproject_position(points[0]), Vector2.ZERO)
	for p in points:
		r = r.expand(cam.unproject_position(p))
	return Rect2i(r.grow(pad))

func diff(ca: Color, cb: Color) -> float:
	return absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)

func changed(a: Image, b: Image, r: Rect2i) -> int:
	var n := 0
	r = r.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if diff(a.get_pixel(x, y), b.get_pixel(x, y)) > 0.03:
				n += 1
	return n

func mask_frac(dbg: Image, r: Rect2i) -> float:
	var n := 0
	r = r.intersection(Rect2i(Vector2i.ZERO, dbg.get_size()))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := dbg.get_pixel(x, y)
			if c.r > 0.1 or c.g > 0.1 or c.b > 0.1:
				n += 1
	return float(n) / maxf(1.0, r.get_area())

## Sky pixels are the ones the debug view discarded (debug == off there). Lines must never touch them.
func sky_touched(off: Image, on: Image, dbg: Image) -> int:
	var n := 0
	for y in off.get_height():
		for x in off.get_width():
			var co := off.get_pixel(x, y)
			if diff(dbg.get_pixel(x, y), co) < 0.01 and diff(on.get_pixel(x, y), co) > 0.03:
				n += 1
	return n

func gpu_ms(n: int) -> float:
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await frames(10)
	var t := 0.0
	for i in n:
		await RenderingServer.frame_post_draw
		t += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	return t / n

func render_tests(ortho: bool, shrink: int) -> void:
	var tag := ("ortho" if ortho else "persp") + ("_px%d" % shrink if shrink > 1 else "")
	print("[render %s] %s" % [tag, RenderingServer.get_video_adapter_name()])
	var holder: Node = null
	vp = root
	if shrink > 1: # godot-hd2d 06: SubViewportContainer(stretch, shrink, nearest) > SubViewport > everything 3D
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.stretch_shrink = shrink
		svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(svc)
		var sv := SubViewport.new()
		svc.add_child(sv)
		holder = svc
		vp = sv
		build_scene(ortho, sv)
	else:
		build_scene(ortho, root)
	po = PixelOutlineScript.new()
	po.camera = cam
	po.sun = world.get_node("Sun")
	world.add_child(po)
	await frames(2)
	var up := shrink # saved PNGs are upscaled back to window size for viewing

	po.strength = 0
	var off := await grab()
	var ms_off := await gpu_ms(120)
	po.strength = 2
	var on_all := await grab()
	var ms_on := await gpu_ms(120)
	po.material.set_shader_parameter("debug_view", true)
	var dbg := await grab()
	# shimmer: pan the camera by sub-pixel steps; the far floor must stay line-free in every frame
	var far_r := rect_around([Vector3(8, 0, -16), Vector3(16, 0, -26)], 0) if ortho 		else rect_around([Vector3(14, 0, -36), Vector3(24, 0, -46)], 0) # 60-75 m away, grazing
	var pan_max := 0.0
	var start := cam.position
	for i in 16:
		cam.position = start + Vector3(0.037 * i, 0.011 * i, -0.023 * i)
		pan_max = maxf(pan_max, mask_frac(await grab(), far_r))
	cam.position = start
	dbg = await grab()
	po.material.set_shader_parameter("debug_view", false)
	save(off, tag + "_0_off", up)
	save(on_all, tag + "_1_on_all", up)
	save(dbg, tag + "_2_debug", up)

	# masked mode: only buildings are marked; the floor and the sprite stay unmarked
	PixelOutlineScript.mark(buildings)
	po.material.shader = PixelOutlineScript.SHADER_MASKED
	var on_masked := await grab()
	save(on_masked, tag + "_3_on_masked", up)
	# Sprite3D texel outline (sprite_pixel_outline.gdshader) on top of masked mode
	PixelOutlineScript.outline_sprite(sprite)
	var spr_outlined := await grab()
	save(spr_outlined, tag + "_4_sprite_outline", up)
	sprite.material_override = null
	po.material.shader = PixelOutlineScript.SHADER_ALL
	var sc := Vector2i(cam.unproject_position(sprite.position))
	var spr_ring := rect_around([sprite.position + Vector3(-0.9, -1.2, 0), sprite.position + Vector3(0.9, 1.2, 0)], 2)
	var ring_changed := changed(on_masked, spr_outlined, spr_ring)
	var center_same := diff(on_masked.get_pixelv(sc), spr_outlined.get_pixelv(sc)) < 0.03
	print("  sprite texel outline: changed=%d center_same=%s" % [ring_changed, center_same])
	check(center_same, tag + ": sprite shader keeps the figure (Sprite3D feeds texture_albedo, billboard ok)")
	check(ring_changed > 20 / (shrink * shrink), tag + ": sprite texel outline drawn")

	var box_r := rect_around([Vector3(-1, 0, -1), Vector3(1, 2, 1), Vector3(-1, 2, 1), Vector3(1, 0, -1)], 3)
	var spr_r := rect_around([sprite.position + Vector3(-0.5, -0.9, 0), sprite.position + Vector3(0.5, 0.9, 0)], -3 / shrink)
	var near_floor_r := rect_around([Vector3(-9, 0, 6), Vector3(-6, 0, 9)], 0)
	var box_changed := changed(off, on_all, box_r)
	var far_frac := mask_frac(dbg, far_r)
	var near_frac := mask_frac(dbg, near_floor_r)
	var spr_all := changed(off, on_all, spr_r)
	var spr_masked := changed(off, on_masked, spr_r)
	var floor_masked := changed(off, on_masked, near_floor_r)
	var sky := sky_touched(off, on_all, dbg)
	print("  box changed=%d | far floor %s mask=%.4f pan max=%.4f | near floor mask=%.4f | sprite changed all=%d masked=%d | sky=%d | gpu off=%.3f on=%.3f ms" % [
		box_changed, far_r, far_frac, pan_max, near_frac, spr_all, spr_masked, sky, ms_off, ms_on])
	check(box_changed > 40 / (shrink * shrink), tag + ": box silhouette/creases drawn")
	check(far_frac < 0.005 and pan_max < 0.005, tag + ": no false lines on the far grazing floor, also while panning")
	check(near_frac < 0.005, tag + ": no lines on flat near floor")
	check(changed(off, on_masked, box_r) > 40 / (shrink * shrink), tag + ": masked mode still outlines stencil-marked buildings")
	check(spr_masked == 0, tag + ": masked mode leaves the Sprite3D untouched")
	check(floor_masked == 0, tag + ": masked mode leaves the unmarked floor untouched")
	check(sky == 0, tag + ": sky untouched")
	if out_dir != "":
		var f := FileAccess.open(out_dir.path_join(tag + "_metrics.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"box_changed": box_changed, "far_floor_mask": far_frac, "far_floor_pan_max": pan_max,
			"near_floor_mask": near_frac, "sprite_changed_all": spr_all, "sprite_changed_masked": spr_masked, "sky_touched": sky,
			"gpu_ms_off": ms_off, "gpu_ms_on": ms_on, "resolution": [off.get_width(), off.get_height()],
			"adapter": RenderingServer.get_video_adapter_name()}, "  "))
	world.queue_free()
	if holder:
		holder.queue_free()
	await frames(2)
