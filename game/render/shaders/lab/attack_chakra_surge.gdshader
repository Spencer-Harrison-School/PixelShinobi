shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

// Starter Model Attack Overlay Shader (next_pass / aura shell on Shinobi Mage):
// Pulses nature-tinted chakra energy across the character during attacks with stepped
// 3D pixel-art bands, Fresnel silhouette rim, rising energy streaks, and HDR bloom peak.

uniform vec4 primary_color : source_color = vec4(1.0, 0.44, 0.14, 1.0);
uniform vec4 secondary_color : source_color = vec4(1.0, 0.88, 0.42, 1.0);
uniform float attack_progress : hint_range(0.0, 1.0) = 0.45;
uniform float intensity : hint_range(0.0, 4.0) = 1.9;
uniform float rim_power : hint_range(1.0, 6.0) = 2.6;
uniform float flow_speed : hint_range(0.0, 6.0) = 2.6;
uniform float band_steps : hint_range(2.0, 8.0) = 4.0;
uniform float shell_offset : hint_range(0.0, 0.06) = 0.014;
uniform float always_visible : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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

void vertex() {
	v_local_pos = VERTEX;
	// Subtle shell expansion swells on attack impact so the aura wraps cleanly over armor & scarf.
	float impact_pulse = sin(clamp(attack_progress, 0.0, 1.0) * PI);
	VERTEX += NORMAL * shell_offset * (0.45 + 0.85 * impact_pulse);
}

void fragment() {
	// Envelope peaks cleanly through the active attack frames while keeping an idle ambient glow.
	float attack_env = sin(clamp(attack_progress, 0.0, 1.0) * PI);
	float active_gain = mix(always_visible, 1.0, smoothstep(0.05, 0.55, attack_env));

	// Fresnel silhouette focus keeps the character's core details readable.
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);

	// Rising stylized chakra flames / energy ribbons.
	float t = TIME * flow_speed;
	vec2 flow_uv = vec2(v_local_pos.x * 3.8 + v_local_pos.z * 3.8, v_local_pos.y * 2.8 - t);
	float n = noise2d(flow_uv) * 0.65 + noise2d(flow_uv * 2.1 + vec2(3.7, -t * 0.6)) * 0.35;

	// Rising chakra wave sweeps from feet to shoulders across the attack clip.
	float sweep_y = mix(-0.1, 2.0, attack_progress);
	float wave_band = exp(-pow((v_local_pos.y - sweep_y) * 2.2, 2.0));

	float raw_energy = (fresnel * (0.65 + n * 0.85) + wave_band * 0.42 * n) * active_gain;
	float stepped = floor(clamp(raw_energy, 0.0, 1.0) * band_steps) / band_steps;
	if (stepped <= 0.05) {
		discard;
	}

	vec3 col = mix(primary_color.rgb, secondary_color.rgb, smoothstep(0.45, 0.92, stepped));
	ALBEDO = col * (stepped * intensity);
	ALPHA = clamp(stepped * 0.95, 0.0, 1.0);
}
