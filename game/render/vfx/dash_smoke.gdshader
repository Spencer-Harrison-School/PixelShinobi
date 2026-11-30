// T-078: dash smoke puff. Ported from the human's smoke shader (names cleaned up, the unused
// Fresnel power implemented). The particle colour's alpha (COLOR.a) is the puff's age: it
// drives both the colour gradient and the alpha-scissor threshold, so the puff dissolves through
// its noise with a hard pixel edge instead of fading out.
shader_type spatial;
render_mode depth_prepass_alpha, cull_back, shadows_disabled;

uniform vec4 smoke_color : source_color = vec4(0.71, 0.55, 1.0, 1.0);
uniform sampler2D color_gradient : source_color, filter_nearest, repeat_disable;
uniform sampler2D voronoi_noise : filter_linear, repeat_enable;
uniform sampler2D alpha_curve : repeat_disable;

uniform float fresnel_power = 1.2;
uniform float voronoi_scale = 3.0;
uniform float voronoi_speed = 0.6;
uniform float emission_power = 1.6;

void fragment() {
	vec2 moving_uv = fract(UV + TIME * voronoi_speed);
	float noise = texture(voronoi_noise, moving_uv * voronoi_scale).r;
	vec3 gradient = texture(color_gradient, vec2(COLOR.a, 0.5)).rgb;
	float fresnel = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);

	ALBEDO = smoke_color.rgb * gradient;
	ALPHA_SCISSOR_THRESHOLD = COLOR.a;
	ALPHA = texture(alpha_curve, vec2(noise, 0.0)).r * fresnel * clamp(smoke_color.a, 0.01, 0.99);
	EMISSION = emission_power * smoke_color.rgb * gradient;
}

void light() {
}
