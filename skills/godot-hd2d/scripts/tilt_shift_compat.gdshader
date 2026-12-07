// Screen-space tilt-shift for the Compatibility renderer (camera DOF is not available there).
// Not from a video; written for this skill, not run-tested.
// Use on a full-screen ColorRect (anchors: Full Rect, Mouse Filter: Ignore) in a CanvasLayer BELOW the HUD layer.
// Blurs the top and bottom bands of the screen; no depth needed, so it also works in Forward+ and Mobile.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float focus_center : hint_range(0.0, 1.0) = 0.55; // screen Y (0 top, 1 bottom) that stays sharp: put it on the player
uniform float focus_width : hint_range(0.0, 1.0) = 0.25;  // height of the sharp band
uniform float falloff : hint_range(0.01, 1.0) = 0.3;      // how fast blur ramps up outside the band
uniform float max_blur_px = 3.0;                          // blur radius in screen pixels at the edges

void fragment() {
	float d = abs(SCREEN_UV.y - focus_center) - focus_width * 0.5;
	float amount = smoothstep(0.0, falloff, d);
	vec2 px = SCREEN_PIXEL_SIZE * max_blur_px * amount;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb * 0.2;
	// 12 taps on two rings; cheap enough for low-end GPUs
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472; // 60 degrees
		vec2 dir = vec2(cos(a), sin(a));
		c += texture(screen_tex, SCREEN_UV + dir * px * 0.5).rgb * (0.4 / 6.0);
		c += texture(screen_tex, SCREEN_UV + dir * px).rgb * (0.4 / 6.0);
	}
	COLOR = vec4(c, 1.0);
}
