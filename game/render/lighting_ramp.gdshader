shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Stylized 3D Pixel-Art Surface Shader (backface culled default):
// - Toggleable hue-shifted color-ramp direct light (cool shadows / warm highlights vs neutral luma)
// - Toggleable T3ssel8r quantized light bands & independent quantized directional shadow penumbra
// - Optional local light falloff bands and backface-gated diffuse
// - Narrow, restrained rim lighting & quantized specular
// - World-space deterministic wet surface / puddle mask for Forward+ SSR & ReflectionProbe gloss
// - EdgePass opt-out via reserved roughness sentinel (< 0.025) when edge_strength <= 0.001

group_uniforms Base;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_albedo_texture = false;
uniform float surface_texture_strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D albedo_texture : source_color, filter_nearest_mipmap, repeat_enable;

group_uniforms LightingRamp;
uniform bool hue_shift_enabled = true;
uniform bool quantized_lighting_enabled = true;
uniform sampler2D ramp_texture : source_color, filter_linear, repeat_disable;
uniform vec4 band_thresholds = vec4(0.15, 0.35, 0.60, 0.85);
uniform int direct_light_bands : hint_range(1, 8) = 4;
uniform float light_band_softness : hint_range(0.0, 0.15) = 0.0;
uniform bool ink_hatching_enabled = false;
uniform vec4 shadow_tint : source_color = vec4(0.64, 0.74, 0.94, 1.0);
uniform float shadow_tint_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec4 highlight_tint : source_color = vec4(1.08, 0.99, 0.86, 1.0);
uniform float highlight_tint_strength : hint_range(0.0, 1.0) = 0.45;
uniform float shadow_floor_strength : hint_range(0.0, 1.0) = 0.32;

group_uniforms LocalLights;
uniform int local_light_falloff_bands : hint_range(0, 8) = 0;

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

group_uniforms Wetness;
uniform bool wet_surfaces_enabled = true;
uniform float wetness_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wetness_puddle_scale : hint_range(0.02, 2.0) = 0.24;
uniform float wetness_roughness : hint_range(0.06, 0.45) = 0.075;
uniform float wetness_darken : hint_range(0.0, 0.65) = 0.36;
uniform float wetness_specular_boost : hint_range(0.0, 1.5) = 0.65;

group_uniforms Rim;
uniform bool rim_enabled = true;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.0;
uniform float profile_rim_strength : hint_range(0.0, 1.0) = 0.15;
uniform float rim_power : hint_range(1.0, 8.0) = 3.8;
uniform float rim_threshold : hint_range(0.05, 0.95) = 0.42;

group_uniforms Emission;
uniform bool emissions_enabled = true;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_intensity : hint_range(0.0, 16.0) = 0.0;

group_uniforms TexelSnapping;
uniform bool texel_snapping_enabled = false;
uniform float texel_snap_density : hint_range(4.0, 64.0) = 16.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float compute_wet_mask(vec3 wpos, vec3 wnorm) {
	if (!wet_surfaces_enabled || wetness_amount <= 0.001) {
		return 0.0;
	}
	float up_mask = smoothstep(0.55, 0.85, wnorm.y);
	if (up_mask <= 0.001) {
		return 0.0;
	}
	// Subtle world-space stone flagstone grid breaks wet puddles organically across tiles.
	vec2 tile_uv = abs(fract(wpos.xz * 0.5) - 0.5);
	float grout = smoothstep(0.45, 0.495, max(tile_uv.x, tile_uv.y));
	vec2 p = wpos.xz * wetness_puddle_scale;
	float n = value_noise_2d(p) * 0.62 + value_noise_2d(p * 2.35 + vec2(7.3, 13.1)) * 0.38;
	float threshold = mix(0.86, 0.32, wetness_amount);
	float puddle = smoothstep(threshold, threshold + 0.16, n);
	// Damp film collects inside stone grout seams and forms glossy puddle basins.
	float damp = wetness_amount * (0.24 + grout * 0.28);
	return clamp(max(puddle * (1.0 - grout * 0.35), damp) * up_mask, 0.0, 1.0);
}

