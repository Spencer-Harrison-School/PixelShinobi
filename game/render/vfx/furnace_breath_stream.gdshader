shader_type spatial;
// Pixel-art Furnace Breath flame plume (T-091): continuous stepped fire flow with hot yellow-white
// core, vivid Fire orange body, dark scorched silhouette rim, and scrolling turbulent wisps.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 fire_color : source_color = vec4(1.0, 0.48, 0.24, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.68, 1.0);
uniform vec4 rim_color : source_color = vec4(0.24, 0.06, 0.04, 1.0);
uniform float time_sec = 0.0;
uniform float flow_t : hint_range(0.0, 1.0) = 0.0; // 0 = mouth, 1 = tip
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;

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
	vec2 q_uv = floor(UV * 20.0) / 20.0;
	vec2 p = q_uv * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	float turb = 0.14 * sin(angle * 5.0 + time_sec * 16.0 - flow_t * 10.0)
	           + 0.09 * cos(angle * 8.0 - time_sec * 22.0 + flow_t * 6.0);
	float outer_r = (0.82 - flow_t * 0.16) * fade_alpha;
	float body_r = outer_r * (1.0 + turb);
	float core_r = (0.46 - flow_t * 0.26) * fade_alpha * (1.0 + turb * 0.6);

	float rim = step(r, body_r + 0.08);
	float body = step(r, body_r);
	float core = step(r, core_r);

	if (rim < 0.5) {
		discard;
	}

	vec3 col = rim_color.rgb;
	if (body > 0.5) {
		col = mix(fire_color.rgb, core_color.rgb, (1.0 - flow_t) * 0.28) * 1.75;
	}
	if (core > 0.5) {
		col = core_color.rgb * 2.05;
	}
	ALBEDO = col;
	ALPHA = 1.0;
}
