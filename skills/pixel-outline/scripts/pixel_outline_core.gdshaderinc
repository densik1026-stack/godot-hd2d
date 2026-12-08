// pixel_outline_core.gdshaderinc — screen-space pixel outline + edge highlight + selout color (Godot 4.4+, Forward+).
// Included by pixel_outline.gdshader (every object) and pixel_outline_masked.gdshader (stencil opt-in).
// Used on a full-screen QuadMesh (size 2x2, flip_faces) that pixel_outline.gd parents to the camera.
//
// Method (own code): depth gaps -> dark silhouette line on the NEAR pixel; normal creases between depth-continuous
// pixels -> convex = highlight, concave = dark fold line, each drawn on ONE side (picked by N.L) so lines stay 1 px.
// Long-distance / grazing-floor fix: the neighbour is compared with the plane continued from the opposite neighbour
// (raw depth is affine in screen space on a plane, for perspective and orthographic cameras), and gaps are divided
// by the center depth (idea: godotshaders "fix for long distance", CC0). Kody King's three.js pixel pass (MIT) inspired
// the one-side normal tie-break.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

group_uniforms lines;
uniform float line_px : hint_range(1.0, 8.0, 1.0) = 1.0;                   // line width in screen pixels (pixel_outline.gd sets it from resolution)
uniform float silhouette_threshold : hint_range(0.0, 0.5, 0.001) = 0.03;   // depth gap / depth (perspective) or / ortho_depth_unit (ortho)
uniform float ortho_depth_unit = 10.0;                                       // orthographic only: gap threshold in metres = threshold * this
uniform float crease_threshold : hint_range(0.0, 1.0, 0.01) = 0.2;         // 1 - dot(n, n_neighbour) needed for a crease
uniform float fade_start = 40.0;                                             // metres: lines start fading (hide them where DOF/fog blur anyway)
uniform float fade_end = 90.0;
uniform float crease_fade_start = 25.0;                                      // inner lines fade earlier: they shimmer first
uniform float crease_fade_end = 50.0;

group_uniforms selout;
uniform float outline_darken : hint_range(0.0, 1.0) = 0.5;   // silhouette = surface color * (1 - this): one shade darker, not black
uniform float fold_darken : hint_range(0.0, 1.0) = 0.3;      // concave fold line, lighter than the silhouette
uniform float lit_relief : hint_range(0.0, 1.0) = 0.4;       // lit faces get a lighter outline (Lospec selout)
uniform vec4 shade_tint : source_color = vec4(0.55, 0.45, 0.85, 1.0); // hue of dark lines (cool shift); white = pure darken
uniform float tint_amount : hint_range(0.0, 1.0) = 0.35;
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.35; // convex edge brightening, scaled by N.L (shadow side gets none)
uniform float highlight_max_luma = 0.9;                       // keep below Environment.glow_hdr_threshold or edges sparkle
uniform vec3 light_dir_world = vec3(-0.45, -0.64, -0.62);     // direction the sun light TRAVELS (= -basis.z of DirectionalLight3D)

group_uniforms debug;
uniform bool debug_view = false; // R = silhouette, G = highlight, B = fold

float od_lin(vec2 uv, float raw, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -v.z / v.w;
}

float od_luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0); // full-screen quad at the near plane (reverse-Z, Godot 4.3+)
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float rc = texture(depth_tex, uv).r;
	if (rc <= 0.0) {
		discard; // sky / far plane: never carries a line (lines sit on the near side)
	}
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
	float zc = od_lin(uv, rc, INV_PROJECTION_MATRIX);
	float denom = ortho ? ortho_depth_unit : max(zc, 0.001);
	vec3 nc = normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
	vec3 L = normalize((VIEW_MATRIX * vec4(-light_dir_world, 0.0)).xyz); // view-space direction TO the light
	float lc = dot(nc, L);

	vec2 px = line_px / VIEWPORT_SIZE;
	vec2 dirs[4] = vec2[](vec2(0.0, -1.0), vec2(0.0, 1.0), vec2(1.0, 0.0), vec2(-1.0, 0.0));
	float sil = 0.0;
	float hl = 0.0;
	float fold = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 un = uv + dirs[i] * px;
		vec2 uo = uv - dirs[i] * px;
		float rn = texture(depth_tex, un).r;
		float ro = texture(depth_tex, uo).r;
		float zn = rn <= 0.0 ? 1e6 : od_lin(un, rn, INV_PROJECTION_MATRIX);
		float zo = ro <= 0.0 ? 1e6 : od_lin(uo, ro, INV_PROJECTION_MATRIX);
		// Plane continued through center and opposite neighbour. If the opposite side is farther (thin pole,
		// ridge) the plane guess is meaningless -> plain difference.
		float rp = 2.0 * rc - ro;
		float zp = rp <= 0.0 ? 1e6 : od_lin(un, rp, INV_PROJECTION_MATRIX);
		float gap = (zo > zc) ? (zn - zc) : (zn - zp);
		float rel = gap / denom;
		sil = max(sil, smoothstep(silhouette_threshold, silhouette_threshold * 1.5, rel));

		// Creases only between depth-continuous pixels: no line hugging a sprite or a farther object.
		vec3 nn = normalize(texture(normal_tex, un).xyz * 2.0 - 1.0);
		float same = 1.0 - smoothstep(silhouette_threshold * 0.5, silhouette_threshold, abs(rel));
		float crease = smoothstep(crease_threshold, crease_threshold * 1.5, 1.0 - dot(nc, nn)) * same;
		// Convex when the neighbour normal tilts further toward the step direction (screen y is flipped vs view y).
		vec3 d_view = vec3(dirs[i].x, -dirs[i].y, 0.0);
		bool convex = dot(nn - nc, d_view) > 0.0;
		// One side only: the more lit side, tie-broken by a fixed bias.
		float side = (lc - dot(nn, L)) + 0.001 * dot(nc - nn, vec3(1.0));
		if (convex && side > 0.0) {
			hl = max(hl, crease);
		} else if (!convex && side < 0.0) {
			fold = max(fold, crease);
		}
	}
	float fade = 1.0 - smoothstep(fade_start, fade_end, zc);
	float cfade = 1.0 - smoothstep(crease_fade_start, crease_fade_end, zc);
	sil *= fade;
	hl *= cfade * clamp(lc, 0.0, 1.0);
	fold *= cfade * (1.0 - sil);
	hl *= (1.0 - sil);

	if (debug_view) {
		ALBEDO = vec3(sil, hl, fold);
		ALPHA = 1.0;
	} else {
		float a = max(sil, max(hl, fold));
		if (a <= 0.001) {
			discard;
		}
		vec3 col = texture(screen_tex, uv).rgb;
		vec3 tint = mix(vec3(1.0), shade_tint.rgb, tint_amount);
		float relief = 1.0 - lit_relief * clamp(lc, 0.0, 1.0);
		vec3 sil_col = col * tint * (1.0 - outline_darken * relief);
		vec3 fold_col = col * tint * (1.0 - fold_darken * relief);
		vec3 hl_col = col * (1.0 + highlight_strength) + vec3(0.02) * highlight_strength;
		float y0 = od_luma(col);
		float y1 = od_luma(hl_col);
		float cap = max(highlight_max_luma, y0);
		if (y1 > cap) {
			hl_col *= cap / max(y1, 1e-4);
		}
		vec3 outc = hl_col;
		float w = hl;
		if (fold > w) { outc = fold_col; w = fold; }
		if (sil >= w) { outc = sil_col; w = sil; }
		ALBEDO = outc;
		ALPHA = w;
	}
}
