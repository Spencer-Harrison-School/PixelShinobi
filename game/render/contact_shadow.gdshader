shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, blend_mix;

// Cool-tinted, stepped pixel-art contact shadow plane for grounding actors and props.
// Never uses pure black; blends toward VisualStyleProfile.ao_tint.
uniform vec4 shadow_tint : source_color = vec4(0.22, 0.29, 0.50, 1.0);
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.48;
uniform int bands : hint_range(1, 4) = 2;
uniform float shape_boxiness : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius : hint_range(0.05, 0.9) = 0.35;
uniform float outer_radius : hint_range(0.2, 1.0) = 0.95;

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float dist_circle = length(p);
	vec2 q = abs(p) - vec2(0.55);
	float dist_box = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) + 0.55;
	float dist = mix(dist_circle, dist_box, shape_boxiness);

	float raw = 1.0 - smoothstep(inner_radius, outer_radius, dist);
	if (raw <= 0.01) {
		discard;
	}

	float steps = float(max(bands, 1));
	float stepped = ceil(raw * steps) / steps;
	ALBEDO = shadow_tint.rgb;
	ALPHA = stepped * shadow_strength;
}
