shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Phase 2 + Phase 4 Stylized 3D Pixel-Art Surface Shader (backface culled default):
// - Color-ramp quantized direct light (cool shadows / warm highlights)
// - Independent quantized directional shadow penumbra
// - Smooth radial falloff + backface-gated diffuse for local (Omni/Spot) lights
// - Narrow, restrained rim lighting: step(threshold, pow(1 - N·V, p)) * N·L
// - Quantized specular: step(threshold, pow(N·H, shininess))
// - EdgePass opt-out via reserved roughness sentinel (< 0.025) when edge_strength <= 0.001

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
uniform bool specular_enabled = true;
uniform int specular_band_count : hint_range(1, 4) = 2;
uniform float specular_intensity : hint_range(0.0, 2.0) = 0.0;
uniform float edge_strength : hint_range(0.0, 1.0) = 1.0;

group_uniforms Rim;
uniform bool rim_enabled = true;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float profile_rim_strength : hint_range(0.0, 1.0) = 0.15;
uniform float rim_power : hint_range(1.0, 8.0) = 3.8;
uniform float rim_threshold : hint_range(0.05, 0.95) = 0.42;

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
	// Encode EdgePass opt-out cleanly in the Forward+ normal-roughness buffer alpha channel:
	// edge_strength <= 0.001 writes 0.0; active materials stay >= 0.06.
	ROUGHNESS = (edge_strength <= 0.001) ? 0.0 : max(roughness_value, 0.06);
	METALLIC = metallic_value;
	EMISSION = emission_color.rgb * emission_intensity;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 light_energy = LIGHT_COLOR / PI;
	float light_luma = max(dot(light_energy, vec3(0.2126, 0.7152, 0.0722)), 0.001);

	float atten_used = LIGHT_IS_DIRECTIONAL ? quantize_penumbra(ATTENUATION) : clamp(ATTENUATION, 0.0, 1.0);

	if (LIGHT_IS_DIRECTIONAL) {
		float ramp_u = quantize_ndotl(ndotl);
		vec3 lit_ramp = texture(ramp_texture, vec2(ramp_u, 0.5)).rgb;
		vec3 deep_shadow_ramp = texture(ramp_texture, vec2(0.05, 0.5)).rgb;

		float shadow_weight = 1.0 - ramp_u;
		float highlight_weight = smoothstep(0.55, 0.90, ramp_u);
		vec3 tinted_lit = lit_ramp
			* mix(vec3(1.0), shadow_tint.rgb, shadow_tint_strength * shadow_weight)
			* mix(vec3(1.0), highlight_tint.rgb, highlight_tint_strength * highlight_weight);

		vec3 tinted_shadow = deep_shadow_ramp
			* mix(vec3(1.0), shadow_tint.rgb, shadow_tint_strength)
			* (shadow_floor_strength * light_luma);
		vec3 direct_lit = tinted_lit * mix(vec3(light_luma), light_energy, ramp_u);
		DIFFUSE_LIGHT += mix(tinted_shadow, direct_lit, atten_used);

		// Narrow, restrained rim lighting: step(threshold, pow(1 - N·V, p)) * N·L
		if (rim_enabled && rim_strength > 0.001 && profile_rim_strength > 0.001) {
			float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float fresnel = pow(1.0 - ndotv, rim_power);
			float rim_step = step(rim_threshold, fresnel) * ndotl * atten_used;
			// Scale relative to profile rim_strength (0.15 baseline * 4.5 = 0.675 gain at rim_strength = 1.0).
			float rim_gain = rim_step * rim_strength * (profile_rim_strength * 4.5);
			vec3 rim_col = mix(highlight_tint.rgb, ALBEDO * 0.4 + highlight_tint.rgb * 0.75, 0.5);
			SPECULAR_LIGHT += rim_col * (rim_gain * light_luma);
		}
	} else if (ndotl > 0.001 && atten_used > 0.001) {
		// Local lights (spells, fire/puddle bounce): gate on front-facing surfaces only
		// and keep radial distance falloff smooth (no stepped bullseye rings).
		float ramp_u = quantize_ndotl(ndotl);
		vec3 lit_ramp = texture(ramp_texture, vec2(ramp_u, 0.5)).rgb;
		float highlight_weight = smoothstep(0.55, 0.90, ramp_u);
		vec3 tinted_lit = lit_ramp * mix(vec3(1.0), highlight_tint.rgb, highlight_tint_strength * highlight_weight);
		DIFFUSE_LIGHT += tinted_lit * (ndotl * atten_used) * light_energy;
	}

	// Quantized specular: step(threshold, pow(N·H, shininess))
	if (specular_enabled && specular_intensity > 0.001 && ndotl > 0.05 && atten_used > 0.001) {
		vec3 half_vec = normalize(LIGHT + VIEW);
		float ndoth = clamp(dot(NORMAL, half_vec), 0.0, 1.0);
		float shininess = mix(96.0, 10.0, roughness_value * roughness_value);
		float raw_spec = pow(ndoth, shininess);
		float spec_thresh = mix(0.58, 0.28, metallic_value);
		float spec_mask = step(spec_thresh, raw_spec);
		float spec_band = spec_mask;
		if (specular_band_count > 1) {
			float bands = float(specular_band_count);
			float remapped = clamp((raw_spec - spec_thresh) / max(1.0 - spec_thresh, 0.001), 0.0, 1.0);
			spec_band = spec_mask * (ceil(remapped * bands) / bands);
		}
		vec3 spec_col = mix(highlight_tint.rgb, ALBEDO * highlight_tint.rgb * 1.15, metallic_value);
		SPECULAR_LIGHT += spec_col * (spec_band * specular_intensity * atten_used) * light_energy;
	}
}