float quantize_ndotl(float ndotl) {
	if (!quantized_lighting_enabled) {
		return clamp(ndotl, 0.0, 1.0);
	}
	// Three broad cel tones, with a narrow smooth transition at each boundary.
	// Keep the legacy hard-band path exact when softness is zero.
	if (light_band_softness > 0.0) {
		float bands = float(max(direct_light_bands, 1));
		float value = 0.5 / bands;
		float width = min(light_band_softness, 0.45 / bands);
		for (int i = 1; i < 8; i++) {
			if (i >= direct_light_bands) { break; }
			float boundary = float(i) / bands;
			value += smoothstep(boundary - width, boundary + width, ndotl) / bands;
		}
		return value;
	}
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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_albedo_texture) {
		col *= mix(vec3(1.0), texture(albedo_texture, UV).rgb, surface_texture_strength);
	}
	vec3 wpos_used = v_world_pos;
	if (texel_snapping_enabled && texel_snap_density > 0.5) {
		float dens = max(texel_snap_density, 1.0);
		wpos_used = floor(v_world_pos * dens + 0.5) / dens;
		vec3 cell_center = floor(v_local_pos * dens + 0.5) / dens;
		vec3 dp = cell_center - v_local_pos;
		vec3 dpdx = dFdx(v_local_pos);
		vec3 dpdy = dFdy(v_local_pos);
		float len_x = dot(dpdx, dpdx);
		float len_y = dot(dpdy, dpdy);
		vec3 dndx = dFdx(NORMAL);
		vec3 dndy = dFdy(NORMAL);
		if (len_x > 1e-7 && len_y > 1e-7) {
			float sx = clamp(dot(dp, dpdx) / len_x, -1.5, 1.5);
			float sy = clamp(dot(dp, dpdy) / len_y, -1.5, 1.5);
			vec3 dn = dndx * sx + dndy * sy;
			if (length(dn) < 0.45) {
				NORMAL = normalize(NORMAL + dn);
			}
		}
	}
	float wet_mask = compute_wet_mask(wpos_used, normalize(v_world_normal));
	col *= mix(1.0, 1.0 - wetness_darken, wet_mask);

	ALBEDO = col;
	float eff_rough = mix(roughness_value, wetness_roughness, wet_mask);
	// Encode EdgePass opt-out cleanly in the Forward+ normal-roughness buffer alpha channel:
	// edge_strength <= 0.001 writes 0.0; active materials stay >= 0.06 (preserving SSR on wet tiles).
	ROUGHNESS = (edge_strength <= 0.001) ? 0.0 : max(eff_rough, 0.06);
	METALLIC = metallic_value;
	SPECULAR = mix(0.5, 0.95, wet_mask);
	EMISSION = emissions_enabled ? (emission_color.rgb * emission_intensity) : vec3(0.0);
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 light_energy = LIGHT_COLOR / PI;
	float light_luma = max(dot(light_energy, vec3(0.2126, 0.7152, 0.0722)), 0.001);
	vec3 light_wpos = texel_snapping_enabled ? (floor(v_world_pos * max(texel_snap_density, 1.0) + 0.5) / max(texel_snap_density, 1.0)) : v_world_pos;
	float wet_mask = compute_wet_mask(light_wpos, normalize(v_world_normal));

	float atten_used = LIGHT_IS_DIRECTIONAL ? quantize_penumbra(ATTENUATION) : clamp(ATTENUATION, 0.0, 1.0);
	if (!LIGHT_IS_DIRECTIONAL && local_light_falloff_bands > 0) {
		float bands = float(local_light_falloff_bands);
		atten_used = round(atten_used * bands) / bands;
	}

	if (LIGHT_IS_DIRECTIONAL) {
		float ramp_u = quantize_ndotl(ndotl);
		vec3 lit_ramp = texture(ramp_texture, vec2(ramp_u, 0.5)).rgb;
		vec3 deep_shadow_ramp = texture(ramp_texture, vec2(0.05, 0.5)).rgb;

		if (!hue_shift_enabled) {
			float lit_l = dot(lit_ramp, vec3(0.2126, 0.7152, 0.0722));
			float sh_l = dot(deep_shadow_ramp, vec3(0.2126, 0.7152, 0.0722));
			lit_ramp = vec3(quantized_lighting_enabled ? lit_l : mix(0.24, 1.0, ramp_u));
			deep_shadow_ramp = vec3(sh_l);
		}

		float eff_shadow_str = hue_shift_enabled ? shadow_tint_strength : 0.0;
		float eff_hi_str = hue_shift_enabled ? highlight_tint_strength : 0.0;
		float shadow_weight = 1.0 - ramp_u;
		float highlight_weight = smoothstep(0.55, 0.90, ramp_u);
		vec3 tinted_lit = lit_ramp
			* mix(vec3(1.0), shadow_tint.rgb, eff_shadow_str * shadow_weight)
			* mix(vec3(1.0), highlight_tint.rgb, eff_hi_str * highlight_weight);

		vec3 tinted_shadow = deep_shadow_ramp
			* mix(vec3(1.0), shadow_tint.rgb, eff_shadow_str)
			* (shadow_floor_strength * light_luma);
		vec3 dir_color = hue_shift_enabled ? light_energy : vec3(light_luma);
		vec3 direct_lit = tinted_lit * mix(vec3(light_luma), dir_color, ramp_u);
		vec3 diffuse = mix(tinted_shadow, direct_lit, atten_used);
		if (ink_hatching_enabled) {
			// Surface-anchored, derivative-filtered strokes stay stable as the camera orbits.
			vec2 hatch_uv = abs(v_world_normal.y) > 0.6 ? v_world_pos.xz : v_world_pos.xy;
			float stroke = (hatch_uv.x + hatch_uv.y) * 6.0;
			float footprint = fwidth(stroke);
			float phase = abs(fract(stroke) - 0.5);
			float line = 1.0 - smoothstep(0.035, 0.035 + max(footprint, 0.01), phase);
			float shadow_amount = 1.0 - smoothstep(0.15, 0.45, ndotl * atten_used);
			diffuse *= 1.0 - line * shadow_amount * 0.12 * (1.0 - smoothstep(0.3, 0.7, footprint));
		}
		DIFFUSE_LIGHT += diffuse;

		// Narrow, restrained rim lighting: step(threshold, pow(1 - N·V, p)) * N·L
		if (rim_enabled && rim_strength > 0.001 && profile_rim_strength > 0.001) {
			float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			float fresnel = pow(1.0 - ndotv, rim_power);
			float rim_step = (quantized_lighting_enabled ? step(rim_threshold, fresnel) : smoothstep(rim_threshold * 0.7, 1.0, fresnel)) * ndotl * atten_used;
			float rim_gain = rim_step * rim_strength * (profile_rim_strength * 4.5);
			vec3 eff_hi_tint = hue_shift_enabled ? highlight_tint.rgb : vec3(1.0);
			vec3 rim_col = mix(eff_hi_tint, ALBEDO * 0.4 + eff_hi_tint * 0.75, 0.5);
			SPECULAR_LIGHT += rim_col * (rim_gain * light_luma);
		}
	} else if (ndotl > 0.001 && atten_used > 0.001) {
		// Local lights use front-facing diffuse with their own distance falloff.
		float ramp_u = quantize_ndotl(ndotl);
		vec3 lit_ramp = texture(ramp_texture, vec2(ramp_u, 0.5)).rgb;
		if (!hue_shift_enabled) {
			lit_ramp = vec3(dot(lit_ramp, vec3(0.2126, 0.7152, 0.0722)));
		}
		float highlight_weight = smoothstep(0.55, 0.90, ramp_u);
		float eff_hi_str = hue_shift_enabled ? highlight_tint_strength : 0.0;
		vec3 tinted_lit = lit_ramp * mix(vec3(1.0), highlight_tint.rgb, eff_hi_str * highlight_weight);
		DIFFUSE_LIGHT += tinted_lit * (ndotl * atten_used) * light_energy;
	}

	// Quantized (or smooth when quantized lighting is OFF) specular for material highlights,
	// plus tight grazing wet-puddle sheen (SSR + ReflectionProbe handle broad reflections cleanly).
	if (specular_enabled && ndotl > 0.04 && atten_used > 0.001) {
		vec3 half_vec = normalize(LIGHT + VIEW);
		float ndoth = clamp(dot(NORMAL, half_vec), 0.0, 1.0);
		vec3 eff_hi_tint = hue_shift_enabled ? highlight_tint.rgb : vec3(1.0);

		if (specular_intensity > 0.001) {
			float shininess = mix(112.0, 10.0, roughness_value * roughness_value);
			float raw_spec = pow(ndoth, shininess);
			float spec_thresh = mix(0.58, 0.28, metallic_value);
			float spec_band = raw_spec;
			if (quantized_lighting_enabled) {
				float spec_mask = step(spec_thresh, raw_spec);
				spec_band = spec_mask;
				if (specular_band_count > 1) {
					float bands = float(specular_band_count);
					float remapped = clamp((raw_spec - spec_thresh) / max(1.0 - spec_thresh, 0.001), 0.0, 1.0);
					spec_band = spec_mask * (ceil(remapped * bands) / bands);
				}
			}
			vec3 spec_col = mix(eff_hi_tint, ALBEDO * eff_hi_tint * 1.15, metallic_value);
			SPECULAR_LIGHT += spec_col * (spec_band * specular_intensity * atten_used) * light_energy;
		}

		if (wet_mask > 0.05 && wetness_specular_boost > 0.001) {
			// Tight smooth Fresnel wet-stone sheen so lanterns glint organically without giant flat ovals.
			float wet_spec = pow(ndoth, 160.0) * smoothstep(0.35, 0.85, wet_mask);
			float wet_fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
			SPECULAR_LIGHT += eff_hi_tint * (wet_spec * (0.55 + wet_fresnel * 1.2) * wetness_specular_boost * atten_used) * light_energy;
		}
	}
}
