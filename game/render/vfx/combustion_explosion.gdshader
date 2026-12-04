shader_type spatial;
// Pixel-art Combustion explosion (T-088): hard-edged stepped fireball, expanding shockwave ring,
// and flying ember sparks in the Fire nature color. Camera-facing quad with crisp discard edges
// so it reads cleanly at 640x360 internal resolution.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 nature_color : source_color = vec4(1.0, 0.48, 0.24, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform vec4 scorch_color : source_color = vec4(0.18, 0.06, 0.05, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float is_large : hint_range(0.0, 1.0) = 0.0;
uniform float emission_boost : hint_range(1.0, 3.0) = 1.65;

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
	// Quantize UV slightly for crisp pixel-cluster edges without temporal shimmer.
	float grid = mix(24.0, 36.0, is_large);
	vec2 q_uv = ink_style_enabled ? UV : floor(UV * grid) / grid;
	vec2 p = q_uv * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float angle = atan(p.y, p.x);

	// Fast punchy expansion, stepped fade-out.
	float expand = 1.0 - pow(1.0 - min(progress * 1.45, 1.0), 3.0);
	float fade = smoothstep(0.35, 1.0, progress);

	// Outer shockwave ring.
	float ring_r = mix(0.22, 0.94, expand);
	float ring_w = mix(0.16, 0.03, progress) * mix(0.85, 1.25, is_large);
	float ring_lobe = 1.0 + 0.08 * sin(angle * 7.0 + seed * 6.28);
	float ring = ink_coverage(abs(r * ring_lobe - ring_r) - ring_w) * step(progress, 0.88);

	// Stepped billow core (3-4 lobes so it reads as fire, not a smooth circle).
	float lobe_count = mix(5.0, 8.0, is_large);
	float fire_r = mix(0.18, 0.68, expand) * (1.0 - fade * 0.65);
	float billow = 1.0 + 0.16 * sin(angle * lobe_count + seed * 12.0) + 0.09 * cos(angle * (lobe_count * 1.5) - seed * 5.0);
	float fire_body = ink_coverage(r - fire_r * billow) * step(progress, 0.82);

	// Hot flash core in early frames.
	float flash_r = mix(0.42, 0.14, clamp(progress * 2.8, 0.0, 1.0)) * mix(0.8, 1.25, is_large);
	float hot_core = ink_coverage(r - flash_r * (1.0 + 0.1 * sin(angle * 6.0))) * step(progress, 0.42);

	// Inner hollow cutout late in the blast so the fireball breaks apart cleanly.
	float cutout_r = smoothstep(0.32, 0.85, progress) * 0.56;
	if (cutout_r > 0.01 && r < cutout_r * (1.0 + 0.15 * sin(angle * 5.0 + seed))) {
		fire_body = 0.0;
	}

	// Flying ember sparks.
	float spark = 0.0;
	int spark_count = is_large > 0.5 ? 10 : 5;
	for (int i = 0; i < 10; i++) {
		if (i >= spark_count) { break; }
		float fi = float(i) + 13.0;
		float a = hash(fi) * TAU;
		float dist = mix(0.25, 0.96, hash(fi + 3.0)) * clamp(progress * 1.25, 0.0, 1.0);
		vec2 c = vec2(cos(a), sin(a)) * dist;
		float sr = mix(0.035, 0.065, hash(fi + 7.0)) * (1.0 - fade * 0.75);
		spark = max(spark, ink_coverage(length(p - c) - sr) * step(0.12, progress) * step(progress, 0.95));
	}

	// Scorched dark rim around the fire body for silhouette contrast on bright floors.
	float rim = max(0.0, ink_coverage(r - (fire_r + 0.06) * billow) - ink_coverage(r - fire_r * billow)) * step(progress, 0.78);

	if (hot_core < 0.01 && fire_body < 0.01 && ring < 0.01 && spark < 0.01 && rim < 0.01) {
		discard;
	}

	vec3 col = scorch_color.rgb;
	if (ring > 0.5) {
		col = mix(nature_color.rgb, core_color.rgb, 0.35) * emission_boost;
	}
	if (fire_body > 0.5) {
		col = nature_color.rgb * emission_boost;
	}
	if (spark > 0.5) {
		col = core_color.rgb * emission_boost;
	}
	if (hot_core > 0.5) {
		col = core_color.rgb * (emission_boost * 1.15);
	}
	if (ink_style_enabled) {
		col = vfx_ink.rgb;
		col = mix(col, nature_color.rgb, max(fire_body, ring));
		col = mix(col, mix(nature_color.rgb, vfx_paper.rgb, 0.65), spark);
		col = mix(col, core_color.rgb * emission_boost, hot_core);
	}
	ALBEDO = col;
	ALPHA = max(max(hot_core, fire_body), max(max(ring, spark), rim));
}
