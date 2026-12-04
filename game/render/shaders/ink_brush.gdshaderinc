// Shared pigment palette, antialiased contours and stable dry-brush gaps.
// UVs follow the stroke surface. The seed is fixed for the lifetime of each attack.
uniform bool ink_style_enabled = true;
uniform vec4 vfx_ink : source_color = vec4(0.09, 0.12, 0.17, 1.0);
uniform vec4 vfx_paper : source_color = vec4(0.91, 0.86, 0.76, 1.0);
uniform vec4 vfx_midtone : source_color = vec4(0.32, 0.36, 0.44, 1.0);
uniform float brush_breakup : hint_range(0.0, 0.6) = 0.22;
uniform float nature_accent : hint_range(0.0, 1.0) = 0.18;

float ink_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ink_coverage(float distance_to_edge) {
	float width = max(fwidth(distance_to_edge), 0.0005);
	return 1.0 - smoothstep(-width, width, distance_to_edge);
}

float ink_drybrush(vec2 uv, float thinning, float stroke_seed) {
	vec2 cells = vec2(uv.x * 31.0, uv.y * 7.0);
	float strand = ink_hash(vec2(floor(cells.x), stroke_seed));
	float tip = ink_hash(vec2(floor(cells.x), floor(cells.y) + stroke_seed));
	float gap = ink_coverage(abs(fract(cells.x) - 0.5) - 0.18);
	float erosion = step(strand, brush_breakup * thinning) * step(0.25, tip);
	return 1.0 - gap * erosion;
}
