shader_type spatial;
// Water Prison sphere (T-113): human-supplied banded water shader. View-facing bands, broken up
// by scrolling noise, pick from four water colors; the thin rim is discarded, so each prison reads
// as a hard-edged, additive ball of water around the trapped enemy. The waves displace the surface.
// PixelMages changes:
// - `time_sec` (the jutsu's own clock) replaces TIME, so Shader Lab pause and speed apply.
// - `wobble` keeps T-092's hit jolt.
// - `alpha_scale` fades the additive result (formation, the smaller untrapped sphere).
// - Wave and noise heights are scaled for a ~0.9 m sphere.
render_mode cull_disabled, blend_add, unshaded, shadows_disabled, depth_draw_never;

uniform float time_sec = 0.0;
uniform float time_speed = 1.0;
// time specifically for the wave noise texture
uniform float surface_speed = 0.35;
uniform float spin = 0.6; // twisting motion of the water
uniform float brightness = 0.6;
uniform float color_intensity = 0.0;
// tiling frequency of the noise across the mesh
uniform float horizontal_frequency = 2.0;
uniform float vertical_frequency = 2.0;
// overall size multiplier (how much of the sphere survives the rim discard)
uniform float size = 3.0;
uniform float banding_bias = 0.6;

uniform sampler2D wave_texture : repeat_enable;
uniform sampler2D noise_texture : repeat_enable;
// wave height (meters at scale 1)
uniform float wave_height = 0.06;
// water surface height variation from the noise texture (meters at scale 1)
uniform float texture_height = 0.08;
// preset band colors
uniform vec4 color1 : source_color = vec4(0.59, 0.761, 1.0, 1.0);
uniform vec4 color2 : source_color = vec4(0.274, 0.474, 0.98, 1.0);
uniform vec4 color3 : source_color = vec4(0.059, 0.389, 0.85, 1.0);
uniform vec4 color4 : source_color = vec4(0.0, 0.267, 1.0, 1.0);

// PixelMages: T-092 hit jolt and fade.
uniform float wobble : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float time = -time_sec * time_speed;
	VERTEX += NORMAL * wave_height * texture(wave_texture, vec2(UV.x + time * surface_speed, UV.y + time * surface_speed)).r;
	VERTEX += NORMAL * texture_height * texture(noise_texture, vec2(UV.x * horizontal_frequency + spin * (time / 2.0), (UV.y * vertical_frequency) + time)).r;
	// Struck: a short, sharp ripple over the surface.
	float jolt = sin(VERTEX.y * 11.0 + time_sec * 24.0) * cos(VERTEX.x * 9.0 - time_sec * 18.0);
	VERTEX += NORMAL * jolt * wobble * 0.12;
}

void fragment() {
	float time = -time_sec * time_speed;

	// Dot product of the normal and view, combined with the noise texture value.
	float normal_facing = dot(NORMAL, VIEW);
	float noise_value = texture(noise_texture, vec2(UV.x * horizontal_frequency + spin * (time / 2.0), (UV.y * vertical_frequency) + time)).r;
	normal_facing += (noise_value - 0.5 + size) * 0.3;

	float band = normal_facing * 3.0 * banding_bias;
	vec4 band_color = vec4(0.0);
	if (band <= 1.5) {
		discard;
	} else if (band <= 2.0) {
		band_color = mix(color1, color2, -0.01 / (band - 2.01)); // slight gradient between bands
	} else if (band <= 2.5) {
		band_color = mix(color2, color3, -0.01 / (band - 2.51));
	} else if (band <= 2.9) {
		band_color = mix(color3, color4, -0.01 / (band - 2.91));
	} else {
		band_color = color4;
	}
	// Final color adjustment; additive, so fading toward black fades the water out.
	vec3 col = clamp(brightness * (vec3(1.0) - (band_color.xyz * -color_intensity)) * band_color.xyz, vec3(0.0), vec3(brightness));
	ALBEDO = col * alpha_scale;
}
