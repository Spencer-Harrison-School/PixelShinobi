shader_type canvas_item;
render_mode unshaded;

// Pixel-art presentation shader:
// - Sub-pixel camera compensation (sample_origin)
// - Optional 2x supersampled smart edge-preserving / medoid 2x2 downsample
// - Optional area-sampled sharp-bilinear upscale for crisp non-integer display scaling
// - Optional hybrid native-resolution selective bloom layered over the crisp pixel grid

uniform vec2 frame_size = vec2(640.0, 360.0);
uniform vec2 sample_origin = vec2(0.0, 0.0);
uniform float supersample_factor = 1.0;
uniform bool sharp_bilinear_enabled = false;
uniform bool hybrid_bloom_enabled = false;
uniform float hybrid_bloom_threshold = 0.72;
uniform float hybrid_bloom_strength = 0.42;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float luma_of(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec4 resolve_supersample_2x2(vec4 c00, vec4 c10, vec4 c01, vec4 c11) {
	vec3 avg = (c00.rgb + c10.rgb + c01.rgb + c11.rgb) * 0.25;
	float l00 = luma_of(c00.rgb);
	float l10 = luma_of(c10.rgb);
	float l01 = luma_of(c01.rgb);
	float l11 = luma_of(c11.rgb);

	float min_l = min(min(l00, l10), min(l01, l11));
	float max_l = max(max(l00, l10), max(l01, l11));
	float spread = max_l - min_l;
	float avg_l = (l00 + l10 + l01 + l11) * 0.25;

	// High-contrast 2x2 block: preserve thin silhouettes and bright rim/edge highlights
	// so animated limbs, scarves, and 1px outlines never blink into broken dots.
	if (spread > 0.14) {
		float dark_dist = avg_l - min_l;
		float bright_dist = max_l - avg_l;
		if (bright_dist > dark_dist * 1.15 && max_l > 0.45) {
			vec4 best = c00;
			float best_l = l00;
			if (l10 > best_l) { best = c10; best_l = l10; }
			if (l01 > best_l) { best = c01; best_l = l01; }
			if (l11 > best_l) { best = c11; }
			return best;
		}
		if (dark_dist > bright_dist * 1.05) {
			vec4 best = c00;
			float best_l = l00;
			if (l10 < best_l) { best = c10; best_l = l10; }
			if (l01 < best_l) { best = c01; best_l = l01; }
			if (l11 < best_l) { best = c11; }
			return best;
		}
	}

	// Interior / balanced edge: pick the medoid (authentic source texel closest to 2x2 mean)
	// to suppress single-pixel shimmer without introducing muddy blended colors.
	vec3 d00 = c00.rgb - avg;
	vec3 d10 = c10.rgb - avg;
	vec3 d01 = c01.rgb - avg;
	vec3 d11 = c11.rgb - avg;
	float e00 = dot(d00, d00);
	float e10 = dot(d10, d10);
	float e01 = dot(d01, d01);
	float e11 = dot(d11, d11);

	vec4 medoid = c00;
	float best_e = e00;
	if (e10 < best_e) { medoid = c10; best_e = e10; }
	if (e01 < best_e) { medoid = c01; best_e = e01; }
	if (e11 < best_e) { medoid = c11; }
	return medoid;
}

vec3 extract_bloom_color(vec3 c) {
	float peak = max(c.r, max(c.g, c.b));
	float luma = luma_of(c);
	float chroma = peak - min(c.r, min(c.g, c.b));
	float energy = max(luma, peak * 0.85) + chroma * 0.18;
	float mask = smoothstep(hybrid_bloom_threshold, hybrid_bloom_threshold + 0.35, energy);
	return c * mask;
}

void fragment() {
	vec2 logical_pos = UV * frame_size + sample_origin;
	vec4 base_col;

	if (sharp_bilinear_enabled) {
		// Area-sampled sharp-bilinear: 100% crisp inside each virtual pixel,
		// anti-aliased only across the 1-display-pixel seam between virtual pixels.
		vec2 box_size = clamp(fwidth(logical_pos), vec2(1e-4), vec2(1.0));
		vec2 p = logical_pos - vec2(0.5);
		vec2 cell_i = floor(p);
		vec2 frac = fract(p);
		vec2 w = clamp((frac - (vec2(1.0) - box_size) * 0.5) / box_size, vec2(0.0), vec2(1.0));

		if (supersample_factor < 1.5) {
			if (w.x <= 0.001 && w.y <= 0.001) {
				base_col = texture(TEXTURE, (cell_i + vec2(0.5)) * TEXTURE_PIXEL_SIZE);
			} else {
				vec4 s00 = texture(TEXTURE, (cell_i + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE);
				vec4 s10 = texture(TEXTURE, (cell_i + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE);
				vec4 s01 = texture(TEXTURE, (cell_i + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE);
				vec4 s11 = texture(TEXTURE, (cell_i + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE);
				base_col = mix(mix(s00, s10, w.x), mix(s01, s11, w.x), w.y);
			}
		} else {
			vec2 b00 = cell_i * 2.0;
			vec4 s00 = resolve_supersample_2x2(
				texture(TEXTURE, (b00 + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE),
				texture(TEXTURE, (b00 + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE),
				texture(TEXTURE, (b00 + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE),
				texture(TEXTURE, (b00 + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE)
			);
			if (w.x <= 0.001 && w.y <= 0.001) {
				base_col = s00;
			} else {
				vec2 b10 = (cell_i + vec2(1.0, 0.0)) * 2.0;
				vec2 b01 = (cell_i + vec2(0.0, 1.0)) * 2.0;
				vec2 b11 = (cell_i + vec2(1.0, 1.0)) * 2.0;
				vec4 s10 = resolve_supersample_2x2(
					texture(TEXTURE, (b10 + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b10 + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b10 + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b10 + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE)
				);
				vec4 s01 = resolve_supersample_2x2(
					texture(TEXTURE, (b01 + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b01 + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b01 + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b01 + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE)
				);
				vec4 s11 = resolve_supersample_2x2(
					texture(TEXTURE, (b11 + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b11 + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b11 + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE),
					texture(TEXTURE, (b11 + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE)
				);
				base_col = mix(mix(s00, s10, w.x), mix(s01, s11, w.x), w.y);
			}
		}
	} else if (supersample_factor < 1.5) {
		base_col = texture(TEXTURE, (floor(logical_pos) + vec2(0.5)) * TEXTURE_PIXEL_SIZE);
	} else {
		vec2 base_px = floor(logical_pos) * 2.0;
		base_col = resolve_supersample_2x2(
			texture(TEXTURE, (base_px + vec2(0.5, 0.5)) * TEXTURE_PIXEL_SIZE),
			texture(TEXTURE, (base_px + vec2(1.5, 0.5)) * TEXTURE_PIXEL_SIZE),
			texture(TEXTURE, (base_px + vec2(0.5, 1.5)) * TEXTURE_PIXEL_SIZE),
			texture(TEXTURE, (base_px + vec2(1.5, 1.5)) * TEXTURE_PIXEL_SIZE)
		);
	}

	vec3 final_rgb = base_col.rgb;
	if (hybrid_bloom_enabled && hybrid_bloom_strength > 0.001) {
		// Dual-radius 16-tap smooth native-resolution glow layered over the crisp pixel grid.
		const vec2 RING1[8] = vec2[](
			vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
			vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071), vec2(0.7071, -0.7071), vec2(-0.7071, -0.7071)
		);
		const vec2 RING2[8] = vec2[](
			vec2(0.9239, 0.3827), vec2(-0.9239, 0.3827), vec2(0.9239, -0.3827), vec2(-0.9239, -0.3827),
			vec2(0.3827, 0.9239), vec2(-0.3827, 0.9239), vec2(0.3827, -0.9239), vec2(-0.3827, -0.9239)
		);
		vec2 scale_uv = supersample_factor * TEXTURE_PIXEL_SIZE;
		vec3 accum = extract_bloom_color(texture(TEXTURE, logical_pos * scale_uv).rgb) * 0.22;
		for (int i = 0; i < 8; i++) {
			accum += extract_bloom_color(texture(TEXTURE, (logical_pos + RING1[i] * 1.65) * scale_uv).rgb) * 0.065;
			accum += extract_bloom_color(texture(TEXTURE, (logical_pos + RING2[i] * 3.85) * scale_uv).rgb) * 0.0325;
		}
		final_rgb += accum * hybrid_bloom_strength;
	}

	COLOR = tint * vec4(final_rgb, base_col.a);
}
