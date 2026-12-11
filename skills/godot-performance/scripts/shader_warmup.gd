# Loading-screen warm-up for Godot 4.4+: shows scenes (effects, enemies, props) for a few frames in front of the camera,
# hidden behind an opaque loading UI, so their shaders/pipelines are compiled before gameplay instead of on first use.
# Returns how many pipeline compilations happened, per Performance.PIPELINE_COMPILATIONS_* monitor.
# Needed most on the Compatibility renderer (no ubershaders). On Forward+/Mobile use it to MEASURE: run warm() during loading,
# then call snapshot() before/after a play session; "surface"/"draw" still rising in play = something was not preloaded.
# NOT RUN in Godot when written (no engine in the authoring environment); syntax-checked with gdparse only.
#
#   var warmup := preload("res://shader_warmup.gd").new()
#   add_child(warmup)                                   # loading screen (opaque CanvasLayer) must already be visible
#   var cam := get_viewport().get_camera_3d()
#   var report: Dictionary = await warmup.warm([HIT_FX, FIRE_FX, SLIME], cam.global_position - cam.global_basis.z * 5.0)
#   print(report)                                       # {"canvas":0, "mesh":12, "surface":7, "draw":0, "specialization":3}
extends Node

const MONITORS := {
	"canvas": Performance.PIPELINE_COMPILATIONS_CANVAS,
	"mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"surface": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"specialization": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
}


static func snapshot() -> Dictionary:
	var d := {}
	for k: String in MONITORS:
		d[k] = int(Performance.get_monitor(MONITORS[k]))
	return d


## after - before. shortcut: assumes the monitors are running totals; if your Godot version reports per-frame counts, sum snapshot() every frame instead.
static func delta(before: Dictionary, after: Dictionary) -> Dictionary:
	var d := {}
	for k: String in before:
		d[k] = int(after[k]) - int(before[k])
	return d


## scenes: Array of PackedScene. anchor: a world position the camera can see (the loading UI covers it). frames: how long each stays.
func warm(scenes: Array, anchor: Vector3, frames: int = 3) -> Dictionary:
	var before := snapshot()
	var spawned: Array[Node] = []
	for ps: PackedScene in scenes:
		var n := ps.instantiate()
		add_child(n)
		if n is Node3D:
			(n as Node3D).global_position = anchor
		var nodes: Array = n.find_children("*", "", true, false)
		nodes.append(n)
		for p: Node in nodes:
			if p is GPUParticles3D or p is GPUParticles2D:
				p.set("emitting", true)  # one-shot emitters compile nothing until they emit
		spawned.append(n)
	for _i in range(maxi(frames, 1)):
		await get_tree().process_frame
	for n in spawned:
		n.queue_free()
	return delta(before, snapshot())
