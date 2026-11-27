shader_type sky;

// Smooth hemispherical environment sky for indirect ambient + subtle ground bounce.
// Keeps indirect light smooth while direct light is quantized in lighting_ramp.gdshader.
uniform vec3 sky_color : source_color = vec3(0.42, 0.56, 0.84);
uniform vec3 ground_color : source_color = vec3(0.32, 0.27, 0.25);
uniform vec3 ground_bounce_color : source_color = vec3(0.46, 0.38, 0.31);
uniform float ground_bounce_strength : hint_range(0.0, 1.0) = 0.22;

void sky() {
	float hemi_t = clamp(EYEDIR.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hemi = mix(ground_color, sky_color, hemi_t);

	// Subtle warm ground bounce focused near the lower hemisphere / horizon.
	float bounce_mask = pow(1.0 - abs(EYEDIR.y), 2.0) * (1.0 - smoothstep(-0.15, 0.35, EYEDIR.y));
	vec3 bounce = ground_bounce_color * (bounce_mask * ground_bounce_strength);

	COLOR = hemi + bounce;
}
