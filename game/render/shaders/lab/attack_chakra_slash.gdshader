shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Starter Sweeping Attack Slash Arc Shader:
// UV.x runs along the sweep arc (0 -> 1), UV.y runs inner edge (0) -> razor outer tip (1).
// Features stepped pixel-art energy bands, scrolling elemental streaks, and HDR leading edge.

uniform vec4 primary_color : source_color = vec4(1.0, 0.42, 0.14, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.92, 0.64, 1.0);
uniform float attack_progress : hint_range(0.0, 1.0) = 0.50;
uniform float intensity : hint_range(0.0, 5.0) = 1.65;
uniform float arc_length : hint_range(0.15, 1.0) = 0.56;
uniform float edge_sharpness : hint_range(0.05, 0.5) = 0.18;
uniform float turbulence_scale : hint_range(1.0, 14.0) = 5.5;
uniform float turbulence_speed : hint_range(0.0, 8.0) = 3.2;
uniform float band_steps : hint_range(2.0, 8.0) = 4.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	// Sweep head moves across the crescent ribbon as attack_progress advances 0 -> 1.
	float head = mix(-0.10, 1.18, clamp(attack_progress, 0.0, 1.0));
	float dist_behind_head = head - UV.x;
	if (dist_behind_head < 0.0 || dist_behind_head > arc_length) {
		discard;
	}

	float trail_t = 1.0 - (dist_behind_head / max(arc_length, 0.01)); // 1 at blade head, 0 at tail

	// Tapered crescent blade profile: thickest near head, razor-thin at tail.
	float inner_cut = mix(0.88, 0.14, pow(trail_t, 0.65));
	float radial = smoothstep(inner_cut, inner_cut + edge_sharpness, UV.y) * smoothstep(1.0, 0.86, UV.y);

	// Animated elemental streaks along the arc.
	vec2 n_uv = vec2(UV.x * turbulence_scale - TIME * turbulence_speed, UV.y * (turbulence_scale * 0.7));
	float streak = noise2d(n_uv) * 0.65 + noise2d(n_uv * 2.2 + vec2(4.1, 1.9)) * 0.35;

	// Clean fade-in / fade-out at start and end of attack clip.
	float clip_env = smoothstep(0.02, 0.14, attack_progress) * smoothstep(0.98, 0.76, attack_progress);

	float raw_mask = radial * pow(trail_t, 0.75) * (0.55 + streak * 0.85) * clip_env;
	// Razor-hot leading crescent core along outer tip.
	float blade_core = smoothstep(0.68, 0.92, UV.y) * smoothstep(0.55, 0.96, trail_t) * clip_env;

	float energy = clamp(raw_mask + blade_core * 0.75, 0.0, 1.0);
	float stepped = floor(energy * band_steps) / band_steps;
	if (stepped <= 0.08) {
		discard;
	}

	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(stepped * 0.65 + blade_core * 0.55, 0.0, 1.0));
	// Leading edge exceeds bloom HDR threshold while keeping the body bands richly saturated.
	float hdr_boost = 0.82 + blade_core * 0.85;
	ALBEDO = col * (stepped * intensity * hdr_boost);
	ALPHA = clamp(stepped, 0.0, 1.0);
}
