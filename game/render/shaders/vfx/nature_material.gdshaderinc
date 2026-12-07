// T-126 nature material: the one look every attack effect shares.
//
// It mixes two existing looks:
// - Water Prison (T-113): four hard colour bands whose borders are pushed around by scrolling noise.
// - Ink combat effects (T-123): a dark brush contour, antialiased edges and dry-brush gaps.
//
// A shape shader (surface, smear, burst, particle) only decides two numbers per fragment:
//   edge: signed distance into the shape. <= 0 is outside, 0..contour_width is the ink line.
//   tone: 0..1 position on the band ramp (deep -> mid -> light -> foam).
// nature_shade() turns those into colour and coverage. A NatureVfxStyle resource sets the uniforms
// below, so one resource restyles every shape for a nature.
#include "res://render/shaders/ink_brush.gdshaderinc"
#include "res://render/shaders/vfx/vfx_noise.gdshaderinc"

uniform vec4 band_deep : source_color = vec4(0.06, 0.2, 0.62, 1.0);
uniform vec4 band_mid : source_color = vec4(0.16, 0.47, 0.95, 1.0);
uniform vec4 band_light : source_color = vec4(0.4, 0.72, 1.0, 1.0);
uniform vec4 band_foam : source_color = vec4(0.86, 0.96, 1.0, 1.0);
// Above 1 pushes the ramp toward the bright bands, below 1 toward the deep ones.
uniform float band_bias : hint_range(0.2, 3.0) = 1.0;
// How far the noise moves the band borders and the silhouette.
uniform float band_breakup : hint_range(0.0, 1.0) = 0.35;
// Ink line thickness, in edge units. 0 removes the line.
uniform float contour_width : hint_range(0.0, 0.5) = 0.1;
// HDR lift on the light and foam bands so they catch the selective bloom.
uniform float emission_boost : hint_range(1.0, 4.0) = 1.4;
// 0 flow (water: soft lumps and caustic cells), 1 tongues (fire: tall licking streaks),
// 2 veins (lightning: bright cracks between cells), 3 chunks (earth: flat stones of uneven tone
// with thin dark gaps).
uniform int noise_kind : hint_range(0, 3) = 0;
uniform vec2 noise_scale = vec2(3.0, 3.0);
// Noise travel per second of the effect's own clock.
uniform vec2 noise_scroll = vec2(0.0, 0.6);
uniform float noise_warp : hint_range(0.0, 2.0) = 0.6;
// Fixed for the lifetime of one effect, so its brush gaps and noise never re-roll.
uniform float seed = 0.0;

// The nature's noise field, 0..1. `clock` is the effect's own time in seconds.
float nature_noise(vec2 uv, float clock) {
	vec2 p = uv * noise_scale + noise_scroll * clock + vec2(seed * 7.13, seed * 3.31);
	p = vfx_warp(p, noise_warp);
	if (noise_kind == 1) {
		// Tall streaks: sample stretched along y, then sharpen into tongues.
		float n = vfx_fbm(p * vec2(1.0, 0.4));
		return smoothstep(0.22, 0.78, n);
	}
	if (noise_kind == 2) {
		vec2 c = vfx_cells(p);
		float vein = 1.0 - smoothstep(0.0, 0.22, c.y - c.x);
		return clamp(vein * 0.85 + vfx_value(p * 0.5) * 0.3, 0.0, 1.0);
	}
	if (noise_kind == 3) {
		vec2 c = vfx_cells(p);
		float stone = smoothstep(0.03, 0.14, c.y - c.x);
		// Coarse value noise gives neighbouring stones different tones without a per-cell id.
		return stone * (0.4 + 0.6 * smoothstep(0.25, 0.75, vfx_value(p * 0.9 + 11.0)));
	}
	vec2 c = vfx_cells(p * 0.8);
	return mix(vfx_fbm(p), 1.0 - c.x, 0.35);
}

// Band colour for a ramp position. Borders are hard, antialiased by one pixel.
vec3 nature_bands(float tone) {
	float t = tone * band_bias;
	vec3 color = band_deep.rgb;
	color = mix(color, band_mid.rgb, ink_coverage(0.3 - t));
	color = mix(color, band_light.rgb * mix(1.0, emission_boost, 0.5), ink_coverage(0.55 - t));
	color = mix(color, band_foam.rgb * emission_boost, ink_coverage(0.8 - t));
	return color;
}

// rgb = colour, a = coverage.
// brush_uv follows the stroke (x across the bristles, y along them); thinning 0..1 opens the
// dry-brush gaps, usually toward a tail or as the effect fades.
vec4 nature_shade(float edge, float tone, vec2 noise_uv, vec2 brush_uv, float thinning, float clock) {
	float offset = (nature_noise(noise_uv, clock) - 0.5) * band_breakup;
	float d = edge + offset * 0.5;
	float coverage = ink_coverage(-d);
	vec3 color = nature_bands(tone + offset);
	if (ink_style_enabled) {
		coverage *= ink_drybrush(brush_uv, thinning, seed);
		color = mix(color, vfx_ink.rgb, ink_coverage(d - contour_width) * step(0.0001, contour_width));
	}
	return vec4(color, coverage);
}
