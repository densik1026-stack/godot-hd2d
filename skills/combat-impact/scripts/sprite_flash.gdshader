// Hit flash for Sprite3D / AnimatedSprite3D (HD-2D). Port of I1's canvas_item hit_flash.gdshader [t=0:02:37]
// to a spatial shader; the port is ours and not run-tested.
// Set as the sprite's material_override. Because an override replaces the sprite's own material:
//  - the frame texture is fed by impact_fx.gd (bind_sprite) into `sprite_tex` on every frame change,
//  - the Y-billboard is redone here (the sprite's own Billboard setting no longer applies).
// flip_h, pixel_size, offset and AtlasTexture regions still work: they live in the sprite's mesh UVs.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D sprite_tex : source_color, filter_nearest;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash_glow = 1.6;      // > 1 lets WorldEnvironment Glow bloom the flash (I1 used vec3(1.6))
uniform bool y_billboard = true;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

void vertex() {
	if (y_billboard) {
		// Same matrix StandardMaterial3D generates for Billboard = Y-Billboard.
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));   // keep squash & stretch scale
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

void fragment() {
	vec4 c = texture(sprite_tex, UV) * COLOR;
	if (c.a < alpha_cut) {
		discard;
	}
	ALBEDO = mix(c.rgb, flash_color, flash);
	EMISSION = flash_color * flash * flash_glow;   // reads as a flash even at night
}
