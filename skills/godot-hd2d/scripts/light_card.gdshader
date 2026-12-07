// Fake light card — painterly value push/pull (technique: Eastshade "Making Beautiful Top-down Worlds" [t=0:07:45]).
// Godot implementation is ours (not from the video), not run-tested.
// Use on a QuadMesh MeshInstance3D floating between camera and ground; set GeometryInstance3D > Cast Shadow = Off.
// Dark card: tint dark blue/purple, alpha 0.2-0.4. Bright card: warm yellow, alpha 0.1-0.25.
// For a glow-like bright card, change blend_mix to blend_add.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.15, 0.12, 0.3, 0.3);
uniform sampler2D mask : hint_default_white, filter_linear; // optional painterly / noise texture
uniform float softness : hint_range(0.01, 1.0) = 0.6;      // edge falloff of the card
uniform bool radial = true;                                // false: vertical gradient (light shaft)

void fragment() {
	float edge;
	if (radial) {
		edge = 1.0 - smoothstep(1.0 - softness, 1.0, length(UV * 2.0 - 1.0));
	} else {
		edge = (1.0 - UV.y) * (1.0 - smoothstep(1.0 - softness, 1.0, abs(UV.x * 2.0 - 1.0)));
	}
	ALBEDO = tint.rgb;
	ALPHA = tint.a * edge * texture(mask, UV).r;
}
