shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Phase 2 Artistic Lighting: Color-ramp quantized direct light, cool shadows / warm highlights,
// independent quantized shadow penumbra, and smooth indirect ambient via WorldEnvironment.
// Phase 4 (T-012) will activate rim lighting and quantized specular using the parameters below.

group_uniforms Base;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_albedo_texture = false;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable;

group_uniforms LightingRamp;
uniform sampler2D ramp_texture : source_color, filter_nearest, repeat_disable;
uniform vec4 band_thresholds = vec4(0.15, 0.35, 0.60, 0.85);
uniform int direct_light_bands : hint_range(1, 8) = 4;
uniform vec4 shadow_tint : source_color = vec4(0.64, 0.74, 0.94, 1.0);
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 highlight_tint : source_color = vec4(1.08, 0.99, 0.86, 1.0);
uniform float highlight_tint_strength : hint_range(0.0, 1.0) = 0.45;
uniform float shadow_floor_strength : hint_range(0.0, 1.0) = 0.32;

group_uniforms ShadowPenumbra;
uniform bool quantize_shadow_penumbra = true;
uniform int shadow_penumbra_bands : hint_range(1, 4) = 3;

group_uniforms Surface;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.80;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.0;
uniform int specular_band_count : hint_range(1, 4) = 2;
uniform float specular_intensity : hint_range(0.0, 2.0) = 0.0;
uniform float edge_strength : hint_range(0.0, 1.0) = 1.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;

group_uniforms Emission;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_intensity : hint_range(0.0, 16.0) = 0.0;

float quantize_ndotl(float ndotl) {
	if (direct_light_bands == 4) {
		if (ndotl < band_thresholds.x) {
			return 0.1;
		}
		if (ndotl < band_thresholds.y) {
			return 0.3;
		}
		if (ndotl < band_thresholds.z) {
			return 0.5;
		}
		if (ndotl < band_thresholds.w) {
			return 0.7;
		}
		return 0.9;
	}
	float bands = float(max(direct_light_bands, 1));
	float step_idx = floor(clamp(ndotl, 0.0, 0.9999) * (bands + 1.0));
	return (step_idx + 0.5) / (bands + 1.0);
}

float quantize_penumbra(float atten) {
	float clamped = clamp(atten, 0.0, 1.0);
	if (!quantize_shadow_penumbra) {
		return clamped;
	}
	float steps = float(max(shadow_penumbra_bands, 1));
	return round(clamped * steps) / steps;
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_albedo_texture) {
		col *= texture(albedo_texture, UV).rgb;
	}
	ALBEDO = col;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	EMISSION = emission_color.rgb * emission_intensity;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float q_atten = quantize_penumbra(ATTENUATION);
	float ramp_u = quantize_ndotl(ndotl);

	vec3 lit_ramp = texture(ramp_texture, vec2(ramp_u, 0.5)).rgb;
	vec3 deep_shadow_ramp = texture(ramp_texture, vec2(0.05, 0.5)).rgb;

	// Shift lower bands cool and upper bands warm while keeping per-material identity.
	float shadow_weight = 1.0 - ramp_u;
	float highlight_weight = smoothstep(0.55, 0.90, ramp_u);
	vec3 tinted_lit = lit_ramp
		* mix(vec3(1.0), shadow_tint.rgb, shadow_tint_strength * shadow_weight)
		* mix(vec3(1.0), highlight_tint.rgb, highlight_tint_strength * highlight_weight);

	vec3 light_energy = LIGHT_COLOR / PI;
	float light_luma = max(dot(light_energy, vec3(0.2126, 0.7152, 0.0722)), 0.001);

	if (LIGHT_IS_DIRECTIONAL) {
		// Cast shadow and self-shadow stay cool (neutralized light tint + cool shadow ramp)
		// while lit bands take the warm key light color.
		vec3 tinted_shadow = deep_shadow_ramp
			* mix(vec3(1.0), shadow_tint.rgb, shadow_tint_strength)
			* (shadow_floor_strength * light_luma);
		vec3 direct_lit = tinted_lit * mix(vec3(light_luma), light_energy, ramp_u);
		DIFFUSE_LIGHT += mix(tinted_shadow, direct_lit, q_atten);
	} else {
		DIFFUSE_LIGHT += tinted_lit * q_atten * light_energy;
	}
}
