// Foreground occlusion fade — technique from Octopath (V8 "How to make HD 2D Games in UE5" [t=0:08:26], MF_OcclusionMask).
// Godot implementation is ours (not from the video), not run-tested.
// Setup: Project Settings > Shader Globals: add "player_position" (vec3).
//        Player script, every frame: RenderingServer.global_shader_parameter_set("player_position", global_position)
// Use on props that can stand between camera and player (trees, roofs, pillars).
// Dithered discard keeps the object opaque (no sorting issues, still casts shadows).
shader_type spatial;

global uniform vec3 player_position;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float radius = 0.12;          // size of the see-through circle (angular, roughly fraction of view)
uniform float player_height = 0.6;    // aim at the body, not the feet

void fragment() {
	vec3 p = (VIEW_MATRIX * vec4(player_position + vec3(0.0, player_height, 0.0), 1.0)).xyz;
	bool in_front = -VERTEX.z < -p.z;  // this pixel is closer to the camera than the player
	vec2 a = VERTEX.xy / max(-VERTEX.z, 0.001);
	vec2 b = p.xy / max(-p.z, 0.001);
	float fade = 1.0 - smoothstep(radius * 0.6, radius, length(a - b));
	float n = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	if (in_front && fade > n) {
		discard;
	}
	vec4 c = texture(albedo_tex, UV) * albedo_color;
	ALBEDO = c.rgb;
}
