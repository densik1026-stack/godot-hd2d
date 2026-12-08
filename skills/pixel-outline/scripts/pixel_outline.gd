# pixel_outline.gd — puts the full-screen outline quad on a Camera3D and keeps it in sync (Godot 4.5+ for `masked`).
#
#   var po := preload("res://fx/pixel_outline.gd").new()
#   po.sun = $Sun                       # highlight side + selout relief follow the sun
#   po.masked = true                    # only objects marked with PixelOutline.mark(); characters stay clean
#   po.sprite_pixel_size = 0.049        # line width = one sprite texel on screen (pixel density match)
#   add_child(po)
#   PixelOutline.mark($Town/Buildings)  # stencil opt-in for every StandardMaterial3D under the node
#   po.strength = 1                     # 0 off, 1 subtle, 2 standard, 3 strong (see references/04)
class_name PixelOutline
extends Node

const SHADER_ALL := preload("pixel_outline.gdshader")
const SHADER_MASKED := preload("pixel_outline_masked.gdshader")
const STENCIL_REF := 1
## Strength tiers. Values are shader uniforms; 0 hides the quad (zero cost).
const PRESETS := {
	1: {"outline_darken": 0.3, "fold_darken": 0.0, "highlight_strength": 0.0, "tint_amount": 0.25},
	2: {"outline_darken": 0.5, "fold_darken": 0.3, "highlight_strength": 0.35, "tint_amount": 0.35},
	3: {"outline_darken": 0.75, "fold_darken": 0.45, "highlight_strength": 0.6, "tint_amount": 0.45},
}

@export var camera: Camera3D            ## empty = the viewport's current camera
@export var sun: DirectionalLight3D     ## empty = keep light_dir_world as set on the material
@export var masked := false             ## true = stencil opt-in (pixel_outline_masked.gdshader)
@export_range(0, 3) var strength := 2: set = set_strength
## > 0: line width = this sprite pixel_size on screen (ortho: camera.size, perspective: reference_distance).
@export var sprite_pixel_size := 0.0
@export var reference_distance := 20.0  ## perspective only: distance where sprite texels are measured
## Used when sprite_pixel_size == 0: line width = round(viewport height / reference_height), min 1. 0 = always 1 px.
@export var reference_height := 0

var quad: MeshInstance3D
var material := ShaderMaterial.new()

func _ready() -> void:
	material.shader = SHADER_MASKED if masked else SHADER_ALL
	material.render_priority = Material.RENDER_PRIORITY_MIN # drawn first among transparents: sprites/particles cover lines
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2, 2)
	mesh.flip_faces = true
	quad = MeshInstance3D.new()
	quad.name = "PixelOutlineQuad"
	quad.mesh = mesh
	quad.material_override = material
	quad.extra_cull_margin = 16384.0 # never frustum-culled
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_strength(strength)
	_attach.call_deferred()

func _attach() -> void:
	var cam := camera if camera else get_viewport().get_camera_3d()
	assert(cam != null, "PixelOutline: no Camera3D")
	cam.add_child(quad)
	quad.position = Vector3(0, 0, -max(cam.near * 2.0, 0.1))
	sync()

func _process(_delta: float) -> void:
	if quad and quad.is_inside_tree():
		sync()

## Pushes line width and sun direction. Called every frame; cheap.
func sync() -> void:
	material.set_shader_parameter("line_px", float(line_px_for(get_viewport().get_visible_rect().size.y)))
	if sun:
		material.set_shader_parameter("light_dir_world", -sun.global_transform.basis.z)

func line_px_for(viewport_h: float) -> int:
	var cam: Camera3D = quad.get_parent() as Camera3D if quad else null
	if sprite_pixel_size > 0.0 and cam:
		var meters_on_screen := cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL \
			else 2.0 * reference_distance * tan(deg_to_rad(cam.fov) * 0.5)
		return maxi(1, roundi(sprite_pixel_size * viewport_h / meters_on_screen))
	if reference_height > 0:
		return maxi(1, roundi(viewport_h / reference_height))
	return 1

func set_strength(v: int) -> void:
	strength = clampi(v, 0, 3)
	if quad:
		quad.visible = strength > 0
	if PRESETS.has(strength):
		for k in PRESETS[strength]:
			material.set_shader_parameter(k, PRESETS[strength][k])

## Stencil opt-in for pixel_outline_masked: every StandardMaterial3D/ORMMaterial3D under `node`.
## Edits the material resources themselves (shared materials change everywhere they are used).
## Returns how many materials were changed. ShaderMaterials are skipped: add `stencil_mode write, compare_always, 1;`.
static func mark(node: Node, on := true) -> int:
	var count := 0
	for gi in [node] + node.find_children("*", "GeometryInstance3D", true, false):
		if not gi is GeometryInstance3D:
			continue
		var mats: Array[Material] = []
		if gi.material_override:
			mats.append(gi.material_override)
		if gi is MeshInstance3D and gi.mesh:
			for s in gi.mesh.get_surface_count():
				var m: Material = gi.get_surface_override_material(s)
				if m == null:
					m = gi.mesh.surface_get_material(s)
				if m:
					mats.append(m)
		for m in mats:
			if m is BaseMaterial3D:
				m.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM if on else BaseMaterial3D.STENCIL_MODE_DISABLED
				m.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
				m.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
				m.stencil_reference = STENCIL_REF
				count += 1
			else:
				push_warning("PixelOutline.mark: %s is not a BaseMaterial3D, add stencil_mode to its shader" % m)
	return count

const SPRITE_SHADER := preload("sprite_pixel_outline.gdshader")

## Texel outline for a Sprite3D / AnimatedSprite3D (sprite_pixel_outline.gdshader). Copies billboard/alpha settings
## and keeps `texture_albedo` bound: Godot does NOT pass the sprite texture to a material_override (tested 4.7.2).
static func outline_sprite(sprite: SpriteBase3D, outer := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SPRITE_SHADER
	m.set_shader_parameter("billboard", int(sprite.billboard))
	m.set_shader_parameter("outer", outer)
	sprite.material_override = m
	var bind := func() -> void:
		var t: Texture2D = sprite.texture if sprite is Sprite3D \
			else sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
		if t is AtlasTexture: # mesh UVs already point into the atlas
			t = t.atlas
		m.set_shader_parameter("texture_albedo", t)
	bind.call()
	if sprite is Sprite3D:
		sprite.texture_changed.connect(bind)
	else:
		sprite.frame_changed.connect(bind)
		sprite.animation_changed.connect(bind)
	return m
