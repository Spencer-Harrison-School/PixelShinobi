shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Pixel-aligned screen-space heat haze / arcane refraction distortion.
// Renders after EdgePass (render_priority >= 20) and softly masks to an organic rising plume.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : repeat_enable, filter_linear;

uniform float distortion_strength : hint_range(0.0, 0.06) = 0.014;
uniform float scroll_speed : hint_range(0.0, 4.0) = 0.65;
uniform float noise_scale : hint_range(0.5, 8.0) = 2.1;
uniform vec4 tint_color : source_color = vec4(1.0, 0.84, 0.62, 1.0);
uniform float tint_strength : hint_range(0.0, 0.5) = 0.09;
uniform bool billboard_enabled = true;

void vertex() {
	if (billboard_enabled) {
		// Face camera while preserving object scale so rising heat/arcane plumes read cleanly from 35 deg ortho.
		vec3 scale_vec = vec3(
			length(MODEL_MATRIX[0].xyz),
			length(MODEL_MATRIX[1].xyz),
			length(MODEL_MATRIX[2].xyz)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(INV_VIEW_MATRIX[0].xyz * scale_vec.x, 0.0),
			vec4(INV_VIEW_MATRIX[1].xyz * scale_vec.y, 0.0),
			vec4(INV_VIEW_MATRIX[2].xyz * scale_vec.z, 0.0),
			MODEL_MATRIX[3]
		);
	}
}

void fragment() {
	// Soft oval plume mask (wider near base, tapering smoothly toward top).
	vec2 centered = UV * 2.0 - 1.0;
	float radial = length(vec2(centered.x * 1.15, centered.y * 0.95));
	float mask = smoothstep(0.96, 0.24, radial);
	float vertical_fade = smoothstep(0.0, 0.18, 1.0 - UV.y) * smoothstep(0.0, 0.28, UV.y);
	mask *= vertical_fade;
	if (mask < 0.015) {
		discard;
	}

	float t = TIME * scroll_speed;
	vec2 uv_a = UV * noise_scale + vec2(t * 0.18, t * 0.95);
	vec2 uv_b = UV * (noise_scale * 1.65) + vec2(-t * 0.24, t * 0.62);
	float n_a = texture(noise_tex, uv_a).r;
	float n_b = texture(noise_tex, uv_b).r;

	vec2 raw_offset = vec2(n_a - 0.5, n_b - 0.5) * 2.0 * distortion_strength * mask;
	// Snap warp subtly to internal viewport pixel steps so refraction matches the 3D pixel grid.
	vec2 texel = 1.0 / vec2(textureSize(screen_tex, 0));
	vec2 snapped_offset = round(raw_offset / texel) * texel;
	vec2 sample_uv = clamp(SCREEN_UV + snapped_offset, vec2(0.002), vec2(0.998));

	vec3 warped = texture(screen_tex, sample_uv).rgb;
	float shimmer = clamp((n_a * 0.6 + n_b * 0.4), 0.0, 1.0) * mask;
	ALBEDO = mix(warped, warped + tint_color.rgb * 0.45, tint_strength * shimmer);
	ALPHA = clamp(mask * 0.96, 0.0, 1.0);
}
