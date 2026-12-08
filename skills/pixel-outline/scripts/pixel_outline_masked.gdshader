// Pixel outline only on pixels whose stencil == 1 (Godot 4.5+). Mark buildings/props with
// PixelOutline.mark(node) (StandardMaterial3D stencil: Custom, Write, Always, reference 1) or, in your own
// ShaderMaterial, add:  stencil_mode write, compare_always, 1;
// Unmarked objects (Sprite3D characters, floor, foliage) get no lines of their own.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
stencil_mode read, compare_equal, 1;
#include "pixel_outline_core.gdshaderinc"
