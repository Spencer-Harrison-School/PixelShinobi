shader_type canvas_item;
// Adapted from the supplied two-layer liquid/glass shader for the existing horizontal HUD.
// The mean surface is gameplay chakra; waves never invent fill at empty or full.
uniform float fill_value : hint_range(0.0, 1.0) = 1.0;
uniform vec4 fill_colour : source_color = vec4(0.65, 0.4, 1.0, 1.0);
uniform float wave_amplitude = 0.012;
uniform float wave_speed = 2.0;
uniform float ring_width = 0.045;
void fragment() {
	vec2 uv = UV;
	float radius = 0.16;
	vec2 q = abs(uv - 0.5) - vec2(0.5 - radius * 0.06, 0.5 - radius);
	float shell = step(length(max(q / vec2(0.06, 1.0), vec2(0.0))), radius);
	float rim = max(step(uv.y, ring_width), step(1.0 - ring_width, uv.y));
	rim = max(rim, max(step(uv.x, 0.004), step(0.996, uv.x)));
	float wave_mask = sin(clamp(fill_value, 0.0, 1.0) * PI);
	float front_wave = sin(uv.y * 8.0 + TIME * wave_speed) * wave_amplitude * wave_mask;
	float back_wave = sin(uv.y * 8.0 - TIME * wave_speed + PI) * wave_amplitude * wave_mask;
	float front = step(uv.x, fill_value + front_wave);
	float back = step(uv.x, fill_value + back_wave);
	if (fill_value <= 0.0) { front = 0.0; back = 0.0; }
	if (fill_value >= 1.0) { front = 1.0; back = 1.0; }
	float fresnel = pow(abs(uv.y * 2.0 - 1.0), 4.0);
	vec3 liquid = mix(fill_colour.rgb * 0.45, fill_colour.rgb, floor((1.0 - fresnel) * 3.0) / 3.0);
	vec3 glass = fill_colour.rgb * (0.07 + fresnel * 0.12);
	vec3 rgb = mix(glass, fill_colour.rgb * 0.5 + vec3(0.12), back * 0.65);
	rgb = mix(rgb, liquid, front);
	float surface = step(abs(uv.x - fill_value - front_wave), 0.004) * step(0.001, fill_value) * step(fill_value, 0.999);
	rgb += surface * (fill_colour.rgb * 0.5 + vec3(0.2));
	// Glass reflection strips and a dark enclosing rim, as in the reference's arcs.
	rgb += step(uv.y, 0.18) * step(0.09, uv.y) * (0.08 + 0.1 * front);
	rgb = mix(rgb, fill_colour.rgb * 0.28 + vec3(0.04), rim);
	COLOR = vec4(rgb, shell);
}
