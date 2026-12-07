shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 jelly_color : source_color = vec4(0.3, 0.85, 0.4, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.56;
uniform float edge_opacity : hint_range(0.0, 1.0) = 0.9;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 swipe_direction = vec3(0.0, 0.0, 1.0);
uniform float swipe_extension = 0.0;
uniform float swipe_height = 0.28;
uniform float swipe_width = 0.18;
vec3 deform(vec3 point) {
	vec2 radial = normalize(point.xz + vec2(0.00001));
	float aim = smoothstep(0.82, 0.98, dot(radial, swipe_direction.xz));
	float vertical = 1.0 - smoothstep(swipe_width * 0.45, swipe_width * 1.6, abs(point.y - swipe_height));
	float anchor = smoothstep(0.01, 0.12, point.y);
	return point + swipe_direction * swipe_extension * aim * vertical * anchor;
}
void vertex() {
	vec3 normal = normalize(NORMAL);
	vec3 reference = abs(normal.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 tangent = normalize(cross(reference, normal));
	vec3 bitangent = cross(normal, tangent);
	float epsilon = 0.002;
	vec3 du = deform(VERTEX + tangent * epsilon) - deform(VERTEX - tangent * epsilon);
	vec3 dv = deform(VERTEX + bitangent * epsilon) - deform(VERTEX - bitangent * epsilon);
	NORMAL = normalize(cross(du, dv));
	VERTEX = deform(VERTEX);
}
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
