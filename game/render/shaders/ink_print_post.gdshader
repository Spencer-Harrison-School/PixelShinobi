shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform vec4 paper_color : source_color = vec4(0.91, 0.86, 0.76, 1.0);
uniform vec4 ink_color : source_color = vec4(0.09, 0.12, 0.18, 1.0);
uniform float grain_strength : hint_range(0.0, 0.08) = 0.018;

float paper_grain(vec2 pixel) {
	vec2 cell = floor(pixel);
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
}

void fragment() {
	vec3 source = texture(screen_texture, SCREEN_UV).rgb;
	float value = dot(source, vec3(0.2126, 0.7152, 0.0722));
	float chroma = max(source.r, max(source.g, source.b)) - min(source.r, min(source.g, source.b));
	// Bright chromatic chakra keeps its authored colour and bypasses the paper treatment.
	float energy = smoothstep(0.35, 0.7, chroma) * smoothstep(0.55, 0.95, max(source.r, max(source.g, source.b)));
	vec3 pigment = mix(vec3(value), source, 0.83);
	pigment *= mix(vec3(1.0), paper_color.rgb, 0.2);
	float shadow = 1.0 - smoothstep(0.03, 0.35, value);
	pigment = mix(pigment, ink_color.rgb * 0.5 + pigment * 0.65, shadow * 0.32);
	// Stationary screen-space paper fibres have no temporal noise or moving hatch pattern.
	float grain = paper_grain(FRAGCOORD.xy) * grain_strength;
	pigment += vec3(grain) * smoothstep(0.05, 0.4, value);
	COLOR = vec4(mix(pigment, source, energy), 1.0);
}
