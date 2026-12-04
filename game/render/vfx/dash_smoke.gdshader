// T-078: dash smoke puff. Ported from the human's smoke shader (names cleaned up, the unused
// Fresnel power implemented). The particle colour's alpha (COLOR.a) is the puff's age: it
// drives both the colour gradient and the alpha-scissor threshold, so the puff dissolves through
// its noise with a hard pixel edge instead of fading out.
shader_type spatial;
render_mode depth_prepass_alpha, cull_back, shadows_disabled;

#include "res://render/shaders/ink_brush.gdshaderinc"

uniform vec4 smoke_color : source_color = vec4(0.71, 0.55, 1.0, 1.0);
uniform sampler2D color_gradient : source_color, filter_nearest, repeat_disable;
uniform sampler2D voronoi_noise : filter_linear, repeat_enable;
uniform sampler2D alpha_curve : repeat_disable;

uniform float fresnel_power = 1.2;
uniform float voronoi_scale = 3.0;
uniform float voronoi_speed = 0.6;
uniform float emission_power = 1.6;

uniform bool transformation_cover = false;
uniform float transformation_age = 0.0;

void fragment() {
	float age = transformation_cover ? transformation_age : COLOR.a;
	vec2 moving_uv = fract(UV + TIME * voronoi_speed);
	float noise = texture(voronoi_noise, moving_uv * voronoi_scale).r;
	vec3 gradient = texture(color_gradient, vec2(age, 0.5)).rgb;
	float fresnel = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);

	ALBEDO = smoke_color.rgb * gradient;
	ALPHA_SCISSOR_THRESHOLD = transformation_cover ? max(0.01, age) : COLOR.a;
	ALPHA = texture(alpha_curve, vec2(noise, 0.0)).r * fresnel * clamp(smoke_color.a, 0.01, 0.99);
	if (transformation_cover) {
		ALPHA = mix(1.0, texture(alpha_curve, vec2(noise, 0.0)).r, step(0.01, age));
	}
	float cloud_shade = 1.0;
	if (transformation_cover) {
		// Opaque coverage does not require a flat blob: the same Voronoi texture gives
		// each puff stepped violet lobes, with dark edges and a bright, rolling centre.
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		cloud_shade = 0.28 + floor(clamp(noise * 0.55 + facing * 0.45, 0.0, 1.0) * 4.0) / 4.0;
		ALBEDO *= cloud_shade;
	}
	EMISSION = emission_power * smoke_color.rgb * gradient * cloud_shade;
	if (ink_style_enabled) {
		float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
		float tone = floor(clamp(noise * 0.35 + facing * 0.65, 0.0, 0.999) * 3.0) / 2.0;
		vec3 body = mix(vfx_midtone.rgb, vfx_paper.rgb, tone);
		ALBEDO = mix(body, smoke_color.rgb, nature_accent);
		EMISSION = vec3(0.0);
	}
}

void light() {
}
