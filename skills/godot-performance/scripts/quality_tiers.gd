# Low / Medium / High quality presets for Godot 4 HD-2D scenes. High = whatever the art direction authored (nothing is overridden).
# Lower tiers only turn expensive things DOWN from the authored values, and High restores them (originals are remembered in node meta).
#
#   const Tiers := preload("res://quality_tiers.gd")
#   Tiers.apply(Tiers.Tier.LOW, get_tree(), $WorldEnvironment.environment)
#
# Groups you put nodes in (all optional):
#   "tier_shadow_optional"  small OmniLight3D/SpotLight3D whose shadow can go away on Low
#   "tier_sun"              the DirectionalLight3D (shadow max distance is scaled down on lower tiers)
#   "tier_particles"        GPUParticles3D/GPUParticles2D (amount_ratio is scaled down on lower tiers)
# Glow stays on at every tier (it is part of the look); A/B it with perf_probe.gd before touching it.
extends RefCounted

enum Tier { LOW, MEDIUM, HIGH }

const ENV_OFF := {  # Environment features switched off per tier (only if the scene had them on)
	Tier.LOW: ["ssao_enabled", "ssil_enabled", "sdfgi_enabled", "ssr_enabled", "volumetric_fog_enabled"],
	Tier.MEDIUM: ["ssil_enabled", "sdfgi_enabled", "ssr_enabled", "volumetric_fog_enabled"],
	Tier.HIGH: [],
}
const ENV_PROPS := ["ssao_enabled", "ssil_enabled", "sdfgi_enabled", "ssr_enabled", "volumetric_fog_enabled"]
const RENDER_SCALE := {Tier.LOW: 0.75, Tier.MEDIUM: 1.0, Tier.HIGH: 1.0}   # Viewport.scaling_3d_scale (UI is not scaled)
const SHADOW_ATLAS_MAX := {Tier.LOW: 2048, Tier.MEDIUM: 2048, Tier.HIGH: 1 << 30}  # cap, never raises the authored size
const SUN_DISTANCE_MUL := {Tier.LOW: 0.5, Tier.MEDIUM: 0.75, Tier.HIGH: 1.0}
const PARTICLE_MUL := {Tier.LOW: 0.4, Tier.MEDIUM: 0.7, Tier.HIGH: 1.0}

static func _orig(o: Object, props: Array) -> Dictionary:
	if not o.has_meta(&"tier_orig"):
		var d := {}
		for p in props:
			d[p] = o.get(p)
		o.set_meta(&"tier_orig", d)
	return o.get_meta(&"tier_orig")

static func apply(tier: Tier, tree: SceneTree, env: Environment = null) -> void:
	if env:
		var eo := _orig(env, ENV_PROPS)
		for p in ENV_PROPS:
			env.set(p, eo[p] and not (p in ENV_OFF[tier]))
	var vp := tree.root
	var vo := _orig(vp, ["scaling_3d_scale", "positional_shadow_atlas_size"])
	vp.scaling_3d_scale = vo["scaling_3d_scale"] if tier == Tier.HIGH else RENDER_SCALE[tier]
	vp.positional_shadow_atlas_size = mini(vo["positional_shadow_atlas_size"], SHADOW_ATLAS_MAX[tier])
	for n in tree.get_nodes_in_group(&"tier_shadow_optional"):
		var o := _orig(n, ["shadow_enabled"])
		n.shadow_enabled = o["shadow_enabled"] and tier != Tier.LOW
	for n in tree.get_nodes_in_group(&"tier_sun"):
		var o := _orig(n, ["directional_shadow_max_distance"])
		n.directional_shadow_max_distance = o["directional_shadow_max_distance"] * SUN_DISTANCE_MUL[tier]
	for n in tree.get_nodes_in_group(&"tier_particles"):
		var o := _orig(n, ["amount_ratio"])
		n.amount_ratio = o["amount_ratio"] * PARTICLE_MUL[tier]
