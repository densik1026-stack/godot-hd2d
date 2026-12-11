// HD-2D 물: 깊이 기반 색·물가 거품·굴절·Glow용 반짝임. references/13-water.md 참고.
// Godot 4.3+ (reverse-Z). 깊이는 INV_PROJECTION_MATRIX로 복원하므로 near/far 값에 의존하지 않는다.
// 새로 쓴 코드이며 Godot에서 실행해 보지 않았다.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
// hint_screen_texture를 쓰면 이 머티리얼은 투명 패스에서 그려진다 (불투명 패스 뒤 화면 복사본을 읽는다).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear; // 이음매 없는 NoiseTexture2D (Seamless On)

uniform vec3 shallow_color : source_color = vec3(0.35, 0.75, 0.8);
uniform vec3 deep_color : source_color = vec3(0.05, 0.2, 0.4);
uniform vec3 foam_color : source_color = vec3(0.95, 1.0, 1.0);
uniform float depth_fade = 1.5;        // m. 이 깊이쯤에서 바닥이 거의 안 보인다
uniform float foam_width = 0.25;       // m. 물가 거품 띠의 폭(수심 기준)
uniform float noise_scale = 0.15;      // 월드 1m당 노이즈 UV
uniform vec2 flow = vec2(0.03, 0.015); // 노이즈 UV/초. 강은 흐름 방향으로 키운다
uniform float refraction = 0.01;       // 화면 UV 단위. 0이면 굴절 없음
uniform float sparkle_threshold : hint_range(0.0, 1.0) = 0.62;
uniform float sparkle_energy = 3.0;    // Glow HDR Threshold(기본 1)보다 커야 번진다
uniform float pixel_density = 16.0;    // 월드 1m당 텍셀. 0이면 픽셀 스냅 없음

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 화면 UV 위치의 불투명 지오메트리까지의 뷰 공간 거리(양수, m)
float scene_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 wuv = world_pos.xz;
	if (pixel_density > 0.0) {
		wuv = floor(wuv * pixel_density) / pixel_density; // 무늬를 월드 픽셀 격자에 고정
	}
	float n1 = texture(noise_tex, wuv * noise_scale + TIME * flow).r;
	float n2 = texture(noise_tex, wuv * noise_scale * 1.7 - TIME * flow * 0.6 + vec2(0.37, 0.11)).r;

	float surface = -VERTEX.z; // 수면까지의 뷰 공간 거리
	float water_depth = scene_depth(SCREEN_UV, INV_PROJECTION_MATRIX) - surface;

	// 굴절: 수면보다 앞에 있는 물체를 끌어오지 않도록 깊이를 다시 확인한다
	vec2 ruv = SCREEN_UV + (vec2(n1, n2) - 0.5) * refraction;
	float refr_depth = scene_depth(ruv, INV_PROJECTION_MATRIX) - surface;
	if (refr_depth < 0.0) {
		ruv = SCREEN_UV;
		refr_depth = water_depth;
	}

	float body = 1.0 - exp(-max(refr_depth, 0.0) / depth_fade); // 0 = 맑음, 1 = 바닥 안 보임
	float foam = step(water_depth, foam_width * (0.5 + n1));     // step = 딱 끊기는 픽셀 경계
	float sparkle = step(sparkle_threshold, n1) * step(sparkle_threshold, n2) * (1.0 - foam);

	// 조명은 물 자체 색에만 적용하고, 비쳐 보이는 바닥은 이미 조명된 화면이므로 EMISSION으로 더한다
	ALBEDO = mix(mix(shallow_color, deep_color, body) * body, foam_color, foam);
	EMISSION = texture(screen_tex, ruv).rgb * shallow_color * (1.0 - body) * (1.0 - foam)
			+ foam_color * sparkle * sparkle_energy;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
