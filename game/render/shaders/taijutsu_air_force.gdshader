shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// T-110: the air a kick or palm pushes from the striking limb to the strike's reach.
// Ink and paper, like the blade trails: pale air bands outlined in ink, hard-edged, with stepped
// (ordered-dither) alpha so it sits in the same pixel grid as the opaque scene.
// UV.x = across the lane (0 left .. 1 right, looking along the strike), UV.y = along it
// (0 at the limb .. 1 at the reach). The mesh is a fan: narrow at the limb, full width at the reach.

uniform float front : hint_range(0.0, 1.0) = 0.0;   // how far the air front has travelled
uniform float fade : hint_range(0.0, 1.0) = 1.0;    // 1 fresh .. 0 gone
uniform float cap : hint_range(0.0, 1.0) = 0.0;     // reach marker strength
uniform float burst : hint_range(0.0, 1.0) = 0.0;   // 0 kick sweep, 1 palm burst
uniform float sweep : hint_range(-1.0, 1.0) = 1.0;  // kick: side the limb crosses toward
uniform float length_m = 3.0;
uniform float width_m = 1.2;
uniform float near_width_m = 0.55;
uniform vec4 air_color : source_color = vec4(0.95, 0.96, 0.93, 1.0);
uniform vec4 ink_color : source_color = vec4(0.04, 0.05, 0.08, 1.0);
uniform vec4 tint_color : source_color = vec4(0.95, 0.96, 0.93, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(floor(p), 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[q.x + q.y * 4] + 0.5) / 16.0;
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float v = UV.y;
	float along_m = v * length_m;
	float half_w = 0.5 * mix(near_width_m, width_m, sqrt(clamp(v, 0.0, 1.0)));
	float across_m = x * half_w;
	float kick = 1.0 - step(0.5, burst);
	float side = sign(sweep) * kick;

	// The front: a palm pushes a symmetric bow; a kick's crescent leads on the side its limb sweeps toward.
	float lag_m = mix(0.34, 0.24, burst) * x * x + 0.16 * side * x + 0.16 * kick;
	float d_m = front * length_m - lag_m - along_m; // meters behind the front
	float band_m = mix(0.2, 0.24, burst);
	// The wake trails back toward the limb, so the spent air still spans the strike's distance.
	float wake_m = max(mix(1.05, 0.8, burst), 0.8 * length_m);

	float alpha = 0.0;
	float is_air = 0.0;
	if (d_m >= 0.0 && d_m < band_m) {
		// Bold front band with an ink leading edge.
		alpha = 1.0;
		is_air = step(0.055, d_m) * step(d_m, band_m - 0.035);
	} else if (d_m >= band_m && d_m < wake_m) {
		float w = 1.0 - (d_m - band_m) / (wake_m - band_m);
		if (kick > 0.5) {
			// Curved streamlines: the swept air bends across the lane behind the crescent.
			float xs = across_m - side * 0.45 * d_m * d_m;
			float lane = floor(xs / 0.2);
			float streak = step(fract(xs / 0.2), 0.32);
			float dash = step(fract(along_m / 0.55 + hash11(lane + 7.0)), 0.72);
			alpha = streak * dash * w;
			is_air = 1.0;
		} else {
			// Concentric pressure rings pushed out from the palm, each with an ink trailing rim.
			float ring = fract(d_m / 0.3);
			alpha = step(ring, 0.36) * w;
			is_air = step(0.08, ring);
		}
	}
	// Thin ink rails along the fan edges show the lane width behind the front.
	if (d_m >= 0.0 && d_m < wake_m && abs(x) > 0.9) {
		alpha = max(alpha, 0.8 * (1.0 - d_m / wake_m));
		is_air = 0.0;
	}
	// The reach cap: an ink line across the full width, with a dashed air line just inside it.
	float to_end = length_m - along_m;
	if (to_end < 0.07) {
		alpha = max(alpha, cap);
		is_air = 0.0;
	} else if (to_end < 0.17 && fract(across_m / 0.2) < 0.6) {
		alpha = max(alpha, cap * 0.9);
		is_air = alpha > 0.0 ? 1.0 : is_air;
	}
	alpha *= fade;
	if (alpha <= 0.001 || alpha < bayer4(FRAGCOORD.xy)) {
		discard;
	}
	vec3 air = mix(air_color.rgb, tint_color.rgb, tint_amount);
	ALBEDO = mix(ink_color.rgb, air, is_air);
}
