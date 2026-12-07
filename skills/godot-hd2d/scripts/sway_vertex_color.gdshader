// Wavering objects driven by vertex colour — technique from Octopath (V8 [t=0:08:47]: R/G/B = three sway types, blendable).
// Godot implementation is ours (not from the video), not run-tested.
// Paint vertex colours in Blender: black = still, R/G/B = which sway (and how much). Export glTF with colours.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float alpha_scissor = 0.5;
uniform vec3 amplitude = vec3(0.04, 0.08, 0.02); // R: gentle sway, G: flutter (cloth, flags), B: slow lean (grass)
uniform vec3 speed = vec3(1.5, 4.0, 0.7);
uniform vec3 wind_dir = vec3(1.0, 0.0, 0.3);

void vertex() {
	vec3 w = COLOR.rgb;
	float phase = dot(NODE_POSITION_WORLD, vec3(0.37, 0.0, 0.61)); // objects don't sway in sync
	float s = sin(TIME * speed.r + phase) * amplitude.r * w.r
			+ sin(TIME * speed.g + phase * 2.0 + VERTEX.y * 3.0) * amplitude.g * w.g
			+ sin(TIME * speed.b + phase * 0.5) * amplitude.b * w.b;
	VERTEX += normalize(wind_dir) * s;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < alpha_scissor) {
		discard;
	}
	ALBEDO = c.rgb;
}
