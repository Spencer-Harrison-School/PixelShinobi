shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// Phase 4 EdgePass post-process (runs at internal SubViewport pixel resolution -> 1 internal px edges).
// Uses linearized depth (Reverse-Z safe, ortho + perspective) and Forward+ normal-roughness buffer.
// Classifies edges into: Silhouette, Concave, Convex-Lit, Convex-Away.
// Never draws edges on background pixels; honors per-material opt-out (roughness sentinel < 0.025).
// Derives all edge tints from the shaded material color and colored tints (no pure black/white).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_rough_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform bool edges_enabled = true;
uniform bool debug_visualize_classes = false;

uniform vec3 key_light_world_dir = vec3(-0.38, -0.74, -0.55);
uniform float depth_threshold : hint_range(0.05, 3.0) = 0.42;
uniform float grazing_depth_bias : hint_range(0.0, 2.0) = 0.28;
uniform float normal_threshold : hint_range(0.05, 1.2) = 0.32;
uniform float convexity_bias : hint_range(0.0, 0.15) = 0.015;

uniform float silhouette_strength : hint_range(0.0, 1.0) = 0.52;
uniform float concave_strength : hint_range(0.0, 1.0) = 0.36;
uniform float convex_lit_strength : hint_range(0.0, 1.0) = 0.45;
uniform float convex_dark_strength : hint_range(0.0, 1.0) = 0.22;

