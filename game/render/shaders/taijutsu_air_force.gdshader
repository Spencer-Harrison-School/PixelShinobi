shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Hollow cone explosion: a scalloped leading shell, hard cel bands and torn trailing wisps.
// UV.x wraps the cone, UV.y follows the committed limb-to-reach lane. The gameplay clock
// owns front; there is no independent TIME animation that can drift from a hit.
#include "res://render/shaders/ink_brush.gdshaderinc"

uniform float front : hint_range(0.0, 1.0) = 0.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float cap = 0.0;
uniform float burst = 0.0;
uniform float sweep = 1.0;
uniform float length_m = 3.0;
uniform float width_m = 1.2;
uniform float near_width_m = 0.55;
uniform vec4 tint_color : source_color = vec4(0.95, 0.96, 0.93, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ink_color : source_color = vec4(0.04, 0.025, 0.08, 1.0);
#include "res://render/shaders/chakra_gust.gdshaderinc"
uniform sampler2D noise_texture : filter_nearest, repeat_enable;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float distortion_strength : hint_range(0.0, 0.02) = 0.004;
uniform float noise_scale = 3.0;
uniform float time_speed = 0.7;
uniform float spin = 0.1;
uniform float shell_depth = 0.85;
uniform float scallop_depth = 0.1;
float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(floor(p), 4.0));
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
		3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[q.x + q.y * 4] + 0.5) / 16.0;
}
void fragment() {
	float angle = UV.x * TAU;
	float lobes = sin(angle * 7.0 + front * 5.0) * 0.55 + sin(angle * 13.0 - front * 3.0) * 0.25;
	float lag = scallop_depth * (1.0 + lobes) + (1.0 - burst) * 0.07 * sin(angle) * sweep;
	float behind = (front - UV.y) * length_m - lag;
	float shell = shell_depth * mix(0.65, 1.0, front);
	if (behind < 0.0 || behind > shell || (!ink_style_enabled && fade < bayer4(FRAGCOORD.xy))) { discard; }
	float t = behind / max(shell, 0.001);
	// Torn holes open toward the back, leaving narrow curved jets behind the front.
	float turbulence = sin(angle * 11.0 + t * 9.0) * sin(angle * 5.0 - t * 7.0);
	if (t > 0.55 && turbulence < (t - 0.55) * 1.8) { discard; }
	if (ink_style_enabled) {
		float contour = ink_coverage(t - 0.12);
		float tail = smoothstep(0.3, 0.95, t);
		float coverage = ink_coverage(t - fade);
		coverage *= ink_drybrush(vec2(UV.x, UV.y * length_m), tail, 0.0);
		if (coverage < 0.01) { discard; }
		vec3 body = mix(vfx_paper.rgb, vfx_midtone.rgb, tail * 0.65);
		body = mix(body, tint_color.rgb, tint_amount * nature_accent);
		ALBEDO = mix(body, vfx_ink.rgb, contour);
		ALPHA = coverage;
	} else {
	vec3 hue = mix(vec3(0.95, 0.96, 0.93), tint_color.rgb, tint_amount);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float clock = front * time_speed;
	float noise_value = texture(noise_texture, vec2(UV.x * 3.0 + spin * clock, UV.y * 2.0 - clock)).r;
	vec3 noise_pos = vec3(cos(angle), sin(angle), UV.y * length_m) * noise_scale - vec3(0.0, 0.0, clock);
	float dissolve = gust_sdf(noise_pos);
	if (t > 0.35 && dissolve < (t - 0.35) * 0.45) { discard; }
	vec3 shade = gust_bands(facing, noise_value, hue);
	if (t < 0.12) { shade = ink_color.rgb; }
	else if (t < 0.35) { shade = mix(hue, vec3(1.0), 0.2); }
	else if (t < 0.62) { shade = mix(shade, hue, 0.35); }
	// Subtle pixel-grid refraction and a depth contact rim, adapted from the sphere shader.
	float rim = pow(1.0 - facing, 2.5);
	vec2 refract_uv = SCREEN_UV + NORMAL.xy * distortion_strength * rim * fade;
	vec3 behind_color = texture(screen_texture, refract_uv).rgb;
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec4 object_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, FRAGCOORD.z, 1.0);
	float gap = abs(scene_view.z / scene_view.w - object_view.z / object_view.w);
	float contact = 1.0 - step(0.12, gap);
	ALBEDO = mix(shade, behind_color, rim * 0.18) + hue * contact * 0.15;
	}
}
