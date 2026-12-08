// Full-screen pixel outline on EVERY opaque object (no mask). Material render_priority must be -128 (pixel_outline.gd
// sets it) so Sprite3D (alpha blend), particles and other transparents draw on top of the lines.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;
#include "pixel_outline_core.gdshaderinc"
