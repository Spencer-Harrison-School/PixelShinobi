shader_type spatial;
// T-126 hit shockwave: a ring that bends the scene behind it as it expands, then fades. It adds
// no colour of its own, so it sits under any nature's burst. Camera-facing quad, driven by the
// same `progress` as the burst.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// Largest offset, as a fraction of the screen.
uniform float strength : hint_range(0.0, 0.05) = 0.012;
uniform float width : hint_range(0.02, 0.5) = 0.2;
// How many times faster than the burst's life the wave reaches the quad edge.
uniform float speed : hint_range(0.5, 4.0) = 1.6;

void vertex() {
	float scale_x = length(MODEL_MATRIX[0].xyz);
	float scale_y = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * scale_x,
		INV_VIEW_MATRIX[1] * scale_y,
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float travel = clamp(progress * speed, 0.0, 1.0);
	float radius = mix(0.08, 1.0 - width, 1.0 - pow(1.0 - travel, 2.5));
	// A smooth bump across the ring, so the bend has no visible edge.
	float band = 1.0 - smoothstep(0.0, width, abs(r - radius));
	band *= (1.0 - travel) * (1.0 - travel) * step(r, 1.0);
	if (band < 0.004 || travel >= 1.0) {
		discard;
	}
	// UV.y grows down the screen, as SCREEN_UV does, so the push is along p as it is.
	vec2 push = (r > 0.0001 ? p / r : vec2(0.0)) * band * strength;
	ALBEDO = texture(screen_texture, SCREEN_UV + push).rgb;
	ALPHA = 1.0;
}
