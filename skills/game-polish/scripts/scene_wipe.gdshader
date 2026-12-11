// Iris wipe for scene_transition.gd (ColorRect material). Written for this skill, NOT run-tested.
// progress 0 = scene fully visible, 1 = fully covered. The rect's color is the cover color.
// Close on the player: Transition.rect.material.set_shader_parameter("center", cam.unproject_position(p) / viewport_size)
// blocks > 0 snaps the edge to a coarse grid so the wipe reads as pixel art (use sprite-texel rows, e.g. 180 for 1080p / 6px).
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.5, 0.5); // screen UV
uniform float aspect = 1.7778;        // viewport width / height
uniform float blocks = 0.0;           // rows of the snap grid, 0 = smooth edge

void fragment() {
	vec2 uv = UV;
	if (blocks > 0.0) {
		vec2 grid = vec2(blocks * aspect, blocks);
		uv = (floor(uv * grid) + 0.5) / grid;
	}
	float dist = length((uv - center) * vec2(aspect, 1.0));
	float far = length(max(center, 1.0 - center) * vec2(aspect, 1.0)); // farthest screen corner from center
	float radius = (1.0 - progress) * far * 1.02; // 1.02: corners are clear at progress 0
	COLOR.a *= step(radius, dist);
}
