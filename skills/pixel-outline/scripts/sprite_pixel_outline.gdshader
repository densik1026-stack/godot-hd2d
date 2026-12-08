// sprite_pixel_outline.gdshader — 1-texel selout outline for Sprite3D / AnimatedSprite3D (Godot 4.x).
// Put it in a ShaderMaterial on the sprite's material_override. Sprite3D feeds its current texture into
// `texture_albedo` and its frame UVs/modulate through the mesh, so hframes/vframes/flip/modulate keep working.
// The line is drawn IN TEXELS (aligned to the sprite pixel grid), so it scales with the sprite, unlike screen-space lines.
//   outer = true : outline goes into transparent texels around the figure -> every frame needs 1 transparent texel of padding.
//   outer = false: the figure's own edge texels are darkened (no padding needed, figure keeps its size).
// Billboard: replicates BaseMaterial3D billboard (0 off, 1 enabled, 2 fixed Y) because a custom material replaces the built-in one.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D texture_albedo : source_color, filter_nearest, repeat_disable;
uniform int billboard : hint_range(0, 2) = 2;
uniform bool outer = true;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform float outline_darken : hint_range(0.0, 1.0) = 0.55; // selout: neighbour texel color * (1 - this), not black
uniform vec4 shade_tint : source_color = vec4(0.55, 0.45, 0.85, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.35;
uniform vec4 fixed_color : source_color = vec4(0.0, 0.0, 0.0, 0.0); // alpha > 0: use this flat color instead (e.g. team color)

void vertex() {
	if (billboard == 1) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	} else if (billboard == 2) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	}
	if (billboard > 0) {
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

vec3 line_color(vec3 base) {
	if (fixed_color.a > 0.0) {
		return fixed_color.rgb;
	}
	return base * mix(vec3(1.0), shade_tint.rgb, tint_amount) * (1.0 - outline_darken);
}

void fragment() {
	vec2 ts = 1.0 / vec2(textureSize(texture_albedo, 0));
	vec2 uvc = (floor(UV / ts) + 0.5) * ts; // texel center: neighbours are exactly one texel away
	vec4 c = texture(texture_albedo, uvc);
	vec2 dirs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	vec4 edge = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		vec4 n = texture(texture_albedo, uvc + dirs[i] * ts);
		bool hit = outer ? (n.a >= alpha_cut) : (n.a < alpha_cut);
		if (hit && edge.a == 0.0) {
			edge = vec4(outer ? n.rgb : c.rgb, 1.0);
		}
	}
	vec4 outc = c;
	if (c.a < alpha_cut) {
		outc = (outer && edge.a > 0.0) ? vec4(line_color(edge.rgb), 1.0) : vec4(0.0);
	} else if (!outer && edge.a > 0.0) {
		outc = vec4(line_color(c.rgb), 1.0);
	}
	ALBEDO = outc.rgb * COLOR.rgb;
	ALPHA = outc.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
