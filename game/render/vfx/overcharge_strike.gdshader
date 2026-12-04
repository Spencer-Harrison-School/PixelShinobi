shader_type spatial;
// Pixel-art violet Lightning strike (T-090, T-058 Lightning violet): jagged vertical bolt with
// bright white-violet core and stepped spark branches, readable at 640x360.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 spark_color : source_color = vec4(0.71, 0.55, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.96, 0.92, 1.0, 1.0);
uniform vec4 dark_color : source_color = vec4(0.16, 0.07, 0.28, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform float emission_boost : hint_range(1.0, 3.0) = 2.0;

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
	vec2 q_uv = ink_style_enabled ? UV : floor(UV * vec2(24.0, 48.0)) / vec2(24.0, 48.0);
	float x = q_uv.x * 2.0 - 1.0;
	float y = q_uv.y;

	// Jagged piecewise-linear bolt centerline.
	float seg = floor(y * 8.0);
	float seg_t = fract(y * 8.0);
	float o0 = (hash(seg + 1.0) - 0.5) * 0.42;
	float o1 = (hash(seg + 2.0) - 0.5) * 0.42;
	float center_x = mix(o0, o1, seg_t);

	float flicker = step(0.12, fract(progress * 9.0 + seed));
	float fade = 1.0 - smoothstep(0.35, 1.0, progress);
	float half_w = mix(0.14, 0.03, progress) * (0.75 + 0.25 * flicker);
	float d = abs(x - center_x);

	float core = ink_coverage(d - half_w * 0.55) * step(progress, 0.72);
	float glow = ink_coverage(d - half_w * 1.45) * step(progress, 0.92);
	float rim = ink_coverage(d - half_w * 1.9) * (1.0 - glow) * step(progress, 0.85);

	// Ground impact flash at bottom of bolt.
	vec2 gp = vec2(x, (1.0 - y) * 2.2);
	float flash_r = mix(0.55, 0.12, progress) * fade;
	float flash = ink_coverage(length(gp) - flash_r) * step(progress, 0.55);

	if (core < 0.01 && glow < 0.01 && rim < 0.01 && flash < 0.01) {
		discard;
	}

	vec3 col = dark_color.rgb;
	if (glow > 0.5) {
		col = spark_color.rgb * emission_boost;
	}
	if (core > 0.5 || flash > 0.5) {
		col = core_color.rgb * (emission_boost * 1.15);
	}
	if (ink_style_enabled) {
		col = mix(vfx_ink.rgb, spark_color.rgb, glow);
		col = mix(col, core_color.rgb * emission_boost, max(core, flash));
	}
	ALBEDO = col;
	ALPHA = max(max(core, glow), max(rim, flash));
}
