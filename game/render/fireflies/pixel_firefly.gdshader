shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 core_color : source_color = vec4(0.94, 1.0, 0.57, 1.0);
uniform vec4 halo_color : source_color = vec4(0.57, 0.83, 0.20, 1.0);
uniform int halo_radius : hint_range(1, 10) = 4;
uniform int halo_bands : hint_range(1, 6) = 3;
uniform float halo_intensity : hint_range(0.0, 1.0) = 0.26;

void vertex() {
	// Use the projected world position for depth, then center the billboard on the pixel grid.
	vec4 center = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec2 pixel = (center.xy / center.w * 0.5 + 0.5) * VIEWPORT_SIZE;
	vec2 snapped_pixel = floor(pixel) + 0.5;
	vec2 quad_offset = VERTEX.xy * (float(halo_radius) + 0.5);
	center.xy = ((snapped_pixel + quad_offset) * 2.0 / VIEWPORT_SIZE - 1.0) * center.w;
	POSITION = center;
}

void fragment() {
	float radius = float(halo_radius);
	vec2 cell = floor((UV - 0.5) * (radius * 2.0 + 1.0) + 0.5);
	float dist = length(cell);
	if (dist > radius) {
		discard;
	}
	bool core = dist < 0.5;
	float levels = float(halo_bands);
	float halo = ceil(max(0.0, 1.0 - dist / (radius + 1.0)) * levels) / levels;
	ALBEDO = core ? core_color.rgb : halo_color.rgb;
	ALPHA = COLOR.a * (core ? 1.0 : halo * halo_intensity);
}
