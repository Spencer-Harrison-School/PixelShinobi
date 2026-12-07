shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 jelly_color : source_color = vec4(0.3, 0.85, 0.4, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.56;
uniform float edge_opacity : hint_range(0.0, 1.0) = 0.9;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float edge = pow(1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0), 2.0);
	ALBEDO = mix(jelly_color.rgb * (0.8 + 0.2 * edge), vec3(1.0), hit_flash);
	ALPHA = mix(opacity, edge_opacity, edge);
	ROUGHNESS = 0.23;
	SPECULAR = 0.8;
	CLEARCOAT = 0.7;
	EMISSION = jelly_color.rgb * edge * 0.08 + vec3(hit_flash * 0.3);
}
void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float band = floor(ndl * 4.0 + 0.5) / 4.0;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (0.12 + band * 0.88) / PI;
	vec3 half_direction = normalize(LIGHT + VIEW);
	float glint = smoothstep(0.72, 0.92, pow(max(dot(NORMAL, half_direction), 0.0), 12.0));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * glint * 0.7;
}
