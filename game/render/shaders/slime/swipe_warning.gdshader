shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float reach = 1.8;
uniform float inner_radius = 0.45;
uniform float arm_radius = 0.18;
uniform float half_angle = 1.15;
uniform float fill = 0.0;
uniform float sweep_angle = -1.15;
uniform bool active = false;
varying vec2 ground_position;
void vertex() { ground_position = VERTEX.xz; }
void fragment() {
	float radius = length(ground_position);
	float angle = atan(ground_position.x, ground_position.y);
	float nearest_angle = clamp(angle, -half_angle, half_angle);
	vec2 ray = vec2(sin(nearest_angle), cos(nearest_angle));
	vec2 nearest = ray * clamp(dot(ground_position, ray), inner_radius, reach);
	float distance_to_sector = length(ground_position - nearest);
	if (distance_to_sector > arm_radius) { discard; }
	float border = step(arm_radius - 0.035, distance_to_sector);
	float head = active ? 1.0 - smoothstep(0.015, 0.09, abs(angle - sweep_angle)) : 0.0;
	ALBEDO = mix(vec3(0.95, 0.68, 0.24), vec3(1.0, 0.94, 0.74), max(border, head));
	ALPHA = max(border * 0.75, max(head * 0.65, 0.06 + fill * 0.12));
}