uniform vec4 edge_shadow_tint : source_color = vec4(0.36, 0.42, 0.62, 1.0);
uniform vec4 edge_highlight_tint : source_color = vec4(1.18, 1.12, 0.96, 1.0);
uniform vec4 min_outline_color : source_color = vec4(0.08, 0.09, 0.16, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 reconstruct_view_pos(vec2 uv, float raw_depth, mat4 inv_proj) {
	vec4 ndc = vec4(uv * 2.0 - 1.0, raw_depth, 1.0);
	vec4 view = inv_proj * ndc;
	return view.xyz / view.w;
}

vec3 decode_normal(vec4 nr) {
	return normalize(nr.rgb * 2.0 - 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 base_col = texture(screen_tex, uv).rgb;

	if (!edges_enabled) {
		ALBEDO = base_col;
		ALPHA = 1.0;
	} else {
		float raw_d_c = texture(depth_tex, uv).r;
		// Reverse-Z background check: sky / clear pixels sit at raw_depth == 0.0.
		bool is_bg_c = (raw_d_c <= 0.00005);
		vec4 nr_c = texture(normal_rough_tex, uv);
		bool opt_out_c = (nr_c.a < 0.025);

		if (is_bg_c || opt_out_c) {
			ALBEDO = debug_visualize_classes ? vec3(0.04, 0.05, 0.08) : base_col;
			ALPHA = 1.0;
		} else {
			vec2 texel = 1.0 / vec2(textureSize(depth_tex, 0));
			vec3 pos_c = reconstruct_view_pos(uv, raw_d_c, INV_PROJECTION_MATRIX);
			float lin_d_c = -pos_c.z;
			vec3 n_c = decode_normal(nr_c);
			// Exact view vector for both orthographic (parallel +Z) and perspective cameras.
			vec3 view_dir = (PROJECTION_MATRIX[3][3] > 0.5) ? vec3(0.0, 0.0, 1.0) : normalize(-pos_c);
			// Direction TO key light in view space (key_light_world_dir is light forward direction).
			vec3 to_light_view = normalize((VIEW_MATRIX * vec4(-key_light_world_dir, 0.0)).xyz);
			float lit_c = dot(n_c, to_light_view);

			float eff_depth_thresh = depth_threshold + (1.0 - abs(dot(n_c, view_dir))) * grazing_depth_bias;

			vec2 offsets[4] = vec2[4](
				vec2(texel.x, 0.0),
				vec2(-texel.x, 0.0),
				vec2(0.0, texel.y),
				vec2(0.0, -texel.y)
			);

			bool has_silhouette = false;
			bool has_concave = false;
			bool has_convex_lit = false;
			bool has_convex_dark = false;

			for (int i = 0; i < 4; i++) {
				vec2 n_uv = uv + offsets[i];
				if (n_uv.x < 0.0 || n_uv.x > 1.0 || n_uv.y < 0.0 || n_uv.y > 1.0) {
					continue;
				}
				float raw_d_n = texture(depth_tex, n_uv).r;
				bool is_bg_n = (raw_d_n <= 0.00005);

				if (is_bg_n) {
					// Foreground pixel bordering background -> 1px silhouette outline on the object.
					has_silhouette = true;
					continue;
				}

				vec3 pos_n = reconstruct_view_pos(n_uv, raw_d_n, INV_PROJECTION_MATRIX);
				float lin_d_n = -pos_n.z;
				float dz = lin_d_n - lin_d_c;

				// Fire silhouette ONLY on the closer (foreground) pixel so outlines are 1px thick.
				if (dz > eff_depth_thresh) {
					has_silhouette = true;
					continue;
				}
				if (dz < -eff_depth_thresh) {
					continue;
				}

				// Continuous depth neighbor: inspect normal discontinuity.
				vec4 nr_n = texture(normal_rough_tex, n_uv);
				if (nr_n.a < 0.025) {
					continue;
				}
				vec3 n_n = decode_normal(nr_n);
				float n_diff = 1.0 - dot(n_c, n_n);
				if (n_diff <= normal_threshold) {
					continue;
				}

				// Classify convex vs concave using signed distance of neighbor from center's tangent plane.
				vec3 delta_p = pos_n - pos_c;
				float signed_plane = dot(n_c, delta_p);
				float lit_n = dot(n_n, to_light_view);

				if (signed_plane < -convexity_bias) {
					// Convex corner: draw 1px edge on the brighter/more-camera-facing side to avoid 2px doubling.
					if (lit_c > lit_n + 0.02 || (abs(lit_c - lit_n) <= 0.02 && (i == 0 || i == 2))) {
						if (lit_c > 0.25) {
							has_convex_lit = true;
						} else {
							has_convex_dark = true;
						}
					}
				} else if (signed_plane > convexity_bias) {
					// Concave crease (e.g., wall/pillar meeting floor): draw 1px shadow accent on one side.
					if (lin_d_c <= lin_d_n + 0.03 || (i == 1 || i == 3)) {
						has_concave = true;
					}
				}
			}

			if (debug_visualize_classes) {
				if (has_silhouette) {
					ALBEDO = vec3(0.20, 0.85, 0.98); // Cyan = Silhouette
				} else if (has_concave) {
					ALBEDO = vec3(0.76, 0.34, 0.96); // Purple = Concave
				} else if (has_convex_lit) {
					ALBEDO = vec3(0.98, 0.82, 0.28); // Gold = Convex Lit
				} else if (has_convex_dark) {
					ALBEDO = vec3(0.32, 0.52, 0.94); // Blue = Convex Away
				} else {
					ALBEDO = base_col * 0.25;
				}
				ALPHA = 1.0;
			} else {
				// Material-tinted edge colors in linear space (never pure black or pure white).
				vec3 dark_tint_col = max(base_col * edge_shadow_tint.rgb, min_outline_color.rgb);
				vec3 sil_col = max(base_col * edge_shadow_tint.rgb * 0.72, min_outline_color.rgb);
				vec3 hi_col = min(base_col * edge_highlight_tint.rgb + vec3(0.04, 0.036, 0.026), base_col * 1.45 + vec3(0.14, 0.13, 0.10));

				vec3 out_col = base_col;
				if (has_silhouette) {
					out_col = mix(base_col, sil_col, silhouette_strength);
				} else if (has_concave) {
					out_col = mix(base_col, dark_tint_col, concave_strength);
				} else if (has_convex_lit) {
					out_col = mix(base_col, hi_col, convex_lit_strength);
				} else if (has_convex_dark) {
					out_col = mix(base_col, dark_tint_col, convex_dark_strength);
				}
				ALBEDO = out_col;
				ALPHA = 1.0;
			}
		}
	}
}
