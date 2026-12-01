// Adapted from the supplied sphere SDF dissolve and banded flame shaders.
// Shared helpers keep the texture body and dissolve usable by other chakra effects.
float gust_smin(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0);
	return min(a, b) - h * h * 0.25 / max(k, 0.001);
}
float gust_sphere(vec3 cell, vec3 f, vec3 corner) {
	vec3 p = 17.0 * fract((cell + corner) * 0.3183099 + vec3(0.11, 0.17, 0.13));
	float w = fract(p.x * p.y * p.z * (p.x + p.y + p.z));
	return length(f - corner) - 0.7 * w * w;
}
float gust_sdf(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	float d = 2.0;
	for (int x = 0; x < 2; x++) {
		for (int y = 0; y < 2; y++) {
			for (int z = 0; z < 2; z++) {
				d = gust_smin(d, gust_sphere(cell, f, vec3(float(x), float(y), float(z))), 0.1);
			}
		}
	}
	return d;
}
vec3 gust_bands(float facing, float noise_value, vec3 hue) {
	// The reference's normal-facing + scrolling-noise bands, bounded to avoid poles.
	float band = (facing + (noise_value - 0.5) * 0.3) * 3.0;
	if (band < 1.5) { return hue * 0.32; }
	if (band < 2.0) { return hue * 0.65; }
	if (band < 2.5) { return hue; }
	if (band < 2.9) { return mix(hue, vec3(1.0), 0.22); }
	return mix(hue, vec3(1.0), 0.42);
}
