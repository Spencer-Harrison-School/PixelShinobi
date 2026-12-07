shader_type spatial;
// T-126 nature material as a hit burst: a camera-facing shape that snaps out from the contact
// point, hollows and tears away. One parametric shape covers every nature: round lobes read as a
// water crown, tall rising lobes as flame, many sharp uneven spikes as a lightning crackle.
// Uses the same `progress`, `seed` and `hit_direction` uniforms as the older impact shaders, so
// ImpactFeedback drives it the same way.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://render/shaders/vfx/nature_material.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 0.0;
// World-space direction the strike travelled. The burst leans and reaches further that way.
uniform vec3 hit_direction = vec3(0.0, 0.0, -1.0);
uniform float direction_bias : hint_range(0.0, 2.0) = 0.6;
uniform int lobes : hint_range(1, 24) = 7;
uniform float lobe_depth : hint_range(0.0, 0.5) = 0.3;
// 0 round petals, 1 needle spikes.
uniform float lobe_sharpness : hint_range(0.0, 1.0) = 0.2;
// Uneven lobe lengths and a jagged outline.
uniform float jag : hint_range(0.0, 1.0) = 0.0;
// How far the burst drifts up (or down) over its life, in quad units.
uniform float rise : hint_range(-1.0, 1.0) = 0.0;
// 0: the burst only tears away. 1: it opens into a thin ring first.
uniform float ring : hint_range(0.0, 1.0) = 0.6;
uniform float expand_time : hint_range(0.05, 0.8) = 0.3;
uniform float flash_time : hint_range(0.0, 0.5) = 0.14;
uniform float flash_radius : hint_range(0.0, 0.6) = 0.26;
// Shader-drawn flecks flung past the rim, for when real particles are off or out of budget.
uniform int flecks : hint_range(0, 12) = 5;
uniform float fleck_gravity : hint_range(-2.0, 2.0) = 0.6;
// Seconds of noise travel over the burst's life.
uniform float duration = 0.3;

varying vec2 screen_bias;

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

void fragment() {
	float grow = 1.0 - pow(1.0 - min(progress / expand_time, 1.0), 3.0);
	float fade = clamp((progress - expand_time) / max(1.0 - expand_time, 0.001), 0.0, 1.0);

	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec2 q = p - vec2(0.0, rise * progress * 0.3) - screen_bias * direction_bias * 0.12 * grow;
	float r = length(q);
	float angle = atan(q.y, q.x);
	vec2 dir = r > 0.0001 ? q / r : vec2(1.0, 0.0);

	// Lobes around the rim.
	// The slow wobble keeps the lobes from sitting at perfectly even angles.
	float a = angle / TAU * float(lobes) + seed + sin(angle * 2.0 + seed * 4.0) * (0.15 + jag * 0.4);
	float round_lobe = 0.5 + 0.5 * sin(a * TAU);
	float sharp_lobe = pow(1.0 - abs(fract(a) * 2.0 - 1.0), 3.0);
	float lobe = mix(round_lobe, sharp_lobe, lobe_sharpness);
	float uneven = mix(1.0, 0.35 + vfx_hash11(floor(a) + seed * 13.0) * 0.9, jag);
	float base_radius = mix(0.16, 0.56, grow);
	float lean = max(dot(dir, screen_bias), 0.0) * direction_bias * 0.3;
	float radius = base_radius * (1.0 + lobe_depth * (lobe * 2.0 * uneven - 1.0)) * (1.0 + lean);
	radius += vfx_zigzag(angle * 9.0, seed) * jag * 0.1 * grow;
	radius = min(radius, 0.97);

	float edge = (radius - r) / base_radius;
	// Open into a ring, then tear away: the noise in nature_shade eats the thinning shape.
	float hollow = radius * ring * smoothstep(0.0, 0.7, fade) * 0.9;
	edge = min(edge, (r - hollow) / base_radius * 2.0 + (1.0 - step(0.001, ring * fade)) * 4.0);
	edge -= fade * fade * 0.85;

	// Flecks flung past the rim.
	for (int i = 0; i < 12; i++) {
		if (i >= flecks) { break; }
		float fi = float(i) + 60.0;
		float fa = vfx_hash11(fi + seed * 5.0) * TAU;
		vec2 fd = vec2(cos(fa), sin(fa));
		float reach = mix(0.5, 0.92, vfx_hash11(fi + 1.0 + seed)) * grow * (1.0 + max(dot(fd, screen_bias), 0.0) * direction_bias * 0.25);
		vec2 c = fd * reach + vec2(0.0, rise * progress * 0.3 - fleck_gravity * progress * progress * 0.35);
		float size = mix(0.035, 0.07, vfx_hash11(fi + 2.0 + seed)) * (1.0 - fade * 0.9) * step(0.12, progress);
		edge = max(edge, (size - length(p - c)) / base_radius * 3.0);
	}

	// Below 1 so only the heart of the burst reaches the foam band, even on big heavy hits.
	float tone = clamp(edge * 0.75, 0.0, 1.0);
	vec2 brush_uv = vec2(angle / TAU * 1.5, r * 2.0);
	vec4 shade = nature_shade(edge, tone, q * (1.6 - 0.5 * grow), brush_uv, fade, progress * duration);

	// The contact flash: one hot, flat disc at the start.
	float flash = ink_coverage(r - flash_radius * (0.6 + grow * 0.6)) * step(progress, flash_time);
	vec3 color = mix(shade.rgb, band_foam.rgb * emission_boost, flash);
	float alpha = max(shade.a, flash);
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
