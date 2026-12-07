// Wind sway + push-aside for billboard grass/bush quads (HD-2D). Principles from P2 "How to make your Game come to LIFE":
// bend more at the top [t=0:04:37], avoid the "too perfect" sin swing [t=0:04:45], plants react when the player walks
// through [t=0:08:33]. The shader itself is ours, not from a video, not run-tested.
// Use on a MeshInstance3D with a QuadMesh (or a Sprite3D's material_override; then set `tex` to the same texture).
// Needs Project Settings > Shader Globals: "player_position" (vec3), the same global godot-hd2d's occlusion_fade uses.
// Player script, every frame: RenderingServer.global_shader_parameter_set("player_position", global_position)
// Only for clumps (bushes, grass tufts). Single-stem flowers look like they slide: hand-animate those (P2 [t=0:05:24]).
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

global uniform vec3 player_position;
uniform sampler2D tex : source_color, filter_nearest;
uniform bool y_billboard = true;
uniform float sway = 0.04;            // metres at the top
uniform float speed = 1.3;
uniform float push = 0.12;            // how far the player shoves the top aside
uniform float push_radius = 0.7;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float w = pow(1.0 - UV.y, 2.0);                   // 0 at the roots, 1 at the top
	float phase = dot(origin.xz, vec2(0.71, 1.37));   // neighbours never move in sync
	float wind = sin(TIME * speed + phase) * 0.7 + sin(TIME * speed * 2.3 + phase * 1.7) * 0.3;
	vec3 right = y_billboard ? normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)) : MODEL_MATRIX[0].xyz;
	vec3 away = origin - player_position;
	away.y = 0.0;
	float near = 1.0 - smoothstep(0.0, push_radius, length(away));
	float shove = dot(normalize(away + vec3(0.0001)), normalize(right)) * near * push;
	VERTEX.x += (wind * sway + shove) * w;
	if (y_billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(right, 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < alpha_cut) {
		discard;
	}
	ALBEDO = c.rgb;
}
