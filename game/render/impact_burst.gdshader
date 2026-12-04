shader_type spatial;
// Anime ink hit-splat: tapered black spikes plus thin speed-line spikes bursting from the contact
// point, with a brief nature-coloured flash core. Camera-facing, drawn over the target, hard
// edges so it survives the low-resolution pixel pass. Tuned live in the shader lab.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 impact_color : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform vec4 ink_color : source_color = vec4(0.035, 0.03, 0.045, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
// World-space direction the strike travelled; spikes on that side shoot further.
uniform vec3 hit_direction = vec3(0.0, 0.0, -1.0);
uniform float direction_bias : hint_range(0.0, 2.0) = 0.8;
uniform int fat_spikes : hint_range(0, 24) = 9;
uniform int thin_spikes : hint_range(0, 24) = 7;
uniform float fat_width : hint_range(0.02, 0.6) = 0.34;
uniform float thin_width : hint_range(0.005, 0.2) = 0.06;
// Pale rim around the ink so it still pops over dark cloth and floors. 0 disables.
uniform float outline : hint_range(0.0, 1.5) = 0.55;
uniform vec4 outline_color : source_color = vec4(0.96, 0.93, 0.86, 1.0);
uniform float extend_time : hint_range(0.05, 0.6) = 0.18;
uniform float flash_time : hint_range(0.0, 0.5) = 0.16;
uniform float flash_radius : hint_range(0.0, 0.6) = 0.32;

varying vec2 screen_bias;

float hash(float n) {
	return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453);
}

void vertex() {
	// Billboard while keeping the node's scale.
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_x,
		INV_VIEW_MATRIX[1] * scale_y,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
	vec3 view_dir = (VIEW_MATRIX * vec4(hit_direction, 0.0)).xyz;
	screen_bias = length(view_dir.xy) > 0.001 ? normalize(view_dir.xy) : vec2(0.0);
}

// 1 inside one tapered spike. angle/along are polar coordinates of the fragment.
float spike(float angle, float r, float spike_angle, float inner, float outer, float width) {
	float d = abs(mod(angle - spike_angle + PI, TAU) - PI);
	float span = max(outer - inner, 0.0001);
	float t = (r - inner) / span;
	if (t < 0.0 || t > 1.0) {
		return 0.0;
	}
	// Wide near the root, needle tip at the end, slight belly like a brush stroke.
	float taper = (1.0 - t) * (0.55 + 0.45 * sin(t * PI * 0.9 + 0.3));
	return ink_coverage(d * r - width * taper * 0.5);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float grow = smoothstep(0.0, extend_time, progress);
	float fade = clamp((progress - extend_time) / max(1.0 - extend_time, 0.001), 0.0, 1.0);
	// Spikes shoot out, then the root detaches outward and the strokes thin away.
	float inner_base = mix(0.16, 0.62, fade * fade);
	float thinning = 1.0 - fade * 0.85;

	float ink = 0.0;
	float rim = 0.0;
	float grow_rim = 1.0 + outline;
	for (int i = 0; i < 24; i++) {
		if (i >= fat_spikes) { break; }
		float fi = float(i);
		float a = (fi + hash(fi) * 0.7) / float(max(fat_spikes, 1)) * TAU;
		vec2 dir = vec2(cos(a), sin(a));
		float lean = max(dot(dir, screen_bias), 0.0) * direction_bias;
		float len = mix(0.42, 0.86, hash(fi + 7.0)) * (1.0 + lean * 0.35);
		float inner = inner_base * mix(0.85, 1.15, hash(fi + 3.0));
		float outer = min(mix(inner, len, grow), 0.99);
		float w = fat_width * mix(0.6, 1.2, hash(fi + 11.0)) * thinning;
		ink = max(ink, spike(angle, r, a, inner, outer, w));
		rim = max(rim, spike(angle, r, a, inner - 0.03 * outline, outer + 0.04 * outline, w * grow_rim + 0.02 * outline));
	}
	for (int i = 0; i < 24; i++) {
		if (i >= thin_spikes) { break; }
		float fi = float(i) + 40.0;
		float a = hash(fi) * TAU;
		vec2 dir = vec2(cos(a), sin(a));
		float lean = max(dot(dir, screen_bias), 0.0) * direction_bias;
		float inner = inner_base * 1.25 + 0.06;
		float outer = min(mix(inner, mix(0.75, 0.99, hash(fi + 5.0)) * (1.0 + lean * 0.2), grow), 0.99);
		ink = max(ink, spike(angle, r, a, inner, outer, thin_width * thinning));
		rim = max(rim, spike(angle, r, a, inner - 0.03 * outline, outer + 0.04 * outline, thin_width * thinning * grow_rim + 0.02 * outline));
	}
	// A few ink droplets flung past the spike tips.
	for (int i = 0; i < 5; i++) {
		float fi = float(i) + 80.0;
		float a = hash(fi) * TAU;
		float dist = mix(0.55, 0.9, hash(fi + 1.0)) * grow + fade * 0.08;
		vec2 c = vec2(cos(a), sin(a)) * dist;
		float rad = mix(0.025, 0.05, hash(fi + 2.0)) * (1.0 - fade);
		ink = max(ink, step(length(p - c), rad) * step(0.25, progress));
		rim = max(rim, step(length(p - c), rad + 0.02 * outline) * step(0.25, progress));
	}

	float flash = step(r, flash_radius * (0.6 + grow * 0.6)) * step(progress, flash_time);
	if (ink < 0.01 && flash < 0.01 && rim < 0.01) {
		discard;
	}
	vec3 color = flash > 0.5 ? mix(vec3(1.0), impact_color.rgb, 0.35) : (ink > 0.5 ? mix(ink_color.rgb, impact_color.rgb, 0.72) : mix(outline_color.rgb, impact_color.rgb, 0.5));
	if (ink_style_enabled) {
		color = mix(vfx_paper.rgb, vfx_ink.rgb, ink);
		color = mix(color, mix(vfx_paper.rgb, impact_color.rgb, nature_accent), flash);
	}
	ALBEDO = color;
	ALPHA = max(max(ink, rim), flash);
}
