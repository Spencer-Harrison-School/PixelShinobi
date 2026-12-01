shader_type spatial;
// Pixel-art Water Prison sphere (T-092): stepped Fresnel rim, translucent deep-water core,
// rising pixel bubbles, and hit-driven vertex wobble. Reads clearly at 640x360.
render_mode unshaded, blend_mix, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 water_color : source_color = vec4(0.24, 0.64, 1.0, 1.0);
uniform vec4 deep_color : source_color = vec4(0.06, 0.22, 0.48, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.97, 1.0, 1.0);
uniform float wobble : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float w = wobble * 0.14;
	float wave = sin(VERTEX.y * 11.0 + time_sec * 24.0) * cos(VERTEX.x * 9.0 - time_sec * 18.0);
	float idle_ripple = sin(VERTEX.y * 6.0 - time_sec * 4.5) * 0.02;
	VERTEX += NORMAL * (idle_ripple + wave * w);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);

	// Quantize UV for stepped pixel-art bubble/highlight bands.
	vec2 q_uv = floor(UV * vec2(28.0, 20.0)) / vec2(28.0, 20.0);
	float scroll_y = fract(q_uv.y - time_sec * 0.35);
	float bubble_hash = fract(sin(dot(floor(vec2(q_uv.x * 16.0, scroll_y * 12.0)), vec2(127.1, 311.7))) * 43758.5453);
	float bubble = step(0.92, bubble_hash);

	// Crisp specular highlight cluster in upper-left.
	float spec = step(0.76, dot(n, normalize(vec3(-0.45, 0.72, 0.52))));

	// Stepped Fresnel bands: rim foam -> bright water -> translucent deep core.
	vec3 col = deep_color.rgb;
	float a = 0.38;
	if (fresnel > 0.28) {
		col = water_color.rgb * 1.25;
		a = 0.62;
	}
	if (fresnel > 0.62 || wobble > 0.25 && fresnel > 0.45) {
		col = foam_color.rgb * 1.5;
		a = 0.88;
	}
	if (spec > 0.5 || bubble > 0.5) {
		col = foam_color.rgb * 1.65;
		a = max(a, 0.82);
	}
	ALBEDO = col;
	ALPHA = a * alpha_scale;
}
