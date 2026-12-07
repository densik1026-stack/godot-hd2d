// Simple vignette — V3 [t=0:03:28], code as shown on screen.
// ColorRect (Full Rect) under Camera3D > CanvasLayer. Final params: color black, multiplier 0.1, softness 0.9.
shader_type canvas_item;

uniform vec4 color: source_color;
uniform float multiplier = 0.2;
uniform float softness = 3.0;

void fragment(){
	float value = distance(UV, vec2(0.5));
	COLOR = vec4(color.rgb, smoothstep(multiplier, softness, value));
}
