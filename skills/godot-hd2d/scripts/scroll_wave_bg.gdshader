// Scrolling + per-row sine-wave background (SNES style) — V2 [t=0:02:19]
// fragment() is copied from the screen; shader_type and uniform declarations are added (not shown in the video).
// 211.0 = background image height in pixels: change it for another image.
// Set the node's Texture > Repeat = Enabled so the image wraps.
shader_type canvas_item;

uniform vec2 scroll = vec2(40.0, 40.0); // larger = slower; time to scroll one full image width/height
uniform float speed = 2.0;
uniform float wave_height = 2.0;

void fragment() {
    COLOR = texture(
        TEXTURE,
        vec2(
            UV.x - TIME / scroll.x + sin(round(UV.y * 211.0 / 2.0) + TIME * speed) / 211.0 * wave_height,
            UV.y - TIME / scroll.y
        )
    );
}
