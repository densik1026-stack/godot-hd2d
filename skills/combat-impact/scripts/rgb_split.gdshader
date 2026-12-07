// Chromatic split pulse for finishers. Copied from I1 "How to Make Hits Feel Powerful in Godot (6 Layers)" [t=0:07:25].
// Put on a full-rect ColorRect in a CanvasLayer (Mouse Filter = Ignore); works over a 3D scene too.
// Drive `amount` from 0.025 to 0 over 0.35 s (impact_fx.gd screen_pulse).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;

void fragment() {
	vec2 dir = (SCREEN_UV - vec2(0.5)) * amount;
	float r = texture(screen_tex, SCREEN_UV + dir).r;
	float g = texture(screen_tex, SCREEN_UV).g;
	float b = texture(screen_tex, SCREEN_UV - dir).b;
	COLOR = vec4(r, g, b, 1.0);
}
