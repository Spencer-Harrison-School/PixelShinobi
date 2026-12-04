shader_type spatial;
// Pixel-art Water Chakra Flow splash (T-089): crisp stepped water rings, rising droplets,
// and a bright chakra core flash in the Water nature blue.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.37, 0.72, 1.0, 1.0);
uniform vec4 foam_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.09, 0.26, 0.52, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float emission_boost : hint_range(1.0, 3.0) = 1.5;

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

void vertex() {
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_x,
		INV_VIEW_MATRIX[1] * scale_y,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
}

void fragment() {
	float grid = 32.0;
	vec2 q_uv = ink_style_enabled ? UV : floor(UV * grid) / grid;
	vec2 p = q_uv * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float angle = atan(p.y, p.x);

	float expand = 1.0 - pow(1.0 - min(progress * 1.35, 1.0), 3.0);
	float fade = smoothstep(0.4, 1.0, progress);

	// Expanding ripple ring.
	float ring_r = mix(0.18, 0.92, expand);
	float ring_w = mix(0.14, 0.03, progress);
	float ripple = ink_coverage(abs(r - ring_r) - ring_w) * step(progress, 0.9);

	// Crown splash lobes.
	float crown_r = mix(0.2, 0.62, expand) * (1.0 - fade * 0.7);
	float wave = 1.0 + 0.18 * sin(angle * 6.0 + seed * 9.0);
	float body = ink_coverage(r - crown_r * wave) * step(progress, 0.72);
	float hollow = smoothstep(0.22, 0.72, progress) * 0.55;
	if (r < hollow) {
		body = 0.0;
	}

	// Flying water droplets.
	float drop = 0.0;
	for (int i = 0; i < 8; i++) {
		float fi = float(i) + 17.0;
		float a = (float(i) / 8.0) * TAU + hash(fi) * 0.4;
		float dist = mix(0.28, 0.95, hash(fi + 5.0)) * clamp(progress * 1.2, 0.0, 1.0);
		vec2 c = vec2(cos(a), sin(a)) * dist + vec2(0.0, -progress * progress * 0.18);
		float dr = mix(0.04, 0.075, hash(fi + 9.0)) * (1.0 - fade * 0.8);
		drop = max(drop, ink_coverage(length(p - c) - dr) * step(0.08, progress) * step(progress, 0.96));
	}

	float flash = step(r, mix(0.36, 0.08, clamp(progress * 3.0, 0.0, 1.0))) * step(progress, 0.35);
	float rim = max(0.0, ink_coverage(r - (crown_r + 0.05) * wave) - ink_coverage(r - crown_r * wave)) * step(progress, 0.68);

	if (flash < 0.01 && body < 0.01 && ripple < 0.01 && drop < 0.01 && rim < 0.01) {
		discard;
	}

	vec3 col = deep_color.rgb;
	if (ripple > 0.5) {
		col = mix(water_color.rgb, foam_color.rgb, 0.35) * emission_boost;
	}
	if (body > 0.5) {
		col = water_color.rgb * emission_boost;
	}
	if (drop > 0.5 || flash > 0.5) {
		col = foam_color.rgb * (emission_boost * 1.1);
	}
	if (ink_style_enabled) {
		col = vfx_ink.rgb;
		col = mix(col, water_color.rgb, body);
		col = mix(col, mix(water_color.rgb, vfx_paper.rgb, 0.45), max(ripple, drop));
		col = mix(col, foam_color.rgb * emission_boost, flash);
	}
	ALBEDO = col;
	ALPHA = max(max(flash, body), max(max(ripple, drop), rim));
}
