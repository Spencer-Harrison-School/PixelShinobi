shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	float edge = step(UV.x, 0.13) + step(0.87, UV.x);
	ALBEDO = mix(vec3(0.005), vec3(1.0), clamp(edge, 0.0, 1.0));
}
